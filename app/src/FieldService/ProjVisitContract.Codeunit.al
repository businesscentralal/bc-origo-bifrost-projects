namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Shared contract text for Projects.Visit.Start, Stop and Complete (projects#83).</summary>
codeunit 70013441 "Proj. Visit Contract ori"
{
    Access = Internal;

    var
        ProjectNoLbl: Label 'Project number, maximum 20 characters.', Comment = 'is-IS=Númer verkefnis, mest 20 stafir.';
        TaskNoLbl: Label 'Task number, maximum 20 characters.', Comment = 'is-IS=Númer verkþáttar, mest 20 stafir.';
        KindLbl: Label 'travel or work.', Comment = 'is-IS=travel eða work.';
        AtLbl: Label 'Client time as an ISO date and time. Omitted means now. A time older than the setup tolerance is refused.', Comment = 'is-IS=Tími biðlara á ISO sniði. Ef sleppt er notaður núverandi tími. Tími sem er eldri en vikmörk uppsetningar er hafnað.';
        AutoStopLbl: Label 'When true, stop the running visit before this one starts.', Comment = 'is-IS=Þegar satt, stöðva heimsóknina sem er í gangi áður en þessi hefst.';
        ClientRequestLbl: Label 'Repeat key, maximum 100 characters. The same key returns the first result and writes nothing new.', Comment = 'is-IS=Endurtekningarlykill, mest 100 stafir. Sami lykill skilar fyrstu niðurstöðu og skrifar ekkert nýtt.';
        VisitIdStopLbl: Label 'Visit number. Omitted means the running visit.', Comment = 'is-IS=Númer heimsóknar. Ef sleppt er heimsóknin sem er í gangi notuð.';
        VisitIdCompleteLbl: Label 'Visit number. Omit it only when projectNo and taskNo name the visit.', Comment = 'is-IS=Númer heimsóknar. Slepptu því aðeins þegar projectNo og taskNo nefna heimsóknina.';
        DiscardLbl: Label 'When true, end the running visit without writing hours. Use it when the visit cannot be stopped, for example when the travel work type was removed from Projects Setup. Only true or false.', Comment = 'is-IS=Þegar satt, ljúka heimsókninni sem er í gangi án þess að skrá stundir. Notaðu það þegar ekki er hægt að stöðva heimsóknina, til dæmis þegar vinnutegund ferðar var fjarlægð úr uppsetningu verkefna. Aðeins true eða false.';
        DiscardNextLbl: Label 'Set the travel work type in Projects Setup, or end the visit without hours with Projects.Visit.Stop and discard true.', Comment = 'is-IS=Settu vinnutegund ferðar í uppsetningu verkefna, eða ljúktu heimsókninni án stunda með Projects.Visit.Stop og discard true.';
        DiscardSummaryLbl: Label 'The visit was ended on %1. No time was recorded.', Comment = '%1 = date; is-IS=Heimsókninni var lokið þann %1. Enginn tími var skráður.';
        DiscardedRespLbl: Label 'True when discard ended the visit and no time was recorded.', Comment = 'is-IS=Satt þegar discard lauk heimsókninni og enginn tími var skráður.';
        NoteLbl: Label 'Note stored on the visit, maximum 250 characters.', Comment = 'is-IS=Athugasemd sem vistuð er á heimsókninni, mest 250 stafir.';
        MileageLbl: Label 'Kilometres as a positive number. Omit it to skip mileage. A usage line stays open.', Comment = 'is-IS=Kílómetrar sem jákvæð tala. Slepptu henni til að sleppa akstri. Notkunarlína helst opin.';
        OutcomeLbl: Label 'Outcome text stored on the visit, maximum 250 characters.', Comment = 'is-IS=Niðurstaðatexti sem vistaður er á heimsókninni, mest 250 stafir.';
        CompleteProjectLbl: Label 'Project number. With visitId it must be that visit. With taskNo and no visitId it selects the visit.', Comment = 'is-IS=Númer verkefnis. Með visitId verður það að vera sú heimsókn. Með taskNo og án visitId velur það heimsóknina.';
        CompleteTaskLbl: Label 'Task number. With visitId it must be that visit. With projectNo and no visitId it selects the visit.', Comment = 'is-IS=Númer verkþáttar. Með visitId verður það að vera sú heimsókn. Með projectNo og án visitId velur það heimsóknina.';
        RefusedLbl: Label 'The visit request cannot be processed.', Comment = 'is-IS=Ekki er hægt að vinna úr beiðni um heimsókn.';
        PermissionLbl: Label 'The caller cannot record a visit.', Comment = 'is-IS=Kallandi getur ekki skráð heimsókn.';
        PermissionNextLbl: Label 'Assign BIFROST Read ori together with PROJ TS SELF ori and PROJ VISIT ori.', Comment = 'is-IS=Úthlutaðu BIFROST Read ori ásamt PROJ TS SELF ori og PROJ VISIT ori.';
        MissingNextLbl: Label 'Send the missing key.', Comment = 'is-IS=Sendu lykilinn sem vantar.';
        FormatNextLbl: Label 'Send the key with the documented type and range.', Comment = 'is-IS=Sendu lykilinn með skráðri tegund og bili.';
        UnknownNextLbl: Label 'Remove the unknown key.', Comment = 'is-IS=Fjarlægðu óþekkta lykilinn.';
        NotFoundNextLbl: Label 'Use a project, task or visit that exists.', Comment = 'is-IS=Notaðu verkefni, verkþátt eða heimsókn sem er til.';
        ConflictNextLbl: Label 'Send the visitId of that project and task, or omit the project and task.', Comment = 'is-IS=Sendu visitId þess verkefnis og verkþáttar, eða slepptu verkefni og verkþætti.';
        UnmappedLbl: Label 'The caller is not the time sheet owner of a resource.', Comment = 'is-IS=Kallandi er ekki eigandi tímaskýrslu á forða.';
        UnmappedNextLbl: Label 'Ask an administrator to set you as the owner of your resource.', Comment = 'is-IS=Biddu stjórnanda að skrá þig sem eiganda forðans þíns.';
        ResourceNoLbl: Label 'Resource number, maximum 20 characters. Omitted means the Resource No. of your Bifröst user setup, otherwise your only resource. Required when you own more than one resource and the setup names none. Unlike Help.WhoAmI.Get, a setup resource you do not own is refused.', Comment = 'is-IS=Forðanúmer, mest 20 stafir. Ef sleppt er notað forðanúmerið í Bifröst-notandauppsetningunni þinni, annars eini forðinn þinn. Nauðsynlegt þegar þú átt fleiri en einn forða og uppsetningin nefnir engan. Ólíkt Help.WhoAmI.Get er forða í uppsetningu sem þú átt ekki hafnað.';
        ChooseNextLbl: Label 'You own more than one resource. Send resourceNo with one of the listed resources.', Comment = 'is-IS=Þú átt fleiri en einn forða. Sendu resourceNo með einum af forðunum sem eru taldir upp.';
        OwnNextLbl: Label 'Use a resource whose Time Sheet Owner User ID is your user and that uses time sheets.', Comment = 'is-IS=Notaðu forða þar sem Time Sheet Owner User ID er notandinn þinn og sem notar tímaskýrslur.';
        ManyResourcesLbl: Label 'The caller owns more than one time sheet resource.', Comment = 'is-IS=Kallandi á fleiri en einn tímaskýrsluforða.';
        ManyResourcesNextLbl: Label 'Ask an administrator to leave one resource for field visits.', Comment = 'is-IS=Biddu stjórnanda að skilja einn forða eftir fyrir vettvangsheimsóknir.';
        RunningNextLbl: Label 'Stop the running visit with Projects.Visit.Stop, or send autoStop true.', Comment = 'is-IS=Stöðvaðu heimsóknina sem er í gangi með Projects.Visit.Stop, eða sendu autoStop true.';
        OldTimeNextLbl: Label 'Send an at time within the client time tolerance in Projects Setup.', Comment = 'is-IS=Sendu at tíma innan vikmarka biðlaratíma í uppsetningu verkefna.';
        NoSheetNextLbl: Label 'Create the week with Projects.MyTimeSheet.Create.', Comment = 'is-IS=Stofnaðu vikuna með Projects.MyTimeSheet.Create.';
        LockedLineNextLbl: Label 'Use an open or rejected line. Submitted and approved lines stay unchanged.', Comment = 'is-IS=Notaðu opna eða hafnaða línu. Innsendum og samþykktum línum er ekki breytt.';
        UnplannedNextLbl: Label 'Ask a planner to plan you on the task, or turn on Allow Unplanned Tasks in Projects Setup.', Comment = 'is-IS=Biddu skipuleggjanda að skipuleggja þig á verkþáttinn, eða kveiktu á Leyfa óáætlaða verkþætti í uppsetningu verkefna.';
        TravelSetupNextLbl: Label 'Set the travel work type in Projects Setup.', Comment = 'is-IS=Settu vinnutegund ferðar í uppsetningu verkefna.';
        MileageSetupNextLbl: Label 'Set the mileage resource in Projects Setup.', Comment = 'is-IS=Settu akstursforðann í uppsetningu verkefna.';
        NotRunningLbl: Label 'The visit is not running.', Comment = 'is-IS=Heimsóknin er ekki í gangi.';
        NotRunningNextLbl: Label 'Start a visit, or complete one that is already stopped.', Comment = 'is-IS=Byrjaðu heimsókn, eða ljúktu heimsókn sem er þegar stöðvuð.';
        BeforeStartLbl: Label 'The stop time is before the visit started.', Comment = 'is-IS=Stöðvunartíminn er á undan upphafi heimsóknar.';
        BeforeStartNextLbl: Label 'Send an at time at or after the start.', Comment = 'is-IS=Sendu at tíma á eða eftir upphafi.';
        TooManyHoursNextLbl: Label 'Split the visit so the day stays at 24 hours or less.', Comment = 'is-IS=Skiptu heimsókninni svo dagurinn haldist í 24 stundum eða minna.';
        AlreadyDoneLbl: Label 'The visit is already completed.', Comment = 'is-IS=Heimsókninni er þegar lokið.';
        AlreadyDoneNextLbl: Label 'Start a new visit for more time.', Comment = 'is-IS=Byrjaðu nýja heimsókn fyrir fleiri tíma.';
        OtherVisitLbl: Label 'The visit belongs to another technician.', Comment = 'is-IS=Heimsóknin tilheyrir öðrum tæknimanni.';
        OtherVisitNextLbl: Label 'Use a visit of your own resource.', Comment = 'is-IS=Notaðu heimsókn á þínum eigin forða.';
        IsolatedLbl: Label 'This operation requires an isolated transaction.', Comment = 'is-IS=Þessi aðgerð krefst einangraðrar færslu.';
        IsolatedNextLbl: Label 'Run this action outside an uncommitted batch.', Comment = 'is-IS=Keyrðu þessa aðgerð utan óstaðfestrar lotu.';
        RetryNextLbl: Label 'Correct the Business Central error and retry. Nothing was changed.', Comment = 'is-IS=Leiðréttu Business Central villuna og reyndu aftur. Engu var breytt.';
        NoIdentifierLbl: Label 'Send visitId, or both projectNo and taskNo.', Comment = 'is-IS=Sendu visitId, eða bæði projectNo og taskNo.';
        TravelSummaryLbl: Label 'Travel started on project %1, task %2.', Comment = '%1 = project no.; %2 = task no.; is-IS=Ferð hófst á verkefni %1, verkþætti %2.';
        WorkSummaryLbl: Label 'Work started on project %1, task %2.', Comment = '%1 = project no.; %2 = task no.; is-IS=Vinna hófst á verkefni %1, verkþætti %2.';
        StopSummaryLbl: Label '%1 hours written on %2.', Comment = '%1 = hours; %2 = date; is-IS=%1 stundir skrifaðar þann %2.';
        CompleteSummaryLbl: Label 'Visit %1 completed.', Comment = '%1 = visit no.; is-IS=Heimsókn %1 lokið.';
        MileageSummaryLbl: Label 'Mileage %1.', Comment = '%1 = kilometres; is-IS=Akstur %1.';
        DecimalSeparatorLbl: Label '.', Comment = 'Decimal separator of numbers inside summary sentences; is-IS=,';
        StartPermissionDeniedWhenTxt: Label 'You lack the visit permissions; you own no resource that uses time sheets; resourceNo names a resource you do not own or that does not use time sheets; or resourceNo is omitted and your Bifröst user setup names such a resource.', Locked = true;
        StartPermissionDeniedFixTxt: Label 'Assign BIFROST Read ori together with PROJ TS SELF ori and PROJ VISIT ori, or ask an administrator to set you as the owner of your resource. Fix Resource No. in your Bifröst user setup, or send resourceNo.', Locked = true;
        StartMissingParameterWhenTxt: Label 'projectNo, taskNo or kind is missing or empty.', Locked = true;
        StartMissingParameterFixTxt: Label 'Send the key named by parameter.', Locked = true;
        StartInvalidParameterFormatWhenTxt: Label 'projectNo, taskNo, kind, at, autoStop, resourceNo or clientRequestId has the wrong type, length or format, kind is not travel or work, or autoStop is not true or false.', Locked = true;
        StartInvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        StartUnknownParameterWhenTxt: Label 'data has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        StartUnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        StartRecordNotFoundWhenTxt: Label 'The project in projectNo, the task in taskNo or the resource in resourceNo does not exist.', Locked = true;
        StartRecordNotFoundFixTxt: Label 'Send an existing identifier in the key named by parameter.', Locked = true;
        StartConflictingIdentifiersWhenTxt: Label 'resourceNo is omitted, you own more than one time sheet resource and your Bifröst user setup names none of them; expected lists them.', Locked = true;
        StartConflictingIdentifiersFixTxt: Label 'You own more than one resource. Send resourceNo with one of the listed resources.', Locked = true;
        StartPreconditionFailedWhenTxt: Label 'kind is travel, or autoStop stops a travel visit, and Projects Setup has no existing travel work type; at is older than the client time tolerance, or before the running visit started; a visit is running and autoStop is not true; you are not planned on the task while Allow Unplanned Tasks is off; the time sheet line of the task is submitted or approved; you have no time sheet for the day; autoStop would take the day above 24 hours; or the call runs inside another uncommitted transaction. A refused start creates no visit.', Locked = true;
        StartPreconditionFailedFixTxt: Label 'Stop the running visit or send autoStop true; set the travel work type in Projects Setup, or end the travel visit with Projects.Visit.Stop and discard true; send an at within the tolerance; create the week with Projects.MyTimeSheet.Create; use a planned task with an open or rejected line; or run the call outside an uncommitted batch.', Locked = true;
        StartBusinessCentralErrorWhenTxt: Label 'Business Central stops the write with its own error. Nothing was changed.', Locked = true;
        StartBusinessCentralErrorFixTxt: Label 'Correct the reported Business Central error and retry.', Locked = true;
        StopPermissionDeniedWhenTxt: Label 'You lack the visit permissions; you own no resource that uses time sheets; resourceNo names a resource you do not own or that does not use time sheets; or resourceNo is omitted and your Bifröst user setup names such a resource; or visitId is the visit of another technician.', Locked = true;
        StopPermissionDeniedFixTxt: Label 'Assign BIFROST Read ori together with PROJ TS SELF ori and PROJ VISIT ori, or ask an administrator to set you as the owner of your resource. Fix Resource No. in your Bifröst user setup, or send resourceNo. Use a visit of your own resource.', Locked = true;
        StopInvalidParameterFormatWhenTxt: Label 'visitId, at, note, discard, resourceNo or clientRequestId has the wrong type, length, range or format.', Locked = true;
        StopInvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        StopUnknownParameterWhenTxt: Label 'data has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        StopUnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        StopRecordNotFoundWhenTxt: Label 'visitId names no visit; visitId is omitted and you have no running visit; or the resource in resourceNo does not exist.', Locked = true;
        StopRecordNotFoundFixTxt: Label 'Send the visitId of a running visit of your own, or an existing resourceNo.', Locked = true;
        StopConflictingIdentifiersWhenTxt: Label 'resourceNo is omitted, you own more than one time sheet resource and your Bifröst user setup names none of them; expected lists them.', Locked = true;
        StopConflictingIdentifiersFixTxt: Label 'You own more than one resource. Send resourceNo with one of the listed resources.', Locked = true;
        StopPreconditionFailedWhenTxt: Label 'The visit in visitId is not running or is locked by a customer signature; at is older than the client time tolerance or before the visit started; Projects Setup has no existing travel work type for a travel visit; you have no time sheet for the visit day; the time sheet line of the task is submitted or approved; the day would exceed 24 hours; or the call runs inside another uncommitted transaction. With discard true the work type, time sheet, line and 24 hour checks are skipped.', Locked = true;
        StopPreconditionFailedFixTxt: Label 'Start a new visit when this one is no longer running; send an at at or after the start and within the tolerance; set the travel work type in Projects Setup or send discard true; create the week with Projects.MyTimeSheet.Create; use an open or rejected line; split the visit; or run the call outside an uncommitted batch.', Locked = true;
        StopBusinessCentralErrorWhenTxt: Label 'Business Central stops the write with its own error. Nothing was changed.', Locked = true;
        StopBusinessCentralErrorFixTxt: Label 'Correct the reported Business Central error and retry.', Locked = true;
        CompletePermissionDeniedWhenTxt: Label 'You lack the visit permissions; you own no resource that uses time sheets; resourceNo names a resource you do not own or that does not use time sheets; or resourceNo is omitted and your Bifröst user setup names such a resource; or visitId is the visit of another technician.', Locked = true;
        CompletePermissionDeniedFixTxt: Label 'Assign BIFROST Read ori together with PROJ TS SELF ori and PROJ VISIT ori, or ask an administrator to set you as the owner of your resource. Fix Resource No. in your Bifröst user setup, or send resourceNo. Use a visit of your own resource.', Locked = true;
        CompleteMissingParameterWhenTxt: Label 'visitId is omitted without both projectNo and taskNo, or only one of projectNo and taskNo is sent.', Locked = true;
        CompleteMissingParameterFixTxt: Label 'Send visitId, or both projectNo and taskNo.', Locked = true;
        CompleteInvalidParameterFormatWhenTxt: Label 'visitId, projectNo, taskNo, mileageKm, outcome, resourceNo or clientRequestId has the wrong type, length, range or format; mileageKm must be a positive number.', Locked = true;
        CompleteInvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        CompleteUnknownParameterWhenTxt: Label 'data has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        CompleteUnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        CompleteRecordNotFoundWhenTxt: Label 'visitId names no visit; the project in projectNo or the task in taskNo does not exist; visitId is omitted and you have no running or stopped visit on that task; or the resource in resourceNo does not exist.', Locked = true;
        CompleteRecordNotFoundFixTxt: Label 'Send an existing identifier in the key named by parameter.', Locked = true;
        CompleteConflictingIdentifiersWhenTxt: Label 'visitId belongs to another project or task than projectNo and taskNo; or resourceNo is omitted, you own more than one time sheet resource and your Bifröst user setup names none of them; expected lists them.', Locked = true;
        CompleteConflictingIdentifiersFixTxt: Label 'Send the visitId of that project and task, or omit projectNo and taskNo. You own more than one resource. Send resourceNo with one of the listed resources.', Locked = true;
        CompletePreconditionFailedWhenTxt: Label 'The visit in visitId is already completed or is locked by a customer signature; you have no time sheet for the visit day; the time sheet line of the task or of the mileage is submitted or approved; Projects Setup has no existing travel work type for a running travel visit; mileageKm is sent and Projects Setup has no usable mileage resource (missing, blocked or without a base unit); the day would exceed 24 hours; or the call runs inside another uncommitted transaction.', Locked = true;
        CompletePreconditionFailedFixTxt: Label 'Start a new visit for more time; create the week with Projects.MyTimeSheet.Create; use an open or rejected line; set the travel work type or the mileage resource in Projects Setup; or run the call outside an uncommitted batch.', Locked = true;
        CompleteBusinessCentralErrorWhenTxt: Label 'Business Central stops the write with its own error. Nothing was changed.', Locked = true;
        CompleteBusinessCentralErrorFixTxt: Label 'Correct the reported Business Central error and retry.', Locked = true;
        StatusLbl: Label 'Success or Error.', Comment = 'is-IS=Success eða Error.';
        VisitIdRespLbl: Label 'The visit number.', Comment = 'is-IS=Númer heimsóknarinnar.';
        StartedRespLbl: Label 'When the visit started.', Comment = 'is-IS=Hvenær heimsóknin hófst.';
        StoppedRespLbl: Label 'The visit that autoStop stopped, when one was running.', Comment = 'is-IS=Heimsóknin sem autoStop stöðvaði, þegar ein var í gangi.';
        SummaryRespLbl: Label 'A short sentence about what was written.', Comment = 'is-IS=Stutt setning um það sem var skrifað.';
        HoursRespLbl: Label 'Rounded hours added for this visit.', Comment = 'is-IS=Námundaðar stundir sem bættust við fyrir þessa heimsókn.';
        SheetRespLbl: Label 'The time sheet that received the hours.', Comment = 'is-IS=Tímaskýrslan sem fékk stundirnar.';
        LineRespLbl: Label 'The time sheet line that received the hours.', Comment = 'is-IS=Lína tímaskýrslunnar sem fékk stundirnar.';
        DayRespLbl: Label 'The day the hours were added to.', Comment = 'is-IS=Dagurinn sem stundunum var bætt við.';
        NextRespLbl: Label 'What the caller can do next.', Comment = 'is-IS=Það sem kallandi getur gert næst.';
        VisitRespLbl: Label 'The completed visit.', Comment = 'is-IS=Heimsókninni sem lauk.';
        UsageRespLbl: Label 'The open usage line for mileage, when mileageKm was sent.', Comment = 'is-IS=Opna notkunarlína aksturs, þegar mileageKm var sent.';

    /// <summary>Declares the Start request keys.</summary>
    procedure AddStartParameters(var Parameters: JsonArray)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(Contract.Parameter('projectNo', 'string', true, ProjectNoLbl));
        Parameters.Add(Contract.Parameter('taskNo', 'string', true, TaskNoLbl));
        Parameters.Add(Contract.Parameter('kind', 'string', true, KindLbl));
        Parameters.Add(Contract.Parameter('at', 'string', false, AtLbl));
        Parameters.Add(Contract.Parameter('autoStop', 'boolean', false, AutoStopLbl));
        Parameters.Add(Contract.Parameter('resourceNo', 'string', false, ResourceNoLbl));
        Parameters.Add(Contract.Parameter('clientRequestId', 'string', false, ClientRequestLbl));
    end;

    /// <summary>Declares the Stop request keys.</summary>
    procedure AddStopParameters(var Parameters: JsonArray)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(Contract.Parameter('visitId', 'integer', false, VisitIdStopLbl));
        Parameters.Add(Contract.Parameter('at', 'string', false, AtLbl));
        Parameters.Add(Contract.Parameter('note', 'string', false, NoteLbl));
        Parameters.Add(Contract.Parameter('discard', 'boolean', false, DiscardLbl));
        Parameters.Add(Contract.Parameter('resourceNo', 'string', false, ResourceNoLbl));
        Parameters.Add(Contract.Parameter('clientRequestId', 'string', false, ClientRequestLbl));
    end;

    /// <summary>Declares the Complete request keys.</summary>
    procedure AddCompleteParameters(var Parameters: JsonArray)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(Contract.Parameter('visitId', 'integer', false, VisitIdCompleteLbl));
        Parameters.Add(Contract.Parameter('projectNo', 'string', false, CompleteProjectLbl));
        Parameters.Add(Contract.Parameter('taskNo', 'string', false, CompleteTaskLbl));
        Parameters.Add(Contract.Parameter('mileageKm', 'number', false, MileageLbl));
        Parameters.Add(Contract.Parameter('outcome', 'string', false, OutcomeLbl));
        Parameters.Add(Contract.Parameter('resourceNo', 'string', false, ResourceNoLbl));
        Parameters.Add(Contract.Parameter('clientRequestId', 'string', false, ClientRequestLbl));
    end;

    /// <summary>Documents the refusals of one operation (1 start, 2 stop, 3 complete), one entry per code (#283).</summary>
    procedure AddErrors(var Errors: JsonArray; Operation: Integer)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        case Operation of
            1:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, StartPermissionDeniedWhenTxt, StartPermissionDeniedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, StartMissingParameterWhenTxt, StartMissingParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, StartInvalidParameterFormatWhenTxt, StartInvalidParameterFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, StartUnknownParameterWhenTxt, StartUnknownParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, StartRecordNotFoundWhenTxt, StartRecordNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, StartConflictingIdentifiersWhenTxt, StartConflictingIdentifiersFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, StartPreconditionFailedWhenTxt, StartPreconditionFailedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, StartBusinessCentralErrorWhenTxt, StartBusinessCentralErrorFixTxt));
                end;
            2:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, StopPermissionDeniedWhenTxt, StopPermissionDeniedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, StopInvalidParameterFormatWhenTxt, StopInvalidParameterFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, StopUnknownParameterWhenTxt, StopUnknownParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, StopRecordNotFoundWhenTxt, StopRecordNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, StopConflictingIdentifiersWhenTxt, StopConflictingIdentifiersFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, StopPreconditionFailedWhenTxt, StopPreconditionFailedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, StopBusinessCentralErrorWhenTxt, StopBusinessCentralErrorFixTxt));
                end;
            3:
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, CompletePermissionDeniedWhenTxt, CompletePermissionDeniedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, CompleteMissingParameterWhenTxt, CompleteMissingParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, CompleteInvalidParameterFormatWhenTxt, CompleteInvalidParameterFormatFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, CompleteUnknownParameterWhenTxt, CompleteUnknownParameterFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, CompleteRecordNotFoundWhenTxt, CompleteRecordNotFoundFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, CompleteConflictingIdentifiersWhenTxt, CompleteConflictingIdentifiersFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, CompletePreconditionFailedWhenTxt, CompletePreconditionFailedFixTxt));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, CompleteBusinessCentralErrorWhenTxt, CompleteBusinessCentralErrorFixTxt));
                end;
        end;
    end;

    /// <summary>Documents the Start response.</summary>
    procedure AddStartResponse(var Response: JsonObject)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.ResponseField('status', 'string', StatusLbl));
        Fields.Add(Contract.ResponseField('visitId', 'integer', VisitIdRespLbl));
        Fields.Add(Contract.ResponseField('startedAt', 'string', StartedRespLbl));
        Fields.Add(Contract.ResponseField('stopped', 'object', StoppedRespLbl));
        Fields.Add(Contract.ResponseField('summary', 'string', SummaryRespLbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
    end;

    /// <summary>Documents the Stop response.</summary>
    procedure AddStopResponse(var Response: JsonObject)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.ResponseField('status', 'string', StatusLbl));
        Fields.Add(Contract.ResponseField('visitId', 'integer', VisitIdRespLbl));
        Fields.Add(Contract.ResponseField('hours', 'number', HoursRespLbl));
        Fields.Add(Contract.ResponseField('discarded', 'boolean', DiscardedRespLbl));
        Fields.Add(Contract.ResponseField('timeSheetNo', 'string', SheetRespLbl));
        Fields.Add(Contract.ResponseField('timeSheetLineNo', 'integer', LineRespLbl));
        Fields.Add(Contract.ResponseField('day', 'string', DayRespLbl));
        Fields.Add(Contract.ResponseField('summary', 'string', SummaryRespLbl));
        Fields.Add(Contract.ResponseField('nextSteps', 'array', NextRespLbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
    end;

    /// <summary>Documents the Complete response.</summary>
    procedure AddCompleteResponse(var Response: JsonObject)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.ResponseField('status', 'string', StatusLbl));
        Fields.Add(Contract.ResponseField('visit', 'object', VisitRespLbl));
        Fields.Add(Contract.ResponseField('usageEntryNo', 'integer', UsageRespLbl));
        Fields.Add(Contract.ResponseField('summary', 'string', SummaryRespLbl));
        Fields.Add(Contract.ResponseField('nextSteps', 'array', NextRespLbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
    end;

    procedure RefusedText(): Text
    begin
        exit(RefusedLbl);
    end;

    procedure PermissionText(): Text
    begin
        exit(PermissionLbl);
    end;

    procedure PermissionNext(): Text
    begin
        exit(PermissionNextLbl);
    end;

    procedure MissingNext(): Text
    begin
        exit(MissingNextLbl);
    end;

    procedure FormatNext(): Text
    begin
        exit(FormatNextLbl);
    end;

    procedure UnknownNext(): Text
    begin
        exit(UnknownNextLbl);
    end;

    procedure NotFoundNext(): Text
    begin
        exit(NotFoundNextLbl);
    end;

    procedure ConflictNext(): Text
    begin
        exit(ConflictNextLbl);
    end;

    procedure UnmappedText(): Text
    begin
        exit(UnmappedLbl);
    end;

    procedure UnmappedNext(): Text
    begin
        exit(UnmappedNextLbl);
    end;

    procedure ManyResourcesText(): Text
    begin
        exit(ManyResourcesLbl);
    end;

    procedure ManyResourcesNext(): Text
    begin
        exit(ManyResourcesNextLbl);
    end;

    procedure ChooseNext(): Text
    begin
        exit(ChooseNextLbl);
    end;

    procedure OwnNext(): Text
    begin
        exit(OwnNextLbl);
    end;

    procedure ResourceNoText(): Text
    begin
        exit(ResourceNoLbl);
    end;

    procedure RunningNext(): Text
    begin
        exit(RunningNextLbl);
    end;

    procedure OldTimeNext(): Text
    begin
        exit(OldTimeNextLbl);
    end;

    procedure NoSheetNext(): Text
    begin
        exit(NoSheetNextLbl);
    end;

    procedure LockedLineNext(): Text
    begin
        exit(LockedLineNextLbl);
    end;

    procedure UnplannedNext(): Text
    begin
        exit(UnplannedNextLbl);
    end;

    procedure TravelSetupNext(): Text
    begin
        exit(TravelSetupNextLbl);
    end;

    procedure DiscardNext(): Text
    begin
        exit(DiscardNextLbl);
    end;

    procedure DiscardSummary(Day: Date): Text
    begin
        exit(StrSubstNo(DiscardSummaryLbl, Format(Day, 0, 9)));
    end;

    procedure MileageSetupNext(): Text
    begin
        exit(MileageSetupNextLbl);
    end;

    procedure NotRunningText(): Text
    begin
        exit(NotRunningLbl);
    end;

    procedure NotRunningNext(): Text
    begin
        exit(NotRunningNextLbl);
    end;

    procedure BeforeStartText(): Text
    begin
        exit(BeforeStartLbl);
    end;

    procedure BeforeStartNext(): Text
    begin
        exit(BeforeStartNextLbl);
    end;

    procedure TooManyHoursNext(): Text
    begin
        exit(TooManyHoursNextLbl);
    end;

    procedure AlreadyDoneText(): Text
    begin
        exit(AlreadyDoneLbl);
    end;

    procedure AlreadyDoneNext(): Text
    begin
        exit(AlreadyDoneNextLbl);
    end;

    procedure OtherVisitText(): Text
    begin
        exit(OtherVisitLbl);
    end;

    procedure OtherVisitNext(): Text
    begin
        exit(OtherVisitNextLbl);
    end;

    procedure IsolatedText(): Text
    begin
        exit(IsolatedLbl);
    end;

    procedure IsolatedNext(): Text
    begin
        exit(IsolatedNextLbl);
    end;

    procedure RetryNext(): Text
    begin
        exit(RetryNextLbl);
    end;

    procedure NoIdentifierText(): Text
    begin
        exit(NoIdentifierLbl);
    end;

    procedure TravelSummary(ProjectNo: Code[20]; TaskNo: Code[20]): Text
    begin
        exit(StrSubstNo(TravelSummaryLbl, ProjectNo, TaskNo));
    end;

    procedure WorkSummary(ProjectNo: Code[20]; TaskNo: Code[20]): Text
    begin
        exit(StrSubstNo(WorkSummaryLbl, ProjectNo, TaskNo));
    end;

    procedure StopSummary(Hours: Decimal; Day: Date): Text
    begin
        exit(StrSubstNo(StopSummaryLbl, NumberText(Hours), Format(Day, 0, 9)));
    end;

    /// <summary>Writes a number for a summary sentence with the decimal separator of the message language, independent of regional settings.</summary>
    procedure NumberText(Value: Decimal): Text
    begin
        exit(ConvertStr(Format(Value, 0, 9), '.', DecimalSeparatorLbl));
    end;

    procedure CompleteSummary(VisitId: Integer; Mileage: Decimal; HasMileage: Boolean): Text
    begin
        if HasMileage then
            exit(StrSubstNo(CompleteSummaryLbl, VisitId) + ' ' + StrSubstNo(MileageSummaryLbl, NumberText(Mileage)));
        exit(StrSubstNo(CompleteSummaryLbl, VisitId));
    end;
}
