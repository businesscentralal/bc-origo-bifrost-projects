namespace Origo.Bifrost.Projects;

using Microsoft.Finance.GeneralLedger.Preview;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;

/// <summary>Validates requests before starting the atomic transfer or rolled-back posting preview.</summary>
codeunit 70013469 "TS Journal Mgt ori"
{
    Access = Internal;

    var
        PermissionTxt: Label 'The caller needs project journal and time sheet rights.', Comment = 'is-IS=Kallandinn þarf heimildir fyrir verkbók og tímaskýrslur.';
        PermissionNextTxt: Label 'Assign PROJ TS POST ori together with BIFROST Read ori.', Comment = 'is-IS=Úthlutaðu PROJ TS POST ori ásamt BIFROST Read ori.';
        InvalidTxt: Label 'Review the named parameter and send its documented type and value.', Comment = 'is-IS=Farðu yfir tilgreint viðfang og sendu skráða gerð þess og gildi.';
        UnknownTxt: Label 'Remove the unknown parameter.', Comment = 'is-IS=Fjarlægðu óþekkta viðfangið.';
        IdentifierTxt: Label 'The parameter does not identify an existing record.', Comment = 'is-IS=Viðfangið auðkennir ekki fyrirliggjandi færslu.';
        IdentifierNextTxt: Label 'Use an existing identifier for the named parameter.', Comment = 'is-IS=Notaðu fyrirliggjandi auðkenni fyrir tilgreint viðfang.';
        WaitingLinesTxt: Label 'The journal batch has lines waiting to be posted. Posting into it would block their document numbers, so nothing was posted and no number was used.', Comment = 'is-IS=Verkbókin er með línur sem bíða bókunar. Bókun í hana myndi loka fyrir fylgiskjalsnúmer þeirra og því var ekkert bókað og ekkert númer notað.';
        WaitingLinesNextTxt: Label 'Post or delete the waiting lines in that batch, or send a journalBatch without waiting lines.', Comment = 'is-IS=Bókaðu línurnar sem bíða í þeirri bók eða eyddu þeim, eða sendu journalBatch þar sem engar línur bíða.';
        SeriesTxt: Label 'ByDate and Single require a number series on the journal batch.', Comment = 'is-IS=ByDate og Single krefjast númeraraðar á verkbókinni.';
        MethodTxt: Label 'documentNoMethod must be Standard, ByDate or Single.', Comment = 'is-IS=documentNoMethod verður að vera Standard, ByDate eða Single.';
        DatesTxt: Label 'startingDate must be on or before endingDate.', Comment = 'is-IS=startingDate verður að vera á eða fyrir endingDate.';
        ArchivePermissionTxt: Label 'archive=true needs the rights to archive time sheets. Nothing was posted.', Comment = 'is-IS=archive=true krefst heimilda til að setja tímaskýrslur í safn. Ekkert var bókað.';
        ArchivePermissionNextTxt: Label 'Assign PROJ TS POST ori (time sheet archive rights) or send the request without archive.', Comment = 'is-IS=Úthlutaðu PROJ TS POST ori (heimildum til að setja tímaskýrslur í safn) eða sendu beiðnina án archive.';
        RetryTxt: Label 'Review the identified time sheet day or journal batch and correct its setup, then retry.', Comment = 'is-IS=Farðu yfir tilgreindan tímaskýrsludag eða verkbók, leiðréttu uppsetninguna og reyndu aftur.';
        CountNextTxt: Label 'Run Projects.TimeSheet.PreviewPost with the same filters and send the count it returns as expectedCount.', Comment = 'is-IS=Keyrðu Projects.TimeSheet.PreviewPost með sömu síum og sendu fjöldann sem það skilar sem expectedCount.';

    /// <summary>Runs the checks of Post without writing. The confirmation count uses it, so both give the same refusal (#302).</summary>
    procedure ValidatePost(var Argument: Record "Message Argument ori"): Boolean
    var
        Request: JsonObject;
    begin
        Request := Argument.GetRequestJson();
        exit(Validate(Argument, Request, false, true));
    end;

    /// <summary>
    /// True when a numbered batch holds lines waiting to be posted. Their numbers are fixed and standard posting
    /// requires the first number in the batch to be the next in the series, so Post must take no number before them (#298).
    /// </summary>
    procedure HasWaitingLines(Batch: Record "Job Journal Batch"): Boolean
    var
        Line: Record "Job Journal Line";
    begin
        if Batch."No. Series" = '' then
            exit(false);
        Line.SetRange("Journal Template Name", Batch."Journal Template Name");
        Line.SetRange("Journal Batch Name", Batch.Name);
        if Line.FindSet() then
            repeat
                if not Line.EmptyLine() then
                    exit(true);
            until Line.Next() = 0;
        exit(false);
    end;

    /// <summary>Stops a post into a numbered batch with waiting lines; used again once the journal is locked.</summary>
    procedure CheckNoWaitingLines(Batch: Record "Job Journal Batch")
    begin
        if HasWaitingLines(Batch) then
            Error(WaitingLinesTxt);
    end;

    local procedure RespondWaitingLines(var Argument: Record "Message Argument ori"; BatchName: Text)
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, WaitingLinesTxt, 'journalBatch', BatchName, '', WaitingLinesNextTxt);
    end;

    /// <summary>Checks the direct rights needed to suggest and preview standard project journal lines.</summary>
    procedure CanRun(): Boolean
    var
        Header: Record "Time Sheet Header";
        Detail: Record "Time Sheet Detail";
        SheetLine: Record "Time Sheet Line";
        JournalLine: Record "Job Journal Line";
        Batch: Record "Job Journal Batch";
    begin
        exit(Header.ReadPermission() and Detail.ReadPermission() and SheetLine.ReadPermission() and
             Batch.ReadPermission() and JournalLine.ReadPermission() and JournalLine.WritePermission());
    end;

    /// <summary>Runs a validated request and returns source-aware errors without partial journal writes.</summary>
    procedure Execute(var Argument: Record "Message Argument ori"; Preview: Boolean)
    begin
        if not CanRun() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, PermissionTxt, '', '', '', PermissionNextTxt);
            exit;
        end;
        Run(Argument, Preview, false);
    end;

    /// <summary>
    /// One-call Post (#173): the shared selection and standard suggestion of #172, then only the new
    /// selected lines are posted one at a time. All or nothing. A batch without a number series keeps its waiting
    /// lines; a numbered batch with waiting lines is refused (#298).
    /// The caller has checked the posting rights and the legacy journal parameters.
    /// </summary>
    procedure ExecutePost(var Argument: Record "Message Argument ori")
    begin
        Run(Argument, false, true);
    end;

    local procedure Run(var Argument: Record "Message Argument ori"; Preview: Boolean; PostMode: Boolean)
    var
        JournalLine: Record "Job Journal Line";
        Batch: Record "Job Journal Batch";
        Context: Codeunit "TS Journal Context ori";
        Subscriptions: Codeunit "TS Journal Subscribers ori";
        PreviewPosting: Codeunit "Gen. Jnl.-Post Preview";
        Request: JsonObject;
        Response: JsonObject;
        Errors: JsonArray;
        Failure: JsonObject;
        ErrorText: Text;
        Succeeded: Boolean;
        RequestedCount: Integer;
        ActualCount: Integer;
    begin
        Request := Argument.GetRequestJson();
        if not Validate(Argument, Request, Preview, PostMode) then
            exit;
        Context.Initialize(Request, Preview);
        if PostMode then
            Context.SetPostMode();
        JournalLine."Journal Template Name" := CopyStr(Request.GetText('journalTemplate'), 1, MaxStrLen(JournalLine."Journal Template Name"));
        JournalLine."Journal Batch Name" := CopyStr(Request.GetText('journalBatch'), 1, MaxStrLen(JournalLine."Journal Batch Name"));
        Context.SetSource(JournalLine);
        // The captured runner needs a read-only caller. Omit Commit keeps transfer in a test/chain transaction.
        if Database.IsInWriteTransaction() and not Argument."Omit Commit" then
            Commit();
        BindSubscription(Subscriptions);
        ClearLastError();
        if Preview then begin
            PreviewPosting.SetContext(Subscriptions, JournalLine);
            if PreviewPosting.Run() then;
            ErrorText := GetLastErrorText();
            Succeeded := PreviewPosting.IsSuccess();
            // An empty selection needs no posting transaction; the runner can simply finish.
            if not Succeeded then begin
                Response := Context.GetResponse();
                if Response.Contains('created') then
                    Succeeded := (Response.GetInteger('created') = 0) and (Response.GetInteger('existingLineCount') = 0);
            end;
        end else
            if Argument."Omit Commit" then begin
                Codeunit.Run(Codeunit::"TS Journal Runner ori");
                Succeeded := true;
            end else begin
                Succeeded := Codeunit.Run(Codeunit::"TS Journal Runner ori");
                ErrorText := GetLastErrorText();
            end;
        UnbindSubscription(Subscriptions);
        Response := Context.GetResponse();
        if Succeeded then begin
            if Preview then
                Response.Add('entries', Context.GetEntries());
            Argument.SetResponseJson(Response);
        end else
            // A line added between the checks and the journal lock gets the same answer as one that was there before.
            if PostMode and Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch')) and HasWaitingLines(Batch) then
                RespondWaitingLines(Argument, Request.GetText('journalBatch'))
            else begin
                // A wrong expectedCount is no fault of the batch or of a day, so blockingErrors stays empty (#299).
                if Context.GetCountMismatch(RequestedCount, ActualCount) then
                    Argument.RespondWithError("Bifrost Error Code ori"::ConfirmationMismatch, ErrorText, 'expectedCount', Format(RequestedCount, 0, 9), Format(ActualCount, 0, 9), CountNextTxt)
                else begin
                    Argument.RespondWithError("Bifrost Error Code ori"::BusinessCentralError, ErrorText, 'journalBatch', Request.GetText('journalBatch'), '', RetryTxt);
                    Failure := Context.GetSource();
                    Failure.Add('message', ErrorText);
                    Errors.Add(Failure);
                end;
                Response := Argument.GetResponseJson();
                Response.Add('blockingErrors', Errors);
                Argument.SetResponseJson(Response);
            end;
        Context.Reset();
    end;

    local procedure Validate(var Argument: Record "Message Argument ori"; var Request: JsonObject; Preview: Boolean; PostMode: Boolean): Boolean
    var
        Batch: Record "Job Journal Batch";
        JournalTemplateRecord: Record "Job Journal Template";
        PostParts: Codeunit "TS Contract Parts ori";
        Parts: Codeunit "TS Journal Contract ori";
        Input: Codeunit "Projects Input ori";
        Parameters: JsonArray;
        Parameter: JsonToken;
        Allowed: List of [Text];
        ParameterName: Text;
        Value: JsonToken;
        StartDate: Date;
        EndDate: Date;
    begin
        if PostMode then
            PostParts.AddPostParameters(Parameters)
        else
            Parts.AddParameters(Preview, Parameters);
        foreach Parameter in Parameters do
            Allowed.Add(Parameter.AsObject().GetText('name'));
        foreach ParameterName in Request.Keys() do
            if not Allowed.Contains(ParameterName) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::UnknownParameter, UnknownTxt, ParameterName, '', '', UnknownTxt);
                exit(false);
            end;
        if not Input.ValidateRequest(Argument, Request, Parameters, '') then begin
            Input.RespondWithErrors(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, InvalidTxt);
            exit(false);
        end;
        if not Request.Contains('documentNoMethod') then
            Request.Add('documentNoMethod', 'Standard');
        if not (Request.GetText('documentNoMethod') in ['Standard', 'ByDate', 'Single']) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, MethodTxt, 'documentNoMethod', Request.GetText('documentNoMethod'), 'Standard, ByDate, Single', MethodTxt);
            exit(false);
        end;
        if not JournalTemplateRecord.Get(Request.GetText('journalTemplate')) then
            exit(NotFound(Argument, 'journalTemplate'));
        if not Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch')) then
            exit(NotFound(Argument, 'journalBatch'));
        if (Batch."No. Series" = '') and (Request.GetText('documentNoMethod') <> 'Standard') then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, SeriesTxt, 'documentNoMethod', '', '', SeriesTxt);
            exit(false);
        end;
        if Request.Get('startingDate', Value) then
            Evaluate(StartDate, Value.AsValue().AsText(), 9);
        if Request.Get('endingDate', Value) then
            Evaluate(EndDate, Value.AsValue().AsText(), 9);
        if (StartDate <> 0D) and (EndDate <> 0D) and (StartDate > EndDate) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, DatesTxt, 'endingDate', '', '', DatesTxt);
            exit(false);
        end;
        if not ValidateIdentifiers(Argument, Request) then
            exit(false);
        if PostMode then
            exit(ValidatePostPreconditions(Argument, Request, Batch));
        exit(true);
    end;

    local procedure ValidatePostPreconditions(var Argument: Record "Message Argument ori"; Request: JsonObject; Batch: Record "Job Journal Batch"): Boolean
    var
        NativeMgt: Codeunit "TS Native Mgt ori";
    begin
        // Archive rights are checked before any suggestion, number or posting write, even for an empty selection.
        if Request.Contains('archive') then
            if Request.GetBoolean('archive') and not NativeMgt.CanArchiveSheets() then begin
                Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, ArchivePermissionTxt, 'archive', 'true', '', ArchivePermissionNextTxt);
                exit(false);
            end;
        if HasWaitingLines(Batch) then begin
            RespondWaitingLines(Argument, Request.GetText('journalBatch'));
            exit(false);
        end;
        exit(true);
    end;

    local procedure ValidateIdentifiers(var Argument: Record "Message Argument ori"; Request: JsonObject): Boolean
    var
        Resource: Record Resource;
        Project: Record Job;
        Task: Record "Job Task";
        Header: Record "Time Sheet Header";
        Value: JsonToken;
    begin
        if Request.Get('resourceNo', Value) then
            if not Resource.Get(Value.AsValue().AsText()) then
                exit(NotFound(Argument, 'resourceNo'));
        if Request.Get('projectNo', Value) then
            if not Project.Get(Value.AsValue().AsText()) then
                exit(NotFound(Argument, 'projectNo'));
        if Request.Get('timeSheetNo', Value) then
            if not Header.Get(Value.AsValue().AsText()) then
                exit(NotFound(Argument, 'timeSheetNo'));
        if Request.Get('taskNo', Value) then begin
            Task.SetRange("Job Task No.", Value.AsValue().AsText());
            if Request.Get('projectNo', Value) then
                Task.SetRange("Job No.", Value.AsValue().AsText());
            if Task.IsEmpty() then
                exit(NotFound(Argument, 'taskNo'));
        end;
        exit(true);
    end;

    local procedure NotFound(var Argument: Record "Message Argument ori"; ParameterName: Text): Boolean
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, IdentifierTxt, ParameterName, '', '', IdentifierNextTxt);
        exit(false);
    end;
}
