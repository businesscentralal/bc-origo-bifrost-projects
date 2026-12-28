namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Localized contracts for the preview, transfer and standard journal posting workflow.</summary>
codeunit 70013468 "TS Journal Contract ori"
{
    Access = Internal;

    var
        WorkflowTxt: Label 'Preview approved hours, transfer the same selection, then review and post the project journal in Business Central. Projects.TimeSheet.Post is the separate immediate-posting operation.', Locked = true, Comment = 'is-IS=Forskoðaðu samþykktar stundir, flyttu sama val og farðu síðan yfir og bókaðu verkbókina í Business Central. Projects.TimeSheet.Post er aðskilin aðgerð sem bókar strax.';
        FilterTxt: Label 'Optional exact filter; supplied filters are combined with AND. Unknown identifiers are refused.', Locked = true, Comment = 'is-IS=Valfrjáls nákvæm sía; innsendar síur eru sameinaðar með OG. Óþekktum auðkennum er hafnað.';
        DateTxt: Label 'Optional ISO date boundary for time sheet days.', Locked = true, Comment = 'is-IS=Valfrjáls ISO-dagsetning sem afmarkar tímaskýrsludaga.';
        TemplateTxt: Label 'Existing project journal template.', Locked = true, Comment = 'is-IS=Fyrirliggjandi verkbókarsniðmát.';
        BatchTxt: Label 'Existing project journal batch. Existing lines remain unchanged; preview posts the whole resulting batch.', Locked = true, Comment = 'is-IS=Fyrirliggjandi verkbók. Fyrirliggjandi línur haldast óbreyttar; forskoðun bókar alla bókina eftir flutning.';
        MethodTxt: Label 'Standard (default): one number per line. ByDate: one per date in date order. Single: one for all lines, taken for the earliest date. ByDate and Single require a batch number series. Existing document groups must match standard posting sequence; the series is never saved.', Locked = true, Comment = 'is-IS=Standard (sjálfgefið): eitt númer á línu. ByDate: eitt á dagsetningu í dagsetningarröð. Single: eitt á allar línur, tekið fyrir fyrstu dagsetningu. ByDate og Single krefjast númeraraðar á bókinni. Fyrirliggjandi fylgiskjalahópar verða að fylgja staðlaðri bókunarröð; númeraröðin er aldrei vistuð.';
        CountTxt: Label 'Optional expected number of new journal lines, after duplicate days are skipped; checked whenever supplied.', Locked = true, Comment = 'is-IS=Valfrjáls væntur fjöldi nýrra verkbókarlína eftir að tvíteknum dögum er sleppt; alltaf athugað þegar sent.';
        LinesTxt: Label 'New journal lines with source day, resource, project, task, quantity, chargeable, line type, document number, prices and dimensions. Linked planning lines retain their standard line type.', Locked = true, Comment = 'is-IS=Nýjar verkbókarlínur með upprunadegi, forða, verkefni, verkhluta, magni, reikningshæfni, línugerð, fylgiskjalsnúmeri, verðum og víddum. Tengdar áætlunarlínur halda staðlaðri línugerð.';
        EntriesTxt: Label 'Actual project, resource, planning and G/L inserts observed during rolled-back standard whole-batch posting, including existing lines counted by existingLineCount.', Locked = true, Comment = 'is-IS=Raunverulegar innsetningar verkefnis-, forða-, áætlunar- og fjárhagsfærslna úr afturkallaðri staðlaðri bókun allrar bókarinnar, þar á meðal fyrirliggjandi línur taldar í existingLineCount.';
        ErrorsTxt: Label 'Blocking errors name the batch and journal line where known, and the time sheet, line and date only when attributable to a source day.', Locked = true, Comment = 'is-IS=Villur sem stöðva aðgerð nefna bók og verkbókarlínu þegar þekkt og tímaskýrslu, línu og dagsetningu aðeins þegar rekja má villuna til upprunadags.';
        PermissionTxt: Label 'Assign PROJ TS POST ori together with BIFROST Read ori.', Locked = true, Comment = 'is-IS=Úthlutaðu PROJ TS POST ori ásamt BIFROST Read ori.';
        ReadTxt: Label 'Simulates suggestion and standard whole-batch posting, then rolls back every write, including number series. Returns no predicted entries.', Locked = true, Comment = 'is-IS=Hermir tillögur og staðlaða bókun allrar bókarinnar og afturkallar síðan öll skrif, þar á meðal númeraraðir. Skilar engum áætluðum færslum.';
        WriteTxt: Label 'Appends journal lines only. Posts nothing, changes no existing line and never advances the number series. A failed call rolls back all its journal writes.', Locked = true, Comment = 'is-IS=Bætir aðeins við verkbókarlínum. Bókar ekkert, breytir engri fyrirliggjandi línu og færir númeraröð aldrei áfram. Misheppnað kall afturkallar öll eigin skrif í verkbók.';
        CountMismatchTxt: Label 'expectedCount is not the number of journal lines this call creates. Nothing is transferred, and blockingErrors is empty.', Locked = true, Comment = 'is-IS=expectedCount er ekki fjöldi verkbókarlína sem kallið stofnar. Ekkert er flutt og blockingErrors er tómur.';
        CountNextTxt: Label 'Run Projects.TimeSheet.PreviewPost with the same filters and send the count it returns as expectedCount.', Locked = true, Comment = 'is-IS=Keyrðu Projects.TimeSheet.PreviewPost með sömu síum og sendu fjöldann sem það skilar sem expectedCount.';
        RetryTxt: Label 'Correct the named parameter, time sheet day or batch setup and retry. Allowed documentNoMethod values: Standard, ByDate, Single.', Locked = true, Comment = 'is-IS=Leiðréttu tilgreint viðfang, tímaskýrsludag eða bókaruppsetningu og reyndu aftur. Leyfileg gildi documentNoMethod: Standard, ByDate, Single.';

    /// <summary>Declares the shared selection and transfer-only count check.</summary>
    procedure AddParameters(Preview: Boolean; var Parameters: JsonArray): Boolean
    var
        Mgt: Codeunit "Msg Contract Mgt ori";
        Parameter: JsonObject;
        ParameterName: Text;
        Keys: List of [Text];
    begin
        Parameter := Mgt.Parameter('journalTemplate', 'string', true, TemplateTxt);
        Parameter.Add('maxLength', 10);
        Parameters.Add(Parameter);
        Parameter := Mgt.Parameter('journalBatch', 'string', true, BatchTxt);
        Parameter.Add('maxLength', 10);
        Parameters.Add(Parameter);
        Parameters.Add(Mgt.Parameter('startingDate', 'date', false, DateTxt));
        Parameters.Add(Mgt.Parameter('endingDate', 'date', false, DateTxt));
        Keys.Add('resourceNo');
        Keys.Add('projectNo');
        Keys.Add('taskNo');
        Keys.Add('timeSheetNo');
        foreach ParameterName in Keys do begin
            Parameter := Mgt.Parameter(ParameterName, 'string', false, FilterTxt);
            Parameter.Add('maxLength', 20);
            Parameters.Add(Parameter);
        end;
        Parameters.Add(Mgt.Parameter('documentNoMethod', 'string', false, MethodTxt));
        if not Preview then
            Parameters.Add(Mgt.Parameter('expectedCount', 'integer', false, CountTxt));
        exit(true);
    end;

    /// <summary>Declares a version-one JSON data envelope.</summary>
    procedure GetEnvelope(MessageType: Enum "Message Type ori"; var Envelope: JsonObject): Boolean
    begin
        Envelope.Add('dataRequired', true);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        exit(true);
    end;

    /// <summary>Identifies the destination batch.</summary>
    procedure GetTarget(MessageType: Enum "Message Type ori"; var Target: JsonArray): Boolean
    var
        Mgt: Codeunit "Msg Contract Mgt ori";
    begin
        Target.Add(Mgt.TargetEntry('data.journalTemplate', 'string', TemplateTxt));
        Target.Add(Mgt.TargetEntry('data.journalBatch', 'string', BatchTxt));
        exit(true);
    end;

    /// <summary>Documents suggested lines, actual posting effects and contextual errors.</summary>
    procedure GetResponse(MessageType: Enum "Message Type ori"; var Response: JsonObject): Boolean
    var
        Mgt: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Mgt.ResponseField('lines', 'array', LinesTxt));
        Fields.Add(Mgt.ResponseField('totals', 'object', LinesTxt));
        Fields.Add(Mgt.ResponseField('skipped', 'array', FilterTxt));
        Fields.Add(Mgt.ResponseField('warnings', 'array', LinesTxt));
        Fields.Add(Mgt.ResponseField('blockingErrors', 'array', ErrorsTxt));
        if MessageType = MessageType::"Projects.TimeSheet.PreviewPost" then
            Fields.Add(Mgt.ResponseField('entries', 'array', EntriesTxt));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Publishes refusal codes and localized corrective guidance.</summary>
    procedure GetErrors(MessageType: Enum "Message Type ori"; var Errors: JsonArray): Boolean
    var
        Mgt: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(Mgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, RetryTxt, RetryTxt, RetryTxt));
        Errors.Add(Mgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, RetryTxt, RetryTxt, RetryTxt));
        Errors.Add(Mgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, RetryTxt, RetryTxt, RetryTxt));
        Errors.Add(Mgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, FilterTxt, FilterTxt, RetryTxt));
        Errors.Add(Mgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, MethodTxt, MethodTxt, RetryTxt));
        Errors.Add(Mgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, PermissionTxt, PermissionTxt, PermissionTxt));
        if MessageType = MessageType::"Projects.TimeSheet.TransferToJournal" then
            Errors.Add(Mgt.ErrorEntry("Bifrost Error Code ori"::ConfirmationMismatch, CountMismatchTxt, CountMismatchTxt, CountNextTxt));
        Errors.Add(Mgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, ErrorsTxt, ErrorsTxt, RetryTxt));
        exit(true);
    end;

    /// <summary>Declares read-only rollback preview or idempotent journal append.</summary>
    procedure GetEffect(MessageType: Enum "Message Type ori"; var Effect: JsonObject): Boolean
    begin
        if MessageType = MessageType::"Projects.TimeSheet.PreviewPost" then begin
            Effect.Add('effect', 'read');
            Effect.Add('changes', ReadTxt);
        end else begin
            Effect.Add('effect', 'write');
            Effect.Add('changes', WriteTxt);
        end;
        Effect.Add('idempotent', true);
        Effect.Add('permissionSet', 'BIFROST Read ori, PROJ TS POST ori');
        exit(true);
    end;

    /// <summary>Links all three time-sheet posting choices.</summary>
    procedure GetRelated(MessageType: Enum "Message Type ori"; var Related: JsonArray): Boolean
    var
        Mgt: Codeunit "Msg Contract Mgt ori";
    begin
        Related.Add(Mgt.RelatedEntry('Projects.TimeSheet.PreviewPost', WorkflowTxt));
        Related.Add(Mgt.RelatedEntry('Projects.TimeSheet.TransferToJournal', WorkflowTxt));
        Related.Add(Mgt.RelatedEntry('Projects.TimeSheet.Post', WorkflowTxt));
        Related.Add(Mgt.RelatedEntry('Projects.Usage.Transfer', FilterTxt));
        exit(true);
    end;

    /// <summary>Shows preview, transfer and review/post as separate steps.</summary>
    procedure GetWorkflow(MessageType: Enum "Message Type ori"; var Workflow: JsonObject): Boolean
    var
        Mgt: Codeunit "Msg Contract Mgt ori";
        Steps: JsonArray;
    begin
        Steps.Add(Mgt.WorkflowStep('Projects.TimeSheet.PreviewPost', ReadTxt));
        Steps.Add(Mgt.WorkflowStep('Projects.TimeSheet.TransferToJournal', WriteTxt));
        Workflow.Add('steps', Steps);
        Workflow.Add('text', WorkflowTxt);
        exit(true);
    end;

    /// <summary>Provides a bounded selection example.</summary>
    procedure GetExamples(MessageType: Enum "Message Type ori"; var Examples: JsonArray): Boolean
    var
        Mgt: Codeunit "Msg Contract Mgt ori";
        TypeName: Text;
    begin
        TypeName := MessageType.Names().Get(MessageType.Ordinals().IndexOf(MessageType.AsInteger()));
        Examples.Add(Mgt.Example(WorkflowTxt, '{"type":"' + TypeName + '","data":{"journalTemplate":"PROJECT","journalBatch":"DEFAULT","timeSheetNo":"TS0001","documentNoMethod":"ByDate"}}', '{"status":"Success","created":0,"lines":[]}'));
        exit(true);
    end;

    /// <summary>Explains the three-step workflow in catalogue discovery.</summary>
    procedure GetOverview(MessageType: Enum "Message Type ori"; var Overview: Text): Boolean
    begin
        Overview := WorkflowTxt;
        exit(true);
    end;

    /// <summary>Explains duplicates, linked planning lines and transaction boundaries.</summary>
    procedure GetNotes(MessageType: Enum "Message Type ori"; var Notes: Text): Boolean
    begin
        Notes := LinesTxt + ' ' + MethodTxt;
        exit(true);
    end;
}
