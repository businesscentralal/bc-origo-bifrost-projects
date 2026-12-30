namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.WIP;

/// <summary>Implements the version 1 Projects.WIP.Post contract.</summary>
codeunit 70013519 "Proj. WIP Post Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori", "Msg Confirm ori"
{
    Access = Internal;
    /// <summary>Checks company enablement and native table write permission.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Gate: Codeunit "Projects Gate ori";
        PostingGate: Codeunit "Proj. Posting Gate ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.WIP.Post") then
            exit(false);
        exit(Gate.IsEnabled(Database::"Job WIP G/L Entry", true) and PostingGate.HasPostingPermission() and Gate.IsEnabled(Database::Job, true) and Gate.IsEnabled(Database::"Job WIP Entry", false) and Gate.IsEnabled(Database::"Job WIP G/L Entry", false));
    end;
    /// <summary>Returns the native target table for discovery.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Job WIP G/L Entry");
    end;
    /// <summary>Describes this operation in the session language.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Posts calculated project WIP to the general ledger through native BC posting.', Comment = 'is-IS=Bókar reiknuð verk í vinnslu í fjárhag með innbyggðri bókun BC.';
    begin
        exit(DescriptionLbl);
    end;
    /// <summary>Provides localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, job, work in progress, WIP, post', Comment = 'is-IS=verkefni, verkefnis, verk í vinnslu, VÍV, bóka';
    begin
        exit(KeywordsLbl);
    end;
    /// <summary>Distinguishes this operation during discovery.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit(GetDescription());
    end;
    /// <summary>Declares the inbound message direction.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Inbound);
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
    /// <summary>Declares the request parameters and nested schemas.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        ExpectedCountTxt: Label 'expectedCount counts the one project named by projectNo: always 1. Required only when Require Confirmation for Irreversible Messages is enabled in Bifrost Setup; always checked when sent. Preview without a side effect: send the request without expectedCount and read expected.', Locked = true;
    begin
        Parameters := Contract.Parameters('WIP', 'Post', false);
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, ExpectedCountTxt));
        exit(true);
    end;
    /// <summary>Declares the stable success response.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Fields: JsonArray;
        Field: JsonObject;
    begin
        Field.Add('name', 'status');
        Field.Add('type', 'string');
        Field.Add('description', 'Success after the entire native operation succeeds.');
        Fields.Add(Field);
        Clear(Field);
        Field.Add('name', 'projectNo');
        Field.Add('type', 'string');
        Fields.Add(Field);
        Clear(Field);
        Field.Add('name', 'entries');
        Field.Add('type', 'array');
        Fields.Add(Field);
        Clear(Field);
        Field.Add('name', 'glEntries');
        Field.Add('type', 'array');
        Fields.Add(Field);
        AddField(Fields, 'reverseOnly', 'boolean', 'The reverseOnly value used; false when omitted.');
        AddField(Fields, 'eligibleCount', 'integer', 'Calculated WIP entries posted, or posted WIP entries reversed when reverseOnly is true.');
        AddField(Fields, 'glEntryCount', 'integer', 'G/L entries created by this call.');
        AddField(Fields, 'accounts', 'array', 'One row per G/L account posted by this call: accountNo, name and amount (net total).');
        AddField(Fields, 'registers', 'array', 'G/L registers created by this call: registerNo, fromEntryNo and toEntryNo.');
        AddField(Fields, 'registerNo', 'integer', 'Present only when this call created exactly one G/L register.');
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
        Contract.AddUnknownKey(Errors, false);
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'Without reverseOnly: the project has no calculated WIP. With reverseOnly true: the project has no posted WIP entry eligible for reversal, or it has completed WIP, which cannot be reversed. Nothing is posted.', 'Without calculated WIP, run Projects.WIP.Calculate first. With reverseOnly true, read the posted WIP entries with Projects.WIP.Get.'));
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::ConfirmationRequired, 'expectedCount is missing while Bifrost Setup requires confirmation for irreversible operations. Nothing is posted.', 'Send expectedCount with the count in expected: 1 for the project in projectNo.'));
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::ConfirmationMismatch, 'expectedCount is not the number of projects the call would post, which is 1. Nothing is posted.', 'Send expectedCount 1 for the project in projectNo.'));
        exit(true);
    end;
    /// <summary>Documents transactional native writes.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        ExpectedCountUnitTxt: Label 'expectedCount counts the one project named by projectNo, so it is always 1. To read it without a side effect, send the same request without expectedCount while confirmation is enabled and read expected in the ConfirmationRequired answer; nothing is posted.', Locked = true;
    begin
        Effect.Add('effect', 'irreversible');
        Effect.Add('changes', 'Posts the calculated WIP of the project to the general ledger; native field and table triggers run. ' + ExpectedCountUnitTxt);
        Effect.Add('idempotent', false);
        exit(true);
    end;
    /// <summary>No additional app-specific meter is declared.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;
    /// <summary>Points to the calculation, preview and report steps of the WIP cycle.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Related.Add(Contract.RelatedEntry('Projects.WIP.Calculate', 'Calculate WIP before posting.'));
        Related.Add(Contract.RelatedEntry('Projects.WIP.PreviewPost', 'Preview the G/L result without leaving changes.'));
        Related.Add(Contract.RelatedEntry('Projects.WIP.Reverse', 'Reverse posted WIP.'));
        Related.Add(Contract.RelatedEntry('Projects.Report.Get', 'Read wipToGL after posting.'));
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
        TitleTxt: Label 'Post the calculated WIP to the general ledger; run Projects.WIP.PreviewPost first', Locked = true;
        RequestTxt: Label '{"projectNo":"PROJECT-001","postingDate":"2026-10-31","documentNo":"WIP-2026-10","expectedCount":1}', Locked = true;
        ResponseTxt: Label '{"status":"Success","projectNo":"PROJECT-001","entries":[],"glEntries":[{"entryNo":601,"documentNo":"WIP-2026-10","postingDate":"2026-10-31","accountNo":"ACCOUNT-01","balanceAccountNo":"ACCOUNT-02","amount":-3400,"type":"Applied Costs","complete":false,"reversed":false,"glEntryNo":9002},{"entryNo":602,"documentNo":"WIP-2026-10","postingDate":"2026-10-31","accountNo":"ACCOUNT-03","balanceAccountNo":"ACCOUNT-02","amount":2400,"type":"Recognized Costs","complete":false,"reversed":false,"glEntryNo":9004}],"reverseOnly":false,"eligibleCount":2,"glEntryCount":4,"accounts":[{"accountNo":"ACCOUNT-01","name":"Applied project costs","amount":-3400},{"accountNo":"ACCOUNT-02","name":"WIP project costs","amount":1000},{"accountNo":"ACCOUNT-03","name":"Recognized project costs","amount":2400}],"registers":[{"registerNo":77,"fromEntryNo":9001,"toEntryNo":9004}],"registerNo":77}', Locked = true;
    begin
        exit(Contract.AddExample(Examples, 'Projects.WIP.Post', TitleTxt, RequestTxt, ResponseTxt));
    end;
    /// <summary>Provides localized operation help.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := GetDescription();
        exit(true);
    end;
    /// <summary>Documents nested write behavior.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Uses native project WIP validation and posting, as the Post WIP to G/L batch job. Post additionally requires BIFROST Full ori and native business permissions. New G/L entries keep the document number of the calculated WIP entries. Without calculated WIP the call returns PreconditionFailed with nextStep Projects.WIP.Calculate and posts nothing. reverseOnly true only reverses posted WIP marked for reversal, as Projects.WIP.Reverse. The answer lists the G/L registers, entry count and account totals of this call; Projects.Report.Get wipToGL reconciles to them. No licensing setup is changed.', Locked = true;
    begin
        Notes := NotesLbl;
        exit(true);
    end;
    /// <summary>Guards licensing and permissions before transactional execution.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Dispatch: Codeunit "Projects Write ori";
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.WIP.Post") then
            exit;
        if not AssertPermissions(Argument) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Dispatch.Execute(Argument, 'WIP', 'Post');
    end;

    /// <summary>Refuses an empty eligible set before confirmation; expectedCount stays the one project (always 1).</summary>
    procedure GetConfirmCount(var Argument: Record "Message Argument ori"; var Count: Integer; var Summary: Text): Boolean
    var
        WIP: Codeunit "Projects WIP ori";
        Eligible: Integer;
        CountLbl: Label 'project to post WIP for', Comment = 'is-IS=verkefni sem bóka á verk í vinnslu fyrir';
    begin
        Count := 0;
        // Permissions come before the project is read, so a caller without rights never learns whether it exists (#310).
        if not AssertPermissions(Argument) then
            exit(false);
        // Released contract: the count is the one named project. An unknown project is
        // refused later by the request validation, exactly as before #183.
        if WIP.ProjectExists(Argument) then
            if not WIP.ValidatePostRequest(Argument, Eligible) then
                exit(false);
        Summary := CountLbl;
        Count := 1;
        exit(true);
    end;

    local procedure AssertPermissions(var Argument: Record "Message Argument ori"): Boolean
    var
        Gate: Codeunit "Projects Gate ori";
        PostingGate: Codeunit "Proj. Posting Gate ori";
    begin
        if not Gate.AssertEnabled(Argument, GetFilterTableNo(), true) then
            exit(false);
        if not PostingGate.AssertCanPost(Argument) then
            exit(false);
        if not Gate.AssertEnabled(Argument, Database::Job, true) then
            exit(false);
        if not Gate.AssertEnabled(Argument, Database::"Job WIP Entry", false) then
            exit(false);
        exit(Gate.AssertEnabled(Argument, Database::"Job WIP G/L Entry", false));
    end;
}
