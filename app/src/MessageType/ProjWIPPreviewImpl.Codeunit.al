namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.WIP;

/// <summary>Implements the version 1 Projects.WIP.PreviewPost contract (#183): native WIP posting simulated and rolled back.</summary>
codeunit 70013490 "Proj. WIP Preview Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;
    /// <summary>Checks company enablement and native read permission; never posting-gated.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Gate: Codeunit "Projects Gate ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.WIP.PreviewPost") then
            exit(false);
        exit(Gate.IsEnabled(Database::Job, false) and Gate.IsEnabled(Database::"Job WIP Entry", false) and Gate.IsEnabled(Database::"Job WIP G/L Entry", false));
    end;
    /// <summary>Returns the native target table for discovery.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Job WIP Entry");
    end;
    /// <summary>Describes this operation in the session language.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Previews posting of calculated project WIP to the general ledger without leaving changes.', Comment = 'is-IS=Forskoðar bókun fyrir verk í vinnslu í fjárhag án varanlegra breytinga.';
    begin
        exit(DescriptionLbl);
    end;
    /// <summary>Provides localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, job, work in progress, WIP, post, preview', Comment = 'is-IS=verkefni, verkefnis, verk í vinnslu, VÍV, bóka, forskoðun';
    begin
        exit(KeywordsLbl);
    end;
    /// <summary>Distinguishes this operation during discovery.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit(GetDescription());
    end;
    /// <summary>Declares the outbound read direction.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Outbound);
    end;
    /// <summary>Declares the data-only version 1 envelope.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Subject: JsonObject;
    begin
        Subject.Add('use', 'notUsed');
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', true);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        exit(true);
    end;
    /// <summary>Declares the target keys.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Target.Add(Contract.TargetEntry('data.projectNo', 'project no.', 'The exact native project number.'));
        exit(true);
    end;
    /// <summary>Declares the same parameters as Projects.WIP.Post, without expectedCount.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
    begin
        Parameters := Contract.Parameters('WIP', 'PreviewPost', false);
        exit(true);
    end;
    /// <summary>Declares the simulated result.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Fields: JsonArray;
    begin
        AddField(Fields, 'status', 'string', 'Success after the simulated native posting completed and was rolled back.');
        AddField(Fields, 'preview', 'boolean', 'Always true: nothing was saved.');
        AddField(Fields, 'projectNo', 'string', 'The project.');
        AddField(Fields, 'reverseOnly', 'boolean', 'The reverseOnly value used; false when omitted.');
        AddField(Fields, 'eligibleCount', 'integer', 'Calculated WIP entries that Post would post, or posted WIP entries it would reverse when reverseOnly is true.');
        AddField(Fields, 'glEntryCount', 'integer', 'G/L entries the posting would create.');
        AddField(Fields, 'accounts', 'array', 'One row per G/L account: accountNo, name and amount (net total).');
        AddField(Fields, 'simulatedGLEntries', 'array', 'Simulated G/L rows: accountNo, postingDate, documentNo, description, amount. No entry or register numbers: they are not saved.');
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    local procedure AddField(var Fields: JsonArray; Name: Text; FieldType: Text; Description: Text)
    var
        Field: JsonObject;
    begin
        Field.Add('name', Name);
        Field.Add('type', FieldType);
        Field.Add('description', Description);
        Fields.Add(Field);
    end;
    /// <summary>Declares contract and native validation failures.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        CodeContract: Codeunit "Msg Contract Mgt ori";
        Contract: Codeunit "Projects Contract ori";
    begin
        Errors := Contract.Errors();
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The project in projectNo does not exist.', 'Check projectNo with Data.Records.Get.'));
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'Without reverseOnly: the project has no calculated WIP. With reverseOnly true: the project has no posted WIP entry eligible for reversal, or it has completed WIP, which cannot be reversed.', 'Without calculated WIP, run Projects.WIP.Calculate first. With reverseOnly true, read the posted WIP entries with Projects.WIP.Get.'));
        Contract.AddUnknownKey(Errors, true);
        exit(true);
    end;
    /// <summary>Documents the read effect: every simulated write is rolled back.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'read');
        Effect.Add('changes', 'None. Runs the native Post WIP to G/L posting and rolls back every WIP, ledger, register and number series change.');
        Effect.Add('idempotent', true);
        exit(true);
    end;
    /// <summary>No additional app-specific meter is declared.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;
    /// <summary>Points to the posting step.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Related.Add(Contract.RelatedEntry('Projects.WIP.Calculate', 'Calculate WIP before the preview.'));
        Related.Add(Contract.RelatedEntry('Projects.WIP.Post', 'Post the previewed WIP.'));
        exit(true);
    end;
    /// <summary>No additional workflow chapter is declared.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        exit(false);
    end;
    /// <summary>Provides a request example with its answer.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
        TitleTxt: Label 'Preview the WIP posting before Projects.WIP.Post; nothing is saved', Locked = true;
        RequestTxt: Label '{"projectNo":"PROJECT-001","postingDate":"2026-10-31","documentNo":"WIP-2026-10"}', Locked = true;
        ResponseTxt: Label '{"status":"Success","preview":true,"projectNo":"PROJECT-001","reverseOnly":false,"eligibleCount":2,"glEntryCount":4,"accounts":[{"accountNo":"ACCOUNT-01","name":"Applied project costs","amount":-3400},{"accountNo":"ACCOUNT-02","name":"WIP project costs","amount":1000},{"accountNo":"ACCOUNT-03","name":"Recognized project costs","amount":2400}],"simulatedGLEntries":[{"accountNo":"ACCOUNT-01","postingDate":"2026-10-31","documentNo":"WIP-2026-10","description":"WIP PROJECT-001","amount":-3400},{"accountNo":"ACCOUNT-02","postingDate":"2026-10-31","documentNo":"WIP-2026-10","description":"WIP PROJECT-001","amount":3400},{"accountNo":"ACCOUNT-03","postingDate":"2026-10-31","documentNo":"WIP-2026-10","description":"Recognition PROJECT-001","amount":2400},{"accountNo":"ACCOUNT-02","postingDate":"2026-10-31","documentNo":"WIP-2026-10","description":"Recognition PROJECT-001","amount":-2400}]}', Locked = true;
    begin
        exit(Contract.AddExample(Examples, 'Projects.WIP.PreviewPost', TitleTxt, RequestTxt, ResponseTxt));
    end;
    /// <summary>Provides localized operation help.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    var
        OverviewLbl: Label 'Previews Post WIP to G/L for one project: the G/L entries and account totals Projects.WIP.Post would create, with every change rolled back.', Locked = true;
    begin
        Overview := OverviewLbl;
        exit(true);
    end;
    /// <summary>Documents selection and rollback.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Uses the same selection and native posting validation as Projects.WIP.Post, then rolls everything back. Not posting-gated; the caller still needs the native rights the simulated posting uses. Without calculated WIP the call returns PreconditionFailed with nextStep Projects.WIP.Calculate. With reverseOnly true calculated WIP is not needed; the call returns PreconditionFailed with nextStep Projects.WIP.Get when no posted WIP entry is eligible for reversal or the project has completed WIP.', Locked = true;
    begin
        Notes := NotesLbl;
        exit(true);
    end;
    /// <summary>Guards licensing and permissions before the rolled-back simulation.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Gate: Codeunit "Projects Gate ori";
        Dispatch: Codeunit "Projects Write ori";
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.WIP.PreviewPost") then
            exit;
        if not Gate.AssertEnabled(Argument, Database::Job, false) then
            exit;
        if not Gate.AssertEnabled(Argument, Database::"Job WIP Entry", false) then
            exit;
        if not Gate.AssertEnabled(Argument, Database::"Job WIP G/L Entry", false) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Dispatch.Execute(Argument, 'WIP', 'PreviewPost');
    end;
}
