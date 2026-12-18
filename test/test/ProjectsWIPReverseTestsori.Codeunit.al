namespace Origo.Bifrost.Projects.Test;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.WIP;
using Microsoft.Sales.History;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>Issue 75 reversal, atomic refusal, confirmation and bilingual contract regression tests.</summary>
codeunit 97114 "Projects WIP Reverse Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";

    /// <summary>Reverses real native WIP postings and preserves every calculated record.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC01_AC02_PostedWIP_ReversesAndPreservesCalculation()
    var
        Entry: Record "Job WIP G/L Entry";
        GL: Record "G/L Entry";
        Request: JsonObject;
        Before: JsonObject;
        Response: JsonObject;
        Snapshot: Text;
        AfterSnapshot: Text;
        AccountNo: Code[20];
    begin
        // Story #75, AC01/AC02 | Time: fixed 2026-10-16 | Risk: native WIP posting only
        Request := PostedRequest();
        Before := ReadWIP(Request);
        Snapshot := CalculationSnapshot(Request);
        Assert.IsTrue(Before.GetArray('entries').Count() > 0, 'Unposted calculated WIP must exist before testing preservation');
        Request.Add('expectedCount', CandidateCount(Request));
        Request.Replace('documentNo', 'X75-REVERSE');
        Response := Execute(Request);
        Library.AssertStatus(Response, 'Success');
        Assert.AreEqual(Before.GetArray('glEntries').Count(), Response.GetArray('reversedEntries').Count(), 'Every posted candidate is returned');
        Assert.AreEqual('Projects.WIP.Calculate', Response.GetText('nextStep'), 'Recalculate next');
        Entry.SetRange("Job No.", Request.GetText('projectNo'));
        Entry.SetRange(Reversed, false);
        Assert.AreEqual(0, Entry.Count(), 'All posted WIP is reversed');
        GL.SetRange("Document No.", 'X75-REVERSE');
        Assert.IsTrue(GL.Count() > 0, 'Actual correcting general ledger entries exist');
        AccountNo := CopyStr(Request.GetText('projectNo'), 1, 20);
        AssertZeroBalance(AccountNo);
        AssertZeroBalance(CopyStr('Y' + AccountNo, 1, 20));
        AfterSnapshot := CalculationSnapshot(Request);
        Assert.AreEqual(Snapshot, AfterSnapshot, 'Every calculated WIP field and row remains unchanged');
        Assert.AreEqual(Format(Before.GetArray('entries')), Format(Response.GetObject('wip').GetArray('entries')), 'WIP response uses the Get shape');
        Library.RemoveOwnedWIPDimensions();
    end;

    /// <summary>Rejects a repeat reversal without posting again.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC03_AlreadyReversed_PreconditionFailed()
    var
        Request: JsonObject;
    begin
        // Story #75, AC03 | Time: fixed 2026-10-16 | Risk: None
        Request := PostedRequest();
        Request.Add('expectedCount', CandidateCount(Request));
        Library.AssertStatus(Execute(Request), 'Success');
        AssertUnchangedRefusal(Request, 'PreconditionFailed');
    end;

    /// <summary>Rejects an earlier reversal date with the native reason and rolls back all writes.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC03_EarlierDate_NativeReasonAndNoWrites()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #75, AC03 | Time: one day before native posting | Risk: rollback boundary
        Request := PostedRequest();
        Request.Add('expectedCount', CandidateCount(Request));
        Request.Replace('postingDate', '2026-10-15');
        Response := AssertUnchangedRefusal(Request, 'PreconditionFailed');
        Assert.IsTrue(Response.GetText('error').Contains(Request.GetText('projectNo')), 'Native date refusal identifies the project');
        Assert.AreEqual('Projects.WIP.Get', Response.GetText('nextStep'), 'Read WIP before retry');
    end;

    /// <summary>Refuses a project with no posted WIP.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC03_NoPostedWIP_PreconditionFailed()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #75, AC03 | Time: fixed 2026-10-16 | Risk: None
        Request := NewRequest();
        Response := AssertUnchangedRefusal(Request, 'PreconditionFailed');
        Assert.AreEqual('Projects.WIP.Get', Response.GetText('nextStep'), 'Inspect WIP next');
    end;

    /// <summary>Refuses the native completed-WIP no-op instead of claiming reversal.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC03_CompletedWIP_PreconditionFailed()
    var
        Entry: Record "Job WIP G/L Entry";
        Request: JsonObject;
    begin
        // Story #75, AC03 | Time: fixed 2026-10-16 | Risk: native silent no-op
        Request := PostedRequest();
        Entry.SetRange("Job No.", Request.GetText('projectNo'));
        Entry.FindFirst();
        Entry."Job Complete" := true;
        Entry.Modify();
        Request.Add('expectedCount', CandidateCount(Request));
        AssertUnchangedRefusal(Request, 'PreconditionFailed');
    end;

    /// <summary>Unknown project is a typed refusal before confirmation.</summary>
    [Test]
    procedure Scenario_AC04_UnknownProject_RecordNotFound()
    var
        Request: JsonObject;
    begin
        // Story #75, AC04 | Time: fixed date | Risk: None
        Request.Add('projectNo', 'X75-NOT-FOUND');
        Request.Add('postingDate', '2026-10-16');
        Request.Add('documentNo', 'X75');
        AssertUnchangedRefusal(Request, 'RecordNotFound');
    end;

    /// <summary>Refuses MissingPostingDate before any financial change.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC04_MissingPostingDate_Refused()
    var
        Request: JsonObject;
    begin
        // Story #75, AC04 | Time: fixed date | Risk: None
        Request := PostedRequest();
        Request.Remove('postingDate');
        AssertUnchangedRefusal(Request, 'MissingParameter');
    end;

    /// <summary>Refuses InvalidPostingDate before any financial change.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC04_InvalidPostingDate_Refused()
    var
        Request: JsonObject;
    begin
        // Story #75, AC04 | Time: fixed date | Risk: None
        Request := PostedRequest();
        Request.Replace('postingDate', 'not-a-date');
        AssertUnchangedRefusal(Request, 'InvalidParameterFormat');
    end;

    /// <summary>Refuses UnknownKey before any financial change.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC04_UnknownKey_Refused()
    var
        Request: JsonObject;
    begin
        // Story #75, AC04 | Time: fixed date | Risk: None
        Request := PostedRequest();
        Request.Add('recalculate', true);
        AssertUnchangedRefusal(Request, 'UnknownParameter');
    end;

    /// <summary>Refuses EmptyDocumentNo before any financial change.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC04_EmptyDocumentNo_Refused()
    var
        Request: JsonObject;
    begin
        // Story #75, AC04 | Time: fixed date | Risk: None
        Request := PostedRequest();
        Request.Replace('documentNo', '');
        AssertUnchangedRefusal(Request, 'MissingParameter');
    end;

    /// <summary>Refuses LongDocumentNo before any financial change.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC04_LongDocumentNo_Refused()
    var
        Request: JsonObject;
    begin
        // Story #75, AC04 | Time: fixed date | Risk: None
        Request := PostedRequest();
        Request.Replace('documentNo', PadStr('X', 21, 'X'));
        AssertUnchangedRefusal(Request, 'InvalidParameterFormat');
    end;

    /// <summary>Refuses FractionalCount before any financial change.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC04_FractionalCount_Refused()
    var
        Request: JsonObject;
    begin
        // Story #75, AC04 | Time: fixed date | Risk: None
        Request := PostedRequest();
        Request.Add('expectedCount', 1.5);
        AssertUnchangedRefusal(Request, 'InvalidParameterFormat');
    end;

    /// <summary>Refuses NegativeCount before any financial change.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC04_NegativeCount_Refused()
    var
        Request: JsonObject;
    begin
        // Story #75, AC04 | Time: fixed date | Risk: None
        Request := PostedRequest();
        Request.Add('expectedCount', -1);
        AssertUnchangedRefusal(Request, 'InvalidParameterFormat');
    end;

    /// <summary>Refuses StringCount before any financial change.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC04_StringCount_Refused()
    var
        Request: JsonObject;
    begin
        // Story #75, AC04 | Time: fixed date | Risk: None
        Request := PostedRequest();
        Request.Add('expectedCount', '1');
        AssertUnchangedRefusal(Request, 'InvalidParameterFormat');
    end;

    /// <summary>Returns the posted-entry count without any write.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC05_MissingCount_ConfirmationRequired()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #75, AC05 | Time: fixed date | Risk: Foundation confirmation enabled by default
        Request := PostedRequest();
        Response := AssertUnchangedRefusal(Request, 'ConfirmationRequired');
        Assert.AreEqual(Format(CandidateCount(Request), 0, 9), Response.GetText('expected'), 'Preview counts posted entries, not projects');
    end;

    /// <summary>Rejects a stale count without reversing anything.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC05_WrongCount_ConfirmationMismatch()
    var
        Request: JsonObject;
    begin
        // Story #75, AC05 | Time: fixed date | Risk: None
        Request := PostedRequest();
        Request.Add('expectedCount', CandidateCount(Request) + 1);
        AssertUnchangedRefusal(Request, 'ConfirmationMismatch');
    end;

    /// <summary>Read role plus native write permissions cannot pass the posting gate.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC06_ReadRole_PermissionDenied()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "Proj. WIP Reverse Impl ori";
        Lower: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
    begin
        // Story #75, AC06 | Time: no dates | Risk: no permission elevation
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Lower.AddPermissionSet('Proj Gate Test ori');
        Lower.AddPermissionSet('All Objects');
        Assert.IsFalse(Impl.IsEnabled(), 'Read role never advertises reversal');
        TempArgument.Insert(true);
        Impl.ExecuteBifrostTask(TempArgument);
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'Refusal precedes licence checks');
        Assert.IsTrue(Response.GetText('nextStep').Contains('BIFROST Full ori'), 'Permission refusal gives actionable guidance');
    end;

    /// <summary>No native permissions refuses before accessing project data.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC06_NoNativePermission_PermissionDenied()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "Proj. WIP Reverse Impl ori";
        Lower: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
    begin
        // Story #75, AC06 | Time: no dates | Risk: no native grants in product role
        Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        Assert.IsFalse(Impl.IsEnabled(), 'Missing native permissions hide reversal');
        TempArgument.Insert(true);
        Impl.ExecuteBifrostTask(TempArgument);
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'Missing native permissions refuse');
        Assert.IsTrue(Response.GetText('nextStep').Contains('BIFROST Full ori'), 'Native permission refusal gives actionable guidance');
    end;

    /// <summary>English chapters stay identical while discovery changes with session language.</summary>
    [Test]
    procedure Scenario_AC07_Bilingual_EnglishHelpLocalizedDiscovery()
    var
        Impl: Codeunit "Proj. WIP Reverse Impl ori";
        EnglishOverview: Text;
        IcelandicOverview: Text;
        EnglishDescription: Text;
        OldLanguage: Integer;
    begin
        // Story #75, AC07 | Time: none | Risk: session language restored
        OldLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Impl.GetOverview(EnglishOverview);
        EnglishDescription := Impl.GetDescription();
        GlobalLanguage(1039);
        Impl.GetOverview(IcelandicOverview);
        Assert.AreEqual(EnglishOverview, IcelandicOverview, 'Help chapters remain English');
        Assert.AreNotEqual(EnglishDescription, Impl.GetDescription(), 'Discovery is Icelandic');
        GlobalLanguage(OldLanguage);
    end;

    /// <summary>Preserves the owned dimension fixture without updating unrelated records.</summary>
    [ConfirmHandler]
    procedure DeclineDimensionUpdate(Question: Text[1024]; var Reply: Boolean)
    begin
        Reply := false;
    end;

    /// <summary>#183 AC1: Post answers registers, entry count and account totals that match the native Post WIP to G/L posting, and consumes the calculated WIP.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Story183_AC1_PostMatchesNativeBatchAndReturnsRegisters()
    var
        WIPEntry: Record "Job WIP Entry";
        WIPGLEntry: Record "Job WIP G/L Entry";
        NativeWIP: Codeunit "Job Calculate WIP";
        Request: JsonObject;
        Response: JsonObject;
        Preview: JsonObject;
        Registers: JsonArray;
        NativeTotals: Text;
        LastRegisterNo: Integer;
        NativeCount: Integer;
        EntryCount: Integer;
    begin
        // Story #183, AC1 | Time: fixed 2026-10-16 | Risk: native WIP posting on an owned fixture only
        Request := NewRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", Request), 'Success');
        LastRegisterNo := LastGLRegisterNo();
        // The native batch job's posting routine, rolled back: the reference result for the same fixture.
        asserterror begin
            NativeWIP.CalcGLWIP(CopyStr(Request.GetText('projectNo'), 1, 20), false, CopyStr(Request.GetText('documentNo'), 1, 20), 20261016D, true);
            NativeTotals := LedgerTotals(LastRegisterNo, NativeCount);
            Error('Rollback native reference');
        end;
        Assert.AreEqual('Rollback native reference', GetLastErrorText(), 'Native reference posting succeeded');
        Assert.IsTrue(NativeCount > 0, 'Native posting creates G/L entries');
        Assert.AreEqual(LastRegisterNo, LastGLRegisterNo(), 'Native reference left no register');

        Preview := Library.ExecuteNative("Message Type ori"::"Projects.WIP.PreviewPost", Request);
        Library.AssertStatus(Preview, 'Success');
        Assert.AreEqual(NativeTotals, ResponseTotals(Preview), 'Preview equals the native batch result');
        Assert.AreEqual(NativeCount, Preview.GetInteger('glEntryCount'), 'Preview entry count equals the native batch');
        Assert.IsFalse(Preview.Contains('registers'), 'Preview presents no rollback-only registers');
        Assert.AreEqual(LastRegisterNo, LastGLRegisterNo(), 'Preview left no register');

        Response := Library.ExecuteNative("Message Type ori"::"Projects.WIP.Post", Request);
        Library.AssertStatus(Response, 'Success');
        Assert.AreEqual(NativeTotals, ResponseTotals(Response), 'Post equals the native batch result');
        Assert.AreEqual(NativeTotals, LedgerTotals(LastRegisterNo, EntryCount), 'Answer equals the posted ledger');
        Assert.AreEqual(EntryCount, Response.GetInteger('glEntryCount'), 'Entry count equals the posted ledger');
        Assert.AreEqual(NativeCount, EntryCount, 'Same number of G/L entries as the native batch');
        Registers := Response.GetArray('registers');
        Assert.AreEqual(LastGLRegisterNo() - LastRegisterNo, Registers.Count(), 'Every register of this call is listed');
        if Registers.Count() = 1 then
            Assert.AreEqual(LastGLRegisterNo(), Response.GetInteger('registerNo'), 'Single register number')
        else
            Assert.IsFalse(Response.Contains('registerNo'), 'registerNo only for exactly one register');
        Assert.IsFalse(Response.GetBoolean('reverseOnly'), 'reverseOnly defaults to false');
        Assert.IsTrue(Response.Contains('entries') and Response.Contains('glEntries'), 'Released success fields remain');
        WIPEntry.SetRange("Job No.", Request.GetText('projectNo'));
        Assert.IsTrue(WIPEntry.IsEmpty(), 'Standard posting consumes the calculated WIP entries');
        WIPGLEntry.SetRange("Job No.", Request.GetText('projectNo'));
        Assert.IsFalse(WIPGLEntry.IsEmpty(), 'Posted WIP G/L state exists');
    end;

    /// <summary>#183 AC2: nothing to post is refused with nextStep Calculate, before confirmation, with no change.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Story183_AC2_NothingToPost_PreconditionFailed()
    var
        Request: JsonObject;
        Response: JsonObject;
        LastRegisterNo: Integer;
    begin
        // Story #183, AC2 | Time: fixed 2026-10-16 | Risk: None
        Request := NewRequest();
        Request.Add('expectedCount', 5);
        LastRegisterNo := LastGLRegisterNo();
        Response := AssertUnchangedRefusalOf("Message Type ori"::"Projects.WIP.Post", Request, 'PreconditionFailed');
        Assert.AreEqual('Projects.WIP.Calculate', Response.GetText('nextStep'), 'Calculate WIP next');
        Request.Remove('expectedCount');
        Response := AssertUnchangedRefusalOf("Message Type ori"::"Projects.WIP.PreviewPost", Request, 'PreconditionFailed');
        Assert.AreEqual('Projects.WIP.Calculate', Response.GetText('nextStep'), 'Preview gives the same guidance');
        Assert.AreEqual(LastRegisterNo, LastGLRegisterNo(), 'No register is created');
    end;

    /// <summary>#183 AC2: a mismatched expectedCount is refused through the confirmation step with no change.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Story183_AC2_ConfirmCount_IsOneProjectAfterEligibility()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "Proj. WIP Post Impl ori";
        Request: JsonObject;
        Count: Integer;
        Summary: Text;
    begin
        // Story #183, AC2 | Time: fixed 2026-10-16 | Risk: None
        Request := NewRequest();
        NewArgument(TempArgument, "Message Type ori"::"Projects.WIP.Post", Request);
        Assert.IsFalse(Impl.GetConfirmCount(TempArgument, Count, Summary), 'Empty eligible set refuses before confirmation');
        Assert.AreEqual('PreconditionFailed', TempArgument.GetResponseJson().GetText('code'), 'Refusal code');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", Request), 'Success');
        NewArgument(TempArgument, "Message Type ori"::"Projects.WIP.Post", Request);
        Assert.IsTrue(Impl.GetConfirmCount(TempArgument, Count, Summary), 'Eligible project confirms');
        Assert.AreEqual(1, Count, 'Released expectedCount stays one project');
    end;

    /// <summary>#183: reverseOnly true reverses like Projects.WIP.Reverse and keeps calculated WIP.</summary>
    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Story183_ReverseOnly_ReversesMarkedPostedWIP()
    var
        Request: JsonObject;
        Response: JsonObject;
        Snapshot: Text;
        Candidates: Integer;
        LastRegisterNo: Integer;
        EntryCount: Integer;
    begin
        // Story #183, ruling 2 | Time: fixed 2026-10-16 | Risk: native WIP posting on an owned fixture only
        Request := PostedRequest();
        Candidates := CandidateCount(Request);
        Snapshot := CalculationSnapshot(Request);
        LastRegisterNo := LastGLRegisterNo();
        Request.Add('reverseOnly', true);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.WIP.Post", Request);
        Library.AssertStatus(Response, 'Success');
        Assert.IsTrue(Response.GetBoolean('reverseOnly'), 'reverseOnly echoed');
        Assert.AreEqual(Candidates, Response.GetInteger('eligibleCount'), 'Reversal candidates counted');
        Assert.AreEqual(0, CandidateCount(Request), 'Every candidate reversed');
        Assert.AreEqual(Snapshot, CalculationSnapshot(Request), 'Calculated WIP is preserved');
        Assert.AreEqual(ResponseTotals(Response), LedgerTotals(LastRegisterNo, EntryCount), 'Account totals equal the posted ledger');
        Assert.AreEqual(EntryCount, Response.GetInteger('glEntryCount'), 'Entry count equals the posted ledger');
        // Nothing left to reverse: reversal guidance, no change.
        Response := AssertUnchangedRefusalOf("Message Type ori"::"Projects.WIP.Post", Request, 'PreconditionFailed');
        Assert.AreEqual('Projects.WIP.Get', Response.GetText('nextStep'), 'Reversal guidance');
    end;

    /// <summary>#183: the new optional key and the PreviewPost read contract, help English at 1033 and 1039.</summary>
    [Test]
    procedure Story183_Contract_ReverseOnlyOptional_PreviewRead()
    var
        PostImpl: Codeunit "Proj. WIP Post Impl ori";
        PreviewImpl: Codeunit "Proj. WIP Preview Impl ori";
        Parameters: JsonArray;
        Parameter: JsonToken;
        Effect: JsonObject;
        EnglishOverview: Text;
        IcelandicOverview: Text;
        EnglishNotes: Text;
        IcelandicNotes: Text;
        EnglishDescription: Text;
        OldLanguage: Integer;
        Found: Boolean;
    begin
        // Story #183, ruling 2/4/5 | Time: none | Risk: session language restored
        PostImpl.GetParameters(Parameters);
        foreach Parameter in Parameters do
            if Parameter.AsObject().GetText('name') = 'reverseOnly' then begin
                Found := true;
                Assert.IsFalse(Parameter.AsObject().GetBoolean('required'), 'reverseOnly is optional');
            end;
        Assert.IsTrue(Found, 'Post declares reverseOnly');
        Assert.AreEqual("Msg Direction ori"::Outbound, PreviewImpl.GetMessageDirection(), 'PreviewPost is Outbound');
        PreviewImpl.GetEffect(Effect);
        Assert.AreEqual('read', Effect.GetText('effect'), 'PreviewPost is a read type');
        OldLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        PreviewImpl.GetOverview(EnglishOverview);
        PostImpl.GetNotes(EnglishNotes);
        EnglishDescription := PreviewImpl.GetDescription();
        GlobalLanguage(1039);
        PreviewImpl.GetOverview(IcelandicOverview);
        PostImpl.GetNotes(IcelandicNotes);
        Assert.AreEqual(EnglishOverview, IcelandicOverview, 'Help chapters remain English');
        Assert.AreEqual(EnglishNotes, IcelandicNotes, 'Help notes remain English');
        Assert.AreNotEqual(EnglishDescription, PreviewImpl.GetDescription(), 'Discovery is Icelandic');
        GlobalLanguage(OldLanguage);
    end;

    local procedure NewArgument(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; Request: JsonObject)
    begin
        TempArgument.Reset();
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
    end;

    local procedure AssertUnchangedRefusalOf(MessageType: Enum "Message Type ori"; Request: JsonObject; CodeText: Text) Response: JsonObject
    var
        GL: Record "G/L Entry";
        Before: JsonObject;
        GLCount: Integer;
    begin
        Before := ReadWIP(Request);
        GLCount := GL.Count();
        Response := Library.ExecuteNative(MessageType, Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual(CodeText, Response.GetText('code'), Format(Response));
        Assert.AreEqual(GLCount, GL.Count(), 'No general ledger entry is posted');
        Assert.AreEqual(Format(Before), Format(ReadWIP(Request)), 'WIP state is unchanged');
    end;

    local procedure LastGLRegisterNo(): Integer
    var
        GLRegister: Record "G/L Register";
    begin
        if GLRegister.FindLast() then
            exit(GLRegister."No.");
    end;

    local procedure LedgerTotals(LastRegisterNo: Integer; var EntryCount: Integer) Result: Text
    var
        GLRegister: Record "G/L Register";
        GL: Record "G/L Entry";
        Totals: Dictionary of [Code[20], Decimal];
        Order: List of [Code[20]];
        AccountNo: Code[20];
        Total: Decimal;
    begin
        EntryCount := 0;
        GLRegister.SetFilter("No.", '>%1', LastRegisterNo);
        if GLRegister.FindSet() then
            repeat
                GL.SetRange("Entry No.", GLRegister."From Entry No.", GLRegister."To Entry No.");
                if (GLRegister."To Entry No." >= GLRegister."From Entry No.") and GL.FindSet() then
                    repeat
                        EntryCount += 1;
                        if Totals.Get(GL."G/L Account No.", Total) then
                            Totals.Set(GL."G/L Account No.", Total + GL.Amount)
                        else begin
                            Totals.Add(GL."G/L Account No.", GL.Amount);
                            Order.Add(GL."G/L Account No.");
                        end;
                    until GL.Next() = 0;
            until GLRegister.Next() = 0;
        foreach AccountNo in Order do
            Result += AccountNo + '=' + Format(Totals.Get(AccountNo), 0, 9) + ';';
    end;

    local procedure ResponseTotals(Response: JsonObject) Result: Text
    var
        Account: JsonToken;
    begin
        foreach Account in Response.GetArray('accounts') do
            Result += Account.AsObject().GetText('accountNo') + '=' + Format(Account.AsObject().GetDecimal('amount'), 0, 9) + ';';
    end;

    local procedure NewRequest(): JsonObject
    var
        Fixture: Codeunit "Proj. WIP Reverse Fixture ori";
    begin
        exit(Fixture.Seed(true));
    end;

    local procedure PostedRequest() Request: JsonObject
    begin
        Request := NewRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", Request), 'Success');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Post", Request), 'Success');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", Request), 'Success');
        Assert.IsTrue(CandidateCount(Request) > 1, 'Fixture distinguishes entry count from project count');
    end;

    local procedure Execute(Request: JsonObject): JsonObject
    begin
        exit(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Reverse", Request));
    end;

    local procedure ReadWIP(Request: JsonObject): JsonObject
    var
        ReadRequest: JsonObject;
    begin
        ReadRequest.Add('projectNo', Request.GetText('projectNo'));
        exit(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Get", ReadRequest));
    end;

    local procedure CandidateCount(Request: JsonObject): Integer
    var
        Entry: Record "Job WIP G/L Entry";
    begin
        Entry.SetRange("Job No.", Request.GetText('projectNo'));
        Entry.SetRange(Reverse, true);
        Entry.SetRange(Reversed, false);
        exit(Entry.Count());
    end;

    local procedure AssertUnchangedRefusal(Request: JsonObject; CodeText: Text) Response: JsonObject
    var
        GL: Record "G/L Entry";
        Before: JsonObject;
        GLCount: Integer;
    begin
        Before := ReadWIP(Request);
        GLCount := GL.Count();
        Response := Execute(Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual(CodeText, Response.GetText('code'), Format(Response));
        Assert.AreEqual(GLCount, GL.Count(), 'No general ledger entry is posted');
        Assert.AreEqual(Format(Before), Format(ReadWIP(Request)), 'WIP state is unchanged');
    end;

    local procedure AssertZeroBalance(AccountNo: Code[20])
    var
        GL: Record "G/L Entry";
    begin
        GL.SetRange("G/L Account No.", AccountNo);
        GL.CalcSums(Amount);
        Assert.AreEqual(0, GL.Amount, 'Owned WIP account returns to zero: ' + AccountNo);
    end;

    local procedure CalculationSnapshot(Request: JsonObject) Result: Text
    var
        Entry: Record "Job WIP Entry";
        Ref: RecordRef;
        Field: FieldRef;
        FieldIndex: Integer;
    begin
        Entry.SetRange("Job No.", Request.GetText('projectNo'));
        if Entry.FindSet() then
            repeat
                Ref.GetTable(Entry);
                for FieldIndex := 1 to Ref.FieldCount() do begin
                    Field := Ref.FieldIndex(FieldIndex);
                    if Field.Class = Field.Class::Normal then
                        Result += Format(Field.Value, 0, 9) + '|';
                end;
                Ref.Close();
            until Entry.Next() = 0;
    end;
}
