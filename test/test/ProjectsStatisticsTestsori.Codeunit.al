namespace Origo.Bifrost.Projects.Test;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Ledger;
using System.TestLibraries.Utilities;
/// <summary>Native statistics match standard BC amounts and preserve project/task isolation.</summary>
codeunit 97108 "Projects Statistics Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";

    [Test]
    procedure Scenario_AC01_AllTypes_ReturnsNativeTotals()
    var
        Request: JsonObject;
        Response: JsonObject;
        Statistics: JsonObject;
        Budget: JsonObject;
        Actual: JsonObject;
        Billable: JsonObject;
        Invoiced: JsonObject;
        No: Code[20];
    begin
        // Story #6, AC01 | Time: fixture 2026-10-16 | Risk: owned component fixtures, no shipping licence proof.
        No := NewStatisticsProject();
        SeedAmounts(No, 'X100', 10000, "Job Planning Line Type"::Resource, 7, 14);
        SeedAmounts(No, 'X100', 20000, "Job Planning Line Type"::Item, 11, 22);
        SeedAmounts(No, 'X100', 30000, "Job Planning Line Type"::"G/L Account", 13, 26);
        Request.Add('projectNo', No);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Statistics.Get", Request);
        Library.AssertStatus(Response, 'Success');
        Assert.AreEqual('LCY', Response.GetText('currency'), 'Amounts explicitly identify LCY');
        Statistics := Response.GetObject('statistics');
        Budget := Statistics.GetObject('budget');
        Actual := Statistics.GetObject('actual');
        Billable := Statistics.GetObject('billable');
        Invoiced := Statistics.GetObject('invoiced');
        Assert.AreEqual(31, Budget.GetObject('total').GetDecimal('cost'), 'Budget sums all three native types');
        Assert.AreEqual(62, Budget.GetObject('total').GetDecimal('price'), 'Budget price');
        Assert.AreEqual(31, Actual.GetObject('total').GetDecimal('cost'), 'Actual native usage cost');
        Assert.AreEqual(62, Actual.GetObject('total').GetDecimal('price'), 'Actual uses native line amount');
        Assert.AreEqual(31, Billable.GetObject('total').GetDecimal('cost'), 'Both lines count as billable');
        Assert.AreEqual(62, Invoiced.GetObject('total').GetDecimal('price'), 'Native sales sign is normalized');
        Assert.AreEqual(7, Budget.GetObject('resource').GetDecimal('cost'), 'Resource split');
        Assert.AreEqual(11, Budget.GetObject('item').GetDecimal('cost'), 'Item split');
        Assert.AreEqual(13, Budget.GetObject('glAccount').GetDecimal('cost'), 'G/L split');
    end;

    [Test]
    procedure Scenario_AC01_TaskBreakdown_IsolatesProjectsAndTasks()
    var
        Task: Record "Job Task";
        Request: JsonObject;
        Response: JsonObject;
        Tasks: JsonArray;
        No: Code[20];
        OtherNo: Code[20];
    begin
        // Story #6, AC01 | Time: fixture date fixed | Risk: total tasks must not double count.
        No := NewStatisticsProject();
        OtherNo := NewStatisticsProject();
        SeedAmounts(No, 'X100', 10000, "Job Planning Line Type"::Resource, 7, 14);
        SeedAmounts(OtherNo, 'X100', 10000, "Job Planning Line Type"::Resource, 999, 1998);
        Task.Init();
        Task."Job No." := No;
        Task."Job Task No." := 'XTOTAL';
        Task."Job Task Type" := Task."Job Task Type"::Total;
        Task.Totaling := 'X100';
        Task.Insert(true);
        Request.Add('projectNo', No);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.BudgetVsActual.Get", Request);
        Library.AssertStatus(Response, 'Success');
        Tasks := Response.GetArray('tasks');
        Assert.AreEqual(1, Tasks.Count(), 'Only posting tasks returned');
        Assert.AreEqual('X100', Tasks.GetObject(0).GetText('taskNo'), 'Own task key');
        Assert.AreEqual(7, Tasks.GetObject(0).GetObject('statistics').GetObject('actual').GetObject('total').GetDecimal('cost'), 'Other project excluded');
        Request.Add('taskNo', 'X100');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.BudgetVsActual.Get", Request);
        Assert.AreEqual(1, Response.GetArray('tasks').Count(), 'Exact task filter');
    end;

    [Test]
    procedure Scenario_AC01_EmptyAndMissingProject_StableResponses()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #6, AC01 | Time: no dependency | Risk: empty results differ from missing project.
        Request.Add('projectNo', NewStatisticsProject());
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Statistics.Get", Request);
        Library.AssertStatus(Response, 'Success');
        Assert.AreEqual(0, Response.GetObject('statistics').GetObject('actual').GetObject('total').GetDecimal('cost'), 'Empty project returns zero');
        Request.Replace('projectNo', 'X-NO-SUCH-PROJECT');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Statistics.Get", Request);
        Assert.AreEqual('RecordNotFound', Response.GetText('code'), 'Unknown project refused');
        Assert.AreEqual('projectNo', Response.GetText('parameter'), 'Project key named');
        Clear(Request);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Statistics.Get", Request);
        Assert.AreEqual('MissingParameter', Response.GetText('code'), 'Missing project key validated');
    end;

    [Test]
    procedure Scenario_D3_UnknownTask_ReturnsLocalizedNotFound()
    var
        Request: JsonObject;
        Response: JsonObject;
        OriginalLanguage: Integer;
        English: Text;
    begin
        // Review #17 D3 | Time: no dependency | Risk: explicit missing task must differ from an empty project.
        Request.Add('projectNo', NewStatisticsProject());
        Request.Add('taskNo', 'X-NO-SUCH-TASK');
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.BudgetVsActual.Get", Request);
        Assert.AreEqual('RecordNotFound', Response.GetText('code'), 'Unknown task must refuse, not return empty Success');
        Assert.AreEqual('taskNo', Response.GetText('parameter'), 'The refusal identifies the exact task key');
        Assert.IsFalse(Response.Contains('tasks'), 'Refusal must not expose a success task array');
        English := Response.GetText('error');
        Assert.AreEqual('Send taskNo with the number of an existing posting task in this project, or omit taskNo to get every posting task.', Response.GetText('nextStep'), 'The refusal names the correction (#275)');
        GlobalLanguage(1039);
        Response := Library.ExecuteNative("Message Type ori"::"Projects.BudgetVsActual.Get", Request);
        Assert.AreEqual('RecordNotFound', Response.GetText('code'), 'Icelandic request has the same stable error code');
        Assert.AreNotEqual(English, Response.GetText('error'), 'Task-not-found explanation is localized');
        Assert.AreEqual('Sendu taskNo með númeri bókunarverkhluta sem er til í þessu verkefni eða slepptu taskNo til að fá alla bókunarverkhluta.', Response.GetText('nextStep'), 'The Icelandic refusal names the correction (#275)');
        GlobalLanguage(OriginalLanguage);
    end;

    [Test]
    procedure Scenario_D3_OtherProjectTask_IsNotAValidTarget()
    var
        Task: Record "Job Task";
        Request: JsonObject;
        Response: JsonObject;
        OtherNo: Code[20];
    begin
        // Review #17 D3 | Time: no dependency | Risk: task lookup must retain project scope.
        Request.Add('projectNo', NewStatisticsProject());
        OtherNo := NewStatisticsProject();
        Task.Init();
        Task."Job No." := OtherNo;
        Task."Job Task No." := 'X-OTHER-TASK';
        Task.Insert(true);
        Request.Add('taskNo', Task."Job Task No.");
        Response := Library.ExecuteNative("Message Type ori"::"Projects.BudgetVsActual.Get", Request);
        Assert.AreEqual('RecordNotFound', Response.GetText('code'), 'A task belonging to another project is not found');
    end;

    local procedure NewStatisticsProject(): Code[20]
    var
        Request: JsonObject;
        TaskRequest: JsonObject;
    begin
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        TaskRequest.Add('projectNo', Request.GetText('projectNo'));
        TaskRequest.Add('taskNo', 'X100');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", TaskRequest), 'Success');
        exit(CopyStr(Request.GetText('projectNo'), 1, 20));
    end;

    local procedure SeedAmounts(ProjectNo: Code[20]; TaskNo: Code[20]; LineNo: Integer; Type: Enum "Job Planning Line Type"; Cost: Decimal; Price: Decimal)
    var
        Plan: Record "Job Planning Line";
        Ledger: Record "Job Ledger Entry";
        EntryNo: Integer;
    begin
        Plan.Init();
        Plan."Job No." := ProjectNo;
        Plan."Job Task No." := TaskNo;
        Plan."Line No." := LineNo;
        Plan.Type := Type;
        Plan.Validate("Line Type", Plan."Line Type"::"Both Budget and Billable");
        Plan."Total Cost (LCY)" := Cost;
        Plan."Line Amount (LCY)" := Price;
        Plan.Insert(true);
        if Ledger.FindLast() then
            EntryNo := Ledger."Entry No.";
        Ledger.Init();
        Ledger."Entry No." := EntryNo + 1;
        Ledger."Job No." := ProjectNo;
        Ledger."Job Task No." := TaskNo;
        Ledger."Entry Type" := Ledger."Entry Type"::Usage;
        Ledger.Type := Type;
        Ledger."Total Cost (LCY)" := Cost;
        Ledger."Line Amount (LCY)" := Price;
        Ledger.Insert(true);
        Ledger."Entry No." += 1;
        Ledger."Entry Type" := Ledger."Entry Type"::Sale;
        Ledger."Total Cost (LCY)" := -Cost;
        Ledger."Line Amount (LCY)" := -Price;
        Ledger.Insert(true);
    end;

    [Test]
    procedure Scenario_275_StatisticsGet_RequiredInputNamesCorrection()
    var
        Request: JsonObject;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] An existing project.
        Request.Add('projectNo', Library.NewSentinelProject());
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.Statistics.Get", Request, 'projectNo', 20);
    end;

    [Test]
    procedure Scenario_275_BudgetVsActualGet_RequiredInputNamesCorrection()
    var
        Request: JsonObject;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] An existing project and task.
        Request.Add('projectNo', Library.NewSentinelProject());
        Request.Add('taskNo', 'X100');
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.BudgetVsActual.Get", Request, 'projectNo', 20);
    end;

    /// <summary>#305 AC1/AC2/AC3: the Statistics help lists currency and every code, and says that the call changes nothing.</summary>
    [Test]
    procedure Issue305_AC3_Statistics_AnswersAreInHelp()
    var
        Contract: Interface "Msg Contract ori";
        Request: JsonObject;
        EmptyRequest: JsonObject;
        Effect: JsonObject;
    begin
        Request.Add('projectNo', NewStatisticsProject());
        Library.AssertCallInHelp("Message Type ori"::"Projects.Statistics.Get", Request, '');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Statistics.Get", EmptyRequest, 'MissingParameter');
        // An unknown key is ignored with a warning, and refused only when the call sends strict true.
        Request.Add('unexpectedKey', 1);
        Library.AssertCallInHelp("Message Type ori"::"Projects.Statistics.Get", Request, '');
        Library.AssertAnswerInHelp("Message Type ori"::"Projects.Statistics.Get", DispatchStrict305(Request), 'UnknownParameter');
        Request.Remove('unexpectedKey');
        Request.Replace('projectNo', 1);
        Library.AssertCallInHelp("Message Type ori"::"Projects.Statistics.Get", Request, 'InvalidParameterFormat');
        Request.Replace('projectNo', 'X-NO-SUCH-PROJECT');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Statistics.Get", Request, 'RecordNotFound');
        Contract := "Message Type ori"::"Projects.Statistics.Get";
        Contract.GetEffect(Effect);
        Assert.AreEqual('read', Effect.GetText('effect'), 'Statistics only reads');
        Assert.IsTrue(Effect.GetText('changes').StartsWith('Nothing is changed'), 'The effect says that nothing changes: ' + Effect.GetText('changes'));
    end;

    /// <summary>Sends Statistics.Get with strict true; Foundation answers in the default language of the setup.</summary>
    local procedure DispatchStrict305(Request: JsonObject) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        RequestText: Text;
        ResponseText: Text;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Commit();
        Dispatcher.ExecuteStrict("Message Type ori"::"Projects.Statistics.Get", "Message Version ori"::"1.0", '', 'XPROJECTS305', 'application/json', RequestContent, ResponseContent, ContentType, false);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    /// <summary>#296: every code and field that BudgetVsActual.Get returns, also currency, is in its help in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_296_AC1_BudgetVsActualHelp()
    var
        Request: JsonObject;
    begin
        Request.Add('projectNo', NewStatisticsProject());
        Library.AssertCallInHelp("Message Type ori"::"Projects.BudgetVsActual.Get", Request, '');
        Assert.IsTrue(Library.HelpChapter("Message Type ori"::"Projects.BudgetVsActual.Get", 'response').Contains('"currency"'), 'The help lists currency.');
        Library.AssertCallInHelp("Message Type ori"::"Projects.BudgetVsActual.Get", Library.RequestWithout(Request, 'projectNo'), 'MissingParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.BudgetVsActual.Get", Library.RequestWith(Request, 'projectNo', '5'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.BudgetVsActual.Get", Library.RequestWith(Request, 'taskNo', '"XNOSUCHTASK"'), 'RecordNotFound');
        // Only a strict call refuses an undeclared key.
        Library.AssertCallInHelp("Message Type ori"::"Projects.BudgetVsActual.Get", Library.RequestWith(Request, 'unknownKey', '1'), '');
        Library.AssertStrictCallInHelp("Message Type ori"::"Projects.BudgetVsActual.Get", Library.RequestWith(Request, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.BudgetVsActual.Get", Request, 'InvalidParameter');
        Library.AssertHelpComplete("Message Type ori"::"Projects.BudgetVsActual.Get", '');
    end;

}
