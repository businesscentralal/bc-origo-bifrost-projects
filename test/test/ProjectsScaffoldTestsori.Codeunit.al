namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Setup;
using Microsoft.Sales.Customer;
using System.TestLibraries.Utilities;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using System.Utilities;
using System.Text;

/// <summary>Scaffold AC coverage for setup, registry, discovery, and administrative restrictions.</summary>
codeunit 97100 "Projects Scaffold Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";
        GuardRows: array[100] of RecordRef;
        GuardTables: List of [Integer];
        GuardStartedAt: DateTime;

    [Test]
    procedure Scenario_AC01_MissingSetup_EnabledWithoutInsert()
    var
        Setup: Record "Projects Setup ori";
        Gate: Codeunit "Projects Gate ori";
    begin
        // Story #1, AC01 | Time: no date dependency | Risk: None
        // [GIVEN] The owned company's setup is absent.
        Setup.DeleteAll();
        // [WHEN] Discovery checks the native job table.
        // [THEN] Defaults are enabled without a discovery write.
        Assert.IsTrue(Gate.IsEnabled(Database::Job, true), 'Missing setup should default on');
        Assert.AreEqual(0, Setup.Count(), 'Discovery must not insert setup');
    end;

    [Test]
    procedure Scenario_AC01_DisabledSetup_ReturnsContractError()
    var
        Setup: Record "Projects Setup ori";
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Interface "Msg Interface ori";
        Response: JsonObject;
    begin
        // Story #1, AC01 | Time: no date dependency | Risk: None
        Library.Initialize();
        Setup.Get();
        Setup.Enabled := false;
        Setup.Modify(true);
        TempArgument.Type := "Message Type ori"::"Projects.Project.Create";
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        Impl := "Message Type ori"::"Projects.Project.Create";
        Assert.IsFalse(Impl.IsEnabled(), 'Disabled type should not be advertised as enabled');
        Impl.ExecuteBifrostTask(TempArgument);
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('InvalidParameter', Response.GetText('code'), 'Disabled call should explain the company switch');
    end;

    [Test]
    procedure Scenario_AC01_SetupPageToggle_PersistsSwitch()
    var
        Setup: Record "Projects Setup ori";
        SetupPage: TestPage "Projects Setup ori";
    begin
        // Story #1, AC01 | Time: no date dependency | Risk: None
        Library.Initialize();
        SetupPage.OpenEdit();
        SetupPage.Enabled.SetValue(false);
        SetupPage.Close();
        Setup.Get();
        Assert.IsFalse(Setup.Enabled, 'The user-facing setup switch must persist');
        Setup.InsertIfNotExists();
        Setup.Get();
        Assert.IsFalse(Setup.Enabled, 'Initialization must preserve the administrator choice');
    end;

    [Test]
    procedure Scenario_AC01_GenericSetupWrite_IsRestricted()
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        // Story #1, AC01 | Time: no date dependency | Risk: None
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Projects Setup ori", false), 'Generic writes must not bypass Projects Setup administration');
    end;

    [Test]
    procedure Scenario_AC02_TwentyFourTypes_HaveLocalizedDiscovery()
    var
        Impl: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        MessageType: Enum "Message Type ori";
        Names: List of [Text];
        Ordinals: List of [Integer];
        Name: Text;
        Count: Integer;
        ExpectedTypes: List of [Text];
        OriginalLanguage: Integer;
        English: Text;
    begin
        // Story #1, AC02 | Time: no date dependency | Risk: catalogue grows in later issue families
        Library.Initialize();
        ExpectedTypes.Add('Projects.Project.Create');
        ExpectedTypes.Add('Projects.Project.Update');
        ExpectedTypes.Add('Projects.Task.Create');
        ExpectedTypes.Add('Projects.Task.Update');
        ExpectedTypes.Add('Projects.Task.Indent');
        ExpectedTypes.Add('Projects.Task.CopyFrom');
        ExpectedTypes.Add('Projects.PlanningLine.Create');
        ExpectedTypes.Add('Projects.PlanningLine.Update');
        ExpectedTypes.Add('Projects.PlanningLine.ShiftDates');
        ExpectedTypes.Add('Projects.PlanningLine.CreatePurchaseOrder');
        ExpectedTypes.Add('Projects.PlanningLine.TransferToJournal');
        ExpectedTypes.Add('Projects.Project.Copy');
        ExpectedTypes.Add('Projects.Project.SetStatus');
        ExpectedTypes.Add('Projects.WIP.Get');
        ExpectedTypes.Add('Projects.WIP.Calculate');
        ExpectedTypes.Add('Projects.WIP.Post');
        ExpectedTypes.Add('Projects.WIP.Reverse');
        ExpectedTypes.Add('Projects.Statistics.Get');
        ExpectedTypes.Add('Projects.BudgetVsActual.Get');
        ExpectedTypes.Add('Projects.Usage.Get');
        ExpectedTypes.Add('Projects.Usage.Link');
        ExpectedTypes.Add('Projects.ResourceAllocation.Get');
        ExpectedTypes.Add('Projects.ResourceCapacity.Get');
        ExpectedTypes.Add('Projects.WIPMethod.Get');
        ExpectedTypes.Add('Projects.WIPMethod.Set');
        ExpectedTypes.Add('Projects.Quote.Send');
        ExpectedTypes.Add('Projects.ItemCost.Update');
        ExpectedTypes.Add('Projects.PurchaseLine.Link');
        ExpectedTypes.Add('Projects.ItemUsage.Post');
        ExpectedTypes.Add('Projects.Report.Get');
        ExpectedTypes.Add('Projects.Project.Archive');
        ExpectedTypes.Add('Projects.ProjectArchive.Get');
        ExpectedTypes.Add('Projects.TimeSheet.Create');
        ExpectedTypes.Add('Projects.TimeSheet.Submit');
        ExpectedTypes.Add('Projects.TimeSheet.Approve');
        ExpectedTypes.Add('Projects.TimeSheet.Reject');
        ExpectedTypes.Add('Projects.TimeSheet.Reopen');
        ExpectedTypes.Add('Projects.TimeSheet.Post');
        ExpectedTypes.Add('Projects.TimeSheet.Archive');
        ExpectedTypes.Add('Projects.TimeSheetLine.CreateFromPlanning');
        ExpectedTypes.Add('Projects.TimeSheetLine.CopyFromPrevious');
        ExpectedTypes.Add('Projects.Absence.Register');
        ExpectedTypes.Add('Projects.TimeSheetLine.Set');
        ExpectedTypes.Add('Projects.PendingApproval.Get');
        ExpectedTypes.Add('Projects.MyTimeSheet.Get');
        ExpectedTypes.Add('Projects.MyTimeSheet.Create');
        ExpectedTypes.Add('Projects.MyTimeSheetLine.Set');
        ExpectedTypes.Add('Projects.MyTimeSheet.Submit');
        ExpectedTypes.Add('Projects.TimeSheetApproval.Get');
        ExpectedTypes.Add('Projects.TimeSheetApproval.Approve');
        ExpectedTypes.Add('Projects.TimeSheetApproval.Reject');
        ExpectedTypes.Add('Projects.TimeSheet.Get');
        OriginalLanguage := GlobalLanguage();
        Names := MessageType.Names();
        Ordinals := MessageType.Ordinals();
        Assert.IsFalse(Names.Contains('Projects.PlanningLine.Delete'), 'Planning line delete is not a Projects message type');
        Assert.IsTrue(Names.Contains('Projects.PurchaseLine.Link'), 'Purchase line link must be registered');
        Assert.IsTrue(Names.Contains('Projects.ItemUsage.Post'), 'Item usage post must be registered');
        Assert.IsTrue(Names.Contains('Projects.Project.Archive'), 'Project archive must be registered');
        Assert.IsTrue(Names.Contains('Projects.ProjectArchive.Get'), 'Project archive read must be registered');
        Assert.IsTrue(Names.Contains('Projects.Report.Get'), 'Project report read must be registered');
        Assert.IsTrue(Names.Contains('Projects.Project.Archive'), 'Project archive must be registered');
        Assert.IsTrue(Names.Contains('Projects.ProjectArchive.Get'), 'Project archive read must be registered');
        foreach Name in Names do
            if ((Ordinals.Get(Names.IndexOf(Name)) >= 70013500) and (Ordinals.Get(Names.IndexOf(Name)) <= 70013599)) or (Name = 'Projects.Task.CopyFrom') or (Name = 'Projects.Task.Indent') or (Name = 'Projects.WIP.Reverse') or (Name = 'Projects.PlanningLine.CreatePurchaseOrder') or (Name = 'Projects.PlanningLine.TransferToJournal') then begin
                Assert.IsTrue(ExpectedTypes.Contains(Name), 'Unexpected Projects type in the exact catalogue: ' + Name);
                Assert.AreEqual(3, Name.Split('.').Count(), 'Every owned name has exactly three parts');
                Assert.IsTrue(Name.StartsWith('Projects.'), 'Every owned enum value must use the Projects prefix');
                MessageType := Enum::"Message Type ori".FromInteger(Ordinals.Get(Names.IndexOf(Name)));
                Impl := MessageType;
                Discovery := MessageType;
                GlobalLanguage(1033);
                English := Impl.GetDescription();
                Assert.IsTrue(English <> '', 'English description missing for ' + Name);
                Assert.IsTrue(Discovery.GetKeywords() <> '', 'English keywords missing');
                GlobalLanguage(1039);
                Assert.AreNotEqual(English, Impl.GetDescription(), 'Icelandic description must be translated for ' + Name);
                Assert.IsTrue(Discovery.GetKeywords() <> '', 'Icelandic keywords missing');
                Count += 1;
            end;
        GlobalLanguage(OriginalLanguage);
        Assert.AreEqual(52, Count, 'Catalogue must contain all fifty-two owned Projects types, including Projects.PlanningLine.TransferToJournal');
        Assert.IsFalse(Names.Contains('Projects.PlanningLine.Delete'), 'Unreleased deletion type must not be registered');
    end;

    [Test]
    procedure Scenario_AC02_AllTypes_ExposeValidContract()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Names: List of [Text];
        Ordinals: List of [Integer];
        Name: Text;
        Parameters: JsonToken;
    begin
        // Story #1, AC02 | Time: no date dependency | Risk: None
        Names := MessageType.Names();
        Ordinals := MessageType.Ordinals();
        foreach Name in Names do
            if ((Ordinals.Get(Names.IndexOf(Name)) >= 70013500) and (Ordinals.Get(Names.IndexOf(Name)) <= 70013599)) or (Name = 'Projects.Task.CopyFrom') or (Name = 'Projects.Task.Indent') or (Name = 'Projects.WIP.Reverse') or (Name = 'Projects.PlanningLine.CreatePurchaseOrder') or (Name = 'Projects.PlanningLine.TransferToJournal') then begin
                Assert.IsTrue(Name.StartsWith('Projects.'), 'Every owned enum value must use the Projects prefix');
                Clear(Contract);
                MessageType := Enum::"Message Type ori".FromInteger(Ordinals.Get(Names.IndexOf(Name)));
                Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), 'Contract missing for ' + Name);
                // The moved time-sheet types (#33) keep their own contract tests; some take no parameters.
                if IsMovedTimeSheetType(Name) and not Contract.Get('parameters', Parameters) then
                    continue;
                Assert.IsTrue(Contract.Get('parameters', Parameters), 'Parameter chapter missing for ' + Name);
                Assert.IsTrue(Parameters.AsArray().Count() > 0, 'Project identifier must be declared');
                AssertParameterDescriptions(Parameters.AsArray(), Name + '.');
            end;
    end;
    local procedure IsMovedTimeSheetType(Name: Text): Boolean
    begin
        exit(Name.StartsWith('Projects.TimeSheet') or Name.StartsWith('Projects.Absence.') or (Name = 'Projects.PendingApproval.Get'));
    end;

    local procedure AssertParameterDescriptions(Parameters: JsonArray; Path: Text)
    var
        Parameter: JsonToken;
        Entry: JsonObject;
        Children: JsonToken;
        ParameterPath: Text;
    begin
        foreach Parameter in Parameters do begin
            Entry := Parameter.AsObject();
            ParameterPath := Path + Entry.GetText('name');
            Assert.IsTrue(Entry.GetText('description').Trim() <> '', 'Public help description missing: ' + ParameterPath);
            if Entry.Get('children', Children) then
                AssertParameterDescriptions(Children.AsArray(), ParameterPath + '[].');
        end;
    end;

    [Test]
    procedure Scenario_AC01_RegistryEvent_ExposesOwnSetupPage()
    var
        TempApps: Record "Registered App ori" temporary;
        Registry: Codeunit "App Registry ori";
        ProjectsAppId: Guid;
    begin
        // Story #1, AC01 | Time: no date dependency | Risk: installed app registry only; no license or backend changes
        // [WHEN] Foundation builds the registry through its actual subscriber event.
        Registry.GetApps(TempApps);
        Evaluate(ProjectsAppId, 'c847bab7-2525-4ff5-93c4-15512b3be1e5');
        // [THEN] The Projects module resolves to its own setup guide (#113 AC1).
        Assert.IsTrue(TempApps.Get(ProjectsAppId), 'Projects must register with Foundation');
        Assert.AreEqual('Bifrost Projects', TempApps."App Name", 'Registry must expose this module name');
        Assert.AreEqual(Page::"Projects Setup Wizard ori", TempApps."Setup Page Id", 'Registry must expose the owned setup guide');
    end;

    [Test]
    procedure Issue264_AC1_AC2_AC3_Registry_HttpNotRequired_1033And1039()
    var
        TempApps: Record "Registered App ori" temporary;
        Registry: Codeunit "App Registry ori";
        Languages: List of [Integer];
        ProjectsAppId: Guid;
        LanguageId: Integer;
        SavedLanguage: Integer;
    begin
        // [GIVEN] Projects calls no external service.
        Evaluate(ProjectsAppId, 'c847bab7-2525-4ff5-93c4-15512b3be1e5');
        Languages.Add(1033);
        Languages.Add(1039);
        SavedLanguage := GlobalLanguage();
        foreach LanguageId in Languages do begin
            // [WHEN] Foundation builds the registry in each language.
            GlobalLanguage(LanguageId);
            TempApps.Reset();
            TempApps.DeleteAll();
            Registry.GetApps(TempApps);
            // [THEN] Projects is registered as not needing outbound HTTP.
            Assert.IsTrue(TempApps.Get(ProjectsAppId), 'Projects must register with Foundation');
            Assert.IsFalse(TempApps."Http Required", 'Projects must register HttpRequired = false in ' + Format(LanguageId));
        end;
        GlobalLanguage(SavedLanguage);
    end;

    [Test]
    procedure Scenario_Issue31_RegistryEvent_WithoutProjectsRole_DoesNotFailAndListsProjects()
    var
        TempApps: Record "Registered App ori" temporary;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Registry: Codeunit "App Registry ori";
        ProjectsAppId: Guid;
    begin
        // Story #31 AC02 | Time: no date dependency | Risk: installed app registry only; no license or backend changes
        // [GIVEN] The caller has only the read role and no Projects permission set.
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        // [WHEN] Foundation builds the registry, raising OnRegisterApps for the Projects subscriber.
        Registry.GetApps(TempApps);
        // [THEN] No permission error occurs and Projects is listed.
        Evaluate(ProjectsAppId, 'c847bab7-2525-4ff5-93c4-15512b3be1e5');
        Assert.IsTrue(TempApps.Get(ProjectsAppId), 'Projects must register for a user without a Projects role');
    end;


    [Test]
    procedure Scenario_AC02_226_FollowUp87_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.FollowUp87.Seed", 1033);
        GuardDirect("Message Type ori"::"Test.FollowUp87.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_FollowUp87_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.FollowUp87.Seed", 1033);
        GuardDispatcher("Message Type ori"::"Test.FollowUp87.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_Field82_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.Field82.Seed", 1033);
        GuardDirect("Message Type ori"::"Test.Field82.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_Field82_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.Field82.Seed", 1033);
        GuardDispatcher("Message Type ori"::"Test.Field82.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_PlanJournal81_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.PlanJournal81.Seed", 1033);
        GuardDirect("Message Type ori"::"Test.PlanJournal81.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_PlanJournal81_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.PlanJournal81.Seed", 1033);
        GuardDispatcher("Message Type ori"::"Test.PlanJournal81.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_PlanPurchase74_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.PlanPurchase74.Seed", 1033);
        GuardDirect("Message Type ori"::"Test.PlanPurchase74.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_PlanPurchase74_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.PlanPurchase74.Seed", 1033);
        GuardDispatcher("Message Type ori"::"Test.PlanPurchase74.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_TaskCopy79_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.TaskCopy79.Seed", 1033);
        GuardDirect("Message Type ori"::"Test.TaskCopy79.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_TaskCopy79_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.TaskCopy79.Seed", 1033);
        GuardDispatcher("Message Type ori"::"Test.TaskCopy79.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_Visit86_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.Visit86.Seed", 1033);
        GuardDirect("Message Type ori"::"Test.Visit86.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_Visit86_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.Visit86.Seed", 1033);
        GuardDispatcher("Message Type ori"::"Test.Visit86.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_WIP75_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.WIP75.Seed", 1033);
        GuardDirect("Message Type ori"::"Test.WIP75.Seed", 1039);
    end;

    [Test]
    [HandlerFunctions('DeclineDimensionUpdate')]
    procedure Scenario_AC02_226_WIP75_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.WIP75.Seed", 1033);
        GuardDispatcher("Message Type ori"::"Test.WIP75.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_PendingSeed_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.PendingFixture.Seed", 1033);
        GuardDirect("Message Type ori"::"Test.PendingFixture.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_PendingSeed_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.PendingFixture.Seed", 1033);
        GuardDispatcher("Message Type ori"::"Test.PendingFixture.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_PendingCleanup_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.PendingFixture.Cleanup", 1033);
        GuardDirect("Message Type ori"::"Test.PendingFixture.Cleanup", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_PendingCleanup_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.PendingFixture.Cleanup", 1033);
        GuardDispatcher("Message Type ori"::"Test.PendingFixture.Cleanup", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_SelfServiceSeed_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.SelfServiceFixture.Seed", 1033);
        GuardDirect("Message Type ori"::"Test.SelfServiceFixture.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_SelfServiceSeed_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.SelfServiceFixture.Seed", 1033);
        GuardDispatcher("Message Type ori"::"Test.SelfServiceFixture.Seed", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_SelfServiceCleanup_Direct()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDirect("Message Type ori"::"Test.SelfServiceFixture.Cleanup", 1033);
        GuardDirect("Message Type ori"::"Test.SelfServiceFixture.Cleanup", 1039);
    end;

    [Test]
    procedure Scenario_AC02_226_SelfServiceCleanup_Dispatcher()
    begin
        // Story #226, AC1/AC2/AC3 | Time: fixture Today/WorkDate preserved | Risk: owned CRONUS data only
        GuardDispatcher("Message Type ori"::"Test.SelfServiceFixture.Cleanup", 1033);
        GuardDispatcher("Message Type ori"::"Test.SelfServiceFixture.Cleanup", 1039);
    end;

    /// <summary>Preserves owned WIP dimensions without updating unrelated lines.</summary>
    [ConfirmHandler]
    procedure DeclineDimensionUpdate(Question: Text[1024]; var Reply: Boolean)
    begin
        Reply := false;
    end;

    local procedure GuardDirect(MessageType: Enum "Message Type ori"; LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Pending: Codeunit "TS Pending Fixture ori";
        SelfService: Codeunit "TS Self Service Fixture ori";
        FollowUp: Codeunit "Proj. Follow-up Fixture ori";
        Handler: Interface "Msg Interface ori";
        Manifest: JsonObject;
        PreviousLanguage: Integer;
        PreviousDate: Date;
        BeforeState: Text;
    begin
        PreviousLanguage := GlobalLanguage();
        PreviousDate := WorkDate();
        GlobalLanguage(LanguageId);
        // Baseline is committed before the rejected call: cleanup handlers have owned rows to preserve.
        // Rows an earlier interrupted run left behind go first, so GuardRestore does not bring them back (#268).
        SelfService.Cleanup();
        Pending.Cleanup();
        GuardCapture();
        Pending.Seed();
        SelfService.Seed();
        Manifest := FollowUp.Seed();
        Commit();
        BeforeState := GuardState();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        Handler := TempArgument.GetMessageTypeInterface();
        asserterror Handler.ExecuteBifrostTask(TempArgument);
        Assert.AreEqual(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'), GetLastErrorText(), 'Foundation must refuse the untrusted caller before fixture work');
        Assert.IsTrue(BeforeState = GuardState(), 'Rejected fixture call preserves all relevant stored fields, rows and staging bytes');
        FollowUp.Cleanup(Manifest);
        SelfService.Cleanup();
        Pending.Cleanup();
        GuardRestore();
        WorkDate(PreviousDate);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure GuardDispatcher(MessageType: Enum "Message Type ori"; LanguageId: Integer)
    var
        Pending: Codeunit "TS Pending Fixture ori";
        SelfService: Codeunit "TS Self Service Fixture ori";
        FollowUp: Codeunit "Proj. Follow-up Fixture ori";
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseText: Text;
        ContentType: Text[100];
        MessageId: Guid;
        TaskId: Guid;
        ResponseTime: Duration;
        Response: JsonObject;
        Manifest: JsonObject;
        PreviousLanguage: Integer;
        PreviousDate: Date;
        BeforeState: Text;
    begin
        PreviousLanguage := GlobalLanguage();
        PreviousDate := WorkDate();
        GlobalLanguage(LanguageId);
        // Rows an earlier interrupted run left behind go first, so GuardRestore does not bring them back (#268).
        SelfService.Cleanup();
        Pending.Cleanup();
        GuardCapture();
        if MessageType = MessageType::"Test.PendingFixture.Cleanup" then
            Pending.Seed();
        if MessageType = MessageType::"Test.SelfServiceFixture.Cleanup" then
            SelfService.Seed();
        Commit();
        BeforeState := GuardState();
        RequestContent.AddText('{}');
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', 'XPROJECTS226', 'application/json', RequestContent, TaskId, LanguageId, MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
        Library.AssertStatus(Response, 'Success');
        GuardAssertEffect(MessageType, Response);
        Assert.IsFalse(BeforeState = GuardState(), 'Dispatcher must perform the real seed or cleanup effect');
        if MessageType = MessageType::"Test.FollowUp87.Seed" then begin
            Manifest := Response;
            FollowUp.Cleanup(Manifest);
        end;
        GuardRestore();
        WorkDate(PreviousDate);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure GuardAssertEffect(MessageType: Enum "Message Type ori"; Response: JsonObject)
    var
        Project: Record Job;
        Header: Record "Time Sheet Header";
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        case MessageType of
            MessageType::"Test.FollowUp87.Seed":
                Assert.IsTrue(Project.Get(Response.GetText('projectNo')), 'Dispatcher created the returned project');
            MessageType::"Test.Field82.Seed":
                Assert.IsTrue(Project.Get(Response.GetText('projectNo')), 'Dispatcher created the returned project');
            MessageType::"Test.PlanJournal81.Seed":
                Assert.IsTrue(Project.Get(Response.GetText('projectNo')), 'Dispatcher created the returned project');
            MessageType::"Test.PlanPurchase74.Seed":
                Assert.IsTrue(Project.Get(Response.GetText('projectNo')), 'Dispatcher created the returned project');
            MessageType::"Test.TaskCopy79.Seed":
                Assert.IsTrue(Project.Get(Response.GetText('sourceProjectNo')), 'Dispatcher created the returned project');
            MessageType::"Test.Visit86.Seed":
                Assert.IsTrue(Visit.Get(Response.GetInteger('visitId')), 'Dispatcher created the visit');
            MessageType::"Test.WIP75.Seed":
                begin
                    Request := Response.GetObject('request');
                    Assert.IsTrue(Project.Get(Request.GetText('projectNo')), 'Dispatcher created the WIP project');
                end;
            MessageType::"Test.PendingFixture.Seed":
                Assert.IsTrue(Header.Get('TS62-A'), 'Dispatcher applied the expected time sheet fixture effect');
            MessageType::"Test.PendingFixture.Cleanup":
                Assert.IsFalse(Header.Get('TS62-A'), 'Dispatcher applied the expected time sheet fixture effect');
            MessageType::"Test.SelfServiceFixture.Seed":
                Assert.IsTrue(Header.Get('X38M-OWN1'), 'Dispatcher applied the expected time sheet fixture effect');
            MessageType::"Test.SelfServiceFixture.Cleanup":
                Assert.IsFalse(Header.Get('X38M-OWN1'), 'Dispatcher applied the expected time sheet fixture effect');
        end;
    end;

    local procedure GuardCapture()
    var
        Current: RecordRef;
        Index: Integer;
        TableId: Integer;
    begin
        GuardStartedAt := CurrentDateTime();
        Clear(GuardTables);
        Clear(GuardRows);
        GuardTables.Add(15); // G/L Account
        GuardTables.Add(17); // G/L Entry
        GuardTables.Add(18); // Customer
        GuardTables.Add(23); // Vendor
        GuardTables.Add(27); // Item
        GuardTables.Add(32); // Item Ledger Entry
        GuardTables.Add(38); // Purchase Header
        GuardTables.Add(39); // Purchase Line
        GuardTables.Add(45); // G/L Register
        GuardTables.Add(46); // Item Register
        GuardTables.Add(83); // Item Journal Line
        GuardTables.Add(91); // User Setup posting-date windows used by WIP fixtures
        GuardTables.Add(93); // Vendor Posting Group
        GuardTables.Add(94); // Inventory Posting Group
        GuardTables.Add(98); // General Ledger Setup
        GuardTables.Add(112); // Sales Invoice Header
        GuardTables.Add(113); // Sales Invoice Line
        GuardTables.Add(156); // Resource
        GuardTables.Add(167); // Job
        GuardTables.Add(169); // Job Ledger Entry
        GuardTables.Add(203); // Res. Ledger Entry
        GuardTables.Add(204); // Unit of Measure
        GuardTables.Add(205); // Resource Unit of Measure
        GuardTables.Add(208); // Job Posting Group
        GuardTables.Add(209); // Job Journal Template
        GuardTables.Add(237); // Job Journal Batch
        GuardTables.Add(240); // Resource Register
        GuardTables.Add(241); // Job Register
        GuardTables.Add(250); // Gen. Business Posting Group
        GuardTables.Add(251); // Gen. Product Posting Group
        GuardTables.Add(252); // General Posting Setup
        GuardTables.Add(308); // No. Series
        GuardTables.Add(309); // No. Series Line
        GuardTables.Add(312); // Purchases & Payables Setup
        GuardTables.Add(315); // Jobs Setup
        GuardTables.Add(323); // VAT Business Posting Group
        GuardTables.Add(324); // VAT Product Posting Group
        GuardTables.Add(325); // VAT Posting Setup
        GuardTables.Add(339); // Item Application Entry created by stocked-item fixture
        GuardTables.Add(348); // Dimension
        GuardTables.Add(349); // Dimension Value
        GuardTables.Add(352); // Default Dimension
        GuardTables.Add(356); // Dim. Value per Account
        GuardTables.Add(480); // Dimension Set Entry
        GuardTables.Add(481); // Dimension Set Tree Node
        GuardTables.Add(950); // Time Sheet Header
        GuardTables.Add(951); // Time Sheet Line
        GuardTables.Add(952); // Time Sheet Detail
        GuardTables.Add(953); // Time Sheet Comment Line
        GuardTables.Add(1001); // Job Task
        GuardTables.Add(1002); // Job Task Dimension
        GuardTables.Add(1003); // Job Planning Line
        GuardTables.Add(1006); // Job WIP Method
        GuardTables.Add(5050); // Contact
        GuardTables.Add(5404); // Item Unit of Measure
        GuardTables.Add(5802); // Value Entry
        GuardTables.Add(5811); // Post Value Entry to G/L created with Value Entry
        GuardTables.Add(5813); // Inventory Posting Setup
        GuardTables.Add(5814); // Inventory Period
        GuardTables.Add(10078382); // Blob Staging ori
        GuardTables.Add(70013400); // TS Usage Line ori
        GuardTables.Add(70013433); // Proj. Field Visit ori
        GuardTables.Add(70013444); // Proj. Follow-up Request ori
        GuardTables.Add(70013445); // Proj. Follow-up Req. Line ori
        GuardTables.Add(70013500); // Projects Setup ori
        foreach TableId in GuardTables do begin
            Index += 1;
            GuardRows[Index].Open(TableId, true);
            Current.Open(TableId);
            GuardExistingScope(Current);
            if Current.FindSet() then
                repeat
                    GuardCopyFields(Current, GuardRows[Index]);
                    GuardRows[Index].Insert(false, true);
                until Current.Next() = 0;
            Current.Close();
        end;
    end;

    local procedure GuardExistingScope(var Current: RecordRef)
    var
        SystemIdField: FieldRef;
        EmptyId: Guid;
    begin
        // Only existing rows the fixture libraries can modify/delete. Fresh GUID-keyed
        // inserts are tracked separately by creation time in this isolated test session.
        case Current.Number of
            91:
                GuardFilter(Current, 'User ID', UserId());
            98, 312, 315, 70013500:
                ; // Singleton setup rows only.
            156:
                GuardFilter(Current, 'Time Sheet Owner User ID', UserId());
            950:
                GuardFilter(Current, 'No.', 'TS62-A|TS62-B|X38M-OWN1|X38M-Q1|X38M-FOR');
            951, 952:
                GuardFilter(Current, 'Time Sheet No.', 'TS62-A|TS62-B|X38M-OWN1|X38M-Q1|X38M-FOR');
            953:
                GuardFilter(Current, 'No.', 'TS62-A|TS62-B|X38M-OWN1|X38M-Q1|X38M-FOR');
            352:
                begin
                    GuardFilter(Current, 'Table ID', '167');
                    GuardFilter(Current, 'No.', '');
                end;
            356, 1002:
                GuardFilter(Current, 'Dimension Code', 'XWIP*');
            else begin
                SystemIdField := Current.Field(2000000000);
                SystemIdField.SetRange(EmptyId);
            end;
        end;
    end;

    local procedure GuardFilter(var Current: RecordRef; FieldName: Text; FilterText: Text)
    var
        Field: FieldRef;
        Index: Integer;
    begin
        for Index := 1 to Current.FieldCount() do begin
            Field := Current.FieldIndex(Index);
            if Field.Name = FieldName then begin
                if FilterText = '' then
                    Field.SetRange('')
                else
                    Field.SetFilter(FilterText);
                exit;
            end;
        end;
        Error('Snapshot field %1 is missing from table %2.', FieldName, Current.Number);
    end;

    local procedure GuardNewScope(var Current: RecordRef)
    var
        Field: FieldRef;
    begin
        // Calls are sequential on the worker-owned tenant. Never enumerate or delete
        // earlier X-prefixed rows: only rows created during this fixture call qualify.
        Field := Current.Field(2000000001); // SystemCreatedAt
        Field.SetFilter('>=%1', GuardStartedAt);
        Field := Current.Field(2000000002); // SystemCreatedBy
        Field.SetRange(UserSecurityId());
    end;

    local procedure GuardCopyFields(var Source: RecordRef; var Target: RecordRef)
    var
        Blob: Codeunit "Temp Blob";
        SourceField: FieldRef;
        TargetField: FieldRef;
        FieldIndex: Integer;
    begin
        Target.Init();
        for FieldIndex := 1 to Source.FieldCount() do begin
            SourceField := Source.FieldIndex(FieldIndex);
            TargetField := Target.Field(SourceField.Number);
            if SourceField.Class = FieldClass::Normal then
                if SourceField.Type = FieldType::Blob then begin
                    SourceField.CalcField();
                    Blob.FromFieldRef(SourceField);
                    Blob.ToFieldRef(TargetField);
                end else
                    TargetField.Value := SourceField.Value;
        end;
    end;

    local procedure GuardState() State: Text
    var
        Current: RecordRef;
        TableId: Integer;
        Index: Integer;
        Row: JsonObject;
        Rows: JsonArray;
    begin
        foreach TableId in GuardTables do begin
            Index += 1;
            Current.Open(TableId);
            GuardRows[Index].Reset();
            if GuardRows[Index].FindSet() then
                repeat
                    if Current.Get(GuardRows[Index].RecordId()) then
                        Rows.Add(GuardRow(Current))
                    else begin
                        Clear(Row);
                        Row.Add('missing', Format(GuardRows[Index].RecordId()));
                        Rows.Add(Row);
                    end;
                until GuardRows[Index].Next() = 0;
            GuardNewScope(Current);
            if Current.FindSet() then
                repeat
                    Row := GuardRow(Current);
                    Rows.Add(Row);
                until Current.Next() = 0;
            Current.Close();
        end;
        Rows.WriteTo(State);
    end;

    local procedure GuardRow(var Current: RecordRef) Row: JsonObject
    var
        Blob: Codeunit "Temp Blob";
        Base64: Codeunit "Base64 Convert";
        Field: FieldRef;
        Input: InStream;
        FieldIndex: Integer;
    begin
        Clear(Row);
        Row.Add('table', Current.Number);
        for FieldIndex := 1 to Current.FieldCount() do begin
            Field := Current.FieldIndex(FieldIndex);
            if (Field.Class = FieldClass::Normal) and (Field.Number <= 2000000000) then
                if Field.Type = FieldType::Blob then begin
                    Field.CalcField();
                    Blob.FromFieldRef(Field);
                    Blob.CreateInStream(Input);
                    Row.Add(Format(Field.Number, 0, 9), Base64.ToBase64(Input));
                end else
                    Row.Add(Format(Field.Number, 0, 9), Format(Field.Value, 0, 9));
        end;
    end;

    local procedure GuardRowText(var Current: RecordRef) Result: Text
    var
        Row: JsonObject;
    begin
        // Temporary copies retain SystemId, while the platform owns audit timestamps.
        Row := GuardRow(Current);
        Row.WriteTo(Result);
    end;

    local procedure GuardRestore()
    var
        Current: RecordRef;
        Existing: RecordRef;
        Index: Integer;
        TableId: Integer;
    begin
        // Restore only selected baseline keys and remove this call's new records.
        // No whole-table snapshot or broad X-prefix cleanup is permitted.
        foreach TableId in GuardTables do begin
            Index += 1;
            Current.Open(TableId);
            GuardNewScope(Current);
            if Current.FindSet() then
                repeat
                    if not GuardRows[Index].Get(Current.RecordId()) then
                        Current.Delete(false);
                until Current.Next() = 0;
            Current.Close();
            Existing.Open(TableId);
            GuardRows[Index].Reset();
            if GuardRows[Index].FindSet() then
                repeat
                    if Existing.Get(GuardRows[Index].RecordId()) then begin
                        if GuardRowText(GuardRows[Index]) <> GuardRowText(Existing) then begin
                            GuardCopyFields(GuardRows[Index], Existing);
                            Existing.Modify(false);
                        end;
                    end else begin
                        GuardCopyFields(GuardRows[Index], Existing);
                        Existing.Insert(false, true);
                    end;
                until GuardRows[Index].Next() = 0;
            Existing.Close();
            GuardRows[Index].Close();
        end;
        Commit();
    end;
}
