namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;

/// <summary>Implements the version 1 Projects.PlanningLine.Create contract.</summary>
codeunit 70013509 "Proj. Plan Create Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;
    /// <summary>Checks company enablement and native table write permission.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Gate: Codeunit "Projects Gate ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.PlanningLine.Create") then
            exit(false);
        exit(Gate.IsEnabled(Database::"Job Planning Line", true));
    end;
    /// <summary>Returns the native target table for discovery.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Job Planning Line");
    end;
    /// <summary>Describes this operation in the session language.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Creates project planning lines.', Comment = 'is-IS=Býr til áætlunarlínur verkefna.';
    begin
        exit(DescriptionLbl);
    end;
    /// <summary>Provides localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, job, task, planning line, create', Comment = 'is-IS=verkefni, verkefnis, verkhluti, áætlunarlína, stofna, áætlunarlínur verkefna';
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
        Target.Add(Contract.TargetEntry('data.lineNo', 'integer', 'The positive native planning line number; optional, the next number in the task is used when omitted (highest existing + 10000, or 10000).'));
        exit(true);
    end;
    /// <summary>Declares the request parameters and nested schemas.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
    begin
        Parameters := Contract.Parameters('PlanningLine', 'Create', false);
        exit(true);
    end;
    /// <summary>Declares the stable success response.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Fields: JsonArray;
        ResponseField: JsonObject;
    begin
        ResponseField.Add('name', 'status');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', 'Success after the entire native operation succeeds.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'projectNo');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', 'The project of the new planning line, from projectNo.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'taskNo');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', 'The task of the new planning line, from taskNo.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'lineNo');
        ResponseField.Add('type', 'integer');
        ResponseField.Add('description', 'The planning line number used, given or assigned.');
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
        Contract.AddUnknownKey(Errors, false);
        Contract.AddProjectsOff(Errors);
        Contract.AddDomainOff(Errors);
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'projectNo or taskNo names a record that does not exist.', 'Send an existing record in the key named by parameter.'));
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
        TitleTxt: Label 'Plan eight hours of a resource on a task', Locked = true;
        RequestTxt: Label '{"projectNo":"PROJECT-001","taskNo":"100","lineType":"Both Budget and Billable","type":"Resource","no":"RESOURCE-001","planningDate":"2026-10-16","quantity":8,"unitCost":50,"unitPrice":75}', Locked = true;
        ResponseTxt: Label '{"status":"Success","projectNo":"PROJECT-001","taskNo":"100","lineNo":10000}', Locked = true;
    begin
        exit(Contract.AddExample(Examples, 'Projects.PlanningLine.Create', TitleTxt, RequestTxt, ResponseTxt));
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
        NotesLbl: Label 'Only supplied fields change. Nested records default to Create; operation Update explicitly changes an existing task or planning line. All changes roll back on a native error. No time sheets are processed.', Comment = 'is-IS=Aðeins innsendar upplýsingar breytast. Innfelldar færslur eru sjálfgefið stofnaðar; aðgerðin Update breytir fyrirliggjandi verkhluta eða áætlunarlínu. Allar breytingar eru afturkallaðar við innbyggða villu. Tímaskýrslur eru ekki unnar.';
    begin
        Notes := NotesLbl;
        exit(true);
    end;
    /// <summary>Guards licensing and permissions before transactional execution.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Gate: Codeunit "Projects Gate ori";
        Dispatch: Codeunit "Projects Write ori";
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.PlanningLine.Create") then
            exit;
        if not Gate.AssertEnabled(Argument, GetFilterTableNo(), true) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Dispatch.Execute(Argument, 'PlanningLine', 'Create');
    end;
}
