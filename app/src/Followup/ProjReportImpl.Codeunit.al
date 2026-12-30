namespace Origo.Bifrost.Projects;

using Microsoft.Projects.Project.Job;
using Origo.Bifrost;

/// <summary>Exposes typed read-only native project reports without arbitrary report execution.</summary>
codeunit 70013546 "Proj. Report Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    var
        PermissionLbl: Label 'Ask an administrator for BIFROST Read ori and native project report read permissions.', Comment = 'is-IS=Biddu kerfisstjóra um BIFROST Read ori og innbyggðar lesheimildir fyrir verkefnaskýrslur.';

    /// <summary>Checks every native data read before advertising availability.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Adapter: Codeunit "Projects Report ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.Report.Get") then
            exit(false);
        exit(Adapter.IsEnabled());
    end;

    /// <summary>Identifies the project filter table.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::Job);
    end;

    /// <summary>Returns the localized report purpose.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Reads standard project Actual to Budget, Analysis, WIP to G/L or Register reports as typed rows or a base64 PDF.', Comment = 'is-IS=Les staðlaðar verkefnaskýrslur um rauntölur og áætlun, greiningu, verk í vinnslu í fjárhag eða færsluskrá sem gagnaðar línur eða base64 PDF.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns matching discovery terms in both supported languages.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'project, report, budget, analysis, register', Comment = 'is-IS=verkefni, skýrsla, áætlun, greining, færsluskrá';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Returns the localized type selection explanation.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit(GetDescription());
    end;

    /// <summary>Declares a read-only outbound type.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Outbound);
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

    /// <summary>The typed data filters fully describe the target.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        exit(false);
    end;

    /// <summary>Shares the exact runtime parameter declaration.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Adapter: Codeunit "Projects Report ori";
    begin
        Parameters := Adapter.Parameters();
        exit(true);
    end;

    /// <summary>Describes the selected format and native report result.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
        ReportTxt: Label 'The report from the request.', Locked = true;
        FormatTxt: Label 'The format from the request: json or pdf.', Locked = true;
        ContentTypeTxt: Label 'For pdf: application/pdf.', Locked = true;
        RowsLbl: Label 'For json: typed native report detail rows; no data is an empty list. Actual-to-budget rows contain quantities, costs and prices for budget, actual and difference. Analysis rows contain budget, actual, billable and invoiced costs and prices. WIP rows contain account, posting group, WIP amounts, G/L balance and difference. Register rows contain native ledger identifiers and amounts. All monetary amounts are LCY.', Comment = 'is-IS=Fyrir json: gagnaðar ítarlínur innbyggðu skýrslunnar; engin gögn eru tómur listi. Rauntölur og áætlun innihalda magn, kostnað og verð fyrir áætlun, rauntölur og mismun. Greining inniheldur áætlaðan, raunverulegan, reikningshæfan og reikningsfærðan kostnað og verð. Verk í vinnslu innihalda reikning, bókunarflokk, fjárhæðir, fjárhagsstöðu og mismun. Færsluskrá inniheldur innbyggð færsluauðkenni og fjárhæðir. Allar fjárhæðir eru í SGM.';
        PdfLbl: Label 'For pdf: the native standard-layout PDF encoded as base64, with contentType application/pdf. Captions follow the message language; dates and numbers follow the user''s Format Region, else the culture of that language. JSON rows are not affected by the report language or Format Region.', Comment = 'is-IS=Fyrir pdf: PDF með innbyggðu staðlaðri útliti, kóðað sem base64, með contentType application/pdf. Yfirskriftir fylgja tungumáli skeytisins; dagsetningar og tölur fylgja sniðsvæði notandans, annars menningu þess tungumáls. JSON-raðir verða ekki fyrir áhrifum af tungumáli skýrslu eða sniðsvæði.';
        StagedFlagLbl: Label 'For pdf with output staged: true. The response then has no pdfBase64.', Comment = 'is-IS=Fyrir pdf með output staged: true. Svarið inniheldur þá ekki pdfBase64.';
        StagingIdLbl: Label 'For output staged: lowercase GUID of the staged PDF owned by the caller; chain it as @N.stagingId into later playbook steps.', Comment = 'is-IS=Fyrir output staged: GUID í lágstöfum fyrir PDF-skjalið í bið sem kallari á; keðjaðu það sem @N.stagingId í síðari skref.';
        FileNameLbl: Label 'For output staged: file name Entity-No.pdf, for example ProjectAnalysis-PROJECT-001.pdf.', Comment = 'is-IS=Fyrir output staged: skráarheiti Entity-No.pdf, til dæmis ProjectAnalysis-PROJECT-001.pdf.';
        ByteSizeLbl: Label 'For output staged: size of the raw PDF in bytes.', Comment = 'is-IS=Fyrir output staged: stærð hrárrar PDF-skrár í bætum.';
    begin
        Fields.Add(Contract.Parameter('report', 'string', true, ReportTxt));
        Fields.Add(Contract.Parameter('format', 'string', true, FormatTxt));
        Fields.Add(Contract.Parameter('contentType', 'string', false, ContentTypeTxt));
        Fields.Add(Contract.Parameter('rows', 'array', false, RowsLbl));
        Fields.Add(Contract.Parameter('pdfBase64', 'string', false, PdfLbl));
        Fields.Add(Contract.Parameter('staged', 'boolean', false, StagedFlagLbl));
        Fields.Add(Contract.Parameter('stagingId', 'string', false, StagingIdLbl));
        Fields.Add(Contract.Parameter('fileName', 'string', false, FileNameLbl));
        Fields.Add(Contract.Parameter('byteSize', 'integer', false, ByteSizeLbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Describes declared input and permission refusals with corrective next steps.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
        MissingWhenTxt: Label 'report or format is missing; projectNo is missing for actualToBudget, analysis or wipToGL, or when taskNo is sent; registerNo is missing for register; or only one of fromDate and toDate is sent.', Locked = true;
        FormatWhenTxt: Label 'A key has the wrong JSON type, is too long, or is not a valid date or whole number.', Locked = true;
        ValueWhenTxt: Label 'report, format or output has a value that is not listed for the key; output is staged with format json; registerNo is 0 or is sent with another report than register; taskNo is sent with wipToGL; or toDate is before fromDate.', Locked = true;
        ValueFixTxt: Label 'Send a listed value in the key named by parameter, or leave out a key that does not apply to the report.', Locked = true;
        NotFoundWhenTxt: Label 'projectNo, taskNo or registerNo names no existing record.', Locked = true;
        ConflictWhenTxt: Label 'taskNo exists, but not in the project in projectNo.', Locked = true;
        ConflictFixTxt: Label 'Send a task that belongs to the project.', Locked = true;
        PermissionWhenTxt: Label 'The caller cannot read a table the reports use, or Projects is turned off for this company.', Locked = true;
        PermissionFixTxt: Label 'Ask an administrator for BIFROST Read ori and native project report read permissions, and to check that Projects is turned on.', Locked = true;
        NativeWhenTxt: Label 'Business Central could not run the report.', Locked = true;
        NativeFixTxt: Label 'Correct the reported Business Central error and retry.', Locked = true;
    begin
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::MissingParameter, MissingWhenTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, FormatWhenTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::InvalidParameter, ValueWhenTxt, ValueFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::RecordNotFound, NotFoundWhenTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::ConflictingIdentifiers, ConflictWhenTxt, ConflictFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::PermissionDenied, PermissionWhenTxt, PermissionFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::BusinessCentralError, NativeWhenTxt, NativeFixTxt);
        Contract.AddUnknownKey(Errors, false);
        Contract.AddSwitchedOff(Errors, false);
        exit(true);
    end;

    /// <summary>Declares read-only, non-idempotent behavior because staged output creates a staging row.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'read');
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

    /// <summary>Provides inline analysis and staged PDF examples with playbook chaining.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Example: JsonObject;
        Envelope: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Row: JsonObject;
        Rows: JsonArray;
        StagedTitleLbl: Label 'Stage a project analysis PDF for the next playbook step', Comment = 'is-IS=Settu PDF-verkefnagreiningu í bið fyrir næsta skref verkflæðis';
        ChainLbl: Label 'In playbook step N, request output staged. In the next Email.Draft.Set step, use attachments: [{"stagingId": "@N.stagingId"}]. The attachment consumes the staged PDF; no pdfBase64 is passed between steps.', Comment = 'is-IS=Í skrefi N í verkflæði skaltu biðja um output staged. Í næsta Email.Draft.Set skrefi skaltu nota attachments: [{"stagingId": "@N.stagingId"}]. Viðhengið tekur PDF-skjalið úr bið; ekkert pdfBase64 er sent á milli skrefa.';
        TitleLbl: Label 'Project analysis in local currency', Comment = 'is-IS=Verkefnagreining í staðbundnum gjaldmiðli';
    begin
        Request.Add('report', 'analysis');
        Request.Add('format', 'json');
        Request.Add('projectNo', 'PROJECT-001');
        Request.Add('taskNo', 'TASK-001');
        Request.Add('fromDate', '2026-01-01');
        Request.Add('toDate', '2026-01-31');
        Envelope.Add('type', 'Projects.Report.Get');
        Envelope.Add('data', Request);
        Row.Add('projectNo', 'PROJECT-001');
        Row.Add('taskNo', 'TASK-001');
        Row.Add('description', 'Project analysis');
        Row.Add('budgetPriceLCY', 1000);
        Row.Add('actualPriceLCY', 300);
        Row.Add('billablePriceLCY', 1000);
        Row.Add('invoicedPriceLCY', 0);
        Row.Add('budgetCostLCY', 800);
        Row.Add('actualCostLCY', 240);
        Row.Add('billableCostLCY', 800);
        Row.Add('invoicedCostLCY', 0);
        Rows.Add(Row);
        Response.Add('status', 'Success');
        Response.Add('report', 'analysis');
        Response.Add('format', 'json');
        Response.Add('rows', Rows);
        Example.Add('title', TitleLbl);
        Example.Add('request', Envelope);
        Example.Add('response', Response);
        Examples.Add(Example);

        Clear(Example);
        Clear(Envelope);
        Clear(Request);
        Clear(Response);
        Request.Add('report', 'analysis');
        Request.Add('format', 'pdf');
        Request.Add('projectNo', 'PROJECT-001');
        Request.Add('output', 'staged');
        Envelope.Add('type', 'Projects.Report.Get');
        Envelope.Add('data', Request);
        Response.Add('status', 'Success');
        Response.Add('report', 'analysis');
        Response.Add('format', 'pdf');
        Response.Add('staged', true);
        Response.Add('stagingId', '00000000-0000-0000-0000-000000000001');
        Response.Add('contentType', 'application/pdf');
        Response.Add('fileName', 'ProjectAnalysis-PROJECT-001.pdf');
        Response.Add('byteSize', 431);
        Example.Add('title', StagedTitleLbl);
        Example.Add('request', Envelope);
        Example.Add('response', Response);
        Example.Add('notes', ChainLbl);
        Examples.Add(Example);
        exit(true);
    end;

    /// <summary>Returns the localized report overview.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := GetDescription();
        exit(true);
    end;

    /// <summary>Explains exact filters, default layout, date scope and no-write behavior.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Read only: nothing is posted or changed. Monetary amounts use local currency. Date filters are inclusive and apply to posting dates and planning dates. Analysis uses fixed budget, actual, billable and invoiced price/cost columns. With format json it leaves out every task, of any type, whose selected amounts are all zero; the pdf is the standard report and shows headings and totals as that report does. wipToGL accepts project and dates; taskNo is refused. register requires registerNo and intersects optional project/task/date filters. Custom layouts and scheduling are not supported.', Comment = 'is-IS=Aðeins til lestrar: ekkert er bókað eða breytt. Fjárhæðir eru í staðbundnum gjaldmiðli. Dagsetningasíur eru meðtaldar og gilda um bókunar- og áætlunardagsetningar. Greining notar fasta verð- og kostnaðardálka fyrir áætlun, rauntölur, reikningshæfar og reikningsfærðar fjárhæðir. Með format json sleppir hún öllum verkhlutum, af hvaða tegund sem er, þar sem allar valdar fjárhæðir eru núll; pdf er staðlaða skýrslan og sýnir yfirskriftir og samtölur eins og hún gerir. wipToGL tekur verkefni og dagsetningar; taskNo er hafnað. register krefst registerNo og sker saman valfrjálsar verkefnis-, verkhluta- og dagsetningasíur. Sérsniðin útlit og tímasetning eru ekki studd.';
        StagedNotesLbl: Label 'Output staged (format pdf only) creates a staging row owned by the caller and returns stagingId, fileName and byteSize instead of pdfBase64; chain it as @N.stagingId, for example into Email.Draft.Set attachments. The consuming step takes the row; abandoned rows are removed by Blob Staging retention (default one week).', Comment = 'is-IS=Output staged (aðeins format pdf) býr til biðröðarfærslu í eigu kallara og skilar stagingId, fileName og byteSize í stað pdfBase64; keðjaðu það sem @N.stagingId, til dæmis í viðhengi Email.Draft.Set. Skrefið sem notar færsluna tekur hana; yfirgefnar færslur eru fjarlægðar með varðveislu Blob Staging (sjálfgefið ein vika).';
    begin
        Notes := NotesLbl + ' ' + StagedNotesLbl;
        exit(true);
    end;

    /// <summary>Checks effective read rights before licensing and executes only a validated standard report.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Adapter: Codeunit "Projects Report ori";
        Input: Codeunit "Projects Followup Input ori";
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.Report.Get") then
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
