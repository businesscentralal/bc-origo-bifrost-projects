namespace Origo.Bifrost.Projects;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Finance.GeneralLedger.Preview;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Posting;
using Microsoft.Projects.Resources.Ledger;
using Microsoft.Projects.TimeSheet;

/// <summary>Scoped standard-report filters and actual posting effects for a single request.</summary>
codeunit 70013486 "TS Journal Subscribers ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;

    [EventSubscriber(ObjectType::Report, Report::"Suggest Job Jnl. Lines", OnBeforeInsertTempTimeSheetLine, '', false, false)]
    local procedure ScopeSuggestionBuffer(JobJournalLine: Record "Job Journal Line"; TimeSheetHeader: Record "Time Sheet Header"; var TempTimeSheetLine: Record "Time Sheet Line" temporary; var SkipLine: Boolean)
    begin
        // BC 28 exposes this buffer event. Filter its later iteration before any journal validation.
        // Do not use SkipLine: the report retains that flag between source lines.
        TempTimeSheetLine.SetRange("Time Sheet No.", JobJournalLine."Time Sheet No.");
        TempTimeSheetLine.SetRange("Line No.", JobJournalLine."Time Sheet Line No.");
        // The report peeks at this temporary date before processing details. Our call selects one day.
        // The persistent header stays unchanged; final numbering still uses each journal posting date.
        TempTimeSheetLine."Time Sheet Starting Date" := JobJournalLine."Time Sheet Date";
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Gen. Jnl.-Post Preview", OnRunPreview, '', false, false)]
    local procedure RunPreview(var Result: Boolean; Subscriber: Variant; RecVar: Variant)
    begin
        Result := Codeunit.Run(Codeunit::"TS Journal Runner ori");
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Jnl.-Post", OnCodeOnBeforeConfirm, '', false, false)]
    local procedure SkipPreviewConfirmation(JobJnlLine: Record "Job Journal Line"; var IsHandled: Boolean)
    var
        Context: Codeunit "TS Journal Context ori";
    begin
        IsHandled := Context.IsPreview();
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Jnl.-Post Batch", OnBeforeJobJnlPostLine, '', false, false)]
    local procedure PostingLine(var JobJournalLine: Record "Job Journal Line")
    var
        Context: Codeunit "TS Journal Context ori";
    begin
        Context.SetSource(JobJournalLine);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Link Usage", OnMatchUsageUnspecifiedOnBeforeConfirm, '', false, false)]
    local procedure PreviewUnlinkedUsage(JobPlanningLine: Record "Job Planning Line"; JobLedgerEntry: Record "Job Ledger Entry"; var Confirmed: Boolean)
    var
        Context: Codeunit "TS Journal Context ori";
    begin
        // Simulate continuing with standard unlinked usage; no planning line is invented.
        // One-call Post (#173) has no user to ask and continues the same way its preview did.
        if Context.IsPreview() or Context.IsPostMode() then
            Confirmed := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Job Planning Line", OnAfterInsertEvent, '', false, false)]
    local procedure PlanningInserted(var Rec: Record "Job Planning Line"; RunTrigger: Boolean)
    var
        Context: Codeunit "TS Journal Context ori";
    begin
        if Rec.IsTemporary() or not Context.IsPreview() then
            exit;
        Context.AddEntry(PlanningJson(Rec));
    end;

    [EventSubscriber(ObjectType::Table, Database::"Job Planning Line", OnAfterModifyEvent, '', false, false)]
    local procedure PlanningModified(var Rec: Record "Job Planning Line"; var xRec: Record "Job Planning Line"; RunTrigger: Boolean)
    var
        Context: Codeunit "TS Journal Context ori";
    begin
        if Rec.IsTemporary() or not Context.IsPreview() then
            exit;
        Context.RefreshPlanningEntry(PlanningJson(Rec));
    end;

    local procedure PlanningJson(Planning: Record "Job Planning Line") Entry: JsonObject
    begin
        Entry.Add('table', 'Job Planning Line');
        Entry.Add('projectNo', Planning."Job No.");
        Entry.Add('taskNo', Planning."Job Task No.");
        Entry.Add('lineNo', Planning."Line No.");
        Entry.Add('resourceNo', Planning."No.");
        Entry.Add('quantity', Planning.Quantity);
        Entry.Add('totalCost', Planning."Total Cost");
        Entry.Add('totalPrice', Planning."Line Amount");
        Entry.Add('lineType', Planning."Line Type".Names().Get(Planning."Line Type".Ordinals().IndexOf(Planning."Line Type".AsInteger())));
    end;

    [EventSubscriber(ObjectType::Table, Database::"Job Ledger Entry", OnAfterInsertEvent, '', false, false)]
    local procedure ProjectEntryInserted(var Rec: Record "Job Ledger Entry"; RunTrigger: Boolean)
    var
        Context: Codeunit "TS Journal Context ori";
        Suggest: Codeunit "TS Journal Suggest ori";
        Entry: JsonObject;
    begin
        if Rec.IsTemporary() or not Context.IsPreview() then
            exit;
        Entry.Add('table', 'Job Ledger Entry');
        Entry.Add('projectNo', Rec."Job No.");
        Entry.Add('taskNo', Rec."Job Task No.");
        Entry.Add('resourceNo', Rec."No.");
        Entry.Add('postingDate', Format(Rec."Posting Date", 0, 9));
        Entry.Add('documentNo', Rec."Document No.");
        Entry.Add('quantity', Rec.Quantity);
        Entry.Add('totalCost', Rec."Total Cost");
        Entry.Add('totalPrice', Rec."Total Price");
        Entry.Add('dimensions', Suggest.Dimensions(Rec."Dimension Set ID"));
        Context.AddEntry(Entry);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Res. Ledger Entry", OnAfterInsertEvent, '', false, false)]
    local procedure ResourceEntryInserted(var Rec: Record "Res. Ledger Entry"; RunTrigger: Boolean)
    var
        Context: Codeunit "TS Journal Context ori";
        Suggest: Codeunit "TS Journal Suggest ori";
        Entry: JsonObject;
    begin
        if Rec.IsTemporary() or not Context.IsPreview() then
            exit;
        Entry.Add('table', 'Res. Ledger Entry');
        Entry.Add('dimensions', Suggest.Dimensions(Rec."Dimension Set ID"));
        Entry.Add('resourceNo', Rec."Resource No.");
        Entry.Add('postingDate', Format(Rec."Posting Date", 0, 9));
        Entry.Add('documentNo', Rec."Document No.");
        Entry.Add('quantity', Rec.Quantity);
        Entry.Add('totalCost', Rec."Total Cost");
        Entry.Add('totalPrice', Rec."Total Price");
        Context.AddEntry(Entry);
    end;

    [EventSubscriber(ObjectType::Table, Database::"G/L Entry", OnAfterInsertEvent, '', false, false)]
    local procedure GLEntryInserted(var Rec: Record "G/L Entry"; RunTrigger: Boolean)
    var
        Context: Codeunit "TS Journal Context ori";
        Suggest: Codeunit "TS Journal Suggest ori";
        Entry: JsonObject;
    begin
        if Rec.IsTemporary() or not Context.IsPreview() then
            exit;
        Entry.Add('table', 'G/L Entry');
        Entry.Add('dimensions', Suggest.Dimensions(Rec."Dimension Set ID"));
        Entry.Add('accountNo', Rec."G/L Account No.");
        Entry.Add('postingDate', Format(Rec."Posting Date", 0, 9));
        Entry.Add('documentNo', Rec."Document No.");
        Entry.Add('amount', Rec.Amount);
        Context.AddEntry(Entry);
    end;
}
