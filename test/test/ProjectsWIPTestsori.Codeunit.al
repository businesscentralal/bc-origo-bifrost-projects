namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Setup;
using Microsoft.Sales.Customer;
using System.TestLibraries.Utilities;
using Microsoft.Projects.Project.WIP;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Finance.Dimension;

/// <summary>Issue #5 read/calculation component tests; nonzero WIP calculation and posting acceptance remain pending.</summary>
codeunit 97106 "Projects WIP Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";
        FixtureDimensionCode: Code[20];
        FixtureDimensionValueCode: Code[20];

    [Test]
    procedure Scenario_AC01_GetOwnEntries_FiltersOtherProject()
    var
        WIPEntry: Record "Job WIP Entry";
        GLEntry: Record "Job WIP G/L Entry";
        Request: JsonObject;
        OtherRequest: JsonObject;
        ReadRequest: JsonObject;
        Response: JsonObject;
        Entries: JsonArray;
    begin
        Initialize();
        // Story #5, AC01 | Time: fixed2026-10-16 fixture dates | Risk: synthetic owned read fixtures, not a calculation/posting or licensing pass
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        OtherRequest := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", OtherRequest), 'Success');
        SeedEntries(CopyStr(Request.GetText('projectNo'), 1, 20), 17);
        SeedEntries(CopyStr(OtherRequest.GetText('projectNo'), 1, 20), 99);
        ReadRequest.Add('projectNo', Request.GetText('projectNo'));
        Response := Library.ExecuteNative("Message Type ori"::"Projects.WIP.Get", ReadRequest);
        Library.AssertStatus(Response, 'Success');
        Entries := Response.GetArray('entries');
        Assert.AreEqual(1, Entries.Count(), 'WIP query must not read the other owned project');
        Assert.AreEqual(17, Entries.GetObject(0).GetDecimal('amount'), 'WIP amount must match the owned fixture');
        Entries := Response.GetArray('glEntries');
        Assert.AreEqual(1, Entries.Count(), 'Posted WIP query must not read the other project');
        Assert.AreEqual(17, Entries.GetObject(0).GetDecimal('amount'), 'Posted WIP amount must match');
        WIPEntry.SetRange("Job No.", Request.GetText('projectNo'));
        GLEntry.SetRange("Job No.", Request.GetText('projectNo'));
        Assert.AreEqual(1, WIPEntry.Count(), 'Get must not consume WIP entries');
        Assert.AreEqual(1, GLEntry.Count(), 'Get must not change posted WIP entries');
        CleanupOwnedJobDimensionFixture();
    end;

    [Test]
    procedure Scenario_AC01_EmptyProjectCalculation_UpdatesNativeDate()
    var
        Project: Record Job;
        Method: Record "Job WIP Method";
        Request: JsonObject;
        CalculateRequest: JsonObject;
        Response: JsonObject;
        MethodCode: Code[20];
    begin
        Initialize();
        // Story #5, AC01 | Time: explicit2026-10-16 posting date | Risk: empty project only; nonzero economic WIP remains unverified
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        MethodCode := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(MethodCode));
        Method.Init();
        Method.Code := MethodCode;
        Method.Description := 'X Projects WIP calculation';
        Method.Valid := true;
        Method.Insert(true);
        Project.Get(Request.GetText('projectNo'));
        Project.Validate("WIP Method", Method.Code);
        Project.Modify(true);
        CalculateRequest.Add('projectNo', Request.GetText('projectNo'));
        CalculateRequest.Add('postingDate', '2026-10-16');
        CalculateRequest.Add('documentNo', 'XCALC');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", CalculateRequest);
        Library.AssertStatus(Response, 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(20261016D, Project."WIP Posting Date", 'Native calculation must use the explicit date');
        Assert.AreEqual(0, Response.GetArray('entries').Count(), 'Empty-project baseline must report zero calculated entries honestly');
        CleanupOwnedJobDimensionFixture();
    end;

    [Test]
    procedure Scenario_AC01_MissingCalculationOptions_CollectBoth()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Initialize();
        // Story #5, AC01 | Time: no date dependency | Risk: None
        Request.Add('projectNo', 'XNOTFOUND');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", Request);
        Assert.AreEqual('MultipleErrors', Response.GetText('code'), 'Date and document number are both required before native writes');
        Assert.AreEqual(2, Response.GetArray('errors').Count(), 'Both missing options must be identified');
        CleanupOwnedJobDimensionFixture();
    end;

    [Test]
    procedure Scenario_AC01_MissingWIPMethod_RefusesWithPrecondition()
    var
        Project: Record Job;
        Request: JsonObject;
        CalculateRequest: JsonObject;
        Response: JsonObject;
    begin
        Initialize();
        // Story #5, AC01 | Time: explicit2026-10-16 date | Risk: no native WIP method bypass
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Project.Validate("WIP Method", '');
        Project.Modify(true);
        CalculateRequest.Add('projectNo', Request.GetText('projectNo'));
        CalculateRequest.Add('postingDate', '2026-10-16');
        CalculateRequest.Add('documentNo', 'XCALC');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", CalculateRequest);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('PreconditionFailed', Response.GetText('code'), 'Missing WIP method is refused before calculating');
        Assert.AreEqual('projectNo', Response.GetText('parameter'), 'Names the project parameter');
        Assert.AreEqual(Library.LocalizedText('Set the WIP Method on the project (Projects.WIPMethod.Get lists them) and retry.', 'Settu WIP-aðferð á verkefnið (Projects.WIPMethod.Get listar þær) og reyndu aftur.'), Response.GetText('nextStep'), 'Next step names the WIP method');
        CleanupOwnedJobDimensionFixture();
    end;

    [Test]
    [HandlerFunctions('DeclineGlobalDimensionFilterUpdate')]
    procedure Scenario_AC01_NonzeroUsage_CalculatesEconomicWIP()
    var
        Request: JsonObject;
        Response: JsonObject;
        Entries: JsonArray;
        Entry: JsonToken;
        Nonzero: Boolean;
    begin
        Initialize();
        // Story #5, AC01 | Time: explicit 2026-10-16 | Risk: isolated native component, no licensing proof.
        Request := Library.NewEconomicWIPRequest();
        Response := Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", Request);
        Library.AssertStatus(Response, 'Success');
        Entries := Response.GetArray('entries');
        Assert.IsTrue(Entries.Count() > 0, 'Native engine must calculate economic WIP');
        foreach Entry in Entries do
            Nonzero := Nonzero or (Entry.AsObject().GetDecimal('amount') <> 0);
        Assert.IsTrue(Nonzero, 'At least one calculated WIP amount must be nonzero');
        CleanupOwnedJobDimensionFixture();
        Library.RemoveOwnedWIPDimensions();
    end;

    [Test]
    [HandlerFunctions('DeclineGlobalDimensionFilterUpdate')]
    procedure Scenario_AC01_CalculatedWIP_PostsNativeGLEntries()
    var
        GLEntry: Record "G/L Entry";
        Request: JsonObject;
        Response: JsonObject;
        Entries: JsonArray;
    begin
        Initialize();
        // Story #5, AC01 | Time: explicit 2026-10-16 | Risk: writes only owned ephemeral native company; not a shipping MCP pass.
        Request := Library.NewEconomicWIPRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", Request), 'Success');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.WIP.Post", Request);
        Library.AssertStatus(Response, 'Success');
        Entries := Response.GetArray('glEntries');
        Assert.IsTrue(Entries.Count() > 0, 'Posting produces WIP G/L entries');
        Assert.IsTrue(Entries.GetObject(0).GetInteger('glEntryNo') > 0, 'WIP references a real G/L entry');
        GLEntry.SetRange("Document No.", Request.GetText('documentNo'));
        Assert.IsTrue(GLEntry.Count() > 0, 'Native posting must create real financial entries');
        CleanupOwnedJobDimensionFixture();
        Library.RemoveOwnedWIPDimensions();
    end;

    [Test]
    [HandlerFunctions('DeclineGlobalDimensionFilterUpdate')]
    procedure Scenario_AC01_MissingDimensions_RefusesNativePosting()
    var
        WIPEntry: Record "Job WIP Entry";
        GLEntry: Record "G/L Entry";
        Request: JsonObject;
        Response: JsonObject;
        ExpectedError: Text;
    begin
        Initialize();
        // Story #5, AC01 | Time: explicit 2026-10-16 | Risk: mandatory dimensions must remain enforced, no weakened native gate.
        Request := Library.NewEconomicWIPRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", Request), 'Success');
        WIPEntry.SetRange("Job No.", Request.GetText('projectNo'));
        WIPEntry.ModifyAll("Dimension Set ID", 0, true);
        ExpectedError := NativeMissingDimensionError(CopyStr(Request.GetText('projectNo'), 1, 20));
        Assert.AreNotEqual('', ExpectedError, 'Business Central must give a text for the missing mandatory dimension');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.WIP.Post", Request);
        Assert.AreEqual('BusinessCentralError', Response.GetText('code'), 'Native mandatory-dimension posting refusal');
        Assert.IsTrue(Response.GetText('error').Contains(ExpectedError), 'Native dimension error must be surfaced. Expected: ' + ExpectedError + ' Actual: ' + Response.GetText('error'));
        GLEntry.SetRange("Document No.", Request.GetText('documentNo'));
        Assert.AreEqual(0, GLEntry.Count(), 'Rejected posting must not create financial entries');
        CleanupOwnedJobDimensionFixture();
        Library.RemoveOwnedWIPDimensions();
    end;

    [ConfirmHandler]
    procedure DeclineGlobalDimensionFilterUpdate(Question: Text[1024]; var Reply: Boolean)
    begin
        if Question.Contains('Allowed Values Filter') or Question.Contains('Sía fyrir leyfileg gildi') then
            Assert.IsTrue(Question.Contains('dimension value X') or Question.Contains('víddargildin X'), 'Only the unique owned dimension value is involved: ' + Question)
        else begin
            Assert.IsTrue(Question.Contains('You have changed a dimension.') or Question.Contains('Vídd hefur verið breytt'), 'Unexpected native confirmation: ' + Question);
            Assert.IsTrue(Question.Contains('Do you want to update the lines?') or Question.Contains('uppfæra línurnar'), 'Unexpected native confirmation: ' + Question);
        end;
        // The fixture explicitly sets its own task dimensions; never broaden global filters or update unrelated lines.
        Reply := false;
    end;

    [Test]
    procedure Scenario_280_AC01_AC02_WIPGetAndCalculate_UnknownProject_RefusedWithoutWrites()
    var
        Request: JsonObject;
    begin
        // Issue #280, AC01/AC02/AC03 | Time: fixed 2026-10-16 | Risk: a wrong number looks like a posting problem
        Request.Add('projectNo', 'x280unknown');
        Library.AssertUnknownRecord("Message Type ori"::"Projects.WIP.Get", Request, 'projectNo', 'x280unknown');
        Request.Add('postingDate', '2026-10-16');
        Request.Add('documentNo', 'X280');
        Library.AssertUnknownRecord("Message Type ori"::"Projects.WIP.Calculate", Request, 'projectNo', 'x280unknown');
    end;

    [Test]
    procedure Scenario_272_AC03_WIP_UnknownProject_MatchesHelp()
    var
        Request: JsonObject;
    begin
        // Issue #272, AC01/AC03 | Time: fixed 2026-10-16 | Risk: two codes for the same mistake (#280)
        Request.Add('projectNo', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.WIP.Get", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        Request.Add('postingDate', '2026-10-16');
        Request.Add('documentNo', 'X272');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.WIP.Calculate", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.WIP.PreviewPost", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        // Post asks for the count first; one project is always count 1.
        Request.Add('expectedCount', 1);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.WIP.Post", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
    end;

    [Test]
    procedure Scenario_272_AC02_PreviewPost_NoCalculatedWIP_MatchesHelp()
    var
        Request: JsonObject;
    begin
        // Issue #272, AC02 | Time: fixed 2026-10-16 | Risk: None
        Request := NewPreviewRequest();
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.WIP.PreviewPost", Request, "Bifrost Error Code ori"::PreconditionFailed, 'Projects.WIP.Calculate');
    end;

    [Test]
    procedure Scenario_272_AC02_PreviewPost_NothingToReverse_MatchesHelp()
    var
        Request: JsonObject;
    begin
        // Issue #272, AC02 | Time: fixed 2026-10-16 | Risk: None
        Request := NewPreviewRequest();
        Request.Add('reverseOnly', true);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.WIP.PreviewPost", Request, "Bifrost Error Code ori"::PreconditionFailed, 'Projects.WIP.Get');
    end;

    [Test]
    procedure Scenario_272_AC02_PreviewPost_CompletedWIP_MatchesHelp()
    var
        GLEntry: Record "Job WIP G/L Entry";
        Request: JsonObject;
        EntryNo: Integer;
    begin
        // Issue #272, AC02 | Time: fixed 2026-10-16 | Risk: one owned completed WIP row, removed again
        Request := NewPreviewRequest();
        Request.Add('reverseOnly', true);
        if GLEntry.FindLast() then
            EntryNo := GLEntry."Entry No.";
        GLEntry.Init();
        GLEntry."Entry No." := EntryNo + 1;
        GLEntry."Job No." := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(GLEntry."Job No."));
        // Reverse is set, so the row is eligible and only the completed state can refuse it.
        GLEntry.Reverse := true;
        GLEntry."Job Complete" := true;
        GLEntry.Insert(false);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.WIP.PreviewPost", Request, "Bifrost Error Code ori"::PreconditionFailed, 'Projects.WIP.Get');
        GLEntry.Get(EntryNo + 1);
        Assert.IsFalse(GLEntry.Reversed, 'The refused preview leaves the row alone');
        GLEntry.Delete(false);
    end;

    [Test]
    procedure Scenario_272_AC02_PreviewPostNotes_NameBothRecoverySteps()
    var
        Contract: Interface "Msg Contract ori";
        Notes: Text;
    begin
        // Issue #272, AC02 | Time: none | Risk: notes and errors chapter disagree
        Contract := "Message Type ori"::"Projects.WIP.PreviewPost";
        Contract.GetNotes(Notes);
        Assert.IsTrue(Notes.Contains('nextStep Projects.WIP.Calculate'), 'Missing calculated WIP: ' + Notes);
        Assert.IsTrue(Notes.Contains('nextStep Projects.WIP.Get'), 'Reversal refusals: ' + Notes);
        Assert.IsTrue(Notes.Contains('reverseOnly true'), 'Reversal condition: ' + Notes);
    end;

    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_272_AC03_PreviewPost_NoNativePermission_MatchesHelp()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "Proj. WIP Preview Impl ori";
        Lower: Codeunit "Library - Lower Permissions";
        Words: List of [Text];
    begin
        // Issue #272, AC03 | Time: none | Risk: the restricted caller must still read a truthful errors chapter
        Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        TempArgument.Insert(true);
        Impl.ExecuteBifrostTask(TempArgument);
        Assert.AreEqual('PermissionDenied', TempArgument.GetResponseJson().GetText('code'), 'No native grants in the product role');
        Assert.AreEqual(1, Library.ErrorHelpWords(Library.ErrorHelp(1033, "Message Type ori"::"Projects.WIP.PreviewPost"), "Bifrost Error Code ori"::PermissionDenied, Words), 'The help lists PermissionDenied');
    end;

    [Test]
    [HandlerFunctions('DeclineGlobalDimensionFilterUpdate')]
    procedure Scenario_279_PreviewPost_WithoutRight_Refused()
    var
        Request: JsonObject;
        Texts: List of [Text];
        SeededNumbers: List of [Text];
    begin
        // #279: a valid project with calculated WIP, previewed by a caller who holds BIFROST Full ori only.
        Initialize();
        Library.EnableAllDomains();
        Request := Library.NewEconomicWIPRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", Request), 'Success');
        Texts.Add('Permission denied for this Projects message type.');
        Texts.Add('Heimild hafnað fyrir þessa verkefnaskilaboðategund.');
        // The next step is empty today; #310 changes it and asserts the new text.
        Texts.Add('');
        Texts.Add('');
        SeededNumbers.Add(Request.GetText('projectNo'));
        CheckMissingRight("Message Type ori"::"Projects.WIP.PreviewPost", Request, Texts, SeededNumbers);
        Library.RemoveOwnedWIPDimensions();
    end;

    local procedure NewPreviewRequest() Request: JsonObject
    var
        ProjectRequest: JsonObject;
    begin
        ProjectRequest := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", ProjectRequest), 'Success');
        Request.Add('projectNo', ProjectRequest.GetText('projectNo'));
        Request.Add('postingDate', '2026-10-16');
        Request.Add('documentNo', 'X272');
    end;

    local procedure NativeMissingDimensionError(ProjectNo: Code[20]): Text
    var
        DimensionManagement: Codeunit DimensionManagement;
        TableIDs: array[10] of Integer;
        Numbers: array[10] of Code[20];
    begin
        // Issue #286: the text comes from Business Central in the session language, never from a fixed text.
        TableIDs[1] := Database::Job;
        Numbers[1] := ProjectNo;
        Assert.IsFalse(DimensionManagement.CheckDimValuePosting(TableIDs, Numbers, 0), 'The project must require a dimension that dimension set 0 lacks');
        exit(DimensionManagement.GetDimValuePostingErr());
    end;

    local procedure SeedEntries(ProjectNo: Code[20]; Amount: Decimal)
    var
        WIPEntry: Record "Job WIP Entry";
        GLEntry: Record "Job WIP G/L Entry";
        WIPNo: Integer;
        GLNo: Integer;
    begin
        if WIPEntry.FindLast() then
            WIPNo := WIPEntry."Entry No.";
        WIPEntry.Init();
        WIPEntry."Entry No." := WIPNo + 1;
        WIPEntry."Job No." := ProjectNo;
        WIPEntry."Document No." := 'XREAD';
        WIPEntry."WIP Posting Date" := 20261016D;
        WIPEntry."WIP Entry Amount" := Amount;
        WIPEntry.Insert(true);
        if GLEntry.FindLast() then
            GLNo := GLEntry."Entry No.";
        GLEntry.Init();
        GLEntry."Entry No." := GLNo + 1;
        GLEntry."Job No." := ProjectNo;
        GLEntry."Document No." := 'XREAD';
        GLEntry."Posting Date" := 20261016D;
        GLEntry."WIP Entry Amount" := Amount;
        GLEntry.Insert(true);
    end;

    local procedure Initialize()
    var
        Dimension: Record Dimension;
        DimensionValue: Record "Dimension Value";
        DefaultDimension: Record "Default Dimension";
    begin
        Library.Initialize();
        // Keep this code outside the library XWIP* sweep. Library.Initialize deletes those rows
        // and NewProjectRequest calls it after this fixture is created.
        FixtureDimensionCode := 'P29MAND';
        FixtureDimensionValueCode := 'P29VALUE';

        if not Dimension.Get(FixtureDimensionCode) then begin
            Dimension.Init();
            Dimension.Validate(Code, FixtureDimensionCode);
            Dimension.Validate(Name, 'X owned WIP mandatory fixture');
            Dimension.Insert(true);
        end;

        if not DimensionValue.Get(FixtureDimensionCode, FixtureDimensionValueCode) then begin
            DimensionValue.Init();
            DimensionValue.Validate("Dimension Code", FixtureDimensionCode);
            DimensionValue.Validate(Code, FixtureDimensionValueCode);
            DimensionValue.Validate(Name, 'X owned WIP mandatory value');
            DimensionValue.Insert(true);
        end;

        DefaultDimension.Init();
        DefaultDimension.Validate("Table ID", Database::Job);
        DefaultDimension.Validate("No.", '');
        DefaultDimension.Validate("Dimension Code", FixtureDimensionCode);
        DefaultDimension.Validate("Dimension Value Code", FixtureDimensionValueCode);
        DefaultDimension.Validate("Value Posting", DefaultDimension."Value Posting"::"Code Mandatory");
        DefaultDimension.Insert(true);
    end;

    local procedure CleanupOwnedJobDimensionFixture()
    var
        DefaultDimension: Record "Default Dimension";
    begin
        if FixtureDimensionCode = '' then
            exit;
        if DefaultDimension.Get(Database::Job, '', FixtureDimensionCode) then
            DefaultDimension.Delete(true);
        // Posted test entries may retain dimension-set references; keep the test-owned supporting value reusable.
        FixtureDimensionCode := '';
        FixtureDimensionValueCode := '';
    end;

    [Test]
    procedure Scenario_283_AC3_WIPRefusalsAreInHelp()
    var
        Request: JsonObject;
    begin
        // [SCENARIO] #283: the refusals of WIP.Calculate, Post and PreviewPost are in their help, in 1033 and 1039.
        // No Initialize(): a refusal needs no dimension fixture, and none must be left behind.
        Library.Initialize();
        Request := NewPreviewRequest();
        Request.Add('expectedCount', 1);
        Library.AssertCallInHelp("Message Type ori"::"Projects.WIP.Post", Request, 'PreconditionFailed');
        Request.Remove('expectedCount');
        Request.Add('x283', true);
        Library.AssertCallInHelp("Message Type ori"::"Projects.WIP.Post", Request, 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.WIP.Calculate", Request, 'UnknownParameter');
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.WIP.Post");
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.WIP.Calculate");
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.WIP.PreviewPost");
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.WIP.Get");
        Assert.IsTrue(Library.HelpListsCode("Message Type ori"::"Projects.WIP.Get", 'UnknownParameter'), 'WIP.Get lists the strict refusal.');
        Assert.IsTrue(Library.HelpListsCode("Message Type ori"::"Projects.WIP.PreviewPost", 'UnknownParameter'), 'PreviewPost lists the strict refusal.');
    end;

    [Test]
    [HandlerFunctions('DeclineGlobalDimensionFilterUpdate')]
    procedure Scenario_283_AC3_WIPCalculateAndPostFieldsAreInHelp()
    var
        DefaultDimension: Record "Default Dimension";
        Request: JsonObject;
        PostRequest: JsonObject;
    begin
        // [SCENARIO] #283: the success fields of WIP.Calculate and Post are in their help.
        // A run that stopped half way, with test isolation off, can leave the fixture row behind.
        if DefaultDimension.Get(Database::Job, '', 'P29MAND') then
            DefaultDimension.Delete(false);
        Initialize();
        Library.RemoveOwnedWIPDimensions();
        Request := Library.NewEconomicWIPRequest();
        Library.AssertAnswerInHelp("Message Type ori"::"Projects.WIP.Calculate", Library.DispatchInLanguage(1033, "Message Type ori"::"Projects.WIP.Calculate", Request.Clone().AsObject()), '');
        PostRequest := Request.Clone().AsObject();
        Library.AssertCallInHelp("Message Type ori"::"Projects.WIP.Post", PostRequest, 'ConfirmationRequired');
        PostRequest.Add('expectedCount', 2);
        Library.AssertCallInHelp("Message Type ori"::"Projects.WIP.Post", PostRequest, 'ConfirmationMismatch');
        PostRequest.Replace('expectedCount', 1);
        Library.AssertAnswerInHelp("Message Type ori"::"Projects.WIP.Post", Library.DispatchInLanguage(1039, "Message Type ori"::"Projects.WIP.Post", PostRequest), '');
        CleanupOwnedJobDimensionFixture();
        Library.RemoveOwnedWIPDimensions();
    end;

    /// <summary>
    /// Sends the request in 1033 and 1039 as a caller who holds BIFROST Full ori only, then once with full rights,
    /// which must succeed, so that only the right was missing (#279).
    /// </summary>
    local procedure CheckMissingRight(MessageType: Enum "Message Type ori"; Request: JsonObject; Texts: List of [Text]; SeededNumbers: List of [Text])
    var
        Lower: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
        Before: Text;
        Index: Integer;
    begin
        for Index := 1 to Library.RefusalLanguages().Count() do begin
            Before := Library.RightsSnapshot();
            Commit();
            Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
            Response := Library.SendPublicInLanguage(Library.RefusalLanguages().Get(Index), MessageType, Request);
            Lower.SetOutsideO365Scope();
            Library.AssertRightRefusal(Response, Index, Texts, SeededNumbers, Before);
        end;
        Library.AssertStatus(Library.SendPublic(MessageType, Request), 'Success');
    end;

    /// <summary>Issue #344 AC1, AC2 and AC4: the WIP examples run in their natural order and match the answers.</summary>
    [Test]
    [HandlerFunctions('DeclineGlobalDimensionFilterUpdate')]
    procedure Issue344_AC2_WIPExamplesRun()
    var
        DefaultDimension: Record "Default Dimension";
        ProjectNo: Text;
        LanguageId: Integer;
    begin
        foreach LanguageId in Library.SupportedLanguages() do begin
            // [GIVEN] Other records hold the numbers in the examples.
            Library.OccupyExampleNumbers();
            // [GIVEN] A project with posted usage and a WIP method.
            if DefaultDimension.Get(Database::Job, '', 'P29MAND') then
                DefaultDimension.Delete(false);
            Initialize();
            Library.RemoveOwnedWIPDimensions();
            ProjectNo := Library.NewEconomicWIPRequest().GetText('projectNo');
            // [WHEN] The examples are sent with its number. [THEN] They succeed with the answers the help shows.
            RunWIPExample(LanguageId, "Message Type ori"::"Projects.WIP.Calculate", ProjectNo);
            RunWIPExample(LanguageId, "Message Type ori"::"Projects.WIP.Get", ProjectNo);
            RunWIPExample(LanguageId, "Message Type ori"::"Projects.WIP.PreviewPost", ProjectNo);
            RunWIPExample(LanguageId, "Message Type ori"::"Projects.WIP.Post", ProjectNo);
            CleanupOwnedJobDimensionFixture();
            Library.RemoveOwnedWIPDimensions();
        end;
    end;

    local procedure RunWIPExample(LanguageId: Integer; MessageType: Enum "Message Type ori"; ProjectNo: Text)
    var
        Data: JsonObject;
    begin
        Data := Library.ExampleData(MessageType);
        Data.Replace('projectNo', ProjectNo);
        Library.AssertExampleRuns(LanguageId, MessageType, Data);
    end;
}
