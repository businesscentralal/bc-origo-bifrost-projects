namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.TimeSheet;
using System.Reflection;
using System.Environment.Configuration;
using System.Globalization;
using System.TestLibraries.Utilities;

/// <summary>#113: Projects domains, setup guide and upgrade behaviour.</summary>
codeunit 97191 "Projects Domain Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    RequiredTestIsolation = Codeunit;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";
        GuideOpened342: Boolean;

    /// <summary>Issue #138 AC01: SETUP next step through the real Dispatcher in 1033.</summary>
    [Test]
    procedure Scenario_AC01_I138_DispatcherSetup1033()
    begin
        // [GIVEN/WHEN/THEN] The first incomplete rule returns its exact localized action.
        AssertDispatcherNextStep('SETUP', 1033, 'Projects Setup has not been created. Open the Set up Bifrost Projects guide and finish it.');
    end;

    /// <summary>Issue #138 AC02: SETUP next step through the real Dispatcher in 1039.</summary>
    [Test]
    procedure Scenario_AC02_I138_DispatcherSetup1039()
    begin
        // [GIVEN/WHEN/THEN] The first incomplete rule returns its exact localized action.
        AssertDispatcherNextStep('SETUP', 1039, 'Uppsetning verkefna hefur ekki verið stofnuð. Opnaðu leiðarvísinn Setja upp Bifröst verkefni og ljúktu honum.');
    end;

    /// <summary>Issue #138 AC03: ENABLED next step through the real Dispatcher in 1033.</summary>
    [Test]
    procedure Scenario_AC03_I138_DispatcherEnabled1033()
    begin
        // [GIVEN/WHEN/THEN] The first incomplete rule returns its exact localized action.
        AssertDispatcherNextStep('ENABLED', 1033, 'Projects is turned off. Turn on Enabled in Projects Setup.');
    end;

    /// <summary>Issue #138 AC04: ENABLED next step through the real Dispatcher in 1039.</summary>
    [Test]
    procedure Scenario_AC04_I138_DispatcherEnabled1039()
    begin
        // [GIVEN/WHEN/THEN] The first incomplete rule returns its exact localized action.
        AssertDispatcherNextStep('ENABLED', 1039, 'Slökkt er á verkefnum. Kveiktu á Virkt í uppsetningu verkefna.');
    end;

    /// <summary>Issue #138 AC05: DOMAINS next step through the real Dispatcher in 1033.</summary>
    [Test]
    procedure Scenario_AC05_I138_DispatcherDomains1033()
    begin
        // [GIVEN/WHEN/THEN] The first incomplete rule returns its exact localized action.
        AssertDispatcherNextStep('DOMAINS', 1033, 'No Projects area is turned on. Turn on at least one area in the Set up Bifrost Projects guide.');
    end;

    /// <summary>Issue #138 AC06: DOMAINS next step through the real Dispatcher in 1039.</summary>
    [Test]
    procedure Scenario_AC06_I138_DispatcherDomains1039()
    begin
        // [GIVEN/WHEN/THEN] The first incomplete rule returns its exact localized action.
        AssertDispatcherNextStep('DOMAINS', 1039, 'Ekkert svið verkefna er virkt. Kveiktu á a.m.k. einu sviði í leiðarvísinum Setja upp Bifröst verkefni.');
    end;

    /// <summary>Issue #138 AC07: TRAVELWORKTYPE next step through the real Dispatcher in 1033.</summary>
    [Test]
    procedure Scenario_AC07_I138_DispatcherTravel1033()
    begin
        // [GIVEN/WHEN/THEN] The first incomplete rule returns its exact localized action.
        AssertDispatcherNextStep('TRAVELWORKTYPE', 1033, 'The travel work type is missing. Set Travel Work Type Code in Projects Setup.');
    end;

    /// <summary>Issue #138 AC08: TRAVELWORKTYPE next step through the real Dispatcher in 1039.</summary>
    [Test]
    procedure Scenario_AC08_I138_DispatcherTravel1039()
    begin
        // [GIVEN/WHEN/THEN] The first incomplete rule returns its exact localized action.
        AssertDispatcherNextStep('TRAVELWORKTYPE', 1039, 'Vinnutegund ferðar vantar. Fylltu út Vinnutegund ferðar í uppsetningu verkefna.');
    end;

    /// <summary>Issue #138 AC09: MILEAGERESOURCE next step through the real Dispatcher in 1033.</summary>
    [Test]
    procedure Scenario_AC09_I138_DispatcherMileage1033()
    begin
        // [GIVEN/WHEN/THEN] The first incomplete rule returns its exact localized action.
        AssertDispatcherNextStep('MILEAGERESOURCE', 1033, 'The mileage resource is missing. Set Mileage Resource No. in Projects Setup.');
    end;

    /// <summary>Issue #138 AC10: MILEAGERESOURCE next step through the real Dispatcher in 1039.</summary>
    [Test]
    procedure Scenario_AC10_I138_DispatcherMileage1039()
    begin
        // [GIVEN/WHEN/THEN] The first incomplete rule returns its exact localized action.
        AssertDispatcherNextStep('MILEAGERESOURCE', 1039, 'Forða fyrir akstur vantar. Fylltu út Akstursforði í uppsetningu verkefna.');
    end;

    /// <summary>Issue #138 AC11: every incomplete rule omits the old fix prefix, including overview.</summary>
    [Test]
    procedure Scenario_AC11_I138_NoFixPrefix()
    begin
        AssertIncompleteNextSteps(true);
    end;

    /// <summary>Issue #138 AC12: every incomplete rule has an action distinct from its condition.</summary>
    [Test]
    procedure Scenario_AC12_I138_NoConditionEcho()
    begin
        AssertIncompleteNextSteps(false);
    end;

    /// <summary>Issue #138 AC13: ready text retains the localized starter sentence.</summary>
    [Test]
    procedure Scenario_AC13_I138_ReadyText()
    begin
        SetStatusFixture(true, true, false, true, true);
        Assert.AreEqual('Start with Projects.Usage.Get.', LocalizedStatusText(1033, 'next'), 'Ready starter 1033');
        Assert.AreEqual('Byrjaðu á Projects.Usage.Get.', LocalizedStatusText(1039, 'next'), 'Ready starter 1039');
    end;

    /// <summary>Issue #138 AC14: ready status retains its first useful type.</summary>
    [Test]
    procedure Scenario_AC14_I138_ReadyType()
    var
        Status: JsonObject;
    begin
        SetStatusFixture(true, true, false, true, true);
        Status := ComputeStatus(OwnAppId(), true);
        Assert.AreEqual('Projects.Usage.Get', Status.GetObject('nextStep').GetText('messageType'), 'Ready message type');
    end;

    /// <summary>Issue #138 AC15: ready status retains the zero page id.</summary>
    [Test]
    procedure Scenario_AC15_I138_ReadyPage()
    var
        Status: JsonObject;
    begin
        SetStatusFixture(true, true, false, true, true);
        Status := ComputeStatus(OwnAppId(), true);
        Assert.AreEqual(0, Status.GetObject('nextStep').GetInteger('pageId'), 'Ready page id');
    end;

    /// <summary>#163 AC01: LocalizedText returns the Icelandic argument in language 1039.</summary>
    [Test]
    procedure Scenario_AC01_LocalizedText_1039_ReturnsIcelandic()
    var
        SavedLanguage: Integer;
        Result: Text;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        Result := Library.LocalizedText('English', 'Íslenska');
        GlobalLanguage(SavedLanguage);
        Assert.AreEqual('Íslenska', Result, 'Icelandic argument in 1039');
    end;

    /// <summary>#163 AC02: LocalizedText returns the English argument in language 1033.</summary>
    [Test]
    procedure Scenario_AC02_LocalizedText_1033_ReturnsEnglish()
    var
        SavedLanguage: Integer;
        Result: Text;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Result := Library.LocalizedText('English', 'Íslenska');
        GlobalLanguage(SavedLanguage);
        Assert.AreEqual('English', Result, 'English argument in 1033');
    end;

    local procedure SetIncompleteFixture(Rule: Text)
    begin
        case Rule of
            'SETUP':
                RemoveStatusFixture();
            'ENABLED':
                SetStatusFixture(false, true, false, true, true);
            'DOMAINS':
                SetStatusFixture(true, false, false, true, true);
            'TRAVELWORKTYPE':
                SetStatusFixture(true, true, true, false, true);
            'MILEAGERESOURCE':
                SetStatusFixture(true, true, true, true, false);
        end;
    end;

    local procedure AssertDispatcherNextStep(Rule: Text; LanguageId: Integer; Expected: Text)
    var
        SavedSetup: Record "Projects Setup ori";
        Setup: Record "Projects Setup ori";
        TempArgument: Record "Message Argument ori" temporary;
        Response: JsonObject;
        Request: JsonObject;
        HadSetup: Boolean;
        Passed: Boolean;
        SavedLanguage: Integer;
        Failure: Text;
    begin
        // Dispatcher commits before raising isolated app-status subscribers. Restore explicitly,
        // including failure paths; runner rollback cannot restore committed setup fixtures.
        HadSetup := SavedSetup.Get();
        SavedLanguage := GlobalLanguage();
        SetIncompleteFixture(Rule);
        Commit();
        GlobalLanguage(LanguageId);
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Help.Apps.Get";
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Subject := 'Bifrost Projects';
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Passed := Library.Run(TempArgument);
        if Passed then begin
            Response := TempArgument.GetResponseJson();
            Passed := TryAssertDispatcherNextStep(Response, Expected, Rule, LanguageId);
        end;
        if not Passed then
            Failure := GetLastErrorText();
        GlobalLanguage(SavedLanguage);
        Setup.DeleteAll();
        if HadSetup then begin
            Setup := SavedSetup;
            Setup.Insert();
        end;
        // The required codeunit isolation rolls back queue/audit artifacts at runner completion.
        // Never bypass Foundation's unreported-message guard to delete them manually.
        Commit();
        if not Passed then
            Error('%1', Failure);
    end;

    [TryFunction]
    local procedure TryAssertDispatcherNextStep(Response: JsonObject; Expected: Text; Rule: Text; LanguageId: Integer)
    var
        Context: Text;
        Result: JsonObject;
        ContextLbl: Label '%1 lcid %2', Locked = true;
    begin
        Context := StrSubstNo(ContextLbl, Rule, LanguageId);
        Assert.AreEqual('Success', Response.GetText('status'), Context + ': Dispatcher succeeds');
        Result := Response.GetObject('result');
        Assert.AreEqual('app', Result.GetText('statusSource'), Context + ': real app status subscriber');
        Assert.AreEqual(Expected, Result.GetText('nextStep'), Context + ': actionable next step');
    end;

    /// <summary>Issue #139 AC6: not-ready Projects entry through the real Dispatcher in 1033.</summary>
    [Test]
    procedure Scenario_AC06_I139_DispatcherNotReady1033()
    begin
        AssertDispatcherNotReady(1033, 'Projects is turned off. Turn on Enabled in Projects Setup.', '1 of 6 areas are turned on.');
    end;

    /// <summary>Issue #139 AC6: not-ready Projects entry through the real Dispatcher in 1039.</summary>
    [Test]
    procedure Scenario_AC06_I139_DispatcherNotReady1039()
    begin
        AssertDispatcherNotReady(1039, 'Slökkt er á verkefnum. Kveiktu á Virkt í uppsetningu verkefna.', '1 af 6 sviðum eru virk.');
    end;

    /// <summary>Issue #139 AC6: ready Projects entry with its read action through the real Dispatcher in 1033.</summary>
    [Test]
    procedure Scenario_AC06_I139_DispatcherReady1033()
    begin
        AssertDispatcherReady(1033, 'Start with Projects.Usage.Get.', '1 of 6 areas are turned on.');
    end;

    /// <summary>Issue #139 AC6: ready Projects entry with its read action through the real Dispatcher in 1039.</summary>
    [Test]
    procedure Scenario_AC06_I139_DispatcherReady1039()
    begin
        AssertDispatcherReady(1039, 'Byrjaðu á Projects.Usage.Get.', '1 af 6 sviðum eru virk.');
    end;

    /// <summary>Issue #139 AC4/AC6: each single enabled domain offers an enabled read type, never one of another domain.</summary>
    [Test]
    procedure Scenario_AC04_I139_DispatcherSingleDomainReadStarter()
    var
        Gate: Codeunit "Projects Domain Gate ori";
        Result: JsonObject;
        Token: JsonToken;
        Ordinal: Integer;
        Starter: Text;
        MessageType: Enum "Message Type ori";
    begin
        foreach Ordinal in Enum::"Projects Domain ori".Ordinals() do begin
            Starter := ExpectedDomainStarter(Enum::"Projects Domain ori".FromInteger(Ordinal));
            RunDispatcher('ONLY' + Format(Ordinal), 1033, 'Bifrost Projects', Result);
            Assert.IsTrue(Result.GetBoolean('ready'), Starter + ': ready');
            Assert.IsTrue(Result.Get('nextMessageType', Token), Starter + ': enabled read type is offered');
            Assert.AreEqual(Starter, Token.AsValue().AsText(), 'Starter of domain ' + Format(Ordinal));
            MessageType := Enum::"Message Type ori".FromInteger(Enum::"Message Type ori".Ordinals().Get(Enum::"Message Type ori".Names().IndexOf(Starter)));
            Assert.AreEqual(Enum::"Projects Domain ori".FromInteger(Ordinal), Gate.DomainOf(MessageType), Starter + ': belongs to the only enabled domain');
        end;
    end;

    /// <summary>Issue #139 AC2/AC6: another app's entry is not answered by Projects.</summary>
    [Test]
    procedure Scenario_AC02_I139_DispatcherForeignApp()
    var
        Result: JsonObject;
        Notes: JsonArray;
        Token: JsonToken;
    begin
        RunDispatcher('READY', 1033, 'Bifrost Foundation', Result);
        if Result.Get('nextMessageType', Token) then
            Assert.AreNotEqual('Projects.Usage.Get', Token.AsValue().AsText(), 'Projects must not answer for Foundation');
        if Result.Get('setupSteps', Token) then
            Assert.AreEqual('', StepCodesOf(Token.AsArray()).Replace('SETUP', '').Replace('ENABLED', '').Replace('DOMAINS', ''), 'No Projects steps for another app');
        if Result.Get('notes', Token) then begin
            Notes := Token.AsArray();
            Assert.IsFalse(ArrayHas(Notes, '1 of 6 areas are turned on.'), 'No Projects notes for another app');
        end;
    end;

    local procedure ExpectedDomainStarter(Domain: Enum "Projects Domain ori"): Text
    begin
        case Domain of
            Domain::ProjectOperations:
                exit('Projects.Usage.Get');
            Domain::TimeSheets:
                exit('Projects.MyTimeSheet.Get');
            Domain::TimeSheetUsage:
                exit('Projects.Usage.List');
            Domain::FieldService:
                exit('Projects.MyDay.Get');
            Domain::FollowUpRequests:
                exit('Projects.FollowUp.List');
            Domain::Reports:
                exit('Projects.Statistics.Get');
        end;
    end;

    /// <summary>Issue #143 AC6: setup help explains closed reads and the per-user None override in both languages, even without setup.</summary>
    [Test]
    procedure Scenario_143_AC6_SetupReadGuidance1033And1039()
    var
        Result: JsonObject;
        Rules: List of [Text];
        Rule: Text;
    begin
        // Story #143 AC6 | Time: independent | Risk: setup help omitted or untranslated through the Dispatcher.
        Rules.Add('SETUP');
        Rules.Add('ENABLED');
        Rules.Add('READY');
        foreach Rule in Rules do begin
            RunDispatcher(Rule, 1033, 'Bifrost Projects', Result);
            Assert.IsTrue(ArrayHas(Result.GetArray('notes'), 'Time sheets are closed by default to generic Data readers. An administrator can reopen reads for a user with a Bifrost Field Access row of type None.'), Rule + ': English read guidance');
            RunDispatcher(Rule, 1039, 'Bifrost Projects', Result);
            Assert.IsTrue(ArrayHas(Result.GetArray('notes'), 'Tímaskýrslur eru sjálfgefið lokaðar fyrir almennu Data-lesarana. Kerfisstjóri getur opnað lestur fyrir notanda með línu í Reitaaðgangi Bifröst af gerðinni Engin.'), Rule + ': Icelandic read guidance');
        end;
    end;

    local procedure AssertDispatcherNotReady(LanguageId: Integer; ExpectedNext: Text; ExpectedNote: Text)
    var
        Result: JsonObject;
        Steps: JsonArray;
        Notes: JsonArray;
    begin
        RunDispatcher('ENABLED', LanguageId, 'Bifrost Projects', Result);
        Assert.AreEqual('app', Result.GetText('statusSource'), 'statusSource');
        Assert.IsFalse(Result.GetBoolean('ready'), 'Not ready');
        Assert.AreEqual(ExpectedNext, Result.GetText('nextStep'), 'First incomplete action');
        Assert.IsFalse(Result.Contains('nextMessageType'), 'No read action while setup is open');
        Steps := Result.GetArray('setupSteps');
        Assert.AreEqual('SETUP,ENABLED,DOMAINS', StepCodesOf(Steps), 'Ordered setup steps');
        Assert.IsTrue(Steps.GetObject(0).GetBoolean('completed'), 'SETUP completed');
        Assert.IsFalse(Steps.GetObject(1).GetBoolean('completed'), 'ENABLED open');
        Assert.IsTrue(Steps.GetObject(2).GetBoolean('completed'), 'DOMAINS completed');
        Notes := Result.GetArray('notes');
        Assert.IsTrue(ArrayHas(Notes, ExpectedNote), 'Setup note');
        Assert.IsTrue(Notes.Count() <= 5, 'At most five notes');
    end;

    local procedure AssertDispatcherReady(LanguageId: Integer; ExpectedNext: Text; ExpectedNote: Text)
    var
        Result: JsonObject;
        Steps: JsonArray;
        Notes: JsonArray;
        Index: Integer;
    begin
        RunDispatcher('READY', LanguageId, 'Bifrost Projects', Result);
        Assert.AreEqual('app', Result.GetText('statusSource'), 'statusSource');
        Assert.IsTrue(Result.GetBoolean('ready'), 'Ready');
        Assert.AreEqual(ExpectedNext, Result.GetText('nextStep'), 'Ready action text');
        Assert.AreEqual('Projects.Usage.Get', Result.GetText('nextMessageType'), 'Ready read action');
        Steps := Result.GetArray('setupSteps');
        Assert.AreEqual('SETUP,ENABLED,DOMAINS', StepCodesOf(Steps), 'Ordered setup steps');
        for Index := 0 to Steps.Count() - 1 do
            Assert.IsTrue(Steps.GetObject(Index).GetBoolean('completed'), 'Every step completed');
        Notes := Result.GetArray('notes');
        Assert.IsTrue(ArrayHas(Notes, ExpectedNote), 'Setup note');
    end;

    local procedure StepCodesOf(Steps: JsonArray) Codes: Text
    var
        Token: JsonToken;
    begin
        foreach Token in Steps do begin
            if Codes <> '' then
                Codes += ',';
            Codes += Token.AsObject().GetText('code');
        end;
    end;

    local procedure ArrayHas(Values: JsonArray; Expected: Text): Boolean
    var
        Token: JsonToken;
    begin
        foreach Token in Values do
            if Token.AsValue().AsText() = Expected then
                exit(true);
    end;

    local procedure RunDispatcher(Rule: Text; LanguageId: Integer; Subject: Text; var Result: JsonObject)
    var
        SavedSetup: Record "Projects Setup ori";
        Setup: Record "Projects Setup ori";
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        Response: JsonObject;
        HadSetup: Boolean;
        Passed: Boolean;
        SavedLanguage: Integer;
        Failure: Text;
    begin
        // Same commit/restore contract as AssertDispatcherNextStep.
        HadSetup := SavedSetup.Get();
        SavedLanguage := GlobalLanguage();
        if Rule = 'READY' then
            SetStatusFixture(true, true, false, true, true)
        else
            if Rule.StartsWith('ONLY') then begin
                SetStatusFixture(true, false, false, true, true);
                SetOnlyDomain(Rule);
            end else
                SetIncompleteFixture(Rule);
        Commit();
        GlobalLanguage(LanguageId);
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Help.Apps.Get";
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Subject := CopyStr(Subject, 1, MaxStrLen(TempArgument.Subject));
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Passed := Library.Run(TempArgument);
        if Passed then begin
            Response := TempArgument.GetResponseJson();
            Result := Response.GetObject('result').Clone().AsObject();
        end else
            Failure := GetLastErrorText();
        GlobalLanguage(SavedLanguage);
        Setup.DeleteAll();
        if HadSetup then begin
            Setup := SavedSetup;
            Setup.Insert();
        end;
        Commit();
        if not Passed then
            Error('%1', Failure);
    end;

    local procedure SetOnlyDomain(Rule: Text)
    var
        Setup: Record "Projects Setup ori";
        Ordinal: Integer;
    begin
        Evaluate(Ordinal, Rule.Substring(5));
        Setup.Get();
        Setup."Project Operations" := false;
        Setup."Time Sheets" := false;
        Setup."Time Sheet Usage" := false;
        Setup."Field Service and Van" := false;
        Setup."Follow-up Requests" := false;
        Setup."Reports and Statistics" := false;
        Setup.Modify();
        EnableStatusDomain(Enum::"Projects Domain ori".FromInteger(Ordinal));
    end;

    local procedure AssertIncompleteNextSteps(CheckPrefix: Boolean)
    var
        Rules: List of [Text];
        Languages: List of [Integer];
        Rule: Text;
        LanguageId: Integer;
        SavedLanguage: Integer;
        Passed: Boolean;
        Failure: Text;
    begin
        Rules.Add('SETUP');
        Rules.Add('ENABLED');
        Rules.Add('DOMAINS');
        Rules.Add('TRAVELWORKTYPE');
        Rules.Add('MILEAGERESOURCE');
        Languages.Add(1033);
        Languages.Add(1039);
        SavedLanguage := GlobalLanguage();
        foreach LanguageId in Languages do
            foreach Rule in Rules do begin
                SetIncompleteFixture(Rule);
                GlobalLanguage(LanguageId);
                Passed := TryAssertIncompleteNextStep(Rule, LanguageId, CheckPrefix);
                if not Passed then
                    Failure := GetLastErrorText();
                GlobalLanguage(SavedLanguage);
                if not Passed then
                    Error('%1', Failure);
            end;
    end;

    [TryFunction]
    local procedure TryAssertIncompleteNextStep(Rule: Text; LanguageId: Integer; CheckPrefix: Boolean)
    var
        Status: JsonObject;
        NextText: Text;
        Context: Text;
        ContextLbl: Label '%1 lcid %2', Locked = true;
    begin
        Context := StrSubstNo(ContextLbl, Rule, LanguageId);
        Status := ComputeStatus(OwnAppId(), true);
        NextText := Status.GetObject('nextStep').GetText('text');
        if CheckPrefix then begin
            Assert.IsFalse(NextText.StartsWith('Fix:') or NextText.StartsWith('Lagfærðu:'), Context + ': no fix prefix');
            Status := ComputeStatus(OwnAppId(), false);
            NextText := Status.GetObject('nextStep').GetText('text');
            Assert.IsFalse(NextText.StartsWith('Fix:') or NextText.StartsWith('Lagfærðu:'), Context + ': overview has no fix prefix');
        end else
            Assert.AreNotEqual(StatusStep(Status, Rule).GetText('name'), NextText, Context + ': action differs from condition');
    end;

    /// <summary>Issue #135 AC01: OtherAppId_NoAnswer.</summary>
    [Test]
    procedure Scenario_AC01_OtherAppId_NoAnswer()
    var
        AppStatus: Codeunit "Projects App Status ori";
        Status: JsonObject;
    begin
        // [GIVEN] A different installed app and a previously populated answer.
        Status.Add('stale', true);
        // [WHEN/THEN] Projects does not answer or leak stale data.
        Assert.IsFalse(AppStatus.Compute(CreateGuid(), true, Status), 'Other apps must be ignored');
        Assert.AreEqual(0, Status.Keys().Count(), 'No status for another app');
    end;

    /// <summary>Issue #135 AC02: R_Ready.</summary>
    [Test]
    procedure Scenario_AC02_R_Ready()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, true, false, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsTrue(Status.GetBoolean('ready'), 'Readiness matches setup');
    end;

    /// <summary>Issue #135 AC03: NoRow_NotReady.</summary>
    [Test]
    procedure Scenario_AC03_NoRow_NotReady()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        RemoveStatusFixture();
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsFalse(Status.GetBoolean('ready'), 'Readiness matches setup');
    end;

    /// <summary>Issue #135 AC05: Disabled_NotReady.</summary>
    [Test]
    procedure Scenario_AC05_Disabled_NotReady()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(false, true, false, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsFalse(Status.GetBoolean('ready'), 'Readiness matches setup');
    end;

    /// <summary>Issue #135 AC07: NoDomain_NotReady.</summary>
    [Test]
    procedure Scenario_AC07_NoDomain_NotReady()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, false, false, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsFalse(Status.GetBoolean('ready'), 'Readiness matches setup');
    end;

    /// <summary>Issue #135 AC09: NoTravel_NotReady.</summary>
    [Test]
    procedure Scenario_AC09_NoTravel_NotReady()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, true, true, false, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsFalse(Status.GetBoolean('ready'), 'Readiness matches setup');
    end;

    /// <summary>Issue #135 AC11: NoMileage_NotReady.</summary>
    [Test]
    procedure Scenario_AC11_NoMileage_NotReady()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, true, true, true, false);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsFalse(Status.GetBoolean('ready'), 'Readiness matches setup');
    end;

    /// <summary>Issue #135 AC13: F_Ready.</summary>
    [Test]
    procedure Scenario_AC13_F_Ready()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, true, true, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsTrue(Status.GetBoolean('ready'), 'Readiness matches setup');
    end;

    /// <summary>Issue #135 AC04: NoRow_PageWizard.</summary>
    [Test]
    procedure Scenario_AC04_NoRow_PageWizard()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        RemoveStatusFixture();
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.AreEqual(70013482, Status.GetObject('nextStep').GetInteger('pageId'), 'First missing step page');
    end;

    /// <summary>Issue #135 AC06: Disabled_PageSetup.</summary>
    [Test]
    procedure Scenario_AC06_Disabled_PageSetup()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(false, true, false, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.AreEqual(70013500, Status.GetObject('nextStep').GetInteger('pageId'), 'First missing step page');
    end;

    /// <summary>Issue #135 AC08: NoDomain_PageWizard.</summary>
    [Test]
    procedure Scenario_AC08_NoDomain_PageWizard()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, false, false, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.AreEqual(70013482, Status.GetObject('nextStep').GetInteger('pageId'), 'First missing step page');
    end;

    /// <summary>Issue #135 AC10: NoTravel_StepOpen.</summary>
    [Test]
    procedure Scenario_AC10_NoTravel_StepOpen()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, true, true, false, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsFalse(StatusStep(Status, 'TRAVELWORKTYPE').GetBoolean('completed'), 'Missing field must be an open step');
    end;

    /// <summary>Issue #135 AC12: NoMileage_StepOpen.</summary>
    [Test]
    procedure Scenario_AC12_NoMileage_StepOpen()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, true, true, true, false);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsFalse(StatusStep(Status, 'MILEAGERESOURCE').GetBoolean('completed'), 'Missing field must be an open step');
    end;

    /// <summary>Issue #135 AC14: R_StepCodes.</summary>
    [Test]
    procedure Scenario_AC14_R_StepCodes()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, true, false, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.AreEqual('SETUP,ENABLED,DOMAINS', StatusCodes(Status), 'Applicable steps in table order');
    end;

    /// <summary>Issue #135 AC15: F_StepCodes.</summary>
    [Test]
    procedure Scenario_AC15_F_StepCodes()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, true, true, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.AreEqual('SETUP,ENABLED,DOMAINS,TRAVELWORKTYPE,MILEAGERESOURCE', StatusCodes(Status), 'Applicable steps in table order');
    end;

    /// <summary>Issue #135 AC16: NoDetail_NoSteps.</summary>
    [Test]
    procedure Scenario_AC16_NoDetail_NoSteps()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, true, false, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), false);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsFalse(Status.Contains('steps'), 'Overview must omit steps');
        Assert.IsFalse(Status.Contains('notes'), 'Overview must omit notes');
    end;

    /// <summary>Issue #135 AC17: R_Starter.</summary>
    [Test]
    procedure Scenario_AC17_R_Starter()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, true, false, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.AreEqual('Projects.Usage.Get', Status.GetObject('nextStep').GetText('messageType'), 'Project operations starter');
    end;

    /// <summary>Issue #135 AC18: TS_Starter.</summary>
    [Test]
    procedure Scenario_AC18_TS_Starter()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(true, false, false, true, true);
        EnableStatusDomain(Enum::"Projects Domain ori"::TimeSheets);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.AreEqual('Projects.MyTimeSheet.Get', Status.GetObject('nextStep').GetText('messageType'), 'Time sheets starter');
    end;

    /// <summary>Issue #135 AC19: Disabled_NoStarter.</summary>
    [Test]
    procedure Scenario_AC19_Disabled_NoStarter()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        SetStatusFixture(false, true, false, true, true);
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] The specified readiness or next action is returned.
        Assert.AreEqual('', Status.GetObject('nextStep').GetText('messageType'), 'Fix setup before calling a type');
    end;

    /// <summary>Issue #135 AC20: Name1033.</summary>
    [Test]
    procedure Scenario_AC20_Name1033()
    begin
        SetStatusFixture(false, true, false, true, true);
        // [WHEN/THEN] Labels follow session language 1033 and language is restored.
        Assert.AreEqual('Projects is turned on', LocalizedStatusText(1033, 'name'), 'Localized discovery text');
    end;

    /// <summary>Issue #135 AC21: Next1033.</summary>
    [Test]
    procedure Scenario_AC21_Next1033()
    begin
        SetStatusFixture(false, true, false, true, true);
        // [WHEN/THEN] Labels follow session language 1033 and language is restored.
        Assert.AreEqual('Projects is turned off. Turn on Enabled in Projects Setup.', LocalizedStatusText(1033, 'next'), 'Localized discovery text');
    end;

    /// <summary>Issue #135 AC22: Name1039.</summary>
    [Test]
    procedure Scenario_AC22_Name1039()
    begin
        SetStatusFixture(false, true, false, true, true);
        // [WHEN/THEN] Labels follow session language 1039 and language is restored.
        Assert.AreEqual('Kveikt er á verkefnum', LocalizedStatusText(1039, 'name'), 'Localized discovery text');
    end;

    /// <summary>Issue #135 AC23: Next1039.</summary>
    [Test]
    procedure Scenario_AC23_Next1039()
    begin
        SetStatusFixture(false, true, false, true, true);
        // [WHEN/THEN] Labels follow session language 1039 and language is restored.
        Assert.AreEqual('Slökkt er á verkefnum. Kveiktu á Virkt í uppsetningu verkefna.', LocalizedStatusText(1039, 'next'), 'Localized discovery text');
    end;

    /// <summary>Issue #135 AC24: ReadRole.</summary>
    [Test]
    procedure Scenario_AC24_ReadRole()
    var
        Lower: Codeunit "Library - Lower Permissions";
        Status: JsonObject;
    begin
        SetStatusFixture(true, true, false, true, true);
        // [WHEN] Only the Foundation Read role is active.
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Status := ComputeStatus(OwnAppId(), true);
        // [THEN] Discovery succeeds without extra permissions.
        Assert.IsTrue(Status.GetBoolean('ready'), 'Read role can discover ready state');
    end;

    /// <summary>Issue #135 AC43: RemainingDomainStarters.</summary>
    [Test]
    procedure Scenario_AC43_RemainingDomainStarters()
    begin
        // [GIVEN/WHEN/THEN] Each remaining domain alone chooses its registered starter.
        AssertStatusStarter(Enum::"Projects Domain ori"::TimeSheetUsage, 'Projects.Usage.List');
        AssertStatusStarter(Enum::"Projects Domain ori"::FieldService, 'Projects.MyDay.Get');
        AssertStatusStarter(Enum::"Projects Domain ori"::FollowUpRequests, 'Projects.FollowUp.List');
        AssertStatusStarter(Enum::"Projects Domain ori"::Reports, 'Projects.Statistics.Get');
    end;

    /// <summary>Issue #135 AC44: NoDetail_FirstMissing.</summary>
    [Test]
    procedure Scenario_AC44_NoDetail_FirstMissing()
    var
        Status: JsonObject;
    begin
        // [GIVEN] The isolated Projects setup fixture.
        RemoveStatusFixture();
        // [WHEN] Discovery computes this app status.
        Status := ComputeStatus(OwnAppId(), false);
        // [THEN] The specified readiness or next action is returned.
        Assert.IsFalse(Status.Contains('steps'), 'Missing setup overview omits steps too');
        Assert.IsFalse(Status.GetBoolean('ready'), 'Missing setup is not ready');
        Assert.AreEqual(70013482, Status.GetObject('nextStep').GetInteger('pageId'), 'Setup precedes enabled and domains');
    end;

    local procedure SetStatusFixture(Enabled: Boolean; ProjectOperations: Boolean; FieldService: Boolean; Travel: Boolean; Mileage: Boolean)
    var
        Setup: Record "Projects Setup ori";
    begin
        // Runner isolation rolls back all fixture writes, including existing setup.
        Setup.DeleteAll();
        Setup.Init();
        Setup.Enabled := Enabled;
        Setup."Project Operations" := ProjectOperations;
        Setup."Time Sheets" := false;
        Setup."Time Sheet Usage" := false;
        Setup."Field Service and Van" := FieldService;
        Setup."Follow-up Requests" := false;
        Setup."Reports and Statistics" := false;
        if Travel then
            Setup."Travel Work Type Code" := 'XTRAVEL';
        if Mileage then
            Setup."Mileage Resource No." := 'XMILEAGE';
        Setup.Insert();
    end;

    local procedure RemoveStatusFixture()
    var
        Setup: Record "Projects Setup ori";
    begin
        Setup.DeleteAll();
    end;

    local procedure EnableStatusDomain(Domain: Enum "Projects Domain ori")
    var
        Setup: Record "Projects Setup ori";
    begin
        Setup.Get();
        case Domain of
            Domain::ProjectOperations:
                Setup."Project Operations" := true;
            Domain::TimeSheets:
                Setup."Time Sheets" := true;
            Domain::TimeSheetUsage:
                Setup."Time Sheet Usage" := true;
            Domain::FieldService:
                Setup."Field Service and Van" := true;
            Domain::FollowUpRequests:
                Setup."Follow-up Requests" := true;
            Domain::Reports:
                Setup."Reports and Statistics" := true;
        end;
        Setup.Modify();
    end;

    local procedure OwnAppId(): Guid
    var
        Info: ModuleInfo;
    begin
        NavApp.GetModuleInfo(AppId(), Info);
        exit(Info.Id());
    end;

    local procedure AppId(): Guid
    begin
        // Product app id, not this test app's current module id.
        exit('c847bab7-2525-4ff5-93c4-15512b3be1e5');
    end;

    local procedure ComputeStatus(Id: Guid; Detail: Boolean) Status: JsonObject
    var
        AppStatus: Codeunit "Projects App Status ori";
    begin
        Assert.IsTrue(AppStatus.Compute(Id, Detail, Status), 'Projects answers its own id');
    end;

    local procedure StatusStep(Status: JsonObject; Code: Text) Step: JsonObject
    var
        Token: JsonToken;
    begin
        foreach Token in Status.GetArray('steps') do begin
            Step := Token.AsObject();
            if Step.GetText('code') = Code then
                exit;
        end;
        Error('Missing setup step %1', Code);
    end;

    local procedure StatusCodes(Status: JsonObject) Codes: Text
    var
        Token: JsonToken;
    begin
        foreach Token in Status.GetArray('steps') do begin
            if Codes <> '' then
                Codes += ',';
            Codes += Token.AsObject().GetText('code');
        end;
    end;

    local procedure LocalizedStatusText(LanguageId: Integer; Field: Text) Result: Text
    var
        Status: JsonObject;
        SavedLanguage: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Status := ComputeStatus(OwnAppId(), true);
        if Field = 'name' then
            Result := StatusStep(Status, 'ENABLED').GetText('name')
        else
            Result := Status.GetObject('nextStep').GetText('text');
        GlobalLanguage(SavedLanguage);
    end;

    local procedure AssertStatusStarter(Domain: Enum "Projects Domain ori"; Expected: Text)
    var
        Status: JsonObject;
    begin
        SetStatusFixture(true, false, false, true, true);
        EnableStatusDomain(Domain);
        Status := ComputeStatus(OwnAppId(), true);
        Assert.IsTrue(Status.GetBoolean('ready'), 'Single configured domain is ready');
        Assert.AreEqual(Expected, Status.GetObject('nextStep').GetText('messageType'), 'First enabled domain starter');
    end;

    [Test]
    procedure Issue113_AC3_NewCompany_AllDomainsOff()
    var
        Setup: Record "Projects Setup ori";
        DomainGate: Codeunit "Projects Domain Gate ori";
        Ordinal: Integer;
    begin
        // [GIVEN] A company without a setup row, then with a freshly initialized row.
        Setup.DeleteAll();
        // [THEN] Every domain is off and a type of each domain is hidden.
        foreach Ordinal in Enum::"Projects Domain ori".Ordinals() do
            Assert.IsFalse(Setup.IsDomainEnabled(Enum::"Projects Domain ori".FromInteger(Ordinal)), 'Missing row must count as off');
        Assert.IsFalse(DomainGate.IsTypeEnabled("Message Type ori"::"Projects.Project.Create"), 'Project operations must be off');
        Setup.InsertIfNotExists();
        foreach Ordinal in Enum::"Projects Domain ori".Ordinals() do
            Assert.IsFalse(Setup.IsDomainEnabled(Enum::"Projects Domain ori".FromInteger(Ordinal)), 'A new setup row must start with every domain off');
        Assert.IsTrue(Setup.IsEnabled(), 'The company switch keeps its default');
    end;

    [Test]
    procedure Issue113_AC4_Upgrade_EnabledCompany_KeepsEverythingOn()
    var
        Setup: Record "Projects Setup ori";
        Ordinal: Integer;
    begin
        // [GIVEN] A 28.1.1 company with Projects enabled and no domain switches yet.
        Setup.DeleteAll();
        Setup.Init();
        Setup.Enabled := true;
        Setup.Insert();
        // [WHEN] The upgrade runs.
        Setup.UpgradeDomainsFromEnabled();
        // [THEN] Every domain is on.
        foreach Ordinal in Enum::"Projects Domain ori".Ordinals() do
            Assert.IsTrue(Setup.IsDomainEnabled(Enum::"Projects Domain ori".FromInteger(Ordinal)), 'Upgrade must keep every domain on');
    end;

    [Test]
    procedure Issue113_AC4_Upgrade_MissingRow_KeepsEverythingOn()
    var
        Setup: Record "Projects Setup ori";
        Ordinal: Integer;
    begin
        // [GIVEN] A 28.1.1 company without a setup row (which meant enabled).
        Setup.DeleteAll();
        // [WHEN] The upgrade runs.
        Setup.UpgradeDomainsFromEnabled();
        // [THEN] Projects stays enabled with every domain on.
        Assert.IsTrue(Setup.IsEnabled(), 'Projects must stay enabled');
        foreach Ordinal in Enum::"Projects Domain ori".Ordinals() do
            Assert.IsTrue(Setup.IsDomainEnabled(Enum::"Projects Domain ori".FromInteger(Ordinal)), 'Upgrade must turn every domain on');
    end;

    [Test]
    procedure Issue113_AC4_Upgrade_DisabledCompany_StaysOff()
    var
        Setup: Record "Projects Setup ori";
        Ordinal: Integer;
    begin
        // [GIVEN] A 28.1.1 company that switched Projects off.
        Setup.DeleteAll();
        Setup.Init();
        Setup.Enabled := false;
        Setup.Insert();
        // [WHEN] The upgrade runs.
        Setup.UpgradeDomainsFromEnabled();
        // [THEN] Nothing is turned on.
        foreach Ordinal in Enum::"Projects Domain ori".Ordinals() do
            Assert.IsFalse(Setup.IsDomainEnabled(Enum::"Projects Domain ori".FromInteger(Ordinal)), 'Upgrade must not turn on a switched-off company');
    end;

    [Test]
    procedure Issue113_AC3_DisabledDomain_RefusesWithTypedErrorAndNextStep()
    begin
        // [GIVEN] Time sheets is off, other domains on.
        AssertDomainRefusal("Projects Domain ori"::TimeSheets, "Message Type ori"::"Projects.TimeSheet.Get", 'Time sheets', 1033);
    end;

    [Test]
    procedure Issue113_AC3_EachDomain_RefusesItsTypes()
    begin
        AssertDomainRefusal("Projects Domain ori"::ProjectOperations, "Message Type ori"::"Projects.Project.Create", 'Project operations', 1033);
        AssertDomainRefusal("Projects Domain ori"::TimeSheetUsage, "Message Type ori"::"Projects.Usage.Register", 'Time sheet usage', 1033);
        AssertDomainRefusal("Projects Domain ori"::FieldService, "Message Type ori"::"Projects.Visit.Start", 'Field service and van', 1033);
        AssertDomainRefusal("Projects Domain ori"::FollowUpRequests, "Message Type ori"::"Projects.FollowUp.Request", 'Follow-up requests', 1033);
        AssertDomainRefusal("Projects Domain ori"::Reports, "Message Type ori"::"Projects.Statistics.Get", 'Reports and statistics', 1033);
    end;

    [Test]
    procedure Issue113_AC5_DisabledDomain_RefusalInIcelandic()
    var
        SavedLanguage: Integer;
    begin
        // [GIVEN] The session runs in Icelandic (1039).
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        // [THEN] The refusal names the Icelandic domain caption.
        AssertDomainRefusal("Projects Domain ori"::TimeSheets, "Message Type ori"::"Projects.TimeSheet.Get", 'Tímaskýrslur', 1039);
        GlobalLanguage(SavedLanguage);
    end;

    [Test]
    procedure Issue113_AC3_DomainMap_CoversEveryProjectsType()
    var
        DomainGate: Codeunit "Projects Domain Gate ori";
        Names: List of [Text];
        Ordinals: List of [Integer];
        Index: Integer;
        Counts: array[6] of Integer;
    begin
        // [THEN] The 72 Projects types of this app (test fixtures excluded) map to the six domains as decided on the card.
        Names := Enum::"Message Type ori".Names();
        Ordinals := Enum::"Message Type ori".Ordinals();
        for Index := 1 to Names.Count() do
            if Names.Get(Index).StartsWith('Projects.') and (Ordinals.Get(Index) in [70013400 .. 70013599]) then
                Counts[DomainGate.DomainOf(Enum::"Message Type ori".FromInteger(Ordinals.Get(Index))).AsInteger() + 1] += 1;
        Assert.AreEqual(28, Counts[1], 'Project operations');
        Assert.AreEqual(22, Counts[2], 'Time sheets');
        Assert.AreEqual(7, Counts[3], 'Time sheet usage');
        Assert.AreEqual(9, Counts[4], 'Field service and van');
        Assert.AreEqual(4, Counts[5], 'Follow-up requests');
        Assert.AreEqual(5, Counts[6], 'Reports and statistics');
    end;

    [Test]
    procedure Issue113_AC1_Wizard_SavesDomainsOnFinish()
    var
        Setup: Record "Projects Setup ori";
        Wizard: TestPage "Projects Setup Wizard ori";
    begin
        // [GIVEN] Every domain is off.
        Library.Initialize();
        Setup.Get();
        Setup."Project Operations" := false;
        Setup."Time Sheets" := false;
        Setup."Time Sheet Usage" := false;
        Setup."Field Service and Van" := false;
        Setup."Follow-up Requests" := false;
        Setup."Reports and Statistics" := false;
        Setup.Modify();
        // [WHEN] The guide turns on Time sheets and Field service, sets a field service value and finishes.
        Wizard.OpenEdit();
        Wizard.NextStep.Invoke();
        Wizard.NextStep.Invoke();
        Wizard.NextStep.Invoke();
        Wizard.TimeSheets.SetValue(true);
        Wizard.FieldServiceAndVan.SetValue(true);
        Wizard.NextStep.Invoke();
        Wizard.RoundingMinutes.SetValue(15);
        Wizard.NextStep.Invoke();
        Wizard.Finish.Invoke();
        // [THEN] The choices are stored for the company and other domains stay off.
        Setup.Get();
        Assert.IsTrue(Setup."Time Sheets", 'Time sheets must be saved');
        Assert.IsTrue(Setup."Field Service and Van", 'Field service must be saved');
        Assert.IsFalse(Setup."Project Operations", 'Untouched domains stay off');
        Assert.AreEqual(15, Setup."Rounding Minutes", 'Field service settings must be saved');
    end;

    [Test]
    procedure Issue113_AC1_Wizard_CancelWritesNothing()
    var
        Setup: Record "Projects Setup ori";
        Wizard: TestPage "Projects Setup Wizard ori";
    begin
        // [GIVEN] Every domain is off.
        Library.Initialize();
        Setup.Get();
        Setup."Project Operations" := false;
        Setup."Time Sheets" := false;
        Setup."Time Sheet Usage" := false;
        Setup."Field Service and Van" := false;
        Setup."Follow-up Requests" := false;
        Setup."Reports and Statistics" := false;
        Setup.Modify();
        // [WHEN] The guide changes a domain but is closed without Finish.
        Wizard.OpenEdit();
        Wizard.NextStep.Invoke();
        Wizard.NextStep.Invoke();
        Wizard.NextStep.Invoke();
        Wizard.ProjectOperations.SetValue(true);
        Wizard.Close();
        // [THEN] Nothing is saved.
        Setup.Get();
        Assert.IsFalse(Setup."Project Operations", 'Closing the guide must not save');
    end;

    [Test]
    procedure Issue113_AC1_Wizard_SkipsFieldServiceStepWhenOff()
    var
        Setup: Record "Projects Setup ori";
        Wizard: TestPage "Projects Setup Wizard ori";
    begin
        Library.Initialize();
        Setup.Get();
        Setup."Project Operations" := false;
        Setup."Time Sheets" := false;
        Setup."Time Sheet Usage" := false;
        Setup."Field Service and Van" := false;
        Setup."Follow-up Requests" := false;
        Setup."Reports and Statistics" := false;
        Setup.Modify();
        Wizard.OpenEdit();
        Wizard.NextStep.Invoke();
        Wizard.NextStep.Invoke();
        Wizard.NextStep.Invoke();
        Wizard.NextStep.Invoke();
        // [THEN] With field service off the guide goes straight to Finish.
        Assert.IsTrue(Wizard.Finish.Visible(), 'Finish must follow Domains when field service is off');
        Assert.IsFalse(Wizard.RoundingMinutes.Visible(), 'Field service step must be skipped');
        Wizard.Close();
    end;

    [Test]
    procedure Issue113_AC1_Wizard_ListedInAssistedSetup()
    var
        GuidedExperience: Codeunit "Guided Experience";
        Registration: Codeunit "Projects Wizard Mgt ori";
    begin
        Registration.Register();
        Assert.IsTrue(GuidedExperience.Exists("Guided Experience Type"::"Assisted Setup", ObjectType::Page, Page::"Projects Setup Wizard ori"), 'The guide must be listed in Assisted Setup');
    end;

    [Test]
    procedure Issue113_AC2_HttpStatus_ReadsOwnSettingWithoutWriting()
    var
        AppSetting: Record "NAV App Setting";
        WizardMgt: Codeunit "Projects Wizard Mgt ori";
        Module: ModuleInfo;
        Expected: Boolean;
        RowExisted: Boolean;
        Enabled: Boolean;
    begin
        // [GIVEN] This app's own HTTP setting, read directly.
        NavApp.GetCurrentModuleInfo(Module);
        RowExisted := AppSetting.Get(Module.Id());
        if RowExisted then
            Expected := AppSetting."Allow HttpClient Requests";
        // [WHEN] The guide reads the HTTP status.
        Assert.IsTrue(WizardMgt.ReadHttpStatus(Enabled), 'An administrator can read the HTTP setting');
        // [THEN] It reports the stored value and creates no setting row (HTTP is enabled in Foundation's wizard).
        Assert.AreEqual(Expected, Enabled, 'The guide must report this app''s Allow HttpClient Requests');
        Assert.AreEqual(RowExisted, AppSetting.Get(Module.Id()), 'Reading the HTTP status must not create a NAV App Setting row');
    end;

    [Test]
    procedure Issue264_HttpStep_NotNeededWhenOff_NoPrompt1033()
    begin
        AssertHttpStep(1033, false, 'Not needed');
    end;

    [Test]
    procedure Issue264_HttpStep_NotNeededWhenOff_NoPrompt1039()
    begin
        AssertHttpStep(1039, false, 'Ekki þörf');
    end;

    [Test]
    procedure Issue264_HttpStep_KeepsEnabledWhenAdministratorEnabledIt1033()
    begin
        AssertHttpStep(1033, true, 'Enabled');
    end;

    [Test]
    procedure Issue264_HttpStep_KeepsEnabledWhenAdministratorEnabledIt1039()
    begin
        AssertHttpStep(1039, true, 'Virkt');
    end;

    local procedure AssertHttpStep(LanguageId: Integer; AllowHttp: Boolean; ExpectedStatus: Text)
    var
        AppSetting: Record "NAV App Setting";
        SavedSetting: Record "NAV App Setting";
        Wizard: TestPage "Projects Setup Wizard ori";
        ProjectsAppId: Guid;
        RowExisted: Boolean;
        SavedLanguage: Integer;
    begin
        // [GIVEN] The app's own HTTP setting is on or off, restored afterwards.
        Library.Initialize();
        Evaluate(ProjectsAppId, 'c847bab7-2525-4ff5-93c4-15512b3be1e5');
        RowExisted := AppSetting.Get(ProjectsAppId);
        if RowExisted then
            SavedSetting := AppSetting
        else begin
            AppSetting.Init();
            AppSetting."App ID" := ProjectsAppId;
            AppSetting.Insert();
        end;
        AppSetting."Allow HttpClient Requests" := AllowHttp;
        AppSetting.Modify();
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [WHEN] The guide shows the HTTP step.
        Wizard.OpenEdit();
        Wizard.NextStep.Invoke();
        // [THEN] It shows the status, offers no enable-HTTP action, and Next continues without changing the setting.
        Assert.AreEqual(ExpectedStatus, Wizard.HttpStatus.Value(), 'HTTP status');
        Assert.IsFalse(Wizard.OpenBifrostSetupWizard.Visible(), 'A not-required app must not prompt to enable HTTP');
        Assert.IsTrue(Wizard.NextStep.Visible(), 'Next must stay available');
        Wizard.NextStep.Invoke();
        Wizard.Close();
        AppSetting.Get(ProjectsAppId);
        Assert.AreEqual(AllowHttp, AppSetting."Allow HttpClient Requests", 'The guide must not change the HTTP setting');
        GlobalLanguage(SavedLanguage);
        if RowExisted then begin
            AppSetting."Allow HttpClient Requests" := SavedSetting."Allow HttpClient Requests";
            AppSetting.Modify();
        end else
            AppSetting.Delete();
    end;

    /// <summary>Issue #197: Visit.Start needs a licensed caller, so the refusal is read through Foundation dispatch.</summary>
    local procedure Dispatch197(MessageType: Enum "Message Type ori") Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        ResponseText: Text;
    begin
        RequestContent.AddText('{}');
        Commit();
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', 'XDOMAIN197', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure AssertDomainRefusal(Domain: Enum "Projects Domain ori"; MessageType: Enum "Message Type ori"; DomainCaption: Text; LanguageId: Integer)
    var
        Setup: Record "Projects Setup ori";
        TempArgument: Record "Message Argument ori" temporary;
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        Impl: Interface "Msg Interface ori";
        EmptyRequest: JsonObject;
        ContentType: Text[100];
        Response: JsonObject;
        ResponseText: Text;
        SavedLanguage: Integer;
        TaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
    begin
        Library.Initialize();
        Setup.Get();
        Setup.SetDomain(Domain, false);
        Setup.Modify();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(EmptyRequest);
        Impl := MessageType;
        Assert.IsFalse(Impl.IsEnabled(), 'A type of a disabled domain must be hidden');
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        case MessageType of
            "Message Type ori"::"Projects.TimeSheet.Get":
                begin
                    RequestContent.AddText('{}');
                    Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', 'XGET222DOMAIN', 'application/json', RequestContent, TaskId, LanguageId, MessageId, ResponseContent, ContentType, ResponseTime);
                    ResponseContent.GetSubText(ResponseText, 1);
                    Response.ReadFrom(ResponseText);
                    TempArgument.SetResponseJson(Response);
                end;
            "Message Type ori"::"Projects.Visit.Start":
                Response := Dispatch197(MessageType);
            else begin
                // #193: handlers require a licensed caller, so the refusal is read through Projects Test Library ori.
                Commit();
                Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
                Response := TempArgument.GetResponseJson();
            end;
        end;
        GlobalLanguage(SavedLanguage);
        Response.WriteTo(ResponseText);
        Assert.AreEqual('PreconditionFailed', Response.GetText('code'), 'A disabled domain must refuse with PreconditionFailed');
        Assert.IsTrue(ResponseText.Contains('nextStep'), 'The refusal must carry a nextStep');
        Assert.IsTrue(ResponseText.Contains(DomainCaption), 'The refusal must name the domain: ' + ResponseText);
        Setup.Get();
        case Domain of
            Domain::ProjectOperations:
                Setup."Project Operations" := true;
            Domain::TimeSheets:
                Setup."Time Sheets" := true;
            Domain::TimeSheetUsage:
                Setup."Time Sheet Usage" := true;
            Domain::FieldService:
                Setup."Field Service and Van" := true;
            Domain::FollowUpRequests:
                Setup."Follow-up Requests" := true;
            Domain::Reports:
                Setup."Reports and Statistics" := true;
        end;
        Setup.Modify();
    end;

    /// <summary>#169 AC2: Full permissions preserve setup access in 1033.</summary>
    [Test]
    procedure Scenario_169_AC2_Full1033()
    begin
        VerifySetupPermissions('BIFROST Full ori', 1033, true);
    end;

    /// <summary>#169 AC2: Full permissions preserve setup access in 1039.</summary>
    [Test]
    procedure Scenario_169_AC2_Full1039()
    begin
        VerifySetupPermissions('BIFROST Full ori', 1039, true);
    end;

    /// <summary>#169 AC2: Read permissions preserve setup access in 1033.</summary>
    [Test]
    procedure Scenario_169_AC2_Read1033()
    begin
        VerifySetupPermissions('BIFROST Read ori', 1033, true);
    end;

    /// <summary>#169 AC2: Read permissions preserve setup access in 1039.</summary>
    [Test]
    procedure Scenario_169_AC2_Read1039()
    begin
        VerifySetupPermissions('BIFROST Read ori', 1039, true);
    end;

    /// <summary>#169 AC2: PageOnly permissions preserve setup access in 1033.</summary>
    [Test]
    procedure Scenario_169_AC2_PageOnly1033()
    begin
        VerifySetupPermissions('', 1033, false);
    end;

    /// <summary>#169 AC2: PageOnly permissions preserve setup access in 1039.</summary>
    [Test]
    procedure Scenario_169_AC2_PageOnly1039()
    begin
        VerifySetupPermissions('', 1039, false);
    end;

    local procedure VerifySetupPermissions(PermissionSetId: Code[20]; LanguageId: Integer; CanOpenSetup: Boolean)
    var
        FoundationSetup: Record "Setup ori";
        Setup: Record "Projects Setup ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        BifrostPage: TestPage "Bifrost ori";
        SetupPage: TestPage "Projects Setup ori";
        SavedLanguage: Integer;
    begin
        // [GIVEN] Identical setup, profile and Foundation; only the caller's role differs.
        FoundationSetup.InsertIfNotExists();
        Setup.InsertIfNotExists();
        Commit();
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('D365 BASIC');
        if PermissionSetId <> '' then
            LowerPermissions.AddPermissionSet(PermissionSetId);
        BifrostPage.OpenView();
        // [WHEN/THEN] Full and Read retain the baseline destination; the page-only caller is refused.
        if CanOpenSetup then begin
            Assert.IsTrue(BifrostPage.ProjectsSetup.Visible(), 'The role retains Projects Setup');
            Assert.IsTrue(BifrostPage.ProjectsSetup.Enabled(), 'The role can invoke Projects Setup');
            SetupPage.Trap();
            BifrostPage.ProjectsSetup.Invoke();
            Assert.IsTrue(SetupPage.Enabled.Visible(), 'The existing setup page opens');
            SetupPage.Close();
        end else
            asserterror BifrostPage.ProjectsSetup.Invoke();
        BifrostPage.Close();
        LowerPermissions.StopLoggingNAVPermissions();
        GlobalLanguage(SavedLanguage);
    end;

    /// <summary>Opens existing setup through the English action without changing settings.</summary>
    [Test]
    procedure EnglishActionOpensExistingSetup()
    begin
        VerifyExistingSetup(1033);
    end;

    /// <summary>Opens existing setup through the Icelandic action without changing settings.</summary>
    [Test]
    procedure IcelandicActionOpensExistingSetup()
    begin
        VerifyExistingSetup(1039);
    end;

    /// <summary>Uses the normal setup page initialization when setup is missing.</summary>
    [Test]
    procedure MissingSetupIsCreatedBySetupPage()
    var
        Setup: Record "Projects Setup ori";
        BifrostPage: TestPage "Bifrost ori";
        SetupPage: TestPage "Projects Setup ori";
    begin
        // [GIVEN] The company has no Projects setup yet.
        Setup.DeleteAll();
        BifrostPage.OpenView();
        SetupPage.Trap();
        // [WHEN] The preserved setup action is invoked.
        BifrostPage.ProjectsSetup.Invoke();
        // [THEN] The normal setup page opens and initializes its singleton.
        Assert.IsTrue(SetupPage.Enabled.Visible(), 'The Projects setup page must open');
        Assert.IsTrue(Setup.Get(), 'The setup page must initialize missing setup');
        Assert.RecordCount(Setup, 1);
        SetupPage.Close();
        BifrostPage.Close();
    end;

    local procedure VerifyExistingSetup(LanguageId: Integer)
    var
        Setup: Record "Projects Setup ori";
        BifrostPage: TestPage "Bifrost ori";
        SetupPage: TestPage "Projects Setup ori";
        SavedLanguage: Integer;
    begin
        // [GIVEN] Existing disabled setup and the requested user language.
        Setup.InsertIfNotExists();
        Setup.Enabled := false;
        Setup.Modify();
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        BifrostPage.OpenView();
        Assert.IsTrue(BifrostPage.ProjectsSetup.Visible(), 'The setup entry must be visible');
        SetupPage.Trap();
        // [WHEN] The action is invoked from the read-only Bifröst page.
        BifrostPage.ProjectsSetup.Invoke();
        // [THEN] The existing setup opens without changing the company switch.
        SetupPage.Enabled.AssertEquals(false);
        SetupPage.Close();
        BifrostPage.Close();
        Setup.Get();
        Assert.IsFalse(Setup.Enabled, 'Opening setup must preserve existing settings');
        GlobalLanguage(SavedLanguage);
    end;

    /// <summary>#305 AC3: a type whose domain is turned off answers PreconditionFailed, and the help of the type lists it once.</summary>
    [Test]
    procedure Issue305_AC3_DomainTurnedOff_RefusalIsInHelp()
    var
        Setup: Record "Projects Setup ori";
        EmptyRequest: JsonObject;
        MessageTypes: List of [Enum "Message Type ori"];
        MessageType: Enum "Message Type ori";
    begin
        Library.Initialize();
        Setup.Get();
        Setup."Project Operations" := false;
        Setup."Time Sheets" := false;
        Setup."Time Sheet Usage" := false;
        Setup."Reports and Statistics" := false;
        Setup.Modify();
        MessageTypes.Add("Message Type ori"::"Projects.Project.Update");
        MessageTypes.Add("Message Type ori"::"Projects.Task.Create");
        MessageTypes.Add("Message Type ori"::"Projects.Task.Update");
        MessageTypes.Add("Message Type ori"::"Projects.Task.CopyFrom");
        MessageTypes.Add("Message Type ori"::"Projects.Task.Indent");
        MessageTypes.Add("Message Type ori"::"Projects.Quote.Send");
        MessageTypes.Add("Message Type ori"::"Projects.PurchaseLine.Link");
        MessageTypes.Add("Message Type ori"::"Projects.ProjectArchive.Get");
        MessageTypes.Add("Message Type ori"::"Projects.Report.Get");
        MessageTypes.Add("Message Type ori"::"Projects.Statistics.Get");
        MessageTypes.Add("Message Type ori"::"Projects.TimeSheet.Get");
        MessageTypes.Add("Message Type ori"::"Projects.TimeSheet.Submit");
        MessageTypes.Add("Message Type ori"::"Projects.TimeSheet.Approve");
        MessageTypes.Add("Message Type ori"::"Projects.TimeSheet.Reject");
        MessageTypes.Add("Message Type ori"::"Projects.TimeSheet.Reopen");
        MessageTypes.Add("Message Type ori"::"Projects.TimeSheet.Archive");
        MessageTypes.Add("Message Type ori"::"Projects.TimeSheet.PreviewPost");
        MessageTypes.Add("Message Type ori"::"Projects.TimeSheet.TransferToJournal");
        foreach MessageType in MessageTypes do
            Library.AssertCallInHelp(MessageType, EmptyRequest, 'PreconditionFailed');
        Library.EnableAllDomains();
    end;

    /// <summary>#342 AC2: the guide still opens from Projects Setup.</summary>
    [Test]
    [HandlerFunctions('GuideHandler342')]
    procedure Issue342_AC2_GuideOpensFromProjectsSetup()
    var
        SetupPage: TestPage "Projects Setup ori";
    begin
        // [GIVEN] The Projects Setup page is open.
        Library.Initialize();
        GuideOpened342 := false;
        SetupPage.OpenEdit();
        // [WHEN] The guide action is chosen.
        SetupPage.SetupWizard.Invoke();
        // [THEN] The guide opens on its first step.
        Assert.IsTrue(GuideOpened342, 'The guide must open from Projects Setup');
        SetupPage.Close();
    end;

    [ModalPageHandler]
    procedure GuideHandler342(var Wizard: TestPage "Projects Setup Wizard ori")
    begin
        GuideOpened342 := Wizard.NextStep.Visible();
    end;

    /// <summary>#342 AC2: the guide is listed in Assisted Setup and finishing it completes the entry.</summary>
    [Test]
    procedure Issue342_AC2_GuideCompletesAssistedSetup()
    var
        GuidedExperience: Codeunit "Guided Experience";
        Registration: Codeunit "Projects Wizard Mgt ori";
        Wizard: TestPage "Projects Setup Wizard ori";
    begin
        // [GIVEN] The guide is listed in Assisted Setup and is not completed.
        Library.Initialize();
        Registration.Register();
        GuidedExperience.ResetAssistedSetup(ObjectType::Page, Page::"Projects Setup Wizard ori");
        Assert.IsFalse(GuidedExperience.IsAssistedSetupComplete(ObjectType::Page, Page::"Projects Setup Wizard ori"), 'The entry must start as not completed');
        // [WHEN] The guide is finished.
        Wizard.OpenEdit();
        while not Wizard.Finish.Visible() do
            Wizard.NextStep.Invoke();
        Wizard.Finish.Invoke();
        // [THEN] The entry is still listed and is completed.
        Assert.IsTrue(GuidedExperience.Exists("Guided Experience Type"::"Assisted Setup", ObjectType::Page, Page::"Projects Setup Wizard ori"), 'The guide must stay listed in Assisted Setup');
        Assert.IsTrue(GuidedExperience.IsAssistedSetupComplete(ObjectType::Page, Page::"Projects Setup Wizard ori"), 'Finish must complete the Assisted Setup entry');
    end;

    /// <summary>#342 AC4: a time sheet administrator opens Technician Setup from the Bifröst page in 1033.</summary>
    [Test]
    procedure Issue342_AC4_TechnicianSetup_Opens1033()
    begin
        VerifyTechnicianSetupAction(1033, 'Technician Setup');
    end;

    /// <summary>#342 AC4: a time sheet administrator opens Technician Setup from the Bifröst page in 1039.</summary>
    [Test]
    procedure Issue342_AC4_TechnicianSetup_Opens1039()
    begin
        VerifyTechnicianSetupAction(1039, 'Uppsetning tæknimanna');
    end;

    /// <summary>#342 AC4: callers without the page right are not offered the actions.</summary>
    [Test]
    procedure Issue342_AC4_ActionsNeedPageRight()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        BifrostPage: TestPage "Bifrost ori";
    begin
        // [GIVEN] A Bifröst reader has no right to Technician Setup.
        StartRole342('BIFROST Read ori', '');
        BifrostPage.OpenView();
        // [THEN] Business Central leaves the action out of the page.
        asserterror BifrostPage.ProjTechnicianSetup.Invoke();
        Assert.ExpectedErrorCode('TestActionNotFound');
        BifrostPage.Close();
        LowerPermissions.StopLoggingNAVPermissions();
        // [GIVEN] A caller without any Bifröst role.
        StartRole342('', '');
        BifrostPage.OpenView();
        // [THEN] The action is not offered.
        asserterror BifrostPage.ProjTechnicianSetup.Invoke();
        Assert.ExpectedErrorCode('TestActionNotFound');
        BifrostPage.Close();
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    local procedure VerifyTechnicianSetupAction(LanguageId: Integer; ExpectedCaption: Text)
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        BifrostPage: TestPage "Bifrost ori";
        TechnicianSetup: TestPage "Proj. Technician Setup ori";
        SavedLanguage: Integer;
    begin
        // [GIVEN] The caller holds the time sheet administrator role.
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        StartRole342('BIFROST Read ori', 'PROJ TS ADMIN ori');
        BifrostPage.OpenView();
        Assert.IsTrue(BifrostPage.ProjTechnicianSetup.Visible(), 'The administrator is offered Technician Setup');
        // [WHEN] The action is chosen.
        TechnicianSetup.Trap();
        BifrostPage.ProjTechnicianSetup.Invoke();
        // [THEN] Technician Setup opens.
        Assert.IsTrue(TechnicianSetup."Van Location Code".Visible(), 'Technician Setup must open');
        Assert.IsTrue(TechnicianSetup.Caption().Contains(ExpectedCaption), 'Page caption: ' + TechnicianSetup.Caption());
        TechnicianSetup.Close();
        BifrostPage.Close();
        LowerPermissions.StopLoggingNAVPermissions();
        GlobalLanguage(SavedLanguage);
    end;

    local procedure StartRole342(FoundationRole: Code[20]; ProjectsRole: Code[20])
    var
        FoundationSetup: Record "Setup ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        FoundationSetup.InsertIfNotExists();
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('D365 BASIC');
        if FoundationRole <> '' then
            LowerPermissions.AddPermissionSet(FoundationRole);
        if ProjectsRole <> '' then
            LowerPermissions.AddPermissionSet(ProjectsRole);
    end;

    /// <summary>#347 AC1: the Bifröst page no longer opens Time Sheet Usage Lines; the setup actions stay.</summary>
    [Test]
    procedure Issue347_AC1_BifrostPageHasNoUsageLines()
    var
        PageAction: Record "Page Action";
    begin
        // [GIVEN] The actions of the Bifröst page, including those added by page extensions.
        PageAction.SetRange("Page ID", Page::"Bifrost ori");
        PageAction.SetRange(Name, 'ProjectsSetup');
        Assert.IsFalse(PageAction.IsEmpty(), 'Projects Setup stays on the Bifröst page');
        PageAction.SetRange(Name, 'ProjTechnicianSetup');
        Assert.IsFalse(PageAction.IsEmpty(), 'Technician Setup stays on the Bifröst page');
        // [THEN] No action of that name, and no action of any name, runs page Time Sheet Usage Lines.
        PageAction.SetRange(Name, 'TimeSheetUsageLines');
        Assert.IsTrue(PageAction.IsEmpty(), 'The action must be gone');
        PageAction.SetRange(Name);
        PageAction.SetRange(RunObjectID, Page::"TS Usage Lines ori");
        Assert.IsTrue(PageAction.IsEmpty(), 'No action on the Bifröst page may run Time Sheet Usage Lines');
    end;

    /// <summary>#347 AC2: each of the three pages opens the usage lines of its own time sheet only, in 1033.</summary>
    [Test]
    procedure Issue347_AC2_UsageLines_OwnSheetOnly1033()
    begin
        VerifyUsageLinesPerSheet(1033, 'Time Sheet Usage Lines');
    end;

    /// <summary>#347 AC2: each of the three pages opens the usage lines of its own time sheet only, in 1039.</summary>
    [Test]
    procedure Issue347_AC2_UsageLines_OwnSheetOnly1039()
    begin
        VerifyUsageLinesPerSheet(1039, 'Notkunarlínur tímaskýrslna');
    end;

    /// <summary>#347 AC3: a time sheet without usage lines opens an empty list on all three pages.</summary>
    [Test]
    procedure Issue347_AC3_UsageLines_EmptySheet()
    var
        Header: Record "Time Sheet Header";
        OtherUsage: Record "TS Usage Line ori";
        Card: TestPage "Time Sheet Card";
        ManagerList: TestPage "Manager Time Sheet List";
        ArchiveCard: TestPage "Time Sheet Archive Card";
        UsageLines: TestPage "TS Usage Lines ori";
        OtherNo: Code[20];
        EmptyNo: Code[20];
        ArchivedNo: Code[20];
    begin
        // [GIVEN] Another time sheet has usage lines; this one and an archived one have none.
        Library.Initialize();
        OtherNo := NewSheet347(true);
        NewUsage347(OtherNo);
        EmptyNo := NewSheet347(false);
        ArchivedNo := NewSheet347(true);
        ArchiveSheet347(ArchivedNo);
        OtherUsage.SetRange("Time Sheet No.", OtherNo);
        Assert.RecordIsNotEmpty(OtherUsage);
        Header.Get(EmptyNo);
        // [WHEN/THEN] The card opens an empty list.
        Card.OpenView();
        Card.GoToRecord(Header);
        UsageLines.Trap();
        Card.UsageLinesori.Invoke();
        Assert.IsFalse(UsageLines.First(), 'Time Sheet Card: no usage lines expected');
        UsageLines.Close();
        Card.Close();
        // [WHEN/THEN] The manager list opens an empty list.
        ManagerList.OpenView();
        ManagerList.GoToRecord(Header);
        UsageLines.Trap();
        ManagerList.UsageLinesori.Invoke();
        Assert.IsFalse(UsageLines.First(), 'Manager Time Sheet List: no usage lines expected');
        UsageLines.Close();
        ManagerList.Close();
        // [WHEN/THEN] The archive card opens an empty list.
        ArchiveCard.OpenView();
        ArchiveCard.Filter.SetFilter("No.", ArchivedNo);
        Assert.AreEqual(ArchivedNo, ArchiveCard."No.".Value(), 'The archived time sheet must be shown');
        UsageLines.Trap();
        ArchiveCard.UsageLinesori.Invoke();
        Assert.IsFalse(UsageLines.First(), 'Time Sheet Archive Card: no usage lines expected');
        UsageLines.Close();
        ArchiveCard.Close();
    end;

    /// <summary>#347 AC4: without the right to page Time Sheet Usage Lines the action is not offered and the pages work.</summary>
    [Test]
    procedure Issue347_AC4_ActionNeedsPageRight()
    var
        Header: Record "Time Sheet Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Card: TestPage "Time Sheet Card";
        ManagerList: TestPage "Manager Time Sheet List";
        ArchiveCard: TestPage "Time Sheet Archive Card";
        SheetNo: Code[20];
        ArchivedNo: Code[20];
    begin
        // [GIVEN] A time sheet and an archived one, and a time sheet administrator without a Bifröst role.
        Library.Initialize();
        SheetNo := NewSheet347(true);
        ArchivedNo := NewSheet347(true);
        ArchiveSheet347(ArchivedNo);
        Header.Get(SheetNo);
        StartRole342('', 'PROJ TS ADMIN ori');
        // [THEN] Each page shows the time sheet and does not offer the action.
        Card.OpenView();
        Card.GoToRecord(Header);
        Assert.AreEqual(SheetNo, Card."No.".Value(), 'Time Sheet Card must show the time sheet');
        asserterror Card.UsageLinesori.Invoke();
        Assert.ExpectedErrorCode('TestActionNotFound');
        Card.Close();
        ManagerList.OpenView();
        ManagerList.GoToRecord(Header);
        Assert.AreEqual(Header."Resource No.", ManagerList."Resource No.".Value(), 'Manager Time Sheet List must show the time sheet');
        asserterror ManagerList.UsageLinesori.Invoke();
        Assert.ExpectedErrorCode('TestActionNotFound');
        ManagerList.Close();
        ArchiveCard.OpenView();
        ArchiveCard.Filter.SetFilter("No.", ArchivedNo);
        Assert.AreEqual(ArchivedNo, ArchiveCard."No.".Value(), 'Time Sheet Archive Card must show the time sheet');
        asserterror ArchiveCard.UsageLinesori.Invoke();
        Assert.ExpectedErrorCode('TestActionNotFound');
        ArchiveCard.Close();
        LowerPermissions.StopLoggingNAVPermissions();
        // [GIVEN] The same user also holds the Bifröst read role.
        StartRole342('BIFROST Read ori', 'PROJ TS ADMIN ori');
        // [THEN] Each page offers the action.
        Card.OpenView();
        Card.GoToRecord(Header);
        Assert.IsTrue(Card.UsageLinesori.Visible(), 'Time Sheet Card must offer Usage Lines');
        Card.Close();
        ManagerList.OpenView();
        ManagerList.GoToRecord(Header);
        Assert.IsTrue(ManagerList.UsageLinesori.Visible(), 'Manager Time Sheet List must offer Usage Lines');
        ManagerList.Close();
        ArchiveCard.OpenView();
        ArchiveCard.Filter.SetFilter("No.", ArchivedNo);
        Assert.IsTrue(ArchiveCard.UsageLinesori.Visible(), 'Time Sheet Archive Card must offer Usage Lines');
        ArchiveCard.Close();
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    local procedure VerifyUsageLinesPerSheet(LanguageId: Integer; ExpectedCaption: Text)
    var
        Header: Record "Time Sheet Header";
        Card: TestPage "Time Sheet Card";
        ManagerList: TestPage "Manager Time Sheet List";
        ArchiveCard: TestPage "Time Sheet Archive Card";
        UsageLines: TestPage "TS Usage Lines ori";
        SheetNo: Code[20];
        ArchivedNo: Code[20];
        SavedLanguage: Integer;
    begin
        // [GIVEN] Two time sheets and one archived time sheet, each with usage lines.
        SavedLanguage := GlobalLanguage();
        Library.Initialize();
        SheetNo := NewSheet347(true);
        ArchivedNo := NewSheet347(true);
        NewUsage347(NewSheet347(true));
        NewUsage347(SheetNo);
        NewUsage347(SheetNo);
        NewUsage347(ArchivedNo);
        ArchiveSheet347(ArchivedNo);
        Header.Get(SheetNo);
        GlobalLanguage(LanguageId);
        // [WHEN/THEN] The card shows the two lines of its sheet.
        Card.OpenView();
        Card.GoToRecord(Header);
        UsageLines.Trap();
        Card.UsageLinesori.Invoke();
        Assert.IsTrue(UsageLines.Caption().Contains(ExpectedCaption), 'Page caption: ' + UsageLines.Caption());
        AssertOnlySheet347(UsageLines, SheetNo, 2);
        Card.Close();
        // [WHEN/THEN] The manager list shows the two lines of the selected sheet.
        ManagerList.OpenView();
        ManagerList.GoToRecord(Header);
        UsageLines.Trap();
        ManagerList.UsageLinesori.Invoke();
        AssertOnlySheet347(UsageLines, SheetNo, 2);
        ManagerList.Close();
        // [WHEN/THEN] The archive card shows the line of the archived sheet.
        ArchiveCard.OpenView();
        ArchiveCard.Filter.SetFilter("No.", ArchivedNo);
        UsageLines.Trap();
        ArchiveCard.UsageLinesori.Invoke();
        AssertOnlySheet347(UsageLines, ArchivedNo, 1);
        ArchiveCard.Close();
        GlobalLanguage(SavedLanguage);
    end;

    local procedure AssertOnlySheet347(var UsageLines: TestPage "TS Usage Lines ori"; SheetNo: Code[20]; ExpectedCount: Integer)
    var
        LineCount: Integer;
    begin
        if UsageLines.First() then
            repeat
                Assert.AreEqual(SheetNo, UsageLines."Time Sheet No.".Value(), 'Only lines of the chosen time sheet');
                LineCount += 1;
            until not UsageLines.Next();
        Assert.AreEqual(ExpectedCount, LineCount, 'Usage lines of time sheet ' + SheetNo);
        UsageLines.Close();
    end;

    /// <summary>A time sheet owned and approved by the test user, with one line.</summary>
    local procedure NewSheet347(WithResourceLine: Boolean) SheetNo: Code[20]
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
    begin
        SheetNo := CopyStr('X347' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(SheetNo));
        Header.Init();
        Header."No." := SheetNo;
        Header."Resource No." := CopyStr(SheetNo, 1, MaxStrLen(Header."Resource No."));
        Header."Starting Date" := WorkDate();
        Header."Ending Date" := WorkDate() + 6;
        Header."Owner User ID" := CopyStr(UserId(), 1, MaxStrLen(Header."Owner User ID"));
        Header."Approver User ID" := CopyStr(UserId(), 1, MaxStrLen(Header."Approver User ID"));
        Header.Insert(false);
        if not WithResourceLine then
            exit;
        Line.Init();
        Line."Time Sheet No." := SheetNo;
        Line."Line No." := 10000;
        Line."Time Sheet Starting Date" := Header."Starting Date";
        Line.Type := Line.Type::Resource;
        Line.Insert(false);
    end;

    local procedure NewUsage347(SheetNo: Code[20])
    var
        Usage: Record "TS Usage Line ori";
    begin
        Usage.Init();
        Usage."Time Sheet No." := SheetNo;
        Usage."Time Sheet Line No." := 10000;
        Usage.Type := Usage.Type::Item;
        Usage.Date := WorkDate();
        Usage.Quantity := 1;
        Usage.Insert(true);
    end;

    local procedure ArchiveSheet347(SheetNo: Code[20])
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        TimeSheetMgt: Codeunit "Time Sheet Management";
    begin
        Line.SetRange("Time Sheet No.", SheetNo);
        Line.ModifyAll(Status, Line.Status::Approved);
        Line.ModifyAll(Posted, true);
        Header.Get(SheetNo);
        TimeSheetMgt.MoveTimeSheetToArchive(Header);
    end;

    /// <summary>Issue #344 AC1, AC3 and AC4: every registered Projects type serves an examples chapter in 1033 and 1039.</summary>
    [Test]
    procedure Issue344_AC3_EveryTypeHasExamples()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Served: JsonObject;
        Names: List of [Text];
        Ordinals: List of [Integer];
        Missing: TextBuilder;
        ExamplesText: Text;
        LanguageId: Integer;
        SavedLanguage: Integer;
        Index: Integer;
        TypeCount: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        Names := Enum::"Message Type ori".Names();
        Ordinals := Enum::"Message Type ori".Ordinals();
        // [WHEN] The served help of every Projects type of this app is read (test fixtures excluded).
        for Index := 1 to Names.Count() do
            if Names.Get(Index).StartsWith('Projects.') and (Ordinals.Get(Index) in [70013400 .. 70013599]) then begin
                TypeCount += 1;
                MessageType := Enum::"Message Type ori".FromInteger(Ordinals.Get(Index));
                foreach LanguageId in Library.SupportedLanguages() do begin
                    GlobalLanguage(LanguageId);
                    Clear(Served);
                    ExamplesText := '';
                    if ContractMgt.GetContract(MessageType, Served) then
                        if Served.Contains('examples') then
                            if Served.GetArray('examples').Count() > 0 then
                                Served.GetArray('examples').WriteTo(ExamplesText);
                    if ExamplesText = '' then
                        Missing.Append(StrSubstNo('%1 (%2) ', Names.Get(Index), LanguageId));
                end;
            end;
        GlobalLanguage(SavedLanguage);
        // [THEN] No type is without an example; the message names the type and the language.
        Assert.IsTrue(TypeCount > 0, 'The loop found the Projects types');
        Assert.AreEqual('', Missing.ToText(), 'Types without an examples chapter');
    end;
}
