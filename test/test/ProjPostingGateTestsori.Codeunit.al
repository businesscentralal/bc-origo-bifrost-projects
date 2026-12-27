namespace Origo.Bifrost.Projects.Test;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.WIP;
using Microsoft.Finance.GeneralLedger.Ledger;
using System.TestLibraries.Utilities;
/// <summary>Explicit posting permission boundary independent of native business rights and licensing.</summary>
codeunit 97107 "Proj. Posting Gate Tests ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;
    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";
        SnapshotTok: Label '%1 %2 %3 %4 %5 %6', Locked = true, Comment = '%1..%5 = row counts of the project, WIP, WIP G/L, usage link and G/L tables, %6 = project content';

    [Test]
    procedure Scenario_AC01_ReadWithNativeWrite_Denied()
    var
        Job: Record Job;
        TempArgument: Record "Message Argument ori" temporary;
        Gate: Codeunit "Proj. Posting Gate ori";
        Impl: Codeunit "Proj. WIP Post Impl ori";
        Lower: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
    begin
        // Story #5 | Risk: native rights with Projects Read must not grant posting.
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Lower.AddPermissionSet('Proj Gate Test ori');
        Assert.IsTrue(Job.WritePermission(), 'Native write permission is present');
        Assert.IsFalse(Gate.HasPostingPermission(), 'Projects Read grants no posting token write');
        Assert.IsFalse(Impl.IsEnabled(), 'Posting must not be advertised');
        TempArgument.Insert(true);
        Impl.ExecuteBifrostTask(TempArgument);
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'Denied before licensing');
        Assert.IsTrue(Response.GetText('error').Contains('BIFROST Full ori'), 'Denial names the required role');
    end;

    [Test]
    procedure Scenario_AC01_FullWithNativeWrite_Allowed()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Token: Record "Proj. Posting ori";
        Gate: Codeunit "Proj. Posting Gate ori";
        Impl: Codeunit "Proj. WIP Post Impl ori";
        Lower: Codeunit "Library - Lower Permissions";
    begin
        // Story #5 | Risk: Projects Full grants gate; this is not shipping/licence acceptance.
        Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        Lower.AddPermissionSet('Proj Gate Test ori');
        TempArgument.Insert(true);
        Assert.IsTrue(Gate.HasPostingPermission(), 'Projects Full grants token write');
        Assert.IsTrue(Impl.IsEnabled(), 'Posting enabled with native rights and Projects Full');
        Assert.IsTrue(Gate.AssertCanPost(TempArgument), 'Gate allows caller');
        Assert.AreEqual(0, TempArgument.GetResponseContentLength(), 'Gate writes no response on success');
        Assert.AreEqual(0, Token.Count(), 'Permission token remains data-less');
    end;

    /// <summary>#310: a caller with BIFROST Full ori and no right to projects learns which table right is missing.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_310_AC01_NoNativeRight_NextStepNamesTable()
    var
        Request: JsonObject;
        UsageRequest: JsonObject;
        WIPGetRequest: JsonObject;
        LinkRequest: JsonObject;
        ProjectNo: Text;
    begin
        // Issue #310, AC01-AC03 | Time: fixed 2026-10-16 | Risk: None
        // [GIVEN] A project with calculated WIP, so that every request below is valid.
        Request := NewCalculatedRequest();
        ProjectNo := Request.GetText('projectNo');
        WIPGetRequest.Add('projectNo', ProjectNo);
        UsageRequest.Add('projectNo', ProjectNo);
        UsageRequest.Add('taskNo', 'X100');
        LinkRequest.Add('projectNo', ProjectNo);
        LinkRequest.Add('taskNo', 'X100');
        LinkRequest.Add('entryNo', 1);
        LinkRequest.Add('createPlanningLine', true);
        // [WHEN] Each type is sent without a right to projects. [THEN] The next step names the first missing table right.
        CheckNoNativeRight("Message Type ori"::"Projects.Usage.Get", UsageRequest, ProjectNo, Database::"Job Usage Link", false);
        CheckNoNativeRight("Message Type ori"::"Projects.Usage.Link", LinkRequest, ProjectNo, Database::"Job Usage Link", true);
        CheckNoNativeRight("Message Type ori"::"Projects.WIP.Get", WIPGetRequest, ProjectNo, Database::"Job WIP Entry", false);
        CheckNoNativeRight("Message Type ori"::"Projects.WIP.Calculate", Request, ProjectNo, Database::"Job WIP Entry", true);
        CheckNoNativeRight("Message Type ori"::"Projects.WIP.PreviewPost", Request, ProjectNo, Database::Job, false);
        Library.RemoveOwnedWIPDimensions();
    end;

    /// <summary>#310: Projects.WIP.Post refuses before it reads the project, with and without expectedCount.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_310_AC02_WIPPost_NoNativeRight_PermissionDenied()
    var
        Request: JsonObject;
        UnknownRequest: JsonObject;
        ProjectNo: Text;
    begin
        // Issue #310, AC02 and AC03 | Time: fixed 2026-10-16 | Risk: None
        Request := NewCalculatedRequest();
        ProjectNo := Request.GetText('projectNo');
        UnknownRequest := Request.Clone().AsObject();
        UnknownRequest.Replace('projectNo', 'X310UNKNOWN');
        CheckNoNativeRight("Message Type ori"::"Projects.WIP.Post", Request, ProjectNo, Database::"Job WIP G/L Entry", true);
        // An unknown project gets the same answer, so the caller does not learn whether it exists.
        CheckNoNativeRight("Message Type ori"::"Projects.WIP.Post", UnknownRequest, 'X310UNKNOWN', Database::"Job WIP G/L Entry", true);
        Request.Add('expectedCount', 1);
        CheckNoNativeRight("Message Type ori"::"Projects.WIP.Post", Request, ProjectNo, Database::"Job WIP G/L Entry", true);
        Library.RemoveOwnedWIPDimensions();
    end;

    /// <summary>#310: with every table right but without the posting set, the next step names that set.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_310_AC01_WIPPost_NoPostingSet_NextStepNamesSet()
    var
        Lower: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
        Response: JsonObject;
        Before: Text;
        LanguageId: Integer;
    begin
        // Issue #310, ruling answers 2 and 3 | Time: fixed 2026-10-16 | Risk: None
        Request := NewCalculatedRequest();
        foreach LanguageId in Library.RefusalLanguages() do begin
            Before := Snapshot(Request.GetText('projectNo'));
            Commit();
            Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
            Lower.AddPermissionSet('Proj Gate Test ori');
            Response := SendInLanguage(LanguageId, "Message Type ori"::"Projects.WIP.Post", Request);
            Lower.SetOutsideO365Scope();
            Assert.AreEqual('PermissionDenied', Response.GetText('code'), Format(Response));
            Assert.AreEqual(PostingNextStep(LanguageId), Response.GetText('nextStep'), Format(Response));
            Assert.AreEqual(Before, Snapshot(Request.GetText('projectNo')), 'A refused request must change nothing');
        end;
        Library.RemoveOwnedWIPDimensions();
    end;

    /// <summary>#310: the next steps the gates write, for read, write and posting rights.</summary>
    [Test]
    procedure Scenario_310_AC01_GateTexts_BothLanguages()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Gate: Codeunit "Projects Gate ori";
        PostingGate: Codeunit "Proj. Posting Gate ori";
        Lower: Codeunit "Library - Lower Permissions";
        PreviousLanguage: Integer;
        LanguageId: Integer;
    begin
        // Issue #310, ruling answers 1 and 3 | Time: no date dependency | Risk: None
        Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        EnableProjects();
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in Library.RefusalLanguages() do begin
            GlobalLanguage(LanguageId);
            NewArgument(TempArgument);
            Assert.IsFalse(Gate.AssertEnabled(TempArgument, Database::Job, false), 'No read right');
            Assert.AreEqual(TableNextStep(LanguageId, Database::Job, false), TempArgument.GetResponseJson().GetText('nextStep'), 'Read next step');
            NewArgument(TempArgument);
            Assert.IsFalse(Gate.AssertEnabled(TempArgument, Database::Job, true), 'No write right');
            Assert.AreEqual(TableNextStep(LanguageId, Database::Job, true), TempArgument.GetResponseJson().GetText('nextStep'), 'Write next step');
            NewArgument(TempArgument);
            Assert.IsFalse(PostingGate.AssertCanPost(TempArgument), 'No posting set');
            Assert.AreEqual(PostingNextStep(LanguageId), TempArgument.GetResponseJson().GetText('nextStep'), 'Posting next step');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>#310: Projects.WIP.Reverse without projectNo asks for the parameter, not for a filter.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_310_AC01_WIPReverse_NoProjectNo_NamesParameter()
    var
        Request: JsonObject;
        EmptyRequest: JsonObject;
        LanguageId: Integer;
    begin
        // Issue #310, ruling answer 4 | Time: fixed 2026-10-16 | Risk: None
        EnableProjects();
        Request.Add('postingDate', '2026-10-16');
        Request.Add('documentNo', 'X310');
        EmptyRequest := Request.Clone().AsObject();
        EmptyRequest.Add('projectNo', '');
        foreach LanguageId in Library.RefusalLanguages() do begin
            AssertMissingProjectNo(LanguageId, SendInLanguage(LanguageId, "Message Type ori"::"Projects.WIP.Reverse", Request));
            AssertMissingProjectNo(LanguageId, SendInLanguage(LanguageId, "Message Type ori"::"Projects.WIP.Reverse", EmptyRequest));
        end;
    end;

    /// <summary>#310: a caller with the right roles gets the same answers from Projects.WIP.Post as before.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_310_AC03_WIPPost_FullRights_SameAnswers()
    var
        Request: JsonObject;
        UnknownRequest: JsonObject;
        Response: JsonObject;
        Before: Text;
    begin
        // Issue #310, AC03 | Time: fixed 2026-10-16 | Risk: None
        Request := NewCalculatedRequest();
        UnknownRequest := Request.Clone().AsObject();
        UnknownRequest.Replace('projectNo', 'X310UNKNOWN');
        UnknownRequest.Add('expectedCount', 1);
        Before := Snapshot(Request.GetText('projectNo'));
        Response := Library.DispatchPublic("Message Type ori"::"Projects.WIP.Post", UnknownRequest);
        Assert.AreEqual('RecordNotFound', Response.GetText('code'), Format(Response));
        Assert.AreEqual(Before, Snapshot(Request.GetText('projectNo')), 'An unknown project changes nothing');
        Request.Add('expectedCount', 1);
        Response := Library.DispatchPublic("Message Type ori"::"Projects.WIP.Post", Request);
        Library.AssertStatus(Response, 'Success');
        Library.RemoveOwnedWIPDimensions();
    end;

    /// <summary>The fixture sets its own task dimensions, so the native question about updating lines is declined.</summary>
    [ConfirmHandler]
    procedure DeclineDimensionUpdate(Question: Text[1024]; var Reply: Boolean)
    begin
        Assert.IsTrue(
            Question.Contains('You have changed a dimension.') or Question.Contains('Vídd hefur verið breytt') or
            Question.Contains('Allowed Values Filter') or Question.Contains('Sía fyrir leyfileg gildi'),
            'Unexpected native confirmation: ' + Question);
        Reply := false;
    end;

    local procedure NewCalculatedRequest() Request: JsonObject
    begin
        Library.Initialize();
        EnableProjects();
        Request := Library.NewEconomicWIPRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", Request), 'Success');
    end;

    local procedure EnableProjects()
    var
        Setup: Record "Projects Setup ori";
    begin
        Setup.InsertIfNotExists();
        Setup.Get();
        Setup.Enabled := true;
        // Every domain is on, so that the domain gate cannot hide a permission refusal.
        Setup.SetAllDomains(true);
        Setup.Modify(true);
    end;

    local procedure NewArgument(var TempArgument: Record "Message Argument ori" temporary)
    begin
        TempArgument.Reset();
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Insert(true);
    end;

    local procedure CheckNoNativeRight(MessageType: Enum "Message Type ori"; Request: JsonObject; ProjectNo: Text; TableNo: Integer; NeedWrite: Boolean)
    var
        Lower: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
        Before: Text;
        LanguageId: Integer;
    begin
        foreach LanguageId in Library.RefusalLanguages() do begin
            Before := Snapshot(ProjectNo);
            Commit();
            Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
            Response := SendInLanguage(LanguageId, MessageType, Request);
            Lower.SetOutsideO365Scope();
            Assert.AreEqual('PermissionDenied', Response.GetText('code'), Format(Response));
            if LanguageId = 1039 then
                Assert.AreEqual('Heimild hafnað fyrir þessa verkefnaskilaboðategund.', Response.GetText('error'), Format(Response))
            else
                Assert.AreEqual('Permission denied for this Projects message type.', Response.GetText('error'), Format(Response));
            Assert.AreEqual(TableNextStep(LanguageId, TableNo, NeedWrite), Response.GetText('nextStep'), Format(Response));
            Assert.IsFalse(Format(Response).Contains(ProjectNo), 'The refusal must not show the project: ' + Format(Response));
            Assert.AreEqual(Before, Snapshot(ProjectNo), 'A refused request must change nothing');
        end;
    end;

    local procedure SendInLanguage(LanguageId: Integer; MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Response := Library.DispatchPublic(MessageType, Request);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertMissingProjectNo(LanguageId: Integer; Response: JsonObject)
    begin
        Assert.AreEqual('MissingParameter', Response.GetText('code'), Format(Response));
        Assert.AreEqual('projectNo', Response.GetText('parameter'), Format(Response));
        if LanguageId = 1039 then
            Assert.AreEqual('Sendu viðfangið sem nefnt er í synjuninni.', Response.GetText('nextStep'), Format(Response))
        else
            Assert.AreEqual('Send the parameter named in the refusal.', Response.GetText('nextStep'), Format(Response));
    end;

    local procedure TableNextStep(LanguageId: Integer; TableNo: Integer; NeedWrite: Boolean) Expected: Text
    var
        Target: RecordRef;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Target.Open(TableNo);
        case true of
            (LanguageId = 1039) and NeedWrite:
                Expected := 'Biddu kerfisstjóra um skrifheimild fyrir töflu ' + Format(TableNo) + ' „' + Target.Caption() + '“.';
            LanguageId = 1039:
                Expected := 'Biddu kerfisstjóra um lesheimild fyrir töflu ' + Format(TableNo) + ' „' + Target.Caption() + '“.';
            NeedWrite:
                Expected := 'Ask an administrator for write permission to table ' + Format(TableNo) + ' "' + Target.Caption() + '".';
            else
                Expected := 'Ask an administrator for read permission to table ' + Format(TableNo) + ' "' + Target.Caption() + '".';
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure PostingNextStep(LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit('Biddu kerfisstjóra um heimildasamstæðuna BIFROST Full ori.');
        exit('Ask an administrator for the BIFROST Full ori permission set.');
    end;

    local procedure Snapshot(ProjectNo: Text): Text
    var
        Project: Record Job;
        WIPEntry: Record "Job WIP Entry";
        WIPGLEntry: Record "Job WIP G/L Entry";
        UsageLink: Record "Job Usage Link";
        GLEntry: Record "G/L Entry";
        ProjectText: Text;
    begin
        if Project.Get(CopyStr(ProjectNo, 1, MaxStrLen(Project."No."))) then
            ProjectText := Format(Project);
        exit(StrSubstNo(SnapshotTok, Project.Count(), WIPEntry.Count(), WIPGLEntry.Count(), UsageLink.Count(), GLEntry.Count(), ProjectText));
    end;
}
