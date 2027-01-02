namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Setup;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Sales.Customer;
using System.TestLibraries.Utilities;

/// <summary>Issue #2 native component acceptance, strict validation and atomic failure tests. Shipping queue licensing remains separate.</summary>
codeunit 97101 "Projects Write Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";
        CustomDescriptionTok: Label 'X custom description', Locked = true;
        SentDescriptionTok: Label 'X sent description', Locked = true;
        ResourceANameTok: Label 'X resource A', Locked = true;
        ResourceBNameTok: Label 'X resource B', Locked = true;
        ItemDescriptionTok: Label 'X Projects item', Locked = true;

    [Test]
    procedure Scenario_AC01_CreateProject_NativeFieldsPersist()
    var
        Project: Record Job;
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #2, AC01 | Time: Today sets native creation date | Risk: None
        Request := Library.NewProjectRequest();
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Library.AssertStatus(Response, 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Request.GetText('billToCustomerNo'), Project."Bill-to Customer No.", 'Customer must validate');
        Assert.AreEqual(Today(), Project."Creation Date", 'Native OnInsert must run');
        Assert.AreEqual('X Projects unit test', Project.Description, 'Description must persist');
    end;

    [Test]
    procedure Scenario_AC01_UpdateProject_PreservesOmittedFields()
    var
        Project: Record Job;
        Request: JsonObject;
        UpdateRequest: JsonObject;
        Response: JsonObject;
    begin
        // Story #2, AC01 | Time: Today for native modification date | Risk: None
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        UpdateRequest.Add('projectNo', Request.GetText('projectNo'));
        UpdateRequest.Add('description', 'X Changed');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", UpdateRequest);
        Library.AssertStatus(Response, 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual('X Changed', Project.Description, 'Description must change');
        Assert.AreEqual(Request.GetText('billToCustomerNo'), Project."Bill-to Customer No.", 'Omitted customer must stay');
    end;

    [Test]
    procedure Scenario_AC01_NestedTasksAndTextLine_AllCreated()
    var
        Task: Record "Job Task";
        PlanningLine: Record "Job Planning Line";
        Request: JsonObject;
        TaskRequest: JsonObject;
        PlanRequest: JsonObject;
        Tasks: JsonArray;
        PlanningLines: JsonArray;
    begin
        // Story #2, AC01 | Time: no planning date for text line | Risk: None
        Request := Library.NewProjectRequest();
        PlanRequest.Add('lineNo', 10000);
        PlanRequest.Add('type', 'Text');
        PlanRequest.Add('description', 'X Nested line');
        PlanningLines.Add(PlanRequest);
        TaskRequest.Add('taskNo', 'X100');
        TaskRequest.Add('description', 'X Task');
        TaskRequest.Add('planningLines', PlanningLines);
        Tasks.Add(TaskRequest);
        Request.Add('tasks', Tasks);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Task.Get(Request.GetText('projectNo'), 'X100');
        PlanningLine.Get(Task."Job No.", Task."Job Task No.", 10000);
        Assert.AreEqual('X Nested line', PlanningLine.Description, 'Nested planning line missing');
        Assert.AreEqual(PlanningLine.Type::Text, PlanningLine.Type, 'Native enum must be set');
    end;

    [Test]
    procedure Scenario_AC01_TaskCreateAndUpdate_PersistTotals()
    var
        Task: Record "Job Task";
        Request: JsonObject;
        TaskRequest: JsonObject;
    begin
        // Story #2, AC01 | Time: no date dependency | Risk: None
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        TaskRequest.Add('projectNo', Request.GetText('projectNo'));
        TaskRequest.Add('taskNo', 'XTOTAL');
        TaskRequest.Add('taskType', 'Total');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", TaskRequest), 'Success');
        TaskRequest.Add('totaling', 'X100..X900');
        TaskRequest.Add('indentation', 2);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Update", TaskRequest), 'Success');
        Task.Get(Request.GetText('projectNo'), 'XTOTAL');
        Assert.AreEqual(Task."Job Task Type"::Total, Task."Job Task Type", 'Task type must validate');
        Assert.AreEqual('X100..X900', Task.Totaling, 'Totaling must persist');
        Assert.AreEqual(2, Task.Indentation, 'Indentation must persist');
    end;

    [Test]
    procedure Scenario_AC01_PlanCreateUpdate_RunNativeTriggers()
    var
        PlanningLine: Record "Job Planning Line";
        Request: JsonObject;
        TaskRequest: JsonObject;
        PlanRequest: JsonObject;
    begin
        // Story #2, AC01 | Time: no planning date for text line | Risk: None
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        TaskRequest.Add('projectNo', Request.GetText('projectNo'));
        TaskRequest.Add('taskNo', 'X100');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", TaskRequest), 'Success');
        PlanRequest.Add('projectNo', Request.GetText('projectNo'));
        PlanRequest.Add('taskNo', 'X100');
        PlanRequest.Add('lineNo', 10000);
        PlanRequest.Add('type', 'Text');
        PlanRequest.Add('description', 'X Original');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", PlanRequest), 'Success');
        PlanRequest.Replace('description', 'X Changed');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Update", PlanRequest), 'Success');
        PlanningLine.Get(Request.GetText('projectNo'), 'X100', 10000);
        Assert.AreEqual('X Changed', PlanningLine.Description, 'Planning line update missing');
    end;

    [Test]
    procedure Scenario_AC01_UnknownCustomer_IsRecordNotFound()
    var
        Project: Record Job;
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #2, AC01 | Time: no date dependency | Risk: None
        Request := Library.NewProjectRequest();
        Request.Replace('billToCustomerNo', 'X-NO-SUCH-CUSTOMER');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('RecordNotFound', Response.GetText('code'), 'Unknown customer refused');
        Assert.IsFalse(Project.Get(Request.GetText('projectNo')), 'Failed validation must not insert a project');
    end;

    [Test]
    procedure Issue300_AC1_UnknownCustomerAndCurrency_NameTheKey()
    var
        Project: Record Job;
        Request: JsonObject;
    begin
        Request := Library.NewProjectRequest();
        Request.Replace('billToCustomerNo', 'X300NOCUST');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Create", Request, "Bifrost Error Code ori"::RecordNotFound, 'billToCustomerNo');
        Request := Library.NewProjectRequest();
        Request.Add('currencyCode', 'X300');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Create", Request, "Bifrost Error Code ori"::RecordNotFound, 'currencyCode');
        Assert.AreEqual('X300', Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request).GetText('received'), 'The unknown currency is returned');
        Assert.IsFalse(Project.Get(Request.GetText('projectNo')), 'Nothing created');
        Request.Remove('currencyCode');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Request.Add('currencyCode', 'X300');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Update", Request, "Bifrost Error Code ori"::RecordNotFound, 'currencyCode');
        Request.Remove('currencyCode');
        Request.Replace('billToCustomerNo', 'X300NOCUST');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Update", Request, "Bifrost Error Code ori"::RecordNotFound, 'billToCustomerNo');
        Assert.AreEqual('X300NOCUST', Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", Request).GetText('received'), 'The unknown customer is returned');
        // Empty values are not looked up.
        Request.Replace('billToCustomerNo', '');
        Request.Add('currencyCode', '');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", Request), 'Success');
    end;

    [Test]
    procedure Issue300_AC2_ExistingTask_PointsToTaskUpdate()
    var
        Request: JsonObject;
        TaskRequest: JsonObject;
        Response: JsonObject;
        Tasks: JsonArray;
    begin
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        TaskRequest.Add('projectNo', Request.GetText('projectNo'));
        TaskRequest.Add('taskNo', 'X100');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", TaskRequest), 'Success');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", TaskRequest);
        Assert.AreEqual('PreconditionFailed', Response.GetText('code'), 'Existing task refused');
        Assert.AreEqual('taskNo', Response.GetText('parameter'), 'Task key named');
        Assert.IsTrue(Response.GetText('nextStep').Contains('Projects.Task.Update'), 'Points to Task.Update');
        TaskRequest.Remove('projectNo');
        Tasks.Add(TaskRequest);
        Request.Add('tasks', Tasks);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", Request);
        Assert.AreEqual('tasks.taskNo', Response.GetText('parameter'), 'Nested task key named');
        Assert.AreEqual('X100', Response.GetText('received'), 'Nested task number returned');
    end;

    [Test]
    procedure Issue300_AC3_DateOrder_NamesTheSentDate()
    var
        Project: Record Job;
        Request: JsonObject;
        Dates: JsonObject;
    begin
        Request := Library.NewProjectRequest();
        Request.Add('startingDate', '2026-03-01');
        Request.Add('endingDate', '2026-02-01');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Create", Request, "Bifrost Error Code ori"::InvalidParameter, 'endingDate');
        Assert.IsFalse(Project.Get(Request.GetText('projectNo')), 'Nothing created');
        Request.Replace('endingDate', '2026-03-31');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Dates.Add('projectNo', Request.GetText('projectNo'));
        Dates.Add('startingDate', '2026-04-15');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Update", Dates, "Bifrost Error Code ori"::InvalidParameter, 'startingDate');
        // Both dates move to a later period.
        Dates.Add('endingDate', '2026-05-31');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", Dates), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(DMY2Date(15, 4, 2026), Project."Starting Date", 'New starting date');
        Assert.AreEqual(DMY2Date(31, 5, 2026), Project."Ending Date", 'New ending date');
        // And back to an earlier one.
        Dates.Replace('startingDate', '2026-01-01');
        Dates.Replace('endingDate', '2026-01-31');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", Dates), 'Success');
        Dates.Remove('startingDate');
        Dates.Replace('endingDate', '2025-12-31');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Update", Dates, "Bifrost Error Code ori"::InvalidParameter, 'endingDate');
    end;

    [Test]
    procedure Scenario_AC119_CreateHelp_NamesBillToRequirement()
    var
        CreateImpl: Codeunit "Proj. Create Impl ori";
        Examples: JsonArray;
        OriginalLanguage: Integer;
        IcelandicNotes: Text;
        Notes: Text;
    begin
        // Story #119 | Time: no date dependency | Risk: None
        Assert.IsTrue(CreateImpl.GetDescription().Contains('billToCustomerNo'), 'Description must name billToCustomerNo');
        // Help chapters are English in every language.
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Assert.IsTrue(CreateImpl.GetNotes(Notes), 'Notes expected');
        GlobalLanguage(1039);
        Assert.IsTrue(CreateImpl.GetNotes(IcelandicNotes), 'Notes expected in 1039');
        GlobalLanguage(OriginalLanguage);
        Assert.IsTrue(Notes.Contains('required') and Notes.Contains('invoiced'), 'Notes must say when it is required and that it is needed before invoicing');
        Assert.AreEqual(Notes, IcelandicNotes, 'Notes must be English in 1039');
        Assert.IsTrue(CreateImpl.GetExamples(Examples), 'Example expected');
        Assert.IsTrue(Format(Examples).Contains('billToCustomerNo'), 'Example must include billToCustomerNo');
    end;

    [Test]
    procedure Scenario_AC01_DuplicateNestedTask_RollsBackProject()
    var
        Project: Record Job;
        Task: Record "Job Task";
        Request: JsonObject;
        TaskRequest: JsonObject;
        Tasks: JsonArray;
    begin
        // Story #2, AC01 | Time: no date dependency | Risk: None
        Request := Library.NewProjectRequest();
        TaskRequest.Add('taskNo', 'XDUP');
        Tasks.Add(TaskRequest);
        Tasks.Add(TaskRequest);
        Request.Add('tasks', Tasks);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Error');
        Assert.IsFalse(Project.Get(Request.GetText('projectNo')), 'Parent must roll back after second nested task fails');
        Assert.IsFalse(Task.Get(Request.GetText('projectNo'), 'XDUP'), 'First nested task must roll back too');
    end;

    [Test]
    procedure Scenario_AC01_FailedNestedUpdate_RestoresExistingProject()
    var
        Project: Record Job;
        Task: Record "Job Task";
        Request: JsonObject;
        UpdateRequest: JsonObject;
        FirstTask: JsonObject;
        MissingTask: JsonObject;
        Tasks: JsonArray;
        Response: JsonObject;
    begin
        // Story #2, AC01 | Risk: a later native error must undo header and earlier child changes.
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        UpdateRequest.Add('projectNo', Request.GetText('projectNo'));
        UpdateRequest.Add('description', 'X Must roll back');
        FirstTask.Add('taskNo', 'XNEW');
        FirstTask.Add('description', 'X Must roll back');
        Tasks.Add(FirstTask);
        MissingTask.Add('taskNo', 'XMISSING');
        MissingTask.Add('operation', 'Update');
        Tasks.Add(MissingTask);
        UpdateRequest.Add('tasks', Tasks);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", UpdateRequest);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('tasks.taskNo', Response.GetText('parameter'), 'The unknown nested task is named');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Request.GetText('description'), Project.Description, 'Existing header must retain its original description');
        Assert.IsFalse(Task.Get(Project."No.", 'XNEW'), 'Earlier nested insert must roll back with the failed update');
    end;

    [Test]
    procedure Scenario_AC01_WrongShapeAndMissingKeys_CollectAll()
    var
        Request: JsonObject;
        Response: JsonObject;
        Errors: JsonArray;
    begin
        // Story #2, AC01 | Time: no date dependency | Risk: None
        Library.Initialize();
        Request.Add('quantity', true);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('MultipleErrors', Response.GetText('code'), 'Several missing identifiers and bad quantity must be collected');
        Errors := Response.GetArray('errors');
        Assert.AreEqual(3, Errors.Count(), 'projectNo, taskNo and quantity errors must all be present; standalone Create no longer requires lineNo');
    end;

    [Test]
    procedure Scenario_AC01_OverlongIdentifier_NoTruncationOrWrite()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #2, AC01 | Time: no date dependency | Risk: None
        Request := Library.NewProjectRequest();
        Request.Replace('projectNo', 'X12345678901234567890');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Identifier over 20 chars must not be silently truncated');
    end;

    [Test]
    procedure Scenario_AC01_ExactLengthIdentifier_Accepted()
    var
        Project: Record Job;
        Request: JsonObject;
    begin
        // Story #2, AC01 | Time: native Today fields only | Risk: None
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(20, StrLen(Project."No."), 'Exact boundary fixture must remain 20 characters');
    end;

    [Test]
    procedure Scenario_AC01_InvalidNestedShape_NoPartialWrites()
    var
        Project: Record Job;
        Request: JsonObject;
        Tasks: JsonArray;
    begin
        // Story #2, AC01 | Time: no date dependency | Risk: None
        Request := Library.NewProjectRequest();
        Tasks.Add(false);
        Request.Add('tasks', Tasks);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Error');
        Assert.IsFalse(Project.Get(Request.GetText('projectNo')), 'Shape validation must precede parent insertion');
    end;

    [Test]
    procedure Scenario_AC01_NullKey_ReturnsInvalidFormat()
    var
        Request: JsonObject;
        Response: JsonObject;
        NullValue: JsonValue;
    begin
        // Story #2, AC01 | Time: no date dependency | Risk: None
        Library.Initialize();
        NullValue.SetValueToNull();
        Request.Add('projectNo', NullValue);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", Request);
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Null identifier must be a format error');
    end;
    [Test]
    procedure Scenario_AC01_NestedUpdate_PreservesOtherFields()
    var
        Task: Record "Job Task";
        PlanningLine: Record "Job Planning Line";
        Request: JsonObject;
        TaskRequest: JsonObject;
        PlanRequest: JsonObject;
        UpdateRequest: JsonObject;
        Tasks: JsonArray;
        PlanningLines: JsonArray;
    begin
        // Story #2, AC01 | Time: no planning date for text line | Risk: None
        Request := Library.NewProjectRequest();
        PlanRequest.Add('lineNo', 10000);
        PlanRequest.Add('type', 'Text');
        PlanRequest.Add('description', 'X Original plan');
        PlanningLines.Add(PlanRequest);
        TaskRequest.Add('taskNo', 'X100');
        TaskRequest.Add('description', 'X Original task');
        TaskRequest.Add('planningLines', PlanningLines);
        Tasks.Add(TaskRequest);
        Request.Add('tasks', Tasks);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        PlanRequest.Add('operation', 'Update');
        PlanRequest.Replace('description', 'X Updated plan');
        Clear(PlanningLines);
        PlanningLines.Add(PlanRequest);
        TaskRequest.Add('operation', 'Update');
        TaskRequest.Replace('planningLines', PlanningLines);
        Clear(Tasks);
        Tasks.Add(TaskRequest);
        UpdateRequest.Add('projectNo', Request.GetText('projectNo'));
        UpdateRequest.Add('tasks', Tasks);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", UpdateRequest), 'Success');
        Task.Get(Request.GetText('projectNo'), 'X100');
        PlanningLine.Get(Task."Job No.", Task."Job Task No.", 10000);
        Assert.AreEqual('X Original task', Task.Description, 'Omitted change must preserve task description');
        Assert.AreEqual('X Updated plan', PlanningLine.Description, 'Explicit nested update must persist');
    end;

    [Test]
    procedure Scenario_AC01_WrongTasksShape_ReturnsFormatError()
    var
        Request: JsonObject;
        TasksObject: JsonObject;
        Response: JsonObject;
    begin
        // Story #2, AC01 | Time: no date dependency | Risk: root data arrays require shipping queue verification
        Request := Library.NewProjectRequest();
        TasksObject.Add('taskNo', 'X100');
        Request.Add('tasks', TasksObject);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'An object where tasks[] is required must fail before writing');
        Assert.AreEqual('tasks', Response.GetText('parameter'), 'Error must identify the payload key');
    end;

    [Test]
    procedure Scenario_AC01_InvalidDate_ReturnsFormatError()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #2, AC01 | Time: fixed invalid ISO date; Today ignored | Risk: None
        Library.Initialize();
        Request.Add('projectNo', 'XDOESNOTEXIST');
        Request.Add('startingDate', '2026-02-30');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", Request);
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Impossible dates must fail before record lookup');
    end;

    [Test]
    procedure Scenario_AC01_FractionalAndZeroLine_RejectBeforeLookup()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #2, AC01 | Time: no date dependency | Risk: None
        Library.Initialize();
        Request.Add('projectNo', 'XDOESNOTEXIST');
        Request.Add('taskNo', 'X100');
        Request.Add('lineNo', 1.5);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Update", Request);
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Fractional primary key must fail validation');
        Request.Replace('lineNo', 0);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Update", Request);
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Zero planning line number must fail validation');
    end;

    [Test]
    [CommitBehavior(CommitBehavior::Error)]
    procedure Scenario_AC01_OmitCommit_UsesCallerTransaction()
    var
        Project: Record Job;
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #2, AC01 | Time: native Today creation fields only | Risk: no explicit or implicit process commit allowed
        // [GIVEN] A self-created customer still inside this test's write transaction.
        Request := Library.NewProjectRequest();
        // [WHEN] The native process is run with the caller's Omit Commit flag.
        Response := Library.ExecuteNativeInTransaction("Message Type ori"::"Projects.Project.Create", Request);
        // [THEN] The process can see uncommitted caller data and succeeds without committing it.
        Library.AssertStatus(Response, 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Request.GetText('billToCustomerNo'), Project."Bill-to Customer No.", 'Uncommitted caller data must remain visible');
    end;

    [Test]
    procedure Scenario_AC01_ResourceLine_ValidatesQuantityCostAndPrice()
    begin
        // Story #2, AC01 | Time: fixed2026-10-16 planning date | Risk: all resource/UOM/posting groups are self-created
        AssertPlanningType('Resource', "Job Planning Line Type"::Resource);
    end;

    [Test]
    procedure Scenario_AC01_ItemLine_ValidatesQuantityCostAndPrice()
    begin
        // Story #2, AC01 | Time: fixed2026-10-16 planning date | Risk: all item/UOM/posting groups are self-created
        AssertPlanningType('Item', "Job Planning Line Type"::Item);
    end;

    [Test]
    procedure Scenario_AC01_GLLine_ValidatesQuantityCostAndPrice()
    begin
        // Story #2, AC01 | Time: fixed2026-10-16 planning date | Risk: all accounts/posting groups are self-created; nothing posts
        AssertPlanningType('G/L Account', "Job Planning Line Type"::"G/L Account");
    end;

    [Test]
    procedure Scenario_272_AC01_ErrorsHelp_NamesOnlyOwnCodesAndParameters()
    var
        Checked: Integer;
    begin
        // Issue #272, AC01 | Time: none | Risk: the 22 types that share the common error list
        AssertOwnErrorHelp("Message Type ori"::"Projects.WIP.Calculate", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.WIP.Get", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.WIP.Post", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.WIP.PreviewPost", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Approve", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Get", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Link", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.List", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Register", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Reject", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Reverse", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Submit", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Transfer", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Project.Create", true, true, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Project.Update", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Project.Copy", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Task.Create", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Task.Update", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.PlanningLine.Create", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.PlanningLine.Update", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Statistics.Get", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.BudgetVsActual.Get", true, false, Checked);
        Assert.AreEqual(22, Checked, 'Every type that shares the common error list is checked');
    end;

    [Test]
    procedure Scenario_272_AC03_ProjectWrites_UnknownRecord_MatchesHelp()
    var
        Request: JsonObject;
        NestedRequest: JsonObject;
        Children: JsonArray;
        ProjectNo: Text;
    begin
        // Issue #272, AC03 | Time: none | Risk: unknown records answer RecordNotFound since #300
        ProjectNo := NewProjectNo272();
        Request.Add('projectNo', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Update", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        Request.Add('targetProjectNo', CopyStr('T' + ProjectNo, 1, 20));
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Copy", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        // A nested task sent with operation Update must exist too.
        Clear(Request);
        NestedRequest.Add('taskNo', 'X272UNKNOWN');
        NestedRequest.Add('operation', 'Update');
        Children.Add(NestedRequest);
        Request.Add('projectNo', ProjectNo);
        Request.Add('tasks', Children);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Update", Request, "Bifrost Error Code ori"::RecordNotFound, 'tasks.taskNo');
    end;

    [Test]
    procedure Scenario_272_AC03_TaskWrites_UnknownRecord_MatchesHelp()
    var
        Request: JsonObject;
        NestedRequest: JsonObject;
        Children: JsonArray;
        ProjectNo: Text;
    begin
        // Issue #272, AC03 | Time: none | Risk: unknown records answer RecordNotFound since #300
        ProjectNo := NewProjectNo272();
        Request.Add('projectNo', 'X272UNKNOWN');
        Request.Add('taskNo', 'X100');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Task.Create", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Task.Update", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        Request.Replace('projectNo', ProjectNo);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Task.Update", Request, "Bifrost Error Code ori"::RecordNotFound, 'taskNo');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", Request), 'Success');
        NestedRequest.Add('lineNo', 99990000);
        NestedRequest.Add('operation', 'Update');
        Children.Add(NestedRequest);
        Request.Add('planningLines', Children);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Task.Update", Request, "Bifrost Error Code ori"::BusinessCentralError, 'operation');
    end;

    [Test]
    procedure Scenario_272_AC03_PlanningLineWrites_UnknownRecord_MatchesHelp()
    var
        Request: JsonObject;
        TaskRequest: JsonObject;
        ProjectNo: Text;
    begin
        // Issue #272, AC03 | Time: none | Risk: unknown records answer RecordNotFound since #300
        ProjectNo := NewProjectNo272();
        Request.Add('projectNo', 'X272UNKNOWN');
        Request.Add('taskNo', 'X100');
        Request.Add('lineNo', 10000);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.PlanningLine.Create", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.PlanningLine.Update", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        Request.Replace('projectNo', ProjectNo);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.PlanningLine.Create", Request, "Bifrost Error Code ori"::RecordNotFound, 'taskNo');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.PlanningLine.Update", Request, "Bifrost Error Code ori"::RecordNotFound, 'taskNo');
        TaskRequest.Add('projectNo', ProjectNo);
        TaskRequest.Add('taskNo', 'X100');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", TaskRequest), 'Success');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.PlanningLine.Update", Request, "Bifrost Error Code ori"::BusinessCentralError, 'lineNo');
    end;

    [Test]
    procedure Scenario_272_AC03_CreateWithCopy_RefusalsMatchHelp()
    var
        Request: JsonObject;
        TaskRequest: JsonObject;
        Tasks: JsonArray;
    begin
        // Issue #272, AC03 | Time: none | Risk: only Project.Create may document copyTasksFrom
        Request := Library.NewProjectRequest();
        Request.Add('copyTasksFrom', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Create", Request, "Bifrost Error Code ori"::RecordNotFound, 'copyTasksFrom');
        TaskRequest.Add('taskNo', 'X100');
        Tasks.Add(TaskRequest);
        Request.Add('tasks', Tasks);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Create", Request, "Bifrost Error Code ori"::ConflictingIdentifiers, 'copyTasksFrom');
    end;

    [Test]
    procedure Scenario_272_AC03_StatisticsReads_UnknownRecord_MatchesHelp()
    var
        Request: JsonObject;
    begin
        // Issue #272, AC03 | Time: none | Risk: BudgetVsActual.Get answers two codes for its two keys
        Request.Add('projectNo', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Statistics.Get", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.BudgetVsActual.Get", Request, "Bifrost Error Code ori"::RecordNotFound, 'projectNo');
        Request.Replace('projectNo', NewProjectNo272());
        Request.Add('taskNo', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.BudgetVsActual.Get", Request, "Bifrost Error Code ori"::RecordNotFound, 'taskNo');
    end;

    local procedure NewProjectNo272(): Text
    var
        Request: JsonObject;
    begin
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        exit(Request.GetText('projectNo'));
    end;

    local procedure AssertOwnErrorHelp(MessageType: Enum "Message Type ori"; HasRecordNotFound: Boolean; HasConflict: Boolean; var Checked: Integer)
    var
        Contract: Interface "Msg Contract ori";
        Errors: JsonArray;
        Parameters: JsonArray;
        Entry: JsonToken;
        Declared: List of [Text];
        Words: List of [Text];
        Word: Text;
    begin
        Errors := Library.ErrorHelp(1033, MessageType);
        Assert.AreEqual(Format(Errors), Format(Library.ErrorHelp(1039, MessageType)), 'The errors chapter is English in both languages: ' + Format(MessageType));
        Assert.AreEqual(Count(HasRecordNotFound), Library.ErrorHelpWords(Errors, "Bifrost Error Code ori"::RecordNotFound, Words), 'RecordNotFound: ' + Format(MessageType));
        Assert.AreEqual(Count(HasConflict), Library.ErrorHelpWords(Errors, "Bifrost Error Code ori"::ConflictingIdentifiers, Words), 'ConflictingIdentifiers: ' + Format(MessageType));
        Assert.AreEqual(MessageType = "Message Type ori"::"Projects.Project.Create", Format(Errors).Contains('copyTasksFrom'), 'copyTasksFrom: ' + Format(MessageType));
        Contract := MessageType;
        Contract.GetParameters(Parameters);
        foreach Entry in Parameters do begin
            Declared.Add(Entry.AsObject().GetText('name'));
            // The nested task number is written as in the refusal: tasks.taskNo.
            if (Entry.AsObject().GetText('name') = 'tasks') and Format(Entry).Contains('"taskNo"') then
                Declared.Add('tasks.taskNo');
        end;
        // A word such as projectNo is a request key, so it must be a key of this operation.
        foreach Entry in Errors do
            foreach Word in (Entry.AsObject().GetText('when') + ' ' + Entry.AsObject().GetText('fix')).Split(' ', ',', ';', ':', '(', ')') do
                if IsCamelCase(Word.TrimEnd('.')) then
                    Assert.IsTrue(Declared.Contains(Word.TrimEnd('.')), 'The help names ' + Word + ', which is not a parameter of ' + Format(MessageType));
        Checked += 1;
    end;

    local procedure Count(Present: Boolean): Integer
    begin
        if Present then
            exit(1);
        exit(0);
    end;

    local procedure IsCamelCase(Word: Text): Boolean
    begin
        if Word = '' then
            exit(false);
        exit((CopyStr(Word, 1, 1) = LowerCase(CopyStr(Word, 1, 1))) and (Word <> LowerCase(Word)));
    end;

    local procedure AssertPlanningType(Kind: Text; ExpectedType: Enum "Job Planning Line Type")
    var
        PlanningLine: Record "Job Planning Line";
        Request: JsonObject;
    begin
        Request := Library.NewPlanningRequest(Kind);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Request), 'Success');
        PlanningLine.Get(Request.GetText('projectNo'), 'X100', 10000);
        Assert.AreEqual(ExpectedType, PlanningLine.Type, 'Native line type must match the request');
        Assert.AreEqual(3, PlanningLine.Quantity, 'Native quantity must persist');
        Assert.AreEqual(7, PlanningLine."Unit Cost", 'Native cost must validate');
        Assert.AreEqual(11, PlanningLine."Unit Price", 'Native price must validate');
        Assert.AreEqual(21, PlanningLine."Total Cost", 'Native total cost must recalculate');
        Assert.AreEqual(33, PlanningLine."Total Price", 'Native total price must recalculate');
    end;

    [Test]
    procedure Scenario_275_ProjectCreate_RequiredInputNamesCorrection()
    var
        Request: JsonObject;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] An existing sentinel project and a valid new project request.
        Library.NewSentinelProject();
        Request := Library.NewProjectRequest();
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.Project.Create", Request, 'projectNo', 20);
    end;

    [Test]
    procedure Scenario_275_ProjectUpdate_RequiredInputNamesCorrection()
    var
        Request: JsonObject;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] An existing project and a change to its description.
        Request.Add('projectNo', Library.NewSentinelProject());
        Request.Add('description', 'X Must not be written');
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.Project.Update", Request, 'projectNo', 20);
    end;

    [Test]
    procedure Scenario_275_ProjectCopy_RequiredInputNamesCorrection()
    var
        Request: JsonObject;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] An existing source project and a free target number.
        Request.Add('projectNo', Library.NewSentinelProject());
        Request.Add('targetProjectNo', 'X275-COPY');
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.Project.Copy", Request, 'projectNo', 20);
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.Project.Copy", Request, 'targetProjectNo', 20);
    end;

    [Test]
    procedure Scenario_275_TaskCreate_RequiredInputNamesCorrection()
    var
        Request: JsonObject;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] An existing project and a free task number.
        Request.Add('projectNo', Library.NewSentinelProject());
        Request.Add('taskNo', 'X200');
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.Task.Create", Request, 'projectNo', 20);
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.Task.Create", Request, 'taskNo', 20);
    end;

    [Test]
    procedure Scenario_275_TaskUpdate_RequiredInputNamesCorrection()
    var
        Request: JsonObject;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] An existing task and a change to its description.
        Request.Add('projectNo', Library.NewSentinelProject());
        Request.Add('taskNo', 'X100');
        Request.Add('description', 'X Must not be written');
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.Task.Update", Request, 'projectNo', 20);
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.Task.Update", Request, 'taskNo', 20);
    end;

    [Test]
    procedure Scenario_275_PlanningLineCreate_RequiredInputNamesCorrection()
    var
        Request: JsonObject;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] An existing task and a new text line.
        Request.Add('projectNo', Library.NewSentinelProject());
        Request.Add('taskNo', 'X100');
        Request.Add('type', 'Text');
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.PlanningLine.Create", Request, 'projectNo', 20);
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.PlanningLine.Create", Request, 'taskNo', 20);
    end;

    [Test]
    procedure Scenario_275_PlanningLineUpdate_RequiredInputNamesCorrection()
    var
        Request: JsonObject;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] An existing planning line and a change to its description.
        Request.Add('projectNo', Library.NewSentinelProject());
        Request.Add('taskNo', 'X100');
        Request.Add('lineNo', 10000);
        Request.Add('description', 'X Must not be written');
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.PlanningLine.Update", Request, 'projectNo', 20);
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.PlanningLine.Update", Request, 'taskNo', 20);
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.PlanningLine.Update", Request, 'lineNo', 0);
    end;

    [Test]
    procedure Scenario_275_NestedAndOptionalInput_NamesPathAndConstraint()
    var
        Request: JsonObject;
        Response: JsonObject;
        Errors: JsonArray;
        ErrorToken: JsonToken;
        Expected: List of [Text];
        Step: Text;
        AllSteps: Text;
        Before: Text;
        LanguageId: Integer;
        PreviousLanguage: Integer;
        Index: Integer;
    begin
        // Issue #275 | Time: fixed invalid ISO date | Risk: None
        // [GIVEN] A valid project number with one violation of every declared constraint, also in nested lines.
        Request.ReadFrom('{"description":7,"startingDate":"2026-02-30","tasks":[5,{"taskType":"Wrong","indentation":-1,"planningLines":[{"lineNo":0,"quantity":"2","lineType":"Budget"}]}]}');
        Request.Add('projectNo', Library.NewSentinelProject());
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in Library.RefusalLanguages() do begin
            GlobalLanguage(LanguageId);
            Clear(Expected);
            Expected.Add(Library.LocalizedText('Correct description. The value must be: a JSON string with at most 100 characters.', 'Leiðréttu description. Gildið á að vera: JSON-strengur sem er að hámarki 100 stafir.'));
            Expected.Add(Library.LocalizedText('Correct startingDate. The value must be: a valid date as a JSON string in the format YYYY-MM-DD.', 'Leiðréttu startingDate. Gildið á að vera: gild dagsetning sem JSON-strengur á sniðinu YYYY-MM-DD.'));
            Expected.Add(Library.LocalizedText('Correct tasks[0]. The value must be: a JSON object.', 'Leiðréttu tasks[0]. Gildið á að vera: JSON-hlutur.'));
            Expected.Add(Library.MissingNextStep('tasks[1].taskNo', 20));
            Expected.Add(Library.LocalizedText('Correct tasks[1].taskType. The value must be: one of these JSON strings: Posting, Heading, Total, Begin-Total, End-Total.', 'Leiðréttu tasks[1].taskType. Gildið á að vera: einn af þessum JSON-strengjum: Posting, Heading, Total, Begin-Total, End-Total.'));
            Expected.Add(Library.LocalizedText('Correct tasks[1].indentation. The value must be: a whole JSON number from 0 to 2147483647, without quotation marks.', 'Leiðréttu tasks[1].indentation. Gildið á að vera: heil JSON-tala frá 0 til 2147483647, án gæsalappa.'));
            Expected.Add(Library.WrongTypeNextStep('tasks[1].planningLines[0].lineNo', 0));
            Expected.Add(Library.LocalizedText('Correct tasks[1].planningLines[0].quantity. The value must be: a JSON number, without quotation marks.', 'Leiðréttu tasks[1].planningLines[0].quantity. Gildið á að vera: JSON-tala, án gæsalappa.'));

            // [WHEN] The request goes through the public dispatcher.
            Before := Library.BusinessSnapshot();
            Response := Library.DispatchPublic("Message Type ori"::"Projects.Project.Update", Request);

            // [THEN] Every entry names its own path and constraint, in order, and the top level names them all.
            Assert.AreEqual('MultipleErrors', Response.GetText('code'), 'The top-level code must stay.');
            Errors := Response.GetArray('errors');
            Assert.AreEqual(Expected.Count(), Errors.Count(), 'The collected errors must stay: ' + Format(Response));
            Index := 0;
            AllSteps := '';
            foreach ErrorToken in Errors do begin
                Index += 1;
                Step := Expected.Get(Index);
                Assert.AreEqual(Step, ErrorToken.AsObject().GetText('nextStep'), 'The entry must name its correction.');
                AllSteps += Step + ' ';
            end;
            Assert.AreEqual(AllSteps.TrimEnd(), Response.GetText('nextStep'), 'The top level must name every correction.');
            Assert.IsTrue(Before = Library.BusinessSnapshot(), 'The refused request must not change business data.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    procedure Scenario_275_ManyErrors_TopLevelListsTenAndPointsToTheRest()
    var
        Request: JsonObject;
        Response: JsonObject;
        Tasks: JsonArray;
        LanguageId: Integer;
        PreviousLanguage: Integer;
        Index: Integer;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] Eleven tasks that are not JSON objects.
        for Index := 0 to 10 do
            Tasks.Add(Index);
        Request.Add('projectNo', Library.NewSentinelProject());
        Request.Add('tasks', Tasks);
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in Library.RefusalLanguages() do begin
            GlobalLanguage(LanguageId);
            // [WHEN] The request goes through the public dispatcher.
            Response := Library.DispatchPublic("Message Type ori"::"Projects.Project.Update", Request);
            // [THEN] All eleven errors are returned; the top level lists ten corrections and points to the rest.
            Assert.AreEqual(11, Response.GetArray('errors').Count(), 'Every error must be returned.');
            Assert.IsTrue(Response.GetText('nextStep').Contains('tasks[9]'), 'The tenth correction must be listed.');
            Assert.IsFalse(Response.GetText('nextStep').Contains('tasks[10]'), 'The eleventh correction must not be listed.');
            Assert.IsTrue(Response.GetText('nextStep').EndsWith(Library.LocalizedText('Then correct the other entries in errors.', 'Leiðréttu síðan aðrar færslur í errors.')), 'The top level must point to the other entries.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>#305 AC1/AC3: every field and refusal code of the project and task writes is in the help, in both languages.</summary>
    [Test]
    procedure Issue305_AC3_ProjectAndTaskWrites_AnswersAreInHelp()
    var
        ProjectRequest: JsonObject;
        TaskRequest: JsonObject;
        UpdateRequest: JsonObject;
        MissingRequest: JsonObject;
        LanguageId: Integer;
    begin
        // [GIVEN] A project of our own for each language.
        foreach LanguageId in Library.SupportedLanguages() do begin
            ProjectRequest := Library.NewProjectRequest();
            Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", ProjectRequest), 'Success');
            Clear(UpdateRequest);
            UpdateRequest.Add('projectNo', ProjectRequest.GetText('projectNo'));
            UpdateRequest.Add('description', 'X updated');
            Clear(TaskRequest);
            TaskRequest.Add('projectNo', ProjectRequest.GetText('projectNo'));
            TaskRequest.Add('taskNo', 'X100');
            // [WHEN] Each write succeeds. [THEN] The help lists every field it returns.
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Project.Update", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Project.Update", UpdateRequest), '');
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Task.Create", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Task.Create", TaskRequest), '');
            TaskRequest.Add('description', 'X updated');
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Task.Update", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Task.Update", TaskRequest), '');
        end;
        // [THEN] The help lists every refusal code.
        Library.AssertSharedRefusalsInHelp("Message Type ori"::"Projects.Project.Update", UpdateRequest, 'projectNo');
        Library.AssertSharedRefusalsInHelp("Message Type ori"::"Projects.Task.Create", TaskRequest, 'projectNo');
        Library.AssertSharedRefusalsInHelp("Message Type ori"::"Projects.Task.Update", TaskRequest, 'projectNo');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Task.Create", MissingRequest, 'MultipleErrors');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Task.Update", MissingRequest, 'MultipleErrors');
        MissingRequest := UpdateRequest.Clone().AsObject();
        MissingRequest.Replace('projectNo', 'X-NOT-FOUND');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.Update", MissingRequest, 'RecordNotFound');
        MissingRequest := TaskRequest.Clone().AsObject();
        MissingRequest.Replace('taskNo', 'X-NOT-FOUND');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Task.Update", MissingRequest, 'RecordNotFound');
    end;

    /// <summary>#296: every code and field that Project.Create returns is in its help in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_296_AC1_ProjectCreateHelp()
    var
        Request: JsonObject;
    begin
        Request := Library.NewProjectRequest();
        Library.AssertWritesInHelp("Message Type ori"::"Projects.Project.Create", Request, Library.NewProjectRequest());
        Request := Library.NewProjectRequest();
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.Create", Library.RequestWithout(Request, 'projectNo'), 'MissingParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.Create", Library.RequestWith(Request, 'projectNo', '5'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.Create", Library.RequestWith(Request, 'copyDimensions', 'true'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.Create", Library.RequestWith(Request, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.Create", Library.RequestWith(Request, 'billToCustomerNo', '"XNOSUCHCUSTOMER"'), 'RecordNotFound');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.Project.Create", Request, 'InvalidParameter');
        Library.AssertHelpComplete("Message Type ori"::"Projects.Project.Create", '');
    end;

    /// <summary>#296: every code and field that PlanningLine.Create returns is in its help in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_296_AC1_PlanningLineCreateHelp()
    var
        Request: JsonObject;
    begin
        Request := Library.NewPlanningRequest('Resource');
        Library.AssertWritesInHelp("Message Type ori"::"Projects.PlanningLine.Create", Request, Library.RequestWith(Request, 'lineNo', '20000'));
        Request := Library.RequestWith(Request, 'lineNo', '30000');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.Create", Library.RequestWithout(Request, 'projectNo'), 'MissingParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.Create", Library.RequestWith(Request, 'quantity', '"x"'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.Create", Library.RequestWith(Request, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.Create", Library.RequestWith(Request, 'no', '"XNOSUCHRESOURCE"'), 'BusinessCentralError');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.PlanningLine.Create", Request, 'InvalidParameter');
        Library.AssertHelpComplete("Message Type ori"::"Projects.PlanningLine.Create", '');
        Assert.IsFalse(Library.HelpChapter("Message Type ori"::"Projects.PlanningLine.Create", 'parameters').Contains('price lookup'), 'Only a changed quantity runs the price lookup on an existing line.');
    end;

    /// <summary>#296: every code and field that PlanningLine.Update returns is in its help, and the help tells about the price lookup.</summary>
    [Test]
    procedure Scenario_296_AC2_PlanningLineUpdateHelp()
    var
        Create: JsonObject;
        Request: JsonObject;
    begin
        Create := Library.NewPlanningRequest('Resource');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Create), 'Success');
        Request.Add('projectNo', Create.GetText('projectNo'));
        Request.Add('taskNo', Create.GetText('taskNo'));
        Request.Add('lineNo', Create.GetInteger('lineNo'));
        Request.Add('quantity', 4);
        Library.AssertWritesInHelp("Message Type ori"::"Projects.PlanningLine.Update", Request, Library.RequestWith(Request, 'quantity', '5'));
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.Update", Library.RequestWithout(Request, 'projectNo'), 'MissingParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.Update", Library.RequestWith(Request, 'quantity', '"x"'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.Update", Library.RequestWith(Request, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.Update", Library.RequestWith(Request, 'lineNo', '99999'), 'BusinessCentralError');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.PlanningLine.Update", Request, 'InvalidParameter');
        Library.AssertHelpComplete("Message Type ori"::"Projects.PlanningLine.Update", '');
        Assert.IsTrue(Library.HelpChapter("Message Type ori"::"Projects.PlanningLine.Update", 'parameters').Contains('runs the standard price lookup'), 'The quantity field tells about the price lookup.');
        Assert.IsTrue(Library.HelpChapter("Message Type ori"::"Projects.PlanningLine.Update", 'parameters').Contains('Send unitCost and unitPrice in the same call'), 'The quantity field tells how to set the prices.');
    end;

    /// <summary>#296: nested planning lines tell about the price lookup only where the call can change an existing line.</summary>
    [Test]
    procedure Scenario_296_AC2_NestedQuantityHelp()
    begin
        Assert.IsFalse(Library.HelpChapter("Message Type ori"::"Projects.Project.Create", 'parameters').Contains('price lookup'), 'Project.Create only makes new planning lines.');
        Assert.IsFalse(Library.HelpChapter("Message Type ori"::"Projects.Task.Create", 'parameters').Contains('price lookup'), 'Task.Create only makes new planning lines.');
        Assert.IsTrue(Library.HelpChapter("Message Type ori"::"Projects.Project.Update", 'parameters').Contains('On an existing line a new quantity'), 'Project.Update can change an existing planning line.');
        Assert.IsTrue(Library.HelpChapter("Message Type ori"::"Projects.Task.Update", 'parameters').Contains('On an existing line a new quantity'), 'Task.Update can change an existing planning line.');
    end;

    /// <summary>#352 AC1: a new planning line without a type is a Resource line, on every path that creates one.</summary>
    [Test]
    procedure Issue352_AC1_OmittedTypeOnNewLine_IsResource()
    var
        LanguageId: Integer;
    begin
        foreach LanguageId in Library.SupportedLanguages() do begin
            AssertNewLineIsResource(LanguageId, "Message Type ori"::"Projects.PlanningLine.Create");
            AssertNewLineIsResource(LanguageId, "Message Type ori"::"Projects.Task.Create");
            AssertNewLineIsResource(LanguageId, "Message Type ori"::"Projects.Task.Update");
            AssertNewLineIsResource(LanguageId, "Message Type ori"::"Projects.Project.Create");
            AssertNewLineIsResource(LanguageId, "Message Type ori"::"Projects.Project.Update");
        end;
    end;

    /// <summary>#352 AC1: an item number without a type is read as a resource number, so the call is refused and nothing is written.</summary>
    [Test]
    procedure Issue352_AC1_OmittedTypeWithItemNo_IsRefused()
    var
        PlanningLine: Record "Job Planning Line";
        Request: JsonObject;
        LanguageId: Integer;
    begin
        Request := Library.RequestWithout(Library.NewPlanningRequest('Item'), 'type');
        foreach LanguageId in Library.SupportedLanguages() do begin
            Library.AssertStatus(Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.PlanningLine.Create", Request), 'Error');
            PlanningLine.SetRange("Job No.", Request.GetText('projectNo'));
            Assert.RecordIsEmpty(PlanningLine);
        end;
    end;

    /// <summary>#352 AC2: a change without a type keeps the type of an existing planning line, on every path that changes one.</summary>
    [Test]
    procedure Issue352_AC2_OmittedTypeOnExistingLine_IsKept()
    var
        LanguageId: Integer;
    begin
        foreach LanguageId in Library.SupportedLanguages() do begin
            AssertExistingTypeIsKept(LanguageId, "Message Type ori"::"Projects.PlanningLine.Update");
            AssertExistingTypeIsKept(LanguageId, "Message Type ori"::"Projects.Task.Update");
            AssertExistingTypeIsKept(LanguageId, "Message Type ori"::"Projects.Project.Update");
        end;
    end;

    /// <summary>#352 AC1 to AC4: the help of each message type says only what applies to it, in the same English text in both languages.</summary>
    [Test]
    procedure Issue352_AC3_TypeHelp_StatesWhatOmittingDoes()
    begin
        AssertTypeHelp("Message Type ori"::"Projects.PlanningLine.Create", 'type', true, false);
        AssertTypeHelp("Message Type ori"::"Projects.Task.Create", 'planningLines.type', true, false);
        AssertTypeHelp("Message Type ori"::"Projects.Project.Create", 'tasks.planningLines.type', true, false);
        AssertTypeHelp("Message Type ori"::"Projects.Task.Update", 'planningLines.type', true, true);
        AssertTypeHelp("Message Type ori"::"Projects.Project.Update", 'tasks.planningLines.type', true, true);
        AssertTypeHelp("Message Type ori"::"Projects.PlanningLine.Update", 'type', false, true);
    end;

    /// <summary>#353 AC1 to AC3: what an update stores when description is omitted or sent, on every path that changes a planning line.</summary>
    [Test]
    procedure Issue353_AC3_UpdateDescription_StoredLine()
    var
        LanguageId: Integer;
    begin
        foreach LanguageId in Library.SupportedLanguages() do begin
            AssertStoredDescriptions(LanguageId, "Message Type ori"::"Projects.PlanningLine.Update");
            AssertStoredDescriptions(LanguageId, "Message Type ori"::"Projects.Task.Update");
            AssertStoredDescriptions(LanguageId, "Message Type ori"::"Projects.Project.Update");
        end;
    end;

    /// <summary>#353 AC1: a number that does not exist is refused, and the line keeps its number and description.</summary>
    [Test]
    procedure Issue353_AC1_UnknownNo_IsRefusedAndKeepsDescription()
    var
        PlanningLine: Record "Job Planning Line";
        Seeded: JsonObject;
        Change: JsonObject;
        LanguageId: Integer;
    begin
        Seeded := Library.NewPlanningRequest('Resource');
        Seeded.Add('description', CustomDescriptionTok);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Seeded), 'Success');
        Change.Add('projectNo', Seeded.GetText('projectNo'));
        Change.Add('taskNo', 'X100');
        Change.Add('lineNo', 10000);
        Change.Add('no', 'X353-NOT-THERE');
        foreach LanguageId in Library.SupportedLanguages() do begin
            Library.AssertStatus(Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.PlanningLine.Update", Change), 'Error');
            PlanningLine.Get(Seeded.GetText('projectNo'), 'X100', 10000);
            Assert.AreEqual(Seeded.GetText('no'), PlanningLine."No.", 'The number stays after a refusal.');
            Assert.AreEqual(CustomDescriptionTok, PlanningLine.Description, 'The description stays after a refusal.');
        end;
    end;

    /// <summary>#353 AC1 to AC3: the help of each message type says only what applies to it, in the same English text in both languages.</summary>
    [Test]
    procedure Issue353_AC2_DescriptionHelp_StatesWhatOmittingDoes()
    var
        Notes: Text;
        LanguageId: Integer;
        PreviousLanguage: Integer;
        Contract: Interface "Msg Contract ori";
        TypeClearsTok: Label 'Sending type clears no and description, so send no and description with it; no then fills in the standard name or description of the record.', Locked = true;
    begin
        AssertDescriptionHelp("Message Type ori"::"Projects.PlanningLine.Create", 'description', true, false);
        AssertDescriptionHelp("Message Type ori"::"Projects.Task.Create", 'planningLines.description', true, false);
        AssertDescriptionHelp("Message Type ori"::"Projects.Project.Create", 'tasks.planningLines.description', true, false);
        AssertDescriptionHelp("Message Type ori"::"Projects.Task.Update", 'planningLines.description', true, true);
        AssertDescriptionHelp("Message Type ori"::"Projects.Project.Update", 'tasks.planningLines.description', true, true);
        AssertDescriptionHelp("Message Type ori"::"Projects.PlanningLine.Update", 'description', false, true);

        Contract := "Message Type ori"::"Projects.PlanningLine.Update";
        foreach LanguageId in Library.SupportedLanguages() do begin
            PreviousLanguage := GlobalLanguage();
            GlobalLanguage(LanguageId);
            Contract.GetNotes(Notes);
            GlobalLanguage(PreviousLanguage);
            Assert.IsTrue(Notes.Contains(TypeClearsTok), 'The notes say what type does to no and description: ' + Format(LanguageId));
        end;
    end;

    local procedure AssertStoredDescriptions(LanguageId: Integer; MessageType: Enum "Message Type ori")
    var
        PlanningLine: Record "Job Planning Line";
        Project: Record Job;
        Seeded: JsonObject;
        ItemLine: JsonObject;
        ProjectNo: Code[20];
        ResourceA: Code[20];
        ResourceB: Code[20];
        ItemNo: Code[20];
    begin
        // [GIVEN] Two resources with different names and an item, and one line for a resource and one for the item, created without a description.
        Seeded := Library.NewPlanningRequest('Resource');
        ProjectNo := CopyStr(Seeded.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        ResourceA := CopyStr(Seeded.GetText('no'), 1, MaxStrLen(ResourceA));
        NameResource(ResourceA, ResourceANameTok);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Seeded), 'Success');
        PlanningLine.Get(ProjectNo, 'X100', 10000);
        Assert.AreEqual(ResourceANameTok, PlanningLine.Description, 'A new line takes the name of the resource.');

        Project.Get(ProjectNo);
        ItemNo := Library.SeedPlanningMaster(Project."Bill-to Customer No.", 'Item');
        ItemLine.Add('projectNo', ProjectNo);
        ItemLine.Add('taskNo', 'X100');
        ItemLine.Add('lineNo', 20000);
        ItemLine.Add('type', 'Item');
        ItemLine.Add('no', ItemNo);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", ItemLine), 'Success');
        PlanningLine.Get(ProjectNo, 'X100', 20000);
        Assert.AreEqual(ItemDescriptionTok, PlanningLine.Description, 'A new line takes the description of the item.');

        ResourceB := Library.SeedPlanningMaster(Project."Bill-to Customer No.", 'Resource');
        NameResource(ResourceB, ResourceBNameTok);

        // [WHEN] A line with a custom description is changed. [THEN] The stored description is what the help says.
        // Neither type nor no: the text stays.
        AssertDescriptionAfter(LanguageId, MessageType, ProjectNo, 10000, '', '', '', ResourceA, CustomDescriptionTok);
        // (b) The same resource without a type: the text stays.
        AssertDescriptionAfter(LanguageId, MessageType, ProjectNo, 10000, '', ResourceA, '', ResourceA, CustomDescriptionTok);
        // (a) Another resource: the name of that resource.
        AssertDescriptionAfter(LanguageId, MessageType, ProjectNo, 10000, '', ResourceB, '', ResourceB, ResourceBNameTok);
        // (e) The same type and the same resource: the name of the resource.
        AssertDescriptionAfter(LanguageId, MessageType, ProjectNo, 10000, 'Resource', ResourceB, '', ResourceB, ResourceBNameTok);
        // (c) Another resource with a description: the text that was sent.
        AssertDescriptionAfter(LanguageId, MessageType, ProjectNo, 10000, '', ResourceA, SentDescriptionTok, ResourceA, SentDescriptionTok);
        // (d) The same item: the description of the item.
        AssertDescriptionAfter(LanguageId, MessageType, ProjectNo, 20000, '', ItemNo, '', ItemNo, ItemDescriptionTok);
        // (f) A type without a number: both are empty.
        AssertDescriptionAfter(LanguageId, MessageType, ProjectNo, 10000, 'Resource', '', '', '', '');
    end;

    // Gives the line a custom description, sends one change and compares the stored line. An empty value is not sent.
    local procedure AssertDescriptionAfter(LanguageId: Integer; MessageType: Enum "Message Type ori"; ProjectNo: Code[20]; LineNo: Integer; TypeText: Text; No: Code[20]; Description: Text; ExpectedNo: Code[20]; ExpectedDescription: Text)
    var
        PlanningLine: Record "Job Planning Line";
        NoProject: JsonObject;
        Change: JsonObject;
        Context: Text;
    begin
        PlanningLine.Get(ProjectNo, 'X100', LineNo);
        PlanningLine.Validate(Description, CustomDescriptionTok);
        PlanningLine.Modify(true);

        Change.Add('lineNo', LineNo);
        Change.Add('planningDate', '2026-10-17');
        if TypeText <> '' then
            Change.Add('type', TypeText);
        if No <> '' then
            Change.Add('no', No);
        if Description <> '' then
            Change.Add('description', Description);
        Change.WriteTo(Context);
        Context := Format(MessageType) + ' ' + Format(LanguageId) + ' ' + Context;
        SendLine(LanguageId, MessageType, ProjectNo, 'X100', Change, NoProject);

        PlanningLine.Get(ProjectNo, 'X100', LineNo);
        Assert.AreEqual(ExpectedDescription, PlanningLine.Description, 'Description: ' + Context);
        Assert.AreEqual(ExpectedNo, PlanningLine."No.", 'Number: ' + Context);
        Assert.AreEqual(20261017D, PlanningLine."Planning Date", 'The change is stored: ' + Context);
    end;

    local procedure NameResource(ResourceNo: Code[20]; NewName: Text[100])
    var
        Resource: Record Resource;
    begin
        Resource.Get(ResourceNo);
        Resource.Validate(Name, NewName);
        Resource.Modify(true);
    end;

    local procedure AssertDescriptionHelp(MessageType: Enum "Message Type ori"; Path: Text; NewLine: Boolean; ExistingLine: Boolean)
    var
        Entry: JsonObject;
        Expected: Text;
        Context: Text;
        LanguageId: Integer;
        DescriptionTok: Label 'Native planning line description.', Locked = true;
        NewLineTok: Label ' Omitted on a new line: the name or description of the record in no.', Locked = true;
        ExistingLineTok: Label ' Omitted on an existing line (operation Update): the current text is kept when neither type nor no is sent. Sending type or no can replace or clear it. To keep or set a text, send description in the same call.', Locked = true;
    begin
        Expected := DescriptionTok;
        if NewLine then
            Expected += NewLineTok;
        if ExistingLine then
            Expected += ExistingLineTok;
        foreach LanguageId in Library.SupportedLanguages() do begin
            Context := Format(MessageType) + ' ' + Path + ' ' + Format(LanguageId);
            Entry := ServedParameter(LanguageId, MessageType, Path);
            Assert.AreEqual(Expected, Entry.GetText('description'), Context);
            // The contract itself stays as it was.
            Assert.IsFalse(Entry.GetBoolean('required'), 'description stays optional: ' + Context);
            Assert.AreEqual(100, Entry.GetInteger('maxLength'), 'The length stays: ' + Context);
        end;
    end;

    local procedure AssertNewLineIsResource(LanguageId: Integer; MessageType: Enum "Message Type ori")
    var
        PlanningLine: Record "Job Planning Line";
        ProjectRequest: JsonObject;
        Seeded: JsonObject;
        Line: JsonObject;
        ProjectNo: Text;
        TaskNo: Text;
    begin
        // [GIVEN] A project with task X100, and a resource.
        Seeded := Library.NewPlanningRequest('Resource');
        ProjectNo := Seeded.GetText('projectNo');
        TaskNo := 'X100';
        case MessageType of
            "Message Type ori"::"Projects.Task.Create":
                TaskNo := 'X200';
            "Message Type ori"::"Projects.Project.Create":
                begin
                    // The resource must fit the customer of the new project.
                    ProjectRequest := Library.NewProjectRequest();
                    ProjectNo := ProjectRequest.GetText('projectNo');
                    Seeded.Replace('no', Library.SeedPlanningMaster(CopyStr(ProjectRequest.GetText('billToCustomerNo'), 1, 20), 'Resource'));
                end;
        end;

        // [WHEN] A new line with the resource number and no type is sent.
        Line.Add('lineNo', 20000);
        Line.Add('no', Seeded.GetText('no'));
        Line.Add('quantity', 2);
        SendLine(LanguageId, MessageType, ProjectNo, TaskNo, Line, ProjectRequest);

        // [THEN] The stored line is a Resource line with that number.
        PlanningLine.Get(ProjectNo, TaskNo, 20000);
        Assert.AreEqual("Job Planning Line Type"::Resource, PlanningLine.Type, 'A new line without a type is a Resource line: ' + Format(MessageType));
        Assert.AreEqual(Seeded.GetText('no'), PlanningLine."No.", 'Resource number: ' + Format(MessageType));
        Assert.AreEqual(2, PlanningLine.Quantity, 'Quantity: ' + Format(MessageType));
    end;

    local procedure AssertExistingTypeIsKept(LanguageId: Integer; MessageType: Enum "Message Type ori")
    var
        PlanningLine: Record "Job Planning Line";
        NoProject: JsonObject;
        Seeded: JsonObject;
        TextLine: JsonObject;
        Change: JsonObject;
        ProjectNo: Text;
        ItemNo: Text;
    begin
        // [GIVEN] An Item line and a Text line.
        Seeded := Library.NewPlanningRequest('Item');
        ProjectNo := Seeded.GetText('projectNo');
        ItemNo := Seeded.GetText('no');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Seeded), 'Success');
        TextLine.Add('projectNo', ProjectNo);
        TextLine.Add('taskNo', 'X100');
        TextLine.Add('lineNo', 20000);
        TextLine.Add('type', 'Text');
        TextLine.Add('description', 'X before');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", TextLine), 'Success');

        // [WHEN] Each line is changed without a type.
        Change.Add('lineNo', 10000);
        Change.Add('quantity', 5);
        SendLine(LanguageId, MessageType, ProjectNo, 'X100', Change, NoProject);
        Clear(Change);
        Change.Add('lineNo', 20000);
        Change.Add('description', 'X after');
        SendLine(LanguageId, MessageType, ProjectNo, 'X100', Change, NoProject);

        // [THEN] The change is stored and the type is the same.
        PlanningLine.Get(ProjectNo, 'X100', 10000);
        Assert.AreEqual("Job Planning Line Type"::Item, PlanningLine.Type, 'The Item line keeps its type: ' + Format(MessageType));
        Assert.AreEqual(ItemNo, PlanningLine."No.", 'The Item line keeps its number: ' + Format(MessageType));
        Assert.AreEqual(5, PlanningLine.Quantity, 'The quantity changes: ' + Format(MessageType));
        PlanningLine.Get(ProjectNo, 'X100', 20000);
        Assert.AreEqual("Job Planning Line Type"::Text, PlanningLine.Type, 'The Text line keeps its type: ' + Format(MessageType));
        Assert.AreEqual('X after', PlanningLine.Description, 'The description changes: ' + Format(MessageType));
    end;

    // Sends one planning line on its own or nested. A nested line of an Update is changed when it exists and created when it does not.
    local procedure SendLine(LanguageId: Integer; MessageType: Enum "Message Type ori"; ProjectNo: Text; TaskNo: Text; Line: JsonObject; ProjectRequest: JsonObject)
    var
        PlanningLine: Record "Job Planning Line";
        Request: JsonObject;
        Task: JsonObject;
        Lines: JsonArray;
        Tasks: JsonArray;
    begin
        if MessageType in ["Message Type ori"::"Projects.PlanningLine.Create", "Message Type ori"::"Projects.PlanningLine.Update"] then begin
            Request := Line.Clone().AsObject();
            Request.Add('projectNo', ProjectNo);
            Request.Add('taskNo', TaskNo);
            Library.AssertStatus(Library.DispatchInLanguage(LanguageId, MessageType, Request), 'Success');
            exit;
        end;
        if PlanningLine.Get(ProjectNo, TaskNo, Line.GetInteger('lineNo')) then
            Line.Add('operation', 'Update');
        Lines.Add(Line);
        Task.Add('taskNo', TaskNo);
        Task.Add('planningLines', Lines);
        case MessageType of
            "Message Type ori"::"Projects.Task.Create", "Message Type ori"::"Projects.Task.Update":
                begin
                    Request := Task;
                    Request.Add('projectNo', ProjectNo);
                end;
            "Message Type ori"::"Projects.Project.Create":
                begin
                    Request := ProjectRequest;
                    Tasks.Add(Task);
                    Request.Add('tasks', Tasks);
                end;
            "Message Type ori"::"Projects.Project.Update":
                begin
                    Task.Add('operation', 'Update');
                    Tasks.Add(Task);
                    Request.Add('projectNo', ProjectNo);
                    Request.Add('tasks', Tasks);
                end;
        end;
        Library.AssertStatus(Library.DispatchInLanguage(LanguageId, MessageType, Request), 'Success');
    end;

    local procedure AssertTypeHelp(MessageType: Enum "Message Type ori"; Path: Text; NewLine: Boolean; ExistingLine: Boolean)
    var
        Expected: Text;
        LanguageId: Integer;
        TypeTok: Label 'Native planning line type: Resource, Item, G/L Account or Text.', Locked = true;
        NewLineTok: Label ' Omitted on a new line: Resource.', Locked = true;
        ExistingLineTok: Label ' Omitted on an existing line (operation Update): the current type is kept.', Locked = true;
    begin
        Expected := TypeTok;
        if NewLine then
            Expected += NewLineTok;
        if ExistingLine then
            Expected += ExistingLineTok;
        foreach LanguageId in Library.SupportedLanguages() do
            AssertServedType(LanguageId, MessageType, Path, Expected);
    end;

    local procedure AssertServedType(LanguageId: Integer; MessageType: Enum "Message Type ori"; Path: Text; Expected: Text)
    var
        Entry: JsonObject;
        Context: Text;
        Allowed: Text;
    begin
        Context := Format(MessageType) + ' ' + Path + ' ' + Format(LanguageId);
        Entry := ServedParameter(LanguageId, MessageType, Path);
        Assert.AreEqual(Expected, Entry.GetText('description'), Context);
        // The contract itself stays as it was.
        Assert.IsFalse(Entry.GetBoolean('required'), 'type stays optional: ' + Context);
        Assert.IsFalse(Entry.Contains('default') or Entry.Contains('defaultValue'), 'No default key is added: ' + Context);
        Entry.GetArray('allowed').WriteTo(Allowed);
        Assert.AreEqual('["Resource","Item","G/L Account","Text"]', Allowed, 'The allowed values stay: ' + Context);
    end;

    // Reads one parameter of the served help. Path names the parameter with its parents, for example planningLines.type.
    local procedure ServedParameter(LanguageId: Integer; MessageType: Enum "Message Type ori"; Path: Text) Entry: JsonObject
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Served: JsonObject;
        Level: JsonArray;
        Token: JsonToken;
        PreviousLanguage: Integer;
        Context: Text;
        Name: Text;
        Found: Boolean;
    begin
        Context := Format(MessageType) + ' ' + Path + ' ' + Format(LanguageId);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Found := ContractMgt.GetContract(MessageType, Served);
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(Found, 'The help is served: ' + Context);

        Level := Served.GetArray('parameters');
        foreach Name in Path.Split('.') do begin
            Found := false;
            foreach Token in Level do
                if not Found then
                    if Token.AsObject().GetText('name') = Name then begin
                        Entry := Token.AsObject();
                        Found := true;
                    end;
            Assert.IsTrue(Found, 'Parameter ' + Name + ' is in the help: ' + Context);
            if Entry.Contains('children') then
                Level := Entry.GetArray('children');
        end;
    end;

    /// <summary>Issue #344 AC1, AC2 and AC4: the project, task, planning line and amount examples run and match the answers.</summary>
    [Test]
    [HandlerFunctions('EndingDateMessage344')]
    procedure Issue344_AC2_ProjectExamplesRun()
    var
        PlanningRequest: JsonObject;
        Data: JsonObject;
        ProjectNo: Text;
        LanguageId: Integer;
    begin
        foreach LanguageId in Library.SupportedLanguages() do begin
            // [GIVEN] Other records hold the numbers in the examples.
            Library.OccupyExampleNumbers();
            // [GIVEN] A project with a task, and a resource with prices.
            PlanningRequest := Library.NewPlanningRequest('Resource');
            ProjectNo := PlanningRequest.GetText('projectNo');
            // [WHEN] Each example is sent with these numbers. [THEN] It succeeds with the answer the help shows.
            Data := ProjectExample("Message Type ori"::"Projects.Task.Create", ProjectNo);
            Library.AssertExampleRuns(LanguageId, "Message Type ori"::"Projects.Task.Create", Data);
            RunProjectExample(LanguageId, "Message Type ori"::"Projects.Task.Update", ProjectNo);
            Data := ProjectExample("Message Type ori"::"Projects.PlanningLine.Create", ProjectNo);
            Data.Replace('no', PlanningRequest.GetText('no'));
            Library.AssertExampleRuns(LanguageId, "Message Type ori"::"Projects.PlanningLine.Create", Data);
            RunProjectExample(LanguageId, "Message Type ori"::"Projects.PlanningLine.Update", ProjectNo);
            RunProjectExample(LanguageId, "Message Type ori"::"Projects.Project.Update", ProjectNo);
            RunProjectExample(LanguageId, "Message Type ori"::"Projects.Statistics.Get", ProjectNo);
            RunProjectExample(LanguageId, "Message Type ori"::"Projects.BudgetVsActual.Get", ProjectNo);
            Data := ProjectExample("Message Type ori"::"Projects.Project.Copy", ProjectNo);
            Data.Replace('targetProjectNo', CopyStr('Y' + ProjectNo, 1, 20));
            Library.AssertExampleRuns(LanguageId, "Message Type ori"::"Projects.Project.Copy", Data);
            RunProjectExample(LanguageId, "Message Type ori"::"Projects.Project.SetStatus", ProjectNo);
        end;
    end;

    // Business Central shows this message when a project is completed and its ending date is not the work date.
    [MessageHandler]
    procedure EndingDateMessage344(MessageText: Text[1024])
    begin
        Assert.AreNotEqual('', MessageText, 'Native ending date message');
    end;

    local procedure RunProjectExample(LanguageId: Integer; MessageType: Enum "Message Type ori"; ProjectNo: Text)
    begin
        Library.AssertExampleRuns(LanguageId, MessageType, ProjectExample(MessageType, ProjectNo));
    end;

    local procedure ProjectExample(MessageType: Enum "Message Type ori"; ProjectNo: Text) Data: JsonObject
    begin
        Data := Library.ExampleData(MessageType);
        Data.Replace('projectNo', ProjectNo);
    end;
}
