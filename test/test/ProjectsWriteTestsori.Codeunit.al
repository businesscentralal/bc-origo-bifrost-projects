namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Setup;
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
    procedure Scenario_AC01_BadNativeCustomer_ReturnsBCError()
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
        Assert.AreEqual('BusinessCentralError', Response.GetText('code'), 'BC field validation must surface through the contract');
        Assert.IsFalse(Project.Get(Request.GetText('projectNo')), 'Failed validation must not insert a project');
    end;

    [Test]
    procedure Scenario_AC119_CreateHelp_NamesBillToRequirement()
    var
        CreateImpl: Codeunit "Proj. Create Impl ori";
        Examples: JsonArray;
        Notes: Text;
    begin
        // Story #119 | Time: no date dependency | Risk: None
        Assert.IsTrue(CreateImpl.GetDescription().Contains('billToCustomerNo'), 'Description must name billToCustomerNo');
        Assert.IsTrue(CreateImpl.GetNotes(Notes), 'Notes expected');
        Assert.IsTrue(Notes.Contains(Library.LocalizedText('optional', 'valfrjálst')) and Notes.Contains(Library.LocalizedText('invoiced', 'reikningsfæra')), 'Notes must say optional at creation and needed before invoicing');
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
        Assert.AreEqual('BusinessCentralError', Response.GetText('code'), 'Native missing-task error must surface');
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
        AssertOwnErrorHelp("Message Type ori"::"Projects.WIP.Calculate", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.WIP.Get", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.WIP.Post", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.WIP.PreviewPost", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Approve", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Get", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Link", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.List", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Register", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Reject", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Reverse", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Submit", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Usage.Transfer", true, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Project.Create", true, true, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Project.Update", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Project.Copy", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Task.Create", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Task.Update", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.PlanningLine.Create", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.PlanningLine.Update", false, false, Checked);
        AssertOwnErrorHelp("Message Type ori"::"Projects.Statistics.Get", false, false, Checked);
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
        // Issue #272, AC03 | Time: none | Risk: native refusals stay BusinessCentralError until #280
        ProjectNo := NewProjectNo272();
        Request.Add('projectNo', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Update", Request, "Bifrost Error Code ori"::BusinessCentralError, 'projectNo');
        Request.Add('targetProjectNo', CopyStr('T' + ProjectNo, 1, 20));
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Copy", Request, "Bifrost Error Code ori"::BusinessCentralError, 'projectNo');
        // A nested task sent with operation Update must exist too.
        Clear(Request);
        NestedRequest.Add('taskNo', 'X272UNKNOWN');
        NestedRequest.Add('operation', 'Update');
        Children.Add(NestedRequest);
        Request.Add('projectNo', ProjectNo);
        Request.Add('tasks', Children);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Update", Request, "Bifrost Error Code ori"::BusinessCentralError, 'operation');
    end;

    [Test]
    procedure Scenario_272_AC03_TaskWrites_UnknownRecord_MatchesHelp()
    var
        Request: JsonObject;
        NestedRequest: JsonObject;
        Children: JsonArray;
        ProjectNo: Text;
    begin
        // Issue #272, AC03 | Time: none | Risk: native refusals stay BusinessCentralError until #280
        ProjectNo := NewProjectNo272();
        Request.Add('projectNo', 'X272UNKNOWN');
        Request.Add('taskNo', 'X100');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Task.Create", Request, "Bifrost Error Code ori"::BusinessCentralError, 'projectNo');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Task.Update", Request, "Bifrost Error Code ori"::BusinessCentralError, 'projectNo');
        Request.Replace('projectNo', ProjectNo);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Task.Update", Request, "Bifrost Error Code ori"::BusinessCentralError, 'taskNo');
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
        // Issue #272, AC03 | Time: none | Risk: native refusals stay BusinessCentralError until #280
        ProjectNo := NewProjectNo272();
        Request.Add('projectNo', 'X272UNKNOWN');
        Request.Add('taskNo', 'X100');
        Request.Add('lineNo', 10000);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.PlanningLine.Create", Request, "Bifrost Error Code ori"::BusinessCentralError, 'projectNo');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.PlanningLine.Update", Request, "Bifrost Error Code ori"::BusinessCentralError, 'projectNo');
        Request.Replace('projectNo', ProjectNo);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.PlanningLine.Create", Request, "Bifrost Error Code ori"::BusinessCentralError, 'taskNo');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.PlanningLine.Update", Request, "Bifrost Error Code ori"::BusinessCentralError, 'taskNo');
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
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Statistics.Get", Request, "Bifrost Error Code ori"::BusinessCentralError, 'projectNo');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.BudgetVsActual.Get", Request, "Bifrost Error Code ori"::BusinessCentralError, 'projectNo');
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
        foreach Entry in Parameters do
            Declared.Add(Entry.AsObject().GetText('name'));
        // A word such as projectNo is a request key, so it must be a key of this operation.
        foreach Entry in Errors do
            foreach Word in (Entry.AsObject().GetText('when') + ' ' + Entry.AsObject().GetText('fix')).Split(' ', ',', ';', ':', '(', ')', '.') do
                if IsCamelCase(Word) then
                    Assert.IsTrue(Declared.Contains(Word), 'The help names ' + Word + ', which is not a parameter of ' + Format(MessageType));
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

    // #296: planning line, project, follow-up and day plan calls compared with their help.
    [Test]
    procedure ErrorsAreOncePerCodeAndSayWhen()
    var
        MessageType: Enum "Message Type ori";
        Entry: JsonToken;
        Conditions: List of [Text];
        Condition: Text;
    begin
        foreach MessageType in AllTypes() do begin
            Library.AssertErrorHelpOncePerCode(MessageType);
            Clear(Conditions);
            foreach Entry in Library.ErrorHelp(1033, MessageType) do begin
                Condition := Entry.AsObject().GetText('when');
                Assert.IsFalse(Conditions.Contains(Condition), 'Two codes share one condition: ' + Format(MessageType) + ' ' + Condition);
                Conditions.Add(Condition);
            end;
        end;
    end;

    [Test]
    procedure CodesThatCannotOccurStayOut()
    begin
        AssertNotListed("Message Type ori"::"Projects.PlanningLine.CreatePurchaseOrder", 'ConfirmationRequired');
        AssertNotListed("Message Type ori"::"Projects.PlanningLine.CreatePurchaseOrder", 'ConfirmationMismatch');
        AssertNotListed("Message Type ori"::"Projects.MyDay.Get", 'MissingParameter');
        AssertNotListed("Message Type ori"::"Projects.Project.Archive", 'InvalidParameter');
        AssertNotListed("Message Type ori"::"Projects.FollowUp.List", 'MissingParameter');
        AssertNotListed("Message Type ori"::"Projects.FollowUp.List", 'PreconditionFailed');
        AssertNotListed("Message Type ori"::"Projects.FollowUp.List", 'BusinessCentralError');
        Assert.IsTrue(Library.HelpListsCode("Message Type ori"::"Projects.VisitBrief.Get", 'MissingParameter'), 'The visit brief keeps MissingParameter.');
    end;

    [Test]
    procedure FieldsHaveDescriptionsAndExamplesAreFull()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: Interface "Msg Contract ori";
        MessageType: Enum "Message Type ori";
        Served: JsonObject;
        Field: JsonToken;
        Examples: JsonArray;
        Example: JsonObject;
        Token: JsonToken;
        Answer: Text;
    begin
        foreach MessageType in AllTypes() do begin
            Clear(Served);
            Assert.IsTrue(ContractMgt.GetContract(MessageType, Served), 'Help contract: ' + Format(MessageType));
            if MessageType <> "Message Type ori"::"Projects.ItemUsage.Post" then
                foreach Field in Served.GetObject('response').GetArray('fields') do
                    Assert.IsTrue(Field.AsObject().Contains('description'), 'No description: ' + Format(MessageType) + ' ' + Field.AsObject().GetText('name'));
        end;
        foreach MessageType in FollowUpTypes() do begin
            Contract := MessageType;
            Clear(Examples);
            Contract.GetExamples(Examples);
            Examples.Get(0, Token);
            Example := Token.AsObject();
            Example.WriteTo(Answer);
            Clear(Served);
            Contract.GetResponse(Served);
            foreach Field in Served.GetArray('fields') do
                Assert.IsTrue(Answer.Contains(Field.AsObject().GetText('name')), 'The example lacks a field: ' + Format(MessageType) + ' ' + Answer);
        end;
    end;

    [Test]
    procedure UndeclaredKeyIsRefusedAsDocumented()
    var
        MessageType: Enum "Message Type ori";
        Types: List of [Enum "Message Type ori"];
        Request: JsonObject;
    begin
        Library.Initialize();
        Types.Add("Message Type ori"::"Projects.PlanningLine.Create");
        Types.Add("Message Type ori"::"Projects.PlanningLine.Update");
        Types.Add("Message Type ori"::"Projects.Project.Create");
        Types.Add("Message Type ori"::"Projects.Project.Copy");
        Types.Add("Message Type ori"::"Projects.Project.SetStatus");
        Request.Add('noSuchKey', 'X');
        foreach MessageType in Types do
            Library.AssertCallInHelp(MessageType, Request, 'UnknownParameter');
    end;

    [Test]
    procedure ProjectAndPlanningAnswersAreInHelp()
    var
        JobsSetup: Record "Jobs Setup";
        Fixture: Codeunit "Proj. Plan Purch Fixture ori";
        Request: JsonObject;
        Line: JsonObject;
        ProjectNo: Text;
        Answers: List of [JsonObject];
        Answer: JsonObject;
        Usage: JsonObject;
        ArchiveSetting: Enum "Job Archive Option";
        LanguageId: Integer;
    begin
        ProjectNo := Fixture.Seed(true).GetText('projectNo');

        // Previewed before the next line adds an item without a vendor.
        Request.Add('projectNo', ProjectNo);
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.CreatePurchaseOrder", WithValue(Request, 'preview', true), '');
        Clear(Request);
        Line := Fixture.NewItemRequest(CopyStr(ProjectNo, 1, 20), 20000);
        Line.Remove('lineNo');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.Create", Line, '');
        Request.Add('projectNo', ProjectNo);
        Request.Add('taskNo', 'X100');
        Request.Add('lineNo', 10000);
        Request.Add('description', 'X296 changed');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.Update", Request, '');

        Clear(Request);
        Request.Add('projectNo', ProjectNo);
        Library.AssertCallInHelp("Message Type ori"::"Projects.BudgetVsActual.Get", Request, '');
        Library.AssertCallInHelp("Message Type ori"::"Projects.BudgetVsActual.Get", WithText(Request, 'taskNo', 'X296NONE'), 'RecordNotFound');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.SetStatus", WithText(Request, 'blocked', 'None'), '');

        foreach LanguageId in Library.SupportedLanguages() do begin
            Clear(Request);
            Request.Add('projectNo', NewNo());
            Request.Add('description', 'X296 created');
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Project.Create", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Project.Create", Request), '');
            Clear(Request);
            Request.Add('projectNo', ProjectNo);
            Request.Add('targetProjectNo', NewNo());
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Project.Copy", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Project.Copy", Request), '');
        end;

        JobsSetup.Get();
        ArchiveSetting := JobsSetup."Archive Jobs";
        JobsSetup."Archive Jobs" := JobsSetup."Archive Jobs"::Question;
        JobsSetup.Modify(false);
        Clear(Request);
        Request.Add('projectNo', ProjectNo);
        foreach LanguageId in Library.SupportedLanguages() do
            Answers.Add(Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Project.Archive", Request));
        // Restored before asserting: the calls commit.
        JobsSetup.Get();
        JobsSetup."Archive Jobs" := ArchiveSetting;
        JobsSetup.Modify(false);
        Commit();
        foreach Answer in Answers do
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Project.Archive", Answer, '');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.Archive", WithText(Request, 'versionNo', '1'), 'UnknownParameter');
        Request.Replace('projectNo', 'X296NONE');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.Archive", Request, 'RecordNotFound');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.CreatePurchaseOrder", Request, 'RecordNotFound');
        Usage := WithText(Request, 'taskNo', 'X100');
        Usage.Add('lines', EmptyLines());
        Usage.Add('expectedCount', 1);
        Library.AssertCallInHelp("Message Type ori"::"Projects.ItemUsage.Post", Usage, 'RecordNotFound');
    end;

    [Test]
    procedure JournalTransferAnswerIsInHelp()
    var
        Fixture: Codeunit "Proj. Plan Journal Fixture ori";
        Request: JsonObject;
    begin
        Request := Fixture.Seed();
        // One call only: a second transfer of the same planning lines asks for confirmation.
        Library.AssertAnswerInHelp("Message Type ori"::"Projects.PlanningLine.TransferToJournal", Library.DispatchInLanguage(1039, "Message Type ori"::"Projects.PlanningLine.TransferToJournal", Request), '');
        Request.Replace('batchName', 'X296NONE');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PlanningLine.TransferToJournal", Request, 'RecordNotFound');
    end;

    [Test]
    procedure FollowUpDayPlanAndApprovalAnswersAreInHelp()
    var
        Fixture: Codeunit "Proj. Follow-up Fixture ori";
        Manifest: JsonObject;
        Request: JsonObject;
        Answer: JsonObject;
        Id: Integer;
        LanguageId: Integer;
    begin
        Library.Initialize();
        Manifest := Fixture.Seed();
        foreach LanguageId in Library.SupportedLanguages() do begin
            Clear(Request);
            Request.Add('projectNo', Manifest.GetText('projectNo'));
            Request.Add('taskNo', Manifest.GetText('taskNo'));
            Request.Add('description', 'X296 follow-up');
            Request.Add('estimatedHours', 1);
            Answer := Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.FollowUp.Request", Request);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.FollowUp.Request", Answer, '');
            Id := Answer.GetInteger('requestId');

            Clear(Request);
            Request.Add('projectNo', Manifest.GetText('projectNo'));
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.FollowUp.List", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.FollowUp.List", Request), '');

            Clear(Request);
            Request.Add('requestId', Id);
            Request.Add('target', 'existingTask');
            Request.Add('preview', true);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.FollowUp.Convert", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.FollowUp.Convert", Request), '');
            if LanguageId = 1033 then begin
                Request.Replace('preview', false);
                Library.AssertAnswerInHelp("Message Type ori"::"Projects.FollowUp.Convert", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.FollowUp.Convert", Request), '');
            end else begin
                Clear(Request);
                Request.Add('requestId', Id);
                Request.Add('reason', 'X296 covered');
                Library.AssertAnswerInHelp("Message Type ori"::"Projects.FollowUp.Reject", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.FollowUp.Reject", Request), '');
            end;
        end;

        Clear(Request);
        Request.Add('take', 0);
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.List", Request, 'InvalidParameterFormat');
        Clear(Request);
        Request.Add('requestId', 2147483000);
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Reject", Request, 'MissingParameter');
        Request.Add('target', 'existingTask');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Convert", Request, 'RecordNotFound');

        Clear(Request);
        Library.AssertCallInHelp("Message Type ori"::"Projects.MyDay.Get", Request, '');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PendingApproval.Get", Request, '');
        Request.Add('from', '2026-01-01');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PendingApproval.Get", Request, 'MissingParameter');
        Fixture.Cleanup(Manifest);
    end;

    local procedure AssertNotListed(MessageType: Enum "Message Type ori"; ErrorCode: Text)
    begin
        Assert.IsFalse(Library.HelpListsCode(MessageType, ErrorCode), Format(MessageType) + ' lists ' + ErrorCode);
    end;

    local procedure WithText(Request: JsonObject; KeyName: Text; Value: Text) Result: JsonObject
    begin
        Result := Request.Clone().AsObject();
        Result.Add(KeyName, Value);
    end;

    local procedure WithValue(Request: JsonObject; KeyName: Text; Value: Boolean) Result: JsonObject
    begin
        Result := Request.Clone().AsObject();
        Result.Add(KeyName, Value);
    end;

    local procedure EmptyLines() Lines: JsonArray
    var
        Line: JsonObject;
    begin
        Line.Add('itemNo', 'X296NONE');
        Line.Add('quantity', 1);
        Lines.Add(Line);
    end;

    local procedure NewNo(): Text
    begin
        exit(CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20));
    end;

    local procedure FollowUpTypes() Types: List of [Enum "Message Type ori"]
    begin
        Types.Add("Message Type ori"::"Projects.FollowUp.Request");
        Types.Add("Message Type ori"::"Projects.FollowUp.List");
        Types.Add("Message Type ori"::"Projects.FollowUp.Convert");
        Types.Add("Message Type ori"::"Projects.FollowUp.Reject");
    end;

    local procedure AllTypes() Types: List of [Enum "Message Type ori"]
    begin
        Types := FollowUpTypes();
        Types.Add("Message Type ori"::"Projects.PlanningLine.Create");
        Types.Add("Message Type ori"::"Projects.PlanningLine.Update");
        Types.Add("Message Type ori"::"Projects.PlanningLine.CreatePurchaseOrder");
        Types.Add("Message Type ori"::"Projects.PlanningLine.TransferToJournal");
        Types.Add("Message Type ori"::"Projects.Project.Create");
        Types.Add("Message Type ori"::"Projects.Project.Copy");
        Types.Add("Message Type ori"::"Projects.Project.SetStatus");
        Types.Add("Message Type ori"::"Projects.Project.Archive");
        Types.Add("Message Type ori"::"Projects.BudgetVsActual.Get");
        Types.Add("Message Type ori"::"Projects.PendingApproval.Get");
        Types.Add("Message Type ori"::"Projects.ItemUsage.Post");
        Types.Add("Message Type ori"::"Projects.MyDay.Get");
    end;
}
