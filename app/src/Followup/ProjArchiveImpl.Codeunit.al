namespace Origo.Bifrost.Projects;

using Microsoft.Projects.Project.Archive;
using Origo.Bifrost;

/// <summary>Exposes the Projects.Project.Archive message and its localized read-only contract.</summary>
codeunit 70013539 "Proj. Archive Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    /// <summary>Checks company enablement and every required native read permission.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Allocation: Codeunit "Projects Archive ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.Project.Archive") then
            exit(false);
        exit(Allocation.IsEnabled(true));
    end;

    /// <summary>Identifies the resource table for discovery.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Job Archive");
    end;

    /// <summary>Returns the localized purpose.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Creates a new native project archive version.', Comment = 'is-IS=Vistar nýja innbyggða útgáfu verkefnis, afrit af verkefni.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, archive, version, task, snapshot', Comment = 'is-IS=verkefni, safn, útgáfa, verkhluti, afrit, afrit af verkefni, vista verkefni';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Returns the localized selection explanation.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit(GetDescription());
    end;

    /// <summary>Declares a read-only outbound message.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Inbound);
    end;

    /// <summary>Declares the version-one JSON request envelope.</summary>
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

    /// <summary>Describes optional exact resource/project selectors.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        DescriptionLbl: Label 'Exact project number.', Comment = 'is-IS=Nákvæmt verkefnisnúmer.';
    begin
        Target.Add(Contract.TargetEntry('data.projectNo', 'projectNo', DescriptionLbl));
        exit(true);
    end;

    /// <summary>Declares every key read by the archive engine.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Allocation: Codeunit "Projects Archive ori";
    begin
        Parameters := Allocation.Parameters(true);
        exit(true);
    end;

    /// <summary>Describes per-resource/per-period response rows.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
        ProjectNoTxt: Label 'Number of the archived project.', Locked = true;
        VersionNoTxt: Label 'Number of the new archive version.', Locked = true;
    begin
        Fields.Add(Contract.Parameter('projectNo', 'string', true, ProjectNoTxt));
        Fields.Add(Contract.Parameter('versionNo', 'integer', true, VersionNoTxt));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Describes stable refusal codes and corrective next steps.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        MissingParameterWhenTxt: Label 'projectNo is missing or empty.', Locked = true;
        MissingParameterNextTxt: Label 'Send the project number in projectNo.', Locked = true;
        InvalidParameterFormatWhenTxt: Label 'projectNo is not a JSON string of at most 20 characters.', Locked = true;
        InvalidParameterFormatNextTxt: Label 'Send projectNo as a string of at most 20 characters.', Locked = true;
        UnknownParameterWhenTxt: Label 'data has a key other than projectNo. Always refused; nothing is archived.', Locked = true;
        UnknownParameterNextTxt: Label 'Remove the key named by parameter.', Locked = true;
        RecordNotFoundWhenTxt: Label 'projectNo does not identify an existing project.', Locked = true;
        RecordNotFoundNextTxt: Label 'Send the number of an existing project.', Locked = true;
        PreconditionFailedWhenTxt: Label 'Archive Projects is set to Never in Jobs Setup, or Jobs Setup does not exist (parameter projectNo).', Locked = true;
        PreconditionFailedNextTxt: Label 'Turn on Archive Projects in Jobs Setup.', Locked = true;
        PermissionDeniedWhenTxt: Label 'The caller lacks the archive permissions or the app setup is off.', Locked = true;
        PermissionDeniedNextTxt: Label 'Ask an administrator for BIFROST Full ori and the native project permissions.', Locked = true;
        BusinessCentralErrorWhenTxt: Label 'Business Central refuses the native archive action. Nothing is archived.', Locked = true;
        BusinessCentralErrorNextTxt: Label 'Correct the reported native error and retry.', Locked = true;
    begin
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, MissingParameterWhenTxt, MissingParameterNextTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, InvalidParameterFormatWhenTxt, InvalidParameterFormatNextTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownParameterWhenTxt, UnknownParameterNextTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, RecordNotFoundWhenTxt, RecordNotFoundNextTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, PreconditionFailedWhenTxt, PreconditionFailedNextTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, PermissionDeniedWhenTxt, PermissionDeniedNextTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, BusinessCentralErrorWhenTxt, BusinessCentralErrorNextTxt));
        exit(true);
    end;

    /// <summary>Declares read-only idempotent behavior.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'write');
        Effect.Add('idempotent', false);
        exit(true);
    end;

    /// <summary>Uses standard Foundation metering.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>No additional related types are required.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    begin
        exit(false);
    end;

    /// <summary>No workflow chapter is required.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Provides a self-contained request example.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Example: JsonObject;
        Request: JsonObject;
    begin
        Request.Add('projectNo', 'PROJECT-001');
        Example.Add('data', Request);
        Examples.Add(Example);
        exit(true);
    end;

    /// <summary>Returns localized operation help.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := GetDescription();
        exit(true);
    end;

    /// <summary>Explains calendar boundaries, scope and allocation quantities.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Archiving requires Archive Projects to be enabled in Jobs Setup. Each successful archive call creates a new version through the native action and commits the isolated operation. Read requests never write; omit versionNo to list versions, or pass a positive versionNo to include its tasks and planning lines. Restoring and deleting archives are not supported.', Comment = 'is-IS=Vistun útgáfu krefst þess að kveikt sé á vistun verkefnaútgáfa í uppsetningu verkefna. Hvert heppnað vistunarkall býr til nýja útgáfu með innbyggðri aðgerð og staðfestir einangruðu aðgerðina. Lesbeiðnir skrifa aldrei; slepptu versionNo til að sýna útgáfur eða sendu jákvætt versionNo til að fá verkhluta og áætlunarlínur útgáfunnar. Endurheimt og eyðing vistaðra útgáfa eru ekki studdar.';
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    /// <summary>Checks effective permissions before licensing and executes the read-only request.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Archive: Codeunit "Projects Archive ori";
        Input: Codeunit "Projects Followup Input ori";
        PermissionsLbl: Label 'Ask an administrator for BIFROST Full ori to archive, or BIFROST Read ori to read archives, and the native project permissions.', Comment = 'is-IS=Biddu kerfisstjóra um BIFROST Full ori til að vista útgáfu eða BIFROST Read ori til að lesa vistaðar útgáfur og innbyggðar verkefnaheimildir.';
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.Project.Archive") then
            exit;
        if not Archive.IsEnabled(true) then begin
            Input.Refuse(Argument, "Bifrost Error Code ori"::PermissionDenied, '', PermissionsLbl);
            exit;
        end;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Archive.Execute(Argument, true);
    end;
}
