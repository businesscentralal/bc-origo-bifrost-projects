namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Declares the follow-up input, output and refusal contracts.</summary>
codeunit 70013454 "Proj. Follow-up Contract ori"
{
    Access = Internal;
    var
        ProjectLbl: Label 'Project number.', Comment = 'is-IS=Verkefnisnúmer.';
        RequestTaskTxt: Label 'Existing posting task in projectNo that the follow-up work belongs to.', Locked = true;
        ConvertTaskTxt: Label 'With target newTask: number of the new task; omitted, the next unused number after the original task. With target existingTask: existing posting task in the project of the request; omitted, the original task.', Locked = true;
        DescriptionLbl: Label 'Work or part description.', Comment = 'is-IS=Lýsing vinnu eða varahlutar.';
        HoursLbl: Label 'Estimated hours, greater than zero when supplied.', Comment = 'is-IS=Áætlaðar stundir, stærri en núll ef gefnar.';
        DateLbl: Label 'Preferred date as YYYY-MM-DD.', Comment = 'is-IS=Óskadagsetning sem YYYY-MM-DD.';
        UrgencyLbl: Label 'Urgency: low, normal or high. Default normal.', Comment = 'is-IS=Forgangur: low, normal eða high. Sjálfgefið normal.';
        ClientLbl: Label 'Optional idempotency key for this technician, up to 100 characters.', Comment = 'is-IS=Valfrjáls endurtekningarlykill þessa tæknimanns, allt að 100 stafir.';
        ItemsLbl: Label 'Parts requested, each with itemNo or description and positive quantity.', Comment = 'is-IS=Umbeðnir varahlutir, hver með itemNo eða description og jákvætt magn.';
        ItemLbl: Label 'Existing item number, or leave empty for a descriptive planning line.', Comment = 'is-IS=Fyrirliggjandi vörunúmer, eða tómt fyrir lýsandi áætlunarlínu.';
        QtyLbl: Label 'Requested quantity, greater than zero.', Comment = 'is-IS=Umbeðið magn, stærra en núll.';
        PhotosLbl: Label 'Up to 10 own Foundation upload ids. Bytes are retained with the request.', Comment = 'is-IS=Allt að 10 eigin innhleðsluauðkenni Foundation. Innihald er vistað með beiðninni.';
        StatusLbl: Label 'Open, Converted or Rejected.', Comment = 'is-IS=Open, Converted eða Rejected.';
        SkipLbl: Label 'Number to skip, default zero.', Comment = 'is-IS=Fjöldi sem á að sleppa, sjálfgefið núll.';
        TakeLbl: Label 'Number to return, from 1 to 100; default 50.', Comment = 'is-IS=Fjöldi til að skila, frá 1 til 100; sjálfgefið 50.';
        ListResourceLbl: Label 'Technician resource, maximum 20 characters. Managers may use it to filter; omitted lists all requests in their projects. For technicians, omitted means the Resource No. of your Bifröst user setup, otherwise your only time sheet resource. Required when you own more than one and the setup names none. Unlike Help.WhoAmI.Get, a setup resource you do not own is refused.', Locked = true;
        ConvertResourceLbl: Label 'Technician resource for the converted work. Defaults to the resource of the request.', Locked = true;
        IdLbl: Label 'Follow-up request number.', Comment = 'is-IS=Númer eftirfylgnibeiðni.';
        TargetLbl: Label 'newTask or existingTask. The manager decides where work belongs.', Comment = 'is-IS=newTask eða existingTask. Stjórnandi ákveður hvar vinnan á heima.';
        PreviewLbl: Label 'True validates conversion and returns the proposed work without retaining any writes.', Comment = 'is-IS=True sannreynir umbreytingu og skilar fyrirhugaðri vinnu án þess að vista breytingar.';
        ReasonLbl: Label 'Reason for rejecting the open request.', Comment = 'is-IS=Ástæða höfnunar opinnar beiðni.';
        SummaryLbl: Label 'A short description of the result.', Comment = 'is-IS=Stutt lýsing á niðurstöðu.';
        RequestTxt: Label 'The stored request: requestId, projectNo, taskNo, resourceNo, description, estimatedHours, preferredDate (only when set), urgency, status, convertedTaskNo, resourcePlanningLineNo, reason, items (itemNo, description, quantity, planningLineNo) and photos (lineNo, fileName, contentType).', Locked = true;
        ConvertedRequestTxt: Label 'The request after the conversion, or with preview true as it is stored now: requestId, projectNo, taskNo, resourceNo, description, estimatedHours, preferredDate (only when set), urgency, status, convertedTaskNo, resourcePlanningLineNo, reason, items (itemNo, description, quantity, planningLineNo) and photos (lineNo, fileName, contentType).', Locked = true;
        RequestsTxt: Label 'The visible requests, each with requestId, projectNo, taskNo, resourceNo, description, estimatedHours, preferredDate (only when set), urgency, status, convertedTaskNo, resourcePlanningLineNo, reason, items (itemNo, description, quantity, planningLineNo) and photos (lineNo, fileName, contentType). Empty when none match.', Locked = true;
        CreatedTxt: Label 'task (projectNo, taskNo and new, true for a new task) and planningLines (projectNo, taskNo, lineNo, type, lineType, no, description, planningDate, quantity). Only proposed when preview is true.', Locked = true;
        PreviewFieldTxt: Label 'True when the call was a preview and nothing was saved.', Locked = true;
        NextStepsTxt: Label 'Suggested next message types for the caller.', Locked = true;
        RequestMissingParameterWhenTxt: Label 'projectNo, taskNo or description is missing or empty; or an entry of items has no quantity, or neither itemNo nor description.', Locked = true;
        RequestMissingParameterFixTxt: Label 'Send the key named by parameter.', Locked = true;
        RequestInvalidParameterFormatWhenTxt: Label 'A key has the wrong type, length or format; estimatedHours or the quantity of an entry of items is not greater than zero; urgency is not low, normal or high; items has more than 100 entries; or stagingIds has more than 10 entries or an entry that is not an upload id.', Locked = true;
        RequestInvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        RequestUnknownParameterWhenTxt: Label 'data, or an entry of items, has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        RequestUnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        RequestRecordNotFoundWhenTxt: Label 'The project in projectNo, the task in taskNo, the resource in resourceNo, the item in itemNo of an entry of items or an upload in stagingIds does not exist.', Locked = true;
        RequestRecordNotFoundFixTxt: Label 'Send an existing identifier in the key named by parameter.', Locked = true;
        RequestConflictingIdentifiersWhenTxt: Label 'stagingIds has the same upload twice; clientRequestId was already used for another resource; or resourceNo is omitted, you own more than one time sheet resource, and your Bifröst user setup names none of them. The answer lists those resources in expected.', Locked = true;
        RequestConflictingIdentifiersFixTxt: Label 'Send each upload once, and a new clientRequestId for another resource. You own more than one resource. Send resourceNo with one of the listed resources.', Locked = true;
        RequestPermissionDeniedWhenTxt: Label 'You lack the follow-up permissions; you own no resource that uses time sheets; resourceNo names a resource you do not own or that does not use time sheets; resourceNo is omitted and your Bifröst user setup names such a resource; or Projects is turned off for this company.', Locked = true;
        RequestPermissionDeniedFixTxt: Label 'Assign BIFROST Read ori together with PROJ FIELD TECH ori for own requests; managers need BIFROST Full ori, native project rights and responsibility for the project. Fix Resource No. in your Bifröst user setup, or send resourceNo. Enable Projects in Projects Setup.', Locked = true;
        RequestPreconditionFailedWhenTxt: Label 'The project is blocked or completed; the task in taskNo is not a posting task; the call runs inside an uncommitted batch; or the Projects domain of this type is turned off for this company.', Locked = true;
        RequestPreconditionFailedFixTxt: Label 'Use a posting task of an unblocked, unfinished project, or run the call outside an uncommitted batch. Ask an administrator to turn the domain on in Projects Setup.', Locked = true;
        RequestBusinessCentralErrorWhenTxt: Label 'Business Central stops the write with its own error. Nothing was changed.', Locked = true;
        RequestBusinessCentralErrorFixTxt: Label 'Correct the reported Business Central error and retry.', Locked = true;
        ListInvalidParameterFormatWhenTxt: Label 'A key has the wrong type, length or format; status is not Open, Converted or Rejected; skip is not a whole number of zero or more; or take is not a whole number from 1 to 100.', Locked = true;
        ListInvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        ListUnknownParameterWhenTxt: Label 'data has a key this type does not declare. Always refused, with or without strict.', Locked = true;
        ListUnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        ListRecordNotFoundWhenTxt: Label 'The project in projectNo does not exist.', Locked = true;
        ListRecordNotFoundFixTxt: Label 'Send an existing project in projectNo, or omit it.', Locked = true;
        ListConflictingIdentifiersWhenTxt: Label 'You are not a manager, resourceNo is omitted, you own more than one time sheet resource, and your Bifröst user setup names none of them. The answer lists them in expected.', Locked = true;
        ListConflictingIdentifiersFixTxt: Label 'You own more than one resource. Send resourceNo with one of the listed resources.', Locked = true;
        ListPermissionDeniedWhenTxt: Label 'You lack the follow-up permissions; you are not a manager and own no resource that uses time sheets; you are not a manager and resourceNo names a resource that does not exist, is not yours or does not use time sheets; you are not a manager, resourceNo is omitted, and your Bifröst user setup names a resource that is not yours or does not use time sheets; you are a manager, but not of the project in projectNo; or Projects is turned off for this company.', Locked = true;
        ListPermissionDeniedFixTxt: Label 'Assign BIFROST Read ori together with PROJ FIELD TECH ori for own requests; managers need BIFROST Full ori, native project rights and responsibility for the project. Fix Resource No. in your Bifröst user setup, or send resourceNo. Enable Projects in Projects Setup.', Locked = true;
        ListPreconditionFailedWhenTxt: Label 'The Projects domain of this type is turned off for this company.', Locked = true;
        ListPreconditionFailedFixTxt: Label 'Ask an administrator to turn the domain on in Projects Setup.', Locked = true;
        ConvertMissingParameterWhenTxt: Label 'requestId or target is missing, or target is empty.', Locked = true;
        ConvertMissingParameterFixTxt: Label 'Send the key named by parameter.', Locked = true;
        ConvertInvalidParameterFormatWhenTxt: Label 'requestId, target, taskNo, resourceNo or preview has the wrong type, length or format, or target is not newTask or existingTask.', Locked = true;
        ConvertInvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        ConvertUnknownParameterWhenTxt: Label 'data has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        ConvertUnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        ConvertRecordNotFoundWhenTxt: Label 'The request in requestId or its project does not exist; target is existingTask and the task does not exist in the project; or the resource in resourceNo, or the resource of the request when resourceNo is omitted, does not exist.', Locked = true;
        ConvertRecordNotFoundFixTxt: Label 'Send an existing identifier in the key named by parameter.', Locked = true;
        ConvertConflictingIdentifiersWhenTxt: Label 'target is newTask and the task in taskNo already exists.', Locked = true;
        ConvertConflictingIdentifiersFixTxt: Label 'Send an unused taskNo, omit taskNo, or send target existingTask.', Locked = true;
        ConvertPermissionDeniedWhenTxt: Label 'You lack the rights to change project tasks and planning lines, or the follow-up permissions; you are neither the project manager nor the person responsible for the project of the request; or Projects is turned off for this company.', Locked = true;
        ConvertPermissionDeniedFixTxt: Label 'Managers need BIFROST Full ori, native project rights and responsibility for the project. Enable Projects in Projects Setup.', Locked = true;
        ConvertPreconditionFailedWhenTxt: Label 'The request is not Open; its project is blocked or completed; target is existingTask and the task is not a posting task; the call runs inside an uncommitted batch; or the Projects domain of this type is turned off for this company.', Locked = true;
        ConvertPreconditionFailedFixTxt: Label 'Use an open request on an unblocked, unfinished project and a posting task, or run the call outside an uncommitted batch. Ask an administrator to turn the domain on in Projects Setup.', Locked = true;
        ConvertBusinessCentralErrorWhenTxt: Label 'Business Central stops the conversion with its own error, or the new task number does not belong to the task group of the original task. Nothing was changed.', Locked = true;
        ConvertBusinessCentralErrorFixTxt: Label 'Correct the reported Business Central error, or send an unused taskNo within the task group of the original task.', Locked = true;
        RejectMissingParameterWhenTxt: Label 'requestId or reason is missing, or reason is empty.', Locked = true;
        RejectMissingParameterFixTxt: Label 'Send the key named by parameter.', Locked = true;
        RejectInvalidParameterFormatWhenTxt: Label 'requestId is not a whole number of zero or more, or reason is not text of at most 250 characters.', Locked = true;
        RejectInvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        RejectUnknownParameterWhenTxt: Label 'data has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        RejectUnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        RejectRecordNotFoundWhenTxt: Label 'The request in requestId or its project does not exist.', Locked = true;
        RejectRecordNotFoundFixTxt: Label 'Send the requestId of an existing request.', Locked = true;
        RejectPermissionDeniedWhenTxt: Label 'You lack the rights to change project tasks and planning lines, or the follow-up permissions; you are neither the project manager nor the person responsible for the project of the request; or Projects is turned off for this company.', Locked = true;
        RejectPermissionDeniedFixTxt: Label 'Managers need BIFROST Full ori, native project rights and responsibility for the project. Enable Projects in Projects Setup.', Locked = true;
        RejectPreconditionFailedWhenTxt: Label 'The request is not Open; its project is blocked or completed; the call runs inside an uncommitted batch; or the Projects domain of this type is turned off for this company.', Locked = true;
        RejectPreconditionFailedFixTxt: Label 'Use an open request on an unblocked, unfinished project, or run the call outside an uncommitted batch. Ask an administrator to turn the domain on in Projects Setup.', Locked = true;
        RejectBusinessCentralErrorWhenTxt: Label 'Business Central stops the write with its own error. Nothing was changed.', Locked = true;
        RejectBusinessCentralErrorFixTxt: Label 'Correct the reported Business Central error and retry.', Locked = true;

    /// <summary>Builds the schema for one of the four operations.</summary>
    procedure AddParameters(var Parameters: JsonArray; Operation: Integer)
    var
        Input: Codeunit "Projects Followup Input ori";
        VisitTexts: Codeunit "Proj. Visit Contract ori";
        Children: JsonArray;
        Parameter: JsonObject;
    begin
        case Operation of
            1:
                begin
                    Parameters.Add(Input.Parameter('projectNo', 'string', true, ProjectLbl, 20));
                    Parameters.Add(Input.Parameter('taskNo', 'string', true, RequestTaskTxt, 20));
                    Parameters.Add(Input.Parameter('description', 'string', true, DescriptionLbl, 100));
                    Parameters.Add(Input.Parameter('estimatedHours', 'number', false, HoursLbl, 0));
                    Parameters.Add(Input.Parameter('preferredDate', 'date', false, DateLbl, 0));
                    Parameters.Add(Input.Parameter('urgency', 'string', false, UrgencyLbl, 20));
                    Parameters.Add(Input.Parameter('resourceNo', 'string', false, VisitTexts.ResourceNoText(), 20));
                    Parameters.Add(Input.Parameter('clientRequestId', 'string', false, ClientLbl, 100));
                    Children.Add(Input.Parameter('itemNo', 'string', false, ItemLbl, 20));
                    Children.Add(Input.Parameter('description', 'string', false, DescriptionLbl, 100));
                    Children.Add(Input.Parameter('quantity', 'number', true, QtyLbl, 0));
                    Parameter := Input.Parameter('items', 'array', false, ItemsLbl, 0);
                    Parameter.Add('children', Children);
                    Parameters.Add(Parameter);
                    Parameters.Add(Input.Parameter('stagingIds', 'array', false, PhotosLbl, 0));
                end;
            2:
                begin
                    Parameters.Add(Input.Parameter('projectNo', 'string', false, ProjectLbl, 20));
                    Parameters.Add(Input.Parameter('status', 'string', false, StatusLbl, 20));
                    Parameters.Add(Input.Parameter('resourceNo', 'string', false, ListResourceLbl, 20));
                    Parameters.Add(Input.Parameter('skip', 'integer', false, SkipLbl, 0));
                    Parameters.Add(Input.Parameter('take', 'integer', false, TakeLbl, 0));
                end;
            3:
                begin
                    Parameters.Add(Input.Parameter('requestId', 'integer', true, IdLbl, 0));
                    Parameters.Add(Input.Parameter('target', 'string', true, TargetLbl, 20));
                    Parameters.Add(Input.Parameter('taskNo', 'string', false, ConvertTaskTxt, 20));
                    Parameters.Add(Input.Parameter('resourceNo', 'string', false, ConvertResourceLbl, 20));
                    Parameters.Add(Input.Parameter('preview', 'boolean', false, PreviewLbl, 0));
                end;
            4:
                begin
                    Parameters.Add(Input.Parameter('requestId', 'integer', true, IdLbl, 0));
                    Parameters.Add(Input.Parameter('reason', 'string', true, ReasonLbl, 250));
                end;
        end;
    end;

    /// <summary>Documents the response fields of one operation (1 request, 2 list, 3 convert, 4 reject) (#296).</summary>
    procedure AddResponse(var Response: JsonObject; Operation: Integer)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.ResponseField('status', 'string', 'Success or Error.'));
        if Operation = 2 then
            Fields.Add(Contract.ResponseField('requests', 'array', RequestsTxt))
        else begin
            Fields.Add(Contract.ResponseField('requestId', 'integer', IdLbl));
            Fields.Add(Contract.ResponseField('requestStatus', 'string', StatusLbl));
            if Operation = 3 then begin
                Fields.Add(Contract.ResponseField('request', 'object', ConvertedRequestTxt));
                Fields.Add(Contract.ResponseField('created', 'object', CreatedTxt));
                Fields.Add(Contract.ResponseField('preview', 'boolean', PreviewFieldTxt));
                Fields.Add(Contract.ResponseField('nextSteps', 'array', NextStepsTxt));
            end else
                Fields.Add(Contract.ResponseField('request', 'object', RequestTxt));
        end;
        Fields.Add(Contract.ResponseField('summary', 'string', SummaryLbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
    end;

    /// <summary>Documents the refusals of one operation (1 request, 2 list, 3 convert, 4 reject), one entry per code (#296).</summary>
    procedure AddErrors(var Errors: JsonArray; Operation: Integer)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        case Operation of
            1:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, RequestMissingParameterWhenTxt, RequestMissingParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, RequestInvalidParameterFormatWhenTxt, RequestInvalidParameterFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, RequestUnknownParameterWhenTxt, RequestUnknownParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, RequestRecordNotFoundWhenTxt, RequestRecordNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, RequestConflictingIdentifiersWhenTxt, RequestConflictingIdentifiersFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, RequestPermissionDeniedWhenTxt, RequestPermissionDeniedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, RequestPreconditionFailedWhenTxt, RequestPreconditionFailedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, RequestBusinessCentralErrorWhenTxt, RequestBusinessCentralErrorFixTxt));
                end;
            2:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, ListInvalidParameterFormatWhenTxt, ListInvalidParameterFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, ListUnknownParameterWhenTxt, ListUnknownParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, ListRecordNotFoundWhenTxt, ListRecordNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ListConflictingIdentifiersWhenTxt, ListConflictingIdentifiersFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ListPermissionDeniedWhenTxt, ListPermissionDeniedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, ListPreconditionFailedWhenTxt, ListPreconditionFailedFixTxt));
                end;
            3:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, ConvertMissingParameterWhenTxt, ConvertMissingParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, ConvertInvalidParameterFormatWhenTxt, ConvertInvalidParameterFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, ConvertUnknownParameterWhenTxt, ConvertUnknownParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, ConvertRecordNotFoundWhenTxt, ConvertRecordNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ConvertConflictingIdentifiersWhenTxt, ConvertConflictingIdentifiersFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ConvertPermissionDeniedWhenTxt, ConvertPermissionDeniedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, ConvertPreconditionFailedWhenTxt, ConvertPreconditionFailedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, ConvertBusinessCentralErrorWhenTxt, ConvertBusinessCentralErrorFixTxt));
                end;
            4:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, RejectMissingParameterWhenTxt, RejectMissingParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, RejectInvalidParameterFormatWhenTxt, RejectInvalidParameterFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, RejectUnknownParameterWhenTxt, RejectUnknownParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, RejectRecordNotFoundWhenTxt, RejectRecordNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, RejectPermissionDeniedWhenTxt, RejectPermissionDeniedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, RejectPreconditionFailedWhenTxt, RejectPreconditionFailedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, RejectBusinessCentralErrorWhenTxt, RejectBusinessCentralErrorFixTxt));
                end;
        end;
    end;
}
