namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Implements the version 1 Projects.Usage.Reject contract.</summary>
codeunit 70013413 "TS Usage Reject Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    /// <summary>Checks the permissions this message type needs.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Mgt: Codeunit "TS Usage Mgt ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.Usage.Reject") then
            exit(false);
        exit(Mgt.CanUse(4));
    end;

    /// <summary>Usage lines have no native filter table.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(0);
    end;

    /// <summary>Describes this operation in the session language.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Rejects submitted usage lines of a time sheet with an optional comment.', Comment = 'is-IS=Hafnar innsendum notkunarlínum tímaskýrslu með valfrjálsri athugasemd.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Provides localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'time sheet, usage, reject', Comment = 'is-IS=tímaskýrsla, notkun, hafna';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Distinguishes this operation during discovery.</summary>
    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Projects.Usage.Reject: Rejects submitted usage lines of a time sheet with an optional comment.', Comment = 'is-IS=Projects.Usage.Reject: Hafnar innsendum notkunarlínum tímaskýrslu með valfrjálsri athugasemd.';
    begin
        exit(SelectionLbl);
    end;

    /// <summary>Declares the message direction.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Inbound);
    end;

    /// <summary>Declares the data-only version 1 envelope.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Contract: Codeunit "TS Usage Contract ori";
    begin
        exit(Contract.GetEnvelope(Envelope));
    end;

    /// <summary>No target keys are declared; the request data carries the keys.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        exit(false);
    end;

    /// <summary>Declares the request keys.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Contract: Codeunit "TS Usage Contract ori";
    begin
        exit(Contract.GetParameters(4, Parameters));
    end;

    /// <summary>Declares the stable success response.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "TS Usage Contract ori";
    begin
        exit(Contract.GetResponse(Response, 4));
    end;

    /// <summary>Declares the Bifrost error codes.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        CodeContract: Codeunit "Msg Contract Mgt ori";
        Contract: Codeunit "Projects Contract ori";
    begin
        Errors := Contract.Errors();
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The time sheet in timeSheetNo does not exist, or a number in entryNos is not a usage line of that time sheet.', 'Read the time sheet and entry numbers with Projects.Usage.List.'));
        Contract.AddUnknownKey(Errors, false);
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'A usage line in entryNos is not Submitted, or the call runs inside another uncommitted transaction. Nothing is changed.', 'Check the state with Projects.Usage.List. Run the call outside an uncommitted batch.'));
        exit(true);
    end;

    /// <summary>Documents the effect.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Contract: Codeunit "TS Usage Contract ori";
    begin
        exit(Contract.GetEffect(4, Effect));
    end;

    /// <summary>No additional meter is declared.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>No additional related types are declared.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    begin
        exit(false);
    end;

    /// <summary>No additional workflow chapter is declared.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Provides a request example with its answer.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
        TitleTxt: Label 'Reject one submitted usage line with a comment', Locked = true;
        RequestTxt: Label '{"timeSheetNo":"SHEET-001","entryNos":[101],"comment":"The quantity is too high."}', Locked = true;
        ResponseTxt: Label '{"status":"Success","lines":[{"entryNo":101,"timeSheetNo":"SHEET-001","lineNo":10000,"type":"Item","no":"ITEM-001","date":"2026-10-14","quantity":2,"unitOfMeasure":"PCS","status":"Rejected","reversed":false,"journalTemplate":"","journalBatch":"","journalLineNo":0,"ledgerEntryNo":0,"changed":true}]}', Locked = true;
    begin
        exit(Contract.AddExample(Examples, 'Projects.Usage.Reject', TitleTxt, RequestTxt, ResponseTxt));
    end;

    /// <summary>Provides localized operation help.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := GetDescription();
        exit(true);
    end;

    /// <summary>Documents the rules of this operation.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Only the approver named on the time sheet can reject, as in Business Central. Segregation of duties comes from the resource''s approver setup in Business Central. Only Submitted lines can be rejected. The comment is limited to 250 characters.', Comment = 'is-IS=Aðeins samþykktaraðilinn sem er nefndur á tímaskýrslunni getur hafnað, eins og í Business Central. Aðskilnaður starfa kemur frá uppsetningu samþykkjanda á forðanum í Business Central. Aðeins innsendum línum er hægt að hafna. Athugasemd er mest 250 stafir.';
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    /// <summary>Runs the operation after the license and version checks.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Mgt: Codeunit "TS Usage Mgt ori";
    begin
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.Usage.Reject") then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Mgt.Execute(Argument, 4);
    end;
}
