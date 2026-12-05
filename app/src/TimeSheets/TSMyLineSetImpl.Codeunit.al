namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Projects.MyTimeSheetLine.Set: Adds or edits lines and daily hours on the caller's own time sheet while a line is Open or Rejected. (projects#38)</summary>
codeunit 70013589 "TS My Line Set Impl ori" implements "Msg Interface ori", "Msg Contract ori", "Msg Discovery ori"
{
    Access = Internal;

    var
        DescriptionLbl: Label 'Adds or edits lines and daily hours on the caller''s own time sheet while a line is Open or Rejected.', Comment = 'is-IS=Bætir við eða breytir línum og daglegum stundum á eigin tímaskýrslu kallanda meðan lína er opin eða höfnuð.';
        KeywordsLbl: Label 'time sheet, my time sheet, line, hours, register, edit', Comment = 'is-IS=tímaskýrsla, mín tímaskýrsla, lína, stundir, skrá, breyta';
        RefusedLbl: Label 'The time sheet request cannot be processed.', Comment = 'is-IS=Ekki er hægt að vinna úr beiðni um tímaskýrslu.';
        OverviewLbl: Label 'Adds or edits lines on a time sheet whose Owner User ID is the authenticated caller. Submitted and approved lines cannot be changed; an edited rejected line returns to Open for a new submit. All entries are written in one transaction: a Business Central error rolls back the whole call.', Comment = 'is-IS=Bætir við eða breytir línum á tímaskýrslu þar sem Owner User ID er auðkenndur kallandi. Ekki er hægt að breyta innsendum eða samþykktum línum; breytt höfnuð lína verður opin og má senda inn aftur. Allar færslur eru skrifaðar í einni færslu: villa í Business Central afturkallar allt kallið.';
        NotesLbl: Label 'An explicit hours edit that leaves an existing Open or Rejected, unposted line with zero total hours deletes that line and its day details. The result has deleted=true. A zero day stays when other days still have hours. Chargeable-only edits preserve hours and description. Submitted, Approved and posted lines are refused with PreconditionFailed. No separate delete type or flag.', Comment = 'is-IS=Breyting á stundum sem skilur fyrirliggjandi opna eða hafnaða, óbókaða línu eftir með núll stundir samtals eyðir línunni og dagfærslum hennar. Svarið sýnir deleted=true. Dagur með núll stundir helst þegar aðrir dagar hafa enn stundir. Breyting eingöngu á chargeable varðveitir stundir og lýsingu. Innsendum, samþykktum og bókuðum línum er hafnað með PreconditionFailed. Engin sérstök eyðingartegund eða eyðingarflagg.';
        Param0Lbl: Label 'Own time sheet number, maximum 20 characters. Required.', Comment = 'is-IS=Númer eigin tímaskýrslu, mest 20 stafir. Nauðsynlegt.';
        Param1Lbl: Label '1..100 entries. Preferred keys match Projects.TimeSheetLine.Set: type project or resource; projectNo and projectTaskNo for a new project line; hours [{date, quantity}]. Existing keys Job/Resource, taskNo and days [{date, hours}] remain supported. Optional lineNo edits an own Open or Rejected, unposted line; omit to add. Optional chargeable is a JSON boolean; omit to keep the existing value or the Business Central default on a new line. workTypeCode and description are optional. Dates must be inside the sheet period and hours 0..24. Conflicting aliases are refused.', Comment = 'is-IS=1..100 færslur. Ráðlagðir lyklar samsvara Projects.TimeSheetLine.Set: type project eða resource; projectNo og projectTaskNo fyrir nýja verkefnalínu; hours [{date, quantity}]. Eldri lyklar Job/Resource, taskNo og days [{date, hours}] virka áfram. Valfrjálst lineNo breytir eigin opinni eða hafnaðri, óbókaðri línu; sleppt til að bæta við. Valfrjálst chargeable er JSON-sanngildi; sleppt til að halda fyrra gildi eða sjálfgefnu gildi Business Central á nýrri línu. workTypeCode og description eru valfrjáls. Dagsetningar verða að vera innan tímabils og stundir 0..24. Ósamræmanlegum samheitum er hafnað.';
        Resp0Lbl: Label 'The own time sheet.', Comment = 'is-IS=Eigin tímaskýrslan.';
        Resp1Lbl: Label 'One node per entry: lineNo, created, status, totalHours, chargeable and deleted (true when an edited zero-total line was deleted).', Comment = 'is-IS=Einn hnútur á hverja færslu: lineNo, created, status, totalHours, chargeable og deleted (true þegar breyttri línu með núll stundir samtals var eytt).';
        PermissionDeniedNextLbl: Label 'Read the refusal message: your own sheet, your queue or the time sheet permission set.', Comment = 'is-IS=Lestu höfnunarskilaboðin: eigin skýrsla, þín biðröð eða heimildasafn tímaskýrslna.';
        MissingParameterNextLbl: Label 'Send the missing key.', Comment = 'is-IS=Sendu lykilinn sem vantar.';
        InvalidParameterNextLbl: Label 'Use from <= to.', Comment = 'is-IS=Notaðu from <= to.';
        InvalidParameterFormatNextLbl: Label 'Send the key with the documented type.', Comment = 'is-IS=Sendu lykilinn með skráðu tagi.';
        UnknownParameterNextLbl: Label 'Remove the unknown key.', Comment = 'is-IS=Fjarlægðu óþekkta lykilinn.';
        RecordNotFoundNextLbl: Label 'Use an identifier that exists.', Comment = 'is-IS=Notaðu auðkenni sem er til.';
        InvalidLineNextLbl: Label 'Select lines in the status the action needs.', Comment = 'is-IS=Veldu línur í þeirri stöðu sem aðgerðin krefst.';
        BusinessCentralErrorNextLbl: Label 'Correct the Business Central error and retry.', Comment = 'is-IS=Leiðréttu Business Central villuna og reyndu aftur.';
        PreconditionFailedNextLbl: Label 'Add lines first, or run outside an uncommitted batch.', Comment = 'is-IS=Bættu við línum fyrst, eða keyrðu utan óstaðfestrar lotu.';

    /// <summary>Shows the type only to callers with the tables it uses.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        SelfMgt: Codeunit "TS Self Service Mgt ori";
        NativeMgt: Codeunit "TS Native Mgt ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.MyTimeSheetLine.Set") then
            exit(false);
        exit(SelfMgt.CanReadSheets() and NativeMgt.CanMaintainSheets());
    end;

    /// <summary>Uses explicit keys rather than a table-filter envelope.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(0);
    end;

    /// <summary>Returns the localized purpose.</summary>
    procedure GetDescription(): Text[250]
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns discovery terms.</summary>
    procedure GetKeywords(): Text
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Describes selection.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit('Projects.MyTimeSheetLine.Set: ' + DescriptionLbl);
    end;

    /// <summary>Declares the message direction.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Inbound);
    end;

    /// <summary>Declares the version-one JSON request in data.</summary>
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

    /// <summary>The caller identity supplies the scope.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        exit(false);
    end;

    /// <summary>Declares the accepted keys.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(Contract.Parameter('timeSheetNo', 'string', true, Param0Lbl));
        Parameters.Add(Contract.Parameter('lines', 'array', true, Param1Lbl));
        exit(true);
    end;

    /// <summary>Documents the response fields.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.ResponseField('timeSheetNo', 'string', Resp0Lbl));
        Fields.Add(Contract.ResponseField('lines', 'array', Resp1Lbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Documents every refusal with a next step.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, RefusedLbl, PermissionDeniedNextLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, RefusedLbl, MissingParameterNextLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, RefusedLbl, InvalidParameterNextLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, RefusedLbl, InvalidParameterFormatNextLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, RefusedLbl, UnknownParameterNextLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, RefusedLbl, RecordNotFoundNextLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidLine, RefusedLbl, InvalidLineNextLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, RefusedLbl, BusinessCentralErrorNextLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, RefusedLbl, PreconditionFailedNextLbl));
        exit(true);
    end;

    /// <summary>Declares the effect.</summary>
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

    /// <summary>Points to the other self-service and approval types.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Related.Add(Contract.RelatedEntry('Help.MessageTypes.Get', KeywordsLbl));
        exit(true);
    end;

    /// <summary>No workflow beyond the single call.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Provides a request and response example.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Examples.Add(Contract.Example('Projects.MyTimeSheetLine.Set', '{"type":"Projects.MyTimeSheetLine.Set","data":{"timeSheetNo":"TS0001","lines":[{"type":"project","projectNo":"JOB00010","projectTaskNo":"1010","description":"Design","chargeable":false,"hours":[{"date":"2026-11-16","quantity":4}]}]}}', '{"status":"Success","timeSheetNo":"TS0001","lines":[{"lineNo":10000,"created":true,"status":"Open","totalHours":4,"chargeable":false,"deleted":false}]}'));
        exit(true);
    end;

    /// <summary>Describes caller isolation.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := OverviewLbl;
        exit(true);
    end;

    /// <summary>Returns edge cases.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        Parts: Codeunit "TS Contract Parts ori";
    begin
        Notes := NotesLbl;
        Notes += ' ' + Parts.GetProjectGuidance();
        exit(true);
    end;

    /// <summary>Runs the own-only or approver-only check, then the call.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        SelfMgt: Codeunit "TS Self Service Mgt ori";
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.MyTimeSheetLine.Set") then
            exit;
        Argument.AssertVersion1();
        SelfMgt.ExecuteMyLineSet(Argument);
    end;
}
