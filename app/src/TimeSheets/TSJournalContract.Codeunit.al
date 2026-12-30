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
        PermissionTxt: Label 'Assign PROJ TS POST ori together with BIFROST Read ori.', Locked = true, Comment = 'is-IS=Úthlutaðu PROJ TS POST ori ásamt BIFROST Read ori.';
        ReadTxt: Label 'Simulates suggestion and standard whole-batch posting, then rolls back every write, including number series. Returns no predicted entries.', Locked = true, Comment = 'is-IS=Hermir tillögur og staðlaða bókun allrar bókarinnar og afturkallar síðan öll skrif, þar á meðal númeraraðir. Skilar engum áætluðum færslum.';
        WriteTxt: Label 'Appends journal lines only. Posts nothing, changes no existing line and never advances the number series. A failed call rolls back all its journal writes.', Locked = true, Comment = 'is-IS=Bætir aðeins við verkbókarlínum. Bókar ekkert, breytir engri fyrirliggjandi línu og færir númeraröð aldrei áfram. Misheppnað kall afturkallar öll eigin skrif í verkbók.';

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
        IsPreview: Boolean;
        CreatedTxt: Label 'Number of new project journal lines. PreviewPost counts them and rolls them back.', Locked = true;
        CountToSendTxt: Label 'The number to send as expectedCount to Projects.TimeSheet.Post with the same filters. Equals created.', Locked = true;
        SkippedTxt: Label 'Time sheet days left out because they already wait in a project journal: the waiting line with its batch, and reason.', Locked = true;
        WarningsTxt: Label 'What to review before posting, each with message: a line linked to a planning line, a chargeable line for work that already has a billable planning line, a line without a document number, or a time sheet that also has approved usage lines.', Locked = true;
        JournalUrlTxt: Label 'Link to the project journal batch in the Business Central web client.', Locked = true;
    begin
        IsPreview := MessageType = MessageType::"Projects.TimeSheet.PreviewPost";
        Fields.Add(Mgt.ResponseField('created', 'integer', CreatedTxt));
        if IsPreview then
            Fields.Add(Mgt.ResponseField('expectedCount', 'integer', CountToSendTxt));
        Fields.Add(Mgt.ResponseField('lines', 'array', LinesTxt));
        Fields.Add(Mgt.ResponseField('skipped', 'array', SkippedTxt));
        Fields.Add(Mgt.ResponseField('warnings', 'array', WarningsTxt));
        AddSummaryFields(Fields, IsPreview);
        if IsPreview then
            Fields.Add(Mgt.ResponseField('entries', 'array', EntriesTxt))
        else
            Fields.Add(Mgt.ResponseField('journalUrl', 'string', JournalUrlTxt));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Declares the fields that preview, transfer and Projects.TimeSheet.Post all return (#305).</summary>
    /// <param name="Fields">The response fields to add to.</param>
    /// <param name="IsPreview">True for PreviewPost, which posts the whole batch and rolls it back.</param>
    procedure AddSummaryFields(var Fields: JsonArray; IsPreview: Boolean)
    var
        Mgt: Codeunit "Msg Contract Mgt ori";
        ExistingTxt: Label 'Number of lines that already waited in the journal batch before the call.', Locked = true;
        IncludedTxt: Label 'Always true: the preview posts the whole batch, with the lines that already waited there, and rolls it back.', Locked = true;
        NotIncludedTxt: Label 'Always false: lines that already waited in the batch are not changed or posted by this call.', Locked = true;
        TotalsTxt: Label 'Totals of the new lines in local currency: currencyBasis, currencyCode, quantityByUnitOfMeasure, cost and price, and quantity when all lines use one unit of measure or there are no lines.', Locked = true;
        MessageTxt: Label 'Only when there are no new lines: says that no approved, unposted project hours match the selection.', Locked = true;
        BlockingErrorsTxt: Label 'Only when the call is refused with BusinessCentralError: the batch and journal line where known, the time sheet, line and date when a source day caused it, and message.', Locked = true;
        RefusedLinesTxt: Label 'Only when the call is refused while it creates or posts the lines. With BusinessCentralError: the batch and journal line where known, the time sheet, line and date when a source day caused it, and message. With ConfirmationMismatch: an empty list.', Locked = true;
        AfterCallTxt: Label 'What to do after this call.', Locked = true;
    begin
        Fields.Add(Mgt.ResponseField('existingLineCount', 'integer', ExistingTxt));
        if IsPreview then
            Fields.Add(Mgt.ResponseField('postingIncludesExistingLines', 'boolean', IncludedTxt))
        else
            Fields.Add(Mgt.ResponseField('postingIncludesExistingLines', 'boolean', NotIncludedTxt));
        Fields.Add(Mgt.ResponseField('totals', 'object', TotalsTxt));
        Fields.Add(Mgt.ResponseField('message', 'string', MessageTxt));
        Fields.Add(Mgt.ResponseField('nextStep', 'string', AfterCallTxt));
        if IsPreview then
            Fields.Add(Mgt.ResponseField('blockingErrors', 'array', BlockingErrorsTxt))
        else
            Fields.Add(Mgt.ResponseField('blockingErrors', 'array', RefusedLinesTxt));
    end;

    /// <summary>Documents each refusal code of preview, transfer and Projects.TimeSheet.Post once, with all its causes (#305).</summary>
    procedure GetErrors(MessageType: Enum "Message Type ori"; var Errors: JsonArray): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
        MissingWhenTxt: Label 'journalTemplate or journalBatch is missing or empty.', Locked = true;
        FormatWhenTxt: Label 'A key has the wrong JSON type, is too long, or is not a valid date or whole number; documentNoMethod is not Standard, ByDate or Single; startingDate is after endingDate; or several keys are missing or wrong, listed in errors.', Locked = true;
        FormatFixTxt: Label 'Correct the key named by parameter, or every entry in errors.', Locked = true;
        NotFoundWhenTxt: Label 'journalTemplate, journalBatch, resourceNo, projectNo, taskNo or timeSheetNo names no existing record. When projectNo is sent, taskNo must exist in that project.', Locked = true;
        PreconditionWhenTxt: Label 'documentNoMethod is ByDate or Single and the journal batch has no number series, or the Projects domain of this type is turned off.', Locked = true;
        PreconditionFixTxt: Label 'Send Standard or use a batch with a number series, or ask an administrator to turn on the domain in Projects Setup.', Locked = true;
        NativeWhenTxt: Label 'Business Central refuses a line, its setup or the posting; or a line waiting in the batch has a document number that does not follow the number series. Everything is rolled back and blockingErrors names the source.', Locked = true;
        NativeFixTxt: Label 'Correct the time sheet day, the setup or the waiting line named in blockingErrors, and retry.', Locked = true;
        PostPreconditionWhenTxt: Label 'The journal batch has a number series and holds lines waiting to be posted; documentNoMethod is ByDate or Single and the batch has no number series; or the Projects domain of this type is turned off. Nothing is posted and no number is used.', Locked = true;
        PostPreconditionFixTxt: Label 'Post or delete the waiting lines in that batch, or send a journalBatch without waiting lines. For ByDate and Single, use a batch with a number series. For a domain that is turned off, ask an administrator to turn it on in Projects Setup.', Locked = true;
        PostNativeWhenTxt: Label 'Business Central refuses a line, its setup or the posting. Everything is rolled back and blockingErrors names the source.', Locked = true;
        PostNativeFixTxt: Label 'Correct the time sheet day or the setup named in blockingErrors, and retry.', Locked = true;
        PostPermissionWhenTxt: Label 'The caller cannot write the time sheet, journal and posting records, or archive is true and the caller cannot archive time sheets. Nothing was posted.', Locked = true;
        PostPermissionFixTxt: Label 'Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets. For archive, assign PROJ TS POST ori or leave archive out.', Locked = true;
        PermissionWhenTxt: Label 'The caller cannot read time sheets or write project journal lines.', Locked = true;
        RequiredWhenTxt: Label 'Require Confirmation for Irreversible Messages is turned on in Bifrost Setup and expectedCount is missing. Nothing was posted; expected holds the number of journal lines.', Locked = true;
        RequiredFixTxt: Label 'Check the number and send the same request with expectedCount set to expected.', Locked = true;
        TransferMismatchWhenTxt: Label 'expectedCount is not the number of journal lines this call creates. Nothing is transferred, blockingErrors is empty and expected holds the current number.', Locked = true;
        MismatchWhenTxt: Label 'expectedCount is not the number of journal lines the call would post now. Nothing was posted; expected holds the current number.', Locked = true;
        MismatchFixTxt: Label 'Review the selection with Projects.TimeSheet.PreviewPost and the same filters, then send the current number.', Locked = true;
    begin
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::MissingParameter, MissingWhenTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, FormatWhenTxt, FormatFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::RecordNotFound, NotFoundWhenTxt);
        Contract.AddUnknownKey(Errors, false);
        if MessageType <> MessageType::"Projects.TimeSheet.Post" then begin
            Contract.DocumentError(Errors, "Bifrost Error Code ori"::PreconditionFailed, PreconditionWhenTxt, PreconditionFixTxt);
            Contract.DocumentError(Errors, "Bifrost Error Code ori"::BusinessCentralError, NativeWhenTxt, NativeFixTxt);
            Contract.DocumentError(Errors, "Bifrost Error Code ori"::PermissionDenied, PermissionWhenTxt, PermissionTxt);
            if MessageType = MessageType::"Projects.TimeSheet.TransferToJournal" then
                Contract.DocumentError(Errors, "Bifrost Error Code ori"::ConfirmationMismatch, TransferMismatchWhenTxt, MismatchFixTxt);
            exit(true);
        end;
        // Post refuses a numbered batch with waiting lines before it takes a number (#298); preview and transfer accept it.
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::PreconditionFailed, PostPreconditionWhenTxt, PostPreconditionFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::BusinessCentralError, PostNativeWhenTxt, PostNativeFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::PermissionDenied, PostPermissionWhenTxt, PostPermissionFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::ConfirmationRequired, RequiredWhenTxt, RequiredFixTxt);
        Contract.DocumentError(Errors, "Bifrost Error Code ori"::ConfirmationMismatch, MismatchWhenTxt, MismatchFixTxt);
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
        UsageTxt: Label 'Transfers approved usage lines, which this type leaves out.', Locked = true;
    begin
        Related.Add(Mgt.RelatedEntry('Projects.TimeSheet.PreviewPost', WorkflowTxt));
        Related.Add(Mgt.RelatedEntry('Projects.TimeSheet.TransferToJournal', WorkflowTxt));
        Related.Add(Mgt.RelatedEntry('Projects.TimeSheet.Post', WorkflowTxt));
        Related.Add(Mgt.RelatedEntry('Projects.Usage.Transfer', UsageTxt));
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
