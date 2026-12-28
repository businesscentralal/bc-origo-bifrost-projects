namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Contract text for Projects.VisitItem.Register and Projects.VanStock.Get (projects#84).</summary>
codeunit 70013476 "Proj. Van Contract ori"
{
    Access = Internal;

    var
        ProjectNoLbl: Label 'Project number, maximum 20 characters.', Comment = 'is-IS=Númer verkefnis, mest 20 stafir.';
        TaskNoLbl: Label 'Task number, maximum 20 characters.', Comment = 'is-IS=Númer verkþáttar, mest 20 stafir.';
        ItemsLbl: Label 'One to 50 parts. Each has itemNo, reference or description, and quantity. Optional unitOfMeasure, binCode, lotNo, serialNo.', Comment = 'is-IS=Ein til 50 vörur. Hver hefur itemNo, reference eða description og quantity. Valfrjálst unitOfMeasure, binCode, lotNo, serialNo.';
        DateLbl: Label 'Usage date as yyyy-mm-dd. Omitted means today. It must be inside the week of your time sheet.', Comment = 'is-IS=Dagsetning notkunar á sniðinu áááá-mm-dd. Ef sleppt er í dag. Hún verður að vera innan viku tímaskýrslunnar.';
        ClientRequestLbl: Label 'Repeat key, maximum 100 characters. The same key returns the first result and writes nothing new.', Comment = 'is-IS=Endurtekningarlykill, mest 100 stafir. Sami lykill skilar fyrstu niðurstöðu og skrifar ekkert nýtt.';
        ItemFilterLbl: Label 'Optional text. Keeps items whose number or description contains it.', Comment = 'is-IS=Valfrjáls texti. Heldur vörum sem númer eða lýsing inniheldur hann.';
        BelowMinimumLbl: Label 'When true, list only items below their reorder point.', Comment = 'is-IS=Þegar satt, aðeins vörur undir endurpöntunarmörkum.';
        RefusedLbl: Label 'The van parts request cannot be processed.', Comment = 'is-IS=Ekki er hægt að vinna úr beiðni um vörur úr bíl.';
        PermissionNextLbl: Label 'Assign BIFROST Read ori together with PROJ FIELD TECH ori.', Comment = 'is-IS=Úthlutaðu BIFROST Read ori ásamt PROJ FIELD TECH ori.';
        MissingNextLbl: Label 'Send the missing key.', Comment = 'is-IS=Sendu lykilinn sem vantar.';
        FormatNextLbl: Label 'Send the key with the documented type and range.', Comment = 'is-IS=Sendu lykilinn með skráðri tegund og bili.';
        UnknownNextLbl: Label 'Remove the unknown key.', Comment = 'is-IS=Fjarlægðu óþekkta lykilinn.';
        NotFoundNextLbl: Label 'Use an item, project, task or bin that exists.', Comment = 'is-IS=Notaðu vöru, verkefni, verkþátt eða hólf sem er til.';
        ConflictNextLbl: Label 'Send itemNo or reference, or make both name the same item.', Comment = 'is-IS=Sendu itemNo eða reference, eða láttu bæði nefna sömu vöru.';
        PreconditionNextLbl: Label 'Check the item, the lot or serial number, the time sheet line and that your van location is set up.', Comment = 'is-IS=Athugaðu vöruna, lotu- eða raðnúmerið, tímaskýrslulínuna og að bílstaðsetning þín sé skráð.';
        IsolatedNextLbl: Label 'Run this action outside an uncommitted batch.', Comment = 'is-IS=Keyrðu þessa aðgerð utan óstaðfestrar lotu.';
        RetryNextLbl: Label 'Correct the Business Central error and retry. Nothing was changed.', Comment = 'is-IS=Leiðréttu Business Central villuna og reyndu aftur. Engu var breytt.';
        NoVanNextLbl: Label 'Ask an administrator to set your van location on the Technician Setup page.', Comment = 'is-IS=Biddu stjórnanda að skrá bílstaðsetningu þína á síðunni Uppsetning tæknimanna.';
        NoSheetNextLbl: Label 'Create the week with Projects.MyTimeSheet.Create.', Comment = 'is-IS=Stofnaðu vikuna með Projects.MyTimeSheet.Create.';
        LockedLineNextLbl: Label 'Use a task whose time sheet line is open or rejected.', Comment = 'is-IS=Notaðu verkþátt þar sem tímaskýrslulínan er opin eða hafnað.';
        ChooseNextLbl: Label 'Send the itemNo of one candidate for each ambiguous input. Nothing was written.', Comment = 'is-IS=Sendu itemNo eins valkosts fyrir hverja óljósa færslu. Engu var skrifað.';
        SerialNextLbl: Label 'Send one line per serial number with quantity 1.', Comment = 'is-IS=Sendu eina línu fyrir hvert raðnúmer með magn 1.';
        TrackedNextLbl: Label 'Send lotNo or serialNo, as the item tracking code requires.', Comment = 'is-IS=Sendu lotNo eða serialNo, eins og rekjanleikakóði vörunnar krefst.';
        BlockedNextLbl: Label 'Use an item that is not blocked.', Comment = 'is-IS=Notaðu vöru sem er ekki lokuð.';
        RegisterPermissionDeniedWhenTxt: Label 'You lack the field technician permissions; you own no resource that uses time sheets; resourceNo names a resource you do not own or that does not use time sheets; or resourceNo is omitted and your Bifröst user setup names such a resource.', Locked = true;
        RegisterPermissionDeniedFixTxt: Label 'Assign BIFROST Read ori together with PROJ FIELD TECH ori, or ask an administrator to set you as the owner of your resource. Fix Resource No. in your Bifröst user setup, or send resourceNo.', Locked = true;
        RegisterMissingParameterWhenTxt: Label 'projectNo, taskNo or items is missing or empty, or an entry in items has none of itemNo, reference and description, or no quantity.', Locked = true;
        RegisterMissingParameterFixTxt: Label 'Send the key named by parameter.', Locked = true;
        RegisterInvalidParameterFormatWhenTxt: Label 'date, items, clientRequestId, resourceNo or a value inside items has the wrong type, length or format; items has more than 50 entries; quantity is not a positive number; serialNo is sent with a quantity other than one base unit; or description has no text to search for.', Locked = true;
        RegisterInvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        RegisterUnknownParameterWhenTxt: Label 'data or an entry in items has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        RegisterUnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        RegisterRecordNotFoundWhenTxt: Label 'projectNo, taskNo (a posting task), itemNo, reference, description, unitOfMeasure, binCode or resourceNo names nothing that exists.', Locked = true;
        RegisterRecordNotFoundFixTxt: Label 'Send an existing value in the key named by parameter.', Locked = true;
        RegisterConflictingIdentifiersWhenTxt: Label 'reference names another item than itemNo; or resourceNo is omitted, you own more than one time sheet resource and your Bifröst user setup names none of them; expected lists them.', Locked = true;
        RegisterConflictingIdentifiersFixTxt: Label 'Send itemNo or reference, or make both name the same item. You own more than one resource. Send resourceNo with one of the listed resources.', Locked = true;
        RegisterPreconditionFailedWhenTxt: Label 'You have no van location; you have no time sheet for date; the time sheet line of the task is submitted or approved; an item is blocked; lotNo or serialNo is missing for a tracked item; or the call runs inside another uncommitted transaction.', Locked = true;
        RegisterPreconditionFailedFixTxt: Label 'Ask an administrator to set your van location on the Technician Setup page; create the week with Projects.MyTimeSheet.Create; use an open or rejected line and an item that is not blocked; send lotNo or serialNo; or run the call outside an uncommitted batch.', Locked = true;
        RegisterBusinessCentralErrorWhenTxt: Label 'Business Central stops the write with its own error. Nothing was changed.', Locked = true;
        RegisterBusinessCentralErrorFixTxt: Label 'Correct the reported Business Central error and retry.', Locked = true;
        StockPermissionDeniedWhenTxt: Label 'You lack the field technician permissions; you own no resource that uses time sheets; resourceNo names a resource you do not own or that does not use time sheets; or resourceNo is omitted and your Bifröst user setup names such a resource.', Locked = true;
        StockPermissionDeniedFixTxt: Label 'Assign BIFROST Read ori together with PROJ FIELD TECH ori, or ask an administrator to set you as the owner of your resource. Fix Resource No. in your Bifröst user setup, or send resourceNo.', Locked = true;
        StockInvalidParameterFormatWhenTxt: Label 'itemFilter, belowMinimumOnly or resourceNo has the wrong type, length or format.', Locked = true;
        StockInvalidParameterFormatFixTxt: Label 'Send the key named by parameter with the documented type, length and format.', Locked = true;
        StockUnknownParameterWhenTxt: Label 'data has a key this type does not declare. Always refused.', Locked = true;
        StockUnknownParameterFixTxt: Label 'Remove the key named by parameter.', Locked = true;
        StockRecordNotFoundWhenTxt: Label 'The resource in resourceNo does not exist.', Locked = true;
        StockRecordNotFoundFixTxt: Label 'Send an existing resourceNo.', Locked = true;
        StockConflictingIdentifiersWhenTxt: Label 'resourceNo is omitted, you own more than one time sheet resource and your Bifröst user setup names none of them; expected lists them.', Locked = true;
        StockConflictingIdentifiersFixTxt: Label 'You own more than one resource. Send resourceNo with one of the listed resources.', Locked = true;
        StockPreconditionFailedWhenTxt: Label 'You have no van location, or the call runs inside another uncommitted transaction.', Locked = true;
        StockPreconditionFailedFixTxt: Label 'Ask an administrator to set your van location on the Technician Setup page, or run the call outside an uncommitted batch.', Locked = true;
        ReplayedRespTxt: Label 'True, and only present, when clientRequestId was used before and nothing new was written.', Locked = true;
        StatusLbl: Label 'Success, Ambiguous or Error.', Comment = 'is-IS=Success, Ambiguous eða Error.';
        LinesRespLbl: Label 'The open usage lines written, with the van location, bin, lot and serial number.', Comment = 'is-IS=Opnu notkunarlínurnar sem voru skrifaðar, með bílstaðsetningu, hólfi, lotu og raðnúmeri.';
        AmbiguousRespLbl: Label 'Inputs with more than one match and their candidates. When present nothing was written.', Comment = 'is-IS=Færslur með fleiri en eina samsvörun og valkostir þeirra. Þegar til staðar var engu skrifað.';
        ShortagesRespLbl: Label 'Items where the request is more than the van holds after pending usage. The lines are still written.', Comment = 'is-IS=Vörur þar sem beiðnin er meiri en bíllinn á eftir biðnotkun. Línurnar eru samt skrifaðar.';
        SummaryRespLbl: Label 'A short sentence about what was written.', Comment = 'is-IS=Stutt setning um það sem var skrifað.';
        StockSummaryRespLbl: Label 'A short sentence about what was read: the van location and the number of stock lines.', Comment = 'is-IS=Stutt setning um það sem var lesið: bílstaðsetninguna og fjölda birgðalína.';
        NextRespLbl: Label 'What the caller can do next.', Comment = 'is-IS=Það sem kallandi getur gert næst.';
        LocationRespLbl: Label 'The van location.', Comment = 'is-IS=Bílstaðsetningin.';
        StockRespLbl: Label 'Items at the van with inventory, pending usage, available quantity, bin and below-minimum flag.', Comment = 'is-IS=Vörur í bílnum með birgðir, biðnotkun, tiltækt magn, hólf og merki um undir lágmarki.';

    /// <summary>Declares the VisitItem.Register request keys.</summary>
    procedure AddRegisterParameters(var Parameters: JsonArray)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        VisitTexts: Codeunit "Proj. Visit Contract ori";
    begin
        Parameters.Add(Contract.Parameter('projectNo', 'string', true, ProjectNoLbl));
        Parameters.Add(Contract.Parameter('taskNo', 'string', true, TaskNoLbl));
        Parameters.Add(Contract.Parameter('items', 'array', true, ItemsLbl));
        Parameters.Add(Contract.Parameter('date', 'string', false, DateLbl));
        Parameters.Add(Contract.Parameter('resourceNo', 'string', false, VisitTexts.ResourceNoText()));
        Parameters.Add(Contract.Parameter('clientRequestId', 'string', false, ClientRequestLbl));
    end;

    /// <summary>Declares the VanStock.Get request keys.</summary>
    procedure AddStockParameters(var Parameters: JsonArray)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        VisitTexts: Codeunit "Proj. Visit Contract ori";
    begin
        Parameters.Add(Contract.Parameter('itemFilter', 'string', false, ItemFilterLbl));
        Parameters.Add(Contract.Parameter('belowMinimumOnly', 'boolean', false, BelowMinimumLbl));
        Parameters.Add(Contract.Parameter('resourceNo', 'string', false, VisitTexts.ResourceNoText()));
    end;

    /// <summary>Declares the VisitItem.Register response.</summary>
    procedure AddRegisterResponse(var Response: JsonObject)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.ResponseField('status', 'string', StatusLbl));
        Fields.Add(Contract.ResponseField('lines', 'array', LinesRespLbl));
        Fields.Add(Contract.ResponseField('ambiguous', 'array', AmbiguousRespLbl));
        Fields.Add(Contract.ResponseField('shortages', 'array', ShortagesRespLbl));
        Fields.Add(Contract.ResponseField('replayed', 'boolean', ReplayedRespTxt));
        Fields.Add(Contract.ResponseField('summary', 'string', SummaryRespLbl));
        Fields.Add(Contract.ResponseField('nextSteps', 'array', NextRespLbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
    end;

    /// <summary>Declares the VanStock.Get response.</summary>
    procedure AddStockResponse(var Response: JsonObject)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.ResponseField('status', 'string', StatusLbl));
        Fields.Add(Contract.ResponseField('location', 'string', LocationRespLbl));
        Fields.Add(Contract.ResponseField('items', 'array', StockRespLbl));
        Fields.Add(Contract.ResponseField('summary', 'string', StockSummaryRespLbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
    end;

    /// <summary>Documents the refusals of VisitItem.Register, one entry per code (#283).</summary>
    procedure AddRegisterErrors(var Errors: JsonArray)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, RegisterPermissionDeniedWhenTxt, RegisterPermissionDeniedFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, RegisterMissingParameterWhenTxt, RegisterMissingParameterFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, RegisterInvalidParameterFormatWhenTxt, RegisterInvalidParameterFormatFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, RegisterUnknownParameterWhenTxt, RegisterUnknownParameterFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, RegisterRecordNotFoundWhenTxt, RegisterRecordNotFoundFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, RegisterConflictingIdentifiersWhenTxt, RegisterConflictingIdentifiersFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, RegisterPreconditionFailedWhenTxt, RegisterPreconditionFailedFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, RegisterBusinessCentralErrorWhenTxt, RegisterBusinessCentralErrorFixTxt));
    end;

    /// <summary>Documents the refusals of VanStock.Get, one entry per code (#283).</summary>
    procedure AddStockErrors(var Errors: JsonArray)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, StockPermissionDeniedWhenTxt, StockPermissionDeniedFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, StockInvalidParameterFormatWhenTxt, StockInvalidParameterFormatFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, StockUnknownParameterWhenTxt, StockUnknownParameterFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, StockRecordNotFoundWhenTxt, StockRecordNotFoundFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, StockConflictingIdentifiersWhenTxt, StockConflictingIdentifiersFixTxt));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, StockPreconditionFailedWhenTxt, StockPreconditionFailedFixTxt));
    end;

    procedure RefusedText(): Text
    begin
        exit(RefusedLbl);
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

    procedure PreconditionNext(): Text
    begin
        exit(PreconditionNextLbl);
    end;

    procedure IsolatedNext(): Text
    begin
        exit(IsolatedNextLbl);
    end;

    procedure RetryNext(): Text
    begin
        exit(RetryNextLbl);
    end;

    procedure NoVanNext(): Text
    begin
        exit(NoVanNextLbl);
    end;

    procedure NoSheetNext(): Text
    begin
        exit(NoSheetNextLbl);
    end;

    procedure LockedLineNext(): Text
    begin
        exit(LockedLineNextLbl);
    end;

    procedure ChooseNext(): Text
    begin
        exit(ChooseNextLbl);
    end;

    procedure SerialNext(): Text
    begin
        exit(SerialNextLbl);
    end;

    procedure TrackedNext(): Text
    begin
        exit(TrackedNextLbl);
    end;

    procedure BlockedNext(): Text
    begin
        exit(BlockedNextLbl);
    end;
}
