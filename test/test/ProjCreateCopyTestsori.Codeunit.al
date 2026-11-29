namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using System.TestLibraries.Utilities;

/// <summary>Issue #121: Projects.Project.Create with copyTasksFrom, on self-created source data.</summary>
codeunit 97158 "Proj. Create Copy Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";

    [Test]
    procedure AC01_DefaultCopiesTasksOnly()
    var
        PlanningLine: Record "Job Planning Line";
        Task: Record "Job Task";
        Source: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        TargetNo: Code[20];
    begin
        // [GIVEN] A source project with two tasks and a planning line on the first.
        Source := NewSource();
        TargetNo := NewTargetNo();
        // [WHEN] Create copies tasks without options.
        Request := TargetRequest(TargetNo, Source.GetText('projectNo'));
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        // [THEN] Both tasks exist on the target and no planning line was copied.
        Library.AssertStatus(Response, 'Success');
        Assert.AreEqual(TargetNo, Response.GetText('projectNo'), 'Response names the new project');
        Task.SetRange("Job No.", TargetNo);
        Assert.AreEqual(2, Task.Count(), 'Both source tasks copied');
        Assert.IsTrue(Task.Get(TargetNo, 'X200'), 'Second task copied');
        PlanningLine.SetRange("Job No.", TargetNo);
        Assert.AreEqual(0, PlanningLine.Count(), 'No planning lines by default');
    end;

    [Test]
    procedure AC01_RangeLimitsCopiedTasks()
    var
        Task: Record "Job Task";
        Source: JsonObject;
        Request: JsonObject;
        TargetNo: Code[20];
    begin
        Source := NewSource();
        TargetNo := NewTargetNo();
        Request := TargetRequest(TargetNo, Source.GetText('projectNo'));
        Request.Add('fromTaskNo', 'X200');
        Request.Add('toTaskNo', 'X200');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Task.SetRange("Job No.", TargetNo);
        Assert.AreEqual(1, Task.Count(), 'Only the ranged task is copied');
        Assert.IsTrue(Task.Get(TargetNo, 'X200'), 'Ranged task copied');
    end;

    [Test]
    procedure AC02_CopyPlanningLinesHonoursOptions()
    var
        PlanningLine: Record "Job Planning Line";
        Source: JsonObject;
        Request: JsonObject;
        TargetNo: Code[20];
    begin
        Source := NewSource();
        TargetNo := NewTargetNo();
        Request := TargetRequest(TargetNo, Source.GetText('projectNo'));
        Request.Add('copyPlanningLines', true);
        Request.Add('planningLineType', 'Budget');
        Request.Add('copyQuantity', false);
        Request.Add('copyPrices', false);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        PlanningLine.SetRange("Job No.", TargetNo);
        Assert.AreEqual(1, PlanningLine.Count(), 'Only the budget line is copied');
        PlanningLine.FindFirst();
        Assert.AreEqual(PlanningLine."Line Type"::Budget, PlanningLine."Line Type", 'Budget line copied');
        Assert.AreEqual(0, PlanningLine.Quantity, 'copyQuantity false clears quantity');
        Assert.AreEqual(0, PlanningLine."Unit Price", 'copyPrices false clears price');
    end;

    [Test]
    procedure AC02_CopyPlanningLinesDefaultsKeepQuantityAndPrice()
    var
        PlanningLine: Record "Job Planning Line";
        Source: JsonObject;
        Request: JsonObject;
        TargetNo: Code[20];
    begin
        Source := NewSource();
        TargetNo := NewTargetNo();
        Request := TargetRequest(TargetNo, Source.GetText('projectNo'));
        Request.Add('copyPlanningLines', true);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        PlanningLine.SetRange("Job No.", TargetNo);
        Assert.AreEqual(2, PlanningLine.Count(), 'Both line types copied by default');
        PlanningLine.SetRange("Line Type", PlanningLine."Line Type"::Budget);
        PlanningLine.FindFirst();
        Assert.AreEqual(3, PlanningLine.Quantity, 'Quantity copied by default');
        Assert.AreEqual(11, PlanningLine."Unit Price", 'Price copied by default');
    end;

    [Test]
    procedure AC03_CopyWithTasks_IsConflictingIdentifiers()
    var
        Project: Record Job;
        Source: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Tasks: JsonArray;
        TaskRequest: JsonObject;
        TargetNo: Code[20];
    begin
        Source := NewSource();
        TargetNo := NewTargetNo();
        Request := TargetRequest(TargetNo, Source.GetText('projectNo'));
        TaskRequest.Add('taskNo', 'X900');
        Tasks.Add(TaskRequest);
        Request.Add('tasks', Tasks);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('ConflictingIdentifiers', Response.GetText('code'), 'Mutually exclusive');
        Assert.IsFalse(Project.Get(TargetNo), 'Nothing inserted');
    end;

    [Test]
    procedure AC04_UnknownSource_IsRecordNotFound()
    var
        Project: Record Job;
        Request: JsonObject;
        Response: JsonObject;
        TargetNo: Code[20];
    begin
        Library.Initialize();
        TargetNo := NewTargetNo();
        Request := TargetRequest(TargetNo, 'XDOESNOTEXIST');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('RecordNotFound', Response.GetText('code'), 'Unknown source');
        Assert.AreEqual('copyTasksFrom', Response.GetText('parameter'), 'Names the parameter');
        Assert.IsFalse(Project.Get(TargetNo), 'Nothing inserted');
    end;

    [Test]
    procedure AC04_ReversedRange_IsInvalidParameterFormat()
    var
        Project: Record Job;
        Source: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        TargetNo: Code[20];
    begin
        Source := NewSource();
        TargetNo := NewTargetNo();
        Request := TargetRequest(TargetNo, Source.GetText('projectNo'));
        Request.Add('fromTaskNo', 'X200');
        Request.Add('toTaskNo', 'X100');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Reversed range');
        Assert.IsFalse(Project.Get(TargetNo), 'Nothing inserted');
    end;

    [Test]
    procedure AC04_OptionsWithoutSource_AreInvalidParameterFormat()
    var
        Project: Record Job;
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request := Library.NewProjectRequest();
        Request.Add('copyPlanningLines', true);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Options need copyTasksFrom');
        Assert.IsFalse(Project.Get(Request.GetText('projectNo')), 'Nothing inserted');
    end;

    [Test]
    procedure AC04_BadBooleanAndEnum_AreInvalidParameterFormat()
    var
        Source: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
    begin
        Source := NewSource();
        Request := TargetRequest(NewTargetNo(), Source.GetText('projectNo'));
        Request.Add('copyPlanningLines', 'yes');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Boolean must be JSON boolean');
        Request.Replace('copyPlanningLines', true);
        Request.Add('planningLineType', 'Everything');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Enum value refused');
    end;

    [Test]
    procedure AC05_NativeFailure_RollsBackHeaderAndTasks()
    var
        Project: Record Job;
        Task: Record "Job Task";
        Fail: Codeunit "Proj Create Copy Fail ori";
        Source: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        TargetNo: Code[20];
    begin
        // [GIVEN] A source with two tasks and a subscriber that fails the insert of the second copied task.
        Source := NewSource();
        TargetNo := NewTargetNo();
        Fail.SetFailure(TargetNo, 'X200');
        BindSubscription(Fail);
        Request := TargetRequest(TargetNo, Source.GetText('projectNo'));
        // [WHEN] The copy fails after the header and the first task were inserted.
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        UnbindSubscription(Fail);
        // [THEN] The whole Create is rolled back.
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('BusinessCentralError', Response.GetText('code'), 'Native failure surfaces');
        Assert.IsFalse(Project.Get(TargetNo), 'No header left');
        Task.SetRange("Job No.", TargetNo);
        Assert.AreEqual(0, Task.Count(), 'No tasks left');
    end;

    [Test]
    procedure AC06_CreateWithoutCopy_IsUnchanged()
    var
        Task: Record "Job Task";
        Request: JsonObject;
        Tasks: JsonArray;
        TaskRequest: JsonObject;
    begin
        Request := Library.NewProjectRequest();
        TaskRequest.Add('taskNo', 'X100');
        Tasks.Add(TaskRequest);
        Request.Add('tasks', Tasks);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Assert.IsTrue(Task.Get(Request.GetText('projectNo'), 'X100'), 'Explicit tasks path still works');
    end;

    local procedure NewSource() Source: JsonObject
    var
        Plan: JsonObject;
        TaskRequest: JsonObject;
    begin
        Plan := Library.NewPlanningRequest('Resource');
        Plan.Replace('lineType', 'Budget');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan), 'Success');
        Plan.Replace('lineNo', 20000);
        Plan.Replace('lineType', 'Billable');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan), 'Success');
        TaskRequest.Add('projectNo', Plan.GetText('projectNo'));
        TaskRequest.Add('taskNo', 'X200');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", TaskRequest), 'Success');
        Source.Add('projectNo', Plan.GetText('projectNo'));
        Source.Add('resourceNo', Plan.GetText('no'));
    end;

    local procedure TargetRequest(TargetNo: Code[20]; SourceNo: Text) Request: JsonObject
    begin
        Request.Add('projectNo', TargetNo);
        Request.Add('description', 'X Projects copyTasksFrom');
        Request.Add('billToCustomerNo', SourceNo);
        Request.Add('copyTasksFrom', SourceNo);
    end;

    local procedure NewTargetNo(): Code[20]
    begin
        exit(CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20));
    end;
}
