namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Globalization;
using System.TestLibraries.Utilities;

/// <summary>Acceptance tests for caller isolation, read-only projection, filters and refusals.</summary>
codeunit 97149 "TS Pending Approval Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Library: Codeunit "Projects Test Library ori";
        Assert: Codeunit "Library Assert";
        IsInitialized: Boolean;

    /// <summary>Issue #204 AC2: an unlicensed direct call refuses before reading data, in English.</summary>
    [Test]
    procedure Issue204_AC02_DirectUnlicensed1033()
    begin
        // Story #204, AC2 | Time: fixed fixtures; Today/WorkDate ignored | Risk: None
        AssertUnlicensedRefusal(1033, 'This operation requires a valid license.');
    end;

    /// <summary>Issue #204 AC2: the same refusal uses Foundation's Icelandic licence error.</summary>
    [Test]
    procedure Issue204_AC02_DirectUnlicensed1039()
    begin
        // Story #204, AC2 | Time: fixed fixtures; Today/WorkDate ignored | Risk: None
        AssertUnlicensedRefusal(1039, 'Þessi aðgerð krefst gilds leyfis.');
    end;

    /// <summary>Verifies Scenario AC01 SubmittedForCaller ReturnsDailyHoursOnly.</summary>
    [Test]
    procedure Scenario_AC01_SubmittedForCaller_ReturnsDailyHoursOnly()
    var
        Request: JsonObject;
        Response: JsonObject;
        Lines: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
    begin
        // [GIVEN] Our submitted project/absence lines plus open and foreign lines.
        Initialize();
        Request.Add('resourceNo', 'TS62-REGINN');
        // [WHEN] The authenticated manager queries pending lines.
        Response := Execute(Request);
        Lines := Response.GetArray('lines');
        // [THEN] Only the two submitted lines, with daily and contextual fields, are returned.
        Assert.AreEqual(2, Lines.Count(), 'Caller sees exactly two submitted lines.');
        Lines.Get(0, Token);
        Row := Token.AsObject();
        Assert.AreEqual('TS62-A', Row.GetText('timeSheetNo'), 'Owned sheet.');
        Assert.AreEqual('TS62-PROJECT', Row.GetText('projectNo'), 'Project preserved.');
        Assert.AreEqual('TS62-TASK', Row.GetText('taskNo'), 'Task preserved.');
        Assert.AreEqual(7, Row.GetDecimal('totalHours'), '3 + 4 hours.');
        Assert.AreEqual(2, Row.GetArray('days').Count(), 'Both daily details.');
        Assert.IsFalse(Response.GetBoolean('hasMore'), 'All matching lines returned.');
        Lines.Get(1, Token);
        Assert.AreEqual('TS62', Token.AsObject().GetText('causeOfAbsenceCode'), 'Absence context.');
        AssertUnchanged();
    end;

    /// <summary>Verifies Scenario AC01 DateAndTypeFilters RestrictHours.</summary>
    [Test]
    procedure Scenario_AC01_DateAndTypeFilters_RestrictHours()
    var
        Request: JsonObject;
        Lines: JsonArray;
        Token: JsonToken;
    begin
        Initialize();
        Request.Add('resourceNo', 'TS62-REGINN');
        Request.Add('from', '2026-11-03');
        Request.Add('to', '2026-11-03');
        Request.Add('type', 'Job');
        Lines := Execute(Request).GetArray('lines');
        Assert.AreEqual(1, Lines.Count(), 'Only project line.');
        Lines.Get(0, Token);
        Assert.AreEqual(4, Token.AsObject().GetDecimal('totalHours'), 'Only the selected day.');
        Assert.AreEqual(1, Token.AsObject().GetArray('days').Count(), 'One day.');
        AssertUnchanged();
    end;

    /// <summary>Verifies Scenario AC01 Paging PreservesStableOrder.</summary>
    [Test]
    procedure Scenario_AC01_Paging_PreservesStableOrder()
    var
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        Initialize();
        Request.Add('resourceNo', 'TS62-REGINN');
        Request.Add('take', 1);
        Response := Execute(Request);
        Assert.IsTrue(Response.GetBoolean('hasMore'), 'Second submitted line exists.');
        Response.GetArray('lines').Get(0, Token);
        Assert.AreEqual(10000, Token.AsObject().GetInteger('lineNo'), 'First line.');
        Request.Add('skip', 1);
        Response := Execute(Request);
        Response.GetArray('lines').Get(0, Token);
        Assert.AreEqual(30000, Token.AsObject().GetInteger('lineNo'), 'Next submitted line; open line omitted.');
        Assert.IsFalse(Response.GetBoolean('hasMore'), 'Last page.');
    end;

    /// <summary>Verifies Scenario AC01 ResourceSystemId ResolvesSameResource.</summary>
    [Test]
    procedure Scenario_AC01_ResourceSystemId_ResolvesSameResource()
    var
        Resource: Record Resource;
        Request: JsonObject;
    begin
        Initialize();
        Resource.Get('TS62-REGINN');
        Request.Add('resourceId', Resource.SystemId);
        Assert.AreEqual(2, Execute(Request).GetArray('lines').Count(), 'SystemId resolves.');
    end;

    /// <summary>Verifies Scenario AC04 ConflictingResources Refuses.</summary>
    [Test]
    procedure Scenario_AC04_ConflictingResources_Refuses()
    var
        Resource: Record Resource;
        Request: JsonObject;
        Response: JsonObject;
    begin
        Initialize();
        Resource.Get('TS62-OTHER');
        Request.Add('resourceNo', 'TS62-REGINN');
        Request.Add('resourceId', Resource.SystemId);
        Response := Execute(Request);
        Assert.AreEqual('ConflictingIdentifiers', Response.GetText('code'), 'Conflicting resources.');
        Assert.IsTrue(Response.GetText('nextStep') <> '', 'Corrective next step.');
        AssertUnchanged();
    end;

    /// <summary>Verifies Scenario AC05 NoApprovals ReturnsEmptySuccess.</summary>
    [Test]
    procedure Scenario_AC05_NoApprovals_ReturnsEmptySuccess()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Initialize();
        Request.Add('resourceNo', 'TS62-OTHER');
        Response := Execute(Request);
        Assert.AreEqual('Success', Response.GetText('status'), 'Empty is success.');
        Assert.AreEqual(0, Response.GetArray('lines').Count(), 'Foreign manager lines never leak.');
    end;

    /// <summary>Verifies Scenario AC05 AfterLastPage ReturnsEmptySuccess.</summary>
    [Test]
    procedure Scenario_AC05_AfterLastPage_ReturnsEmptySuccess()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Initialize();
        Request.Add('resourceNo', 'TS62-REGINN');
        Request.Add('skip', 2147483647);
        Response := Execute(Request);
        Assert.AreEqual(0, Response.GetArray('lines').Count(), 'Past end.');
        Assert.IsFalse(Response.GetBoolean('hasMore'), 'No more lines.');
    end;

    /// <summary>Verifies Scenario AC03 ReversedDates RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC03_ReversedDates_RefusesWithoutWrites()
    begin
        AssertRefusal('{"from":"2026-11-04","to":"2026-11-02"}', 'InvalidParameter', Library.LocalizedText('Use from <= to.', 'Notaðu from <= to.'));
    end;

    /// <summary>Verifies Scenario AC04 MissingTo RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_MissingTo_RefusesWithoutWrites()
    begin
        AssertRefusal('{"from":"2026-11-02"}', 'MissingParameter', '');
    end;

    /// <summary>Verifies Scenario AC04 MissingFrom RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_MissingFrom_RefusesWithoutWrites()
    begin
        AssertRefusal('{"to":"2026-11-02"}', 'MissingParameter', '');
    end;

    /// <summary>Verifies Scenario AC04 WrongDateType RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_WrongDateType_RefusesWithoutWrites()
    begin
        AssertRefusal('{"from":12,"to":"2026-11-02"}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC04 BadDate RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_BadDate_RefusesWithoutWrites()
    begin
        AssertRefusal('{"from":"2026-02-30","to":"2026-11-02"}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC04 UnknownKey RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_UnknownKey_RefusesWithoutWrites()
    begin
        AssertRefusal('{"approver":"FOREIGN"}', 'UnknownParameter', '');
    end;

    /// <summary>Verifies Scenario AC04 UnknownResource RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_UnknownResource_RefusesWithoutWrites()
    begin
        AssertRefusal('{"resourceNo":"TS62-MISSING"}', 'RecordNotFound', '');
    end;

    /// <summary>Verifies Scenario AC04 BadResourceId RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_BadResourceId_RefusesWithoutWrites()
    begin
        AssertRefusal('{"resourceId":"invalid"}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC04 BooleanTake RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_BooleanTake_RefusesWithoutWrites()
    begin
        AssertRefusal('{"take":true}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC04 TextSkip RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_TextSkip_RefusesWithoutWrites()
    begin
        AssertRefusal('{"skip":"1"}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC04 NegativeSkip RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_NegativeSkip_RefusesWithoutWrites()
    begin
        AssertRefusal('{"skip":-1}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC04 FractionalTake RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_FractionalTake_RefusesWithoutWrites()
    begin
        AssertRefusal('{"take":1.5}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC04 ExcessiveTake RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_ExcessiveTake_RefusesWithoutWrites()
    begin
        AssertRefusal('{"take":1001}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC04 ZeroTake RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_ZeroTake_RefusesWithoutWrites()
    begin
        AssertRefusal('{"take":0}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC04 NullType RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_NullType_RefusesWithoutWrites()
    begin
        AssertRefusal('{"type":null}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC04 UnknownType RefusesWithoutWrites.</summary>
    [Test]
    procedure Scenario_AC04_UnknownType_RefusesWithoutWrites()
    begin
        AssertRefusal('{"type":"Not a type"}', 'InvalidParameterFormat', '');
    end;

    /// <summary>Verifies Scenario AC07 AC09 AC10 Contract DiscoverableAndLocalized.</summary>
    [Test]
    procedure Scenario_AC07_AC09_AC10_Contract_DiscoverableAndLocalized()
    var
        Impl: Codeunit "TS Pending Approval ori";
        Contract: Codeunit "Msg Contract Mgt ori";
        Content: JsonObject;
        DescriptionEn: Text;
        EnglishContract: JsonObject;
        IcelandicContract: JsonObject;
        Request: JsonObject;
        Refusal: JsonObject;
        Language: Integer;
    begin
        // [GIVEN] The registered three-part type.
        Assert.AreEqual(3, 'Projects.PendingApproval.Get'.Split('.').Count(), 'Three parts.');
        Assert.IsTrue(Contract.GetContract("Message Type ori"::"Projects.PendingApproval.Get", Content), 'Discoverable contract.');
        Assert.AreEqual(7, Content.GetArray('parameters').Count(), 'Seven declared keys.');
        Language := GlobalLanguage();
        GlobalLanguage(1033);
        DescriptionEn := Impl.GetDescription();
        Assert.IsTrue(Contract.GetContract("Message Type ori"::"Projects.PendingApproval.Get", EnglishContract), 'English contract.');
        GlobalLanguage(1039);
        Assert.IsTrue(DescriptionEn <> Impl.GetDescription(), 'Localized description.');
        // [THEN] Gunnar option B keeps chapters English and catalogue/refusals Icelandic.
        Assert.IsTrue(Contract.GetContract("Message Type ori"::"Projects.PendingApproval.Get", IcelandicContract), 'Contract in Icelandic session.');
        Assert.AreEqual(1039, GlobalLanguage(), 'Contract must restore caller language.');
        Assert.AreEqual(EnglishContract.GetText('overview'), IcelandicContract.GetText('overview'), 'Overview stays English.');
        Assert.AreEqual(Format(EnglishContract.GetArray('parameters')), Format(IcelandicContract.GetArray('parameters')), 'Parameter chapter stays English.');
        Assert.AreEqual(Format(EnglishContract.GetArray('errors')), Format(IcelandicContract.GetArray('errors')), 'Refusal documentation stays English.');
        Request.Add('from', '2026-11-04');
        Request.Add('to', '2026-11-03');
        Refusal := Execute(Request);
        Assert.AreEqual('InvalidParameter', Refusal.GetText('code'), 'Stable refusal code in Icelandic session.');
        Assert.AreEqual('Notaðu from <= to.', Refusal.GetText('nextStep'), 'Actual refusal next step is Icelandic.');
        GlobalLanguage(Language);
    end;

    local procedure Initialize()
    var
        Fixture: Codeunit "TS Pending Fixture ori";
    begin
        if IsInitialized then
            exit;
        // Runs without test isolation keep committed data: remove only the fixed TS62 keys of an earlier run before seeding.
        Fixture.Cleanup();
        Fixture.Seed();
        IsInitialized := true;
    end;

    local procedure Execute(Request: JsonObject): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        RequestText: Text;
        ResponseText: Text;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        Response: JsonObject;
    begin
        // The explicit language id drives the dispatch language; no Foundation user setup is touched (issue #204 AC3/AC4).
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.PendingApproval.Get", "Message Version ori"::"1.0", '', 'XGET204', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
        exit(Response);
    end;

    local procedure AssertUnlicensedRefusal(LanguageId: Integer; ExpectedError: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "TS Pending Approval ori";
        Request: JsonObject;
        Sentinel: JsonObject;
        Response: JsonObject;
        PreviousLanguage: Integer;
        ActualError: Text;
    begin
        // [GIVEN] Seeded submitted lines and a response that must survive refusal unchanged.
        Initialize();
        Sentinel.Add('sentinel', 'XGET204');
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.PendingApproval.Get";
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        TempArgument.SetResponseJson(Sentinel);
        // asserterror rolls back the current transaction; keep the seeded baseline outside it.
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [WHEN] Bypass Dispatcher without marking the temporary argument licensed.
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        ActualError := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
        // [THEN] The Foundation licence error precedes any read, and nothing was written or sent.
        Assert.AreEqual(ExpectedError, ActualError, 'Unlicensed direct calls must fail at the caller guard.');
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual(1, Response.Keys().Count(), 'The sentinel response is unchanged.');
        Assert.AreEqual('XGET204', Response.GetText('sentinel'), 'No pending-approval payload replaces the sentinel.');
        AssertUnchanged();
    end;

    local procedure AssertRefusal(RequestText: Text; ExpectedCode: Text; NextStep: Text)
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] Native fixtures plus an invalid request.
        Initialize();
        Request.ReadFrom(RequestText);
        // [WHEN] The implementation validates the request.
        Response := Execute(Request);
        // [THEN] A typed, actionable refusal occurs and all fixtures remain unchanged.
        Assert.AreEqual(ExpectedCode, Response.GetText('code'), 'Stable refusal code.');
        Assert.IsTrue(Response.GetText('nextStep') <> '', 'Next step provided.');
        if NextStep <> '' then
            Assert.AreEqual(NextStep, Response.GetText('nextStep'), 'Exact next step.');
        AssertUnchanged();
    end;

    local procedure AssertUnchanged()
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
    begin
        Header.SetFilter("No.", 'TS62-A|TS62-B');
        Line.SetFilter("Time Sheet No.", 'TS62-A|TS62-B');
        Detail.SetFilter("Time Sheet No.", 'TS62-A|TS62-B');
        Assert.AreEqual(2, Header.Count(), 'Header count unchanged.');
        Assert.AreEqual(4, Line.Count(), 'Line count unchanged.');
        Assert.AreEqual(8, Detail.Count(), 'Detail count unchanged.');
        Line.Get('TS62-A', 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'Pending status unchanged.');
    end;

    /// <summary>#296: every code and field that PendingApproval.Get returns is in its help in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_296_AC2_PendingApprovalHelp()
    var
        Request: JsonObject;
    begin
        Initialize();
        Library.EnableAllDomains();
        Request.Add('from', '2026-11-02');
        Request.Add('to', '2026-11-08');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PendingApproval.Get", Request, '');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PendingApproval.Get", Library.RequestWithout(Request, 'to'), 'MissingParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PendingApproval.Get", Library.RequestWith(Request, 'to', '"2026-11-01"'), 'InvalidParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PendingApproval.Get", Library.RequestWith(Request, 'take', '"x"'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PendingApproval.Get", Library.RequestWith(Request, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PendingApproval.Get", Library.RequestWith(Request, 'resourceNo', '"XDOESNOTEXIST"'), 'RecordNotFound');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.PendingApproval.Get", Request, '');
        Library.AssertHelpComplete("Message Type ori"::"Projects.PendingApproval.Get", '');
    end;
}
