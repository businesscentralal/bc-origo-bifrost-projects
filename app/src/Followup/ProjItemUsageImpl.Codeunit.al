namespace Origo.Bifrost.Projects;

using Microsoft.Projects.Project.Job;
using Origo.Bifrost;

/// <summary>Exposes the dedicated native project operation.</summary>
codeunit 70013534 "Proj. Item Usage Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    var
        PermissionLbl: Label 'Ask an administrator for BIFROST Full ori and native purchase/project or inventory posting permissions.', Comment = 'is-IS=Biddu kerfisstjóra um BIFROST Full ori og innbyggðar innkaupa-, verkefna- eða birgðabókunarheimildir.';

    /// <summary>Checks native operation permissions before advertising availability.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Adapter: Codeunit "Projects Item Usage ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.ItemUsage.Post") then
            exit(false);
        exit(Adapter.IsEnabled());
    end;

    /// <summary>Identifies the project filter table.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::Job);
    end;

    /// <summary>Returns the localized native operation purpose.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Posts item consumption to an open project task through the native project journal and returns the project ledger entry range.', Comment = 'is-IS=Bókar vörunotkun á verkhluta opins verkefnis í gegnum innbyggða verkefnabók og skilar bili verkefnisfærslna.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns matching discovery terms in both supported languages.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, item, usage, post, consumption', Comment = 'is-IS=verkefni, vara, notkun, bókun, eyðsla';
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

    /// <summary>Names the project the confirmation counts.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Target.Add(Contract.TargetEntry('data.projectNo', 'project no.', 'The exact native number of the open project the item usage is posted to.'));
        exit(true);
    end;

    /// <summary>Shares the exact runtime parameter declaration.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Adapter: Codeunit "Projects Item Usage ori";
    begin
        Parameters := Adapter.Parameters();
        exit(true);
    end;

    /// <summary>Describes the typed native operation result.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
        Field0Lbl: Label 'First native project ledger entry number.', Comment = 'is-IS=Fyrsta innbyggða verkefnisfærslunúmerið.';
        Field1Lbl: Label 'Last native project ledger entry number.', Comment = 'is-IS=Síðasta innbyggða verkefnisfærslunúmerið.';
        Field2Lbl: Label 'The exact native ledger entry numbers returned for the request.', Comment = 'is-IS=Nákvæm innbyggð færslunúmer sem beiðnin skilaði.';
    begin
        Fields.Add(Contract.Parameter('firstEntryNo', 'integer', true, Field0Lbl));
        Fields.Add(Contract.Parameter('lastEntryNo', 'integer', true, Field1Lbl));
        Fields.Add(Contract.Parameter('entryNos', 'array', true, Field2Lbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Lists common refusals and native operation remedies.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        MissingParameterWhenTxt: Label 'projectNo, taskNo or lines is missing or empty, or an entry of lines has no itemNo or no quantity.', Locked = true;
        MissingParameterFixTxt: Label 'Send the key named by parameter.', Locked = true;
        InvalidParameterFormatWhenTxt: Label 'A key of data or of an entry of lines has the wrong type, length or format, or an entry of lines is not an object.', Locked = true;
        InvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        UnknownParameterWhenTxt: Label 'data, or an entry of lines, has a key this type does not declare. Always refused; nothing is posted.', Locked = true;
        UnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        InvalidParameterWhenTxt: Label 'quantity in an entry of lines is zero or negative; serialNo is sent and the quantity is not exactly one base unit; or postingDate is an empty date.', Locked = true;
        InvalidParameterFixTxt: Label 'Send a positive quantity, one base unit for each serialNo, and a real postingDate.', Locked = true;
        RecordNotFoundWhenTxt: Label 'The project in projectNo or the task in taskNo does not exist, or the itemNo, variantCode, locationCode or unitOfMeasureCode of an entry of lines does not exist.', Locked = true;
        RecordNotFoundFixTxt: Label 'Send an existing identifier in the key named by parameter.', Locked = true;
        ConflictingIdentifiersWhenTxt: Label 'binCode in an entry of lines is not a bin of its locationCode.', Locked = true;
        ConflictingIdentifiersFixTxt: Label 'Send a binCode that belongs to locationCode.', Locked = true;
        PreconditionFailedWhenTxt: Label 'The project is not Open or is blocked; the task in taskNo is not a posting task; or the Projects domain of this type is turned off for this company.', Locked = true;
        PreconditionFailedFixTxt: Label 'Change the status with Projects.Project.SetStatus, or send a posting task in taskNo. Ask an administrator to turn the domain on in Projects Setup.', Locked = true;
        PermissionDeniedWhenTxt: Label 'You lack the native project and inventory posting permissions, or Projects is turned off for this company.', Locked = true;
        PermissionDeniedFixTxt: Label 'Ask an administrator for BIFROST Full ori and the native project and inventory posting permissions. Enable Projects in Projects Setup.', Locked = true;
        ConfirmationRequiredTxt: Label 'expectedCount is missing while Bifrost Setup requires confirmation for irreversible operations. Nothing is posted.', Locked = true;
        ConfirmationRequiredFixTxt: Label 'Send expectedCount with the count in expected: 1 for the project in projectNo.', Locked = true;
        ConfirmationMismatchTxt: Label 'expectedCount is not the number of projects the call would post, which is 1. Nothing is posted.', Locked = true;
        ConfirmationMismatchFixTxt: Label 'Send expectedCount 1 for the project in projectNo.', Locked = true;
        NativeTxt: Label 'Business Central stops the posting with its own error, for example a posting setup, inventory, warehouse or item tracking rule. Nothing is posted.', Locked = true;
        NativeFixTxt: Label 'Correct the reported Business Central error and retry.', Locked = true;
    begin
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, MissingParameterWhenTxt, MissingParameterFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, InvalidParameterFormatWhenTxt, InvalidParameterFormatFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownParameterWhenTxt, UnknownParameterFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, InvalidParameterWhenTxt, InvalidParameterFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, RecordNotFoundWhenTxt, RecordNotFoundFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ConflictingIdentifiersWhenTxt, ConflictingIdentifiersFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, PreconditionFailedWhenTxt, PreconditionFailedFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, PermissionDeniedWhenTxt, PermissionDeniedFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConfirmationRequired, ConfirmationRequiredTxt, ConfirmationRequiredFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConfirmationMismatch, ConfirmationMismatchTxt, ConfirmationMismatchFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, NativeTxt, NativeFixTxt));
        exit(true);
    end;

    /// <summary>Declares the irreversible posting effect, its count unit and idempotency.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        ChangesTxt: Label 'Posts item consumption to the project through the native project journal: project ledger entries and item ledger entries are created and committed. Resending posts again. expectedCount counts the one project named by projectNo, so it is always 1, whatever the number of lines. To read it without a side effect, send the same request without expectedCount while confirmation is enabled and read expected in the ConfirmationRequired answer; nothing is posted.', Locked = true;
    begin
        Effect.Add('effect', 'irreversible');
        Effect.Add('changes', ChangesTxt);
        Effect.Add('idempotent', false);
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
        Line: JsonObject;
        Values: JsonArray;
        TitleLbl: Label 'Native project operation', Comment = 'is-IS=Innbyggð verkefnaaðgerð';
    begin
        Request.Add('projectNo', 'PROJECT-001');
        Request.Add('taskNo', 'TASK-001');
        Line.Add('itemNo', 'ITEM-001');
        Line.Add('quantity', 1);
        Values.Add(Line);
        Request.Add('lines', Values);
        Request.Add('expectedCount', 1);
        Clear(Values);
        Values.Add(123);
        Response.Add('firstEntryNo', 123);
        Response.Add('lastEntryNo', 123);
        Response.Add('entryNos', Values);
        Envelope.Add('type', 'Projects.ItemUsage.Post');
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
        NotesLbl: Label 'Posting commits the entire successful task and is not idempotent: resending posts again. Every line is validated before native posting begins. A failure rolls back the whole task. Native item tracking, inventory, warehouse and posting-date rules apply. Quantity must be positive; one serial number requires exactly one base unit. postingDate defaults to the work date; documentNo defaults to a task-specific identifier. No pre-existing journal line is edited or deleted. On a project with Apply Usage Link, usage is linked to a matching planning line: the same item, with Usage Link on. A variant or location on the planning line must be the same as on the usage; a planning line without one also matches. The unit of measure may differ; quantities are then compared in the base unit. Usage without a matching planning line is posted and not linked, and no planning line is created, as when the user answers Yes in the Project Journal. If the quantity is larger than the remaining quantity of the matching line, that part is linked and the rest is posted without a link. The answer does not say which part was linked; use Projects.Usage.Get to read the links and Projects.Usage.Link to link an unlinked entry to a planning line.', Locked = true;
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    /// <summary>Checks effective native rights before licensing and dispatches validated isolated processing.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Adapter: Codeunit "Projects Item Usage ori";
        Input: Codeunit "Projects Followup Input ori";
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.ItemUsage.Post") then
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
