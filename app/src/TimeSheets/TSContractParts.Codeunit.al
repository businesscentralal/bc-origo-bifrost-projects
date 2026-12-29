namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Localized contracts for issue 63 manager decisions.</summary>
codeunit 70013556 "TS Contract Parts ori"
{
    Access = Internal;

    var
        ProjectGuidanceLbl: Label 'Project managers: keep time-registration guidance in the project comments (Comment Line, Table Name = Job, No. = project number). Before writing time sheet lines, read and follow those comments, including chargeable, task and work type instructions. Read them with Data.Records.Get, subject "Comment Line", data.tableView "WHERE(Table Name=CONST(Job),No.=CONST(<projectNo>))". For example: internal project, all lines not chargeable; task 1010 not chargeable; use work type DV. No project or project task fields are added.', Comment = 'is-IS=Verkefnastjórar: geymið leiðbeiningar um tímaskráningu í athugasemdum verkefnis (Comment Line, Table Name = Job, No. = verkefnisnúmer). Áður en tímaskýrslulínur eru skrifaðar skal lesa athugasemdirnar og fylgja þeim, þar á meðal fyrirmælum um reikningshæfni, verkhluta og vinnugerð. Lesið þær með Data.Records.Get, subject "Comment Line", data.tableView "WHERE(Table Name=CONST(Job),No.=CONST(<projectNo>))". Dæmi: innra verkefni, allar línur óreikningshæfar; verkhluti 1010 óreikningshæfur; notið vinnugerð DV. Engum reitum er bætt við verkefni eða verkhluta.';
        SubmitSheetTxt: Label 'Time sheet number. Send this or resourceNo plus date.', Comment = 'is-IS=Númer tímaskýrslu. Sendu þetta eða resourceNo ásamt date.';
        SubmitResourceTxt: Label 'Resource number, together with date, when timeSheetNo is omitted.', Comment = 'is-IS=Númer forða ásamt date þegar timeSheetNo er sleppt.';
        SubmitDateTxt: Label 'ISO date inside the time sheet, together with resourceNo.', Comment = 'is-IS=ISO-dagsetning innan tímaskýrslunnar ásamt resourceNo.';
        SubmitLinesTxt: Label 'Optional line numbers. Omit for all open lines. An empty array selects none.', Comment = 'is-IS=Valfrjáls línunúmer. Sleppt til að velja allar opnar línur. Tómt fylki velur engar.';
        SubmitSuccessTxt: Label 'Success.', Comment = 'is-IS=Tókst.';
        SubmitResponseTxt: Label 'Lines with timeSheetNo, lineNo, status and changed. Submitted lines return changed false. Empty lines follow the Business Central submission policy.', Comment = 'is-IS=Línur með timeSheetNo, lineNo, status og changed. Innsendar línur skila changed false. Tómar línur fylgja innsendingarstefnu Business Central.';
        SubmitMissingTxt: Label 'A required key is missing.', Comment = 'is-IS=Nauðsynlegur lykill vantar.';
        SubmitMissingNextTxt: Label 'Send the missing key.', Comment = 'is-IS=Sendu lykilinn sem vantar.';
        SubmitTypeTxt: Label 'A key has the wrong JSON type.', Comment = 'is-IS=Lykill er af röngu JSON-tagi.';
        SubmitTypeNextTxt: Label 'Send the key with the documented type.', Comment = 'is-IS=Sendu lykilinn með skráðu tagi.';
        SubmitUnknownTxt: Label 'The request contains an unknown key.', Comment = 'is-IS=Beiðnin inniheldur óþekktan lykil.';
        SubmitUnknownNextTxt: Label 'Remove the unknown key.', Comment = 'is-IS=Fjarlægðu óþekkta lykilinn.';
        SubmitNotFoundTxt: Label 'The identifier does not match a record.', Comment = 'is-IS=Auðkennið passar ekki við færslu.';
        SubmitNotFoundNextTxt: Label 'Use an identifier that exists.', Comment = 'is-IS=Notaðu auðkenni sem er til.';
        SubmitConflictTxt: Label 'The request names the time sheet in more than one way.', Comment = 'is-IS=Beiðnin nefnir tímaskýrsluna á fleiri en einn hátt.';
        SubmitConflictNextTxt: Label 'Send only one identifier for the time sheet.', Comment = 'is-IS=Sendu aðeins eitt auðkenni fyrir tímaskýrsluna.';
        SubmitPermissionTxt: Label 'The caller cannot write time sheets.', Comment = 'is-IS=Kallandinn getur ekki skrifað tímaskýrslur.';
        SubmitPermissionNextTxt: Label 'Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets.', Comment = 'is-IS=Úthlutaðu heimildasamstæðunum BIFROST Full ori og PROJ TS ADMIN ori.';
        SubmitOwnerTxt: Label 'The caller is not the owner of the time sheet.', Comment = 'is-IS=Kallandinn er ekki eigandi tímaskýrslunnar.';
        SubmitOwnerNextTxt: Label 'Only the owner can submit; ask the owner.', Comment = 'is-IS=Aðeins eigandinn getur sent inn. Biddu eigandann.';
        SubmitEmptyTxt: Label 'The time sheet has no open lines.', Comment = 'is-IS=Tímaskýrslan hefur engar opnar línur.';
        SubmitEmptyNextTxt: Label 'Add lines first.', Comment = 'is-IS=Bættu við línum fyrst.';
        SubmitLineTxt: Label 'Business Central rejected the line.', Comment = 'is-IS=Business Central hafnaði línunni.';
        SubmitLineNextTxt: Label 'Fix the line and submit again.', Comment = 'is-IS=Lagfærðu línuna og sendu aftur inn.';
        SubmitEffectTxt: Label 'Submits selected open lines. Each successful call commits. If any line fails, all changes from this call roll back.', Comment = 'is-IS=Sendir valdar opnar línur inn. Hvert heppnað kall staðfestir breytingar. Ef einhver lína bregst eru allar breytingar kallsins afturkallaðar.';
        SubmitOverviewTxt: Label 'Projects.TimeSheet.Submit lets the time sheet owner submit open lines for approval.', Comment = 'is-IS=Projects.TimeSheet.Submit gerir eiganda tímaskýrslu kleift að senda opnar línur til samþykktar.';
        SubmitNotesTxt: Label 'Owner only. Parameters: timeSheetNo, or resourceNo and date; optional lineNos. MissingParameter: Send the missing key. InvalidParameterFormat: Send the key with the documented type. UnknownParameter: Remove the unknown key. RecordNotFound: Use an identifier that exists. ConflictingIdentifiers: Send only one identifier for the time sheet. PermissionDenied: Only the owner can submit; ask the owner. PermissionDenied for missing access: Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets. PreconditionFailed: Add lines first. InvalidLine: Fix the line and submit again. PreconditionFailed in an uncommitted batch: Submit outside an uncommitted batch. Submitted lines return changed false. Empty lines follow the Business Central submission policy. A successful call commits; a failed submission rolls back every selected line.', Comment = 'is-IS=Aðeins eigandinn getur sent inn. Færibreytur: timeSheetNo eða resourceNo og date; valfrjáls lineNos. MissingParameter: Sendu lykilinn sem vantar. InvalidParameterFormat: Sendu lykilinn með skráðu tagi. UnknownParameter: Fjarlægðu óþekkta lykilinn. RecordNotFound: Notaðu auðkenni sem er til. ConflictingIdentifiers: Sendu aðeins eitt auðkenni fyrir tímaskýrsluna. PermissionDenied: Aðeins eigandinn getur sent inn. Biddu eigandann. PermissionDenied vegna aðgangs: Úthlutaðu heimildasamstæðunum BIFROST Full ori og PROJ TS ADMIN ori. PreconditionFailed: Bættu við línum fyrst. InvalidLine: Lagfærðu línuna og sendu aftur inn. PreconditionFailed í óstaðfestri lotu: Sendu inn utan óstaðfestrar lotu. Innsendar línur skila changed false. Tómar línur fylgja innsendingarstefnu Business Central. Heppnað kall staðfestir breytingar; misheppnuð innsending afturkallar allar valdar línur.';
        SheetTxt: Label 'Time sheet number. Send exactly one of timeSheetNo and timeSheetId.', Comment = 'is-IS=Númer tímaskýrslu. Sendu nákvæmlega annað hvort timeSheetNo eða timeSheetId.';
        IdTxt: Label 'Time sheet SystemId as a GUID; alternative to timeSheetNo.', Comment = 'is-IS=SystemId tímaskýrslu sem GUID; valkostur við timeSheetNo.';
        LinesTxt: Label 'Positive integer line numbers. Omitted selects all submitted lines; an empty array selects none.', Comment = 'is-IS=Jákvæðar heiltölur línunúmera. Sé sleppt eru allar innsendar línur valdar; tómt fylki velur engar.';
        CommentTxt: Label 'Optional rejection comment, at most 80 characters, stored on every rejected line.', Comment = 'is-IS=Valfrjáls höfnunarathugasemd, að hámarki 80 stafir, vistuð á hverri hafnaðri línu.';
        EnvelopeTxt: Label 'Identify the time sheet in data.', Comment = 'is-IS=Auðkenndu tímaskýrsluna í data.';
        StatusTxt: Label 'Success or Error.', Comment = 'is-IS=Success eða Error.';
        ResponseTxt: Label 'Selected lines: timeSheetNo, lineNo, status (Approved or Rejected), changed. Already approved selected lines return changed false for approval.', Comment = 'is-IS=Valdar línur: timeSheetNo, lineNo, status (Approved eða Rejected), changed. Þegar samþykktar valdar línur skila changed false við samþykki.';
        PermissionTxt: Label 'Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets.', Comment = 'is-IS=Úthlutaðu heimildasamstæðunum BIFROST Full ori og PROJ TS ADMIN ori.';
        ApproverTxt: Label 'Only the approver named on the time sheet can approve.', Comment = 'is-IS=Aðeins samþykktaraðilinn sem er nefndur á tímaskýrslunni getur samþykkt.';
        RejectApproverTxt: Label 'Only the approver named on the time sheet can reject.', Locked = true;
        SubmitTxt: Label 'Submit it first with Projects.TimeSheet.Submit.', Comment = 'is-IS=Sendu hana fyrst inn með Projects.TimeSheet.Submit.';
        MissingTxt: Label 'A required identifier is missing.', Comment = 'is-IS=Nauðsynlegt auðkenni vantar.';
        MissingNextTxt: Label 'Send the missing key.', Comment = 'is-IS=Sendu lykilinn sem vantar.';
        FormatTxt: Label 'A key has an invalid type, length or value.', Comment = 'is-IS=Lykill er af röngu tagi, lengd eða gildi.';
        FormatNextTxt: Label 'Send the key with the documented type.', Comment = 'is-IS=Sendu lykilinn með skráðu tagi.';
        UnknownTxt: Label 'The request contains an unknown key.', Comment = 'is-IS=Beiðnin inniheldur óþekktan lykil.';
        UnknownNextTxt: Label 'Remove the unknown key.', Comment = 'is-IS=Fjarlægðu óþekkta lykilinn.';
        NotFoundTxt: Label 'The time sheet or selected line does not exist.', Comment = 'is-IS=Tímaskýrslan eða valin lína er ekki til.';
        NotFoundNextTxt: Label 'Use an identifier that exists.', Comment = 'is-IS=Notaðu auðkenni sem er til.';
        ConflictTxt: Label 'Both timeSheetNo and timeSheetId were supplied.', Comment = 'is-IS=Bæði timeSheetNo og timeSheetId voru send.';
        ConflictNextTxt: Label 'Send only one identifier for the time sheet.', Comment = 'is-IS=Sendu aðeins eitt auðkenni fyrir tímaskýrsluna.';
        PermissionErrorTxt: Label 'The caller lacks access to a table used by this action.', Comment = 'is-IS=Kallandinn hefur ekki aðgang að töflu sem aðgerðin notar.';
        ApproverErrorTxt: Label 'The caller is not the named approver.', Comment = 'is-IS=Kallandinn er ekki tilgreindur samþykktaraðili.';
        InvalidLineTxt: Label 'The selected line is not Submitted. Approval alone accepts an already Approved line as unchanged.', Comment = 'is-IS=Valin lína er ekki innsend. Aðeins samþykki tekur við þegar samþykktri línu án breytinga.';
        RuntimeTxt: Label 'Business Central refused the action; all selected changes were rolled back.', Comment = 'is-IS=Business Central hafnaði aðgerðinni; allar valdar breytingar voru afturkallaðar.';
        RuntimeNextTxt: Label 'Correct the Business Central error and retry.', Comment = 'is-IS=Leiðréttu Business Central villuna og reyndu aftur.';
        IsolatedTxt: Label 'This action requires an isolated transaction.', Comment = 'is-IS=Þessi aðgerð krefst einangraðrar færslu.';
        IsolatedNextTxt: Label 'Run this action outside an uncommitted batch.', Comment = 'is-IS=Keyrðu þessa aðgerð utan óstaðfestrar lotu.';
        EffectTxt: Label 'Approves or rejects selected submitted lines atomically through the native time sheet action. A successful call commits; a failed action rolls back all selected changes. Approving absence lines also posts their absence entries.', Comment = 'is-IS=Samþykkir eða hafnar völdum innsendum línum í einni færslu með innbyggðri tímaskýrsluaðgerð. Heppnað kall staðfestir; misheppnuð aðgerð afturkallar allar valdar breytingar. Samþykki fjarvistarlína bókar einnig fjarvistarfærslur.';
        OverviewTxt: Label 'Manager approval and rejection of submitted time sheet lines. Only the sheet approver may act; the owner may act when the resource setup makes them the approver, as in Business Central. Segregation of duties comes from the resource''s approver setup in Business Central. Unknown keys are refused.', Comment = 'is-IS=Samþykki stjórnanda og höfnun innsendra tímaskýrslulína. Aðeins samþykktaraðili skýrslunnar má framkvæma aðgerðina; eigandinn má það ef uppsetning forðans gerir hann að samþykkjanda, eins og í Business Central. Aðskilnaður starfa kemur frá uppsetningu samþykkjanda á forðanum í Business Central. Óþekktum lyklum er hafnað.';
        NotesTxt: Label 'Omitted lineNos selects only submitted lines. Empty lineNos returns an empty list. Approval of an explicitly selected approved line returns changed false. Rejection requires Submitted for every selected line. Status is returned in a language-independent form. A successful action commits.', Comment = 'is-IS=Sé lineNos sleppt eru aðeins innsendar línur valdar. Tómt lineNos skilar tómum lista. Samþykki sérstaklega valinnar samþykktrar línu skilar changed false. Höfnun krefst þess að allar valdar línur séu innsendar. Staða er skilað óháð tungumáli. Heppnuð aðgerð staðfestir.';
        WorkflowTxt: Label 'Submit the lines, then let the sheet approver approve or reject them. Read the returned status and changed flag.', Comment = 'is-IS=Sendu línurnar inn, láttu síðan samþykktaraðila skýrslunnar samþykkja eða hafna þeim. Lestu stöðuna og changed merkið í svarinu.';
        RelatedTxt: Label 'Discover the available time sheet operations.', Comment = 'is-IS=Finndu tiltækar tímaskýrsluaðgerðir.';
        CutoffHelpLbl: Label 'ISO date cutoff. Sheets ending after this date are left out. Defaults to the work date.', Comment = 'is-IS=Lokadagur á ISO-sniði. Tímaskýrslum sem lýkur eftir þann dag er sleppt. Sjálfgefið er vinnudagsetningin.';
        BulkSubjectLbl: Label 'The Business Central time sheet operation addressed by the request.', Comment = 'is-IS=Aðgerð tímaskýrslu í Business Central sem beiðnin á við.';
        ReopenedCountLbl: Label 'Lines reopened.', Comment = 'is-IS=Línur sem voru opnaðar aftur.';
        PostedCountLbl: Label 'Project journal lines posted.', Comment = 'is-IS=Línur verkbókar sem voru bókaðar.';
        PostMethodLbl: Label 'Standard (default): one number per line. ByDate: one per date in date order. Single: one for all lines, taken for the earliest date. ByDate and Single require a batch number series. Numbers continue after the valid numbers waiting in the batch; existing document groups must match standard posting sequence. Post records every posted number in the batch number series.', Comment = 'is-IS=Standard (sjálfgefið): eitt númer á línu. ByDate: eitt á dagsetningu í dagsetningarröð. Single: eitt á allar línur, tekið fyrir fyrstu dagsetningu. ByDate og Single krefjast númeraraðar á bókinni. Númer halda áfram á eftir gildum númerum sem bíða í bókinni; fyrirliggjandi fylgiskjalahópar verða að fylgja staðlaðri bókunarröð. Post skráir hvert bókað númer í númeraröð bókarinnar.';
        PostLinesLbl: Label 'The posted project journal lines.', Comment = 'is-IS=Bókuðu verkbókarlínurnar.';
        PostSkippedLbl: Label 'Time sheet days skipped because they already wait in a project journal, with their batch.', Comment = 'is-IS=Tímaskýrsludagar sem var sleppt þar sem þeir bíða þegar í verkbók, ásamt bókinni.';
        PostWarningsLbl: Label 'Warnings about the posting.', Comment = 'is-IS=Viðvaranir um bókunina.';
        PostArchivedLbl: Label 'Only when archive is true: the time sheets archived by this call.', Comment = 'is-IS=Aðeins þegar archive er true: tímaskýrslur sem þessi köllun setti í geymslu.';
        PostNotArchivedLbl: Label 'Only when archive is true: the time sheets not archived, with the reason UnpostedLines, OpenLines or PeriodNotEnded.', Comment = 'is-IS=Aðeins þegar archive er true: tímaskýrslur sem voru ekki settar í geymslu, ásamt ástæðunni UnpostedLines, OpenLines eða PeriodNotEnded.';
        ArchivedCountLbl: Label 'Time sheets archived.', Comment = 'is-IS=Tímaskýrslur sem voru settar í geymslu.';
        MissingHelpLbl: Label 'A required key is missing.', Comment = 'is-IS=Nauðsynlegur lykill vantar.';
        MissingNextLbl: Label 'Send the missing key.', Comment = 'is-IS=Sendu lykilinn sem vantar.';
        FormatHelpLbl: Label 'A key has the wrong JSON type.', Comment = 'is-IS=Lykill er af röngu JSON-tagi.';
        FormatNextLbl: Label 'Send the key with the documented type.', Comment = 'is-IS=Sendu lykilinn með skráðu tagi.';
        UnknownHelpLbl: Label 'The request contains an unknown key.', Comment = 'is-IS=Beiðnin inniheldur óþekktan lykil.';
        UnknownNextLbl: Label 'Remove the unknown key.', Comment = 'is-IS=Fjarlægðu óþekkta lykilinn.';
        NotFoundHelpLbl: Label 'The journal identifier does not match a record.', Comment = 'is-IS=Auðkenni verkbókar passar ekki við færslu.';
        NotFoundNextLbl: Label 'Use an identifier that exists.', Comment = 'is-IS=Notaðu auðkenni sem er til.';
        ConflictHelpLbl: Label 'The request names a record in more than one way.', Comment = 'is-IS=Beiðnin nefnir færslu á fleiri en einn hátt.';
        ConflictNextLbl: Label 'Send only one identifier.', Comment = 'is-IS=Sendu aðeins eitt auðkenni.';
        PermissionHelpLbl: Label 'The caller cannot write the required time sheet or journal records.', Comment = 'is-IS=Kallandinn getur ekki skrifað nauðsynlegar tímaskýrslu- eða verkbókarfærslur.';
        PermissionNextLbl: Label 'Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets.', Comment = 'is-IS=Úthlutaðu heimildasamstæðunum BIFROST Full ori og PROJ TS ADMIN ori.';
        RuntimeHelpLbl: Label 'Business Central rejected the operation.', Comment = 'is-IS=Business Central hafnaði aðgerðinni.';
        RetryHelpLbl: Label 'Review the time sheet and journal setup, then retry the call.', Comment = 'is-IS=Farðu yfir tímaskýrsluna og uppsetningu verkbókar og reyndu kallið aftur.';
        // LegacyHelpLbl and LegacyNextLbl described the retired Clockify.TimeSheet alias. 28.0.0.0 does not keep that alias.
        BulkPreconditionLbl: Label 'The caller has the BIFROST Full ori and PROJ TS ADMIN ori permission sets.', Comment = 'is-IS=Kallandinn hefur heimildasamstæðurnar BIFROST Full ori og PROJ TS ADMIN ori.';
        BulkChangesLbl: Label 'Changes eligible Business Central time sheets. A refused operation rolls back its own writes.', Comment = 'is-IS=Breytir gjaldgengum tímaskýrslum í Business Central. Ef aðgerð er hafnað eru eigin skrif hennar afturkölluð.';
        PostChangesLbl: Label 'Posts approved time sheet lines through the project journal and commits. Posted entries cannot be undone.', Comment = 'is-IS=Bókar samþykktar tímaskýrslulínur í gegnum verkbók og staðfestir færslurnar. Ekki er hægt að afturkalla bókaðar færslur.';
        PostArchiveParamTxt: Label 'Optional, default false. true archives, after posting, the time sheets that had lines posted by this call when every line is posted, nothing is open and the period ended before the work date. Other time sheets are not touched and nothing is deleted. Needs time sheet archive rights, checked before anything is posted.', Comment = 'is-IS=Valfrjálst, sjálfgefið false. true setur í safn, eftir bókun, þær tímaskýrslur sem fengu línur bókaðar í þessu kalli þegar allar línur eru bókaðar, ekkert er opið og tímabilinu lauk fyrir vinnudag. Aðrar tímaskýrslur eru ekki snertar og engu er eytt. Krefst heimilda til að setja tímaskýrslur í safn, sem eru kannaðar áður en nokkuð er bókað.';
        PostCountUnitTxt: Label 'expectedCount counts the project journal lines the post creates: one per selected, unposted time sheet day with a quantity left to post that is not already waiting in a project journal, with the filters applied, so it equals postedLines in the answer. Run Projects.TimeSheet.PreviewPost first with the same filters and send its expectedCount. To read it without a side effect, send the same request without expectedCount while confirmation is enabled and read expected in the ConfirmationRequired answer; nothing is posted.', Locked = true;
        PostCountParamTxt: Label 'expectedCount counts the project journal lines the post creates (one per selected, unposted time sheet day with a quantity left to post that is not already waiting in a project journal, with the filters applied; equals postedLines). Run Projects.TimeSheet.PreviewPost first with the same filters and send its expectedCount. Required only when Require Confirmation for Irreversible Messages is enabled in Bifrost Setup; always checked when sent. Preview without a side effect: send the request without expectedCount and read expected.', Locked = true;
        BulkRelatedLbl: Label 'Discover the native names alongside the other message types.', Comment = 'is-IS=Finndu innlendu heitin ásamt öðrum skilaboðategundum.';
        BulkStepLbl: Label 'Run the time sheet operation.', Comment = 'is-IS=Keyrðu tímaskýrsluaðgerðina.';
        BulkWorkflowLbl: Label 'Review the returned count before the next call. The operation applies to every eligible time sheet.', Comment = 'is-IS=Farðu yfir fjöldann í svarinu áður en næsta kall er sent. Aðgerðin nær til allra gjaldgengra tímaskýrslna.';
        ReopenOverviewLbl: Label 'Reopens submitted or approved time sheet lines up to a cutoff date. Unknown keys are refused.', Comment = 'is-IS=Opnar aftur innsendar eða samþykktar tímaskýrslulínur til lokadags. Óþekktum lyklum er hafnað.';
        PostOverviewLbl: Label 'Posts the approved time sheet days that match the filters, through the same selection and standard journal suggestion as PreviewPost and TransferToJournal, and commits. Run Projects.TimeSheet.PreviewPost first with the same filters. PreviewPost shows the whole resulting batch, including lines already there; Post posts only the new selected lines and leaves lines already in the batch. Chargeable lines post as Billable, other lines with a blank line type, so posting adds no budget lines. All or nothing. This operation is irreversible. Unknown keys are refused.', Comment = 'is-IS=Bókar samþykkta tímaskýrsludaga sem passa við síurnar, með sama vali og stöðluðum tillögum í verkbók og PreviewPost og TransferToJournal, og staðfestir færslurnar. Keyrðu fyrst Projects.TimeSheet.PreviewPost með sömu síum. PreviewPost sýnir alla bókina eins og hún verður, einnig línur sem eru þar fyrir; Post bókar aðeins nýju völdu línurnar og skilur línur sem eru fyrir í bókinni eftir. Reikningshæfar línur bókast sem Reikningshæft, aðrar með auða línugerð, svo bókun bætir ekki við áætlunarlínum. Allt eða ekkert. Aðgerðin er óafturkræf. Óþekktum lyklum er hafnað.';
        ArchiveOverviewLbl: Label 'Archives fully posted time sheets and removes empty eligible sheets. The request has no parameters.', Comment = 'is-IS=Setur fullbókaðar tímaskýrslur í geymslu og fjarlægir tómar gjaldgengar skýrslur. Beiðnin hefur engar færibreytur.';
        ReopenNotesLbl: Label 'Returns reopenedLines. Unknown keys are refused.', Comment = 'is-IS=Skilar reopenedLines. Óþekktum lyklum er hafnað.';
        PostNotesLbl: Label 'Returns postedLines, the posted lines, and the skipped time sheet days that already wait in a project journal, with their batch. With archive=true it also returns archivedTimeSheets and notArchivedTimeSheets with the reasons UnpostedLines, OpenLines and PeriodNotEnded. Posting commits. Posted entries cannot be undone.', Comment = 'is-IS=Skilar postedLines, bókuðu línunum og þeim tímaskýrsludögum sem var sleppt af því að þeir bíða þegar í verkbók, ásamt bókinni. Með archive=true skilar það einnig archivedTimeSheets og notArchivedTimeSheets með ástæðunum UnpostedLines, OpenLines og PeriodNotEnded. Bókun staðfestir færslurnar. Ekki er hægt að afturkalla bókaðar færslur.';
        ArchiveNotesLbl: Label 'Returns archived. The request has no parameters.', Comment = 'is-IS=Skilar archived. Beiðnin hefur engar færibreytur.';

    /// <summary>Shared guidance for agents planning or writing project time.</summary>
    procedure GetProjectGuidance(): Text
    begin
        exit(ProjectGuidanceLbl);
    end;

    /// <summary>Declares the approval request keys.</summary>
    procedure AddApproveParameters(var Parameters: JsonArray): Boolean
    begin
        AddDecisionParameters(Parameters);
        exit(true);
    end;

    /// <summary>Declares rejection keys including the optional comment.</summary>
    procedure AddRejectParameters(var Parameters: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        AddDecisionParameters(Parameters);
        Parameters.Add(ContractMgt.Parameter('comment', 'string', false, CommentTxt));
        exit(true);
    end;

    local procedure AddDecisionParameters(var Parameters: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(ContractMgt.Parameter('timeSheetNo', 'string', false, SheetTxt));
        Parameters.Add(ContractMgt.Parameter('timeSheetId', 'string', false, IdTxt));
        Parameters.Add(ContractMgt.Parameter('lineNos', 'array', false, LinesTxt));
    end;

    /// <summary>Describes the versioned JSON envelope.</summary>
    procedure GetEnvelope(MessageType: Enum "Message Type ori"; var Envelope: JsonObject): Boolean
    var
        Subject: JsonObject;
        Forms: JsonArray;
    begin
        if IsBulkMessageType(MessageType) then begin
            Forms.Add('data');
            Subject.Add('use', 'optional');
            Subject.Add('forms', Forms);
            Subject.Add('description', BulkSubjectLbl);
            Envelope.Add('subject', Subject);
            Envelope.Add('dataRequired', true);
            Envelope.Add('version', '1.0');
            Envelope.Add('contentType', 'text/json');
            exit(true);
        end;

        Forms.Add('data');
        Subject.Add('use', 'optional');
        Subject.Add('forms', Forms);
        Subject.Add('description', EnvelopeTxt);
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', true);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        exit(true);
    end;

    /// <summary>Describes the alternative time sheet identifiers.</summary>
    procedure GetTarget(MessageType: Enum "Message Type ori"; var Target: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        if IsBulkMessageType(MessageType) then
            exit(false);

        if MessageType = MessageType::"Projects.TimeSheet.Submit" then
            exit(SubmitGetTarget(Target));
        Target.Add(ContractMgt.TargetEntry('data.timeSheetNo', 'string', SheetTxt));
        Target.Add(ContractMgt.TargetEntry('data.timeSheetId', 'string', IdTxt));
        exit(true);
    end;

    /// <summary>Describes the returned decision lines.</summary>
    procedure GetResponse(MessageType: Enum "Message Type ori"; var Response: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        if IsBulkMessageType(MessageType) then begin
            Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success'));
            case MessageType of
                MessageType::"Projects.TimeSheet.Reopen":
                    Fields.Add(ContractMgt.ResponseField('reopenedLines', 'integer', ReopenedCountLbl));
                MessageType::"Projects.TimeSheet.Post":
                    begin
                        Fields.Add(ContractMgt.ResponseField('postedLines', 'integer', PostedCountLbl));
                        Fields.Add(ContractMgt.ResponseField('lines', 'array', PostLinesLbl));
                        Fields.Add(ContractMgt.ResponseField('skipped', 'array', PostSkippedLbl));
                        Fields.Add(ContractMgt.ResponseField('warnings', 'array', PostWarningsLbl));
                        Fields.Add(ContractMgt.ResponseField('archivedTimeSheets', 'array', PostArchivedLbl));
                        Fields.Add(ContractMgt.ResponseField('notArchivedTimeSheets', 'array', PostNotArchivedLbl));
                    end;
                MessageType::"Projects.TimeSheet.Archive":
                    Fields.Add(ContractMgt.ResponseField('archived', 'integer', ArchivedCountLbl));
            end;
            Response.Add('contentType', 'text/json');
            Response.Add('fields', Fields);
            exit(true);
        end;

        if MessageType = MessageType::"Projects.TimeSheet.Submit" then
            exit(SubmitGetResponse(Response));
        Fields.Add(ContractMgt.ResponseField('status', 'string', StatusTxt));
        Fields.Add(ContractMgt.ResponseField('lines', 'array', ResponseTxt));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Lists refusals and corrective next steps.</summary>
    procedure GetErrors(MessageType: Enum "Message Type ori"; var Errors: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        if IsBulkMessageType(MessageType) then
            exit(GetBulkErrors(Errors));

        if MessageType = MessageType::"Projects.TimeSheet.Submit" then
            exit(SubmitGetErrors(Errors));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, MissingTxt, MissingTxt, MissingNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, FormatTxt, FormatTxt, FormatNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownTxt, UnknownTxt, UnknownNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, NotFoundTxt, NotFoundTxt, NotFoundNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ConflictTxt, ConflictTxt, ConflictNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, PermissionErrorTxt, PermissionErrorTxt, PermissionTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ApproverErrorTxt, ApproverErrorTxt, ApproverFix(MessageType)));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidLine, InvalidLineTxt, InvalidLineTxt, SubmitTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, RuntimeTxt, RuntimeTxt, RuntimeNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, IsolatedTxt, IsolatedTxt, IsolatedNextTxt));
        exit(true);
    end;

    local procedure ApproverFix(MessageType: Enum "Message Type ori"): Text
    begin
        if MessageType = MessageType::"Projects.TimeSheet.Reject" then
            exit(RejectApproverTxt);
        exit(ApproverTxt);
    end;

    /// <summary>Documents commits and native absence posting side effects.</summary>
    procedure GetEffect(MessageType: Enum "Message Type ori"; var Effect: JsonObject): Boolean
    var
        Preconditions: JsonArray;
    begin
        if IsBulkMessageType(MessageType) then
            exit(GetBulkEffect(MessageType, Effect));

        if MessageType = MessageType::"Projects.TimeSheet.Submit" then
            exit(SubmitGetEffect(Effect));
        Preconditions.Add(PermissionTxt);
        Preconditions.Add(ApproverFix(MessageType));
        Effect.Add('effect', 'write');
        Effect.Add('changes', EffectTxt);
        Effect.Add('idempotent', MessageType = MessageType::"Projects.TimeSheet.Approve");
        Effect.Add('permissionSet', 'BIFROST Full ori, PROJ TS ADMIN ori');
        Effect.Add('preconditions', Preconditions);
        exit(true);
    end;

    /// <summary>Links available message discovery.</summary>
    procedure GetRelated(MessageType: Enum "Message Type ori"; var Related: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        if MessageType = MessageType::"Projects.TimeSheet.Post" then begin
            Related.Add(ContractMgt.RelatedEntry('Projects.TimeSheet.PreviewPost', BulkRelatedLbl));
            Related.Add(ContractMgt.RelatedEntry('Projects.TimeSheet.TransferToJournal', BulkRelatedLbl));
        end;
        if IsBulkMessageType(MessageType) then begin
            Related.Add(ContractMgt.RelatedEntry('Help.MessageTypes.Get', BulkRelatedLbl));
            exit(true);
        end;

        if MessageType = MessageType::"Projects.TimeSheet.Submit" then
            exit(false);
        Related.Add(ContractMgt.RelatedEntry('Help.MessageTypes.Get', RelatedTxt));
        exit(true);
    end;

    /// <summary>Explains the manager decision workflow.</summary>
    procedure GetWorkflow(MessageType: Enum "Message Type ori"; var Workflow: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Steps: JsonArray;
    begin
        if IsBulkMessageType(MessageType) then begin
            Steps.Add(ContractMgt.WorkflowStep(MessageTypeName(MessageType), BulkStepLbl));
            Workflow.Add('steps', Steps);
            Workflow.Add('text', BulkWorkflowLbl);
            exit(true);
        end;

        if MessageType = MessageType::"Projects.TimeSheet.Submit" then
            exit(SubmitGetWorkflow(Workflow));
        Steps.Add(ContractMgt.WorkflowStep(MessageTypeName(MessageType), WorkflowTxt));
        Workflow.Add('steps', Steps);
        Workflow.Add('text', WorkflowTxt);
        exit(true);
    end;

    /// <summary>Provides the action's request and response example.</summary>
    procedure GetExamples(MessageType: Enum "Message Type ori"; var Examples: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        TypeName: Text;
        RequestText: Text;
        ResponseText: Text;
    begin
        if IsBulkMessageType(MessageType) then begin
            TypeName := MessageTypeName(MessageType);
            Examples.Add(ContractMgt.Example(TypeName, '{"type":"' + TypeName + '","data":' + ExampleRequest(MessageType) + '}', ExampleResponse(MessageType)));
            exit(true);
        end;

        if MessageType = MessageType::"Projects.TimeSheet.Submit" then
            exit(SubmitGetExamples(Examples));
        TypeName := MessageTypeName(MessageType);
        RequestText := '{"type":"' + TypeName + '","data":{"timeSheetNo":"TS0001","lineNos":[10000]}}';
        if MessageType = MessageType::"Projects.TimeSheet.Reject" then
            ResponseText := '{"status":"Success","lines":[{"timeSheetNo":"TS0001","lineNo":10000,"status":"Rejected","changed":true}]}'
        else
            ResponseText := '{"status":"Success","lines":[{"timeSheetNo":"TS0001","lineNo":10000,"status":"Approved","changed":true}]}';
        Examples.Add(ContractMgt.Example(TypeName, RequestText, ResponseText));
        exit(true);
    end;

    /// <summary>Returns the localized purpose.</summary>
    procedure GetOverview(MessageType: Enum "Message Type ori"; var Overview: Text): Boolean
    begin
        if IsBulkMessageType(MessageType) then begin
            case MessageType of
                MessageType::"Projects.TimeSheet.Reopen":
                    Overview := ReopenOverviewLbl;
                MessageType::"Projects.TimeSheet.Post":
                    Overview := PostOverviewLbl;
                MessageType::"Projects.TimeSheet.Archive":
                    Overview := ArchiveOverviewLbl;
            end;
            exit(true);
        end;

        if MessageType = MessageType::"Projects.TimeSheet.Submit" then
            exit(SubmitGetOverview(Overview));
        Overview := OverviewTxt;
        exit(true);
    end;

    /// <summary>Returns edge cases and transaction limitations.</summary>
    procedure GetNotes(MessageType: Enum "Message Type ori"; var Notes: Text): Boolean
    begin
        if IsBulkMessageType(MessageType) then begin
            Notes := NotesFor(MessageType);
            exit(Notes <> '');
        end;

        if MessageType = MessageType::"Projects.TimeSheet.Submit" then
            exit(SubmitGetNotes(Notes));
        Notes := NotesTxt;
        exit(true);
    end;

    local procedure MessageTypeName(MessageType: Enum "Message Type ori"): Text
    begin
        exit(MessageType.Names().Get(MessageType.Ordinals().IndexOf(MessageType.AsInteger())));
    end;

    /// <summary>Provides the AddReopenParameters contract chapter for the native aliases.</summary>
    procedure AddReopenParameters(var Parameters: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(ContractMgt.Parameter('endingDateTo', 'string', false, CutoffHelpLbl));
        exit(true);
    end;

    /// <summary>Provides the AddPostParameters contract chapter for the native aliases.</summary>
    procedure AddPostParameters(var Parameters: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        JournalContract: Codeunit "TS Journal Contract ori";
        Parameter: JsonToken;
        Shared: JsonArray;
    begin
        // Same parameters, names and meaning as PreviewPost and TransferToJournal (#172), plus archive (#173).
        JournalContract.AddParameters(false, Shared);
        // Post keeps its own expectedCount text: the irreversible-type marker and unit (#54, core#1378).
        // Post also keeps its own documentNoMethod text: unlike preview and transfer, Post records the numbers in the series.
        foreach Parameter in Shared do
            if not (Parameter.AsObject().GetText('name') in ['expectedCount', 'documentNoMethod']) then
                Parameters.Add(Parameter);
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, PostCountParamTxt));
        Parameters.Add(ContractMgt.Parameter('documentNoMethod', 'string', false, PostMethodLbl));
        Parameters.Add(ContractMgt.Parameter('archive', 'boolean', false, PostArchiveParamTxt));
        exit(true);
    end;

    /// <summary>Provides the AddArchiveParameters contract chapter for the native aliases.</summary>
    procedure AddArchiveParameters(var Parameters: JsonArray): Boolean
    begin
        exit(false);
    end;

    local procedure GetBulkErrors(var Errors: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, MissingHelpLbl, MissingHelpLbl, MissingNextLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, FormatHelpLbl, FormatHelpLbl, FormatNextLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownHelpLbl, UnknownHelpLbl, UnknownNextLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, NotFoundHelpLbl, NotFoundHelpLbl, NotFoundNextLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ConflictHelpLbl, ConflictHelpLbl, ConflictNextLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, PermissionHelpLbl, PermissionHelpLbl, PermissionNextLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, RuntimeHelpLbl, RuntimeHelpLbl, RetryHelpLbl));
        exit(true);
    end;

    local procedure GetBulkEffect(MessageType: Enum "Message Type ori"; var Effect: JsonObject): Boolean
    var
        Preconditions: JsonArray;
    begin
        if MessageType = MessageType::"Projects.TimeSheet.Post" then begin
            Effect.Add('effect', 'irreversible');
            Effect.Add('changes', PostChangesLbl + ' ' + PostCountUnitTxt);
        end else begin
            Effect.Add('effect', 'write');
            Effect.Add('changes', BulkChangesLbl);
        end;
        Preconditions.Add(BulkPreconditionLbl);
        Effect.Add('idempotent', false);
        Effect.Add('permissionSet', 'BIFROST Full ori, PROJ TS ADMIN ori');
        Effect.Add('preconditions', Preconditions);
        exit(true);
    end;

    local procedure ExampleRequest(MessageType: Enum "Message Type ori"): Text
    begin
        case MessageType of
            MessageType::"Projects.TimeSheet.Reopen":
                exit('{"endingDateTo":"2026-06-30"}');
            MessageType::"Projects.TimeSheet.Post":
                exit('{"journalTemplate":"JOB","journalBatch":"DEFAULT"}');
            MessageType::"Projects.TimeSheet.Archive":
                exit('{}');
        end;
    end;

    local procedure ExampleResponse(MessageType: Enum "Message Type ori"): Text
    begin
        case MessageType of
            MessageType::"Projects.TimeSheet.Reopen":
                exit('{"status":"Success","reopenedLines":0}');
            MessageType::"Projects.TimeSheet.Post":
                exit('{"status":"Success","postedLines":0,"lines":[],"skipped":[],"warnings":[]}');
            MessageType::"Projects.TimeSheet.Archive":
                exit('{"status":"Success","archived":0}');
        end;
    end;

    local procedure NotesFor(MessageType: Enum "Message Type ori"): Text
    begin
        case MessageType of
            MessageType::"Projects.TimeSheet.Reopen":
                exit(ReopenNotesLbl);
            MessageType::"Projects.TimeSheet.Post":
                exit(PostNotesLbl);
            MessageType::"Projects.TimeSheet.Archive":
                exit(ArchiveNotesLbl);
        end;
    end;

    local procedure IsBulkMessageType(MessageType: Enum "Message Type ori"): Boolean
    begin
        exit(MessageType in [MessageType::"Projects.TimeSheet.Reopen", MessageType::"Projects.TimeSheet.Post", MessageType::"Projects.TimeSheet.Archive"]);
    end;

    /// <summary>Handles AddSubmitParameters for the Submit message contract.</summary>
    procedure AddSubmitParameters(var Parameters: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(ContractMgt.Parameter('timeSheetNo', 'string', false, SubmitSheetTxt));
        Parameters.Add(ContractMgt.Parameter('resourceNo', 'string', false, SubmitResourceTxt));
        Parameters.Add(ContractMgt.Parameter('date', 'string', false, SubmitDateTxt));
        Parameters.Add(ContractMgt.Parameter('lineNos', 'array', false, SubmitLinesTxt));
        exit(true);
    end;

    /// <summary>Returns GetTarget for the Submit message contract.</summary>
    local procedure SubmitGetTarget(var Target: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Target.Add(ContractMgt.TargetEntry('data.timeSheetNo', 'string', SubmitSheetTxt));
        exit(true);
    end;

    /// <summary>Returns GetResponse for the Submit message contract.</summary>
    local procedure SubmitGetResponse(var Response: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(ContractMgt.ResponseField('status', 'string', SubmitSuccessTxt));
        Fields.Add(ContractMgt.ResponseField('lines', 'array', SubmitResponseTxt));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Returns GetErrors for the Submit message contract.</summary>
    local procedure SubmitGetErrors(var Errors: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, SubmitMissingTxt, SubmitMissingTxt, SubmitMissingNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, SubmitTypeTxt, SubmitTypeTxt, SubmitTypeNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, SubmitUnknownTxt, SubmitUnknownTxt, SubmitUnknownNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, SubmitNotFoundTxt, SubmitNotFoundTxt, SubmitNotFoundNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, SubmitConflictTxt, SubmitConflictTxt, SubmitConflictNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, SubmitPermissionTxt, SubmitPermissionTxt, SubmitPermissionNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, SubmitOwnerTxt, SubmitOwnerTxt, SubmitOwnerNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, SubmitEmptyTxt, SubmitEmptyTxt, SubmitEmptyNextTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidLine, SubmitLineTxt, SubmitLineTxt, SubmitLineNextTxt));
        exit(true);
    end;

    /// <summary>Returns GetEffect for the Submit message contract.</summary>
    local procedure SubmitGetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'write');
        Effect.Add('changes', SubmitEffectTxt);
        Effect.Add('idempotent', true);
        Effect.Add('permissionSet', 'BIFROST Full ori, PROJ TS ADMIN ori');
        exit(true);
    end;

    /// <summary>Returns GetWorkflow for the Submit message contract.</summary>
    local procedure SubmitGetWorkflow(var Workflow: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Steps: JsonArray;
    begin
        Steps.Add(ContractMgt.WorkflowStep('Projects.TimeSheet.Submit', SubmitOverviewTxt));
        Workflow.Add('steps', Steps);
        Workflow.Add('text', SubmitResponseTxt);
        exit(true);
    end;

    /// <summary>Returns GetExamples for the Submit message contract.</summary>
    local procedure SubmitGetExamples(var Examples: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Examples.Add(ContractMgt.Example('Projects.TimeSheet.Submit', '{"type":"Projects.TimeSheet.Submit","data":{"timeSheetNo":"TS0001","lineNos":[10000]}}', '{"status":"Success","lines":[{"timeSheetNo":"TS0001","lineNo":10000,"status":"Submitted","changed":true}]}'));
        exit(true);
    end;

    /// <summary>Returns GetOverview for the Submit message contract.</summary>
    local procedure SubmitGetOverview(var Overview: Text): Boolean
    begin
        Overview := SubmitOverviewTxt;
        exit(true);
    end;

    /// <summary>Returns GetNotes for the Submit message contract.</summary>
    local procedure SubmitGetNotes(var Notes: Text): Boolean
    begin
        Notes := SubmitNotesTxt;
        exit(true);
    end;
}
