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
        SeriesTxt: Label 'ByDate and Single require a number series on the journal batch.', Comment = 'is-IS=ByDate og Single krefjast númeraraðar á verkbókinni.';
        MethodTxt: Label 'documentNoMethod must be Standard, ByDate or Single.', Comment = 'is-IS=documentNoMethod verður að vera Standard, ByDate eða Single.';
        DatesTxt: Label 'startingDate must be on or before endingDate.', Comment = 'is-IS=startingDate verður að vera á eða fyrir endingDate.';
        RetryTxt: Label 'Review the identified time sheet day or journal batch and correct its setup, then retry.', Comment = 'is-IS=Farðu yfir tilgreindan tímaskýrsludag eða verkbók, leiðréttu uppsetninguna og reyndu aftur.';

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
    var
        JournalLine: Record "Job Journal Line";
        Context: Codeunit "TS Journal Context ori";
        Subscriptions: Codeunit "TS Journal Subscribers ori";
        PreviewPosting: Codeunit "Gen. Jnl.-Post Preview";
        Request: JsonObject;
        Response: JsonObject;
        Errors: JsonArray;
        Failure: JsonObject;
        ErrorText: Text;
        Succeeded: Boolean;
    begin
        if not CanRun() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, PermissionTxt, '', '', '', PermissionNextTxt);
            exit;
        end;
        Request := Argument.GetRequestJson();
        if not Validate(Argument, Request, Preview) then
            exit;
        Context.Initialize(Request, Preview);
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
        end else begin
            Argument.RespondWithError("Bifrost Error Code ori"::BusinessCentralError, ErrorText, 'journalBatch', Request.GetText('journalBatch'), '', RetryTxt);
            Response := Argument.GetResponseJson();
            Failure := Context.GetSource();
            Failure.Add('message', ErrorText);
            Errors.Add(Failure);
            Response.Add('blockingErrors', Errors);
            Argument.SetResponseJson(Response);
        end;
        Context.Reset();
    end;

    local procedure Validate(var Argument: Record "Message Argument ori"; var Request: JsonObject; Preview: Boolean): Boolean
    var
        Batch: Record "Job Journal Batch";
        JournalTemplateRecord: Record "Job Journal Template";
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
        Parts.AddParameters(Preview, Parameters);
        foreach Parameter in Parameters do
            Allowed.Add(Parameter.AsObject().GetText('name'));
        foreach ParameterName in Request.Keys() do
            if not Allowed.Contains(ParameterName) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::UnknownParameter, UnknownTxt, ParameterName, '', '', UnknownTxt);
                exit(false);
            end;
        if not Input.ValidateRequest(Argument, Request, Parameters, '') then begin
            Argument.RespondWithCollectedErrors("Bifrost Error Code ori"::InvalidParameterFormat, InvalidTxt);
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
        exit(ValidateIdentifiers(Argument, Request));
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
