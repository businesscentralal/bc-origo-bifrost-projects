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

    /// <summary>Describes the archived project and the new version.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
        ProjectTxt: Label 'The archived project, from projectNo.', Locked = true;
        VersionTxt: Label 'Number of the archived version that this call created.', Locked = true;
    begin
        Fields.Add(Contract.ResponseField('projectNo', 'string', ProjectTxt));
        Fields.Add(Contract.ResponseField('versionNo', 'integer', VersionTxt));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Documents the refusals, one entry per code (#296).</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        MissingParameterWhenTxt: Label 'projectNo is missing or empty.', Locked = true;
        MissingParameterFixTxt: Label 'Send projectNo.', Locked = true;
        InvalidParameterFormatWhenTxt: Label 'projectNo is not text or is longer than 20 characters.', Locked = true;
        InvalidParameterFormatFixTxt: Label 'Send projectNo as text of at most 20 characters.', Locked = true;
        UnknownParameterWhenTxt: Label 'data has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        UnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        RecordNotFoundWhenTxt: Label 'The project in projectNo does not exist.', Locked = true;
        RecordNotFoundFixTxt: Label 'Send the number of an existing project in projectNo.', Locked = true;
        PreconditionFailedWhenTxt: Label 'Archive Projects is Never in Jobs Setup, or Jobs Setup does not exist; or the Projects domain of this type is turned off for this company.', Locked = true;
        PreconditionFailedFixTxt: Label 'Turn on Archive Projects in Jobs Setup. Ask an administrator to turn the domain on in Projects Setup.', Locked = true;
        PermissionDeniedWhenTxt: Label 'You lack BIFROST Full ori or the native permissions to read the project and write its archive, or Projects is turned off for this company.', Locked = true;
        PermissionDeniedFixTxt: Label 'Ask an administrator for BIFROST Full ori and the native project permissions. Enable Projects in Projects Setup.', Locked = true;
        BusinessCentralErrorWhenTxt: Label 'Business Central stops the archiving with its own error. Everything is rolled back.', Locked = true;
        BusinessCentralErrorFixTxt: Label 'Correct the reported Business Central error and retry.', Locked = true;
    begin
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, MissingParameterWhenTxt, MissingParameterFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, InvalidParameterFormatWhenTxt, InvalidParameterFormatFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownParameterWhenTxt, UnknownParameterFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, RecordNotFoundWhenTxt, RecordNotFoundFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, PreconditionFailedWhenTxt, PreconditionFailedFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, PermissionDeniedWhenTxt, PermissionDeniedFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, BusinessCentralErrorWhenTxt, BusinessCentralErrorFixTxt));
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

    /// <summary>Explains the setup requirement and where to read versions.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesTxt: Label 'Archiving requires Archive Projects to be enabled in Jobs Setup. Each successful call creates a new version of the project with its tasks and planning lines through the native action. To list or read archived versions use Projects.ProjectArchive.Get. Restoring and deleting archives are not supported.', Locked = true;
    begin
        Notes := NotesTxt;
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
