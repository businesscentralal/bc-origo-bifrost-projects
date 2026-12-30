namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;

/// <summary>Implements the version 1 Projects.Task.Create contract.</summary>
codeunit 70013507 "Proj. Task Create Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;
    /// <summary>Checks company enablement and native table write permission.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Gate: Codeunit "Projects Gate ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.Task.Create") then
            exit(false);
        exit(Gate.IsEnabled(Database::"Job Task", true));
    end;
    /// <summary>Returns the native target table for discovery.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Job Task");
    end;
    /// <summary>Describes this operation in the session language.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Creates project tasks with optional planning lines.', Comment = 'is-IS=Stofnar nýja verkhluta og valfrjálsar áætlunarlínur.';
    begin
        exit(DescriptionLbl);
    end;
    /// <summary>Provides localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, job, task, planning line, create', Comment = 'is-IS=verkefni, verkefnis, verkhluti, áætlunarlína, stofna, nýja verkhluta';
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
        Target.Add(Contract.TargetEntry('data.taskNo', 'task no.', 'The exact task number within the project.'));
        exit(true);
    end;
    /// <summary>Declares the request parameters and nested schemas.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
    begin
        Parameters := Contract.Parameters('Task', 'Create', false);
        exit(true);
    end;
    /// <summary>Declares the stable success response.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Fields: JsonArray;
        ResponseField: JsonObject;
        ProjectNoTxt: Label 'Number of the project the task was created in.', Locked = true;
        TaskNoTxt: Label 'Number of the created task.', Locked = true;
    begin
        ResponseField.Add('name', 'status');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', 'Success after the entire native operation succeeds.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'projectNo');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', ProjectNoTxt);
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'taskNo');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', TaskNoTxt);
        Fields.Add(ResponseField);
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;
    /// <summary>Declares contract and native validation failures.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        CodeContract: Codeunit "Msg Contract Mgt ori";
        Contract: Codeunit "Projects Contract ori";
    begin
        Errors := Contract.Errors();
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The project in projectNo does not exist.', 'Send an existing project in projectNo.'));
        // Each code is listed once, so the entries below also name the switched-off causes of AddSwitchedOff (#305).
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'taskNo already exists in the project, or the Projects domain of this type is turned off for this company (received names the domain). Nothing was written.', 'Use Projects.Task.Update, or send a new taskNo; for a domain that is turned off, ask an administrator to turn on the domain in Projects Setup.'));
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'Projects is turned off for this company.', 'Ask an administrator to turn on Enabled in Projects Setup.'));
        Contract.AddUnknownKey(Errors, false);
        exit(true);
    end;
    /// <summary>Documents transactional native writes.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'write');
        Effect.Add('changes', 'Project records; native field and table triggers run.');
        Effect.Add('idempotent', false);
        exit(true);
    end;
    /// <summary>No additional app-specific meter is declared.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;
    /// <summary>No additional related types are declared.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    begin
        exit(false);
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
        TitleTxt: Label 'Add a posting task to a project', Locked = true;
        RequestTxt: Label '{"projectNo":"PROJECT-001","taskNo":"100","taskType":"Posting","description":"Electrical work"}', Locked = true;
        ResponseTxt: Label '{"status":"Success","projectNo":"PROJECT-001","taskNo":"100"}', Locked = true;
    begin
        exit(Contract.AddExample(Examples, 'Projects.Task.Create', TitleTxt, RequestTxt, ResponseTxt));
    end;
    /// <summary>Provides localized operation help.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := GetDescription();
        exit(true);
    end;
    /// <summary>Documents nested write behavior.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'Only supplied fields change. Nested records default to Create; operation Update explicitly changes an existing task or planning line. All changes roll back on a native error. After changing the task structure, call Projects.Task.Indent to recalculate indentation and totaling.';
        exit(true);
    end;
    /// <summary>Guards licensing and permissions before transactional execution.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Gate: Codeunit "Projects Gate ori";
        Dispatch: Codeunit "Projects Write ori";
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.Task.Create") then
            exit;
        if not Gate.AssertEnabled(Argument, GetFilterTableNo(), true) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Dispatch.Execute(Argument, 'Task', 'Create');
    end;
}
