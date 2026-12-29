namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;

/// <summary>Implements the version 1 Projects.Project.Create contract.</summary>
codeunit 70013505 "Proj. Create Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;
    /// <summary>Checks company enablement and native table write permission.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Gate: Codeunit "Projects Gate ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.Project.Create") then
            exit(false);
        exit(Gate.IsEnabled(Database::"Job", true));
    end;
    /// <summary>Returns the native target table for discovery.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Job");
    end;
    /// <summary>Describes this operation in the session language.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Creates project headers with optional tasks and planning lines. billToCustomerNo is optional at creation, but the project needs a bill-to customer before it can be invoiced.', Comment = 'is-IS=Stofnar nýtt verkefni með valfrjálsum verkhlutum og áætlunarlínum. billToCustomerNo er valfrjálst við stofnun, en verkefnið þarf reikningsviðskiptavin áður en hægt er að reikningsfæra það.';
    begin
        exit(DescriptionLbl);
    end;
    /// <summary>Provides localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, job, task, planning line, create', Comment = 'is-IS=verkefni, verkefnis, verkhluti, áætlunarlína, stofna, nýtt verkefni, stofna verkefni';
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
    begin
        Parameters := Contract.Parameters('Project', 'Create', false);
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
        ResponseField.Add('description', 'The number of the new project, from projectNo.');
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
        Contract.ReplaceEntry(Errors, 'InvalidParameterFormat', CodeContract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'A key has the wrong JSON type, length, date or enum value; a copy option is sent without copyTasksFrom; or fromTaskNo is higher than toTaskNo.', 'Use the declared parameter schema; send the copy options only with copyTasksFrom, and a fromTaskNo that is not higher than toTaskNo.'));
        Contract.AddUnknownKey(Errors, false);
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'copyTasksFrom, billToCustomerNo, currencyCode or tasks.taskNo with operation Update names a record that does not exist.', 'Send an existing record in the key named by parameter.'));
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'tasks sends the same new task number twice, or the Projects domain of this type is turned off for this company. Nothing was written.', 'Send each new task number once. Ask an administrator to turn the domain on in Projects Setup.'));
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'The project would start after it ends, or Projects is turned off for this company. Nothing was written.', 'Send startingDate and endingDate in the right order. Enable Projects in Projects Setup.'));
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, 'copyTasksFrom was sent together with tasks.', 'Send either copyTasksFrom or tasks; copy first and then call Projects.Task.Create, or create with tasks and then call Projects.Task.CopyFrom.'));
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
    /// <summary>Provides a minimal request example.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Example: JsonObject;
        Request: JsonObject;
    begin
        Examples.Add(Contract.Example('Projects.Project.Create', '{"type":"Projects.Project.Create","version":"1.0","data":{"projectNo":"XPROJECT","billToCustomerNo":"XCUSTOMER","description":"Example project"}}', '{"status":"Success","projectNo":"XPROJECT"}'));
        Request.Add('projectNo', 'PROJECT-002');
        Request.Add('description', 'Copy of the standard installation project');
        Request.Add('copyTasksFrom', 'PROJECT-001');
        Request.Add('fromTaskNo', '1000');
        Request.Add('toTaskNo', '1999');
        Request.Add('copyPlanningLines', true);
        Request.Add('planningLineType', 'Budget');
        Example.Add('data', Request);
        Examples.Add(Example);
        exit(true);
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
        NotesLbl: Label 'billToCustomerNo is optional on Create: a project is created without it, but it needs a bill-to customer before it can be invoiced (Business Central checks this when invoicing), so set it early; see the example. Only supplied fields change. Nested records default to Create; operation Update explicitly changes an existing task or planning line. All changes roll back on a native error. No time sheets are processed. Send copyTasksFrom with an existing project number to copy its tasks into the new project, as the Copy Project Tasks action does; fromTaskNo and toTaskNo limit the task range. Planning lines are copied only when copyPlanningLines is true; copyPrices, copyQuantity and planningLineType then apply, and copyDimensions applies to the tasks. copyTasksFrom cannot be combined with tasks, and the copy options need copyTasksFrom.', Comment = 'is-IS=billToCustomerNo er valfrjálst við Create: verkefni er stofnað án þess, en það þarf reikningsviðskiptavin áður en hægt er að reikningsfæra það (Business Central athugar það við reikningsfærslu), svo stilltu hann snemma; sjá dæmið. Aðeins innsendar upplýsingar breytast. Innfelldar færslur eru sjálfgefið stofnaðar; aðgerðin Update breytir fyrirliggjandi verkhluta eða áætlunarlínu. Allar breytingar eru afturkallaðar við innbyggða villu. Tímaskýrslur eru ekki unnar. Sendu copyTasksFrom með númeri fyrirliggjandi verkefnis til að afrita verkhluta þess í nýja verkefnið, eins og aðgerðin Afrita verkhluta gerir; fromTaskNo og toTaskNo afmarka bil verkhluta. Áætlunarlínur eru aðeins afritaðar þegar copyPlanningLines er true; copyPrices, copyQuantity og planningLineType gilda þá og copyDimensions gildir um verkhluta. Ekki er hægt að nota copyTasksFrom með tasks og afritunarvalkostirnir krefjast copyTasksFrom.';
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
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.Project.Create") then
            exit;
        if not Gate.AssertEnabled(Argument, GetFilterTableNo(), true) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Dispatch.Execute(Argument, 'Project', 'Create');
    end;
}
