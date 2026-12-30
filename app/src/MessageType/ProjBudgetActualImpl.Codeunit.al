namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.WIP;

/// <summary>Implements the version 1 Projects.BudgetVsActual.Get contract.</summary>
codeunit 70013525 "Proj. Budget Actual Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;
    /// <summary>Checks company enablement and native table write permission.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Gate: Codeunit "Projects Gate ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.BudgetVsActual.Get") then
            exit(false);
        exit(Gate.IsEnabled(Database::Job, false) and Gate.IsEnabled(Database::"Job Task", false) and Gate.IsEnabled(Database::"Job Planning Line", false) and Gate.IsEnabled(Database::"Job Ledger Entry", false));
    end;
    /// <summary>Returns the native target table for discovery.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::Job);
    end;
    /// <summary>Describes this operation in the session language.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Returns native project totals and posting-task budget versus actual statistics in LCY.', Comment = 'is-IS=Skilar innbyggðum heildarfjárhæðum verkefnis og samanburði áætlunar og rauntalna eftir verkhlutum í heimamynt.';
    begin
        exit(DescriptionLbl);
    end;
    /// <summary>Provides localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, budget, actual, statistics', Comment = 'is-IS=verkefni, áætlun, rauntölur, tölfræði';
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
    /// <summary>Declares the request parameters and nested schemas.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
    begin
        Parameters := Contract.Parameters('BudgetVsActual', 'Get', false);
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
        Field.Add('description', 'The project of the amounts, from projectNo.');
        Fields.Add(Field);
        Clear(Field);
        Field.Add('name', 'currency');
        Field.Add('type', 'string');
        Field.Add('description', 'Always LCY: every amount in the answer is in the local currency of the company.');
        Fields.Add(Field);
        Clear(Field);
        Field.Add('name', 'statistics');
        Field.Add('type', 'object');
        Field.Add('description', 'Amounts of the whole project, also when taskNo is sent. Each of budget, actual, billable and invoiced has resource, item, glAccount and total, each with cost and price.');
        Fields.Add(Field);
        Clear(Field);
        Field.Add('name', 'tasks');
        Field.Add('type', 'array');
        Field.Add('description', 'One entry per posting task, or only the task in taskNo: taskNo and statistics with the same amounts for that task.');
        Fields.Add(Field);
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
        Contract.AddUnknownKey(Errors, true);
        Contract.AddProjectsOff(Errors);
        Contract.AddDomainOff(Errors);
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The project in projectNo does not exist, or taskNo is not a posting task of the project.', 'Send an existing project in projectNo, and an existing posting task number in taskNo or omit taskNo.'));
        exit(true);
    end;
    /// <summary>Documents transactional native writes.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'read');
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
        TitleTxt: Label 'Compare budget and actual for one task', Locked = true;
        RequestTxt: Label '{"projectNo":"PROJECT-001","taskNo":"100"}', Locked = true;
        ResponseTxt: Label '{"status":"Success","projectNo":"PROJECT-001","currency":"LCY","statistics":{"budget":{"resource":{"cost":4000,"price":6000},"item":{"cost":1500,"price":2000},"glAccount":{"cost":0,"price":0},"total":{"cost":5500,"price":8000}},"actual":{"resource":{"cost":2500,"price":3750},"item":{"cost":900,"price":1200},"glAccount":{"cost":0,"price":0},"total":{"cost":3400,"price":4950}},"billable":{"resource":{"cost":4000,"price":6000},"item":{"cost":1500,"price":2000},"glAccount":{"cost":0,"price":0},"total":{"cost":5500,"price":8000}},"invoiced":{"resource":{"cost":2000,"price":3000},"item":{"cost":0,"price":0},"glAccount":{"cost":0,"price":0},"total":{"cost":2000,"price":3000}}},"tasks":[{"taskNo":"100","statistics":{"budget":{"resource":{"cost":4000,"price":6000},"item":{"cost":1500,"price":2000},"glAccount":{"cost":0,"price":0},"total":{"cost":5500,"price":8000}},"actual":{"resource":{"cost":2500,"price":3750},"item":{"cost":900,"price":1200},"glAccount":{"cost":0,"price":0},"total":{"cost":3400,"price":4950}},"billable":{"resource":{"cost":4000,"price":6000},"item":{"cost":1500,"price":2000},"glAccount":{"cost":0,"price":0},"total":{"cost":5500,"price":8000}},"invoiced":{"resource":{"cost":2000,"price":3000},"item":{"cost":0,"price":0},"glAccount":{"cost":0,"price":0},"total":{"cost":2000,"price":3000}}}}]}', Locked = true;
    begin
        exit(Contract.AddExample(Examples, 'Projects.BudgetVsActual.Get', TitleTxt, RequestTxt, ResponseTxt));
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
        NotesLbl: Label 'Read-only native statistics in LCY. Invoiced amounts use the standard BC sign convention. BudgetVsActual returns only posting tasks, so total rows are not double counted.', Comment = 'is-IS=Innbyggð tölfræði í heimamynt, aðeins til lestrar. Reikningsfærðar fjárhæðir nota formerkjareglu BC. BudgetVsActual skilar aðeins bókunarverkhlutum svo samtölur tvíteljist ekki.';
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
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.BudgetVsActual.Get") then
            exit;
        if not Gate.AssertEnabled(Argument, GetFilterTableNo(), false) then
            exit;
        if not Gate.AssertEnabled(Argument, Database::Job, false) then
            exit;
        if not Gate.AssertEnabled(Argument, Database::"Job Ledger Entry", false) then
            exit;
        if not Gate.AssertEnabled(Argument, Database::"Job Planning Line", false) then
            exit;
        if not Gate.AssertEnabled(Argument, Database::"Job Task", false) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Dispatch.Execute(Argument, 'BudgetVsActual', 'Get');
    end;
}
