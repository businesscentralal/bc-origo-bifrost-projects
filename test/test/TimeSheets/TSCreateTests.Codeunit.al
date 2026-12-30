namespace Origo.Bifrost.Projects.Test;

using Microsoft.Foundation.NoSeries;
using Microsoft.Foundation.Period;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.Resources.Setup;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Security.User;
using System.Security.AccessControl;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Issue 61: public message implementation, native report, refusal and atomicity regression tests.</summary>
codeunit 97144 "TS Create Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Library: Codeunit "Projects Test Library ori";
        Assert: Codeunit "Library Assert";

    /// <summary>Defaults create one sheet with native owner and approver fields. #208 AC3: this call runs through Dispatcher ori and succeeds.</summary>
    [Test]
    procedure Scenario_AC01_Defaults_CreateNativeHeader()
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Response: JsonObject;
        ResourceNo: Code[20];
    begin
        // Story #61 AC01 | Time: fixed Monday 2030-01-07 | Risk: native report setup.
        Initialize();
        ResourceNo := CreateResource(true);
        Request := RequestFor(ResourceNo);
        Response := Execute(Request);
        AssertSuccess(Response, 1, 0);
        Header.SetRange("Resource No.", ResourceNo);
        Header.FindFirst();
        Assert.AreEqual(20300107D, Header."Starting Date", 'Start date.');
        Assert.AreEqual(20300113D, Header."Ending Date", 'End date.');
        Assert.AreEqual(UserId(), Header."Owner User ID", 'Native owner validation.');
        Assert.AreEqual(UserId(), Header."Approver User ID", 'Native approver validation.');
    end;

    /// <summary>Each chosen resource and period is represented once.</summary>
    [Test]
    procedure Scenario_AC01_ResourceList_CreatesEveryPeriod()
    var
        Request: JsonObject;
        Resources: JsonArray;
    begin
        // Story #61 AC01 | Time: fixed Monday | Risk: None.
        Initialize();
        Resources.Add(CreateResource(true));
        Resources.Add(CreateResource(true));
        Request.Add('startingDate', '2030-01-07');
        Request.Add('resourceNos', Resources);
        Request.Add('numberOfPeriods', 2);
        AssertSuccess(Execute(Request), 4, 0);
    end;

    /// <summary>A resource group selects only its own members.</summary>
    [Test]
    procedure Scenario_AC01_ResourceGroup_ExcludesOtherResources()
    var
        Resource: Record Resource;
        ResourceGroup: Record "Resource Group";
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        OtherResource: Code[20];
    begin
        // Story #61 AC01 | Time: fixed Monday | Risk: None.
        Initialize();
        ResourceGroup."No." := NewCode();
        ResourceGroup.Insert(true);
        Resource.Get(CreateResource(true));
        Resource.Validate("Resource Group No.", ResourceGroup."No.");
        Resource.Modify(true);
        OtherResource := CreateResource(true);
        Request.Add('startingDate', '2030-01-07');
        Request.Add('resourceGroup', ResourceGroup."No.");
        AssertSuccess(Execute(Request), 1, 0);
        Header.SetRange("Resource No.", OtherResource);
        Assert.IsTrue(Header.IsEmpty(), 'Unselected resource must remain untouched.');
    end;

    /// <summary>Planning creation uses native project and task validation.</summary>
    [Test]
    procedure Scenario_AC01_PlanningOption_CreatesJobLine()
    var
        Job: Record Job;
        JobTask: Record "Job Task";
        PlanningLine: Record "Job Planning Line";
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        LibraryJob: Codeunit "Library - Job";
        LibraryTimeSheet: Codeunit "Library - Time Sheet";
        Request: JsonObject;
        ResourceNo: Code[20];
    begin
        // Story #61 AC01 | Time: planning within fixed week | Risk: native planning integration.
        Initialize();
        ResourceNo := CreateResource(true);
        LibraryJob.CreateJob(Job);
        LibraryJob.CreateJobTask(Job, JobTask);
        LibraryTimeSheet.CreateJobPlanningLine(PlanningLine, Job."No.", JobTask."Job Task No.", ResourceNo, 20300108D);
        Request := RequestFor(ResourceNo);
        Request.Add('createLinesFromPlanning', true);
        AssertSuccess(Execute(Request), 1, 0);
        Header.SetRange("Resource No.", ResourceNo);
        Header.FindFirst();
        Line.SetRange("Time Sheet No.", Header."No.");
        Line.FindFirst();
        Assert.AreEqual(Line.Type::Job, Line.Type, 'Native line type.');
        Assert.AreEqual(Job."No.", Line."Job No.", 'Native job.');
        Assert.AreEqual(JobTask."Job Task No.", Line."Job Task No.", 'Native job task.');
    end;

    /// <summary>#208 AC2: an unlicensed direct call is refused with the licence error and writes nothing.</summary>
    [Test]
    procedure Scenario_208_AC02_UnlicensedDirectCall_RefusedWritesNothing()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Job: Record Job;
        JobTask: Record "Job Task";
        PlanningLine: Record "Job Planning Line";
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        LibraryJob: Codeunit "Library - Job";
        LibraryTimeSheet: Codeunit "Library - Time Sheet";
        Request: JsonObject;
        Response: JsonObject;
        ResourceNo: Code[20];
        HeaderCount: Integer;
        LineCount: Integer;
        DetailCount: Integer;
        PlanningLineCount: Integer;
    begin
        // [GIVEN] A valid request with the planning option that would create a sheet and lines on the licensed path.
        Initialize();
        ResourceNo := CreateResource(true);
        LibraryJob.CreateJob(Job);
        LibraryJob.CreateJobTask(Job, JobTask);
        LibraryTimeSheet.CreateJobPlanningLine(PlanningLine, Job."No.", JobTask."Job Task No.", ResourceNo, 20300108D);
        Request := RequestFor(ResourceNo);
        Request.Add('createLinesFromPlanning', true);
        Header.SetRange("Resource No.", ResourceNo);
        HeaderCount := Header.Count();
        Line.SetRange("Job No.", Job."No.");
        LineCount := Line.Count();
        Detail.SetRange("Job No.", Job."No.");
        DetailCount := Detail.Count();
        PlanningLine.Reset();
        PlanningLine.SetRange("Job No.", Job."No.");
        PlanningLineCount := PlanningLine.Count();
        // asserterror rolls back every write since the last commit, so the fixtures are committed first to keep the counts meaningful.
        Commit();
        // [WHEN] The Impl is called directly on a temporary argument that did not come through Message Task.
        asserterror ExecuteDirect(TempArgument, Request);
        // [THEN] The licence error is raised, nothing is written and no response is produced.
        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
        Assert.AreEqual(HeaderCount, Header.Count(), 'No time sheet header is written.');
        Assert.AreEqual(LineCount, Line.Count(), 'No time sheet line is written.');
        Assert.AreEqual(DetailCount, Detail.Count(), 'No time sheet detail is written.');
        Assert.AreEqual(PlanningLineCount, PlanningLine.Count(), 'No project planning line is created.');
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual(0, Response.Keys().Count(), 'No response is produced.');
    end;

    /// <summary>The configured weekday is named and no sheet is inserted.</summary>
    [Test]
    procedure Scenario_AC02_WrongWeekday_WritesNothing()
    var
        Request: JsonObject;
        ResourceNo: Code[20];
    begin
        // Story #61 AC02 | Time: Tuesday instead of Monday | Risk: None.
        Initialize();
        ResourceNo := CreateResource(true);
        Request := RequestFor(ResourceNo);
        Request.Replace('startingDate', '2030-01-08');
        AssertRefusal(Execute(Request), 'PreconditionFailed', Library.LocalizedText('Use the first weekday named in the refusal.', 'Notaðu fyrsta vikudaginn sem höfnunin nefnir.'));
        AssertNoSheet(ResourceNo);
    end;

    /// <summary>A missing member invalidates the entire list, even after a valid member.</summary>
    [Test]
    procedure Scenario_AC03_MixedMissingResource_WritesNothing()
    var
        Request: JsonObject;
        Resources: JsonArray;
        ResourceNo: Code[20];
    begin
        // Story #61 AC03 | Time: fixed Monday | Risk: historical filter silently omitted missing members.
        Initialize();
        ResourceNo := CreateResource(true);
        Resources.Add(ResourceNo);
        Resources.Add('X-MISSING-61');
        Request.Add('startingDate', '2030-01-07');
        Request.Add('resourceNos', Resources);
        AssertRefusal(Execute(Request), 'RecordNotFound', Library.LocalizedText('Send the number of an existing resource.', 'Sendu númer forða sem er til.'));
        AssertNoSheet(ResourceNo);
    end;

    /// <summary>A resource not enabled for time sheets cannot be selected.</summary>
    [Test]
    procedure Scenario_AC03_DisabledResource_WritesNothing()
    var
        ResourceNo: Code[20];
    begin
        // Story #61 AC03 | Time: fixed Monday | Risk: None.
        Initialize();
        ResourceNo := CreateResource(false);
        AssertRefusal(Execute(RequestFor(ResourceNo)), 'RecordNotFound', Library.LocalizedText('Turn on Use Time Sheet on the resource.', 'Kveiktu á Notaðu tímaskýrslu á forðanum.'));
        AssertNoSheet(ResourceNo);
    end;

    /// <summary>Filter metacharacters are literal identifiers and cannot widen the selection.</summary>
    [Test]
    procedure Scenario_AC03_WildcardIdentifier_DoesNotSelectAll()
    var
        ResourceNo: Code[20];
    begin
        // Story #61 AC03 | Time: fixed Monday | Risk: historical SetFilter injection.
        Initialize();
        ResourceNo := CreateResource(true);
        AssertRefusal(Execute(RequestFor('*')), 'RecordNotFound', Library.LocalizedText('Send the number of an existing resource.', 'Sendu númer forða sem er til.'));
        AssertNoSheet(ResourceNo);
    end;

    /// <summary>The upper boundary succeeds; one above refuses.</summary>
    [Test]
    procedure Scenario_AC04_PeriodBounds_52Succeeds53Refuses()
    var
        Request: JsonObject;
        ResourceNo: Code[20];
    begin
        // Story #61 AC04 | Time: 52 weeks starting 2030-01-07 | Risk: boundary arithmetic.
        Initialize();
        ResourceNo := CreateResource(true);
        Request := RequestFor(ResourceNo);
        Request.Add('numberOfPeriods', 53);
        AssertRefusal(Execute(Request), 'LimitExceeded', Library.LocalizedText('Split the call.', 'Skiptu kallinu.'));
        AssertNoSheet(ResourceNo);
        Request.Replace('numberOfPeriods', 52);
        AssertSuccess(Execute(Request), 52, 0);
    end;

    /// <summary>Numbers outside Integer do not overflow before the upper limit refusal.</summary>
    [Test]
    procedure Scenario_AC04_HugePeriodCount_ReturnsLimit()
    var
        Request: JsonObject;
    begin
        // Story #61 AC04 | Time: fixed Monday | Risk: integer conversion overflow.
        Initialize();
        Request.ReadFrom('{"startingDate":"2030-01-07","resourceNo":"X","numberOfPeriods":2147483648}');
        AssertRefusal(Execute(Request), 'LimitExceeded', Library.LocalizedText('Split the call.', 'Skiptu kallinu.'));
    end;

    /// <summary>Common refusal contract includes actionable next steps.</summary>
    [Test]
    procedure Scenario_AC05_CommonInputs_ReturnStructuredRefusals()
    var
        Request: JsonObject;
        ResourceNo: Code[20];
    begin
        // Story #61 AC05 | Time: fixed Monday | Risk: None.
        Initialize();
        AssertRefusal(Execute(Request), 'MissingParameter', Library.LocalizedText('Send the missing key.', 'Sendu lykilinn sem vantar.'));
        ResourceNo := CreateResource(true);
        Request := RequestFor(ResourceNo);
        Request.Replace('startingDate', 123);
        AssertRefusal(Execute(Request), 'InvalidParameterFormat', Library.LocalizedText('Send the key with the documented type.', 'Sendu lykilinn með skráðu tagi.'));
        Request := RequestFor(ResourceNo);
        Request.Add('unknown', true);
        // #208: on the licensed dispatcher route Foundation's contract check refuses the undeclared key before the handler, with its own next step.
        AssertRefusal(Execute(Request), 'UnknownParameter', Library.LocalizedText('Remove this key or consult Help.Implementation.Get for the declared parameters.', 'Fjarlægðu þennan lykil eða skoðaðu Help.Implementation.Get til að sjá skilgreind viðföng.'));
        Request := RequestFor(ResourceNo);
        Request.Add('resourceGroup', 'XGROUP');
        AssertRefusal(Execute(Request), 'ConflictingIdentifiers', Library.LocalizedText('Send only one of resourceNo, resourceNos or resourceGroup.', 'Sendu aðeins eitt af resourceNo, resourceNos eða resourceGroup.'));
        AssertNoSheet(ResourceNo);
    end;

    /// <summary>Optional fields reject coercion, fractional periods and empty identifiers.</summary>
    [Test]
    procedure Scenario_AC05_OptionalTypes_RejectCoercion()
    var
        Request: JsonObject;
        ResourceNo: Code[20];
    begin
        // Story #61 AC05 | Time: fixed Monday | Risk: JSON coercion.
        Initialize();
        ResourceNo := CreateResource(true);
        Request := RequestFor(ResourceNo);
        Request.Add('createLinesFromPlanning', 'true');
        AssertRefusal(Execute(Request), 'InvalidParameterFormat', Library.LocalizedText('Send the key with the documented type.', 'Sendu lykilinn með skráðu tagi.'));
        Request := RequestFor(ResourceNo);
        Request.Add('numberOfPeriods', 1.5);
        AssertRefusal(Execute(Request), 'InvalidParameterFormat', Library.LocalizedText('Send the key with the documented type.', 'Sendu lykilinn með skráðu tagi.'));
        Request.Replace('numberOfPeriods', 0);
        AssertRefusal(Execute(Request), 'InvalidParameter', Library.LocalizedText('Send a number from 1 to 52.', 'Sendu tölu frá 1 til 52.'));
        Request := RequestFor('');
        AssertRefusal(Execute(Request), 'InvalidParameterFormat', Library.LocalizedText('Send the key with the documented type.', 'Sendu lykilinn með skráðu tagi.'));
        AssertNoSheet(ResourceNo);
    end;

    /// <summary>Second call returns the existing sheet unchanged under skipped.</summary>
    [Test]
    procedure Scenario_AC06_ExistingPeriod_IsSkipped()
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        ResourceNo: Code[20];
    begin
        // Story #61 AC06 | Time: fixed Monday | Risk: duplicate creation.
        Initialize();
        ResourceNo := CreateResource(true);
        Request := RequestFor(ResourceNo);
        AssertSuccess(Execute(Request), 1, 0);
        Header.SetRange("Resource No.", ResourceNo);
        Header.FindFirst();
        Header.Description := 'X-keep existing description';
        Header.Modify();
        AssertSuccess(Execute(Request), 0, 1);
        Header.FindFirst();
        Assert.AreEqual('X-keep existing description', Header.Description, 'Existing sheets stay unchanged.');
        Assert.AreEqual(1, Header.Count(), 'Only one sheet.');
    end;

    /// <summary>Repeated resources in one list are deduplicated.</summary>
    [Test]
    procedure Scenario_AC06_DuplicateResource_IsCreatedOnce()
    var
        Request: JsonObject;
        Resources: JsonArray;
        ResourceNo: Code[20];
    begin
        // Story #61 AC06 | Time: fixed Monday | Risk: duplicate identifiers.
        Initialize();
        ResourceNo := CreateResource(true);
        Resources.Add(ResourceNo);
        Resources.Add(ResourceNo);
        Request.Add('startingDate', '2030-01-07');
        Request.Add('resourceNos', Resources);
        AssertSuccess(Execute(Request), 1, 0);
    end;

    /// <summary>Foundation events restrict generic writes and default generic reads.</summary>
    [Test]
    procedure Scenario_AC08_GenericHeaderWrite_IsRestricted()
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        // Story #61 AC08 | Time: independent | Risk: subscriber wiring.
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Time Sheet Header", false), 'Generic header write must be restricted.');
        Assert.IsTrue(TempArgument.IsTableReadRestrictedForDataRecords(Database::"Time Sheet Header"), 'Header generic read is closed by default (#143).');
        Assert.AreEqual('Projects.TimeSheet.Create', TempArgument.GetDedicatedMessageTypeHintForWrite(Database::"Time Sheet Header"), 'Dedicated type hint.');
    end;

    /// <summary>Issue 143 AC1: all nine time sheet tables are closed to the generic readers by default, and the read hint names the time sheet types.</summary>
    [Test]
    procedure Scenario_143_AC1_AllTimeSheetTables_ReadRestrictedWithHint()
    var
        TempArgument: Record "Message Argument ori" temporary;
        TableNos: List of [Integer];
        TableNo: Integer;
        ReadRestrictedMsg: Label 'Table %1 must be read restricted.', Locked = true;
        WriteRestrictedMsg: Label 'Table %1 must stay write restricted.', Locked = true;
        ReadHintMsg: Label 'Table %1 read hint.', Locked = true;
    begin
        // Story #143 AC1/AC2 | Time: independent | Risk: subscriber wiring.
        TableNos.Add(Database::"Time Sheet Header");
        TableNos.Add(Database::"Time Sheet Line");
        TableNos.Add(Database::"Time Sheet Detail");
        TableNos.Add(Database::"Time Sheet Comment Line");
        TableNos.Add(Database::"Time Sheet Posting Entry");
        TableNos.Add(Database::"Time Sheet Header Archive");
        TableNos.Add(Database::"Time Sheet Line Archive");
        TableNos.Add(Database::"Time Sheet Detail Archive");
        TableNos.Add(Database::"Time Sheet Cmt. Line Archive");
        foreach TableNo in TableNos do begin
            Assert.IsTrue(TempArgument.IsTableReadRestrictedForDataRecords(TableNo), StrSubstNo(ReadRestrictedMsg, TableNo));
            Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(TableNo, false), StrSubstNo(WriteRestrictedMsg, TableNo));
            Assert.IsTrue(StrPos(TempArgument.GetDedicatedMessageTypeHintForRead(TableNo), 'Projects.TimeSheet.Get') > 0, StrSubstNo(ReadHintMsg, TableNo));
            Assert.IsTrue(StrPos(TempArgument.GetDedicatedMessageTypeHintForRead(TableNo), 'force') = 0, 'The hint never suggests force.');
        end;
    end;

    /// <summary>Issue #143 AC2: actual generic refusal guidance localizes the conjunction between dedicated reader names.</summary>
    [Test]
    procedure Scenario_143_AC2_LocalizedReadHint1033And1039()
    var
        Request: JsonObject;
        Response: JsonObject;
        MessageTypes: List of [Enum "Message Type ori"];
        MessageType: Enum "Message Type ori";
    begin
        // Story #143 AC2 | Time: independent | Risk: locked English hint in an Icelandic refusal.
        Request.Add('tableId', Database::"Time Sheet Header");
        MessageTypes.Add("Message Type ori"::"Data.Records.Get");
        MessageTypes.Add("Message Type ori"::"CSV.Records.Get");
        MessageTypes.Add("Message Type ori"::"ChangeLog.Records.Delta");
        foreach MessageType in MessageTypes do begin
            Response := AssertGenericResponse(MessageType, Request, 1033, 'Error');
            Assert.IsTrue(Response.GetText('nextStep').Contains('Projects.TimeSheet.Get, Projects.MyTimeSheet.Get or Projects.TimeSheetApproval.Get'), 'English dedicated-reader hint');
            Response := AssertGenericResponse(MessageType, Request, 1039, 'Error');
            Assert.IsTrue(Response.GetText('nextStep').Contains('Projects.TimeSheet.Get, Projects.MyTimeSheet.Get eða Projects.TimeSheetApproval.Get'), 'Icelandic dedicated-reader hint');
            Assert.IsFalse(Response.GetText('nextStep').Contains(' or '), 'No English conjunction in Icelandic guidance');
        end;
    end;

    /// <summary>Issue 143 AC3/AC5/AC7: actual generic reads and metadata close, then table and all-table None rows reopen reads in both languages.</summary>
    [Test]
    procedure Scenario_143_AC3_AC5_ReadOverrides1033And1039()
    var
        Header: Record "Time Sheet Header";
        Response: JsonObject;
        Token: JsonToken;
        Request: JsonObject;
        TableNos: List of [Integer];
        Languages: List of [Integer];
        TableNo: Integer;
        LanguageId: Integer;
        OtherCallerName: Text;
        HeaderViewLbl: Label 'WHERE("No."=CONST(%1))', Locked = true;
    begin
        // Story #143 AC3/AC5/AC7 | Time: independent | Risk: public-page overrides, restored by codeunit isolation.
        // Keep the phases together: the standard runner isolates codeunits, not individual test methods.
        Header.Init();
        Header."No." := NewCode();
        Header.Insert(false);
        Languages.Add(1033);
        Languages.Add(1039);
        TableNos.Add(Database::"Time Sheet Header");
        TableNos.Add(Database::"Time Sheet Line");
        TableNos.Add(Database::"Time Sheet Detail");
        TableNos.Add(Database::"Time Sheet Comment Line");
        TableNos.Add(Database::"Time Sheet Posting Entry");
        TableNos.Add(Database::"Time Sheet Header Archive");
        TableNos.Add(Database::"Time Sheet Line Archive");
        TableNos.Add(Database::"Time Sheet Detail Archive");
        TableNos.Add(Database::"Time Sheet Cmt. Line Archive");

        foreach LanguageId in Languages do begin
            foreach TableNo in TableNos do begin
                Clear(Request);
                Request.Add('tableId', TableNo);
                AssertGenericResponse("Message Type ori"::"Data.Records.Get", Request, LanguageId, 'Error');
            end;
            Clear(Request);
            Request.Add('tableId', Database::"Time Sheet Line");
            AssertGenericResponse("Message Type ori"::"Help.Fields.Get", Request, LanguageId, 'Error');
        end;

        // Another caller's overrides (user A) must not reopen reads for this session's caller (user B).
        OtherCallerName := CreateOtherCaller();
        CreateReadOverride(OtherCallerName, Database::"Time Sheet Header");
        CreateReadOverride(OtherCallerName, 0);
        Assert.IsTrue(ReadOverrideExists(OtherCallerName, Database::"Time Sheet Header"), 'User A has the table None row.');
        Assert.IsTrue(ReadOverrideExists(OtherCallerName, 0), 'User A has the all-table None row.');
        foreach LanguageId in Languages do
            foreach TableNo in TableNos do begin
                Clear(Request);
                Request.Add('tableId', TableNo);
                AssertGenericResponse("Message Type ori"::"Data.Records.Get", Request, LanguageId, 'Error');
            end;

        CreateReadOverride(FieldAccessCallerName(), Database::"Time Sheet Header");
        foreach LanguageId in Languages do begin
            foreach TableNo in TableNos do begin
                Clear(Request);
                Request.Add('tableId', TableNo);
                if TableNo = Database::"Time Sheet Header" then
                    AssertGenericResponse("Message Type ori"::"Data.Records.Get", Request, LanguageId, 'Success')
                else
                    AssertGenericResponse("Message Type ori"::"Data.Records.Get", Request, LanguageId, 'Error');
            end;
            Clear(Request);
            Request.Add('tableId', Database::"Time Sheet Header");
            Request.Add('tableView', StrSubstNo(HeaderViewLbl, Header."No."));
            Response := AssertGenericResponse("Message Type ori"::"Data.Records.Get", Request, LanguageId, 'Success');
            Response.Get('noOfRecords', Token);
            Assert.AreEqual(1, Token.AsValue().AsInteger(), 'The reopened reader returns the fixture header.');
        end;

        CreateReadOverride(FieldAccessCallerName(), 0);
        foreach LanguageId in Languages do
            foreach TableNo in TableNos do begin
                Clear(Request);
                Request.Add('tableId', TableNo);
                AssertGenericResponse("Message Type ori"::"Data.Records.Get", Request, LanguageId, 'Success');
            end;
        // No Commit: the standard runner rolls both public-page rows back at codeunit completion.
    end;

    local procedure CreateReadOverride(CallerName: Text; TableNo: Integer)
    var
        FieldAccesses: TestPage "Field Accesses ori";
    begin
        FieldAccesses.OpenEdit();
        FieldAccesses.CurrentUserName.SetValue(CallerName);
        FieldAccesses.Filter.SetFilter("Table No.", Format(TableNo));
        FieldAccesses.Filter.SetFilter("Field No.", '0');
        if not FieldAccesses.First() then begin
            FieldAccesses.New();
            FieldAccesses."Table No.".SetValue(TableNo);
            FieldAccesses."Field No.".SetValue(0);
        end;
        // None is ordinal 4; the enum is internal to Foundation.
        FieldAccesses."Restriction Type".SetValue(4);
        FieldAccesses.Next();
        FieldAccesses.Close();
    end;

    local procedure ReadOverrideExists(CallerName: Text; TableNo: Integer): Boolean
    var
        FieldAccesses: TestPage "Field Accesses ori";
        Found: Boolean;
    begin
        FieldAccesses.OpenEdit();
        FieldAccesses.CurrentUserName.SetValue(CallerName);
        FieldAccesses.Filter.SetFilter("Table No.", Format(TableNo));
        FieldAccesses.Filter.SetFilter("Field No.", '0');
        Found := FieldAccesses.First();
        FieldAccesses.Close();
        exit(Found);
    end;

    /// <summary>Issue 165: username-only enabled users are reusable without inserting a licensed tenant user.</summary>
    [Test]
    procedure Scenario_165_UsernameOnlyCallerIsReused()
    var
        TempUsers: Record User temporary;
        OtherUser: Record User;
        ExpectedId: Guid;
    begin
        AddCallerFixture(TempUsers, CreateGuid(), 'X165A', '');
        ExpectedId := TempUsers."User Security ID";
        AddCallerFixture(TempUsers, UserSecurityId(), 'X165CURRENT', '');
        Assert.IsTrue(FindOtherCallerInUsers(TempUsers, OtherUser), 'Reuse a username-only enabled caller at the user cap.');
        Assert.AreEqual('', OtherUser."Full Name", 'The selected caller has no full name.');
        Assert.AreEqual(ExpectedId, OtherUser."User Security ID", 'Reuse the existing other identity.');
        Assert.AreEqual(OtherUser."User Name", CallerNameOf(OtherUser), 'The picker uses the username fallback.');
        TempUsers.Reset();
        Assert.AreEqual(2, TempUsers.Count(), 'Selection creates no users.');
    end;

    /// <summary>Issue 165: effective names must be unique across full names and username fallbacks.</summary>
    [Test]
    procedure Scenario_165_CollidingPickerNamesAreRejected()
    var
        TempUsers: Record User temporary;
        OtherUser: Record User;
    begin
        AddCallerFixture(TempUsers, CreateGuid(), 'X165SHARED', '');
        AddCallerFixture(TempUsers, CreateGuid(), 'X165OTHER', 'X165SHARED');
        Assert.IsFalse(FindOtherCallerInUsers(TempUsers, OtherUser), 'A full name colliding with a username is ambiguous.');
    end;

    /// <summary>Issue 165: a populated full name takes precedence over the username for uniqueness.</summary>
    [Test]
    procedure Scenario_165_FullNameTakesPrecedence()
    var
        TempUsers: Record User temporary;
        OtherUser: Record User;
    begin
        AddCallerFixture(TempUsers, CreateGuid(), 'X165SHARED', 'X165FULL');
        AddCallerFixture(TempUsers, UserSecurityId(), 'X165CURRENT', 'X165SHARED');
        Assert.IsTrue(FindOtherCallerInUsers(TempUsers, OtherUser), 'A hidden username does not collide with a picker full name.');
        Assert.AreEqual('X165FULL', CallerNameOf(OtherUser), 'The picker prefers the full name.');
    end;

    /// <summary>Issue 165: disabled, external, current and unnamed users cannot serve as the other caller.</summary>
    [Test]
    procedure Scenario_165_IneligibleCallersAreRejected()
    var
        TempUsers: Record User temporary;
        OtherUser: Record User;
    begin
        AddCallerFixture(TempUsers, UserSecurityId(), 'X165CURRENT', '');
        AddCallerFixture(TempUsers, CreateGuid(), 'X165DISABLED', '');
        TempUsers.State := TempUsers.State::Disabled;
        TempUsers.Modify(false);
        AddCallerFixture(TempUsers, CreateGuid(), 'X165EXTERNAL', '');
        TempUsers."License Type" := TempUsers."License Type"::"External User";
        TempUsers.Modify(false);
        AddCallerFixture(TempUsers, CreateGuid(), '', '');
        Assert.IsFalse(FindOtherCallerInUsers(TempUsers, OtherUser), 'No eligible named other caller exists.');
    end;

    local procedure AddCallerFixture(var TempUsers: Record User temporary; SecurityId: Guid; UserName: Code[50]; FullName: Text[80])
    begin
        TempUsers.Init();
        TempUsers."User Security ID" := SecurityId;
        TempUsers."User Name" := UserName;
        TempUsers."Full Name" := FullName;
        TempUsers.State := TempUsers.State::Enabled;
        TempUsers.Insert(false);
    end;

    /// <summary>Enabled fixture user A; rolled back with the codeunit like the other public-page rows.</summary>
    local procedure CreateOtherCaller(): Text
    var
        OtherUser: Record User;
        Suffix: Text;
    begin
        // A tenant at its licence user cap refuses new enabled users, and the picker only resolves enabled users:
        // reuse another enabled user of the tenant first and create a fixture user only when there is none.
        if FindExistingOtherCaller(OtherUser) then
            exit(CallerNameOf(OtherUser));
        Suffix := CopyStr(DelChr(Format(CreateGuid()), '=', '{}-'), 1, 12);
        OtherUser.Init();
        OtherUser."User Security ID" := CreateGuid();
        OtherUser."User Name" := CopyStr('X143A' + Suffix, 1, MaxStrLen(OtherUser."User Name"));
        OtherUser."Full Name" := CopyStr('X143 Other Reader ' + Suffix, 1, MaxStrLen(OtherUser."Full Name"));
        OtherUser.State := OtherUser.State::Enabled;
        OtherUser.Insert(false);
        exit(CallerNameOf(OtherUser));
    end;

    local procedure FindExistingOtherCaller(var OtherUser: Record User): Boolean
    var
        User: Record User;
        TempUsers: Record User temporary;
    begin
        User.SetRange(State, User.State::Enabled);
        if User.FindSet() then
            repeat
                TempUsers := User;
                TempUsers.Insert(false);
            until User.Next() = 0;
        exit(FindOtherCallerInUsers(TempUsers, OtherUser));
    end;

    local procedure FindOtherCallerInUsers(var TempUsers: Record User temporary; var OtherUser: Record User): Boolean
    var
        TempSameName: Record User temporary;
        CallerName: Text;
        Matches: Integer;
    begin
        TempSameName.Copy(TempUsers, true);
        TempSameName.Reset();
        TempSameName.SetRange(State, TempSameName.State::Enabled);
        TempUsers.SetFilter("User Security ID", '<>%1', UserSecurityId());
        TempUsers.SetRange(State, TempUsers.State::Enabled);
        TempUsers.SetFilter("License Type", '<>%1', TempUsers."License Type"::"External User");
        if TempUsers.FindSet() then
            repeat
                CallerName := CallerNameOf(TempUsers);
                if CallerName <> '' then begin
                    // The picker includes both full names and user-name fallbacks, including the current user.
                    TempSameName.SetRange("User Name");
                    TempSameName.SetRange("Full Name", CallerName);
                    Matches := TempSameName.Count();
                    TempSameName.SetRange("Full Name", '');
                    TempSameName.SetRange("User Name", CallerName);
                    Matches += TempSameName.Count();
                    if Matches = 1 then begin
                        OtherUser := TempUsers;
                        exit(true);
                    end;
                end;
            until TempUsers.Next() = 0;
        exit(false);
    end;

    local procedure CallerNameOf(User: Record User): Text
    begin
        // The public picker resolves Full Name first, then User Name.
        if User."Full Name" <> '' then
            exit(User."Full Name");
        exit(User."User Name");
    end;

    local procedure AssertGenericResponse(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer; ExpectedStatus: Text) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        RequestText: Text;
        ResponseContentType: Text[100];
        ResponseStream: InStream;
        ResponseTime: Duration;
        EmptyTaskId: Guid;
        MessageId: Guid;
        Token: JsonToken;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', 'X143READ', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseBlob, ResponseContentType, ResponseTime, true);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        Response.ReadFrom(ResponseStream);
        Assert.IsTrue(Response.Get('status', Token), 'Generic reader returns a status.');
        Assert.AreEqual(ExpectedStatus, Token.AsValue().AsText(), Format(Response));
        if ExpectedStatus = 'Error' then begin
            Assert.IsTrue(Response.Get('code', Token), 'Closed read returns a structured error code.');
            Assert.AreEqual('PermissionDenied', Token.AsValue().AsText(), Format(Response));
        end;
    end;

    /// <summary>Native report errors roll the complete multi-resource batch back and return clean JSON.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC09_SecondResourceFails_RollsBackBatch()
    var
        Resource: Record Resource;
        Request: JsonObject;
        Resources: JsonArray;
        FirstResource: Code[20];
        SecondResource: Code[20];
    begin
        // Story #61 AC09 | Time: fixed Monday | Risk: partial report writes and transaction boundary.
        Initialize();
        FirstResource := CreateResource(true);
        SecondResource := CreateResource(true);
        Resource.Get(SecondResource);
        Resource."Time Sheet Approver User ID" := '';
        Resource.Modify();
        Resources.Add(FirstResource);
        Resources.Add(SecondResource);
        Request.Add('startingDate', '2030-01-07');
        Request.Add('resourceNos', Resources);
        Commit();
        AssertRefusal(Execute(Request), 'BusinessCentralError', Library.LocalizedText('Check the resource owners, approvers, numbering and open accounting periods, then retry.', 'Athugaðu eigendur forða, samþykktaraðila, númeraröð og opin reikningstímabil og reyndu aftur.'));
        AssertNoSheet(FirstResource);
        AssertNoSheet(SecondResource);
        Resource.Get(FirstResource);
        Resource.Delete(true);
        Resource.Get(SecondResource);
        Resource.Delete(true);
    end;

    /// <summary>Both locales produce different translated purpose and refusal text.</summary>
    [Test]
    procedure Scenario_AC10_Contract_HasIcelandicText()
    var
        Contract: Codeunit "TS Create Contract ori";
        English: Text;
        Icelandic: Text;
        PreviousLanguage: Integer;
    begin
        // Story #61 AC10 | Time: independent | Risk: contract literals bypass translations.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Contract.GetOverview(English);
        GlobalLanguage(1039);
        Clear(Contract);
        Contract.GetOverview(Icelandic);
        GlobalLanguage(PreviousLanguage);
        Assert.AreNotEqual(English, Icelandic, 'Icelandic contract must translate the overview.');
        Assert.IsTrue(Icelandic.Contains('tímaskýrslur'), 'Icelandic purpose.');
    end;

    /// <summary>Issue 309 AC1 and AC2: the help asks for a week in an open accounting period, in the parameter and in the example, in both languages.</summary>
    [Test]
    procedure Issue309_AC1_AC2_Help_NamesOpenPeriod()
    begin
        AssertOpenPeriodHelp309(1033);
        AssertOpenPeriodHelp309(1039);
    end;

    local procedure AssertOpenPeriodHelp309(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        Types: JsonArray;
        Parameter: JsonToken;
        Token: JsonToken;
        Found: Boolean;
    begin
        // [WHEN] A caller reads the public help of the type
        Types.Add('Projects.TimeSheet.Create');
        Request.Add('messageTypes', Types);
        Request.Add('detail', 'full');
        Request.Add('lcid', LanguageId);
        PrepareArgument(TempArgument, Request);
        TempArgument.Type := "Message Type ori"::"Help.Implementation.Get";
        TempArgument.Modify();
        Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);

        // [THEN] startingDate names the first weekday setup and the open accounting period
        Assert.IsTrue(TempArgument.GetResponseJson().SelectToken('result[0].parameters', Token), 'The help lists the parameters.');
        foreach Parameter in Token.AsArray() do
            if Parameter.AsObject().GetText('name') = 'startingDate' then begin
                Found := true;
                Assert.AreEqual(
                    'First day of the first week, as an ISO date. It must be the first day of a time sheet week, as set in Time Sheet First Weekday in Resources Setup, in an open accounting period.',
                    Parameter.AsObject().GetText('description'), 'startingDate names the open accounting period.');
            end;
        Assert.IsTrue(Found, 'The help describes startingDate.');

        // [THEN] The example tells the caller to replace its values
        Assert.IsTrue(TempArgument.GetResponseJson().SelectToken('result[0].examples[0].title', Token), 'The example has a title.');
        Assert.AreEqual(
            'Create one weekly time sheet. Replace startingDate and resourceNo with your own values. startingDate must be the first day of a time sheet week in an open accounting period.',
            Token.AsValue().AsText(), 'The example has the note.');
    end;

    /// <summary>Issue 309: a week in a closed accounting period is refused as the help says, and nothing is written.</summary>
    [Test]
    procedure Issue309_ClosedPeriod_IsRefused()
    var
        AccountingPeriod: Record "Accounting Period";
        Response: JsonObject;
        ResourceNo: Code[20];
    begin
        // [GIVEN] The accounting period of the requested week is closed
        Initialize();
        ResourceNo := CreateResource(true);
        AccountingPeriod.SetRange("Starting Date", 0D, 20300107D);
        AccountingPeriod.FindLast();
        AccountingPeriod.Closed := true;
        AccountingPeriod.Modify();

        // [WHEN] The caller creates the sheet
        Response := Execute(RequestFor(ResourceNo));

        // [THEN] Business Central refuses it
        Assert.AreEqual('Error', Response.GetText('status'), 'A closed period is refused.');
        Assert.AreEqual('BusinessCentralError', Response.GetText('code'), 'The refusal has the documented code.');
        AssertNoSheet(ResourceNo);

        // [THEN] The same call succeeds when the period is open
        AccountingPeriod.Closed := false;
        AccountingPeriod.Modify();
        AssertSuccess(Execute(RequestFor(ResourceNo)), 1, 0);
    end;

    /// <summary>The create response describes success in the selected language (#106).</summary>
    [Test]
    procedure Scenario_106_ResponseStatus_IsTranslated()
    var
        Contract: Codeunit "TS Create Contract ori";
        Response: JsonObject;
        Field: JsonToken;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Assert.IsTrue(Contract.GetResponse(Response), 'English response chapter.');
        Response.GetArray('fields').Get(0, Field);
        Assert.AreEqual('Success.', Field.AsObject().GetText('description'), 'English status description.');
        Clear(Response);
        GlobalLanguage(1039);
        Assert.IsTrue(Contract.GetResponse(Response), 'Icelandic response chapter.');
        Response.GetArray('fields').Get(0, Field);
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual('Tókst.', Field.AsObject().GetText('description'), 'Icelandic status description.');
    end;

    /// <summary>AC1, issue 304: resource refusals retain the selector and original number and write no sheets.</summary>
    [Test]
    procedure Scenario_304_AC1_ResourceFaults()
    var
        Resource: Record Resource;
        Group: Record "Resource Group";
        Request: JsonObject;
        Resources: JsonArray;
        ResourceNo: Code[20];
        Fault: Integer;
        Selector: Integer;
        ExpectedError: Text;
        ExpectedNext: Text;
        ParameterName: Text;
    begin
        Initialize();
        for Fault := 1 to 4 do begin
            ResourceNo := CreateResource(Fault <> 3);
            Resource.Get(ResourceNo);
            case Fault of
                1:
                    begin
                        Resource.Delete(true);
                        ExpectedError := Library.LocalizedText('The resource does not exist.', 'Forðinn er ekki til.');
                        ExpectedNext := Library.LocalizedText('Send the number of an existing resource.', 'Sendu númer forða sem er til.');
                    end;
                2, 4:
                    begin
                        Resource.Blocked := true;
                        if Fault = 4 then
                            Resource."Use Time Sheet" := false;
                        Resource.Modify(false);
                        ExpectedError := Library.LocalizedText('The resource is blocked.', 'Forðinn er læstur.');
                        ExpectedNext := Library.LocalizedText('Unblock the resource or choose another resource.', 'Aflæstu forðanum eða veldu annan forða.');
                    end;
                3:
                    begin
                        ExpectedError := Library.LocalizedText('The resource does not use time sheets.', 'Forðinn notar ekki tímaskýrslur.');
                        ExpectedNext := Library.LocalizedText('Turn on Use Time Sheet on the resource.', 'Kveiktu á Notaðu tímaskýrslu á forðanum.');
                    end;
            end;
            for Selector := 1 to 3 do
                if (Fault <> 1) or (Selector <> 3) then begin
                    Clear(Request);
                    Clear(Resources);
                    Request.Add('startingDate', '2030-01-07');
                    case Selector of
                        1:
                            begin
                                ParameterName := 'resourceNo';
                                Request.Add(ParameterName, ResourceNo);
                            end;
                        2:
                            begin
                                ParameterName := 'resourceNos';
                                Resources.Add(ResourceNo);
                                Request.Add(ParameterName, Resources);
                            end;
                        3:
                            begin
                                ParameterName := 'resourceGroup';
                                Group.Init();
                                Group."No." := NewCode();
                                Group.Insert(true);
                                Resource.Get(ResourceNo);
                                Resource."Resource Group No." := Group."No.";
                                Resource.Modify(false);
                                Request.Add(ParameterName, Group."No.");
                            end;
                    end;
                    AssertResourceFault304(Execute(Request), ParameterName, ResourceNo, ExpectedError, ExpectedNext);
                    AssertNoSheet(ResourceNo);
                end;
            if Resource.Get(ResourceNo) then
                Resource.Delete(true);
            if (Fault <> 1) then
                Group.Delete(true);
        end;
    end;

    local procedure AssertResourceFault304(Response: JsonObject; ParameterName: Text; ResourceNo: Text; ExpectedError: Text; ExpectedNext: Text)
    begin
        AssertRefusal(Response, 'RecordNotFound', ExpectedNext);
        Assert.AreEqual(ParameterName, Response.GetText('parameter'), 'Keep selector parameter');
        Assert.AreEqual(ResourceNo, Response.GetText('received'), 'Name offending resource');
        Assert.AreEqual(ExpectedError, Response.GetText('error'), 'Name actual resource fault');
    end;

    local procedure Initialize()
    var
        ResourcesSetup: Record "Resources Setup";
        UserSetup: Record "User Setup";
        NoSeries: Record "No. Series";
        NoSeriesLine: Record "No. Series Line";
        AccountingPeriod: Record "Accounting Period";
    begin
        if not ResourcesSetup.Get() then begin
            ResourcesSetup.Init();
            ResourcesSetup.Insert();
        end;
        ResourcesSetup."Time Sheet First Weekday" := ResourcesSetup."Time Sheet First Weekday"::Monday;
        NoSeries.Code := NewCode();
        NoSeries."Default Nos." := true;
        NoSeries.Insert();
        NoSeriesLine."Series Code" := NoSeries.Code;
        NoSeriesLine."Line No." := 10000;
        NoSeriesLine."Starting No." := CopyStr(NoSeries.Code, 1, 12) + '000001';
        NoSeriesLine."Increment-by No." := 1;
        NoSeriesLine.Open := true;
        NoSeriesLine.Insert();
        ResourcesSetup."Time Sheet Nos." := NoSeries.Code;
        ResourcesSetup.Modify();
        if not UserSetup.Get(UserId()) then begin
            UserSetup.Init();
            UserSetup."User ID" := CopyStr(UserId(), 1, MaxStrLen(UserSetup."User ID"));
            UserSetup.Insert();
        end;
        UserSetup."Time Sheet Admin." := true;
        UserSetup.Modify();
        if not AccountingPeriod.Get(20300101D) then begin
            AccountingPeriod.Init();
            AccountingPeriod."Starting Date" := 20300101D;
            AccountingPeriod.Insert();
        end;
        AccountingPeriod.Closed := false;
        AccountingPeriod.Modify();
    end;

    local procedure CreateResource(UsesSheets: Boolean): Code[20]
    var
        Resource: Record Resource;
    begin
        Resource.Init();
        Resource."No." := NewCode();
        Resource.Name := Resource."No.";
        Resource.Type := Resource.Type::Person;
        Resource."Use Time Sheet" := UsesSheets;
        Resource."Time Sheet Owner User ID" := CopyStr(UserId(), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
        Resource."Time Sheet Approver User ID" := Resource."Time Sheet Owner User ID";
        Resource.Insert(true);
        exit(Resource."No.");
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('X61' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20));
    end;

    local procedure RequestFor(ResourceNo: Code[20]) Request: JsonObject
    begin
        Request.Add('startingDate', '2030-01-07');
        Request.Add('resourceNo', ResourceNo);
    end;

    local procedure Execute(Request: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        // #208: the licensed flag is set only on the dispatcher route (Message Task ori), so the type runs through it.
        PrepareArgument(TempArgument, Request);
        Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure ExecuteDirect(var TempArgument: Record "Message Argument ori" temporary; Request: JsonObject)
    var
        Implementation: Interface "Msg Interface ori";
    begin
        // Calls the registered interface directly, without Message Task ori (#208 AC2 refusal path only).
        PrepareArgument(TempArgument, Request);
        Implementation := TempArgument.GetMessageTypeInterface();
        Implementation.ExecuteBifrostTask(TempArgument);
    end;

    local procedure PrepareArgument(var TempArgument: Record "Message Argument ori" temporary; Request: JsonObject)
    begin
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.TimeSheet.Create";
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
    end;

    local procedure AssertSuccess(Response: JsonObject; Created: Integer; Skipped: Integer)
    var
        Token: JsonToken;
    begin
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), Format(Response));
        Response.Get('created', Token);
        Assert.AreEqual(Created, Token.AsArray().Count(), 'Created count.');
        Response.Get('skipped', Token);
        Assert.AreEqual(Skipped, Token.AsArray().Count(), 'Skipped count.');
    end;

    local procedure AssertRefusal(Response: JsonObject; ErrorCode: Text; NextStep: Text)
    var
        Token: JsonToken;
    begin
        Response.Get('status', Token);
        Assert.AreEqual('Error', Token.AsValue().AsText(), 'Refusal status.');
        Response.Get('code', Token);
        Assert.AreEqual(ErrorCode, Token.AsValue().AsText(), 'Refusal code.');
        Response.Get('nextStep', Token);
        Assert.AreEqual(NextStep, Token.AsValue().AsText(), 'Refusal next step.');
    end;

    local procedure AssertNoSheet(ResourceNo: Code[20])
    var
        Header: Record "Time Sheet Header";
    begin
        Header.SetRange("Resource No.", ResourceNo);
        Assert.IsTrue(Header.IsEmpty(), 'Refusal must not leave sheets.');
    end;
    local procedure FieldAccessCallerName(): Text
    var
        Caller: Record User;
    begin
        Caller.Get(UserSecurityId());
        // The public picker resolves Full Name first, then User Name.
        if Caller."Full Name" <> '' then
            exit(Caller."Full Name");
        exit(Caller."User Name");
    end;

}
