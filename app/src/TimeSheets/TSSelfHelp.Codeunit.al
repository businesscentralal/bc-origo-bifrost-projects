namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>
/// Help chapters (errors, effect, related, target) of the self-service and approval time sheet types (projects#129).
/// Every error code a type can return has its own when and fix; the chapters name real message types.
/// </summary>
codeunit 70013485 "TS Self Help ori"
{
    Access = Internal;

    var
        PermTablesWhenLbl: Label 'The caller cannot read or write the time sheet tables.', Comment = 'is-IS=Kallandinn getur ekki lesið eða skrifað tímaskýrslutöflurnar.';
        PermSelfFixLbl: Label 'Assign PROJ TS SELF ori together with BIFROST Read ori.', Comment = 'is-IS=Úthlutaðu PROJ TS SELF ori ásamt BIFROST Read ori.';
        UnmappedOwnerWhenLbl: Label 'The caller is not Time Sheet Owner User ID on any resource.', Comment = 'is-IS=Kallandinn er ekki Time Sheet Owner User ID á neinum forða.';
        UnmappedOwnerFixLbl: Label 'Ask an administrator to set your user as Time Sheet Owner User ID on your resource.', Comment = 'is-IS=Biddu stjórnanda að skrá notandann þinn sem Time Sheet Owner User ID á forðann þinn.';
        NotOwnerWhenLbl: Label 'timeSheetNo names a sheet whose Owner User ID is another user.', Comment = 'is-IS=timeSheetNo vísar á skýrslu sem annar notandi á (Owner User ID).';
        NotOwnerFixLbl: Label 'Use one of your own sheets (read them with Projects.MyTimeSheet.Get). To work on another user''s sheet an administrator uses Projects.TimeSheetLine.Set.', Comment = 'is-IS=Notaðu eigin skýrslu (lestu þær með Projects.MyTimeSheet.Get). Stjórnandi notar Projects.TimeSheetLine.Set til að vinna með skýrslu annars notanda.';
        NotApproverWhenLbl: Label 'The time sheet names another user as Approver User ID.', Comment = 'is-IS=Tímaskýrslan nefnir annan notanda sem Approver User ID.';
        NotApproverFixLbl: Label 'Use a sheet from your queue; read it with Projects.TimeSheetApproval.Get.', Comment = 'is-IS=Notaðu skýrslu úr þinni biðröð; lestu hana með Projects.TimeSheetApproval.Get.';
        SelfApproveWhenLbl: Label 'The caller is both owner and approver of the time sheet.', Comment = 'is-IS=Kallandinn er bæði eigandi og samþykkjandi tímaskýrslunnar.';
        SelfApproveFixLbl: Label 'Ask another approver to decide on your own time sheet.', Comment = 'is-IS=Biddu annan samþykkjanda að taka ákvörðun um eigin tímaskýrslu.';
        MissingKeyFixLbl: Label 'Send the missing key.', Comment = 'is-IS=Sendu lykilinn sem vantar.';
        FormatFixLbl: Label 'Send the key with the documented type, length and range.', Comment = 'is-IS=Sendu lykilinn með skráðu tagi, lengd og bili.';
        UnknownWhenLbl: Label 'The request contains a key this type does not accept.', Comment = 'is-IS=Beiðnin inniheldur lykil sem þessi tegund tekur ekki við.';
        UnknownFixLbl: Label 'Remove the unknown key.', Comment = 'is-IS=Fjarlægðu óþekkta lykilinn.';
        NotFoundFixLbl: Label 'Use an identifier that exists.', Comment = 'is-IS=Notaðu auðkenni sem er til.';
        IsolatedFixLbl: Label 'Run the call outside an uncommitted batch.', Comment = 'is-IS=Keyrðu kallið utan óstaðfestrar lotu.';
        RuntimeFixLbl: Label 'Correct the Business Central error in the message and retry.', Comment = 'is-IS=Leiðréttu Business Central villuna í skilaboðunum og reyndu aftur.';
        ConflictWhenLbl: Label 'Both timeSheetNo and timeSheetId were sent.', Comment = 'is-IS=Bæði timeSheetNo og timeSheetId voru send.';
        ConflictFixLbl: Label 'Send only one identifier for the time sheet.', Comment = 'is-IS=Sendu aðeins eitt auðkenni fyrir tímaskýrsluna.';
        GetFormatWhenLbl: Label 'timeSheetNo is longer than 20 characters, from or to is not a YYYY-MM-DD date, status is not Open, Submitted, Rejected or Approved, or take is outside 1..100 or skip is below 0.', Comment = 'is-IS=timeSheetNo er lengra en 20 stafir, from eða to er ekki dagsetning á sniðinu YYYY-MM-DD, status er ekki Open, Submitted, Rejected eða Approved, eða take er utan 1..100 eða skip er undir 0.';
        GetApprovalFormatWhenLbl: Label 'timeSheetNo is longer than 20 characters, from or to is not a YYYY-MM-DD date, or take is outside 1..100 or skip is below 0.', Comment = 'is-IS=timeSheetNo er lengra en 20 stafir, from eða to er ekki dagsetning á sniðinu YYYY-MM-DD, eða take er utan 1..100 eða skip er undir 0.';
        GetMissingWhenLbl: Label 'Only one of from and to was sent.', Comment = 'is-IS=Aðeins annað af from og to var sent.';
        GetMissingFixLbl: Label 'Send both from and to, or neither.', Comment = 'is-IS=Sendu bæði from og to, eða hvorugt.';
        GetInvalidWhenLbl: Label 'from is later than to.', Comment = 'is-IS=from er síðar en to.';
        GetInvalidFixLbl: Label 'Send from <= to.', Comment = 'is-IS=Sendu from <= to.';
        GetNotFoundWhenLbl: Label 'timeSheetNo does not match a time sheet in your own sheets or queue.', Comment = 'is-IS=timeSheetNo passar ekki við tímaskýrslu í þínum skýrslum eða biðröð.';
        CreateMissingWhenLbl: Label 'startingDate is missing.', Comment = 'is-IS=startingDate vantar.';
        CreateMissingFixLbl: Label 'Send startingDate.', Comment = 'is-IS=Sendu startingDate.';
        CreateChooseWhenLbl: Label 'resourceNo is missing, you own more than one time sheet resource and your Bifröst user setup names none of them; expected lists them.', Comment = 'is-IS=resourceNo vantar, þú átt fleiri en einn tímaskýrsluforða og Bifröst-notandauppsetningin þín nefnir engan þeirra; expected telur þá upp.';
        CreateChooseFixLbl: Label 'You own more than one resource. Send resourceNo with one of the listed resources.', Comment = 'is-IS=Þú átt fleiri en einn forða. Sendu resourceNo með einum af forðunum sem eru taldir upp.';
        CreateSetupWhenLbl: Label 'resourceNo is missing and your Bifröst user setup names a resource you do not own or that does not use time sheets.', Comment = 'is-IS=resourceNo vantar og Bifröst-notandauppsetningin þín nefnir forða sem þú átt ekki eða sem notar ekki tímaskýrslur.';
        CreateSetupFixLbl: Label 'Fix Resource No. in your Bifröst user setup, or send resourceNo.', Comment = 'is-IS=Lagaðu forðanúmerið í Bifröst-notandauppsetningunni þinni, eða sendu resourceNo.';
        CreateFormatWhenLbl: Label 'startingDate is not a YYYY-MM-DD date or resourceNo is longer than 20 characters.', Comment = 'is-IS=startingDate er ekki dagsetning á sniðinu YYYY-MM-DD eða resourceNo er lengra en 20 stafir.';
        CreateInvalidWhenLbl: Label 'startingDate is not the first weekday of a time sheet period in Resources Setup.', Comment = 'is-IS=startingDate er ekki fyrsti vikudagur tímaskýrslutímabils í Resources Setup.';
        CreateInvalidFixLbl: Label 'Use a startingDate on the Time Sheet First Weekday from Resources Setup.', Comment = 'is-IS=Notaðu startingDate á Time Sheet First Weekday úr Resources Setup.';
        CreatePermWhenLbl: Label 'The caller cannot create time sheets, the resource is not a time sheet resource of the caller, or the caller owns no time sheet resource.', Comment = 'is-IS=Kallandinn getur ekki stofnað tímaskýrslur, forðinn er ekki tímaskýrsluforði kallanda, eða kallandinn á engan tímaskýrsluforða.';
        CreatePermFixLbl: Label 'Assign PROJ TS SELF ori with BIFROST Read ori, use a resource whose Time Sheet Owner User ID is your user, or ask an administrator to set it.', Comment = 'is-IS=Úthlutaðu PROJ TS SELF ori með BIFROST Read ori, notaðu forða þar sem Time Sheet Owner User ID er notandinn þinn, eða biddu stjórnanda að skrá það.';
        CreatePreWhenLbl: Label 'Resources Setup has no Time Sheet Nos., or the call runs inside an uncommitted batch.', Comment = 'is-IS=Resources Setup hefur ekki Time Sheet Nos., eða kallið keyrir í óstaðfestri lotu.';
        CreatePreFixLbl: Label 'Ask an administrator to set Time Sheet Nos. in Resources Setup, or run the call outside an uncommitted batch.', Comment = 'is-IS=Biddu stjórnanda að setja Time Sheet Nos. í Resources Setup, eða keyrðu kallið utan óstaðfestrar lotu.';
        CreateRuntimeWhenLbl: Label 'Business Central refused to create the sheet; the message carries its error text.', Comment = 'is-IS=Business Central hafnaði því að stofna skýrsluna; skilaboðin bera villutexta þess.';
        LineMissingWhenLbl: Label 'timeSheetNo or lines is missing; or a new line (no lineNo) lacks type, or a Job line lacks projectNo or taskNo.', Comment = 'is-IS=timeSheetNo eða lines vantar; eða ný lína (án lineNo) vantar type, eða Job-línu vantar projectNo eða taskNo.';
        LineFormatWhenLbl: Label 'timeSheetNo, lines or a line key has the wrong JSON type, length or value: lines must contain 1..100 objects, type must be project/resource (or legacy Job/Resource), chargeable must be boolean, and hours[].quantity (or days[].hours) must be numeric with a valid date.', Comment = 'is-IS=timeSheetNo, lines eða lykill línu er af röngu JSON-tagi, lengd eða gildi: lines verður að innihalda 1..100 hluti, type verður að vera project/resource (eða eldri Job/Resource), chargeable verður að vera boole-gildi og hours[].quantity (eða days[].hours) verður að vera tala með gildri dagsetningu.';
        LineInvalidWhenLbl: Label 'A day is outside the time sheet period, appears twice on one line, has hours outside 0..24, or the type of an existing line is changed.', Comment = 'is-IS=Dagur er utan tímabils skýrslunnar, kemur tvisvar fyrir á einni línu, hefur stundir utan 0..24, eða tegund línu sem er til er breytt.';
        LineInvalidFixLbl: Label 'Use dates inside the sheet period, each date once per line, hours from 0 to 24, and keep the line type; add a new line for another type.', Comment = 'is-IS=Notaðu dagsetningar innan tímabils skýrslunnar, hverja dagsetningu einu sinni á línu, stundir frá 0 til 24, og haltu tegund línunnar; bættu við nýrri línu fyrir aðra tegund.';
        LineNotFoundWhenLbl: Label 'timeSheetNo or a lineNo does not exist.', Comment = 'is-IS=timeSheetNo eða lineNo er ekki til.';
        LineLockedWhenLbl: Label 'A line to edit is Submitted, Approved, posted or partially posted; only unposted Open or Rejected lines can be changed.', Comment = 'is-IS=Lína sem á að breyta er Submitted, Approved, bókuð eða bókuð að hluta; aðeins óbókuðum Open eða Rejected línum er hægt að breyta.';
        LineLockedFixLbl: Label 'Use an unposted Open or Rejected line. For unposted Submitted or Approved time, ask the approver to reject the line or an administrator to reopen it with Projects.TimeSheet.Reopen. Add a new line for posted or partially posted time.', Comment = 'is-IS=Notaðu óbókaða Open eða Rejected línu. Fyrir óbókaðan Submitted eða Approved tíma skaltu biðja samþykkjanda að hafna línunni eða stjórnanda að opna hana aftur með Projects.TimeSheet.Reopen. Bættu við nýrri línu fyrir bókaðan eða að hluta bókaðan tíma.';
        LinePreWhenLbl: Label 'The call runs inside an uncommitted batch, but the write must commit on its own.', Comment = 'is-IS=Kallið keyrir í óstaðfestri lotu en skrifið verður að staðfesta sjálft.';
        LineRuntimeWhenLbl: Label 'Business Central refused a line or day; all entries of the call are rolled back and the message carries its error text.', Comment = 'is-IS=Business Central hafnaði línu eða degi; allar færslur kallsins eru afturkallaðar og skilaboðin bera villutexta þess.';
        SubmitMissingWhenLbl: Label 'Neither timeSheetNo nor resourceNo with date was sent.', Comment = 'is-IS=Hvorki timeSheetNo né resourceNo með date var sent.';
        SubmitMissingFixLbl: Label 'Send timeSheetNo, or resourceNo together with date.', Comment = 'is-IS=Sendu timeSheetNo, eða resourceNo ásamt date.';
        SubmitFormatWhenLbl: Label 'A key has the wrong type, or lineNos holds a value that is not a positive integer.', Comment = 'is-IS=Lykill er af röngu tagi, eða lineNos inniheldur gildi sem er ekki jákvæð heiltala.';
        SubmitNotFoundWhenLbl: Label 'The time sheet, or a selected lineNo, does not exist.', Comment = 'is-IS=Tímaskýrslan, eða valið lineNo, er ekki til.';
        SubmitConflictWhenLbl: Label 'timeSheetNo was sent together with resourceNo and date.', Comment = 'is-IS=timeSheetNo var sent ásamt resourceNo og date.';
        SubmitConflictFixLbl: Label 'Send timeSheetNo, or resourceNo with date, not both.', Comment = 'is-IS=Sendu timeSheetNo, eða resourceNo með date, ekki hvort tveggja.';
        SubmitPermWhenLbl: Label 'The caller cannot read or write the time sheet tables, is not an owner of any resource, or the sheet belongs to another user.', Comment = 'is-IS=Kallandinn getur ekki lesið eða skrifað tímaskýrslutöflurnar, er ekki eigandi neins forða, eða skýrslan tilheyrir öðrum notanda.';
        SubmitPermFixLbl: Label 'Assign PROJ TS SELF ori with BIFROST Read ori and submit only your own sheets.', Comment = 'is-IS=Úthlutaðu PROJ TS SELF ori með BIFROST Read ori og sendu aðeins eigin skýrslur inn.';
        SubmitEmptyWhenLbl: Label 'The sheet has no open lines to submit, or the call runs inside an uncommitted batch.', Comment = 'is-IS=Skýrslan hefur engar opnar línur til að senda inn, eða kallið keyrir í óstaðfestri lotu.';
        SubmitEmptyFixLbl: Label 'Add lines first with Projects.MyTimeSheetLine.Set, or run the call outside an uncommitted batch.', Comment = 'is-IS=Bættu við línum fyrst með Projects.MyTimeSheetLine.Set, eða keyrðu kallið utan óstaðfestrar lotu.';
        SubmitInvalidWhenLbl: Label 'A selected line cannot be submitted, for example it is Approved or Business Central refuses it.', Comment = 'is-IS=Ekki er hægt að senda valda línu inn, til dæmis er hún Approved eða Business Central hafnar henni.';
        SubmitInvalidFixLbl: Label 'Select only Open or Rejected lines, fix the line and submit again.', Comment = 'is-IS=Veldu aðeins Open eða Rejected línur, lagfærðu línuna og sendu aftur inn.';
        SubmitRuntimeWhenLbl: Label 'Business Central refused the submission; all selected lines are rolled back.', Comment = 'is-IS=Business Central hafnaði innsendingunni; allar valdar línur eru afturkallaðar.';
        DecisionMissingWhenLbl: Label 'Neither timeSheetNo nor timeSheetId was sent.', Comment = 'is-IS=Hvorki timeSheetNo né timeSheetId var sent.';
        DecisionMissingFixLbl: Label 'Send exactly one of timeSheetNo and timeSheetId.', Comment = 'is-IS=Sendu nákvæmlega annað hvort timeSheetNo eða timeSheetId.';
        DecisionFormatWhenLbl: Label 'timeSheetNo is longer than 20 characters, timeSheetId is not a GUID, lineNos holds a value that is not a positive integer, or comment is longer than 80 characters.', Comment = 'is-IS=timeSheetNo er lengra en 20 stafir, timeSheetId er ekki GUID, lineNos inniheldur gildi sem er ekki jákvæð heiltala, eða comment er lengra en 80 stafir.';
        DecisionNotFoundWhenLbl: Label 'The time sheet, or a selected lineNo, does not exist.', Comment = 'is-IS=Tímaskýrslan, eða valið lineNo, er ekki til.';
        ApproveInvalidWhenLbl: Label 'A selected line is not Submitted. An explicitly selected Approved line is returned with changed false.', Comment = 'is-IS=Valin lína er ekki Submitted. Valin lína sem er þegar Approved skilar changed false.';
        RejectInvalidWhenLbl: Label 'A selected line is not Submitted.', Comment = 'is-IS=Valin lína er ekki Submitted.';
        InvalidDecisionFixLbl: Label 'Read the queue with Projects.TimeSheetApproval.Get and select Submitted lines, or omit lineNos.', Comment = 'is-IS=Lestu biðröðina með Projects.TimeSheetApproval.Get og veldu Submitted línur, eða slepptu lineNos.';
        DecisionRuntimeWhenLbl: Label 'Business Central refused the action; all selected lines are rolled back.', Comment = 'is-IS=Business Central hafnaði aðgerðinni; allar valdar línur eru afturkallaðar.';
        DecisionPreWhenLbl: Label 'The call runs inside an uncommitted batch, but the action must commit on its own.', Comment = 'is-IS=Kallið keyrir í óstaðfestri lotu en aðgerðin verður að staðfesta sjálf.';
        GetPermWhenLbl: Label 'The caller cannot read the time sheet tables, is not an owner of any resource, or timeSheetNo names another user''s sheet.', Comment = 'is-IS=Kallandinn getur ekki lesið tímaskýrslutöflurnar, er ekki eigandi neins forða, eða timeSheetNo vísar á skýrslu annars notanda.';
        GetPermFixLbl: Label 'Assign PROJ TS SELF ori with BIFROST Read ori and read only your own sheets.', Comment = 'is-IS=Úthlutaðu PROJ TS SELF ori með BIFROST Read ori og lestu aðeins eigin skýrslur.';
        ApprovalGetPermWhenLbl: Label 'The caller cannot read the time sheet tables, is not an approver of any resource, or timeSheetNo names a sheet outside the queue.', Comment = 'is-IS=Kallandinn getur ekki lesið tímaskýrslutöflurnar, er ekki samþykkjandi neins forða, eða timeSheetNo vísar á skýrslu utan biðraðar.';
        ApprovalGetPermFixLbl: Label 'Assign PROJ TS APPROVER ori with BIFROST Read ori and read only sheets from your queue.', Comment = 'is-IS=Úthlutaðu PROJ TS APPROVER ori með BIFROST Read ori og lestu aðeins skýrslur úr þinni biðröð.';
        DecisionPermWhenLbl: Label 'The caller cannot write the time sheet tables, is not an approver of any resource, is not the Approver User ID of this sheet, or owns the sheet.', Comment = 'is-IS=Kallandinn getur ekki skrifað tímaskýrslutöflurnar, er ekki samþykkjandi neins forða, er ekki Approver User ID þessarar skýrslu, eða á skýrsluna.';
        DecisionPermFixLbl: Label 'Assign PROJ TS APPROVER ori with BIFROST Read ori and decide only on sheets from your queue that you do not own.', Comment = 'is-IS=Úthlutaðu PROJ TS APPROVER ori með BIFROST Read ori og taktu aðeins ákvörðun um skýrslur úr þinni biðröð sem þú átt ekki.';
        SelfPermissionSetTxt: Label 'BIFROST Read ori, PROJ TS SELF ori', Locked = true;
        ApproverPermissionSetTxt: Label 'BIFROST Read ori, PROJ TS APPROVER ori', Locked = true;
        OwnerPreLbl: Label 'The caller is Time Sheet Owner User ID on a resource and has the PROJ TS SELF ori permission set.', Comment = 'is-IS=Kallandinn er Time Sheet Owner User ID á forða og hefur heimildasafnið PROJ TS SELF ori.';
        ApproverPreLbl: Label 'The caller is Time Sheet Approver User ID of the sheet, does not own it, and has the PROJ TS APPROVER ori permission set.', Comment = 'is-IS=Kallandinn er Time Sheet Approver User ID skýrslunnar, á hana ekki og hefur heimildasafnið PROJ TS APPROVER ori.';
        ApproverQueuePreLbl: Label 'The caller is Time Sheet Approver User ID on a resource and has the PROJ TS APPROVER ori permission set.', Comment = 'is-IS=Kallandinn er Time Sheet Approver User ID á forða og hefur heimildasafnið PROJ TS APPROVER ori.';
        SetupPreLbl: Label 'Resources Setup has Time Sheet Nos. and startingDate is on the Time Sheet First Weekday.', Comment = 'is-IS=Resources Setup hefur Time Sheet Nos. og startingDate er á Time Sheet First Weekday.';
        SheetExistsPreLbl: Label 'The time sheet exists and belongs to the caller; Create it first with Projects.MyTimeSheet.Create when the period has none.', Comment = 'is-IS=Tímaskýrslan er til og tilheyrir kallanda; stofnaðu hana fyrst með Projects.MyTimeSheet.Create ef tímabilið hefur enga.';
        EditablePreLbl: Label 'Every line to edit is unposted Open or Rejected and has no posted or partially posted details. Item and resource usage lines are not part of this type.', Comment = 'is-IS=Allar línur sem á að breyta eru óbókaðar Open eða Rejected og hafa enga bókaða eða að hluta bókaða sundurliðun. Notkunarlínur vara og forða eru ekki hluti af þessari tegund.';
        SubmitPreLbl: Label 'The sheet has Open or Rejected lines. Each line must be valid for Business Central submission.', Comment = 'is-IS=Skýrslan hefur Open eða Rejected línur. Hver lína verður að vera gild fyrir innsendingu í Business Central.';
        SubmittedPreLbl: Label 'Every selected line is Submitted (the owner sent it with Projects.MyTimeSheet.Submit).', Comment = 'is-IS=Allar valdar línur eru Submitted (eigandinn sendi þær með Projects.MyTimeSheet.Submit).';
        ReadChangesLbl: Label 'Reads only; nothing is written.', Comment = 'is-IS=Les aðeins; engu er skrifað.';
        CreateChangesLbl: Label 'Inserts one Time Sheet Header, with its lines left empty, for the caller''s resource and period. If the sheet already exists nothing changes (created false). A successful call commits.', Comment = 'is-IS=Setur inn eina Time Sheet Header fyrir forða og tímabil kallanda, án lína. Ef skýrslan er þegar til breytist ekkert (created false). Heppnað kall staðfestir breytingar.';
        LineChangesLbl: Label 'Inserts or updates Time Sheet Line and Time Sheet Detail records of the caller''s own sheet in one transaction. An edited Rejected line returns to Open. An explicit non-empty hours/days edit that leaves an existing eligible line with zero total hours deletes the line and all its details, returning deleted=true. A zero-hour day is kept if other days still have hours. Creating a zero-hour line or editing chargeable only does not delete it. Any failure rolls back the whole call.', Comment = 'is-IS=Setur inn eða uppfærir Time Sheet Line og Time Sheet Detail á eigin skýrslu kallanda í einni færslu. Breytt Rejected lína fer aftur í Open. Bein breyting með ótómu hours/days-fylki sem skilur eftir núll heildarstundir á fyrirliggjandi breytanlegri línu eyðir línunni og allri sundurliðun hennar og skilar deleted=true. Degi með núll stundir er haldið ef aðrir dagar hafa enn stundir. Stofnun línu með núll stundir eða breyting á chargeable eingöngu eyðir henni ekki. Sérhver bilun afturkallar allt kallið.';
        SubmitChangesLbl: Label 'Sets the selected Open or Rejected lines to Submitted through the native submit action. Already Submitted lines return changed false. A successful call commits; any failure rolls back all selected lines.', Comment = 'is-IS=Setur valdar Open eða Rejected línur í Submitted með innlendu innsendingaraðgerðinni. Línur sem eru þegar Submitted skila changed false. Heppnað kall staðfestir breytingar; bilun afturkallar allar valdar línur.';
        ApproveChangesLbl: Label 'Sets the selected Submitted lines to Approved through the native approve action; approving absence lines also posts their absence entries. Already Approved selected lines return changed false. A successful call commits; any failure rolls back all selected lines.', Comment = 'is-IS=Setur valdar Submitted línur í Approved með innlendu samþykktaraðgerðinni; samþykki fjarvistarlína bókar einnig fjarvistarfærslur þeirra. Valdar línur sem eru þegar Approved skila changed false. Heppnað kall staðfestir breytingar; bilun afturkallar allar valdar línur.';
        RejectChangesLbl: Label 'Sets the selected Submitted lines to Rejected through the native reject action and stores comment on each rejected line. A successful call commits; any failure rolls back all selected lines.', Comment = 'is-IS=Setur valdar Submitted línur í Rejected með innlendu höfnunaraðgerðinni og vistar comment á hverri hafnaðri línu. Heppnað kall staðfestir breytingar; bilun afturkallar allar valdar línur.';
        GetTimeSheetUseLbl: Label 'Projects.TimeSheet.Get when an administrator reads sheets of any user.', Comment = 'is-IS=Projects.TimeSheet.Get þegar stjórnandi les skýrslur hvaða notanda sem er.';
        RelCreateLbl: Label 'you need a sheet for a period that has none.', Comment = 'is-IS=þú þarft skýrslu fyrir tímabil sem hefur enga.';
        RelAddLinesLbl: Label 'you add or edit lines and hours on your own sheet.', Comment = 'is-IS=þú bætir við eða breytir línum og stundum á eigin skýrslu.';
        RelReadOwnLbl: Label 'you read your own sheets, line status and rejection comments, or check whether a sheet exists.', Comment = 'is-IS=þú lest eigin skýrslur, stöðu lína og höfnunarathugasemdir, eða athugar hvort skýrsla er til.';
        RelSubmitLbl: Label 'the lines are complete and ready for approval.', Comment = 'is-IS=línurnar eru fullkláraðar og tilbúnar til samþykktar.';
        RelReopenLbl: Label 'you must change lines that are already Submitted or Approved (an administrator reopens them first).', Comment = 'is-IS=þú þarft að breyta línum sem eru þegar Submitted eða Approved (stjórnandi opnar þær fyrst aftur).';
        RelAbsenceLbl: Label 'you register absence, not project or resource hours.', Comment = 'is-IS=þú skráir fjarvist, ekki verk- eða forðastundir.';
        RelAdminLineSetLbl: Label 'you need keys the self-service type lacks, or you work on another user''s sheet (administrator).', Comment = 'is-IS=þú þarft lykla sem sjálfsafgreiðslutegundin hefur ekki, eða vinnur með skýrslu annars notanda (stjórnandi).';
        RelAdminCreateLbl: Label 'an administrator creates a sheet for another user''s resource.', Comment = 'is-IS=stjórnandi stofnar skýrslu fyrir forða annars notanda.';
        RelAdminSubmitLbl: Label 'an administrator sends lines in for the owner.', Comment = 'is-IS=stjórnandi sendir línur inn fyrir eigandann.';
        RelQueueLbl: Label 'you read the queue of submitted sheets and their hours before deciding.', Comment = 'is-IS=þú lest biðröð innsendra skýrslna og stundir þeirra áður en þú tekur ákvörðun.';
        RelApproveLbl: Label 'the submitted hours are correct.', Comment = 'is-IS=innsendar stundir eru réttar.';
        RelRejectLbl: Label 'the hours need correction; the owner then edits the lines and submits again.', Comment = 'is-IS=laga þarf stundirnar; eigandinn breytir þá línunum og sendir aftur inn.';
        RelAdminApproveLbl: Label 'an administrator approves sheets across approvers.', Comment = 'is-IS=stjórnandi samþykkir skýrslur þvert á samþykkjendur.';
        RelOwnGetLbl: Label 'you read your own sheets, not your queue.', Comment = 'is-IS=þú lest eigin skýrslur, ekki biðröðina þína.';
        TargetSheetLbl: Label 'Own time sheet number, maximum 20 characters.', Comment = 'is-IS=Númer eigin tímaskýrslu, mest 20 stafir.';
        TargetOptionalSheetLbl: Label 'Optional time sheet number, maximum 20 characters.', Comment = 'is-IS=Valfrjálst tímaskýrslunúmer, mest 20 stafir.';
        TargetQueueSheetLbl: Label 'Time sheet number in the caller''s queue. Send exactly one of timeSheetNo and timeSheetId.', Comment = 'is-IS=Tímaskýrslunúmer í biðröð kallanda. Sendu nákvæmlega annað hvort timeSheetNo eða timeSheetId.';
        TargetIdLbl: Label 'Time sheet SystemId as a GUID; alternative to timeSheetNo.', Comment = 'is-IS=SystemId tímaskýrslu sem GUID; valkostur við timeSheetNo.';
        TargetResourceLbl: Label 'Own resource number, with date, when timeSheetNo is omitted.', Comment = 'is-IS=Númer eigin forða, með date, þegar timeSheetNo er sleppt.';

    /// <summary>Adds one error entry per code the type can return, each with its own when and fix.</summary>
    procedure GetErrors(MessageType: Enum "Message Type ori"; var Errors: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        case MessageType of
            MessageType::"Projects.MyTimeSheet.Get":
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, GetPermWhenLbl, GetPermFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, GetMissingWhenLbl, GetMissingFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, GetInvalidWhenLbl, GetInvalidFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, GetFormatWhenLbl, FormatFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownWhenLbl, UnknownFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, GetNotFoundWhenLbl, NotFoundFixLbl));
                end;
            MessageType::"Projects.TimeSheetApproval.Get":
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ApprovalGetPermWhenLbl, ApprovalGetPermFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, GetMissingWhenLbl, GetMissingFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, GetInvalidWhenLbl, GetInvalidFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, GetApprovalFormatWhenLbl, FormatFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownWhenLbl, UnknownFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, GetNotFoundWhenLbl, NotFoundFixLbl));
                end;
            MessageType::"Projects.MyTimeSheet.Create":
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, CreatePermWhenLbl, CreatePermFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, CreateSetupWhenLbl, CreateSetupFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, CreateMissingWhenLbl, CreateMissingFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, CreateChooseWhenLbl, CreateChooseFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, CreateInvalidWhenLbl, CreateInvalidFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, CreateFormatWhenLbl, FormatFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownWhenLbl, UnknownFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, CreatePreWhenLbl, CreatePreFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, CreateRuntimeWhenLbl, RuntimeFixLbl));
                end;
            MessageType::"Projects.MyTimeSheetLine.Set":
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, PermTablesWhenLbl, PermSelfFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, UnmappedOwnerWhenLbl, UnmappedOwnerFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, NotOwnerWhenLbl, NotOwnerFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, LineMissingWhenLbl, MissingKeyFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, LineInvalidWhenLbl, LineInvalidFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, LineFormatWhenLbl, FormatFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownWhenLbl, UnknownFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, LineNotFoundWhenLbl, NotFoundFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, LineLockedWhenLbl, LineLockedFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, LinePreWhenLbl, IsolatedFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, LineRuntimeWhenLbl, RuntimeFixLbl));
                end;
            MessageType::"Projects.MyTimeSheet.Submit":
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, SubmitPermWhenLbl, SubmitPermFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, SubmitMissingWhenLbl, SubmitMissingFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, SubmitFormatWhenLbl, FormatFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownWhenLbl, UnknownFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, SubmitNotFoundWhenLbl, NotFoundFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, SubmitConflictWhenLbl, SubmitConflictFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidLine, SubmitInvalidWhenLbl, SubmitInvalidFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, SubmitEmptyWhenLbl, SubmitEmptyFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, SubmitRuntimeWhenLbl, RuntimeFixLbl));
                end;
            MessageType::"Projects.TimeSheetApproval.Approve", MessageType::"Projects.TimeSheetApproval.Reject":
                begin
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, DecisionPermWhenLbl, DecisionPermFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, NotApproverWhenLbl, NotApproverFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, SelfApproveWhenLbl, SelfApproveFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, DecisionMissingWhenLbl, DecisionMissingFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, DecisionFormatWhenLbl, FormatFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownWhenLbl, UnknownFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, DecisionNotFoundWhenLbl, NotFoundFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ConflictWhenLbl, ConflictFixLbl));
                    if MessageType = MessageType::"Projects.TimeSheetApproval.Approve" then
                        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidLine, ApproveInvalidWhenLbl, InvalidDecisionFixLbl))
                    else
                        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidLine, RejectInvalidWhenLbl, InvalidDecisionFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, DecisionPreWhenLbl, IsolatedFixLbl));
                    Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, DecisionRuntimeWhenLbl, RuntimeFixLbl));
                end;
            else
                exit(false);
        end;
        exit(true);
    end;

    /// <summary>Documents changes, permission sets and preconditions at the level of Projects.TimeSheetLine.Set.</summary>
    procedure GetEffect(MessageType: Enum "Message Type ori"; var Effect: JsonObject): Boolean
    var
        Preconditions: JsonArray;
    begin
        case MessageType of
            MessageType::"Projects.MyTimeSheet.Get":
                begin
                    Preconditions.Add(OwnerPreLbl);
                    Effect.Add('effect', 'read');
                    Effect.Add('changes', ReadChangesLbl);
                    Effect.Add('idempotent', true);
                    Effect.Add('permissionSet', SelfPermissionSetTxt);
                end;
            MessageType::"Projects.TimeSheetApproval.Get":
                begin
                    Preconditions.Add(ApproverQueuePreLbl);
                    Effect.Add('effect', 'read');
                    Effect.Add('changes', ReadChangesLbl);
                    Effect.Add('idempotent', true);
                    Effect.Add('permissionSet', ApproverPermissionSetTxt);
                end;
            MessageType::"Projects.MyTimeSheet.Create":
                begin
                    Preconditions.Add(OwnerPreLbl);
                    Preconditions.Add(SetupPreLbl);
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', CreateChangesLbl);
                    Effect.Add('idempotent', true);
                    Effect.Add('permissionSet', SelfPermissionSetTxt);
                end;
            MessageType::"Projects.MyTimeSheetLine.Set":
                begin
                    Preconditions.Add(OwnerPreLbl);
                    Preconditions.Add(SheetExistsPreLbl);
                    Preconditions.Add(EditablePreLbl);
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', LineChangesLbl);
                    Effect.Add('idempotent', false);
                    Effect.Add('permissionSet', SelfPermissionSetTxt);
                end;
            MessageType::"Projects.MyTimeSheet.Submit":
                begin
                    Preconditions.Add(OwnerPreLbl);
                    Preconditions.Add(SubmitPreLbl);
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', SubmitChangesLbl);
                    Effect.Add('idempotent', true);
                    Effect.Add('permissionSet', SelfPermissionSetTxt);
                end;
            MessageType::"Projects.TimeSheetApproval.Approve":
                begin
                    Preconditions.Add(ApproverPreLbl);
                    Preconditions.Add(SubmittedPreLbl);
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', ApproveChangesLbl);
                    Effect.Add('idempotent', true);
                    Effect.Add('permissionSet', ApproverPermissionSetTxt);
                end;
            MessageType::"Projects.TimeSheetApproval.Reject":
                begin
                    Preconditions.Add(ApproverPreLbl);
                    Preconditions.Add(SubmittedPreLbl);
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', RejectChangesLbl);
                    Effect.Add('idempotent', false);
                    Effect.Add('permissionSet', ApproverPermissionSetTxt);
                end;
            else
                exit(false);
        end;
        Effect.Add('preconditions', Preconditions);
        exit(true);
    end;

    /// <summary>Names the real alternative message types, each with the condition to switch to it.</summary>
    procedure GetRelated(MessageType: Enum "Message Type ori"; var Related: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        case MessageType of
            MessageType::"Projects.MyTimeSheet.Get":
                begin
                    Related.Add(Contract.RelatedEntry('Projects.MyTimeSheet.Create', RelCreateLbl));
                    Related.Add(Contract.RelatedEntry('Projects.MyTimeSheetLine.Set', RelAddLinesLbl));
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheetApproval.Get', RelQueueLbl));
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheet.Get', GetTimeSheetUseLbl));
                end;
            MessageType::"Projects.MyTimeSheet.Create":
                begin
                    Related.Add(Contract.RelatedEntry('Projects.MyTimeSheet.Get', RelReadOwnLbl));
                    Related.Add(Contract.RelatedEntry('Projects.MyTimeSheetLine.Set', RelAddLinesLbl));
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheet.Create', RelAdminCreateLbl));
                end;
            MessageType::"Projects.MyTimeSheetLine.Set":
                begin
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheetLine.Set', RelAdminLineSetLbl));
                    Related.Add(Contract.RelatedEntry('Projects.MyTimeSheet.Submit', RelSubmitLbl));
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheet.Reopen', RelReopenLbl));
                    Related.Add(Contract.RelatedEntry('Projects.Absence.Register', RelAbsenceLbl));
                end;
            MessageType::"Projects.MyTimeSheet.Submit":
                begin
                    Related.Add(Contract.RelatedEntry('Projects.MyTimeSheetLine.Set', RelAddLinesLbl));
                    Related.Add(Contract.RelatedEntry('Projects.MyTimeSheet.Get', RelReadOwnLbl));
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheet.Submit', RelAdminSubmitLbl));
                end;
            MessageType::"Projects.TimeSheetApproval.Get":
                begin
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheetApproval.Approve', RelApproveLbl));
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheetApproval.Reject', RelRejectLbl));
                    Related.Add(Contract.RelatedEntry('Projects.MyTimeSheet.Get', RelOwnGetLbl));
                end;
            MessageType::"Projects.TimeSheetApproval.Approve":
                begin
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheetApproval.Get', RelQueueLbl));
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheetApproval.Reject', RelRejectLbl));
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheet.Approve', RelAdminApproveLbl));
                end;
            MessageType::"Projects.TimeSheetApproval.Reject":
                begin
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheetApproval.Get', RelQueueLbl));
                    Related.Add(Contract.RelatedEntry('Projects.TimeSheetApproval.Approve', RelApproveLbl));
                    Related.Add(Contract.RelatedEntry('Projects.MyTimeSheetLine.Set', RelAddLinesLbl));
                end;
            else
                exit(false);
        end;
        exit(true);
    end;

    /// <summary>Describes the keys that identify the time sheet the call acts on.</summary>
    procedure GetTarget(MessageType: Enum "Message Type ori"; var Target: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        case MessageType of
            MessageType::"Projects.MyTimeSheet.Get",
            MessageType::"Projects.TimeSheetApproval.Get":
                Target.Add(Contract.TargetEntry('data.timeSheetNo', 'string', TargetOptionalSheetLbl));
            MessageType::"Projects.MyTimeSheetLine.Set":
                Target.Add(Contract.TargetEntry('data.timeSheetNo', 'string', TargetSheetLbl));
            MessageType::"Projects.MyTimeSheet.Submit":
                begin
                    Target.Add(Contract.TargetEntry('data.timeSheetNo', 'string', TargetSheetLbl));
                    Target.Add(Contract.TargetEntry('data.resourceNo', 'string', TargetResourceLbl));
                end;
            MessageType::"Projects.TimeSheetApproval.Approve", MessageType::"Projects.TimeSheetApproval.Reject":
                begin
                    Target.Add(Contract.TargetEntry('data.timeSheetNo', 'string', TargetQueueSheetLbl));
                    Target.Add(Contract.TargetEntry('data.timeSheetId', 'string', TargetIdLbl));
                end;
            else
                exit(false);
        end;
        exit(true);
    end;
}
