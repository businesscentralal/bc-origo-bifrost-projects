namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Projects.TimeSheetApproval.Reject: Rejects submitted lines on a time sheet in the caller's approval queue, with a reason. (projects#38)</summary>
codeunit 70013588 "TS Approval Reject Impl ori" implements "Msg Interface ori", "Msg Contract ori", "Msg Discovery ori"
{
    Access = Internal;

    var
        DescriptionLbl: Label 'Rejects submitted lines on a time sheet in the caller''s approval queue, with a reason.', Comment = 'is-IS=Hafnar innsendum línum á tímaskýrslu í samþykktarbiðröð kallanda, með ástæðu.';
        KeywordsLbl: Label 'time sheet, approval, reject, reason, approver', Comment = 'is-IS=tímaskýrsla, samþykki, hafna, ástæða, samþykkjandi';
        OverviewLbl: Label 'The approver named on the sheet rejects submitted lines with a reason; the employee can then edit and submit again. The approver may be the sheet owner when the resource setup says so, as in Business Central. Each successful call commits; a failure rolls back every selected line.', Comment = 'is-IS=Samþykkjandi sem er nefndur á skýrslunni hafnar innsendum línum með ástæðu; starfsmaðurinn getur þá lagfært og sent inn aftur. Samþykkjandi má vera eigandi skýrslunnar ef uppsetning forðans segir það, eins og í Business Central. Hvert heppnað kall staðfestir; mistök afturkalla allar valdar línur.';
        NotesLbl: Label 'Approver only, checked here and again by the native writer. Every selected line must be Submitted. Segregation of duties comes from the resource''s approver setup in Business Central.', Comment = 'is-IS=Aðeins samþykkjandi, athugað hér og aftur í innbyggða skrifaranum. Allar valdar línur verða að vera innsendar. Aðskilnaður starfa kemur frá uppsetningu samþykkjanda á forðanum í Business Central.';
        Param0Lbl: Label 'Time sheet number. Send exactly one of timeSheetNo and timeSheetId.', Comment = 'is-IS=Númer tímaskýrslu. Sendu nákvæmlega annað hvort timeSheetNo eða timeSheetId.';
        Param1Lbl: Label 'Time sheet SystemId as a GUID; alternative to timeSheetNo.', Comment = 'is-IS=SystemId tímaskýrslu sem GUID; valkostur við timeSheetNo.';
        Param2Lbl: Label 'Positive integer line numbers. Omit for all submitted lines; an empty array selects none.', Comment = 'is-IS=Jákvæðar heiltölur línunúmera. Sleppt fyrir allar innsendar línur; tómt fylki velur engar.';
        Param3Lbl: Label 'Rejection reason, at most 80 characters, stored on every rejected line and returned by Projects.MyTimeSheet.Get.', Comment = 'is-IS=Ástæða höfnunar, mest 80 stafir, vistuð á hverri hafnaðri línu og skilað af Projects.MyTimeSheet.Get.';
        Resp0Lbl: Label 'Selected lines: timeSheetNo, lineNo, status (Rejected), changed.', Comment = 'is-IS=Valdar línur: timeSheetNo, lineNo, status (Rejected), changed.';

    /// <summary>Shows the type only to callers with the tables it uses.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        SelfMgt: Codeunit "TS Self Service Mgt ori";
        NativeMgt: Codeunit "TS Native Mgt ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.TimeSheetApproval.Reject") then
            exit(false);
        exit(SelfMgt.CanReadSheets() and NativeMgt.CanMaintainSheets(true));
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
        exit('Projects.TimeSheetApproval.Reject: ' + DescriptionLbl);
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

    /// <summary>Describes the keys that identify the time sheet.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Help: Codeunit "TS Self Help ori";
    begin
        exit(Help.GetTarget("Message Type ori"::"Projects.TimeSheetApproval.Reject", Target));
    end;

    /// <summary>Declares the accepted keys.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(Contract.Parameter('timeSheetNo', 'string', false, Param0Lbl));
        Parameters.Add(Contract.Parameter('timeSheetId', 'string', false, Param1Lbl));
        Parameters.Add(Contract.Parameter('lineNos', 'array', false, Param2Lbl));
        Parameters.Add(Contract.Parameter('comment', 'string', false, Param3Lbl));
        exit(true);
    end;

    /// <summary>Documents the response fields.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(Contract.ResponseField('lines', 'array', Resp0Lbl));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Documents every error code with its own when and fix.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Help: Codeunit "TS Self Help ori";
    begin
        exit(Help.GetErrors("Message Type ori"::"Projects.TimeSheetApproval.Reject", Errors));
    end;

    /// <summary>Declares effect, changes, permission sets and preconditions.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Help: Codeunit "TS Self Help ori";
    begin
        exit(Help.GetEffect("Message Type ori"::"Projects.TimeSheetApproval.Reject", Effect));
    end;

    /// <summary>Uses standard Foundation metering.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Names the real alternative message types.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Help: Codeunit "TS Self Help ori";
    begin
        exit(Help.GetRelated("Message Type ori"::"Projects.TimeSheetApproval.Reject", Related));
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
        Examples.Add(Contract.Example('Projects.TimeSheetApproval.Reject', '{"type":"Projects.TimeSheetApproval.Reject","data":{"timeSheetNo":"TS0002","comment":"Split the task."}}', '{"status":"Success","lines":[{"timeSheetNo":"TS0002","lineNo":10000,"status":"Rejected","changed":true}]}'));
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
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    /// <summary>Runs the own-only or approver-only check, then the call.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        SelfMgt: Codeunit "TS Self Service Mgt ori";
    begin
        Argument.AssertIsLicensed();
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.TimeSheetApproval.Reject") then
            exit;
        Argument.AssertVersion1();
        SelfMgt.ExecuteApprovalDecision(Argument, true);
    end;
}
