namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.WIP;
using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Finance.GeneralLedger.Ledger;

/// <summary>Executes native WIP operations and returns the actual calculated and posted entry state.</summary>
codeunit 70013520 "Projects WIP ori"
{
    Access = Internal;
    /// <summary>Runs inside the existing Projects process transaction, preserving native WIP and posting validation.</summary>
    procedure Execute(var Argument: Record "Message Argument ori")
    var
        Project: Record Job;
        WIP: Codeunit "Job Calculate WIP";
        Input: Codeunit "Projects Input ori";
        Request: JsonObject;
        Response: JsonObject;
        ProjectNo: Code[20];
        PostingDate: Date;
        DocumentNo: Code[20];
    begin
        if Argument.Type = "Message Type ori"::"Projects.WIP.Reverse" then begin
            Reverse(Argument);
            exit;
        end;
        if Argument.Type = "Message Type ori"::"Projects.WIP.Post" then begin
            Post(Argument, false);
            exit;
        end;
        if Argument.Type = "Message Type ori"::"Projects.WIP.PreviewPost" then begin
            Post(Argument, true);
            exit;
        end;
        Request := Argument.GetRequestJson();
        ProjectNo := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        if not Project.Get(ProjectNo) then begin
            Input.RespondWithUnknownProject(Argument, Request.GetText('projectNo'));
            exit;
        end;
        if Argument.Type <> "Message Type ori"::"Projects.WIP.Get" then begin
            Evaluate(PostingDate, Request.GetText('postingDate'), 9);
            DocumentNo := CopyStr(Request.GetText('documentNo'), 1, MaxStrLen(DocumentNo));
            case Argument.Type of
                "Message Type ori"::"Projects.WIP.Calculate":
                    WIP.JobCalcWIP(Project, PostingDate, DocumentNo);
            end;
        end;
        Response.Add('status', 'Success');
        Response.Add('projectNo', ProjectNo);
        Response.Add('entries', ReadWIPEntries(ProjectNo));
        Response.Add('glEntries', ReadGLEntries(ProjectNo));
        Argument.SetResponseJson(Response);
    end;

    /// <summary>Declares reversal keys without changing the existing posting contract.</summary>
    procedure ReverseParameters() Result: JsonArray
    var
        Contract: Codeunit "Projects Contract ori";
        Input: Codeunit "Projects Followup Input ori";
    begin
        Result := Contract.Parameters('WIP', 'Reverse', false);
        Result.Add(Input.Parameter('expectedCount', 'integer', false, 'Number of posted WIP entries marked for reversal and not yet reversed. Omit to preview when confirmation is required.', 0));
    end;

    /// <summary>Validates reversal input and counts candidates; the native write caller owns the transaction lock.</summary>
    procedure ValidateReverse(var Argument: Record "Message Argument ori"; var Count: Integer): Boolean
    var
        Project: Record Job;
        Entry: Record "Job WIP G/L Entry";
        Input: Codeunit "Projects Followup Input ori";
        Request: JsonObject;
        ProjectNo: Code[20];
        InvalidDataLbl: Label 'Send data as a JSON object.', Comment = 'is-IS=Sendu data sem JSON-hlut.';
        MissingLbl: Label 'The project does not exist.', Comment = 'is-IS=Verkefnið er ekki til.';
        NoEntriesLbl: Label 'There are no posted WIP entries eligible for reversal.', Comment = 'is-IS=Engar bókaðar færslur verka í vinnslu eru tiltækar til bakfærslu.';
        CompleteLbl: Label 'Completed project WIP cannot be reversed.', Comment = 'is-IS=Ekki er hægt að bakfæra lokin verk í vinnslu.';
        FindLbl: Label 'Check projectNo with Data.Records.Get.', Comment = 'is-IS=Athugaðu projectNo með Data.Records.Get.';
    begin
        Count := 0;
        if not TryReadRequest(Argument, Request) then begin
            ClearLastError();
            exit(Input.Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, 'data', InvalidDataLbl));
        end;
        if not Input.Validate(Argument, Request, ReverseParameters()) then
            exit(false);
        ProjectNo := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        if not Project.Get(ProjectNo) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, MissingLbl, 'projectNo', ProjectNo, '', FindLbl);
            exit(false);
        end;
        Entry.SetRange("Job No.", ProjectNo);
        Entry.SetRange("Job Complete", true);
        if not Entry.IsEmpty() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, CompleteLbl, 'projectNo', ProjectNo, '', 'Projects.WIP.Get');
            exit(false);
        end;
        Entry.SetRange("Job Complete");
        Entry.SetRange(Reverse, true);
        Entry.SetRange(Reversed, false);
        Count := Entry.Count();
        if Count = 0 then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, NoEntriesLbl, 'projectNo', ProjectNo, '', 'Projects.WIP.Get');
            exit(false);
        end;
        exit(true);
    end;

    /// <summary>Validates a WIP Post or PreviewPost request and counts its eligible records (#183). The caller owns the transaction and lock.</summary>
    procedure ValidatePost(var Argument: Record "Message Argument ori"; var Count: Integer): Boolean
    var
        Project: Record Job;
        WIPEntry: Record "Job WIP Entry";
        GLEntry: Record "Job WIP G/L Entry";
        Request: JsonObject;
        ProjectNo: Code[20];
        MissingLbl: Label 'The project does not exist.', Comment = 'is-IS=Verkefnið er ekki til.';
        FindLbl: Label 'Check projectNo with Data.Records.Get.', Comment = 'is-IS=Athugaðu projectNo með Data.Records.Get.';
        NothingLbl: Label 'There is no calculated WIP to post for the project. Run Projects.WIP.Calculate first.', Comment = 'is-IS=Engin reiknuð verk í vinnslu eru til bókunar fyrir verkefnið. Keyrðu fyrst Projects.WIP.Calculate.';
        NoReverseLbl: Label 'There are no posted WIP entries eligible for reversal.', Comment = 'is-IS=Engar bókaðar færslur verka í vinnslu eru tiltækar til bakfærslu.';
        CompleteLbl: Label 'Completed project WIP cannot be reversed.', Comment = 'is-IS=Ekki er hægt að bakfæra lokin verk í vinnslu.';
    begin
        Count := 0;
        Request := Argument.GetRequestJson();
        ProjectNo := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        if not Project.Get(ProjectNo) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, MissingLbl, 'projectNo', ProjectNo, '', FindLbl);
            exit(false);
        end;
        if ReadReverseOnly(Request) then begin
            // Same native eligibility as Projects.WIP.Reverse; missing new calculated WIP does not matter here.
            GLEntry.SetRange("Job No.", ProjectNo);
            GLEntry.SetRange("Job Complete", true);
            if not GLEntry.IsEmpty() then begin
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, CompleteLbl, 'projectNo', ProjectNo, '', 'Projects.WIP.Get');
                exit(false);
            end;
            GLEntry.SetRange("Job Complete");
            GLEntry.SetRange(Reverse, true);
            GLEntry.SetRange(Reversed, false);
            Count := GLEntry.Count();
            if Count = 0 then begin
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, NoReverseLbl, 'projectNo', ProjectNo, '', 'Projects.WIP.Get');
                exit(false);
            end;
            exit(true);
        end;
        WIPEntry.SetRange("Job No.", ProjectNo);
        Count := WIPEntry.Count();
        if Count = 0 then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, NothingLbl, 'projectNo', ProjectNo, '', 'Projects.WIP.Calculate');
            exit(false);
        end;
        exit(true);
    end;

    /// <summary>Validates the Post request shape and eligibility for the confirmation step, before any write (#183).</summary>
    procedure ValidatePostRequest(var Argument: Record "Message Argument ori"; var Count: Integer): Boolean
    var
        Contract: Codeunit "Projects Contract ori";
        Input: Codeunit "Projects Followup Input ori";
        Request: JsonObject;
        Parameters: JsonArray;
        InvalidDataLbl: Label 'Send data as a JSON object.', Comment = 'is-IS=Sendu data sem JSON-hlut.';
    begin
        Count := 0;
        if not TryReadRequest(Argument, Request) then begin
            ClearLastError();
            exit(Input.Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, 'data', InvalidDataLbl));
        end;
        Parameters := Contract.Parameters('WIP', 'Post', false);
        Parameters.Add(Input.Parameter('expectedCount', 'integer', false, 'The one project named by projectNo: always 1.', 0));
        if not Input.Validate(Argument, Request, Parameters) then
            exit(false);
        exit(ValidatePost(Argument, Count));
    end;

    /// <summary>True when the request names an existing project; never raises an error.</summary>
    procedure ProjectExists(var Argument: Record "Message Argument ori"): Boolean
    var
        Project: Record Job;
        Request: JsonObject;
        Token: JsonToken;
    begin
        if not TryReadRequest(Argument, Request) then begin
            ClearLastError();
            exit(false);
        end;
        if not Request.Get('projectNo', Token) then
            exit(false);
        if not Token.IsValue() then
            exit(false);
        if Token.AsValue().IsNull() then
            exit(false);
        if StrLen(Token.AsValue().AsText()) > MaxStrLen(Project."No.") then
            exit(false);
        if Token.AsValue().AsText() = '' then
            exit(false);
        exit(Project.Get(CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Project."No."))));
    end;

    /// <summary>Reads the optional reverseOnly flag; omitted means false, as in the released contract.</summary>
    procedure ReadReverseOnly(Request: JsonObject): Boolean
    var
        Token: JsonToken;
    begin
        if not Request.Get('reverseOnly', Token) then
            exit(false);
        if not Token.IsValue() then
            exit(false);
        if Token.AsValue().IsNull() then
            exit(false);
        exit(Token.AsValue().AsBoolean());
    end;

    local procedure Post(var Argument: Record "Message Argument ori"; Preview: Boolean)
    var
        WIPEntry: Record "Job WIP Entry";
        WIPGLEntry: Record "Job WIP G/L Entry";
        GLRegister: Record "G/L Register";
        WIP: Codeunit "Job Calculate WIP";
        PostingGate: Codeunit "Proj. Posting Gate ori";
        PreviewContext: Codeunit "Proj. WIP Preview Run ori";
        Request: JsonObject;
        Response: JsonObject;
        ProjectNo: Code[20];
        DocumentNo: Code[20];
        PostingDate: Date;
        ReverseOnly: Boolean;
        Count: Integer;
        LastRegisterNo: Integer;
    begin
        if not Preview then
            if not PostingGate.AssertCanPost(Argument) then
                exit;
        // Recount under the same lock as the native write, inside its rollback boundary (#183 ruling 3).
        WIPEntry.LockTable();
        WIPGLEntry.LockTable();
        if not ValidatePost(Argument, Count) then
            exit;
        Request := Argument.GetRequestJson();
        ProjectNo := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        DocumentNo := CopyStr(Request.GetText('documentNo'), 1, MaxStrLen(DocumentNo));
        Evaluate(PostingDate, Request.GetText('postingDate'), 9);
        ReverseOnly := ReadReverseOnly(Request);
        if GLRegister.FindLast() then
            LastRegisterNo := GLRegister."No.";
        if ReverseOnly then
            WIP.CalcGLWIP(ProjectNo, true, DocumentNo, PostingDate, false)
        else
            WIP.CalcGLWIP(ProjectNo, false, DocumentNo, PostingDate, true);
        if Preview then begin
            Response.Add('status', 'Success');
            Response.Add('preview', true);
            Response.Add('projectNo', ProjectNo);
            Response.Add('reverseOnly', ReverseOnly);
            Response.Add('eligibleCount', Count);
            AddGLResult(Response, LastRegisterNo, true);
            PreviewContext.SetResponse(Response);
            exit;
        end;
        Response.Add('status', 'Success');
        Response.Add('projectNo', ProjectNo);
        Response.Add('entries', ReadWIPEntries(ProjectNo));
        Response.Add('glEntries', ReadGLEntries(ProjectNo));
        Response.Add('reverseOnly', ReverseOnly);
        Response.Add('eligibleCount', Count);
        AddGLResult(Response, LastRegisterNo, false);
        Argument.SetResponseJson(Response);
    end;

    /// <summary>Adds the G/L registers, entry count and account totals this invocation created after LastRegisterNo.</summary>
    local procedure AddGLResult(var Response: JsonObject; LastRegisterNo: Integer; Preview: Boolean)
    var
        GLRegister: Record "G/L Register";
        GLEntry: Record "G/L Entry";
        GLAccount: Record "G/L Account";
        Registers: JsonArray;
        Simulated: JsonArray;
        Accounts: JsonArray;
        Item: JsonObject;
        Totals: Dictionary of [Code[20], Decimal];
        AccountOrder: List of [Code[20]];
        AccountNo: Code[20];
        Total: Decimal;
        EntryCount: Integer;
        RegisterNo: Integer;
    begin
        GLRegister.SetFilter("No.", '>%1', LastRegisterNo);
        if GLRegister.FindSet() then
            repeat
                if GLRegister."To Entry No." >= GLRegister."From Entry No." then begin
                    Clear(Item);
                    Item.Add('registerNo', GLRegister."No.");
                    Item.Add('fromEntryNo', GLRegister."From Entry No.");
                    Item.Add('toEntryNo', GLRegister."To Entry No.");
                    Registers.Add(Item);
                    RegisterNo := GLRegister."No.";
                    GLEntry.SetRange("Entry No.", GLRegister."From Entry No.", GLRegister."To Entry No.");
                    if GLEntry.FindSet() then
                        repeat
                            EntryCount += 1;
                            if Totals.Get(GLEntry."G/L Account No.", Total) then
                                Totals.Set(GLEntry."G/L Account No.", Total + GLEntry.Amount)
                            else begin
                                Totals.Add(GLEntry."G/L Account No.", GLEntry.Amount);
                                AccountOrder.Add(GLEntry."G/L Account No.");
                            end;
                            if Preview then begin
                                // Rollback-only identifiers are never presented as persisted results.
                                Clear(Item);
                                Item.Add('accountNo', GLEntry."G/L Account No.");
                                Item.Add('postingDate', GLEntry."Posting Date");
                                Item.Add('documentNo', GLEntry."Document No.");
                                Item.Add('description', GLEntry.Description);
                                Item.Add('amount', GLEntry.Amount);
                                Simulated.Add(Item);
                            end;
                        until GLEntry.Next() = 0;
                end;
            until GLRegister.Next() = 0;
        foreach AccountNo in AccountOrder do begin
            Clear(Item);
            Item.Add('accountNo', AccountNo);
            if GLAccount.Get(AccountNo) then
                Item.Add('name', GLAccount.Name)
            else
                Item.Add('name', '');
            Item.Add('amount', Totals.Get(AccountNo));
            Accounts.Add(Item);
        end;
        Response.Add('glEntryCount', EntryCount);
        Response.Add('accounts', Accounts);
        if Preview then begin
            Response.Add('simulatedGLEntries', Simulated);
            exit;
        end;
        Response.Add('registers', Registers);
        if Registers.Count() = 1 then
            Response.Add('registerNo', RegisterNo);
    end;

    [TryFunction]
    local procedure TryReadRequest(var Argument: Record "Message Argument ori"; var Request: JsonObject)
    begin
        Request := Argument.GetRequestJson();
    end;

    local procedure Reverse(var Argument: Record "Message Argument ori")
    var
        Entry: Record "Job WIP G/L Entry";
        WIP: Codeunit "Job Calculate WIP";
        PostingGate: Codeunit "Proj. Posting Gate ori";
        ConfirmGate: Codeunit "Confirm Gate ori";
        Request: JsonObject;
        Response: JsonObject;
        CurrentWIP: JsonObject;
        ReversedEntries: JsonArray;
        ProjectNo: Code[20];
        DocumentNo: Code[20];
        PostingDate: Date;
        Count: Integer;
        CountLbl: Label 'posted project WIP entries to reverse', Comment = 'is-IS=bókaðar færslur verka í vinnslu sem á að bakfæra';
        SummaryLbl: Label 'Reversed %1 posted WIP entries. Recalculate with Projects.WIP.Calculate before posting again.', Comment = '%1 = reversed entry count, is-IS=Bakfærði %1 bókaðar færslur verka í vinnslu. Endurreiknaðu með Projects.WIP.Calculate áður en þú bókar aftur.';
    begin
        if not PostingGate.AssertCanPost(Argument) then
            exit;
        // Count and confirm under the same lock as the native write, inside its rollback boundary.
        Entry.LockTable();
        if not ValidateReverse(Argument, Count) then
            exit;
        if not ConfirmGate.Confirm(Argument, Count, CountLbl) then
            exit;
        Request := Argument.GetRequestJson();
        ProjectNo := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        DocumentNo := CopyStr(Request.GetText('documentNo'), 1, MaxStrLen(DocumentNo));
        Evaluate(PostingDate, Request.GetText('postingDate'), 9);
        ReversedEntries := ReadGLEntries(ProjectNo, true);
        WIP.CalcGLWIP(ProjectNo, true, DocumentNo, PostingDate, false);
        CurrentWIP.Add('status', 'Success');
        CurrentWIP.Add('projectNo', ProjectNo);
        CurrentWIP.Add('entries', ReadWIPEntries(ProjectNo));
        CurrentWIP.Add('glEntries', ReadGLEntries(ProjectNo));
        Response.Add('status', 'Success');
        Response.Add('projectNo', ProjectNo);
        Response.Add('reversedEntries', ReversedEntries);
        Response.Add('wip', CurrentWIP);
        Response.Add('nextStep', 'Projects.WIP.Calculate');
        Response.Add('summary', StrSubstNo(SummaryLbl, Count));
        Argument.SetResponseJson(Response);
    end;

    local procedure ReadWIPEntries(ProjectNo: Code[20]) Result: JsonArray
    var
        Entry: Record "Job WIP Entry";
        Item: JsonObject;
        Names: List of [Text];
        Ordinals: List of [Integer];
    begin
        Entry.SetRange("Job No.", ProjectNo);
        Names := Entry.Type.Names();
        Ordinals := Entry.Type.Ordinals();
        if Entry.FindSet() then
            repeat
                Clear(Item);
                Item.Add('entryNo', Entry."Entry No.");
                Item.Add('documentNo', Entry."Document No.");
                Item.Add('postingDate', Entry."WIP Posting Date");
                Item.Add('accountNo', Entry."G/L Account No.");
                Item.Add('balanceAccountNo', Entry."G/L Bal. Account No.");
                Item.Add('amount', Entry."WIP Entry Amount");
                Item.Add('type', Names.Get(Ordinals.IndexOf(Entry.Type.AsInteger())));
                Item.Add('complete', Entry."Job Complete");
                Result.Add(Item);
            until Entry.Next() = 0;
    end;

    local procedure ReadGLEntries(ProjectNo: Code[20]): JsonArray
    begin
        exit(ReadGLEntries(ProjectNo, false));
    end;

    local procedure ReadGLEntries(ProjectNo: Code[20]; ReversalCandidatesOnly: Boolean) Result: JsonArray
    var
        Entry: Record "Job WIP G/L Entry";
        Item: JsonObject;
        Names: List of [Text];
        Ordinals: List of [Integer];
    begin
        Entry.SetRange("Job No.", ProjectNo);
        if ReversalCandidatesOnly then begin
            Entry.SetRange(Reverse, true);
            Entry.SetRange(Reversed, false);
        end;
        Names := Entry.Type.Names();
        Ordinals := Entry.Type.Ordinals();
        if Entry.FindSet() then
            repeat
                Clear(Item);
                Item.Add('entryNo', Entry."Entry No.");
                Item.Add('documentNo', Entry."Document No.");
                Item.Add('postingDate', Entry."Posting Date");
                Item.Add('accountNo', Entry."G/L Account No.");
                Item.Add('balanceAccountNo', Entry."G/L Bal. Account No.");
                Item.Add('amount', Entry."WIP Entry Amount");
                Item.Add('type', Names.Get(Ordinals.IndexOf(Entry.Type.AsInteger())));
                Item.Add('complete', Entry."Job Complete");
                Item.Add('reversed', Entry.Reversed or ReversalCandidatesOnly);
                Item.Add('glEntryNo', Entry."G/L Entry No.");
                Result.Add(Item);
            until Entry.Next() = 0;
    end;
}
