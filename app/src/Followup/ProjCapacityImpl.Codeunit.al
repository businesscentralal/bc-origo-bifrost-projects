namespace Origo.Bifrost.Projects;

using Microsoft.Projects.Resources.Resource;
using Origo.Bifrost;

/// <summary>Exposes the Projects.ResourceCapacity.Get message and its localized read-only contract.</summary>
codeunit 70013598 "Proj. Capacity Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    var
        Text1Lbl: Label 'Remove the unknown parameter.', Comment = 'is-IS=Fjarlægðu óþekkta viðfangið.';
        Text2Lbl: Label 'Send the parameter named in the refusal.', Comment = 'is-IS=Sendu viðfangið sem nefnt er í synjuninni.';
        Text3Lbl: Label 'Use the parameter type and length listed in the help.', Comment = 'is-IS=Notaðu gagnategund og lengd viðfangs sem tilgreind eru í hjálpinni.';
        Text4Lbl: Label 'Optional exact resource number.', Comment = 'is-IS=Valfrjálst nákvæmt forðanúmer.';
        Text5Lbl: Label 'Ask an administrator for BIFROST Read ori and the Projects read permissions.', Comment = 'is-IS=Biddu kerfisstjóra um BIFROST Read ori og lesheimildir fyrir verkefni.';
        Text6Lbl: Label 'Use day, week, month, quarter or year.', Comment = 'is-IS=Notaðu day, week, month, quarter eða year.';
        Text7Lbl: Label 'Narrow the date range.', Comment = 'is-IS=Þrengdu dagsetningabilið.';
        Text8Lbl: Label 'Use a resource belonging to the selected resource group.', Comment = 'is-IS=Notaðu forða sem tilheyrir völdum forðaflokki.';
        Text10Lbl: Label 'resource no.', Comment = 'is-IS=forðanúmer';
        Text12Lbl: Label 'Each row contains resourceNo, fromDate, toDate, capacity, timeSheetHours and usage. Capacity and usage use the resource base unit; timeSheetHours is the native time-sheet quantity. It counts every time-sheet status and line type, absence included, on the days inside the period.', Comment = 'is-IS=Hver lína inniheldur resourceNo, fromDate, toDate, capacity, timeSheetHours og usage. Afkastageta og notkun eru í grunneiningu forðans; timeSheetHours er magn úr tímaskýrslum. Allar stöður tímaskýrslu og allar línutegundir teljast með, líka fjarvera, fyrir dagana innan tímabilsins.';
        Text13Lbl: Label 'The requested calendar period type.', Comment = 'is-IS=Umbeðin tegund almanakstímabils.';
        Text14Lbl: Label 'A required date or periodType is missing.', Comment = 'is-IS=Nauðsynlega dagsetningu eða periodType vantar.';
        Text15Lbl: Label 'A parameter has the wrong JSON type, date format or identifier length.', Comment = 'is-IS=Viðfang hefur ranga JSON-gagnategund, dagsetningasnið eða lengd auðkennis.';
        Text16Lbl: Label 'A key is not declared by this contract.', Comment = 'is-IS=Lykill er ekki skilgreindur í þessum samningi.';
        Text17Lbl: Label 'The periodType or date range is invalid.', Comment = 'is-IS=periodType eða dagsetningabil er ógilt.';
        Text18Lbl: Label 'The requested range crosses more than 53 calendar periods.', Comment = 'is-IS=Umbeðið bil nær yfir fleiri en 53 almanakstímabil.';
        Text19Lbl: Label 'An explicit resource or resource group does not exist.', Comment = 'is-IS=Tilgreindur forði eða forðaflokkur er ekki til.';
        Text20Lbl: Label 'Pass an existing identifier.', Comment = 'is-IS=Sendu auðkenni sem er til.';
        Text21Lbl: Label 'The resource does not belong to the selected group.', Comment = 'is-IS=Forðinn tilheyrir ekki völdum flokki.';
        Text22Lbl: Label 'A required native table is not readable or Projects is disabled.', Comment = 'is-IS=Ekki er hægt að lesa nauðsynleg gögn eða verkefni eru óvirk.';

    /// <summary>Checks company enablement and every required native read permission.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Capacity: Codeunit "Projects Capacity ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.ResourceCapacity.Get") then
            exit(false);
        exit(Capacity.IsEnabled());
    end;

    /// <summary>Identifies the resource table for discovery.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::Resource);
    end;

    /// <summary>Returns the localized purpose.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Reads resource capacity, time-sheet hours and posted usage by calendar period.', Comment = 'is-IS=Les afkastagetu forða, tíma úr tímaskýrslum og bókaða notkun eftir almanakstímabili.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, resource, capacity, time sheet, usage', Comment = 'is-IS=verkefni, forði, afkastageta, tímaskýrsla, notkun';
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
        exit("Msg Direction ori"::Outbound);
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

    /// <summary>Describes optional exact resource selectors.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Target.Add(Contract.TargetEntry('data.resourceNo', Text10Lbl, Text4Lbl));
        exit(true);
    end;

    /// <summary>Declares every key read by the capacity engine.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Capacity: Codeunit "Projects Capacity ori";
    begin
        Parameters := Capacity.Parameters();
        exit(true);
    end;

    /// <summary>Describes per-resource/per-period response rows.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.Parameter('rows', 'array', true, Text12Lbl));
        Fields.Add(Contract.Parameter('periodType', 'string', true, Text13Lbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Describes stable refusal codes and corrective next steps.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, Text14Lbl, Text2Lbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, Text15Lbl, Text3Lbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, Text16Lbl, Text1Lbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, Text17Lbl, Text6Lbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::LimitExceeded, Text18Lbl, Text7Lbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, Text19Lbl, Text20Lbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, Text21Lbl, Text8Lbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, Text22Lbl, Text5Lbl));
        exit(true);
    end;

    /// <summary>Declares read-only idempotent behavior.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'read');
        Effect.Add('idempotent', true);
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
        Envelope: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Row: JsonObject;
        Rows: JsonArray;
        TitleLbl: Label 'Monthly resource capacity', Comment = 'is-IS=Mánaðarleg afkastageta forða';
    begin
        Request.Add('resourceNo', 'RESOURCE-001');
        Request.Add('periodType', 'month');
        Request.Add('fromDate', '2026-01-01');
        Request.Add('toDate', '2026-01-31');
        Envelope.Add('type', 'Projects.ResourceCapacity.Get');
        Envelope.Add('data', Request);
        Row.Add('resourceNo', 'RESOURCE-001');
        Row.Add('fromDate', '2026-01-01');
        Row.Add('toDate', '2026-01-31');
        Row.Add('capacity', 160);
        Row.Add('timeSheetHours', 120);
        Row.Add('usage', 112);
        Rows.Add(Row);
        Response.Add('status', 'Success');
        Response.Add('periodType', 'month');
        Response.Add('rows', Rows);
        Example.Add('title', TitleLbl);
        Example.Add('request', Envelope);
        Example.Add('response', Response);
        Examples.Add(Example);
        exit(true);
    end;

    /// <summary>Returns localized operation help.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := GetDescription();
        exit(true);
    end;

    /// <summary>Explains calendar boundaries and the independent quantity sources.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Read only. Dates are inclusive; weeks end Sunday and partial periods are clipped. At most 53 periods are allowed. Select by exact resourceNo and/or resourceGroupNo; omit both for all visible resources. Capacity sums Res. Capacity Entry. timeSheetHours sums the day entries of the resource''s open and archived time sheets (found through the time sheet header), on the days inside each period. Every status and line type counts, absence too. usage sums Res. Ledger Entry Usage quantities in the resource base unit by posting date, including negative corrections; Sale entries are excluded. Time-sheet hours and usage overlap and must not be added together. Missing entries return zero. No business data is changed.', Comment = 'is-IS=Aðeins til lestrar. Dagsetningar eru meðtaldar; vikum lýkur á sunnudegi og hlutatímabil afmarkast af dagsetningabilinu. Mest 53 tímabil eru leyfð. Veldu nákvæmt resourceNo og/eða resourceGroupNo; slepptu báðum fyrir alla sýnilega forða. capacity leggur saman afkastafærslur forða. timeSheetHours leggur saman dagfærslur í opnum tímaskýrslum forðans og tímaskýrslum í safni (sem finnast út frá haus tímaskýrslunnar), fyrir dagana innan hvers tímabils. Allar stöður og allar línutegundir teljast með, líka fjarvera. usage leggur saman bókaða notkun í grunneiningu forðans eftir bókunardegi, þar með taldar neikvæðar leiðréttingar; sölufærslur eru undanskildar. Tímar og notkun skarast og má ekki leggja saman. Engar færslur skila núlli. Engum viðskiptagögnum er breytt.';
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    /// <summary>Checks effective permissions before licensing and executes the read-only request.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Capacity: Codeunit "Projects Capacity ori";
        Input: Codeunit "Projects Followup Input ori";
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.ResourceCapacity.Get") then
            exit;
        if not Capacity.IsEnabled() then begin
            Input.Refuse(Argument, "Bifrost Error Code ori"::PermissionDenied, '', Text5Lbl);
            exit;
        end;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Capacity.Execute(Argument);
    end;
}
