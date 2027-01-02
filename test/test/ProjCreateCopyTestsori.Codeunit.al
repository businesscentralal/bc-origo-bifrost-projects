namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Sales.Customer;
using Microsoft.Finance.Currency;
using Microsoft.Finance.GeneralLedger.Setup;
using System.TestLibraries.Utilities;

/// <summary>Issue #121: Projects.Project.Create with copyTasksFrom, on self-created source data.</summary>
codeunit 97158 "Proj. Create Copy Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";
        CreateCaseTok: Label 'Create %1: customer %2, currency %3', Comment = '%1 = language ID, %2 = customer, %3 = currency', Locked = true;
        DifferenceTok: Label 'expected "%1", got "%2"', Comment = '%1 = expected text, %2 = actual text', Locked = true;
        StoredTok: Label '%1: expected exists %2, currency "%3", invoice "%4"; stored exists %5, currency "%6", invoice "%7"', Comment = '%1 = case, %2 to %4 = expected, %5 to %7 = stored', Locked = true;
        UpdateCaseTok: Label 'Update %1: currency before %2, customer %3, currency %4', Comment = '%1 = language ID, %2 = currency before, %3 = customer, %4 = currency', Locked = true;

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

    [Test]
    procedure Story177_AC1_NoLineNo_EmptyTask_Assigns10000()
    var
        Plan: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] A task without planning lines and a request without lineNo.
        Plan := Library.NewPlanningRequest('Resource');
        Plan.Remove('lineNo');
        // [WHEN] Created.
        Response := Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan);
        // [THEN] 10000 is used and returned.
        Library.AssertStatus(Response, 'Success');
        Assert.AreEqual(10000, Response.GetInteger('lineNo'), 'First number');
        AssertLineExists(Plan, 10000);
    end;

    [Test]
    procedure Story177_AC2_NoLineNo_AfterGap_AssignsHighestPlus10000()
    var
        Plan: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] Lines 10000 and 30000.
        Plan := Library.NewPlanningRequest('Resource');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan), 'Success');
        Plan.Replace('lineNo', 30000);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan), 'Success');
        // [WHEN] Created without lineNo, twice.
        Plan.Remove('lineNo');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan);
        // [THEN] 40000, then 50000.
        Library.AssertStatus(Response, 'Success');
        Assert.AreEqual(40000, Response.GetInteger('lineNo'), 'Highest plus 10000');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan);
        Assert.AreEqual(50000, Response.GetInteger('lineNo'), 'Next again');
    end;

    [Test]
    procedure Story177_AC3_ExplicitLineNo_Unchanged_DuplicateRefused()
    var
        Plan: JsonObject;
        Response: JsonObject;
    begin
        Plan := Library.NewPlanningRequest('Resource');
        Plan.Replace('lineNo', 25000);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan);
        Library.AssertStatus(Response, 'Success');
        Assert.AreEqual(25000, Response.GetInteger('lineNo'), 'Explicit number returned');
        AssertLineExists(Plan, 25000);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan), 'Error');
    end;

    [Test]
    procedure Story177_Contract_LineNoOptionalOnlyOnStandaloneCreate()
    var
        Contract: Codeunit "Projects Contract ori";
        PreviousLanguage: Integer;
        LanguageId: Integer;
        Languages: List of [Integer];
    begin
        PreviousLanguage := GlobalLanguage();
        Languages.AddRange(1033, 1039);
        foreach LanguageId in Languages do begin
            GlobalLanguage(LanguageId);
            Assert.IsFalse(IsLineNoRequired(Contract.Parameters('PlanningLine', 'Create', false)), 'Optional on standalone create');
            Assert.IsTrue(IsLineNoRequired(Contract.Parameters('PlanningLine', 'Create', true)), 'Required nested');
            Assert.IsTrue(IsLineNoRequired(Contract.Parameters('PlanningLine', 'Update', false)), 'Required on update');
            Assert.IsTrue(IsLineNoRequired(Contract.Parameters('PlanningLine', 'Delete', false)), 'Required on delete');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    procedure Story177_CreateBehaviourInIcelandic()
    var
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        Story177_AC1_NoLineNo_EmptyTask_Assigns10000();
        Story177_AC2_NoLineNo_AfterGap_AssignsHighestPlus10000();
        Story177_AC3_ExplicitLineNo_Unchanged_DuplicateRefused();
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    procedure Story177_InvalidExplicitLineNoDoesNotAllocate()
    var
        PlanningLine: Record "Job Planning Line";
        Plan: JsonObject;
        NullValue: JsonValue;
    begin
        Plan := Library.NewPlanningRequest('Resource');
        Plan.Replace('lineNo', 0);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan), 'Error');
        Plan.Replace('lineNo', -1);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan), 'Error');
        NullValue.SetValueToNull();
        Plan.Replace('lineNo', NullValue);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Plan), 'Error');
        PlanningLine.SetRange("Job No.", Plan.GetText('projectNo'));
        PlanningLine.SetRange("Job Task No.", Plan.GetText('taskNo'));
        Assert.IsTrue(PlanningLine.IsEmpty(), 'Invalid explicit values must not allocate or insert');
    end;

    [Test]
    procedure Story177_NestedPlanningLines_StillNeedLineNo_ExplicitWorks()
    var
        Plan: JsonObject;
        Task: JsonObject;
        Lines: JsonArray;
        Line: JsonObject;
        Response: JsonObject;
    begin
        Plan := Library.NewPlanningRequest('Resource');
        Task.Add('projectNo', Plan.GetText('projectNo'));
        Task.Add('taskNo', 'X300');
        Line.Add('lineNo', 20000);
        Line.Add('type', 'Resource');
        Line.Add('no', Plan.GetText('no'));
        Lines.Add(Line);
        Task.Add('planningLines', Lines);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", Task);
        Library.AssertStatus(Response, 'Success');
        Assert.IsFalse(Response.Contains('lineNo'), 'Parent response shape unchanged');
        Plan.Replace('taskNo', 'X300');
        Assert.AreEqual(20000, GetFirstLineNo(Plan.GetText('projectNo'), 'X300'), 'Nested explicit line written');
        Task.Replace('taskNo', 'X400');
        Line.Remove('lineNo');
        Clear(Lines);
        Lines.Add(Line);
        Task.Replace('planningLines', Lines);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", Task), 'Error');
    end;

    [Test]
    procedure Issue290_CurrencyCode_IsSetOnTheNewProject()
    var
        Currency: Record Currency;
        CustomerCurrency: Record Currency;
        Customer: Record Customer;
        Project: Record Job;
        PlanningLine: Record "Job Planning Line";
        Source: JsonObject;
        Request: JsonObject;
        TargetNo: Code[20];
    begin
        Source := NewSource();
        NewCurrency(Currency);
        NewCurrency(CustomerCurrency);
        Customer.Get(Source.GetText('projectNo'));
        Customer."Currency Code" := CustomerCurrency.Code;
        Customer.Modify(false);
        TargetNo := NewTargetNo();
        Request := TargetRequest(TargetNo, Source.GetText('projectNo'));
        Request.Add('currencyCode', Currency.Code);
        Request.Add('copyPlanningLines', true);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Project.Get(TargetNo);
        Assert.AreEqual(Currency.Code, Project."Currency Code", 'The currency in the request wins');
        PlanningLine.SetRange("Job No.", TargetNo);
        PlanningLine.FindFirst();
        Assert.AreEqual(Currency.Code, PlanningLine."Currency Code", 'Copied planning lines get the currency');
    end;

    [Test]
    procedure Issue290_CurrencyCode_WithNestedTasksAndLines()
    var
        Currency: Record Currency;
        Project: Record Job;
        PlanningLine: Record "Job Planning Line";
        Request: JsonObject;
        TaskRequest: JsonObject;
        LineRequest: JsonObject;
        Tasks: JsonArray;
        Lines: JsonArray;
        ProjectNo: Code[20];
    begin
        NewCurrency(Currency);
        Request := Library.NewProjectRequest();
        ProjectNo := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        LineRequest.Add('lineNo', 10000);
        LineRequest.Add('type', 'Resource');
        LineRequest.Add('no', 'X290NORESOURCE');
        Lines.Add(LineRequest);
        TaskRequest.Add('taskNo', 'X100');
        TaskRequest.Add('planningLines', Lines);
        Tasks.Add(TaskRequest);
        Request.Add('currencyCode', Currency.Code);
        Request.Add('tasks', Tasks);
        // A refused planning line leaves no project, although the project is inserted before the currency.
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Error');
        Assert.IsFalse(Project.Get(ProjectNo), 'The refused planning line rolls back the project');
        LineRequest.Replace('type', 'Text');
        LineRequest.Remove('no');
        LineRequest.Add('description', 'X text line');
        Clear(Lines);
        Lines.Add(LineRequest);
        TaskRequest.Replace('planningLines', Lines);
        Clear(Tasks);
        Tasks.Add(TaskRequest);
        Request.Replace('tasks', Tasks);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Project.Get(ProjectNo);
        Assert.AreEqual(Currency.Code, Project."Currency Code", 'The new project has the currency');
        PlanningLine.Get(ProjectNo, 'X100', 10000);
        Assert.AreEqual(Currency.Code, PlanningLine."Currency Code", 'The nested planning line has the currency');
        // The used project number is what is wrong, not the task in it.
        Assert.AreNotEqual('PreconditionFailed', Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request).GetText('code'), 'A used project number is not reported as a used task');
    end;

    [Test]
    procedure Issue291_TasksWithoutCustomer_AreMissingParameter()
    var
        Project: Record Job;
        Source: JsonObject;
        Request: JsonObject;
        TaskRequest: JsonObject;
        Tasks: JsonArray;
        TargetNo: Code[20];
    begin
        Source := NewSource();
        TargetNo := NewTargetNo();
        Request := TargetRequest(TargetNo, Source.GetText('projectNo'));
        Request.Remove('billToCustomerNo');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Create", Request, "Bifrost Error Code ori"::MissingParameter, 'billToCustomerNo');
        Request.Remove('copyTasksFrom');
        TaskRequest.Add('taskNo', 'X100');
        Tasks.Add(TaskRequest);
        Request.Add('tasks', Tasks);
        Request.Add('billToCustomerNo', '');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Project.Create", Request, "Bifrost Error Code ori"::MissingParameter, 'billToCustomerNo');
        Assert.IsFalse(Project.Get(TargetNo), 'Nothing created');
        // An empty task list needs no customer.
        Tasks.RemoveAt(0);
        Request.Replace('tasks', Tasks);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
    end;

    [Test]
    procedure Issue291_HelpCopyExample_RunsWithOwnNumbers()
    var
        Task: Record "Job Task";
        CreateImpl: Codeunit "Proj. Create Impl ori";
        Source: JsonObject;
        Request: JsonObject;
        Examples: JsonArray;
        Example: JsonToken;
        Data: JsonToken;
        TargetNo: Code[20];
    begin
        Source := NewSource();
        TargetNo := NewTargetNo();
        CreateImpl.GetExamples(Examples);
        Examples.Get(Examples.Count() - 1, Example);
        Example.AsObject().Get('data', Data);
        Request := Data.AsObject().Clone().AsObject();
        Request.Replace('projectNo', TargetNo);
        Request.Replace('billToCustomerNo', Source.GetText('projectNo'));
        Request.Replace('copyTasksFrom', Source.GetText('projectNo'));
        Request.Replace('fromTaskNo', 'X200');
        Request.Replace('toTaskNo', 'X200');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Assert.IsTrue(Task.Get(TargetNo, 'X200'), 'The example copied the task');
    end;

    [Test]
    procedure Issue354_Create_StoresRequestedOrLocalCurrency()
    var
        SavedSetup: Record "Projects Setup ori";
        Customers: Dictionary of [Text, Code[20]];
        Currencies: Dictionary of [Text, Code[10]];
        Differences: TextBuilder;
        LanguageId: Integer;
        HadSetup: Boolean;
    begin
        // [GIVEN] Customers Old and New with their own currencies, and customer Local with none. '-' leaves the key out.
        HadSetup := SeedCurrencyFixture(Customers, Currencies, SavedSetup);
        // [WHEN] Projects are created through the public dispatcher. [THEN] The last two values are the stored project and invoice currency.
        foreach LanguageId in Library.SupportedLanguages() do begin
            CheckCreate(LanguageId, Customers, Currencies, Differences, 'Old', '-', '', 'Old');
            CheckCreate(LanguageId, Customers, Currencies, Differences, 'Old', '', '', 'Old');
            CheckCreate(LanguageId, Customers, Currencies, Differences, 'Old', 'Project', 'Project', '');
            CheckCreate(LanguageId, Customers, Currencies, Differences, 'Local', '-', '', '');
            CheckCreate(LanguageId, Customers, Currencies, Differences, 'Local', '', '', '');
            CheckCreate(LanguageId, Customers, Currencies, Differences, '-', '-', '', '');
            CheckCreate(LanguageId, Customers, Currencies, Differences, '-', '', '', '');
            CheckCreate(LanguageId, Customers, Currencies, Differences, '-', 'Project', 'Project', '');
        end;
        // The differences are asserted last, so that a failing case also leaves no fixture behind.
        RemoveCurrencyFixture(Customers, Currencies, SavedSetup, HadSetup);
        Assert.AreEqual('', Differences.ToText(), 'Stored currencies after Create');
    end;

    [Test]
    procedure Issue354_Update_StoresRequestedOrLocalCurrency()
    var
        SavedSetup: Record "Projects Setup ori";
        Customers: Dictionary of [Text, Code[20]];
        Currencies: Dictionary of [Text, Code[10]];
        Differences: TextBuilder;
        LanguageId: Integer;
        HadSetup: Boolean;
    begin
        HadSetup := SeedCurrencyFixture(Customers, Currencies, SavedSetup);
        // [GIVEN] A project of customer Old. [WHEN] Update sends customer and currency. [THEN] The last two values are stored.
        foreach LanguageId in Library.SupportedLanguages() do begin
            // Both keys omitted: nothing changes.
            CheckUpdate(LanguageId, Customers, Currencies, Differences, '-', '-', '-', '', 'Old');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, 'Project', '-', '-', 'Project', '');
            // Currency only. Clearing the project currency does not bring the currency of the customer back.
            CheckUpdate(LanguageId, Customers, Currencies, Differences, '-', '-', '', '', 'Old');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, 'Project', '-', '', '', '');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, '-', '-', 'Project', 'Project', '');
            // Customer only.
            CheckUpdate(LanguageId, Customers, Currencies, Differences, '-', 'New', '-', '', 'New');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, 'Project', 'New', '-', '', 'New');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, 'Project', 'Local', '-', 'Project', '');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, '-', '', '-', '', '');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, 'Project', '', '-', 'Project', '');
            // Customer and empty currency.
            CheckUpdate(LanguageId, Customers, Currencies, Differences, 'Project', 'New', '', '', 'New');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, 'Project', 'Local', '', '', '');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, 'Project', '', '', '', '');
            // Customer and currency: the currency is applied after the customer.
            CheckUpdate(LanguageId, Customers, Currencies, Differences, '-', 'New', 'Project', 'Project', '');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, 'Project', 'New', 'Old', 'Old', '');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, '-', 'Local', 'Project', 'Project', '');
            CheckUpdate(LanguageId, Customers, Currencies, Differences, '-', '', 'Project', 'Project', '');
        end;
        RemoveCurrencyFixture(Customers, Currencies, SavedSetup, HadSetup);
        Assert.AreEqual('', Differences.ToText(), 'Stored currencies after Update');
    end;

    [Test]
    procedure Issue354_HelpAndRecovery_SayEmptyIsLocalCurrency()
    var
        SavedSetup: Record "Projects Setup ori";
        Customers: Dictionary of [Text, Code[20]];
        Currencies: Dictionary of [Text, Code[10]];
        Differences: TextBuilder;
        ProjectNo: Code[20];
        LanguageId: Integer;
        HadSetup: Boolean;
    begin
        HadSetup := SeedCurrencyFixture(Customers, Currencies, SavedSetup);
        foreach LanguageId in Library.SupportedLanguages() do begin
            CheckCurrencyHelp(LanguageId, "Message Type ori"::"Projects.Project.Create", Differences);
            CheckCurrencyHelp(LanguageId, "Message Type ori"::"Projects.Project.Update", Differences);
            ProjectNo := NewTargetNo();
            CheckUnknownCurrency(LanguageId, "Message Type ori"::"Projects.Project.Create", ProjectNo, Differences);
            CheckStored(ProjectNo, '', '', false, 'refused Create ' + Format(LanguageId), Differences);
            SendCurrency(LanguageId, "Message Type ori"::"Projects.Project.Create", ProjectNo, Customers, Currencies, 'Old', 'Project', Differences);
            CheckUnknownCurrency(LanguageId, "Message Type ori"::"Projects.Project.Update", ProjectNo, Differences);
            CheckStored(ProjectNo, Currencies.Get('Project'), '', true, 'refused Update ' + Format(LanguageId), Differences);
            RemoveProject(ProjectNo);
        end;
        RemoveCurrencyFixture(Customers, Currencies, SavedSetup, HadSetup);
        Assert.AreEqual('', Differences.ToText(), 'Help and recovery of currencyCode');
    end;

    local procedure CheckCreate(LanguageId: Integer; Customers: Dictionary of [Text, Code[20]]; Currencies: Dictionary of [Text, Code[10]]; var Differences: TextBuilder; BillTo: Text; CurrencyKey: Text; ExpectedProject: Text; ExpectedInvoice: Text)
    var
        ProjectNo: Code[20];
    begin
        ProjectNo := NewTargetNo();
        SendCurrency(LanguageId, "Message Type ori"::"Projects.Project.Create", ProjectNo, Customers, Currencies, BillTo, CurrencyKey, Differences);
        CheckStored(ProjectNo, Currencies.Get(ExpectedProject), Currencies.Get(ExpectedInvoice), true, StrSubstNo(CreateCaseTok, LanguageId, BillTo, CurrencyKey), Differences);
        RemoveProject(ProjectNo);
    end;

    local procedure CheckUpdate(LanguageId: Integer; Customers: Dictionary of [Text, Code[20]]; Currencies: Dictionary of [Text, Code[10]]; var Differences: TextBuilder; CurrencyBefore: Text; BillTo: Text; CurrencyKey: Text; ExpectedProject: Text; ExpectedInvoice: Text)
    var
        ProjectNo: Code[20];
        CaseName: Text;
    begin
        CaseName := StrSubstNo(UpdateCaseTok, LanguageId, CurrencyBefore, BillTo, CurrencyKey);
        ProjectNo := NewTargetNo();
        SendCurrency(LanguageId, "Message Type ori"::"Projects.Project.Create", ProjectNo, Customers, Currencies, 'Old', CurrencyBefore, Differences);
        // The state before the update is checked too, so that an update that does nothing cannot pass.
        if CurrencyBefore = '-' then
            CheckStored(ProjectNo, '', Currencies.Get('Old'), true, 'before ' + CaseName, Differences)
        else
            CheckStored(ProjectNo, Currencies.Get(CurrencyBefore), '', true, 'before ' + CaseName, Differences);
        SendCurrency(LanguageId, "Message Type ori"::"Projects.Project.Update", ProjectNo, Customers, Currencies, BillTo, CurrencyKey, Differences);
        CheckStored(ProjectNo, Currencies.Get(ExpectedProject), Currencies.Get(ExpectedInvoice), true, CaseName, Differences);
        RemoveProject(ProjectNo);
    end;

    local procedure SendCurrency(LanguageId: Integer; MessageType: Enum "Message Type ori"; ProjectNo: Code[20]; Customers: Dictionary of [Text, Code[20]]; Currencies: Dictionary of [Text, Code[10]]; BillTo: Text; CurrencyKey: Text; var Differences: TextBuilder)
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request.Add('projectNo', ProjectNo);
        Request.Add('description', 'X Projects currency');
        if BillTo <> '-' then
            Request.Add('billToCustomerNo', Customers.Get(BillTo));
        if CurrencyKey <> '-' then
            Request.Add('currencyCode', Currencies.Get(CurrencyKey));
        Response := Library.SendPublicInLanguage(LanguageId, MessageType, Request);
        if Response.GetText('status') <> 'Success' then
            Differences.AppendLine(Format(Request) + ' -> ' + Format(Response));
    end;

    local procedure CheckStored(ProjectNo: Code[20]; ExpectedProject: Code[10]; ExpectedInvoice: Code[10]; ExpectedExists: Boolean; CaseName: Text; var Differences: TextBuilder)
    var
        Project: Record Job;
        Exists: Boolean;
    begin
        Exists := Project.Get(ProjectNo);
        if (Exists <> ExpectedExists) or (Project."Currency Code" <> ExpectedProject) or (Project."Invoice Currency Code" <> ExpectedInvoice) then
            Differences.AppendLine(StrSubstNo(StoredTok, CaseName, ExpectedExists, ExpectedProject, ExpectedInvoice, Exists, Project."Currency Code", Project."Invoice Currency Code"));
    end;

    local procedure CheckUnknownCurrency(LanguageId: Integer; MessageType: Enum "Message Type ori"; ProjectNo: Code[20]; var Differences: TextBuilder)
    var
        Request: JsonObject;
        Response: JsonObject;
        ExpectedError: Text;
        ExpectedNextStep: Text;
    begin
        ExpectedError := 'The currency in currencyCode does not exist.';
        ExpectedNextStep := 'Send an existing currency code in currencyCode, or an empty value for local currency.';
        if LanguageId = 1039 then begin
            ExpectedError := 'Gjaldmiðillinn í currencyCode er ekki til.';
            ExpectedNextStep := 'Sendu í currencyCode gjaldmiðilskóta sem er til eða tómt gildi fyrir heimamynt.';
        end;
        Request.Add('projectNo', ProjectNo);
        Request.Add('currencyCode', 'X354');
        Response := Library.SendPublicInLanguage(LanguageId, MessageType, Request);
        if Response.GetText('status') <> 'Error' then begin
            Differences.AppendLine(Format(Request) + ' -> ' + Format(Response));
            exit;
        end;
        AddDifference('RecordNotFound', Response.GetText('code'), Differences);
        AddDifference('currencyCode', Response.GetText('parameter'), Differences);
        AddDifference('X354', Response.GetText('received'), Differences);
        AddDifference(ExpectedError, Response.GetText('error'), Differences);
        AddDifference(ExpectedNextStep, Response.GetText('nextStep'), Differences);
    end;

    local procedure CheckCurrencyHelp(LanguageId: Integer; MessageType: Enum "Message Type ori"; var Differences: TextBuilder)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Served: JsonObject;
        Token: JsonToken;
        PreviousLanguage: Integer;
        HelpText: Text;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        if ContractMgt.GetContract(MessageType, Served) then
            foreach Token in Served.GetArray('parameters') do
                if Token.AsObject().GetText('name') = 'currencyCode' then
                    HelpText := Token.AsObject().GetText('description');
        GlobalLanguage(PreviousLanguage);
        AddDifference('Native currency code; empty uses local currency.', HelpText, Differences);
    end;

    local procedure AddDifference(Expected: Text; Actual: Text; var Differences: TextBuilder)
    begin
        if Expected <> Actual then
            Differences.AppendLine(StrSubstNo(DifferenceTok, Expected, Actual));
    end;

    local procedure SeedCurrencyFixture(var Customers: Dictionary of [Text, Code[20]]; var Currencies: Dictionary of [Text, Code[10]]; var SavedSetup: Record "Projects Setup ori") HadSetup: Boolean
    var
        GeneralLedgerSetup: Record "General Ledger Setup";
        Currency: Record Currency;
        Customer: Record Customer;
        Name: Text;
    begin
        HadSetup := SavedSetup.Get();
        Library.EnableAllDomains();
        GeneralLedgerSetup.Get();
        foreach Name in 'Old,New,Project'.Split(',') do begin
            Clear(Currency);
            NewCurrency(Currency);
            Assert.AreNotEqual(GeneralLedgerSetup."LCY Code", Currency.Code, 'The test currency is a foreign currency');
            Currencies.Add(Name, Currency.Code);
        end;
        Currencies.Add('', '');
        foreach Name in 'Old,New,Local'.Split(',') do begin
            Clear(Customer);
            Customer."No." := NewTargetNo();
            Customer.Name := 'X Projects currency';
            if Name <> 'Local' then
                Customer."Currency Code" := Currencies.Get(Name);
            Customer.Insert(false);
            Customers.Add(Name, Customer."No.");
        end;
        Customers.Add('', '');
    end;

    local procedure RemoveProject(ProjectNo: Code[20])
    var
        Project: Record Job;
    begin
        if Project.Get(ProjectNo) then
            Project.Delete(true);
        Commit();
    end;

    local procedure RemoveCurrencyFixture(Customers: Dictionary of [Text, Code[20]]; Currencies: Dictionary of [Text, Code[10]]; SavedSetup: Record "Projects Setup ori"; HadSetup: Boolean)
    var
        Currency: Record Currency;
        Customer: Record Customer;
        Project: Record Job;
        Setup: Record "Projects Setup ori";
        CustomerNo: Code[20];
        CurrencyCode: Code[10];
    begin
        foreach CustomerNo in Customers.Values() do
            if CustomerNo <> '' then begin
                Project.SetRange("Bill-to Customer No.", CustomerNo);
                Project.DeleteAll(true);
                Customer.Get(CustomerNo);
                Customer.Delete(false);
            end;
        foreach CurrencyCode in Currencies.Values() do
            if CurrencyCode <> '' then begin
                Currency.Get(CurrencyCode);
                Currency.Delete(true);
            end;
        Setup.Get();
        if HadSetup then begin
            Setup.TransferFields(SavedSetup, false);
            Setup.Modify(false);
        end else
            Setup.Delete(false);
        Commit();
    end;

    local procedure NewCurrency(var Currency: Record Currency)
    var
        ExchangeRate: Record "Currency Exchange Rate";
    begin
        Currency.Init();
        Currency.Code := CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Currency.Code));
        Currency.Insert(true);
        ExchangeRate.Init();
        ExchangeRate."Currency Code" := Currency.Code;
        ExchangeRate."Starting Date" := DMY2Date(1, 1, 2000);
        ExchangeRate."Exchange Rate Amount" := 1;
        ExchangeRate."Relational Exch. Rate Amount" := 2;
        ExchangeRate."Adjustment Exch. Rate Amount" := 1;
        ExchangeRate."Relational Adjmt Exch Rate Amt" := 2;
        ExchangeRate.Insert(true);
    end;

    local procedure IsLineNoRequired(Parameters: JsonArray): Boolean
    var
        Token: JsonToken;
        Parameter: JsonObject;
    begin
        foreach Token in Parameters do begin
            Parameter := Token.AsObject();
            if Parameter.GetText('name') = 'lineNo' then
                exit(Parameter.GetBoolean('required'));
        end;
        Error('lineNo is not in the contract');
    end;

    local procedure AssertLineExists(Plan: JsonObject; LineNo: Integer)
    var
        PlanningLine: Record "Job Planning Line";
    begin
        Assert.IsTrue(PlanningLine.Get(Plan.GetText('projectNo'), Plan.GetText('taskNo'), LineNo), 'Planning line stored');
    end;

    local procedure GetFirstLineNo(ProjectNo: Text; TaskNo: Text): Integer
    var
        PlanningLine: Record "Job Planning Line";
    begin
        PlanningLine.SetRange("Job No.", CopyStr(ProjectNo, 1, 20));
        PlanningLine.SetRange("Job Task No.", CopyStr(TaskNo, 1, 20));
        PlanningLine.FindFirst();
        exit(PlanningLine."Line No.");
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
