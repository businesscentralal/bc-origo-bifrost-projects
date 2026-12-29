namespace Origo.Bifrost.Projects.Test;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Ledger;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;
using System.Text;
using System.Utilities;

/// <summary>Verifies exact standard-report selection, required filters and safe native XML view serialization.</summary>
codeunit 97126 "Projects Report Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";

    /// <summary>Unknown Report: Has Actionable Refusal.</summary>
    [Test]
    procedure UnknownReport_HasActionableRefusal()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request.Add('report', 'not-a-report');
        Request.Add('format', 'json');
        Response := ValidateRequest(Request);
        Assert.AreEqual('InvalidParameter', Response.GetText('code'), 'Unknown report');
        Assert.AreEqual(Library.LocalizedText('Use one of the values listed in the help.', 'Notaðu eitt gildanna sem talin eru upp í hjálpinni.'), Response.GetText('nextStep'), 'Exact next step');
    end;

    /// <summary>Missing Required Filter: Refuses Before Report Run.</summary>
    [Test]
    procedure MissingRequiredFilter_RefusesBeforeReportRun()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request.Add('report', 'actualToBudget');
        Request.Add('format', 'pdf');
        Response := ValidateRequest(Request);
        Assert.AreEqual('MissingParameter', Response.GetText('code'), 'Project required');
        Assert.AreEqual('projectNo', Response.GetText('parameter'), 'Named missing project filter');
        Assert.AreEqual(Library.LocalizedText('Pass the filter named in the refusal.', 'Sendu síuna sem nefnd er í synjuninni.'), Response.GetText('nextStep'), 'Exact next step');
        Request.Replace('report', 'register');
        Response := ValidateRequest(Request);
        Assert.AreEqual('registerNo', Response.GetText('parameter'), 'Register needs explicit register number');
    end;

    /// <summary>Wrong Type And Unknown Key: Are Not Silently Ignored.</summary>
    [Test]
    procedure WrongTypeAndUnknownKey_AreNotSilentlyIgnored()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request.Add('report', 1009);
        Request.Add('format', 'json');
        Response := ValidateRequest(Request);
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Report selector must be a string');
        Request.Replace('report', 'analysis');
        Request.Add('arbitraryReportId', 1009);
        Response := ValidateRequest(Request);
        Assert.AreEqual('UnknownParameter', Response.GetText('code'), 'No arbitrary report execution');
    end;

    /// <summary>Native Request: Uses Exact Filters And Deterministic Analysis Columns.</summary>
    [Test]
    procedure NativeRequest_UsesExactFiltersAndDeterministicAnalysisColumns()
    var
        Project: Record Job;
        ReportAdapter: Codeunit "Projects Report ori";
        Request: JsonObject;
        Document: XmlDocument;
        Nodes: XmlNodeList;
        Xml: Text;
    begin
        Library.Initialize();
        Project."No." := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20);
        Project.Insert(true);
        Request.Add('report', 'analysis');
        Request.Add('format', 'json');
        Request.Add('projectNo', Project."No.");
        Request.Add('fromDate', '2026-01-01');
        Request.Add('toDate', '2026-01-31');
        Assert.IsFalse(ValidateRequest(Request).Contains('code'), 'Valid filters accepted');
        Xml := ReportAdapter.RequestXml(Request);
        XmlDocument.ReadFrom(Xml, Document);
        Document.SelectNodes('ReportParameters/DataItems/DataItem', Nodes);
        Assert.AreEqual(2, Nodes.Count(), 'Project and task views are serialized');
        Document.SelectNodes('ReportParameters/Options/Field', Nodes);
        Assert.AreEqual(17, Nodes.Count(), 'All eight amount/currency selections and zero-task exclusion fixed; no saved user options');
        Assert.IsTrue(Xml.Contains(Project."No."), 'Exact project view retained');
    end;

    /// <summary>Edge: Xml Filter Cannot Inject Another Data Item.</summary>
    [Test]
    procedure Edge_XmlFilterCannotInjectAnotherDataItem()
    var
        ReportAdapter: Codeunit "Projects Report ori";
        Request: JsonObject;
        Document: XmlDocument;
        Nodes: XmlNodeList;
    begin
        Request.Add('report', 'actualToBudget');
        Request.Add('format', 'json');
        Request.Add('projectNo', 'X&<test>');
        XmlDocument.ReadFrom(ReportAdapter.RequestXml(Request), Document);
        Document.SelectNodes('ReportParameters/DataItems/DataItem', Nodes);
        Assert.AreEqual(2, Nodes.Count(), 'Filter XML is text, never injected markup');
    end;

    /// <summary>Native dataset decimals become JSON numbers and caption/total rows are excluded.</summary>
    [Test]
    procedure AnalysisDataset_ProducesTypedAmounts()
    var
        Adapter: Codeunit "Projects Report ori";
        Document: XmlDocument;
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
    begin
        Document := Dataset('<Column name="No_Job">OWN-PROJECT</Column><Column name="JobTaskNo_JobTask">OWN-TASK</Column><Column name="Amt1">1234.56</Column><Column name="Amt6">-9.5</Column>');
        Rows := Adapter.ShapeDataset('analysis', Document);
        Assert.AreEqual(1, Rows.Count(), 'One native task row');
        Rows.Get(0, Token);
        Row := Token.AsObject();
        Assert.AreEqual('OWN-PROJECT', Row.GetText('projectNo'), 'Exact project');
        Assert.AreEqual('OWN-TASK', Row.GetText('taskNo'), 'Exact task');
        Assert.AreEqual(1234.56, Row.GetDecimal('budgetPriceLCY'), 'Budget price numeric');
        Assert.AreEqual(-9.5, Row.GetDecimal('actualCostLCY'), 'Negative actual cost retained');
        Assert.AreEqual(0, Row.GetDecimal('invoicedCostLCY'), 'Missing native amount is numeric zero');
    end;

    /// <summary>Native actual-to-budget buffer amounts retain their own budget, usage and difference meaning.</summary>
    [Test]
    procedure ActualToBudgetDataset_PreservesDifferenceAndIdentifiers()
    var
        Adapter: Codeunit "Projects Report ori";
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
    begin
        Rows := Adapter.ShapeDataset('actualToBudget', Dataset('<Column name="JobDiffBufferNo">OWN-ITEM</Column><Column name="JobDiffBufferUOMcode">PCS</Column><Column name="Amt1">8</Column><Column name="Amt2">3</Column><Column name="Amt3">5</Column><Column name="Amt4">24</Column><Column name="Amt5">9</Column><Column name="Amt6">15</Column>'));
        Assert.AreEqual(1, Rows.Count(), 'One native buffer row');
        Rows.Get(0, Token);
        Row := Token.AsObject();
        Assert.AreEqual('OWN-ITEM', Row.GetText('no'), 'Native item identity');
        Assert.AreEqual('PCS', Row.GetText('unitOfMeasureCode'), 'Native UOM');
        Assert.AreEqual(8, Row.GetDecimal('budgetQuantity'), 'Native budget quantity');
        Assert.AreEqual(3, Row.GetDecimal('actualQuantity'), 'Native usage quantity');
        Assert.AreEqual(5, Row.GetDecimal('quantityDifference'), 'Native difference');
        Assert.AreEqual(15, Row.GetDecimal('costDifferenceLCY'), 'Native cost difference');
    end;

    /// <summary>The usage-only second buffer has different native column names and must not disappear.</summary>
    [Test]
    procedure UsageOnlyDataset_UsesSecondNativeBuffer()
    var
        Adapter: Codeunit "Projects Report ori";
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
    begin
        Rows := Adapter.ShapeDataset('actualToBudget', Dataset('<Column name="JobDiffBuffer2No">OWN-UNBUDGETED</Column><Column name="Amt21">2</Column><Column name="Amt39">-2</Column><Column name="Amt55">10</Column><Column name="Amt66">-10</Column>'));
        Assert.AreEqual(1, Rows.Count(), 'Usage-only native buffer retained');
        Rows.Get(0, Token);
        Row := Token.AsObject();
        Assert.AreEqual(0, Row.GetDecimal('budgetQuantity'), 'No budget');
        Assert.AreEqual(2, Row.GetDecimal('actualQuantity'), 'Usage quantity');
        Assert.AreEqual(-10, Row.GetDecimal('costDifferenceLCY'), 'Unbudgeted cost difference');
    end;

    /// <summary>Register details use native ledger entry identifiers and numeric amounts.</summary>
    [Test]
    procedure RegisterDataset_ProducesLedgerRows()
    var
        Adapter: Codeunit "Projects Report ori";
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
    begin
        Rows := Adapter.ShapeDataset('register', Dataset('<Column name="Job_Ledger_Entry__Entry_No__">42</Column><Column name="Job_Register__No__">7</Column><Column name="Job_Ledger_Entry__Job_No__">OWN-PROJECT</Column><Column name="Job_Ledger_Entry_Quantity">-2.5</Column><Column name="Job_Ledger_Entry__Total_Cost__LCY__">-15.25</Column>'));
        Assert.AreEqual(1, Rows.Count(), 'One native ledger row');
        Rows.Get(0, Token);
        Row := Token.AsObject();
        Assert.AreEqual(42, Row.GetInteger('entryNo'), 'Native ledger identifier');
        Assert.AreEqual(7, Row.GetInteger('registerNo'), 'Native register identifier');
        Assert.AreEqual(-2.5, Row.GetDecimal('quantity'), 'Native signed quantity');
        Assert.AreEqual(-15.25, Row.GetDecimal('totalCostLCY'), 'Native signed cost');
    end;

    /// <summary>G8: register entryType and type are English enum names in every language.</summary>
    [Test]
    procedure RegisterDataset_EnumValuesAreEnglishInIcelandic()
    var
        LedgerEntry: Record "Job Ledger Entry";
        Adapter: Codeunit "Projects Report ori";
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
        EntryNo: Integer;
        SavedLanguage: Integer;
    begin
        if LedgerEntry.FindLast() then
            EntryNo := LedgerEntry."Entry No." + 1000
        else
            EntryNo := 1000;
        LedgerEntry.Init();
        LedgerEntry."Entry No." := EntryNo;
        LedgerEntry."Entry Type" := LedgerEntry."Entry Type"::Usage;
        LedgerEntry.Type := LedgerEntry.Type::Item;
        LedgerEntry.Insert(false);
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        Rows := Adapter.ShapeDataset('register', Dataset('<Column name="Job_Ledger_Entry__Entry_No__">' + Format(EntryNo, 0, 9) + '</Column><Column name="Job_Register__No__">7</Column><Column name="Job_Ledger_Entry__Entry_Type_">Notkun</Column><Column name="Job_Ledger_Entry_Type">Vara</Column>'));
        GlobalLanguage(SavedLanguage);
        LedgerEntry.Delete(false);
        Rows.Get(0, Token);
        Row := Token.AsObject();
        Assert.AreEqual('Usage', Row.GetText('entryType'), 'English entry type');
        Assert.AreEqual('Item', Row.GetText('type'), 'English type');
    end;

    /// <summary>A register with several ledger entries of mixed types yields one row per entry (#110).</summary>
    [Test]
    procedure RegisterDataset_NestedEntries_ReturnsEveryEntry()
    var
        Ledger: Record "Job Ledger Entry";
        Adapter: Codeunit "Projects Report ori";
        Document: XmlDocument;
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
        FirstEntry: Integer;
    begin
        Ledger.ReadIsolation := IsolationLevel::ReadCommitted;
        if Ledger.FindLast() then
            FirstEntry := Ledger."Entry No." + 1
        else
            FirstEntry := 1;
        Ledger.Init();
        Ledger."Entry No." := FirstEntry;
        Ledger.Type := Ledger.Type::Resource;
        Ledger.Insert(false);
        Ledger.Init();
        Ledger."Entry No." := FirstEntry + 1;
        Ledger.Type := Ledger.Type::Item;
        Ledger.Insert(false);
        XmlDocument.ReadFrom('<ReportDataSet><DataItems><DataItem name="Job_Register"><Columns><Column name="Job_Register__No__">9</Column></Columns><DataItems>' +
            '<DataItem name="Job_Ledger_Entry"><Columns><Column name="Job_Ledger_Entry__Entry_No__">' + Format(FirstEntry, 0, 9) + '</Column><Column name="Job_Ledger_Entry_Type">Resource</Column></Columns></DataItem>' +
            '<DataItem name="Job_Ledger_Entry"><Columns><Column name="Job_Ledger_Entry__Entry_No__">' + Format(FirstEntry + 1, 0, 9) + '</Column><Column name="Job_Ledger_Entry_Type">Item</Column></Columns></DataItem>' +
            '</DataItems></DataItem></DataItems></ReportDataSet>', Document);
        Rows := Adapter.ShapeDataset('register', Document);
        Assert.AreEqual(2, Rows.Count(), 'Every ledger entry of the register');
        Rows.Get(1, Token);
        Row := Token.AsObject();
        Assert.AreEqual(FirstEntry + 1, Row.GetInteger('entryNo'), 'Second entry present');
        Assert.AreEqual('Item', Row.GetText('type'), 'Item line present');
        Assert.AreEqual(9, Row.GetInteger('registerNo'), 'Register number taken from the enclosing item');
    end;

    /// <summary>Native register report over raw register and entries returns the full From..To range (#110).</summary>
    [Test]
    procedure NativeRegister_ReturnsFullEntryRange()
    var
        Register: Record "Job Register";
        Ledger: Record "Job Ledger Entry";
        Adapter: Codeunit "Projects Report ori";
        Request: JsonObject;
        Rows: JsonArray;
        FirstEntry: Integer;
        Index: Integer;
    begin
        Library.Initialize();
        Ledger.ReadIsolation := IsolationLevel::ReadCommitted;
        if Ledger.FindLast() then
            FirstEntry := Ledger."Entry No." + 1
        else
            FirstEntry := 1;
        for Index := 0 to 2 do begin
            Clear(Ledger);
            Ledger."Entry No." := FirstEntry + Index;
            Ledger."Job No." := 'ZZ110P';
            Ledger."Job Task No." := '100';
            Ledger."Posting Date" := 20261101D;
            Ledger."Document No." := 'ZZ110';
            Ledger."Entry Type" := Ledger."Entry Type"::Usage;
            if Index = 1 then
                Ledger.Type := Ledger.Type::Item
            else
                Ledger.Type := Ledger.Type::Resource;
            Ledger."No." := 'ZZ110';
            Ledger.Quantity := Index + 1;
            Ledger.Insert(false);
        end;
        Register.ReadIsolation := IsolationLevel::ReadCommitted;
        if Register.FindLast() then
            Register."No." += 1
        else
            Register."No." := 1;
        Register."From Entry No." := FirstEntry;
        Register."To Entry No." := FirstEntry + 2;
        Register.Insert(true);
        Request.Add('report', 'register');
        Request.Add('format', 'json');
        Request.Add('registerNo', Register."No.");
        Rows := Adapter.RenderJson(Request);
        Assert.AreEqual(3, Rows.Count(), 'All three entries From..To, any line type');
    end;

    /// <summary>Empty datasets and header/totals-only datasets answer an empty shaped list.</summary>
    [Test]
    procedure EmptyAndCaptionDatasets_ReturnEmptyList()
    var
        Adapter: Codeunit "Projects Report ori";
        Rows: JsonArray;
        Name: Text;
        Names: List of [Text];
    begin
        Names.Add('actualToBudget');
        Names.Add('analysis');
        Names.Add('wipToGL');
        Names.Add('register');
        foreach Name in Names do begin
            Rows := Adapter.ShapeDataset(Name, Dataset(''));
            Assert.AreEqual(0, Rows.Count(), 'No rows for ' + Name);
            Rows := Adapter.ShapeDataset(Name, Dataset('<Column name="CompanyName">Owned company</Column><Column name="JobTotalAmt4">10</Column>'));
            Assert.AreEqual(0, Rows.Count(), 'Captions/totals excluded for ' + Name);
        end;
    end;

    /// <summary>Executes the real native report for an isolated empty project without creating ledger entries.</summary>
    [Test]
    procedure NativeEmptyActualToBudget_ReturnsEmptyList()
    var
        Project: Record Job;
        Adapter: Codeunit "Projects Report ori";
        Request: JsonObject;
        Rows: JsonArray;
    begin
        Library.Initialize();
        Project."No." := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Project."No."));
        Project.Insert(true);
        Request.Add('report', 'actualToBudget');
        Request.Add('format', 'json');
        Request.Add('projectNo', Project."No.");
        Rows := Adapter.RenderJson(Request);
        Assert.AreEqual(0, Rows.Count(), 'No task or planning rows is a successful empty report');
    end;

    /// <summary>WIP continuation rows retain their account identity and the native balance/difference meanings.</summary>
    [Test]
    procedure WipDataset_RetainsContinuationPostingGroups()
    var
        Adapter: Codeunit "Projects Report ori";
        Document: XmlDocument;
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
    begin
        XmlDocument.ReadFrom('<ReportDataSet><DataItems><DataItem><Column name="GLAcc__No__">OWN-ACCOUNT</Column><Column name="GLAcc_Name">Owned account</Column><Column name="JobBuffer__Account_No__2_">GROUP-A</Column><Column name="JobBuffer__Amount_3_">90</Column><Column name="GLAccJobTotal">100</Column><Column name="GLAccJobTotal___JobBuffer__Amount_3_">10</Column></DataItem><DataItem><Column name="JobBuffer__Account_No__2_">GROUP-B</Column><Column name="GLAccJobTotal">120</Column><Column name="GLAccJobTotal___JobBuffer__Amount_3_">120</Column></DataItem></DataItems></ReportDataSet>', Document);
        Rows := Adapter.ShapeDataset('wipToGL', Document);
        Assert.AreEqual(2, Rows.Count(), 'Both native posting group rows retained');
        Rows.Get(0, Token);
        Row := Token.AsObject();
        Assert.AreEqual(90, Row.GetDecimal('glBalanceLCY'), 'Amount3 is native G/L balance');
        Assert.AreEqual(100, Row.GetDecimal('wipAmountLCY'), 'Native WIP running total');
        Assert.AreEqual(10, Row.GetDecimal('differenceLCY'), 'Native difference retained');
        Rows.Get(1, Token);
        Row := Token.AsObject();
        Assert.AreEqual('OWN-ACCOUNT', Row.GetText('accountNo'), 'Native continuation carries same account');
        Assert.AreEqual('GROUP-B', Row.GetText('postingGroup'), 'Continuation posting group retained');
    end;

    /// <summary>Only the four verified BC 28 standard reports can be selected.</summary>
    [Test]
    procedure Selectors_MapOnlyToVerifiedNativeReportIds()
    var
        Adapter: Codeunit "Projects Report ori";
    begin
        Assert.AreEqual(1009, Adapter.ReportId('actualToBudget'), 'Native Actual to Budget');
        Assert.AreEqual(1008, Adapter.ReportId('analysis'), 'Native Analysis');
        Assert.AreEqual(1010, Adapter.ReportId('wipToGL'), 'Native WIP to G/L');
        Assert.AreEqual(1015, Adapter.ReportId('register'), 'Native Register');
        Assert.AreEqual(0, Adapter.ReportId('1009'), 'Arbitrary numeric selectors excluded');
    end;

    /// <summary>Native analysis calculation and XML shaping agree on fresh nonzero budget amounts.</summary>
    [Test]
    procedure NativeAnalysis_ProducesOwnedNonzeroBudget()
    var
        Adapter: Codeunit "Projects Report ori";
        Planning: JsonObject;
        Request: JsonObject;
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
    begin
        Planning := Library.NewPlanningRequest('Item');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Planning), 'Success');
        Request.Add('report', 'analysis');
        Request.Add('format', 'json');
        Request.Add('projectNo', Planning.GetText('projectNo'));
        Request.Add('taskNo', Planning.GetText('taskNo'));
        Request.Add('fromDate', '2026-10-01');
        Request.Add('toDate', '2026-10-31');
        Rows := Adapter.RenderJson(Request);
        Assert.AreEqual(1, Rows.Count(), 'One native task row for owned task');
        Rows.Get(0, Token);
        Row := Token.AsObject();
        Assert.AreEqual(Planning.GetText('projectNo'), Row.GetText('projectNo'), 'Native exact project filter');
        Assert.AreEqual(33, Row.GetDecimal('budgetPriceLCY'), 'Native three units at price11');
        Assert.AreEqual(21, Row.GetDecimal('budgetCostLCY'), 'Native three units at cost7');
        Assert.AreEqual(0, Row.GetDecimal('actualCostLCY'), 'No posted actual usage');
        Request.Replace('fromDate', '2026-11-01');
        Request.Replace('toDate', '2026-11-30');
        Rows := Adapter.RenderJson(Request);
        Assert.AreEqual(0, Rows.Count(), 'Out-of-range planning quantities do not appear');
    end;

    /// <summary>A project-wide request (no taskNo) returns one row per task with non-zero amounts (#69).</summary>
    [Test]
    procedure NativeProjectWide_ReturnsEveryTaskWithAmounts()
    var
        Adapter: Codeunit "Projects Report ori";
        Planning: JsonObject;
        Second: JsonObject;
        Task: JsonObject;
        Request: JsonObject;
        Rows: JsonArray;
    begin
        Planning := Library.NewPlanningRequest('Item');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Planning), 'Success');
        Task.Add('projectNo', Planning.GetText('projectNo'));
        Task.Add('taskNo', 'X200');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", Task), 'Success');
        Task.Replace('taskNo', 'X300');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", Task), 'Success');
        Second := Planning.Clone().AsObject();
        Second.Replace('taskNo', 'X200');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Second), 'Success');
        Second.Replace('taskNo', 'X300');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Second), 'Success');
        Request.Add('report', 'analysis');
        Request.Add('format', 'json');
        Request.Add('projectNo', Planning.GetText('projectNo'));
        Rows := Adapter.RenderJson(Request);
        Assert.AreEqual(3, Rows.Count(), 'Analysis: one row per task');
        AssertEveryTaskWithAmount(Rows, Planning.GetText('taskNo'), 'budgetPriceLCY', 'Analysis');
        Request.Replace('report', 'actualToBudget');
        Rows := Adapter.RenderJson(Request);
        Assert.AreEqual(3, Rows.Count(), 'Actual to budget: one row per task');
        AssertEveryTaskWithAmount(Rows, Planning.GetText('taskNo'), 'budgetCostLCY', 'Actual to budget');
    end;

    /// <summary>Analysis json leaves out every task without amounts, also heading and total tasks (#303).</summary>
    [Test]
    procedure NativeAnalysis_LeavesOutTasksWithoutAmounts()
    var
        Task: Record "Job Task";
        Adapter: Codeunit "Projects Report ori";
        Planning: JsonObject;
        Request: JsonObject;
        Rows: JsonArray;
        Token: JsonToken;
        ProjectNo: Code[20];
        TaskNo: Text;
        Seen: List of [Text];
    begin
        Planning := Library.NewPlanningRequest('Item');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Planning), 'Success');
        ProjectNo := CopyStr(Planning.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        InsertTask(ProjectNo, '0000H', Task."Job Task Type"::Heading, '');
        InsertTask(ProjectNo, 'ZZEMPTY', Task."Job Task Type"::Posting, '');
        InsertTask(ProjectNo, 'ZZTOTAL', Task."Job Task Type"::Total, '0000H..ZZEMPTY');
        Request.Add('report', 'analysis');
        Request.Add('format', 'json');
        Request.Add('projectNo', ProjectNo);

        Rows := Adapter.RenderJson(Request);

        foreach Token in Rows do begin
            TaskNo := Token.AsObject().GetText('taskNo');
            Seen.Add(TaskNo);
            Assert.AreEqual(33, Token.AsObject().GetDecimal('budgetPriceLCY'), 'Amount of task ' + TaskNo);
        end;
        Assert.AreEqual(2, Seen.Count(), 'Only the tasks with amounts');
        Assert.IsTrue(Seen.Contains(Planning.GetText('taskNo')), 'Posting task with an amount');
        Assert.IsTrue(Seen.Contains('ZZTOTAL'), 'Total task with an amount');
    end;

    /// <summary>A project with only a heading gives an empty analysis list and still a valid PDF (#303).</summary>
    [Test]
    procedure NativeAnalysis_HeadingOnlyProject_ReturnsEmptyListAndPdf()
    var
        Task: Record "Job Task";
        Adapter: Codeunit "Projects Report ori";
        Project: JsonObject;
        Request: JsonObject;
        ProjectNo: Code[20];
    begin
        Project := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Project), 'Success');
        ProjectNo := CopyStr(Project.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        InsertTask(ProjectNo, 'HEAD', Task."Job Task Type"::Heading, '');
        Request.Add('report', 'analysis');
        Request.Add('format', 'json');
        Request.Add('projectNo', ProjectNo);

        Assert.AreEqual(0, Adapter.RenderJson(Request).Count(), 'No row for a heading without amounts');
        Request.Replace('format', 'pdf');
        Assert.IsTrue(Adapter.RenderPdf(Request).StartsWith('JVBERi0'), 'Valid PDF');
    end;

    local procedure InsertTask(ProjectNo: Code[20]; TaskNo: Code[20]; TaskType: Enum "Job Task Type"; Totaling: Text)
    var
        Task: Record "Job Task";
    begin
        Task."Job No." := ProjectNo;
        Task."Job Task No." := TaskNo;
        Task."Job Task Type" := TaskType;
        Task.Totaling := CopyStr(Totaling, 1, MaxStrLen(Task.Totaling));
        Task.Insert(true);
    end;

    local procedure AssertEveryTaskWithAmount(Rows: JsonArray; FirstTaskNo: Text; AmountKey: Text; Context: Text)
    var
        Token: JsonToken;
        Row: JsonObject;
        Seen: List of [Text];
        Expected: List of [Text];
        TaskNo: Text;
        i: Integer;
    begin
        Expected.Add(FirstTaskNo);
        Expected.Add('X200');
        Expected.Add('X300');
        for i := 0 to Rows.Count() - 1 do begin
            Rows.Get(i, Token);
            Row := Token.AsObject();
            TaskNo := Row.GetText('taskNo');
            Assert.IsTrue(Expected.Contains(TaskNo), Context + ': unexpected task ' + TaskNo);
            Assert.IsFalse(Seen.Contains(TaskNo), Context + ': task repeated ' + TaskNo);
            Seen.Add(TaskNo);
            Assert.AreNotEqual(0, Row.GetDecimal(AmountKey), Context + ': non-zero ' + AmountKey + ' for ' + TaskNo);
        end;
        Assert.AreEqual(3, Seen.Count(), Context + ': three distinct tasks');
    end;

    /// <summary>Native actual-to-budget uses the same confirmed project/task filters and buffer quantities.</summary>
    [Test]
    procedure NativeActualToBudget_ProducesOwnedPlanningQuantity()
    var
        Adapter: Codeunit "Projects Report ori";
        Planning: JsonObject;
        Request: JsonObject;
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
    begin
        Planning := Library.NewPlanningRequest('Item');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Planning), 'Success');
        Request.Add('report', 'actualToBudget');
        Request.Add('format', 'json');
        Request.Add('projectNo', Planning.GetText('projectNo'));
        Request.Add('taskNo', Planning.GetText('taskNo'));
        Rows := Adapter.RenderJson(Request);
        Assert.AreEqual(1, Rows.Count(), 'One native item budget detail');
        Rows.Get(0, Token);
        Row := Token.AsObject();
        Assert.AreEqual(Planning.GetText('no'), Row.GetText('no'), 'Native item identifier');
        Assert.AreEqual(3, Row.GetDecimal('budgetQuantity'), 'Native planned quantity');
        Assert.AreEqual(0, Row.GetDecimal('actualQuantity'), 'No actual usage');
        Assert.AreEqual(21, Row.GetDecimal('budgetCostLCY'), 'Native planned cost');
    end;

    /// <summary>Native PDF output uses the standard layout and produces a valid PDF for populated and empty projects.</summary>
    [Test]
    procedure NativePdf_StandardLayoutAndEmptyProject()
    var
        Adapter: Codeunit "Projects Report ori";
        Planning: JsonObject;
        Project: JsonObject;
        Request: JsonObject;
        Pdf: Text;
    begin
        Planning := Library.NewPlanningRequest('Item');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Planning), 'Success');
        Request.Add('report', 'actualToBudget');
        Request.Add('format', 'pdf');
        Request.Add('projectNo', Planning.GetText('projectNo'));
        Pdf := Adapter.RenderPdf(Request);
        Assert.IsTrue(Pdf.StartsWith('JVBERi0'), 'Populated native report PDF signature');
        Project := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Project), 'Success');
        Request.Replace('projectNo', Project.GetText('projectNo'));
        Pdf := Adapter.RenderPdf(Request);
        Assert.IsTrue(Pdf.StartsWith('JVBERi0'), 'Empty native report still has a valid PDF signature');
    end;

    /// <summary>The registered shipping type exposes the same read-only report contract as its adapter.</summary>
    [Test]
    procedure RegisteredReport_ExposesTypedReadOnlyContract()
    var
        MessageType: Enum "Message Type ori";
        Contract: Interface "Msg Contract ori";
        Parameters: JsonArray;
        Effect: JsonObject;
    begin
        MessageType := "Message Type ori"::"Projects.Report.Get";
        Contract := MessageType;
        Assert.IsTrue(Contract.GetParameters(Parameters), 'Registered type has report parameters');
        Assert.AreEqual(8, Parameters.Count(), 'All seven report selector and filter keys plus output are advertised');
        Assert.IsTrue(Contract.GetEffect(Effect), 'Registered type advertises its effect');
        Assert.AreEqual('read', Effect.GetText('effect'), 'Report type is read only');
        Assert.IsFalse(Effect.GetBoolean('idempotent'), 'Staged output writes a staging row, so the report type is not idempotent');
    end;

    /// <summary>All remaining standard reports preserve empty JSON and PDF behavior on self-created records.</summary>
    [Test]
    procedure NativeEmptyReports_AnalysisWipAndRegisterReturnEmptyRowsAndPdf()
    var
        Project: Record Job;
        Register: Record "Job Register";
        Adapter: Codeunit "Projects Report ori";
        Request: JsonObject;
        Rows: JsonArray;
        Name: Text;
        Names: List of [Text];
    begin
        Library.Initialize();
        Project."No." := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Project."No."));
        Project.Insert(true);
        Register.ReadIsolation := IsolationLevel::ReadCommitted;
        if Register.FindLast() then
            Register."No." += 1
        else
            Register."No." := 1;
        Register."From Entry No." := 1;
        Register."To Entry No." := 0;
        Register.Insert(true);
        Names.Add('analysis');
        Names.Add('wipToGL');
        Names.Add('register');
        foreach Name in Names do begin
            Clear(Request);
            Request.Add('report', Name);
            Request.Add('format', 'json');
            if Name = 'register' then
                Request.Add('registerNo', Register."No.")
            else
                Request.Add('projectNo', Project."No.");
            Rows := Adapter.RenderJson(Request);
            Assert.AreEqual(0, Rows.Count(), 'Empty native detail rows for ' + Name);
            Request.Replace('format', 'pdf');
            Assert.IsTrue(Adapter.RenderPdf(Request).StartsWith('JVBERi0'), 'Valid empty native PDF for ' + Name);
        end;
    end;

    /// <summary>Native posted WIP retains nonzero costs in separate owned accounts instead of cancelling the fixture to zero.</summary>
    [Test]
    [HandlerFunctions('DeclineOwnedDimensionUpdates')]
    procedure NativePostedWip_PreservesNonzeroAccountAmounts()
    var
        Adapter: Codeunit "Projects Report ori";
        WIPRequest: JsonObject;
        Request: JsonObject;
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
        AbsoluteCosts: Decimal;
    begin
        WIPRequest := Library.NewEconomicWIPRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", WIPRequest), 'Success');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Post", WIPRequest), 'Success');
        Request.Add('report', 'wipToGL');
        Request.Add('format', 'json');
        Request.Add('projectNo', WIPRequest.GetText('projectNo'));
        Request.Add('fromDate', '2026-01-01');
        Request.Add('toDate', '2026-12-31');
        Rows := Adapter.RenderJson(Request);
        Assert.AreEqual(2, Rows.Count(), 'Applied and recognized costs retain distinct native account rows');
        foreach Token in Rows do begin
            Row := Token.AsObject();
            Assert.AreEqual(WIPRequest.GetText('projectNo'), Row.GetText('postingGroup'), 'Only the owned posting group');
            Assert.AreEqual(21, Abs(Row.GetDecimal('wipCostLCY')), 'Each native cost amount remains nonzero');
            Assert.AreEqual(Row.GetDecimal('wipCostLCY'), Row.GetDecimal('wipAmountLCY'), 'Native account total retains the cost');
            AbsoluteCosts += Abs(Row.GetDecimal('wipCostLCY'));
        end;
        Assert.AreEqual(42, AbsoluteCosts, 'Both signs of the posted cost are represented');
        Library.RemoveOwnedWIPDimensions();
    end;

    /// <summary>#183 AC3: wipToGL account rows reconcile with the account totals and G/L registers returned by Projects.WIP.Post.</summary>
    [Test]
    [HandlerFunctions('DeclineOwnedDimensionUpdates')]
    procedure Story183_AC3_WipToGL_ReconcilesWithPostAnswer()
    var
        GLEntry: Record "G/L Entry";
        Adapter: Codeunit "Projects Report ori";
        WIPRequest: JsonObject;
        Request: JsonObject;
        PostResponse: JsonObject;
        Rows: JsonArray;
        Token: JsonToken;
        Account: JsonToken;
        Register: JsonToken;
        Row: JsonObject;
        Found: Boolean;
        RegisterTotal: Decimal;
        ReportTotal: Decimal;
    begin
        // Story #183, AC3 | Time: explicit 2026 range | Risk: owned WIP fixture only
        WIPRequest := Library.NewEconomicWIPRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.WIP.Calculate", WIPRequest), 'Success');
        PostResponse := Library.ExecuteNative("Message Type ori"::"Projects.WIP.Post", WIPRequest);
        Library.AssertStatus(PostResponse, 'Success');
        Request.Add('report', 'wipToGL');
        Request.Add('format', 'json');
        Request.Add('projectNo', WIPRequest.GetText('projectNo'));
        Request.Add('fromDate', '2026-01-01');
        Request.Add('toDate', '2026-12-31');
        Rows := Adapter.RenderJson(Request);
        Assert.IsTrue(Rows.Count() > 0, 'wipToGL shows the posted rows');
        foreach Token in Rows do begin
            Row := Token.AsObject();
            Found := false;
            foreach Account in PostResponse.GetArray('accounts') do
                if Account.AsObject().GetText('accountNo') = Row.GetText('accountNo') then begin
                    Found := true;
                    Assert.AreEqual(Account.AsObject().GetDecimal('amount'), Row.GetDecimal('wipAmountLCY'), 'wipToGL account total equals the Post answer: ' + Row.GetText('accountNo'));
                end;
            Assert.IsTrue(Found, 'Every wipToGL account was posted by this call: ' + Row.GetText('accountNo'));
            ReportTotal += Abs(Row.GetDecimal('wipAmountLCY'));
            // The register ranges of this call hold exactly the report's account amount.
            RegisterTotal := 0;
            foreach Register in PostResponse.GetArray('registers') do begin
                GLEntry.SetRange("Entry No.", Register.AsObject().GetInteger('fromEntryNo'), Register.AsObject().GetInteger('toEntryNo'));
                GLEntry.SetRange("G/L Account No.", Row.GetText('accountNo'));
                GLEntry.CalcSums(Amount);
                RegisterTotal += GLEntry.Amount;
            end;
            Assert.AreEqual(Row.GetDecimal('wipAmountLCY'), RegisterTotal, 'Register range reconciles with wipToGL: ' + Row.GetText('accountNo'));
        end;
        Assert.IsTrue(ReportTotal <> 0, 'Nonzero posted WIP is reconciled');
        Library.RemoveOwnedWIPDimensions();
    end;

    [ConfirmHandler]
    procedure DeclineOwnedDimensionUpdates(Question: Text[1024]; var Reply: Boolean)
    begin
        if Question.Contains('Allowed Values Filter') or Question.Contains('Sía fyrir leyfileg gildi') then
            Assert.IsTrue(Question.Contains('dimension value X') or Question.Contains('víddargildin X'), 'Only an owned dimension value is involved: ' + Question)
        else begin
            Assert.IsTrue(Question.Contains('You have changed a dimension.') or Question.Contains('Vídd hefur verið breytt'), 'Unexpected native confirmation: ' + Question);
            Assert.IsTrue(Question.Contains('Do you want to update the lines?') or Question.Contains('uppfæra línurnar'), 'Unexpected native confirmation: ' + Question);
        end;
        Reply := false;
    end;

    /// <summary>Register at 1039 with an unset Format Region renders Icelandic language and the is-IS culture.</summary>
    [Test]
    procedure Region_Is1039UnsetFormatRegion_UsesIcelandicCulture()
    begin
        RunRegionCase(1039, 0, 'is-IS', 'is-IS');
    end;

    /// <summary>An explicit en-US Format Region wins over the 1039 culture while the language stays Icelandic.</summary>
    [Test]
    procedure Region_Is1039ExplicitEnUs_KeepsIcelandicLanguageWithUsFormat()
    begin
        RunRegionCase(1039, 1033, 'is-IS', 'en-US');
    end;

    /// <summary>1033 with en-US renders English language and US formats.</summary>
    [Test]
    procedure Region_En1033EnUs_UsesUsCulture()
    begin
        RunRegionCase(1033, 1033, 'en-US', 'en-US');
    end;

    /// <summary>Session language and the render override are restored after success and after a forced failure.</summary>
    [Test]
    procedure Region_RestoresSessionAfterSuccessAndFailure()
    var
        Adapter: Codeunit "Projects Report ori";
        TempBlob: Codeunit "Temp Blob";
        Request: JsonObject;
        Document: XmlDocument;
        Root: XmlElement;
        Attribute: XmlAttribute;
        Output: OutStream;
        Input: InStream;
        StartLanguage: Integer;
    begin
        Library.Initialize();
        StartLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        Request.Add('report', 'register');
        Request.Add('format', 'pdf');
        Request.Add('registerNo', NewRegister());
        Assert.IsTrue(Adapter.RenderPdf(Request).StartsWith('JVBERi0'), 'PDF rendered');
        Assert.AreEqual(1039, GlobalLanguage(), 'Language unchanged after success');
        TempBlob.CreateOutStream(Output, TextEncoding::UTF8);
        asserterror Adapter.SaveAsInCallerRegion(0, '', ReportFormat::Pdf, 1039, 'is-IS', Output);
        Assert.AreEqual(1039, GlobalLanguage(), 'Language unchanged after failure');
        GlobalLanguage(1033);
        TempBlob.CreateOutStream(Output, TextEncoding::UTF8);
        Report.SaveAs(Adapter.ReportId('register'), Adapter.RequestXml(Request), ReportFormat::Xml, Output);
        TempBlob.CreateInStream(Input, TextEncoding::UTF8);
        XmlDocument.ReadFrom(Input, Document);
        Document.GetRoot(Root);
        Root.Attributes().Get('language', Attribute);
        Assert.AreEqual('en-US', Attribute.Value(), 'Render override ended with the call');
        GlobalLanguage(StartLanguage);
    end;

    /// <summary>Every report type renders in the caller's scope and its JSON rows (unscoped, as before) do not change after a PDF render.</summary>
    [Test]
    procedure EveryReport_RendersScopedPdfAndJsonStaysInvariant()
    var
        Project: Record Job;
        Adapter: Codeunit "Projects Report ori";
        Request: JsonObject;
        Names: List of [Text];
        Name: Text;
        Before: Text;
        Pdf: Text;
        StartLanguage: Integer;
    begin
        Library.Initialize();
        StartLanguage := GlobalLanguage();
        Project."No." := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Project."No."));
        Project.Insert(true);
        Names.Add('actualToBudget');
        Names.Add('analysis');
        Names.Add('wipToGL');
        Names.Add('register');
        foreach Name in Names do begin
            Clear(Request);
            Request.Add('report', Name);
            Request.Add('format', 'json');
            if Name = 'register' then
                Request.Add('registerNo', NewRegister())
            else
                Request.Add('projectNo', Project."No.");
            GlobalLanguage(1039);
            Before := JsonText(Adapter.RenderJson(Request));
            Request.Replace('format', 'pdf');
            Pdf := Adapter.RenderPdf(Request);
            Assert.IsTrue(Pdf.StartsWith('JVBERi0'), 'Scoped PDF: ' + Name);
            Request.Replace('format', 'json');
            Assert.AreEqual(Before, JsonText(Adapter.RenderJson(Request)), 'JSON rows unchanged after PDF render: ' + Name);
            Assert.AreEqual(1039, GlobalLanguage(), 'Session language restored: ' + Name);
            Assert.AreEqual('is-IS', RenderedAttribute(Name, Request, 'language', 0), 'Report language: ' + Name);
        end;
        GlobalLanguage(StartLanguage);
    end;

    local procedure RunRegionCase(ReportLanguage: Integer; LocaleId: Integer; ExpectedLanguage: Text; ExpectedRegion: Text)
    var
        Request: JsonObject;
        StartLanguage: Integer;
    begin
        Library.Initialize();
        StartLanguage := GlobalLanguage();
        GlobalLanguage(ReportLanguage);
        Request.Add('report', 'register');
        Request.Add('format', 'pdf');
        Request.Add('registerNo', NewRegister());
        Assert.AreEqual(ExpectedLanguage, RenderedAttribute('register', Request, 'language', LocaleId), 'Report language');
        Assert.AreEqual(ExpectedRegion, RenderedAttribute('register', Request, 'formatRegion', LocaleId), 'Format region');
        Assert.AreEqual(ReportLanguage, GlobalLanguage(), 'Session language unchanged');
        GlobalLanguage(StartLanguage);
    end;

    local procedure RenderedAttribute(ReportName: Text; Request: JsonObject; AttributeName: Text; LocaleId: Integer): Text
    var
        Adapter: Codeunit "Projects Report ori";
        TempBlob: Codeunit "Temp Blob";
        Document: XmlDocument;
        Root: XmlElement;
        Attribute: XmlAttribute;
        Output: OutStream;
        Input: InStream;
    begin
        TempBlob.CreateOutStream(Output, TextEncoding::UTF8);
        Adapter.SaveAsInCallerRegion(Adapter.ReportId(ReportName), Adapter.RequestXml(Request), ReportFormat::Xml, GlobalLanguage(), Adapter.CallerFormatRegion(GlobalLanguage(), LocaleId), Output);
        TempBlob.CreateInStream(Input, TextEncoding::UTF8);
        XmlDocument.ReadFrom(Input, Document);
        Document.GetRoot(Root);
        Root.Attributes().Get(AttributeName, Attribute);
        exit(Attribute.Value());
    end;

    local procedure JsonText(Rows: JsonArray) Result: Text
    begin
        Rows.WriteTo(Result);
    end;

    local procedure NewRegister(): Integer
    var
        Register: Record "Job Register";
        Ledger: Record "Job Ledger Entry";
    begin
        Ledger.ReadIsolation := IsolationLevel::ReadCommitted;
        if Ledger.FindLast() then
            Ledger."Entry No." += 1
        else
            Ledger."Entry No." := 1;
        Ledger."Job No." := 'ZZ184P';
        Ledger."Job Task No." := '100';
        Ledger."Posting Date" := 20261215D;
        Ledger."Document No." := 'ZZ184';
        Ledger."Entry Type" := Ledger."Entry Type"::Usage;
        Ledger.Type := Ledger.Type::Resource;
        Ledger."No." := 'ZZ184';
        Ledger.Quantity := 1;
        Ledger."Total Cost (LCY)" := 5580;
        Ledger.Insert(false);
        Register.ReadIsolation := IsolationLevel::ReadCommitted;
        if Register.FindLast() then
            Register."No." += 1
        else
            Register."No." := 1;
        Register."From Entry No." := Ledger."Entry No.";
        Register."To Entry No." := Ledger."Entry No.";
        Register.Insert(true);
        exit(Register."No.");
    end;

    local procedure Dataset(Columns: Text) Document: XmlDocument
    begin
        XmlDocument.ReadFrom('<ReportDataSet><DataItems><DataItem>' + Columns + '</DataItem></DataItems></ReportDataSet>', Document);
    end;

    /// <summary>Staged output of an empty project is the same raw PDF as the inline render, readable once through Blob Staging.</summary>
    [Test]
    procedure StagedOutput_EmptyProject_ReadbackMatchesInlineBytes()
    var
        Staging: Codeunit "Blob Staging ori";
        Base64: Codeunit "Base64 Convert";
        TempBlob: Codeunit "Temp Blob";
        Project: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        InlineResponse: JsonObject;
        StagingId: Guid;
        Raw: InStream;
        Expected: Text;
        Actual: Text;
    begin
        Project := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Project), 'Success');
        Request.Add('report', 'analysis');
        Request.Add('format', 'pdf');
        Request.Add('projectNo', Project.GetText('projectNo'));
        InlineResponse := ExecuteReport(Request);
        Request.Add('output', 'staged');
        Response := ExecuteReport(Request);
        Library.AssertStatus(Response, 'Success');
        Assert.IsTrue(Response.GetBoolean('staged'), 'Staged flag');
        Assert.IsFalse(Response.Contains('pdfBase64'), 'No inline content when staged');
        Assert.AreEqual('application/pdf', Response.GetText('contentType'), 'Content type');
        Assert.AreEqual('ProjectAnalysis-' + Project.GetText('projectNo') + '.pdf', Response.GetText('fileName'), 'File name');
        Assert.AreEqual(LowerCase(Response.GetText('stagingId')), Response.GetText('stagingId'), 'Lowercase id');
        Assert.IsFalse(Response.GetText('stagingId').Contains('{'), 'No braces');
        Evaluate(StagingId, Response.GetText('stagingId'));
        Assert.IsTrue(Staging.Take(StagingId, TempBlob), 'Owner can take the staged row');
        Assert.AreEqual(Response.GetInteger('byteSize'), TempBlob.Length(), 'byteSize is the raw length');
        TempBlob.CreateInStream(Raw);
        Actual := Base64.ToBase64(Raw);
        Expected := InlineResponse.GetText('pdfBase64');
        Assert.AreEqual(Expected, Actual, 'Staged bytes equal inline bytes');
        Assert.IsFalse(Staging.Take(StagingId, TempBlob), 'Take consumes the row');
    end;

    /// <summary>A populated report stages a real PDF and never leaks base64 into the response.</summary>
    [Test]
    procedure StagedOutput_PopulatedProject_IsPdf()
    var
        Staging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        Planning: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        StagingId: Guid;
        Raw: InStream;
        Header: Text;
    begin
        Planning := Library.NewPlanningRequest('Item');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Planning), 'Success');
        Request.Add('report', 'actualToBudget');
        Request.Add('format', 'pdf');
        Request.Add('projectNo', Planning.GetText('projectNo'));
        Request.Add('output', 'STAGED');
        Response := ExecuteReport(Request);
        Library.AssertStatus(Response, 'Success');
        Assert.AreEqual('ProjectActualToBudget-' + Planning.GetText('projectNo') + '.pdf', Response.GetText('fileName'), 'File name');
        Evaluate(StagingId, Response.GetText('stagingId'));
        Assert.IsTrue(Staging.Take(StagingId, TempBlob), 'Take');
        TempBlob.CreateInStream(Raw);
        Raw.ReadText(Header, 4);
        Assert.AreEqual('%PDF', Header, 'PDF signature of raw bytes');
        Assert.AreEqual(Response.GetInteger('byteSize'), TempBlob.Length(), 'byteSize');
    end;

    /// <summary>Missing output, JSON null, inline in any case and json rows keep the unchanged inline contract.</summary>
    [Test]
    procedure Output_InlineDefault_IsUnchanged()
    var
        Project: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Value: Text;
        Values: List of [Text];
    begin
        Project := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Project), 'Success');
        Request.Add('report', 'analysis');
        Request.Add('format', 'pdf');
        Request.Add('projectNo', Project.GetText('projectNo'));
        Response := ExecuteReport(Request);
        Assert.IsTrue(Response.Contains('pdfBase64'), 'Default is inline');
        Assert.IsFalse(Response.Contains('stagingId') or Response.Contains('staged'), 'No staging fields inline');
        Values.Add('inline');
        Values.Add('INLINE');
        Values.Add('Inline');
        foreach Value in Values do begin
            Request.Remove('output');
            Request.Add('output', Value);
            Response := ExecuteReport(Request);
            Assert.IsTrue(Response.Contains('pdfBase64'), 'Inline: ' + Value);
        end;
        Request.Remove('output');
        Request.ReadFrom('{"report":"analysis","format":"pdf","projectNo":"' + Project.GetText('projectNo') + '","output":null}');
        Response := ExecuteReport(Request);
        Assert.IsTrue(Response.Contains('pdfBase64'), 'JSON null means inline');
        Request.Replace('format', 'json');
        Request.Replace('output', 'inline');
        Response := ExecuteReport(Request);
        Assert.IsTrue(Response.Contains('rows'), 'json with inline output is unchanged');
    end;

    /// <summary>Invalid output values and staged json are refused before any render or staging write.</summary>
    [Test]
    procedure Output_InvalidValues_AreRefusedLocalized()
    var
        Request: JsonObject;
        Response: JsonObject;
        Value: Text;
        Values: List of [Text];
    begin
        Request.Add('report', 'analysis');
        Request.Add('format', 'pdf');
        Request.Add('projectNo', 'NOPROJECT');
        Values.Add('');
        Values.Add(' staged');
        Values.Add('staged ');
        Values.Add('file');
        Values.Add('base64');
        foreach Value in Values do begin
            Request.Remove('output');
            Request.Add('output', Value);
            Response := ValidateRequest(Request);
            Assert.AreEqual('InvalidParameter', Response.GetText('code'), 'Refused: [' + Value + ']');
            Assert.AreEqual('output', Response.GetText('parameter'), 'Named parameter: [' + Value + ']');
            Assert.AreEqual(Library.LocalizedText('Use output inline or staged.', 'Notaðu output inline eða staged.'), Response.GetText('nextStep'), 'Next step');
        end;
        Request.Replace('output', 1);
        Assert.AreEqual('InvalidParameterFormat', ValidateRequest(Request).GetText('code'), 'Number');
        Request.Replace('output', true);
        Assert.AreEqual('InvalidParameterFormat', ValidateRequest(Request).GetText('code'), 'Boolean');
        Request.Replace('format', 'json');
        Request.Replace('output', 'staged');
        Response := ValidateRequest(Request);
        Assert.AreEqual('InvalidParameter', Response.GetText('code'), 'Staged json refused');
        Assert.AreEqual('output', Response.GetText('parameter'), 'Staged json parameter');
        Assert.AreEqual(Library.LocalizedText('Use output staged only with format pdf.', 'Notaðu output staged aðeins með format pdf.'), Response.GetText('nextStep'), 'Staged json next step');
    end;

    /// <summary>The contract declares output, is no longer idempotent and documents chaining.</summary>
    [Test]
    procedure Output_ContractDocumentsStaging()
    var
        Contract: Interface "Msg Contract ori";
        MessageType: Enum "Message Type ori";
        Parameters: JsonArray;
        Effect: JsonObject;
        Notes: Text;
        Found: Boolean;
        Token: JsonToken;
    begin
        MessageType := "Message Type ori"::"Projects.Report.Get";
        Contract := MessageType;
        Contract.GetParameters(Parameters);
        foreach Token in Parameters do
            if Token.AsObject().GetText('name') = 'output' then
                Found := true;
        Assert.IsTrue(Found, 'output is a declared parameter');
        Contract.GetEffect(Effect);
        Assert.IsFalse(Effect.GetBoolean('idempotent'), 'Staging writes a row');
        Contract.GetNotes(Notes);
        Assert.IsTrue(Notes.Contains('@N.stagingId'), 'Notes document chaining');
        AssertStagedContractExample(Contract, 1033);
        AssertStagedContractExample(Contract, 1039);
    end;

    local procedure AssertStagedContractExample(Contract: Interface "Msg Contract ori"; LanguageId: Integer)
    var
        Examples: JsonArray;
        Example: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        PreviousLanguage: Integer;
    begin
        // [SCENARIO] Help examples expose a usable staged PDF contract and localized chaining instructions.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Contract.GetExamples(Examples);
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual(2, Examples.Count(), 'Inline and staged examples are both available');
        Examples.Get(0, Token);
        Assert.AreEqual('json', Token.AsObject().GetObject('request').GetObject('data').GetText('format'), 'Original analysis example remains first');
        Examples.Get(1, Token);
        Example := Token.AsObject();
        Request := Example.GetObject('request');
        Assert.AreEqual('Projects.Report.Get', Request.GetText('type'), 'Staged example calls the report type');
        Request := Request.GetObject('data');
        Assert.AreEqual('pdf', Request.GetText('format'), 'Staged example requests PDF');
        Assert.AreEqual('staged', Request.GetText('output'), 'Staged output is explicit');
        Response := Example.GetObject('response');
        Assert.IsTrue(Response.GetBoolean('staged'), 'Staged response flag');
        Assert.IsTrue(Response.Contains('stagingId'), 'Staging id is documented');
        Assert.AreEqual('application/pdf', Response.GetText('contentType'), 'PDF content type');
        Assert.AreEqual('ProjectAnalysis-PROJECT-001.pdf', Response.GetText('fileName'), 'File name matches the request');
        Assert.IsTrue(Response.GetInteger('byteSize') > 0, 'Raw byte count is documented');
        Assert.IsFalse(Response.Contains('pdfBase64'), 'Staged example omits inline content');
        Assert.IsTrue(Example.GetText('notes').Contains('attachments: [{"stagingId": "@N.stagingId"}]'), 'Concrete playbook attachment chaining');
        if LanguageId = 1039 then
            Assert.IsTrue(Example.GetText('notes').Contains('Í skrefi N'), 'Icelandic chaining instructions')
        else
            Assert.IsTrue(Example.GetText('notes').Contains('In playbook step N'), 'English chaining instructions');
    end;

    local procedure ExecuteReport(Request: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        ReportAdapter: Codeunit "Projects Report ori";
    begin
        Library.Initialize();
        TempArgument.ID := CreateGuid();
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        ReportAdapter.Execute(TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure ValidateRequest(Request: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        ReportAdapter: Codeunit "Projects Report ori";
        Response: JsonObject;
    begin
        Library.Initialize();
        TempArgument.ID := CreateGuid();
        TempArgument.Insert(true);
        if ReportAdapter.Validate(TempArgument, Request) then
            Response.Add('status', 'Success')
        else
            Response := TempArgument.GetResponseJson();
        exit(Response);
    end;

    /// <summary>#305 AC1/AC2/AC3: the Report.Get help lists report, format and every code, each code once.</summary>
    [Test]
    procedure Issue305_AC3_ReportGet_AnswersAreInHelp()
    var
        Planning: JsonObject;
        Request: JsonObject;
    begin
        Planning := Library.NewPlanningRequest('Item');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Planning), 'Success');
        Request.Add('report', 'actualToBudget');
        Request.Add('format', 'json');
        Request.Add('projectNo', Planning.GetText('projectNo'));
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.Report.Get");
        Library.AssertCallInHelp("Message Type ori"::"Projects.Report.Get", Request, '');
        Library.AssertSharedRefusalsInHelp("Message Type ori"::"Projects.Report.Get", Request, 'report');
        Request.Replace('format', 'pdf');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Report.Get", Request, '');
        Request.Add('output', 'staged');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Report.Get", Request, '');
        Request.Replace('projectNo', 'X-NOT-FOUND');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Report.Get", Request, 'RecordNotFound');
    end;
}
