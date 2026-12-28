namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Declares the follow-up input, output and refusal contracts.</summary>
codeunit 70013454 "Proj. Follow-up Contract ori"
{
    Access = Internal;
    var
        ProjectLbl: Label 'Project number.', Comment = 'is-IS=Verkefnisnúmer.';
        TaskLbl: Label 'Original or destination task number. A new task number defaults to the next unused number after the original task.', Comment = 'is-IS=Upprunalegur eða nýr verkþáttur. Nýr verkþáttur fær sjálfgefið næsta lausa númer á eftir upprunalegum verkþætti.';
        RequestTaskTxt: Label 'Posting task of the project that the follow-up work relates to.', Locked = true;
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
        RequestFieldTxt: Label 'The request: requestId, projectNo, taskNo, resourceNo, description, estimatedHours, preferredDate when given, urgency, status, convertedTaskNo, resourcePlanningLineNo, reason, items [{itemNo,description,quantity,planningLineNo}] and photos [{lineNo,fileName,contentType}].', Locked = true;
        SummaryLbl: Label 'A short description of the result.', Comment = 'is-IS=Stutt lýsing á niðurstöðu.';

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
                    Parameters.Add(Input.Parameter('taskNo', 'string', false, TaskLbl, 20));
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

    /// <summary>Documents the response fields of one operation.</summary>
    procedure AddResponse(var Response: JsonObject; Operation: Integer)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.ResponseField('status', 'string', 'Success or Error.'));
        if Operation = 2 then
            Fields.Add(Contract.ResponseField('requests', 'array', 'Visible requests, each with the keys of request.'))
        else begin
            Fields.Add(Contract.ResponseField('requestId', 'integer', IdLbl));
            Fields.Add(Contract.ResponseField('requestStatus', 'string', StatusLbl));
            Fields.Add(Contract.ResponseField('request', 'object', RequestFieldTxt));
        end;
        if Operation = 3 then begin
            Fields.Add(Contract.ResponseField('created', 'object', 'task {projectNo,taskNo,new} and planningLines with their native keys; proposed only in preview.'));
            Fields.Add(Contract.ResponseField('preview', 'boolean', PreviewLbl));
            Fields.Add(Contract.ResponseField('nextSteps', 'array', 'Suggested next operations for the caller.'));
        end;
        Fields.Add(Contract.ResponseField('summary', 'string', SummaryLbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
    end;

    /// <summary>Documents the refusals of one operation, once per code.</summary>
    procedure AddErrors(var Errors: JsonArray; Operation: Integer)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        CallerResource: Codeunit "Proj. Caller Resource ori";
        SetupNext: Text;
        ChooseNext: Text;
        OldLanguage: Integer;
        ReqMissingTxt: Label 'projectNo, taskNo or description is missing or empty, or an entry in items has no quantity or neither itemNo nor description.', Locked = true;
        ReqMissingFixTxt: Label 'Send the key named by parameter.', Locked = true;
        ReqFormatTxt: Label 'data is not an object or a key has the wrong type, length or value: estimatedHours must be above zero, preferredDate a YYYY-MM-DD date, urgency low, normal or high, items at most 100 with quantity above zero, stagingIds at most 10 GUIDs and resourceNo text of at most 20 characters.', Locked = true;
        ReqFormatFixTxt: Label 'Correct the key named by parameter.', Locked = true;
        ReqUnknownTxt: Label 'data or an entry in items has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        ReqUnknownFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        ReqNotFoundTxt: Label 'The project (projectNo), task (taskNo), resource (resourceNo), item (items.itemNo) or upload (stagingIds) does not exist.', Locked = true;
        ReqNotFoundFixTxt: Label 'Send an existing value for the key named by parameter.', Locked = true;
        ReqDeniedTxt: Label 'You lack the follow-up or project permissions, the app setup is off, you own no time sheet resource, or the resource in resourceNo or in your Bifröst user setup is not yours.', Locked = true;
        ReqDeniedFixTxt: Label 'Assign BIFROST Read ori and PROJ FIELD TECH ori, or use a resource you own.', Locked = true;
        ReqConflictTxt: Label 'You own several resources and send no resourceNo (expected lists them), a stagingIds value is repeated, or clientRequestId was already used with another resourceNo.', Locked = true;
        ReqConflictFixTxt: Label 'Send each upload once, and a new clientRequestId for new work.', Locked = true;
        ReqPrecondTxt: Label 'The project is blocked or completed (projectNo), the task is not a posting task (taskNo), or the call runs where its own commit is not allowed.', Locked = true;
        ReqPrecondFixTxt: Label 'Use an open project and a posting task, in a call of its own.', Locked = true;
        ReqNativeTxt: Label 'Business Central refuses the insert, or an upload was already consumed. Nothing is written.', Locked = true;
        ReqNativeFixTxt: Label 'Correct the reported error and retry.', Locked = true;
        ListFormatTxt: Label 'data is not an object or a key has the wrong type or value: status must be Open, Converted or Rejected, skip a whole number of 0 or more, take from 1 to 100.', Locked = true;
        ListFormatFixTxt: Label 'Correct the key named by parameter.', Locked = true;
        ListUnknownTxt: Label 'data has a key this type does not declare. Always refused; nothing is read.', Locked = true;
        ListUnknownFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        ListNotFoundTxt: Label 'The project in projectNo does not exist.', Locked = true;
        ListNotFoundFixTxt: Label 'Send an existing project, or omit projectNo.', Locked = true;
        ListDeniedTxt: Label 'You lack the follow-up or project permissions, the app setup is off, you do not manage the project in projectNo, or, for a technician, you own no resource or the resource in resourceNo or your Bifröst user setup is not yours.', Locked = true;
        ListDeniedFixTxt: Label 'Ask for the follow-up permissions, or filter on your own project or resource.', Locked = true;
        ListConflictTxt: Label 'You are a technician, own several resources and send no resourceNo; expected lists them.', Locked = true;
        ConvMissingTxt: Label 'requestId or target is missing or empty.', Locked = true;
        ConvMissingFixTxt: Label 'Send the key named by parameter.', Locked = true;
        ConvFormatTxt: Label 'data is not an object, a key has the wrong type or length, or target is not newTask or existingTask.', Locked = true;
        ConvFormatFixTxt: Label 'Correct the key named by parameter.', Locked = true;
        ConvUnknownTxt: Label 'data has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        ConvUnknownFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        ConvNotFoundTxt: Label 'No request has requestId, its project is gone (projectNo), the existing task in taskNo does not exist, or the resource (resourceNo) does not exist.', Locked = true;
        ConvNotFoundFixTxt: Label 'Send existing values; list requests with Projects.FollowUp.List.', Locked = true;
        ConvDeniedTxt: Label 'You lack the follow-up or project permissions, the app setup is off, you are not a manager, or you do not manage the project of the request (requestId).', Locked = true;
        ConvDeniedFixTxt: Label 'Convert as the project manager or person responsible, with BIFROST Full and native project rights.', Locked = true;
        ConvPrecondTxt: Label 'The request is not open (requestId), its project is blocked or completed (projectNo), the task for existingTask is not a posting task (taskNo), or the call runs where its own commit is not allowed.', Locked = true;
        ConvPrecondFixTxt: Label 'Use an open request on an open project and a posting task.', Locked = true;
        ConvConflictTxt: Label 'target is newTask and the task in taskNo already exists.', Locked = true;
        ConvConflictFixTxt: Label 'Send an unused taskNo, omit it, or send target existingTask.', Locked = true;
        ConvNativeTxt: Label 'Business Central refuses the task or planning lines, or no task number is free in the task group. Nothing is changed.', Locked = true;
        ConvNativeFixTxt: Label 'Correct the reported error, or send taskNo.', Locked = true;
        RejMissingTxt: Label 'requestId or reason is missing or empty.', Locked = true;
        RejMissingFixTxt: Label 'Send the key named by parameter.', Locked = true;
        RejFormatTxt: Label 'data is not an object, or requestId or reason has the wrong type or length.', Locked = true;
        RejFormatFixTxt: Label 'Correct the key named by parameter.', Locked = true;
        RejUnknownTxt: Label 'data has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        RejUnknownFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        RejNotFoundTxt: Label 'No request has requestId, or its project is gone (projectNo).', Locked = true;
        RejNotFoundFixTxt: Label 'Send an existing request; list them with Projects.FollowUp.List.', Locked = true;
        RejDeniedTxt: Label 'You lack the follow-up or project permissions, the app setup is off, you are not a manager, or you do not manage the project of the request (requestId).', Locked = true;
        RejDeniedFixTxt: Label 'Reject as the project manager or person responsible, with BIFROST Full and native project rights.', Locked = true;
        RejPrecondTxt: Label 'The request is not open (requestId), its project is blocked or completed (projectNo), or the call runs where its own commit is not allowed.', Locked = true;
        RejPrecondFixTxt: Label 'Use an open request on an open project.', Locked = true;
        RejNativeTxt: Label 'Business Central refuses the change. Nothing is changed.', Locked = true;
        RejNativeFixTxt: Label 'Correct the reported error and retry.', Locked = true;
    begin
        // The shared caller rule's next steps, read in English: help chapters are English-only.
        OldLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        SetupNext := CallerResource.SetupNext();
        ChooseNext := CallerResource.ChooseNext();
        GlobalLanguage(OldLanguage);
        case Operation of
            1:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, ReqMissingTxt, ReqMissingFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, ReqFormatTxt, ReqFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, ReqUnknownTxt, ReqUnknownFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, ReqNotFoundTxt, ReqNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ReqDeniedTxt, ReqDeniedFixTxt + ' ' + SetupNext));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ReqConflictTxt, ChooseNext + ' ' + ReqConflictFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, ReqPrecondTxt, ReqPrecondFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, ReqNativeTxt, ReqNativeFixTxt));
                end;
            2:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, ListFormatTxt, ListFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, ListUnknownTxt, ListUnknownFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, ListNotFoundTxt, ListNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ListDeniedTxt, ListDeniedFixTxt + ' ' + SetupNext));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ListConflictTxt, ChooseNext));
                end;
            3:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, ConvMissingTxt, ConvMissingFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, ConvFormatTxt, ConvFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, ConvUnknownTxt, ConvUnknownFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, ConvNotFoundTxt, ConvNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ConvDeniedTxt, ConvDeniedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, ConvPrecondTxt, ConvPrecondFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ConvConflictTxt, ConvConflictFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, ConvNativeTxt, ConvNativeFixTxt));
                end;
            4:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, RejMissingTxt, RejMissingFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, RejFormatTxt, RejFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, RejUnknownTxt, RejUnknownFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, RejNotFoundTxt, RejNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, RejDeniedTxt, RejDeniedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, RejPrecondTxt, RejPrecondFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, RejNativeTxt, RejNativeFixTxt));
                end;
        end;
    end;
}
