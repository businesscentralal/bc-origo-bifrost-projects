namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.Resources.Setup;
using Microsoft.Projects.TimeSheet;
using Microsoft.Foundation.NoSeries;
using Microsoft.Foundation.Period;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Utilities;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Issue #82: technician day/brief queries, strict refusals, compact responses and role isolation.</summary>
codeunit 97184 "Proj. Field Service Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Fixture: Codeunit "Proj. Field Fixture ori";

    /// <summary>AC01: only today's resource visits, with own time, usage, site and nextVisit.</summary>
    [Test]
    procedure AC01_TodayVisits()
    var
        Manifest: JsonObject;
        Response: JsonObject;
        Visit: JsonObject;
    begin
        Manifest := Fixture.Seed(2);
        Response := Execute(false, Request(Manifest, false));
        AssertStatus(Response, 'Success');
        Assert.AreEqual(2, Response.GetArray('visits').Count(), 'Only today, not tomorrow');
        Visit := Response.GetArray('visits').GetObject(0);
        Assert.AreEqual('X1', Visit.GetText('taskNo'), 'Stable task order');
        Assert.AreEqual(4, Visit.GetDecimal('plannedHours'), 'Native plan quantity');
        Assert.AreEqual(1.5, Visit.GetDecimal('loggedHours'), 'Own logged time on requested date');
        Assert.AreEqual(1, Visit.GetInteger('openUsage'), 'Open own usage');
        Assert.AreEqual(Manifest.GetText('timeSheetNo'), Visit.GetText('timeSheetNo'), 'Own sheet');
        Assert.AreEqual(10000, Visit.GetInteger('timeSheetLineNo'), 'Own line');
        Assert.AreEqual('X Site street', Visit.GetObject('address').GetText('address'), 'Project site snapshot');
        Assert.AreEqual('X Site Customer', Visit.GetText('customerName'), 'Project customer snapshot');
        Assert.AreEqual('X1', Response.GetObject('nextVisit').GetText('taskNo'), 'First visit');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>AC02: brief includes positive remaining quantities, own usage/time and stable systemIds.</summary>
    [Test]
    procedure AC02_Brief()
    var
        Project: Record Job;
        Task: Record "Job Task";
        Manifest: JsonObject;
        Response: JsonObject;
    begin
        Manifest := Fixture.Seed(2);
        Response := Execute(true, Request(Manifest, true));
        AssertStatus(Response, 'Success');
        Assert.AreEqual(3, Response.GetObject('planned').GetArray('resources').GetObject(0).GetDecimal('remainingQuantity'), 'Remaining resources');
        Assert.AreEqual(2, Response.GetObject('planned').GetArray('items').GetObject(0).GetDecimal('remainingQuantity'), 'Remaining parts');
        Assert.AreEqual(1.5, Response.GetObject('myTime').GetDecimal('loggedHours'), 'Own task time');
        Assert.AreEqual(1, Response.GetArray('myUsage').Count(), 'Own task usage only');
        Project.Get(Manifest.GetText('projectNo'));
        Task.Get(Project."No.", 'X1');
        Assert.AreEqual(Format(Project.SystemId, 0, 4), Response.GetObject('recordIds').GetText('project'), 'Project systemId');
        Assert.AreEqual(Format(Task.SystemId, 0, 4), Response.GetObject('recordIds').GetText('task'), 'Task systemId');
        Assert.AreEqual(0, Response.GetArray('history').Count(), 'Deferred history');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>AC03: absent week returns a creation suggestion and no writes.</summary>
    [Test]
    procedure AC03_MissingSheet()
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Manifest: JsonObject;
        Response: JsonObject;
        BeforeCount: Integer;
    begin
        Manifest := Fixture.Seed(2);
        Header.Get(Manifest.GetText('timeSheetNo'));
        Header.Delete(false);
        Line.SetRange("Time Sheet No.", Manifest.GetText('timeSheetNo'));
        Line.DeleteAll(false);
        BeforeCount := Header.Count();
        Response := Execute(false, Request(Manifest, false));
        AssertStatus(Response, 'Success');
        Assert.AreEqual('Projects.MyTimeSheet.Create', Response.GetArray('nextSteps').GetObject(0).GetText('type'), 'Suggested creation');
        Assert.AreEqual(Manifest.GetText('resourceNo'), Response.GetArray('nextSteps').GetObject(0).GetObject('parameters').GetText('resourceNo'), 'Ready-made resource');
        Assert.AreEqual(BeforeCount, Header.Count(), 'No sheet written');
        Assert.AreEqual(0, Line.Count(), 'No line written');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>AC03: an existing sheet without the task line offers a ready-made Job line request.</summary>
    [Test]
    procedure AC03_MissingLine()
    var
        Line: Record "Time Sheet Line";
        Manifest: JsonObject;
        Response: JsonObject;
    begin
        Manifest := Fixture.Seed(2);
        Line.Get(Manifest.GetText('timeSheetNo'), 10000);
        Line.Delete(false);
        Response := Execute(true, Request(Manifest, true));
        AssertStatus(Response, 'Success');
        Assert.AreEqual('Projects.MyTimeSheetLine.Set', Response.GetArray('nextSteps').GetObject(0).GetText('type'), 'Suggested task line');
        Assert.AreEqual('Job', Response.GetArray('nextSteps').GetObject(0).GetObject('parameters').GetArray('lines').GetObject(0).GetText('type'), 'Native line type');
        Assert.IsFalse(Line.Get(Manifest.GetText('timeSheetNo'), 10000), 'No line written');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>AC04: required brief identifiers are strict.</summary>
    [Test]
    procedure AC04_MissingTask()
    var
        Data: JsonObject;
    begin
        Data.Add('projectNo', 'XUNKNOWN');
        AssertCode(Execute(true, Data), 'MissingParameter');
    end;

    /// <summary>AC04: invalid dates, value kinds, include/detail and unknown keys return typed refusals.</summary>
    [Test]
    procedure AC04_BadParameters()
    var
        Data: JsonObject;
    begin
        Data.Add('date', '2026-02-30');
        AssertCode(Execute(false, Data), 'InvalidParameterFormat');
        Clear(Data);
        Data.Add('date', 42);
        AssertCode(Execute(false, Data), 'InvalidParameterFormat');
        Clear(Data);
        Data.Add('unexpected', true);
        AssertCode(Execute(false, Data), 'UnknownParameter');
        Clear(Data);
        Data.Add('include', 'items');
        AssertCode(Execute(false, Data), 'InvalidParameterFormat');
        Clear(Data);
        Data.Add('detail', true);
        AssertCode(Execute(false, Data), 'InvalidParameterFormat');
        Clear(Data);
        Data.Add('projectNo', true);
        Data.Add('taskNo', 'X1');
        AssertCode(Execute(true, Data), 'InvalidParameterFormat');
    end;

    /// <summary>#281 AC2, AC4: every detail value other than the text full is a typed, translated refusal in both types.</summary>
    [Test]
    procedure Issue281_AC02_AC04_DetailRefused()
    var
        ObjectValue: JsonObject;
        ArrayValue: JsonArray;
        NullValue: JsonValue;
        Data: JsonObject;
    begin
        ObjectValue.Add('malformed', true);
        ArrayValue.Add('full');
        NullValue.SetValueToNull();
        Data.Add('detail', ObjectValue);
        AssertDetailRefused(Data);
        Clear(ObjectValue);
        Data.Replace('detail', ObjectValue);
        AssertDetailRefused(Data);
        Data.Replace('detail', ArrayValue);
        AssertDetailRefused(Data);
        Data.Replace('detail', 42);
        AssertDetailRefused(Data);
        Data.Replace('detail', true);
        AssertDetailRefused(Data);
        Data.Replace('detail', NullValue);
        AssertDetailRefused(Data);
        Data.Replace('detail', '');
        AssertDetailRefused(Data);
        Data.Replace('detail', 'all');
        AssertDetailRefused(Data);
        Data.Replace('detail', 'Full');
        AssertDetailRefused(Data);
        Data.Replace('detail', 'fuller');
        AssertDetailRefused(Data);
    end;

    /// <summary>#281 AC2: detail full works for the technician role in both types, and that role gets the typed refusal.</summary>
    [Test]
    procedure Issue281_AC02_DetailTechnicianRole()
    var
        Lower: Codeunit "Library - Lower Permissions";
        Malformed: JsonObject;
        Manifest: JsonObject;
        Data: JsonObject;
        Brief: Boolean;
    begin
        Manifest := Fixture.Seed(2);
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Lower.AddPermissionSet('PROJ FIELD TECH ori');
        // As in AC05_TechnicianRole: this role cannot delete the fixture; the test runner's isolation rolls it back.
        foreach Brief in BothTypes() do begin
            Data := Request(Manifest, Brief);
            Data.Add('detail', 'full');
            AssertStatus(Execute(Brief, Data), 'Success');
            Data.Replace('detail', Malformed);
            AssertCode(Execute(Brief, Data), 'InvalidParameterFormat');
        end;
    end;

    /// <summary>#281 AC5 (Architect ruling 27.12.2026): the brief is always complete, so detail does not change it.</summary>
    [Test]
    procedure Issue281_AC05_BriefSameWithDetail()
    var
        Manifest: JsonObject;
        Data: JsonObject;
        Compact: Text;
        Full: Text;
    begin
        Manifest := Fixture.Seed(2);
        Data := Request(Manifest, true);
        AssertStatus(Execute(true, Data), 'Success');
        Execute(true, Data).WriteTo(Compact);
        Data.Add('detail', 'full');
        Execute(true, Data).WriteTo(Full);
        Assert.AreEqual(Compact, Full, 'The brief is the same with and without detail');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>#281 AC3: the help of both types names full as the only allowed value, in both languages.</summary>
    [Test]
    procedure Issue281_AC03_HelpNamesFull()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Library: Codeunit "Projects Test Library ori";
        Contract: JsonObject;
        PreviousLanguage: Integer;
        LanguageId: Integer;
        DayHelp: Text;
        BriefHelp: Text;
    begin
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in Library.SupportedLanguages() do begin
            GlobalLanguage(LanguageId);
            Clear(Contract);
            ContractMgt.GetContract("Message Type ori"::"Projects.MyDay.Get", Contract);
            DayHelp := ParameterHelp(Contract, 'detail');
            Clear(Contract);
            ContractMgt.GetContract("Message Type ori"::"Projects.VisitBrief.Get", Contract);
            BriefHelp := ParameterHelp(Contract, 'detail');
            GlobalLanguage(PreviousLanguage);
            Assert.IsTrue(DayHelp.Contains('only allowed value is full'), 'MyDay help names full: ' + DayHelp);
            Assert.IsTrue(BriefHelp.Contains('only allowed value is full'), 'VisitBrief help names full: ' + BriefHelp);
            Assert.IsTrue(BriefHelp.Contains('no effect') and BriefHelp.Contains('always complete'), 'VisitBrief help says that detail has no effect: ' + BriefHelp);
        end;
    end;

    local procedure AssertDetailRefused(Data: JsonObject)
    var
        Library: Codeunit "Projects Test Library ori";
        MessageType: Enum "Message Type ori";
        Types: List of [Enum "Message Type ori"];
        English: JsonObject;
        Icelandic: JsonObject;
    begin
        Types.AddRange("Message Type ori"::"Projects.MyDay.Get", "Message Type ori"::"Projects.VisitBrief.Get");
        foreach MessageType in Types do begin
            English := Library.DispatchInLanguage(1033, MessageType, Data);
            Icelandic := Library.DispatchInLanguage(1039, MessageType, Data);
            AssertCode(English, 'InvalidParameterFormat');
            AssertCode(Icelandic, 'InvalidParameterFormat');
            Assert.AreEqual('detail', English.GetText('parameter'), 'Refused parameter');
            Assert.AreEqual('detail', Icelandic.GetText('parameter'), 'Refused parameter in Icelandic');
            Assert.AreNotEqual(English.GetText('error'), Icelandic.GetText('error'), 'Translated refusal');
            Assert.AreNotEqual(English.GetText('nextStep'), Icelandic.GetText('nextStep'), 'Translated next step');
            Assert.IsTrue(English.GetText('nextStep').Contains('full') and Icelandic.GetText('nextStep').Contains('full'), 'The next step names full');
        end;
    end;

    local procedure BothTypes() Briefs: List of [Boolean]
    begin
        Briefs.AddRange(false, true);
    end;

    /// <summary>AC04: unknown project/task and foreign resource never return data.</summary>
    [Test]
    procedure AC04_NotFoundAndForeign()
    var
        Resource: Record Resource;
        Manifest: JsonObject;
        Data: JsonObject;
    begin
        Manifest := Fixture.Seed(2);
        Data := Request(Manifest, true);
        Data.Replace('projectNo', 'XUNKNOWN82');
        AssertCode(Execute(true, Data), 'RecordNotFound');
        Data := Request(Manifest, true);
        Data.Replace('taskNo', 'XUNKNOWN82');
        AssertCode(Execute(true, Data), 'RecordNotFound');
        Resource.Get(Manifest.GetText('resourceNo'));
        Resource."Time Sheet Owner User ID" := 'XOTHER82';
        Resource.Modify(false);
        AssertCode(Execute(false, Request(Manifest, false)), 'PermissionDenied');
        AssertCode(Execute(true, Request(Manifest, true)), 'PermissionDenied');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>AC04: no mapping and ambiguous mapping are distinct, deterministic refusals.</summary>
    [Test]
    procedure AC04_OwnerMapping()
    var
        Resource: Record Resource;
        Manifest: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
    begin
        // The test transaction restores pre-existing mappings after this test.
        Resource.SetRange("Time Sheet Owner User ID", CopyStr(UpperCase(UserId()), 1, 50));
        Resource.ModifyAll("Time Sheet Owner User ID", 'XOTHER82', false);
        AssertCode(Execute(false, Data), 'PreconditionFailed');
        Manifest := Fixture.Seed(2);
        AssertStatus(Execute(false, Data), 'Success');
        Second := Fixture.Seed(2);
        AssertCode(Execute(false, Data), 'ConflictingIdentifiers');
        AssertStatus(Execute(false, Request(Manifest, false)), 'Success');
        Fixture.Cleanup(Second);
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>AC05: Read plus technician role runs both queries and owner usage Register/Submit/List, with no journal or planning writes.</summary>
    [Test]
    procedure AC05_TechnicianRole()
    var
        Journal: Record "Job Journal Line";
        Project: Record Job;
        Task: Record "Job Task";
        Planning: Record "Job Planning Line";
        Lower: Codeunit "Library - Lower Permissions";
        UsageMgt: Codeunit "TS Usage Mgt ori";
        Manifest: JsonObject;
        Data: JsonObject;
        Response: JsonObject;
    begin
        Manifest := Fixture.Seed(2);
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Lower.AddPermissionSet('PROJ FIELD TECH ori');
        Assert.IsFalse(Journal.WritePermission(), 'No project journal writes');
        Assert.IsFalse(Project.WritePermission(), 'No project writes');
        Assert.IsFalse(Task.WritePermission(), 'No task writes');
        Assert.IsFalse(Planning.WritePermission(), 'No planning writes');
        AssertStatus(Execute(false, Request(Manifest, false)), 'Success');
        AssertStatus(Execute(true, Request(Manifest, true)), 'Success');
        Assert.IsTrue(UsageMgt.CanUse(1), 'Can register own usage');
        Data.Add('timeSheetNo', Manifest.GetText('timeSheetNo'));
        Data.Add('lineNo', 10000);
        Data.Add('type', 'Resource');
        Data.Add('no', Manifest.GetText('resourceNo'));
        Data.Add('date', Manifest.GetText('date'));
        Data.Add('quantity', 1);
        Data.Add('unitOfMeasure', Manifest.GetText('unit'));
        Response := ExecuteType("Message Type ori"::"Projects.Usage.Register", Data);
        AssertStatus(Response, 'Success');
        Clear(Data);
        Data.Add('timeSheetNo', Manifest.GetText('timeSheetNo'));
        AssertStatus(ExecuteType("Message Type ori"::"Projects.Usage.Submit", Data), 'Success');
        AssertStatus(ExecuteType("Message Type ori"::"Projects.Usage.List", Data), 'Success');
    end;

    /// <summary>AC05: the Foundation read role alone is refused with the technician set in nextStep.</summary>
    [Test]
    procedure AC05_NoRole()
    var
        Lower: Codeunit "Library - Lower Permissions";
        Data: JsonObject;
        Response: JsonObject;
    begin
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Response := Execute(false, Data);
        AssertCode(Response, 'PermissionDenied');
        Assert.IsTrue(Response.GetText('nextStep').Contains('PROJ FIELD TECH ori'), 'Assignable set named');
        AssertCode(Execute(true, Data), 'PermissionDenied');
    end;

    /// <summary>AC07: ten visits fit within 8 KB in the default compact response.</summary>
    [Test]
    procedure AC07_CompactTenVisits()
    var
        Blob: Codeunit "Temp Blob";
        Manifest: JsonObject;
        Response: JsonObject;
        Result: Text;
        Stream: OutStream;
    begin
        Manifest := Fixture.Seed(10);
        Response := Execute(false, Request(Manifest, false));
        AssertStatus(Response, 'Success');
        Assert.AreEqual(10, Response.GetArray('visits').Count(), 'Ten visits');
        Response.WriteTo(Result);
        Blob.CreateOutStream(Stream, TextEncoding::UTF8);
        Stream.WriteText(Result);
        Assert.IsTrue(Blob.Length() < 8192, 'UTF-8 response under 8 KB');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>Boundary: an empty day has a null nextVisit and no side effects.</summary>
    [Test]
    procedure EmptyDay()
    var
        Manifest: JsonObject;
        Data: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        Manifest := Fixture.Seed(2);
        Data := Request(Manifest, false);
        Data.Add('date', Format(Today() + 10, 0, 9));
        Response := Execute(false, Data);
        AssertStatus(Response, 'Success');
        Assert.AreEqual(0, Response.GetArray('visits').Count(), 'No visits');
        Response.Get('nextVisit', Token);
        Assert.IsTrue(Token.AsValue().IsNull(), 'Null nextVisit');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>Include sections are explicit; a completed planned line is omitted from the brief.</summary>
    [Test]
    procedure IncludeItemsAndCompletedPlan()
    var
        Planning: Record "Job Planning Line";
        Manifest: JsonObject;
        Data: JsonObject;
        Response: JsonObject;
        Includes: JsonArray;
    begin
        Manifest := Fixture.Seed(2);
        Data := Request(Manifest, false);
        Includes.Add('items');
        Data.Add('include', Includes);
        Response := Execute(false, Data);
        Assert.AreEqual(1, Response.GetArray('visits').GetObject(0).GetArray('items').Count(), 'Requested items');
        Assert.IsFalse(Response.GetArray('visits').GetObject(0).Contains('address'), 'Address omitted explicitly');
        Planning.Get(Manifest.GetText('projectNo'), 'X1', 20000);
        Planning."Remaining Qty." := 0;
        Planning.Modify(false);
        Response := Execute(true, Request(Manifest, true));
        Assert.AreEqual(0, Response.GetObject('planned').GetArray('items').Count(), 'Consumed item omitted');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>AC08: contracts have required chapters in both LCIDs; chapters remain English.</summary>
    [Test]
    procedure AC08_HelpBothLanguages()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        PreviousLanguage: Integer;
        LanguageId: Integer;
        Languages: List of [Integer];
        MessageType: Enum "Message Type ori";
        Types: List of [Enum "Message Type ori"];
        Result: Text;
    begin
        PreviousLanguage := GlobalLanguage();
        Languages.AddRange(1033, 1039);
        Types.AddRange("Message Type ori"::"Projects.MyDay.Get", "Message Type ori"::"Projects.VisitBrief.Get");
        foreach LanguageId in Languages do begin
            GlobalLanguage(LanguageId);
            foreach MessageType in Types do begin
                Clear(Contract);
                Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), 'Help contract exists');
                Contract.WriteTo(Result);
                Assert.IsTrue(Contract.Contains('parameters') and Contract.Contains('response') and Contract.Contains('errors') and Contract.Contains('effect') and Contract.Contains('examples'), 'Required chapters');
                Assert.IsFalse(LowerCase(Result).Contains('message type'), 'No internal terminology');
                Assert.IsTrue(Result.Contains('Read-only technician self-service'), 'English chapters in both languages');
            end;
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>Identifier boundary values and invalid JSON kinds are rejected without truncation.</summary>
    [Test]
    procedure ParameterBoundaries()
    var
        Data: JsonObject;
        Includes: JsonArray;
        NullValue: JsonValue;
    begin
        Data.Add('resourceNo', 'X123456789012345678901');
        AssertCode(Execute(false, Data), 'InvalidParameterFormat');
        Data.Replace('resourceNo', 'X1234567890123456789');
        AssertCode(Execute(false, Data), 'RecordNotFound');
        Clear(Data);
        NullValue.SetValueToNull();
        Data.Add('resourceNo', NullValue);
        AssertCode(Execute(false, Data), 'InvalidParameterFormat');
        Clear(Data);
        Includes.Add('unknown');
        Data.Add('include', Includes);
        AssertCode(Execute(false, Data), 'InvalidParameterFormat');
    end;

    /// <summary>A historic sheet contributes time but does not hide the missing current-week sheet.</summary>
    [Test]
    procedure HistoricTimeMissingCurrentSheet()
    var
        Header: Record "Time Sheet Header";
        Manifest: JsonObject;
        Response: JsonObject;
    begin
        Manifest := Fixture.Seed(2);
        Header.Get(Manifest.GetText('timeSheetNo'));
        Header."Starting Date" -= 14;
        Header."Ending Date" -= 14;
        Header.Modify(false);
        Response := Execute(true, Request(Manifest, true));
        AssertStatus(Response, 'Success');
        Assert.AreEqual(1.5, Response.GetObject('myTime').GetDecimal('loggedHours'), 'Historic task total retained');
        Assert.AreEqual('Projects.MyTimeSheet.Create', Response.GetArray('nextSteps').GetObject(0).GetText('type'), 'Current sheet still needed');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>#176 AC2: two owned resources and no setup resource: MyDay.Get lists both numbers in No. order.</summary>
    [Test]
    procedure Caller176_MyDayTwoOwned_ListsBoth()
    var
        First: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
    begin
        IsolateCaller();
        First := Fixture.Seed(1);
        Second := Fixture.Seed(1);
        AssertList(Execute(false, Data), First, Second);
        Fixture.Cleanup(Second);
        Fixture.Cleanup(First);
    end;

    /// <summary>#176 AC5: Projects.MyTimeSheet.Create without resourceNo answers ConflictingIdentifiers with the list (was MissingParameter).</summary>
    [Test]
    procedure Caller176_TimeSheetCreateTwoOwned_ListsBoth()
    var
        TempArgument: Record "Message Argument ori" temporary;
        SelfMgt: Codeunit "TS Self Service Mgt ori";
        First: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
    begin
        IsolateCaller();
        First := Fixture.Seed(1);
        Second := Fixture.Seed(1);
        Data.Add('startingDate', Format(CalcDate('<-CW>', WorkDate()), 0, 9));
        NewArgument(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Data);
        SelfMgt.ExecuteMyCreate(TempArgument);
        AssertList(TempArgument.GetResponseJson(), First, Second);
        Fixture.Cleanup(Second);
        Fixture.Cleanup(First);
    end;

    /// <summary>#176 AC5: van stock without resourceNo no longer picks the first owned resource silently.</summary>
    [Test]
    procedure Caller176_VanStockTwoOwned_ListsBoth()
    var
        TempArgument: Record "Message Argument ori" temporary;
        VanMgt: Codeunit "Proj. Van Mgt ori";
        First: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
    begin
        IsolateCaller();
        First := Fixture.Seed(1);
        Second := Fixture.Seed(1);
        NewArgument(TempArgument, "Message Type ori"::"Projects.VanStock.Get", Data);
        VanMgt.ExecuteStock(TempArgument);
        AssertList(TempArgument.GetResponseJson(), First, Second);
        Fixture.Cleanup(Second);
        Fixture.Cleanup(First);
    end;

    /// <summary>#176 AC5: visit and follow-up resolvers share the rule: list on several, the single owned one otherwise.</summary>
    [Test]
    procedure Caller176_VisitAndFollowUpResolvers()
    var
        TempArgument: Record "Message Argument ori" temporary;
        VisitMgt: Codeunit "Proj. Visit Mgt ori";
        FollowUpMgt: Codeunit "Proj. Follow-up Mgt ori";
        First: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
        ResourceNo: Code[20];
    begin
        IsolateCaller();
        First := Fixture.Seed(1);
        NewArgument(TempArgument, "Message Type ori"::"Projects.Visit.Start", Data);
        Assert.IsTrue(VisitMgt.SelectOwnResource(TempArgument, Data, true, 'x', ResourceNo), 'One owned resource is used');
        Assert.AreEqual(First.GetText('resourceNo'), ResourceNo, 'AC4: the single owned resource');
        Second := Fixture.Seed(1);
        NewArgument(TempArgument, "Message Type ori"::"Projects.Visit.Start", Data);
        Assert.IsFalse(VisitMgt.SelectOwnResource(TempArgument, Data, true, 'x', ResourceNo), 'Several owned resources refuse');
        AssertList(TempArgument.GetResponseJson(), First, Second);
        NewArgument(TempArgument, "Message Type ori"::"Projects.Visit.Start", Data);
        Assert.IsFalse(FollowUpMgt.OwnResource(TempArgument, ResourceNo), 'Follow-up list refuses several');
        AssertList(TempArgument.GetResponseJson(), First, Second);
        Fixture.Cleanup(Second);
        Fixture.Cleanup(First);
    end;

    /// <summary>#176 AC1, AC3 and rulings 3-4 through the setup seam: an owned setup resource wins, a foreign one is refused naming the setup, a stale one counts as none.</summary>
    [Test]
    procedure Caller176_SetupResourceRules()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Resource: Record Resource;
        CallerResource: Codeunit "Proj. Caller Resource ori";
        First: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
        ResourceNo: Code[20];
        NoneOwned: Boolean;
    begin
        IsolateCaller();
        First := Fixture.Seed(1);
        Second := Fixture.Seed(1);
        NewArgument(TempArgument, "Message Type ori"::"Projects.MyDay.Get", Data);
        Assert.IsTrue(CallerResource.ResolveOmittedWithSetup(TempArgument, CopyStr(Second.GetText('resourceNo'), 1, 20), true, 'x', ResourceNo, NoneOwned), 'AC1: setup resource');
        Assert.AreEqual(Second.GetText('resourceNo'), ResourceNo, 'AC1: the setup resource is used among two owned');
        // A stale setup Resource No. counts as no setup: several owned resources are listed.
        NewArgument(TempArgument, "Message Type ori"::"Projects.MyDay.Get", Data);
        Assert.IsFalse(CallerResource.ResolveOmittedWithSetup(TempArgument, 'X176NOSUCHRES', true, 'x', ResourceNo, NoneOwned), 'Stale setup');
        AssertList(TempArgument.GetResponseJson(), First, Second);
        // AC3: a setup resource owned by another user is refused and never replaced.
        Resource.Get(Second.GetText('resourceNo'));
        Resource."Time Sheet Owner User ID" := 'XOTHER176';
        Resource.Modify(false);
        NewArgument(TempArgument, "Message Type ori"::"Projects.MyDay.Get", Data);
        Assert.IsFalse(CallerResource.ResolveOmittedWithSetup(TempArgument, Resource."No.", false, 'x', ResourceNo, NoneOwned), 'AC3: foreign setup resource');
        AssertSetupRefusal(TempArgument.GetResponseJson(), Resource."No.");
        Assert.AreEqual('', ResourceNo, 'AC3: nothing resolved');
        // Ruling 3: owned setup resource without time sheets is refused where time sheets are required and accepted otherwise.
        Resource."Time Sheet Owner User ID" := CopyStr(UpperCase(UserId()), 1, 50);
        Resource."Use Time Sheet" := false;
        Resource.Modify(false);
        NewArgument(TempArgument, "Message Type ori"::"Projects.Visit.Start", Data);
        Assert.IsFalse(CallerResource.ResolveOmittedWithSetup(TempArgument, Resource."No.", true, 'x', ResourceNo, NoneOwned), 'Ruling 3: time sheet required');
        AssertSetupRefusal(TempArgument.GetResponseJson(), Resource."No.");
        NewArgument(TempArgument, "Message Type ori"::"Projects.MyDay.Get", Data);
        Assert.IsTrue(CallerResource.ResolveOmittedWithSetup(TempArgument, Resource."No.", false, 'x', ResourceNo, NoneOwned), 'Ruling 3: MyDay accepts it');
        Assert.AreEqual(Resource."No.", ResourceNo, 'Ruling 3: setup resource without time sheets for MyDay');
        // No owned resource at all: no refusal written, the caller keeps its own refusal.
        IsolateCaller();
        NewArgument(TempArgument, "Message Type ori"::"Projects.MyDay.Get", Data);
        Assert.IsFalse(CallerResource.ResolveOmittedWithSetup(TempArgument, '', false, 'x', ResourceNo, NoneOwned), 'No resource');
        Assert.IsTrue(NoneOwned, 'NoneOwned flags the caller-specific refusal');
        Fixture.Cleanup(Second);
        Fixture.Cleanup(First);
    end;

    /// <summary>#294 AC1/AC2: every day-plan step is executable, duplicate plans share a step, distinct tasks keep theirs.</summary>
    [Test]
    procedure Scenario_294_AC1_AC2_DaySteps()
    var
        Manifest: JsonObject;
        Response: JsonObject;
    begin
        // Story #294, AC1/AC2 | Time: Today() matches the fixture visits | Risk: None.
        Manifest := Fixture.Seed(2);
        Remove294Lines(Manifest);
        Duplicate294Planning(Manifest);
        Response := Dispatch294("Message Type ori"::"Projects.MyDay.Get", Request(Manifest, false));
        Assert.AreEqual(3, Response.GetArray('visits').Count(), 'Duplicate planning line stays visible');
        Assert294LineSteps(Response, Manifest, 2);
        Assert294NoSteps(Manifest);
        Fixture.Cleanup(Manifest);
        Commit();
    end;

    /// <summary>#294 AC1/AC2: VisitBrief uses the same executable lines envelope.</summary>
    [Test]
    procedure Scenario_294_AC1_AC2_BriefSteps()
    var
        Manifest: JsonObject;
        Response: JsonObject;
    begin
        // Story #294, AC1/AC2 | Time: Today() selects the current sheet | Risk: None.
        Manifest := Fixture.Seed(1);
        Remove294Lines(Manifest);
        Response := Dispatch294("Message Type ori"::"Projects.VisitBrief.Get", Request(Manifest, true));
        Assert294LineSteps(Response, Manifest, 1);
        Assert294NoSteps(Manifest);
        Fixture.Cleanup(Manifest);
        Commit();
    end;

    /// <summary>#294 AC2 and ruling 2: two visits without a sheet produce one successful create step.</summary>
    [Test]
    procedure Scenario_294_AC2_OneCreateForDay()
    begin
        // Story #294, AC2 | Time: Today(), Monday-first period | Risk: None.
        Check294AccountingPeriod(false, 0, true);
        Check294AccountingPeriod(false, 0, false);
    end;

    /// <summary>#294 AC2: the brief create step respects a non-Monday first weekday.</summary>
    [Test]
    procedure Scenario_294_AC2_BriefCreateWeekday()
    begin
        // Story #294, AC2 | Time: Today(), Sunday-first period | Risk: None.
        Check294AccountingPeriod(true, 6, true);
        Check294AccountingPeriod(true, 6, false);
    end;

    /// <summary>#294 AC2: an empty day has no suggested writes.</summary>
    [Test]
    procedure Scenario_294_AC2_EmptyDay()
    var
        Manifest: JsonObject;
        Data: JsonObject;
        Response: JsonObject;
    begin
        // Story #294, AC2 | Time: fixture plans only Today() and Today()+1 | Risk: None.
        Manifest := Fixture.Seed(1);
        Data := Request(Manifest, false);
        Data.Add('date', Format(Today() + 14, 0, 9));
        Response := Dispatch294("Message Type ori"::"Projects.MyDay.Get", Data);
        AssertStatus(Response, 'Success');
        Assert.AreEqual(0, Response.GetArray('visits').Count(), 'Empty day');
        Assert.AreEqual(0, Response.GetArray('nextSteps').Count(), 'No empty-day writes');
        Fixture.Cleanup(Manifest);
        Commit();
    end;

    /// <summary>#294: seeds an own-tenant fixture for MCP, without changing a product message contract.</summary>
    [Test]
    procedure Mcp294SeedOwnedFixture()
    var
        Resource: Record Resource;
        Manifest: JsonObject;
    begin
        Resource.SetRange(Name, 'X294 MCP next steps');
        Assert.IsTrue(Resource.IsEmpty(), 'Clean the earlier X294 MCP fixture first');
        Manifest := Fixture.Seed(2);
        Remove294Lines(Manifest);
        Duplicate294Planning(Manifest);
        Resource.Get(Manifest.GetText('resourceNo'));
        Resource.Name := 'X294 MCP next steps';
        Resource.Modify(false);
        Commit();
    end;

    /// <summary>#294: removes only this run's synthetic MCP fixture; this is no message type.</summary>
    [Test]
    procedure Mcp294CleanupOwnedFixture()
    var
        Resource: Record Resource;
        Project: Record Job;
        Projects: JsonArray;
        Manifest: JsonObject;
        Index: Integer;
        ProjectNo: Code[20];
    begin
        Resource.SetRange(Name, 'X294 MCP next steps');
        if not Resource.FindFirst() then
            exit;
        // Seed(2) owns exactly three projects; avoid wildcard expansion in a Code filter.
        for Index := 1 to 3 do
            Projects.Add(Resource."No." + Format(Index, 0, 9));
        Manifest.Add('resourceNo', Resource."No.");
        Manifest.Add('projects', Projects);
        Manifest.Add('unit', CopyStr(Resource."No.", 1, 10));
        Fixture.Cleanup(Manifest);
        for Index := 1 to 3 do begin
            ProjectNo := CopyStr(Resource."No." + Format(Index, 0, 9), 1, MaxStrLen(ProjectNo));
            Assert.IsFalse(Project.Get(ProjectNo), 'Owned MCP project removed');
        end;
        Commit();
    end;

    local procedure Remove294Lines(Manifest: JsonObject)
    var
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Resource: Record Resource;
    begin
        Resource.Get(Manifest.GetText('resourceNo'));
        Resource."Time Sheet Approver User ID" := CopyStr(UpperCase(UserId()), 1, MaxStrLen(Resource."Time Sheet Approver User ID"));
        Resource.Modify(false);
        Detail.SetRange("Time Sheet No.", Manifest.GetText('timeSheetNo'));
        Detail.DeleteAll(false);
        Line.SetRange("Time Sheet No.", Manifest.GetText('timeSheetNo'));
        Line.DeleteAll(false);
    end;

    local procedure Duplicate294Planning(Manifest: JsonObject)
    var
        Planning: Record "Job Planning Line";
    begin
        Planning.Get(Manifest.GetText('projectNo'), Manifest.GetText('taskNo'), 10000);
        Planning."Line No." := 30000;
        Planning.Insert(false);
    end;

    local procedure Dispatch294(MessageType: Enum "Message Type ori"; Data: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        NewArgument(TempArgument, MessageType, Data);
        Commit();
        Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure Dispatch294Steps(Response: JsonObject)
    var
        MessageType: Enum "Message Type ori";
        Entry: JsonToken;
        TypeName: Text;
    begin
        foreach Entry in Response.GetArray('nextSteps') do begin
            TypeName := Entry.AsObject().GetText('type');
            Assert.IsTrue(MessageType.Names().Contains(TypeName), 'Registered suggested type');
            MessageType := "Message Type ori".FromInteger(MessageType.Ordinals().Get(MessageType.Names().IndexOf(TypeName)));
            AssertStatus(Dispatch294(MessageType, Entry.AsObject().GetObject('parameters')), 'Success');
        end;
    end;

    local procedure Assert294LineSteps(Response: JsonObject; Manifest: JsonObject; ExpectedCount: Integer)
    var
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Entry: JsonToken;
        Params: JsonObject;
        LineParams: JsonObject;
    begin
        AssertStatus(Response, 'Success');
        Assert.AreEqual(ExpectedCount, Response.GetArray('nextSteps').Count(), 'One step per missing task');
        Line.SetRange("Time Sheet No.", Manifest.GetText('timeSheetNo'));
        Assert.AreEqual(0, Line.Count(), 'Read leaves missing lines absent');
        foreach Entry in Response.GetArray('nextSteps') do begin
            Assert.AreEqual('Projects.MyTimeSheetLine.Set', Entry.AsObject().GetText('type'), 'Line suggestion');
            Params := Entry.AsObject().GetObject('parameters');
            Assert.AreEqual(2, Params.Keys().Count(), 'Only timeSheetNo and lines at top level');
            Assert.AreEqual(Manifest.GetText('timeSheetNo'), Params.GetText('timeSheetNo'), 'Own sheet');
            Assert.AreEqual(1, Params.GetArray('lines').Count(), 'One missing task per step');
            LineParams := Params.GetArray('lines').GetObject(0);
            Assert.AreEqual(3, LineParams.Keys().Count(), 'Only type, projectNo and taskNo; no hours');
            Assert.AreEqual('Job', LineParams.GetText('type'), 'Job line');
        end;
        Dispatch294Steps(Response);
        Assert.AreEqual(ExpectedCount, Line.Count(), 'Each task creates exactly one line');
        foreach Entry in Response.GetArray('nextSteps') do begin
            LineParams := Entry.AsObject().GetObject('parameters').GetArray('lines').GetObject(0);
            Line.SetRange("Job No.", LineParams.GetText('projectNo'));
            Line.SetRange("Job Task No.", LineParams.GetText('taskNo'));
            Assert.AreEqual(1, Line.Count(), 'Correct project and task written');
        end;
        Detail.SetRange("Time Sheet No.", Manifest.GetText('timeSheetNo'));
        Assert.AreEqual(0, Detail.Count(), 'Suggestions never register hours');
    end;

    local procedure Assert294NoSteps(Manifest: JsonObject)
    var
        Response: JsonObject;
    begin
        Response := Dispatch294("Message Type ori"::"Projects.MyDay.Get", Request(Manifest, false));
        AssertStatus(Response, 'Success');
        Assert.AreEqual(0, Response.GetArray('nextSteps').Count(), 'Day has no missing task');
        Response := Dispatch294("Message Type ori"::"Projects.VisitBrief.Get", Request(Manifest, true));
        AssertStatus(Response, 'Success');
        Assert.AreEqual(0, Response.GetArray('nextSteps').Count(), 'Brief has no missing task');
    end;

    local procedure Check294AccountingPeriod(Brief: Boolean; FirstWeekday: Integer; InitiallyClosed: Boolean)
    var
        AccountingPeriod: Record "Accounting Period";
        StartingDate: Date;
        WasClosed: Boolean;
    begin
        StartingDate := Today() - ((Date2DWY(Today(), 1) - FirstWeekday - 1 + 7) mod 7);
        AccountingPeriod.SetFilter("Starting Date", '..%1', StartingDate);
        Assert.IsTrue(AccountingPeriod.FindLast(), 'Accounting period exists for the suggested week');
        WasClosed := AccountingPeriod.Closed;
        AccountingPeriod.Closed := InitiallyClosed;
        AccountingPeriod.Modify(false);
        Missing294Sheet(Brief, FirstWeekday);
        AccountingPeriod.Get(AccountingPeriod."Starting Date");
        Assert.AreEqual(InitiallyClosed, AccountingPeriod.Closed, 'Fixture restores the original period state');
        AccountingPeriod.Closed := WasClosed;
        AccountingPeriod.Modify(false);
        Commit();
    end;

    local procedure Missing294Sheet(Brief: Boolean; FirstWeekday: Integer)
    var
        AccountingPeriod: Record "Accounting Period";
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Resource: Record Resource;
        Setup: Record "Resources Setup";
        SavedSetup: Record "Resources Setup";
        Series: Record "No. Series";
        SeriesLine: Record "No. Series Line";
        Manifest: JsonObject;
        Response: JsonObject;
        Params: JsonObject;
        SetupExisted: Boolean;
        PeriodWasClosed: Boolean;
        StartingDate: Date;
    begin
        Manifest := Fixture.Seed(2);
        Remove294Lines(Manifest);
        Header.Get(Manifest.GetText('timeSheetNo'));
        Header.Delete(false);
        Resource.Get(Manifest.GetText('resourceNo'));
        Resource."Time Sheet Approver User ID" := CopyStr(UpperCase(UserId()), 1, MaxStrLen(Resource."Time Sheet Approver User ID"));
        Resource.Modify(false);
        SetupExisted := Setup.Get();
        SavedSetup := Setup;
        if not SetupExisted then begin
            Setup.Init();
            Setup.Insert(false);
        end;
        Series.Code := CopyStr(Manifest.GetText('unit'), 1, MaxStrLen(Series.Code));
        Series."Default Nos." := true;
        Series.Insert(false);
        SeriesLine."Series Code" := Series.Code;
        SeriesLine."Line No." := 10000;
        SeriesLine."Starting No." := CopyStr(Series.Code + '001', 1, MaxStrLen(SeriesLine."Starting No."));
        SeriesLine."Ending No." := CopyStr(Series.Code + '999', 1, MaxStrLen(SeriesLine."Ending No."));
        SeriesLine."Increment-by No." := 1;
        SeriesLine.Insert(false);
        Setup."Time Sheet Nos." := Series.Code;
        Setup."Time Sheet First Weekday" := FirstWeekday;
        Setup.Modify(false);
        if Brief then
            Response := Dispatch294("Message Type ori"::"Projects.VisitBrief.Get", Request(Manifest, true))
        else
            Response := Dispatch294("Message Type ori"::"Projects.MyDay.Get", Request(Manifest, false));
        AssertStatus(Response, 'Success');
        Assert.AreEqual(1, Response.GetArray('nextSteps').Count(), 'One create step for the week');
        Assert.AreEqual('Projects.MyTimeSheet.Create', Response.GetArray('nextSteps').GetObject(0).GetText('type'), 'Create suggestion');
        Params := Response.GetArray('nextSteps').GetObject(0).GetObject('parameters');
        Evaluate(StartingDate, Params.GetText('startingDate'), 9);
        Assert.AreEqual(FirstWeekday + 1, Date2DWY(StartingDate, 1), 'Configured first weekday');
        Assert.IsTrue((StartingDate <= Today()) and (StartingDate + 6 >= Today()), 'Current week');
        Header.SetRange("Resource No.", Resource."No.");
        Assert.AreEqual(0, Header.Count(), 'Read does not create a sheet');
        // Native sheet creation validates its starting date against the accounting period.
        AccountingPeriod.SetFilter("Starting Date", '..%1', StartingDate);
        Assert.IsTrue(AccountingPeriod.FindLast(), 'Accounting period exists for the suggested week');
        PeriodWasClosed := AccountingPeriod.Closed;
        AccountingPeriod.Closed := false;
        AccountingPeriod.Modify(false);
        Dispatch294Steps(Response);
        Assert.AreEqual(1, Header.Count(), 'Exactly one sheet created');
        Header.FindFirst();
        Line.SetRange("Time Sheet No.", Header."No.");
        Assert.AreEqual(0, Line.Count(), 'Create suggestion does not create hours or lines');
        Header.Delete(false);
        Fixture.Cleanup(Manifest);
        Setup.Get();
        if SetupExisted then begin
            Setup."Time Sheet Nos." := SavedSetup."Time Sheet Nos.";
            Setup."Time Sheet First Weekday" := SavedSetup."Time Sheet First Weekday";
            Setup.Modify(false);
        end else
            Setup.Delete(false);
        SeriesLine.Get(Series.Code, 10000);
        SeriesLine.Delete(false);
        Series.Delete(false);
        AccountingPeriod.Closed := PeriodWasClosed;
        AccountingPeriod.Modify(false);
        Commit();
    end;

    local procedure IsolateCaller()
    var
        Resource: Record Resource;
    begin
        // The test transaction restores pre-existing mappings after the test.
        Resource.SetRange("Time Sheet Owner User ID", CopyStr(UpperCase(UserId()), 1, 50));
        Resource.ModifyAll("Time Sheet Owner User ID", 'XOTHER176', false);
    end;

    local procedure NewArgument(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; Data: JsonObject)
    begin
        TempArgument.Reset();
        TempArgument.DeleteAll(false);
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert(false);
        TempArgument.SetRequestJson(Data);
    end;

    local procedure AssertList(Response: JsonObject; First: JsonObject; Second: JsonObject)
    var
        Low: Text;
        High: Text;
    begin
        Low := First.GetText('resourceNo');
        High := Second.GetText('resourceNo');
        if Low > High then begin
            Low := Second.GetText('resourceNo');
            High := First.GetText('resourceNo');
        end;
        AssertCode(Response, 'ConflictingIdentifiers');
        Assert.AreEqual('resourceNo', Response.GetText('parameter'), 'The refusal names resourceNo');
        Assert.AreEqual(Low + ', ' + High, Response.GetText('expected'), 'AC2: both owned numbers, numbers only, in No. order');
    end;

    local procedure AssertSetupRefusal(Response: JsonObject; SetupNo: Text)
    begin
        AssertCode(Response, 'PermissionDenied');
        Assert.AreEqual('resourceNo', Response.GetText('parameter'), 'The refusal names resourceNo');
        Assert.AreEqual(SetupNo, Response.GetText('received'), 'AC3: received is the setup Resource No.');
    end;

    local procedure Request(Manifest: JsonObject; Brief: Boolean) Data: JsonObject
    begin
        Data.Add('resourceNo', Manifest.GetText('resourceNo'));
        if Brief then begin
            Data.Add('projectNo', Manifest.GetText('projectNo'));
            Data.Add('taskNo', Manifest.GetText('taskNo'));
        end;
    end;

    local procedure Execute(Brief: Boolean; Data: JsonObject): JsonObject
    begin
        if Brief then
            exit(ExecuteType("Message Type ori"::"Projects.VisitBrief.Get", Data));
        exit(ExecuteType("Message Type ori"::"Projects.MyDay.Get", Data));
    end;

    local procedure ExecuteType(MessageType: Enum "Message Type ori"; Data: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        FieldMgt: Codeunit "Proj. Field Service Mgt ori";
        UsageMgt: Codeunit "TS Usage Mgt ori";
    begin
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert(false);
        TempArgument.SetRequestJson(Data);
        // Unit-test the same native entry point as production without fabricating licence state.
        case MessageType of
            "Message Type ori"::"Projects.MyDay.Get":
                FieldMgt.Execute(TempArgument, false);
            "Message Type ori"::"Projects.VisitBrief.Get":
                FieldMgt.Execute(TempArgument, true);
            "Message Type ori"::"Projects.Usage.Register":
                UsageMgt.Execute(TempArgument, 1);
            "Message Type ori"::"Projects.Usage.Submit":
                UsageMgt.Execute(TempArgument, 2);
            "Message Type ori"::"Projects.Usage.List":
                UsageMgt.Execute(TempArgument, 7);
        end;
        exit(TempArgument.GetResponseJson());
    end;

    local procedure AssertStatus(Response: JsonObject; Expected: Text)
    var
        Result: Text;
    begin
        Response.WriteTo(Result);
        Assert.AreEqual(Expected, Response.GetText('status'), Result);
    end;

    local procedure AssertCode(Response: JsonObject; Expected: Text)
    begin
        AssertStatus(Response, 'Error');
        Assert.AreEqual(Expected, Response.GetText('code'), 'Foundation refusal code');
        Assert.IsTrue(Response.GetText('nextStep') <> '', 'Actionable next step');
    end;

    /// <summary>#176 AC1: Projects.MyDay.Get without resourceNo uses the Bifröst user setup resource among two owned resources (seeded through the User Setup editor).</summary>
    [Test]
    procedure Caller176_MyDaySetupResource_Wins()
    var
        First: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
        Response: JsonObject;
        Previous: Code[20];
        CreatedRow: Boolean;
    begin
        IsolateCaller();
        First := Fixture.Seed(1);
        Second := Fixture.Seed(1);
        Caller176SetSetup(CopyStr(Second.GetText('resourceNo'), 1, 20), Previous, CreatedRow);
        Response := Execute(false, Data);
        AssertStatus(Response, 'Success');
        Assert.AreEqual(Second.GetText('resourceNo'), Response.GetObject('technician').GetText('resourceNo'), 'AC1: the setup resource');
        Caller176RestoreSetup(Previous, CreatedRow);
        Fixture.Cleanup(Second);
        Fixture.Cleanup(First);
    end;

    /// <summary>#176 AC3: a setup resource owned by someone else is refused with PermissionDenied naming the setup; no day is read.</summary>
    [Test]
    procedure Caller176_MyDayForeignSetup_Refused()
    var
        First: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
        Response: JsonObject;
        Previous: Code[20];
        CreatedRow: Boolean;
    begin
        IsolateCaller();
        First := Fixture.Seed(1);
        Second := Fixture.Seed(1);
        Caller176SetSetup(CopyStr(Second.GetText('resourceNo'), 1, 20), Previous, CreatedRow);
        Caller176SetOwner(Second.GetText('resourceNo'), 'XOTHER176');
        Response := Execute(false, Data);
        Caller176AssertSetupRefusal(Response, Second.GetText('resourceNo'));
        Assert.IsFalse(Response.Contains('visits'), 'AC3: nothing read');
        Caller176SetOwner(Second.GetText('resourceNo'), Caller176Me());
        Caller176RestoreSetup(Previous, CreatedRow);
        Fixture.Cleanup(Second);
        Fixture.Cleanup(First);
    end;

    /// <summary>#176 ruling 4: a setup Resource No. that names no existing resource counts as no setup; the single owned resource is used.</summary>
    [Test]
    procedure Caller176_MyDayStaleSetup_SingleOwned()
    var
        First: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
        Response: JsonObject;
        Previous: Code[20];
        CreatedRow: Boolean;
    begin
        IsolateCaller();
        First := Fixture.Seed(1);
        Second := Fixture.Seed(1);
        Caller176SetSetup(CopyStr(Second.GetText('resourceNo'), 1, 20), Previous, CreatedRow);
        Fixture.Cleanup(Second);
        Response := Execute(false, Data);
        AssertStatus(Response, 'Success');
        Assert.AreEqual(First.GetText('resourceNo'), Response.GetObject('technician').GetText('resourceNo'), 'Stale setup: the single owned resource');
        Caller176RestoreSetup(Previous, CreatedRow);
        Fixture.Cleanup(First);
    end;

    /// <summary>#176 AC4: an explicit resourceNo wins over a bad setup resource; no setup refusal.</summary>
    [Test]
    procedure Caller176_MyDayExplicitBeatsBadSetup()
    var
        First: JsonObject;
        Second: JsonObject;
        Response: JsonObject;
        Previous: Code[20];
        CreatedRow: Boolean;
    begin
        IsolateCaller();
        First := Fixture.Seed(1);
        Second := Fixture.Seed(1);
        Caller176SetSetup(CopyStr(Second.GetText('resourceNo'), 1, 20), Previous, CreatedRow);
        Caller176SetOwner(Second.GetText('resourceNo'), 'XOTHER176');
        Response := Execute(false, Request(First, false));
        AssertStatus(Response, 'Success');
        Assert.AreEqual(First.GetText('resourceNo'), Response.GetObject('technician').GetText('resourceNo'), 'AC4: the explicit resource');
        Caller176SetOwner(Second.GetText('resourceNo'), Caller176Me());
        Caller176RestoreSetup(Previous, CreatedRow);
        Fixture.Cleanup(Second);
        Fixture.Cleanup(First);
    end;
    /// <summary>#176: seeds the caller's own Bifröst user setup Resource No. through the public TestPage "User Setup Editor ori" (ruling 7838244553 point 1).</summary>
    /// <summary>#176 ruling 8076711446 point 5: the help of the seven types documents both caller-resource refusals and the setup rule, with the next step of the refusal as fix.</summary>
    [Test]
    procedure Caller176_HelpDocumentsRefusals()
    var
        CallerResource: Codeunit "Proj. Caller Resource ori";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        MessageType: Enum "Message Type ori";
        Types: List of [Enum "Message Type ori"];
        Languages: List of [Integer];
        LanguageId: Integer;
        PreviousLanguage: Integer;
        SetupFix: Text;
        ChooseFix: Text;
    begin
        Types.AddRange("Message Type ori"::"Projects.Visit.Start", "Message Type ori"::"Projects.Visit.Stop", "Message Type ori"::"Projects.Visit.Complete",
            "Message Type ori"::"Projects.VisitItem.Register", "Message Type ori"::"Projects.VanStock.Get",
            "Message Type ori"::"Projects.FollowUp.Request", "Message Type ori"::"Projects.FollowUp.List");
        Languages.AddRange(1033, 1039);
        PreviousLanguage := GlobalLanguage();
        // Help chapters are served in English in every language; the refusal itself is translated.
        GlobalLanguage(1033);
        SetupFix := CallerResource.SetupNext();
        ChooseFix := CallerResource.ChooseNext();
        foreach LanguageId in Languages do begin
            GlobalLanguage(LanguageId);
            foreach MessageType in Types do begin
                Clear(Contract);
                Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), 'Help contract exists');
                Assert.AreEqual(1, Caller176CountErrors(Contract, 'PermissionDenied', SetupFix), 'Setup refusal: ' + Format(MessageType));
                Assert.AreEqual(1, Caller176CountErrors(Contract, 'ConflictingIdentifiers', ChooseFix), 'Several resources: ' + Format(MessageType));
                Assert.IsTrue(Caller176ResourceNoHelp(Contract).Contains('Help.WhoAmI.Get'), 'resourceNo states the difference from Help.WhoAmI.Get: ' + Format(MessageType));
            end;
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure Caller176CountErrors(Contract: JsonObject; ErrorCode: Text; Fix: Text) Found: Integer
    var
        Entry: JsonToken;
    begin
        foreach Entry in Contract.GetArray('errors') do
            if (Entry.AsObject().GetText('code') = ErrorCode) and Entry.AsObject().GetText('fix').Contains(Fix) then
                Found += 1;
    end;

    local procedure Caller176ResourceNoHelp(Contract: JsonObject): Text
    begin
        exit(ParameterHelp(Contract, 'resourceNo'));
    end;

    local procedure ParameterHelp(Contract: JsonObject; Name: Text): Text
    var
        Entry: JsonToken;
    begin
        foreach Entry in Contract.GetArray('parameters') do
            if Entry.AsObject().GetText('name') = Name then
                exit(Entry.AsObject().GetText('description'));
    end;

    local procedure Caller176SetSetup(ResourceNo: Code[20]; var Previous: Code[20]; var CreatedRow: Boolean)
    var
        BifrostUserSetup: Record "User Setup ori";
        CallerUserSetup: Codeunit "Caller User Setup ori";
        Editor: TestPage "User Setup Editor ori";
    begin
        Previous := CallerUserSetup.GetCallerResourceNo();
        CreatedRow := not BifrostUserSetup.Get(UserSecurityId());
        if CreatedRow then begin
            BifrostUserSetup.Init();
            BifrostUserSetup."User Security ID" := UserSecurityId();
            BifrostUserSetup.Insert(true);
        end;
        Editor.OpenEdit();
        Editor.GoToRecord(BifrostUserSetup);
        Editor."Resource No.".SetValue(ResourceNo);
        Editor.Close();
        Assert.AreEqual(ResourceNo, CallerUserSetup.GetCallerResourceNo(), 'The editor stores the setup Resource No.');
    end;

    /// <summary>#176: puts the caller's Bifröst user setup back as it was before the test.</summary>
    local procedure Caller176RestoreSetup(Previous: Code[20]; CreatedRow: Boolean)
    var
        BifrostUserSetup: Record "User Setup ori";
        Editor: TestPage "User Setup Editor ori";
    begin
        if not BifrostUserSetup.Get(UserSecurityId()) then
            exit;
        if CreatedRow then begin
            BifrostUserSetup.Delete(false);
            exit;
        end;
        Editor.OpenEdit();
        Editor.GoToRecord(BifrostUserSetup);
        Editor."Resource No.".SetValue(Previous);
        Editor.Close();
    end;

    local procedure Caller176SetOwner(ResourceNo: Text; Owner: Code[50])
    var
        Resource: Record Resource;
    begin
        Resource.Get(ResourceNo);
        Resource."Time Sheet Owner User ID" := Owner;
        Resource.Modify(false);
    end;

    local procedure Caller176Me(): Code[50]
    begin
        exit(CopyStr(UpperCase(UserId()), 1, 50));
    end;

    local procedure Caller176AssertSetupRefusal(Response: JsonObject; SetupNo: Text)
    begin
        Assert.AreEqual('Error', Response.GetText('status'), 'AC3: refused');
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'AC3: PermissionDenied');
        Assert.AreEqual('resourceNo', Response.GetText('parameter'), 'AC3: the refusal names resourceNo');
        Assert.AreEqual(SetupNo, Response.GetText('received'), 'AC3: received is the setup Resource No.');
        Assert.IsTrue(Response.GetText('nextStep') <> '', 'AC3: actionable next step');
    end;

    [Test]
    procedure Scenario_283_AC1_BriefHelp_NativeRefusalAndFields()
    var
        Library: Codeunit "Projects Test Library ori";
        Manifest: JsonObject;
        LanguageId: Integer;
        PreviousLanguage: Integer;
    begin
        // [SCENARIO] #283: VisitBrief.Get documents BusinessCentralError, and its success fields are in the help.
        PreviousLanguage := GlobalLanguage();
        Manifest := Fixture.Seed(2);
        foreach LanguageId in Library.SupportedLanguages() do begin
            GlobalLanguage(LanguageId);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.VisitBrief.Get", Execute(true, Request(Manifest, true)), '');
        end;
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(Library.HelpListsCode("Message Type ori"::"Projects.VisitBrief.Get", 'BusinessCentralError'), 'Native refusal is documented.');
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.VisitBrief.Get");
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>#296: every code and field that MyDay.Get returns is in its help, and MissingParameter stays out.</summary>
    [Test]
    procedure Scenario_296_AC2_MyDayHelp()
    var
        Library: Codeunit "Projects Test Library ori";
        Manifest: JsonObject;
        Data: JsonObject;
    begin
        Manifest := Fixture.Seed(2);
        Library.EnableAllDomains();
        Data := Request(Manifest, false);
        Library.AssertCallInHelp("Message Type ori"::"Projects.MyDay.Get", Data, '');
        Library.AssertCallInHelp("Message Type ori"::"Projects.MyDay.Get", Library.RequestWith(Data, 'detail', '"x"'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.MyDay.Get", Library.RequestWith(Data, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.MyDay.Get", Library.RequestWith(Data, 'resourceNo', '"XDOESNOTEXIST"'), 'RecordNotFound');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.MyDay.Get", Data, '');
        Library.AssertHelpComplete("Message Type ori"::"Projects.MyDay.Get", 'MissingParameter');
        Assert.IsTrue(Library.HelpListsCode("Message Type ori"::"Projects.VisitBrief.Get", 'MissingParameter'), 'VisitBrief.Get keeps MissingParameter.');
        Fixture.Cleanup(Manifest);
    end;
}
