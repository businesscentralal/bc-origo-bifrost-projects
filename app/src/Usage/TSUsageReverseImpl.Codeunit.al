namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Implements the version 1 Projects.Usage.Reverse contract.</summary>
codeunit 70013415 "TS Usage Reverse Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    /// <summary>Checks the permissions this message type needs.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Mgt: Codeunit "TS Usage Mgt ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.Usage.Reverse") then
            exit(false);
        exit(Mgt.CanUse(6));
    end;

    /// <summary>Usage lines have no native filter table.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(0);
    end;

    /// <summary>Describes this operation in the session language.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Flags a posted usage line as reversed and optionally creates the reversing journal line.', Comment = 'is-IS=Merkir bókaða notkunarlínu sem bakfærða og býr valfrjálst til bakfærslulínu í færslubók.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Provides localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'time sheet, usage, reverse', Comment = 'is-IS=tímaskýrsla, notkun, bakfæra';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Distinguishes this operation during discovery.</summary>
    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Projects.Usage.Reverse: Flags a posted usage line as reversed and optionally creates the reversing journal line.', Comment = 'is-IS=Projects.Usage.Reverse: Merkir bókaða notkunarlínu sem bakfærða og býr valfrjálst til bakfærslulínu í færslubók.';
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
        exit(Contract.GetParameters(6, Parameters));
    end;

    /// <summary>Declares the stable success response.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "TS Usage Contract ori";
    begin
        exit(Contract.GetResponse(Response, 6));
    end;

    /// <summary>Declares the Bifrost error codes.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        CodeContract: Codeunit "Msg Contract Mgt ori";
        Contract: Codeunit "Projects Contract ori";
    begin
        Errors := Contract.Errors();
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The usage line in entryNo does not exist, or, with createJournalLine true, a journal template or batch does not exist. An unknown template or batch is reported on its template key: itemTemplate (with itemBatch), resourceTemplate (with resourceBatch) or jobTemplate (with jobBatch).', 'Read the entry number with Projects.Usage.List. For a journal key, send an existing template and one of its batches.'));
        Contract.AddUnknownKey(Errors, false);
        Errors.Add(CodeContract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The usage line in entryNo is not Posted or is already reversed, or the call runs inside another uncommitted transaction. Nothing is changed.', 'Check the state with Projects.Usage.List. Run the call outside an uncommitted batch.'));
        exit(true);
    end;

    /// <summary>Documents the effect.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Contract: Codeunit "TS Usage Contract ori";
    begin
        exit(Contract.GetEffect(6, Effect));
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
        TitleTxt: Label 'Reverse a posted item line and create the reversing journal line', Locked = true;
        RequestTxt: Label '{"entryNo":101,"createJournalLine":true,"itemTemplate":"ITEM","itemBatch":"DEFAULT"}', Locked = true;
        ResponseTxt: Label '{"status":"Success","lines":[{"entryNo":101,"timeSheetNo":"SHEET-001","lineNo":10000,"type":"Item","no":"ITEM-001","date":"2026-10-14","quantity":2,"unitOfMeasure":"PCS","status":"Posted","reversed":true,"journalTemplate":"ITEM","journalBatch":"DEFAULT","journalLineNo":10000,"ledgerEntryNo":3001,"changed":true}],"reversingJournalLineNo":10000}', Locked = true;
    begin
        exit(Contract.AddExample(Examples, 'Projects.Usage.Reverse', TitleTxt, RequestTxt, ResponseTxt));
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
        NotesLbl: Label 'Only a Posted line that is not yet reversed can be reversed, once. With createJournalLine true a journal line with negative quantity is created in the same transaction.', Comment = 'is-IS=Aðeins bókaða línu sem er ekki þegar bakfærð er hægt að bakfæra, einu sinni. Með createJournalLine true er búin til færslubókarlína með neikvæðu magni í sömu færslu.';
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
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.Usage.Reverse") then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Mgt.Execute(Argument, 6);
    end;
}
