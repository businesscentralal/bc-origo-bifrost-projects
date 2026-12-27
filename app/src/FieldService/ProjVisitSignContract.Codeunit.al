namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Discovery schema for the approved visit report and signature operations.</summary>
codeunit 70013465 "Proj. Visit Sign Contract ori"
{
    Access = Internal;
    var
        VisitLbl: Label 'Visit number, or send projectNo, taskNo and date.', Comment = 'is-IS=Númer heimsóknar, eða sendu projectNo, taskNo og date.';
        ProjectLbl: Label 'Project number. Must match visitId when both are sent.', Comment = 'is-IS=Verkefnisnúmer. Verður að samsvara visitId þegar hvort tveggja er sent.';
        TaskLbl: Label 'Task number.', Comment = 'is-IS=Númer verkþáttar.';
        DateLbl: Label 'Visit date in YYYY-MM-DD format.', Comment = 'is-IS=Dagsetning heimsóknar á sniðinu YYYY-MM-DD.';
        SignerLbl: Label 'Name of the customer who signed, up to 100 characters.', Comment = 'is-IS=Nafn viðskiptavinar sem undirritaði, allt að 100 stafir.';
        StagingLbl: Label 'Your staged PNG or JPEG customer signature, at most 5 MiB.', Comment = 'is-IS=PNG- eða JPEG-undirskrift viðskiptavinar í bráðabirgðageymslu þinni, mest 5 MiB.';
        PhotosLbl: Label 'Up to ten staged PNG or JPEG photos. All files are consumed atomically.', Comment = 'is-IS=Allt að tíu PNG- eða JPEG-ljósmyndir í bráðabirgðageymslu. Allar skrár eru teknar í einni færslu.';
        RequestLbl: Label 'Unique request id. Retry the same signature with this id.', Comment = 'is-IS=Einkvæmt auðkenni beiðni. Endurtaktu sömu undirskrift með þessu auðkenni.';
        ResponseLbl: Label 'Visit, usage quantities, recipient, report, summary and next steps.', Comment = 'is-IS=Heimsókn, notkunarmagn, viðtakandi, skýrsla, samantekt og næstu skref.';
        MissingParameterWhenTxt: Label 'visitId is omitted and projectNo, taskNo and date are not all sent.', Locked = true;
        MissingParameterFixTxt: Label 'Send visitId, or projectNo, taskNo and date.', Locked = true;
        SignMissingParameterWhenTxt: Label 'visitId is omitted and projectNo, taskNo and date are not all sent; or signerName, signatureStagingId or clientRequestId is missing or empty.', Locked = true;
        SignMissingParameterFixTxt: Label 'Send visitId, or projectNo, taskNo and date. Send every required signature key.', Locked = true;
        InvalidParameterFormatWhenTxt: Label 'visitId, projectNo, taskNo, date or resourceNo has the wrong type, length or format.', Locked = true;
        InvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        SignInvalidParameterFormatWhenTxt: Label 'visitId, projectNo, taskNo, date or resourceNo has the wrong type, length or format; signerName, signatureStagingId, clientRequestId or photoStagingIds has the wrong type, length or format; there are more than ten photos; or a staged file is not a valid PNG or JPEG image.', Locked = true;
        SignInvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        UnknownParameterWhenTxt: Label 'data has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        UnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        RecordNotFoundWhenTxt: Label 'visitId names no visit; projectNo, taskNo and date match no visit; or the resource in resourceNo does not exist.', Locked = true;
        RecordNotFoundFixTxt: Label 'Send an existing visit or resource.', Locked = true;
        SignRecordNotFoundWhenTxt: Label 'visitId names no visit; projectNo, taskNo and date match no visit; or the resource in resourceNo does not exist; or a staged file in signatureStagingId or photoStagingIds does not exist.', Locked = true;
        SignRecordNotFoundFixTxt: Label 'Send an existing visit or resource. Stage the signature and photos again.', Locked = true;
        ConflictingIdentifiersWhenTxt: Label 'visitId does not match resourceNo, projectNo, taskNo or date; projectNo, taskNo and date match more than one of your visits; or resourceNo is omitted and you own more than one resource, listed in expected.', Locked = true;
        ConflictingIdentifiersFixTxt: Label 'Send one visitId of your own, with a matching resourceNo when you own more than one.', Locked = true;
        SignConflictingIdentifiersWhenTxt: Label 'visitId does not match resourceNo, projectNo, taskNo or date; projectNo, taskNo and date match more than one of your visits; or resourceNo is omitted and you own more than one resource, listed in expected; or clientRequestId was already used with another signer, signature or photos.', Locked = true;
        SignConflictingIdentifiersFixTxt: Label 'Send one visitId of your own, with a matching resourceNo when you own more than one. Use a new clientRequestId for a new signature.', Locked = true;
        PermissionDeniedWhenTxt: Label 'You lack the permissions; the visit belongs to another technician; none of the visits of projectNo, taskNo and date is yours; or resourceNo is not your resource.', Locked = true;
        PermissionDeniedFixTxt: Label 'Assign BIFROST Read ori together with PROJ VISIT ori and use your own visit.', Locked = true;
        SignStateWhenTxt: Label 'The visit is not completed, or is already signed or locked; or the call runs inside another uncommitted transaction. Nothing is written.', Locked = true;
        SignStateFixTxt: Label 'Complete the visit with Projects.Visit.Complete, or read a signed visit with Projects.VisitReport.Get. Run the call outside an uncommitted batch.', Locked = true;
        StatusRespTxt: Label 'Success or Error.', Locked = true;
        PhotoCountRespTxt: Label 'Number of photos stored on the visit.', Locked = true;

    /// <summary>Describes every accepted request key.</summary>
    procedure AddParameters(var Parameters: JsonArray; Sign: Boolean)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        VisitTexts: Codeunit "Proj. Visit Contract ori";
    begin
        Parameters.Add(Contract.Parameter('visitId', 'integer', false, VisitLbl));
        Parameters.Add(Contract.Parameter('projectNo', 'string', false, ProjectLbl));
        Parameters.Add(Contract.Parameter('taskNo', 'string', false, TaskLbl));
        Parameters.Add(Contract.Parameter('date', 'string', false, DateLbl));
        Parameters.Add(Contract.Parameter('resourceNo', 'string', false, VisitTexts.ResourceNoText()));
        if not Sign then
            exit;
        Parameters.Add(Contract.Parameter('signerName', 'string', true, SignerLbl));
        Parameters.Add(Contract.Parameter('signatureStagingId', 'string', true, StagingLbl));
        Parameters.Add(Contract.Parameter('photoStagingIds', 'array', false, PhotosLbl));
        Parameters.Add(Contract.Parameter('clientRequestId', 'string', true, RequestLbl));
    end;

    /// <summary>Describes the compact response.</summary>
    procedure AddResponse(var Response: JsonObject)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.ResponseField('status', 'string', StatusRespTxt));
        Fields.Add(Contract.ResponseField('visit', 'object', ResponseLbl));
        Fields.Add(Contract.ResponseField('usageLines', 'array', ResponseLbl));
        Fields.Add(Contract.ResponseField('photoCount', 'integer', PhotoCountRespTxt));
        Fields.Add(Contract.ResponseField('recipient', 'string', ResponseLbl));
        Fields.Add(Contract.ResponseField('report', 'object', ResponseLbl));
        Fields.Add(Contract.ResponseField('summary', 'string', ResponseLbl));
        Fields.Add(Contract.ResponseField('nextSteps', 'array', ResponseLbl));
        Response.Add('fields', Fields);
    end;

    /// <summary>Documents the refusals of sign-off (Sign true) or of the report read, one entry per code (#283).</summary>
    procedure AddErrors(var Errors: JsonArray; Sign: Boolean)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        if Sign then
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, SignMissingParameterWhenTxt, SignMissingParameterFixTxt))
        else
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, MissingParameterWhenTxt, MissingParameterFixTxt));
        if Sign then
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, SignInvalidParameterFormatWhenTxt, SignInvalidParameterFormatFixTxt))
        else
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, InvalidParameterFormatWhenTxt, InvalidParameterFormatFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownParameterWhenTxt, UnknownParameterFixTxt));
        if Sign then
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, SignRecordNotFoundWhenTxt, SignRecordNotFoundFixTxt))
        else
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, RecordNotFoundWhenTxt, RecordNotFoundFixTxt));
        if Sign then
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, SignConflictingIdentifiersWhenTxt, SignConflictingIdentifiersFixTxt))
        else
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ConflictingIdentifiersWhenTxt, ConflictingIdentifiersFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, PermissionDeniedWhenTxt, PermissionDeniedFixTxt));
        if Sign then
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, SignStateWhenTxt, SignStateFixTxt));
    end;
}
