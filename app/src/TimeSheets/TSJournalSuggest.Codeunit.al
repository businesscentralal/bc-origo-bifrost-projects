namespace Origo.Bifrost.Projects;

using Microsoft.Finance.Dimension;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Foundation.NoSeries;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Posting;
using Microsoft.Projects.TimeSheet;

/// <summary>One deterministic selection and standard suggestion path shared by preview and transfer.</summary>
codeunit 70013477 "TS Journal Suggest ori"
{
    Access = Internal;

    var
        NumberConflictErr: Label 'Batch %1/%2, journal line %3 has document number %4; posting expects %5. Post or correct the existing lines, or choose another batch.', Comment = '%1 = template, %2 = batch, %3 = journal line, %4 = actual number, %5 = expected number|is-IS=Bókin %1/%2, verkbókarlína %3 hefur fylgiskjalsnúmer %4; bókun væntir %5. Bókaðu eða leiðréttu fyrirliggjandi línur eða veldu aðra bók.';
        DuplicateTxt: Label 'This time sheet day already has a project journal line waiting to post.', Comment = 'is-IS=Þessi tímaskýrsludagur á þegar línu í verkbók sem bíður bókunar.';
        LinkedTxt: Label 'The planning-line link and standard line type are retained; posting uses the linked planning line.', Comment = 'is-IS=Tengingu við áætlunarlínu og staðlaðri línugerð er haldið; bókun notar tengdu áætlunarlínuna.';
        BillableTxt: Label 'Posting creates another billable planning line for work that already has a billable planning line.', Comment = 'is-IS=Bókun stofnar aðra reikningshæfa áætlunarlínu fyrir vinnu sem þegar á reikningshæfa áætlunarlínu.';
        BlankDocumentTxt: Label 'These lines need a document number before posting.', Comment = 'is-IS=Þessar línur þurfa fylgiskjalsnúmer áður en bókað er.';
        UsageTxt: Label 'Selected time sheets also have approved usage lines. Use Projects.Usage.Transfer for those lines.', Comment = 'is-IS=Valdar tímaskýrslur hafa einnig samþykktar notkunarlínur. Notaðu Projects.Usage.Transfer fyrir þær línur.';
        CountErr: Label 'expectedCount is %1, but this call creates %2 journal lines. Review the selection and retry with the returned count.', Comment = '%1 = requested count, %2 = actual count|is-IS=expectedCount er %1 en þetta kall stofnar %2 verkbókarlínur. Farðu yfir valið og reyndu aftur með fjöldanum sem skilað var.';
        EmptyTxt: Label 'No approved, unposted project hours match the selection.', Comment = 'is-IS=Engar samþykktar og óbókaðar verkefnisstundir passa við valið.';
        TransferNextTxt: Label 'Run Projects.TimeSheet.TransferToJournal with the same filters, then review and post the batch in Business Central.', Comment = 'is-IS=Keyrðu Projects.TimeSheet.TransferToJournal með sömu síum og farðu síðan yfir og bókaðu bókina í Business Central.';
        UnpostedTxt: Label 'The time sheet has lines that are not posted.', Comment = 'is-IS=Tímaskýrslan hefur línur sem eru ekki bókaðar.';
        OpenTxt: Label 'The time sheet has open lines.', Comment = 'is-IS=Tímaskýrslan hefur opnar línur.';
        PeriodTxt: Label 'The time sheet period has not ended before the work date.', Comment = 'is-IS=Tímabili tímaskýrslunnar lauk ekki fyrir vinnudag.';
        PostedNextTxt: Label 'The selected lines are posted. Lines already in the journal batch were not posted by this call.', Comment = 'is-IS=Völdu línurnar eru bókaðar. Línur sem voru fyrir í verkbókinni voru ekki bókaðar í þessu kalli.';
        ReviewNextTxt: Label 'Review the project journal lines and post the batch in Business Central.', Comment = 'is-IS=Farðu yfir verkbókarlínurnar og bókaðu bókina í Business Central.';

    /// <summary>Creates selected lines through the standard report, leaving existing lines untouched.</summary>
    procedure CreateLines()
    var
        Batch: Record "Job Journal Batch";
        GeneralLedgerSetup: Record "General Ledger Setup";
        JournalLine: Record "Job Journal Line";
        TempDetail: Record "Time Sheet Detail" temporary;
        Context: Codeunit "TS Journal Context ori";
        JournalMgt: Codeunit "TS Journal Mgt ori";
        NoSeriesBatch: Codeunit "No. Series - Batch";
        Dates: List of [Date];
        Day: Date;
        Request: JsonObject;
        Response: JsonObject;
        Lines: JsonArray;
        Skipped: JsonArray;
        Warnings: JsonArray;
        Totals: JsonObject;
        Quantities: JsonObject;
        UnitQuantity: JsonToken;
        UnitCode: Text;
        Method: Text;
        DocumentNo: Code[20];
        PreviousDate: Date;
        ExistingCount: Integer;
        Cost: Decimal;
        Price: Decimal;
        Expected: JsonToken;
        Created: List of [Integer];
    begin
        Request := Context.GetRequest();
        Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        // Lock source owners before looking for queued lines in any batch.
        SelectDays(Request, TempDetail, Dates, Skipped, Warnings, true);
        JournalLine.LockTable();
        JournalLine.SetRange("Journal Template Name", Batch."Journal Template Name");
        JournalLine.SetRange("Journal Batch Name", Batch.Name);
        ExistingCount := JournalLine.Count();
        if JournalLine.FindLast() then
            Context.SetExistingLastLineNo(JournalLine."Line No.");
        if Context.IsPostMode() then
            JournalMgt.CheckNoWaitingLines(Batch);
        CheckExistingNumbers(Batch, JournalLine, NoSeriesBatch);
        Method := Request.GetText('documentNoMethod');
        // Standard report order is sheet, line, date; grouping methods use stable date order.
        if Method = 'Standard' then begin
            Clear(Dates);
            Dates.Add(0D);
        end;
        DocumentNo := '';
        PreviousDate := 0D;
        foreach Day in Dates do begin
            TempDetail.SetRange(Date);
            if Day <> 0D then
                TempDetail.SetRange(Date, Day);
            if TempDetail.FindSet() then
                repeat
                    JournalLine := SuggestDay(Batch, TempDetail);
                    if Batch."No. Series" <> '' then begin
                        if (DocumentNo = '') or (Method = 'Standard') or ((Method = 'ByDate') and (PreviousDate <> JournalLine."Posting Date")) then
                            DocumentNo := NoSeriesBatch.GetNextNo(Batch."No. Series", JournalLine."Posting Date");
                        JournalLine.Validate("Document No.", DocumentNo);
                    end;
                    ApplyLineType(JournalLine, Warnings);
                    JournalLine.Modify(true);
                    Created.Add(JournalLine."Line No.");
                    Lines.Add(LineJson(JournalLine));
                    UnitCode := JournalLine."Unit of Measure Code";
                    if Quantities.Get(UnitCode, UnitQuantity) then
                        Quantities.Replace(UnitCode, UnitQuantity.AsValue().AsDecimal() + JournalLine.Quantity)
                    else
                        Quantities.Add(UnitCode, JournalLine.Quantity);
                    Cost += JournalLine."Total Cost (LCY)";
                    Price += JournalLine."Total Price (LCY)";
                    PreviousDate := JournalLine."Posting Date";
                until TempDetail.Next() = 0;
        end;
        if Request.Get('expectedCount', Expected) then
            if Expected.AsValue().AsInteger() <> Lines.Count() then begin
                Context.SetCountMismatch(Expected.AsValue().AsInteger(), Lines.Count());
                Error(CountErr, Expected.AsValue().AsInteger(), Lines.Count());
            end;
        if Context.IsPostMode() then
            PostCreatedLines(Batch, Created, NoSeriesBatch);
        Response.Add('status', 'Success');
        if Context.IsPostMode() then
            Response.Add('postedLines', Lines.Count())
        else
            Response.Add('created', Lines.Count());
        if Context.IsPreview() then
            // The number to send as expectedCount to Projects.TimeSheet.Post with the same filters (#173 AC6).
            Response.Add('expectedCount', Lines.Count());
        Response.Add('lines', Lines);
        Response.Add('skipped', Skipped);
        Response.Add('warnings', Warnings);
        Response.Add('existingLineCount', ExistingCount);
        Response.Add('postingIncludesExistingLines', Context.IsPreview());
        GeneralLedgerSetup.Get();
        Totals.Add('currencyBasis', 'LCY');
        Totals.Add('currencyCode', GeneralLedgerSetup."LCY Code");
        Totals.Add('quantityByUnitOfMeasure', Quantities);
        if Quantities.Keys().Count() = 1 then begin
            Quantities.Get(Quantities.Keys().Get(1), UnitQuantity);
            Totals.Add('quantity', UnitQuantity);
        end else
            if Lines.Count() = 0 then
                Totals.Add('quantity', 0);
        Totals.Add('cost', Cost);
        Totals.Add('price', Price);
        Response.Add('totals', Totals);
        if Lines.Count() = 0 then
            Response.Add('message', EmptyTxt);
        if Context.IsPostMode() then begin
            Response.Add('nextStep', PostedNextTxt);
            if Request.Contains('archive') then
                if Request.GetBoolean('archive') then
                    ArchivePostedSheets(Lines, Response);
        end else
            if Context.IsPreview() then
                Response.Add('nextStep', TransferNextTxt)
            else begin
                Response.Add('nextStep', ReviewNextTxt);
                JournalLine.Reset();
                JournalLine.SetRange("Journal Template Name", Batch."Journal Template Name");
                JournalLine.SetRange("Journal Batch Name", Batch.Name);
                Response.Add('journalUrl', GetUrl(ClientType::Web, CompanyName(), ObjectType::Page, Page::"Job Journal", JournalLine, true));
            end;
        Context.SetResponse(Response);
    end;

    /// <summary>
    /// Posts only the lines this call created, one line at a time as before #173, and removes them from the batch.
    /// Lines already in a batch without a number series stay unposted. The numbers come from the series, which records the last one used.
    /// </summary>
    local procedure PostCreatedLines(Batch: Record "Job Journal Batch"; Created: List of [Integer]; var NoSeriesBatch: Codeunit "No. Series - Batch")
    var
        JournalLine: Record "Job Journal Line";
        Context: Codeunit "TS Journal Context ori";
        PostLine: Codeunit "Job Jnl.-Post Line";
        LineNo: Integer;
    begin
        if Created.Count() = 0 then
            exit;
        foreach LineNo in Created do begin
            JournalLine.Get(Batch."Journal Template Name", Batch.Name, LineNo);
            Context.SetSource(JournalLine);
            PostLine.RunWithCheck(JournalLine);
            JournalLine.Get(Batch."Journal Template Name", Batch.Name, LineNo);
            JournalLine.Delete();
        end;
        if Batch."No. Series" <> '' then
            NoSeriesBatch.SaveState();
    end;

    /// <summary>
    /// archive=true (#173 AC9/AC10): archives each distinct time sheet that had lines posted by this call when every line
    /// is posted, nothing is open and the period ended before the work date. Others are reported with every reason.
    /// Nothing is deleted. An unexpected error rolls back the whole call.
    /// </summary>
    local procedure ArchivePostedSheets(Lines: JsonArray; var Response: JsonObject)
    var
        Header: Record "Time Sheet Header";
        SheetLine: Record "Time Sheet Line";
        TimeSheetMgt: Codeunit "Time Sheet Management";
        Sheets: List of [Code[20]];
        SheetNo: Code[20];
        LineToken: JsonToken;
        Archived: JsonArray;
        NotArchived: JsonArray;
        Entry: JsonObject;
        Reasons: JsonArray;
        Explanation: Text;
    begin
        foreach LineToken in Lines do begin
            SheetNo := CopyStr(LineToken.AsObject().GetText('timeSheetNo'), 1, MaxStrLen(SheetNo));
            if not Sheets.Contains(SheetNo) then
                Sheets.Add(SheetNo);
        end;
        foreach SheetNo in Sheets do begin
            Header.Get(SheetNo);
            Header.CalcFields("Open Exists");
            Clear(Reasons);
            Explanation := '';
            SheetLine.SetRange("Time Sheet No.", SheetNo);
            SheetLine.SetRange(Posted, false);
            if not SheetLine.IsEmpty() then
                AddReason(Reasons, Explanation, 'UnpostedLines', UnpostedTxt);
            if Header."Open Exists" then
                AddReason(Reasons, Explanation, 'OpenLines', OpenTxt);
            if Header."Ending Date" >= WorkDate() then
                AddReason(Reasons, Explanation, 'PeriodNotEnded', PeriodTxt);
            if Reasons.Count() = 0 then begin
                TimeSheetMgt.MoveTimeSheetToArchive(Header);
                Archived.Add(SheetNo);
            end else begin
                Clear(Entry);
                Entry.Add('timeSheetNo', SheetNo);
                Entry.Add('reasons', Reasons);
                Entry.Add('message', Explanation);
                NotArchived.Add(Entry);
            end;
        end;
        Response.Add('archivedTimeSheets', Archived);
        Response.Add('notArchivedTimeSheets', NotArchived);
    end;

    local procedure AddReason(var Reasons: JsonArray; var Explanation: Text; Reason: Text; ReasonText: Text)
    begin
        Reasons.Add(Reason);
        if Explanation <> '' then
            Explanation += ' ';
        Explanation += ReasonText;
    end;

    /// <summary>Counts, without locks or writes, the time sheet days Post would post with these filters (#173 AC6).</summary>
    procedure CountSelected(Request: JsonObject): Integer
    var
        TempDetail: Record "Time Sheet Detail" temporary;
        Dates: List of [Date];
        Skipped: JsonArray;
        Warnings: JsonArray;
    begin
        SelectDays(Request, TempDetail, Dates, Skipped, Warnings, false);
        exit(TempDetail.Count());
    end;

    local procedure CheckExistingNumbers(Batch: Record "Job Journal Batch"; var Line: Record "Job Journal Line"; var NoSeriesBatch: Codeunit "No. Series - Batch")
    var
        Context: Codeunit "TS Journal Context ori";
        PreviousNo: Code[20];
        ExpectedNo: Code[20];
    begin
        if Batch."No. Series" = '' then
            exit;
        PreviousNo := '';
        if Line.FindSet() then
            repeat
                Context.SetSource(Line);
                if not Line.EmptyLine() then begin
                    if Line."Document No." <> PreviousNo then begin
                        ExpectedNo := NoSeriesBatch.GetNextNo(Batch."No. Series", Line."Posting Date");
                        if Line."Document No." <> ExpectedNo then
                            Error(NumberConflictErr, Batch."Journal Template Name", Batch.Name, Line."Line No.", Line."Document No.", ExpectedNo);
                    end;
                    PreviousNo := Line."Document No.";
                end;
            until Line.Next() = 0;
    end;

    local procedure SelectDays(Request: JsonObject; var TempDetail: Record "Time Sheet Detail" temporary; var Dates: List of [Date]; var Skipped: JsonArray; var Warnings: JsonArray; Lock: Boolean)
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Waiting: Record "Job Journal Line";
        Usage: Record "TS Usage Line ori";
        StartDate: Date;
        EndDate: Date;
        Value: JsonToken;
        SkippedDay: JsonObject;
        Warning: JsonObject;
    begin
        if Request.Get('startingDate', Value) then
            Evaluate(StartDate, Value.AsValue().AsText(), 9);
        if Request.Get('endingDate', Value) then
            Evaluate(EndDate, Value.AsValue().AsText(), 9);
        if Request.Get('timeSheetNo', Value) then
            Header.SetRange("No.", Value.AsValue().AsText());
        if Request.Get('resourceNo', Value) then
            Header.SetRange("Resource No.", Value.AsValue().AsText());
        Header.SetLoadFields("No.", "Resource No.");
        if Lock then begin
            Header.LockTable();
            Detail.LockTable();
        end;
        if Header.FindSet() then
            repeat
                Line.SetRange("Time Sheet No.", Header."No.");
                Line.SetRange(Type, Line.Type::Job);
                Line.SetRange(Status, Line.Status::Approved);
                Line.SetRange(Posted, false);
                if Request.Get('projectNo', Value) then
                    Line.SetRange("Job No.", Value.AsValue().AsText());
                if Request.Get('taskNo', Value) then
                    Line.SetRange("Job Task No.", Value.AsValue().AsText());
                Line.SetLoadFields("Time Sheet No.", "Line No.", "Job No.", "Job Task No.", Type, Status, Posted);
                if Line.FindSet() then
                    repeat
                        Detail.SetRange("Time Sheet No.", Line."Time Sheet No.");
                        Detail.SetRange("Time Sheet Line No.", Line."Line No.");
                        Detail.SetRange(Posted, false);
                        Detail.SetFilter(Quantity, '<>0');
                        Detail.SetRange(Date);
                        if (StartDate <> 0D) or (EndDate <> 0D) then begin
                            if EndDate = 0D then
                                EndDate := DMY2Date(31, 12, 9999);
                            Detail.SetRange(Date, StartDate, EndDate);
                        end;
                        if Detail.FindSet() then
                            repeat
                                if Detail.GetMaxQtyToPost() <> 0 then begin
                                    Waiting.Reset();
                                    Waiting.SetCurrentKey("Time Sheet No.", "Time Sheet Line No.", "Time Sheet Date");
                                    Waiting.SetRange("Time Sheet No.", Detail."Time Sheet No.");
                                    Waiting.SetRange("Time Sheet Line No.", Detail."Time Sheet Line No.");
                                    Waiting.SetRange("Time Sheet Date", Detail.Date);
                                    if Waiting.FindFirst() then begin
                                        SkippedDay := LineJson(Waiting);
                                        SkippedDay.Add('reason', DuplicateTxt);
                                        Skipped.Add(SkippedDay);
                                    end else begin
                                        TempDetail := Detail;
                                        TempDetail.Insert();
                                        AddDate(Dates, Detail.Date);
                                    end;
                                end;
                            until Detail.Next() = 0;
                    until Line.Next() = 0;
                Usage.SetRange("Time Sheet No.", Header."No.");
                Usage.SetRange(Status, Usage.Status::Approved);
                if not Usage.IsEmpty() then begin
                    Clear(Warning);
                    Warning.Add('timeSheetNo', Header."No.");
                    Warning.Add('message', UsageTxt);
                    Warnings.Add(Warning);
                end;
            until Header.Next() = 0;
    end;

    local procedure AddDate(var Dates: List of [Date]; NewDate: Date)
    var
        Index: Integer;
    begin
        if Dates.Contains(NewDate) then
            exit;
        for Index := 1 to Dates.Count() do
            if NewDate < Dates.Get(Index) then begin
                Dates.Insert(Index, NewDate);
                exit;
            end;
        Dates.Add(NewDate);
    end;

    local procedure SuggestDay(Batch: Record "Job Journal Batch"; Detail: Record "Time Sheet Detail"): Record "Job Journal Line"
    var
        JournalLine: Record "Job Journal Line";
        Header: Record "Time Sheet Header";
        SuggestLines: Report "Suggest Job Jnl. Lines";
        Context: Codeunit "TS Journal Context ori";
    begin
        JournalLine."Journal Template Name" := Batch."Journal Template Name";
        JournalLine."Journal Batch Name" := Batch.Name;
        JournalLine."Time Sheet No." := Detail."Time Sheet No.";
        JournalLine."Time Sheet Line No." := Detail."Time Sheet Line No.";
        JournalLine."Time Sheet Date" := Detail.Date;
        Context.SetSource(JournalLine);
        // Constrain the standard report to the requested source so an unrelated invalid sheet cannot stop it or be blamed for it.
        Header.Get(Detail."Time Sheet No.");
        SuggestLines.InitParameters(JournalLine, ExactFilter(Header."Resource No."), ExactFilter(Detail."Job No."), ExactFilter(Detail."Job Task No."), Detail.Date, Detail.Date);
        SuggestLines.UseRequestPage(false);
        SuggestLines.RunModal();
        JournalLine.SetRange("Journal Template Name", Batch."Journal Template Name");
        JournalLine.SetRange("Journal Batch Name", Batch.Name);
        JournalLine.SetRange("Time Sheet No.", Detail."Time Sheet No.");
        JournalLine.SetRange("Time Sheet Line No.", Detail."Time Sheet Line No.");
        JournalLine.SetRange("Time Sheet Date", Detail.Date);
        JournalLine.FindLast();
        Context.SetSource(JournalLine);
        exit(JournalLine);
    end;

    local procedure ExactFilter(Value: Text[20]) Filter: Code[1024]
    begin
        // Quote the value so filter operators in a code are matched literally.
        Filter := CopyStr('''' + Value.Replace('''', '''''') + '''', 1, MaxStrLen(Filter));
    end;

    local procedure ApplyLineType(var Line: Record "Job Journal Line"; var Warnings: JsonArray)
    var
        Planning: Record "Job Planning Line";
        Warning: JsonObject;
    begin
        if Line."Job Planning Line No." <> 0 then begin
            Warning := LineJson(Line);
            Warning.Add('message', LinkedTxt);
            Warnings.Add(Warning);
        end else
            if Line.Chargeable then begin
                Line.Validate("Line Type", Line."Line Type"::Billable);
                Planning.SetRange("Job No.", Line."Job No.");
                Planning.SetRange("Job Task No.", Line."Job Task No.");
                Planning.SetRange(Type, Planning.Type::Resource);
                Planning.SetRange("No.", Line."No.");
                Planning.SetFilter("Line Type", '%1|%2', Planning."Line Type"::Billable, Planning."Line Type"::"Both Budget and Billable");
                if not Planning.IsEmpty() then begin
                    Warning := LineJson(Line);
                    Warning.Add('message', BillableTxt);
                    Warnings.Add(Warning);
                end;
            end;
        if Line."Document No." = '' then begin
            Warning := LineJson(Line);
            Warning.Add('message', BlankDocumentTxt);
            Warnings.Add(Warning);
        end;
    end;

    /// <summary>Serializes a suggested line, including source, prices and dimensions for parity checks.</summary>
    procedure LineJson(Line: Record "Job Journal Line") Result: JsonObject
    begin
        Result.Add('journalTemplate', Line."Journal Template Name");
        Result.Add('journalBatch', Line."Journal Batch Name");
        Result.Add('lineNo', Line."Line No.");
        Result.Add('timeSheetNo', Line."Time Sheet No.");
        Result.Add('timeSheetLineNo', Line."Time Sheet Line No.");
        Result.Add('date', Format(Line."Time Sheet Date", 0, 9));
        Result.Add('postingDate', Format(Line."Posting Date", 0, 9));
        Result.Add('resourceNo', Line."No.");
        Result.Add('projectNo', Line."Job No.");
        Result.Add('taskNo', Line."Job Task No.");
        Result.Add('quantity', Line.Quantity);
        Result.Add('unitOfMeasureCode', Line."Unit of Measure Code");
        Result.Add('currencyCode', Line."Currency Code");
        Result.Add('totalCostLCY', Line."Total Cost (LCY)");
        Result.Add('totalPriceLCY', Line."Total Price (LCY)");
        Result.Add('unitCost', Line."Unit Cost");
        Result.Add('unitPrice', Line."Unit Price");
        Result.Add('totalCost', Line."Total Cost");
        Result.Add('totalPrice', Line."Total Price");
        Result.Add('chargeable', Line.Chargeable);
        Result.Add('lineType', Line."Line Type".Names().Get(Line."Line Type".Ordinals().IndexOf(Line."Line Type".AsInteger())));
        Result.Add('documentNo', Line."Document No.");
        Result.Add('planningLineNo', Line."Job Planning Line No.");
        Result.Add('dimensions', Dimensions(Line."Dimension Set ID"));
        Result.Add('shortcutDimension1Code', Line."Shortcut Dimension 1 Code");
        Result.Add('shortcutDimension2Code', Line."Shortcut Dimension 2 Code");
        Result.Add('description', Line.Description);
    end;

    /// <summary>Returns dimension values that remain meaningful after preview rollback discards a set ID.</summary>
    procedure Dimensions(DimensionSetId: Integer) Result: JsonObject
    var
        DimensionEntry: Record "Dimension Set Entry";
    begin
        DimensionEntry.SetRange("Dimension Set ID", DimensionSetId);
        DimensionEntry.SetLoadFields("Dimension Set ID", "Dimension Code", "Dimension Value Code");
        if DimensionEntry.FindSet() then
            repeat
                Result.Add(DimensionEntry."Dimension Code", DimensionEntry."Dimension Value Code");
            until DimensionEntry.Next() = 0;
    end;

}
