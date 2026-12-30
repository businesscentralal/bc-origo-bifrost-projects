namespace Origo.Bifrost.Projects;

using Microsoft.Purchases.Document;
using Origo.Bifrost;

/// <summary>Exposes the dedicated native project operation.</summary>
codeunit 70013531 "Proj. Purchase Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    var
        PermissionLbl: Label 'Ask an administrator for BIFROST Full ori and native purchase/project or inventory posting permissions.', Comment = 'is-IS=Biddu kerfisstjóra um BIFROST Full ori og innbyggðar innkaupa-, verkefna- eða birgðabókunarheimildir.';

    /// <summary>Checks native operation permissions before advertising availability.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Adapter: Codeunit "Projects Purchase ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.PurchaseLine.Link") then
            exit(false);
        exit(Adapter.IsEnabled());
    end;

    /// <summary>Identifies the project filter table.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Purchase Line");
    end;

    /// <summary>Returns the localized native operation purpose.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Links an unposted purchase line to an open project task through native field validation.', Comment = 'is-IS=Tengir óbókaða innkaupalínu við verkhluta opins verkefnis með innbyggðri sannprófun reita.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns matching discovery terms in both supported languages.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, purchase, line, link, task', Comment = 'is-IS=verkefni, innkaup, lína, tenging, verkhluti';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Returns the localized type selection explanation.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit(GetDescription());
    end;

    /// <summary>Declares a inbound native operation.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Inbound);
    end;

    /// <summary>Declares the version-one JSON task envelope.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Subject: JsonObject;
    begin
        Subject.Add('use', 'notUsed');
        Envelope.Add('subject', Subject);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        Envelope.Add('dataRequired', true);
        exit(true);
    end;

    /// <summary>The typed data filters fully describe the target.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        exit(false);
    end;

    /// <summary>Shares the exact runtime parameter declaration.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Adapter: Codeunit "Projects Purchase ori";
    begin
        Parameters := Adapter.Parameters();
        exit(true);
    end;

    /// <summary>Describes the typed native operation result.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
        Field0Lbl: Label 'Whether the native purchase link changed.', Comment = 'is-IS=Hvort innbyggða innkaupatengingin breyttist.';
        Field1Lbl: Label 'The exact updated purchase line identifier.', Comment = 'is-IS=Nákvæmt auðkenni uppfærðu innkaupalínunnar.';
        Field2Lbl: Label 'Linked project number.', Comment = 'is-IS=Tengt verkefnisnúmer.';
        Field3Lbl: Label 'Linked task number.', Comment = 'is-IS=Tengt verkhlutanúmer.';
        DocumentNoTxt: Label 'Number of the purchase document.', Locked = true;
        LineNoTxt: Label 'Line number of the purchase line.', Locked = true;
        PlanningLineNoTxt: Label 'Line number of the linked project planning line; 0 when the purchase line is linked to the task only.', Locked = true;
    begin
        Fields.Add(Contract.Parameter('changed', 'boolean', true, Field0Lbl));
        Fields.Add(Contract.Parameter('systemId', 'guid', true, Field1Lbl));
        Fields.Add(Contract.Parameter('documentNo', 'string', true, DocumentNoTxt));
        Fields.Add(Contract.Parameter('lineNo', 'integer', true, LineNoTxt));
        Fields.Add(Contract.Parameter('projectNo', 'string', true, Field2Lbl));
        Fields.Add(Contract.Parameter('taskNo', 'string', true, Field3Lbl));
        Fields.Add(Contract.Parameter('planningLineNo', 'integer', true, PlanningLineNoTxt));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Documents each error code once: when it occurs and how to correct it.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
        PermissionWhenTxt: Label 'You lack BIFROST Full ori, write permission to purchase lines, or read permission to purchase documents, projects, tasks or planning lines; or Projects is turned off for this company.', Locked = true;
        PermissionFixTxt: Label 'Ask an administrator for BIFROST Full ori and the native purchase and project permissions, and to check that Projects is turned on.', Locked = true;
        MissingWhenTxt: Label 'projectNo or taskNo is missing or empty; or part of the document key is missing: documentType, documentNo and lineNo are all required when systemId is omitted or when any one of them is sent. An incomplete document key is refused even when systemId is sent.', Locked = true;
        FormatWhenTxt: Label 'A key has the wrong type, length or format, or lineNo or planningLineNo is negative.', Locked = true;
        InvalidWhenTxt: Label 'documentType or lineType is not a listed value; lineNo is 0; or the planning line in planningLineNo does not fit the purchase line: another type, another No., Usage Link turned off, or created by the system.', Locked = true;
        InvalidFixTxt: Label 'Send a listed documentType or lineType, or a positive lineNo. For planningLineNo, use a planning line of the task with the same type and No. as the purchase line and Usage Link turned on, or 0 to clear the link. nextStep says what does not fit.', Locked = true;
        NotFoundWhenTxt: Label 'parameter names the value that does not exist: systemId (no such purchase line), documentNo (no such document of that documentType), lineNo (the document exists, the line does not), projectNo (no such project), taskNo (the project exists, the task does not) or planningLineNo (the task has no such planning line).', Locked = true;
        NotFoundFixTxt: Label 'Correct the value named by parameter.', Locked = true;
        ConflictWhenTxt: Label 'systemId and the document key identify two different purchase lines (parameter systemId); or lineType differs from the line type of the planning line in planningLineNo (parameter lineType).', Locked = true;
        ConflictFixTxt: Label 'Send identifiers of one purchase line. Send the lineType of the planning line, or omit lineType.', Locked = true;
        PreconditionWhenTxt: Label 'The project is not Open or is blocked (parameter projectNo); the task is a heading or a total (taskNo); the line is already received, invoiced or returned (lineNo); lineType changes a line that is linked to a planning line and planningLineNo is omitted (planningLineNo); or the Projects domain of this type is turned off (domain).', Locked = true;
        PreconditionFixTxt: Label 'Open or unblock the project with Projects.Project.SetStatus; use a posting task; link before receiving and correct posted lines with a credit memo; send planningLineNo together with lineType; or ask an administrator to turn on the domain in Projects Setup.', Locked = true;
        NativeWhenTxt: Label 'Business Central refuses the link with its own error, for example because the purchase document is released. Nothing is changed.', Locked = true;
        NativeFixTxt: Label 'Correct the reported Business Central error and retry.', Locked = true;
    begin
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::PermissionDenied, PermissionWhenTxt, PermissionFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::MissingParameter, MissingWhenTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, FormatWhenTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::InvalidParameter, InvalidWhenTxt, InvalidFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::RecordNotFound, NotFoundWhenTxt, NotFoundFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::ConflictingIdentifiers, ConflictWhenTxt, ConflictFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::PreconditionFailed, PreconditionWhenTxt, PreconditionFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::BusinessCentralError, NativeWhenTxt, NativeFixTxt);
        Contract.AddUnknownKey(Errors, false);
        exit(true);
    end;

    /// <summary>Declares the operation effect and idempotency.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'write');
        Effect.Add('idempotent', true);
        exit(true);
    end;

    /// <summary>Uses Foundation metering.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>No extra related types are required.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    begin
        exit(false);
    end;

    /// <summary>No extra workflow is required.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Provides a self-contained request and answer example.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Example: JsonObject;
        Envelope: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        TitleLbl: Label 'Native project operation', Comment = 'is-IS=Innbyggð verkefnaaðgerð';
    begin
        Request.Add('projectNo', 'PROJECT-001');
        Request.Add('taskNo', 'TASK-001');
        Request.Add('systemId', '11111111-1111-1111-1111-111111111111');
        Response.Add('changed', true);
        Response.Add('systemId', '11111111-1111-1111-1111-111111111111');
        Response.Add('projectNo', 'PROJECT-001');
        Response.Add('taskNo', 'TASK-001');
        Envelope.Add('type', 'Projects.PurchaseLine.Link');
        Envelope.Add('data', Request);
        Response.Add('status', 'Success');
        Example.Add('title', TitleLbl);
        Example.Add('request', Envelope);
        Example.Add('response', Response);
        Examples.Add(Example);
        exit(true);
    end;

    /// <summary>Returns the localized operation overview.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := GetDescription();
        exit(true);
    end;

    /// <summary>Explains native safety, transaction behavior and exact selectors.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Updates one unposted purchase line; nothing is received, invoiced or posted. Use systemId or the complete documentType/documentNo/lineNo key. If both are provided they must identify the same line. Repeating an unchanged link returns changed false. Received or invoiced lines are refused. Optional planningLineNo must belong to the selected project and task, have the same type and No. as the purchase line and have Usage Link turned on; a planning line that the system created is refused.', Locked = true;
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    /// <summary>Checks effective native rights before licensing and dispatches validated isolated processing.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Adapter: Codeunit "Projects Purchase ori";
        Input: Codeunit "Projects Followup Input ori";
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.PurchaseLine.Link") then
            exit;
        if not IsEnabled() then begin
            Input.Refuse(Argument, "Bifrost Error Code ori"::PermissionDenied, '', PermissionLbl);
            exit;
        end;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Adapter.Execute(Argument);
    end;
}
