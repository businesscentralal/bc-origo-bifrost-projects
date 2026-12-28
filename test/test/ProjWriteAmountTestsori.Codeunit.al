namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Microsoft.Finance.Currency;
using Microsoft.Pricing.Asset;
using Microsoft.Pricing.PriceList;
using Microsoft.Pricing.Source;
using Microsoft.Sales.Pricing;
using Microsoft.Utilities;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Sales.Customer;
using System.TestLibraries.Utilities;

/// <summary>Planning line amounts after Projects writes that change the Bill-to customer (#307) or several amount fields (#297).</summary>
codeunit 97133 "Proj. Write Amount Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    // The faults only show without a user interface, so the writes run in a background session.
    RequiredTestIsolation = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";

    [Test]
    procedure Scenario_307_AC01_NewBillToCustomer_KeepsLineAmounts()
    var
        Project: Record Job;
        TextLine: Record "Job Planning Line";
        ProjectNo: Code[20];
        CustomerNo: Code[20];
        NewCustomerNo: Code[20];
        ResourceNo: Code[20];
    begin
        ProjectNo := NewProject('', CustomerNo, ResourceNo);
        AddResourceLine(ProjectNo, 30000, ResourceNo, 3);
        NewCustomerNo := NewCustomer('');

        ChangeBillTo(ProjectNo, NewCustomerNo);

        AssertAmounts(ProjectNo, 10000, 25, 0, 0, 50);
        AssertAmounts(ProjectNo, 30000, 25, 0, 0, 75);
        TextLine.Get(ProjectNo, 'X100', 20000);
        Assert.AreEqual('X text line', TextLine.Description, 'The text line is left alone');
        Assert.AreEqual(0, TextLine."Line Amount", 'The text line has no amount');
        Project.Get(ProjectNo);
        Assert.AreEqual(NewCustomerNo, Project."Bill-to Customer No.", 'Bill-to customer must change');
        Assert.AreEqual(CustomerNo, Project."Sell-to Customer No.", 'Sell-to customer must stay');
    end;

    [Test]
    procedure Scenario_307_AC01_ExistingLineDiscount_MatchesNativeChange()
    var
        ProjectNo: Code[20];
        NativeProjectNo: Code[20];
        CustomerNo: Code[20];
        ResourceNo: Code[20];
        NativeResourceNo: Code[20];
        NewCustomerNo: Code[20];
    begin
        ProjectNo := NewProject('', CustomerNo, ResourceNo);
        NativeProjectNo := NewProject('', CustomerNo, NativeResourceNo);
        SetLineDiscount(ProjectNo, 10);
        SetLineDiscount(NativeProjectNo, 10);
        NewCustomerNo := NewCustomer('');

        ChangeBillTo(ProjectNo, NewCustomerNo);
        ChangeBillToNatively(NativeProjectNo, NewCustomerNo);

        AssertSameAmounts(NativeProjectNo, ProjectNo);
    end;

    [Test]
    procedure Scenario_307_AC02_NewPriceGroupWithDiscount_MatchesNativeChange()
    var
        PriceListLine: Record "Price List Line";
        NativePriceListLine: Record "Price List Line";
        CustomerPriceGroup: Record "Customer Price Group";
        Customer: Record Customer;
        ProjectNo: Code[20];
        NativeProjectNo: Code[20];
        CustomerNo: Code[20];
        NewCustomerNo: Code[20];
        ResourceNo: Code[20];
        NativeResourceNo: Code[20];
    begin
        ProjectNo := NewProject('', CustomerNo, ResourceNo);
        NativeProjectNo := NewProject('', CustomerNo, NativeResourceNo);
        NewCustomerNo := NewCustomer('');
        CustomerPriceGroup.Init();
        CustomerPriceGroup.Code := CopyStr(NewCustomerNo, 1, MaxStrLen(CustomerPriceGroup.Code));
        CustomerPriceGroup.Insert();
        Customer.Get(NewCustomerNo);
        Customer."Customer Price Group" := CustomerPriceGroup.Code;
        Customer.Modify();
        AddDiscount(PriceListLine, "Price Source Type"::"Customer Price Group", CustomerPriceGroup.Code, ResourceNo, 10);
        AddDiscount(NativePriceListLine, "Price Source Type"::"Customer Price Group", CustomerPriceGroup.Code, NativeResourceNo, 10);

        ChangeBillTo(ProjectNo, NewCustomerNo);
        ChangeBillToNatively(NativeProjectNo, NewCustomerNo);

        AssertSameAmounts(NativeProjectNo, ProjectNo);
        PriceListLine.Delete();
        NativePriceListLine.Delete();
        CustomerPriceGroup.Delete();
    end;

    [Test]
    procedure Scenario_307_AC02_DiscountForCustomerNo_MatchesNativeChange()
    var
        PriceListLine: Record "Price List Line";
        NativePriceListLine: Record "Price List Line";
        ProjectNo: Code[20];
        NativeProjectNo: Code[20];
        CustomerNo: Code[20];
        NewCustomerNo: Code[20];
        ResourceNo: Code[20];
        NativeResourceNo: Code[20];
    begin
        ProjectNo := NewProject('', CustomerNo, ResourceNo);
        NativeProjectNo := NewProject('', CustomerNo, NativeResourceNo);
        NewCustomerNo := NewCustomer('');
        AddDiscount(PriceListLine, "Price Source Type"::Customer, NewCustomerNo, ResourceNo, 10);
        AddDiscount(NativePriceListLine, "Price Source Type"::Customer, NewCustomerNo, NativeResourceNo, 10);

        ChangeBillTo(ProjectNo, NewCustomerNo);
        ChangeBillToNatively(NativeProjectNo, NewCustomerNo);

        AssertSameAmounts(NativeProjectNo, ProjectNo);
        PriceListLine.Delete();
        NativePriceListLine.Delete();
    end;

    [Test]
    procedure Scenario_307_AC02_ProjectWithCurrency_MatchesNativeChange()
    var
        Project: Record Job;
        ProjectNo: Code[20];
        NativeProjectNo: Code[20];
        CustomerNo: Code[20];
        NewCustomerNo: Code[20];
        ResourceNo: Code[20];
        CurrencyCode: Code[10];
    begin
        CurrencyCode := NewCurrency();
        ProjectNo := NewProject(CurrencyCode, CustomerNo, ResourceNo);
        NativeProjectNo := NewProject(CurrencyCode, CustomerNo, ResourceNo);
        NewCustomerNo := NewCustomer('');

        ChangeBillTo(ProjectNo, NewCustomerNo);
        ChangeBillToNatively(NativeProjectNo, NewCustomerNo);

        AssertSameAmounts(NativeProjectNo, ProjectNo);
        Project.Get(ProjectNo);
        Assert.AreEqual(CurrencyCode, Project."Currency Code", 'The project keeps its currency');
    end;

    [Test]
    procedure Scenario_307_AC02_CustomerWithCurrency_MatchesNativeChange()
    var
        ProjectNo: Code[20];
        NativeProjectNo: Code[20];
        CustomerNo: Code[20];
        ResourceNo: Code[20];
        NewCustomerNo: Code[20];
        CurrencyCode: Code[10];
    begin
        CurrencyCode := NewCurrency();
        ProjectNo := NewProject(CurrencyCode, CustomerNo, ResourceNo);
        NativeProjectNo := NewProject(CurrencyCode, CustomerNo, ResourceNo);
        NewCustomerNo := NewCustomer(NewCurrency());

        ChangeBillTo(ProjectNo, NewCustomerNo);
        ChangeBillToNatively(NativeProjectNo, NewCustomerNo);

        AssertSameAmounts(NativeProjectNo, ProjectNo);
        AssertAmounts(ProjectNo, 10000, 25, 0, 0, 50);
    end;

    [Test]
    procedure Scenario_307_RefusedCustomer_LeavesProjectAndLines()
    var
        Project: Record Job;
        Request: JsonObject;
        ProjectNo: Code[20];
        CustomerNo: Code[20];
        ResourceNo: Code[20];
        Before: Text;
    begin
        ProjectNo := NewProject('', CustomerNo, ResourceNo);
        Before := Snapshot(ProjectNo);
        Request.Add('projectNo', ProjectNo);
        Request.Add('billToCustomerNo', 'XNOCUSTOMER');

        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", Request), 'Error');

        Project.Get(ProjectNo);
        Assert.AreEqual(CustomerNo, Project."Bill-to Customer No.", 'Customer must stay');
        Assert.AreEqual(Before, Snapshot(ProjectNo), 'Lines must stay');
    end;

    [Test]
    procedure Scenario_297_AC01_QuantityAndPrice_AllThreeTypes()
    var
        Kind: Text;
        Kinds: List of [Text];
        ProjectNo: Code[20];
        CustomerNo: Code[20];
        ResourceNo: Code[20];
    begin
        Kinds.Add('PlanningLine');
        Kinds.Add('Task');
        Kinds.Add('Project');
        foreach Kind in Kinds do begin
            ProjectNo := NewProject('', CustomerNo, ResourceNo);
            UpdateLine(Kind, ProjectNo, 3, -1, 22);
            AssertAmounts(ProjectNo, 10000, 22, 0, 0, 66);
        end;
    end;

    [Test]
    procedure Scenario_297_AC02_QuantityCostAndPrice_EqualSeparateCalls()
    var
        ProjectNo: Code[20];
        SeparateProjectNo: Code[20];
        CustomerNo: Code[20];
        ResourceNo: Code[20];
        SeparateResourceNo: Code[20];
    begin
        ProjectNo := NewProject('', CustomerNo, ResourceNo);
        SeparateProjectNo := NewProject('', CustomerNo, SeparateResourceNo);

        UpdateLine('PlanningLine', ProjectNo, 3, 9, -1);
        UpdateLine('PlanningLine', SeparateProjectNo, 3, -1, -1);
        UpdateLine('PlanningLine', SeparateProjectNo, -1, 9, -1);
        AssertSameAmounts(SeparateProjectNo, ProjectNo);

        UpdateLine('PlanningLine', ProjectNo, 4, 8, 19);
        UpdateLine('PlanningLine', SeparateProjectNo, 4, -1, -1);
        UpdateLine('PlanningLine', SeparateProjectNo, -1, 8, -1);
        UpdateLine('PlanningLine', SeparateProjectNo, -1, -1, 19);
        AssertSameAmounts(SeparateProjectNo, ProjectNo);
        AssertAmounts(ProjectNo, 10000, 19, 0, 0, 76);
    end;

    [Test]
    procedure Scenario_297_AC03_LineDiscount_IsKept()
    var
        ProjectNo: Code[20];
        CustomerNo: Code[20];
        ResourceNo: Code[20];
    begin
        ProjectNo := NewProject('', CustomerNo, ResourceNo);
        SetLineDiscount(ProjectNo, 10);

        UpdateLine('PlanningLine', ProjectNo, 4, -1, 20);

        AssertAmounts(ProjectNo, 10000, 20, 10, 8, 72);
    end;

    [Test]
    procedure Scenario_297_ForeignCurrency_QuantityAndPrice()
    var
        ProjectNo: Code[20];
        CustomerNo: Code[20];
        ResourceNo: Code[20];
    begin
        ProjectNo := NewProject(NewCurrency(), CustomerNo, ResourceNo);

        UpdateLine('PlanningLine', ProjectNo, 3, -1, 22);

        AssertAmounts(ProjectNo, 10000, 22, 0, 0, 66);
    end;

    [Test]
    procedure Scenario_297_RefusedValue_LeavesLineUnchanged()
    var
        Request: JsonObject;
        ProjectNo: Code[20];
        CustomerNo: Code[20];
        ResourceNo: Code[20];
        Before: Text;
    begin
        ProjectNo := NewProject('', CustomerNo, ResourceNo);
        Before := Snapshot(ProjectNo);
        Request := LineRequest(ProjectNo, 10000);
        Request.Add('quantity', 5);
        Request.Add('unitOfMeasureCode', 'XNOUNIT');
        Request.Add('unitPrice', 30);

        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Update", Request), 'Error');

        Assert.AreEqual(Before, Snapshot(ProjectNo), 'A refused value must roll back every saved field');
    end;

    [Test]
    procedure Scenario_297_Create_QuantityCostAndPrice_SameAmounts()
    var
        Request: JsonObject;
        ProjectNo: Code[20];
        CustomerNo: Code[20];
        ResourceNo: Code[20];
    begin
        ProjectNo := NewProject('', CustomerNo, ResourceNo);
        Request := LineRequest(ProjectNo, 30000);
        Request.Add('type', 'Resource');
        Request.Add('no', ResourceNo);
        Request.Add('lineType', 'Both Budget and Billable');
        Request.Add('planningDate', '2026-10-16');
        Request.Add('quantity', 3);
        Request.Add('unitCost', 9);
        Request.Add('unitPrice', 22);

        ExecuteWithoutUI("Message Type ori"::"Projects.PlanningLine.Create", Request);

        AssertAmounts(ProjectNo, 30000, 22, 0, 0, 66);
    end;

    local procedure NewProject(CurrencyCode: Code[10]; var CustomerNo: Code[20]; var ResourceNo: Code[20]) ProjectNo: Code[20]
    var
        Resource: Record Resource;
        Request: JsonObject;
        TaskRequest: JsonObject;
        TextRequest: JsonObject;
    begin
        Request := Library.NewProjectRequest();
        CustomerNo := CopyStr(Request.GetText('billToCustomerNo'), 1, MaxStrLen(CustomerNo));
        ProjectNo := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        ResourceNo := Library.SeedPlanningMaster(CustomerNo, 'Resource');
        Resource.Get(ResourceNo);
        Resource."Unit Price" := 25;
        Resource."Unit Cost" := 10;
        Resource.Modify();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        TaskRequest.Add('projectNo', ProjectNo);
        TaskRequest.Add('taskNo', 'X100');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Task.Create", TaskRequest), 'Success');
        AddResourceLine(ProjectNo, 10000, ResourceNo, 2);
        TextRequest := LineRequest(ProjectNo, 20000);
        TextRequest.Add('type', 'Text');
        TextRequest.Add('description', 'X text line');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", TextRequest), 'Success');
        // Set after the lines exist: the standard code then converts their amounts.
        if CurrencyCode <> '' then
            SetCurrency(ProjectNo, CurrencyCode);
    end;

    local procedure SetCurrency(ProjectNo: Code[20]; CurrencyCode: Code[10])
    var
        Request: JsonObject;
    begin
        Request.Add('projectNo', ProjectNo);
        Request.Add('currencyCode', CurrencyCode);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Update", Request), 'Success');
    end;

    local procedure LineRequest(ProjectNo: Code[20]; LineNo: Integer) Request: JsonObject
    begin
        Request.Add('projectNo', ProjectNo);
        Request.Add('taskNo', 'X100');
        Request.Add('lineNo', LineNo);
    end;

    local procedure AddResourceLine(ProjectNo: Code[20]; LineNo: Integer; ResourceNo: Code[20]; Quantity: Decimal)
    var
        Request: JsonObject;
    begin
        Request := LineRequest(ProjectNo, LineNo);
        Request.Add('type', 'Resource');
        Request.Add('no', ResourceNo);
        Request.Add('lineType', 'Both Budget and Billable');
        Request.Add('planningDate', '2026-10-16');
        Request.Add('quantity', Quantity);
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.PlanningLine.Create", Request), 'Success');
    end;

    local procedure UpdateLine(Kind: Text; ProjectNo: Code[20]; Quantity: Decimal; UnitCost: Decimal; UnitPrice: Decimal)
    var
        Line: JsonObject;
        Task: JsonObject;
        Request: JsonObject;
        Lines: JsonArray;
        Tasks: JsonArray;
    begin
        // A negative value means the field is not sent.
        Line := LineRequest(ProjectNo, 10000);
        if Quantity >= 0 then
            Line.Add('quantity', Quantity);
        if UnitCost >= 0 then
            Line.Add('unitCost', UnitCost);
        if UnitPrice >= 0 then
            Line.Add('unitPrice', UnitPrice);
        if Kind = 'PlanningLine' then begin
            ExecuteWithoutUI("Message Type ori"::"Projects.PlanningLine.Update", Line);
            exit;
        end;
        Line.Remove('projectNo');
        Line.Remove('taskNo');
        Line.Add('operation', 'Update');
        Lines.Add(Line);
        Task.Add('taskNo', 'X100');
        Task.Add('planningLines', Lines);
        Request.Add('projectNo', ProjectNo);
        if Kind = 'Task' then begin
            Request.Add('taskNo', 'X100');
            Request.Add('planningLines', Lines);
            ExecuteWithoutUI("Message Type ori"::"Projects.Task.Update", Request);
            exit;
        end;
        Task.Add('operation', 'Update');
        Tasks.Add(Task);
        Request.Add('tasks', Tasks);
        ExecuteWithoutUI("Message Type ori"::"Projects.Project.Update", Request);
    end;

    local procedure ChangeBillTo(ProjectNo: Code[20]; CustomerNo: Code[20])
    var
        Request: JsonObject;
    begin
        Request.Add('projectNo', ProjectNo);
        Request.Add('billToCustomerNo', CustomerNo);
        ExecuteWithoutUI("Message Type ori"::"Projects.Project.Update", Request);
    end;

    local procedure ExecuteWithoutUI(MessageType: Enum "Message Type ori"; Request: JsonObject)
    var
        Parameters: Record "Name/Value Buffer";
        RequestText: Text;
        SessionId: Integer;
        Waited: Integer;
    begin
        Request.WriteTo(RequestText);
        Assert.IsTrue(StrLen(RequestText) <= MaxStrLen(Parameters.Value), 'The request must fit the session parameter');
        Parameters.Name := CopyStr(Format(MessageType.AsInteger(), 0, 9), 1, MaxStrLen(Parameters.Name));
        Parameters.Value := CopyStr(RequestText, 1, MaxStrLen(Parameters.Value));
        Commit();
        Waited := 0;
        Assert.IsTrue(StartSession(SessionId, Codeunit::"Proj. Write Amount Run ori", CompanyName(), Parameters), 'The background session must start');
        while IsSessionActive(SessionId) and (Waited < 600) do begin
            Sleep(200);
            Waited += 1;
        end;
        Assert.IsFalse(IsSessionActive(SessionId), 'The background session must finish');
        SelectLatestVersion();
    end;

    local procedure ChangeBillToNatively(ProjectNo: Code[20]; CustomerNo: Code[20])
    var
        Project: Record Job;
    begin
        // The same validation as on the Project Card, answering Yes.
        Project.Get(ProjectNo);
        Project.SetHideValidationDialog(true);
        Project.Validate("Bill-to Customer No.", CustomerNo);
        Project.Modify(true);
    end;

    local procedure SetLineDiscount(ProjectNo: Code[20]; Percent: Decimal)
    var
        PlanningLine: Record "Job Planning Line";
    begin
        PlanningLine.Get(ProjectNo, 'X100', 10000);
        PlanningLine.Validate("Line Discount %", Percent);
        PlanningLine.Modify(true);
    end;

    local procedure AssertAmounts(ProjectNo: Code[20]; LineNo: Integer; UnitPrice: Decimal; DiscountPercent: Decimal; DiscountAmount: Decimal; LineAmount: Decimal)
    var
        PlanningLine: Record "Job Planning Line";
    begin
        PlanningLine.Get(ProjectNo, 'X100', LineNo);
        Assert.AreEqual(UnitPrice, PlanningLine."Unit Price", 'Unit Price');
        Assert.AreEqual(DiscountPercent, PlanningLine."Line Discount %", 'Line Discount %');
        Assert.AreEqual(DiscountAmount, PlanningLine."Line Discount Amount", 'Line Discount Amount');
        Assert.AreEqual(LineAmount, PlanningLine."Line Amount", 'Line Amount');
    end;

    local procedure AssertSameAmounts(ExpectedProjectNo: Code[20]; ActualProjectNo: Code[20])
    begin
        Assert.AreEqual(Snapshot(ExpectedProjectNo), Snapshot(ActualProjectNo), 'Amounts must equal');
    end;

    local procedure Snapshot(ProjectNo: Code[20]) Result: Text
    var
        PlanningLine: Record "Job Planning Line";
    begin
        PlanningLine.Get(ProjectNo, 'X100', 10000);
        Result := StrSubstNo('%1|%2|%3|%4|%5|%6|%7', PlanningLine.Quantity, PlanningLine."Unit Cost", PlanningLine."Unit Price",
            PlanningLine."Total Price", PlanningLine."Line Discount %", PlanningLine."Line Discount Amount", PlanningLine."Line Amount");
        Result += StrSubstNo('|%1|%2|%3', PlanningLine."Line Amount (LCY)", PlanningLine."Total Price (LCY)", PlanningLine."Currency Code");
    end;

    local procedure NewCustomer(CurrencyCode: Code[10]): Code[20]
    var
        Customer: Record Customer;
    begin
        Customer.Get(Library.NewProjectRequest().GetText('billToCustomerNo'));
        Customer."Currency Code" := CurrencyCode;
        Customer.Modify();
        exit(Customer."No.");
    end;

    local procedure NewCurrency(): Code[10]
    var
        Currency: Record Currency;
        ExchangeRate: Record "Currency Exchange Rate";
    begin
        Currency.Init();
        Currency.Code := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Currency.Code));
        Currency."Amount Rounding Precision" := 0.01;
        Currency."Unit-Amount Rounding Precision" := 0.00001;
        Currency.Insert();
        ExchangeRate.Init();
        ExchangeRate."Currency Code" := Currency.Code;
        ExchangeRate."Starting Date" := DMY2Date(1, 1, 2000);
        ExchangeRate."Exchange Rate Amount" := 1;
        ExchangeRate."Adjustment Exch. Rate Amount" := 1;
        ExchangeRate."Relational Exch. Rate Amount" := 2;
        ExchangeRate."Relational Adjmt Exch Rate Amt" := 2;
        ExchangeRate.Insert();
        exit(Currency.Code);
    end;

    local procedure AddDiscount(var PriceListLine: Record "Price List Line"; SourceType: Enum "Price Source Type"; SourceNo: Code[20]; ResourceNo: Code[20]; Percent: Decimal)
    begin
        PriceListLine.Init();
        PriceListLine."Price List Code" := CopyStr(ResourceNo, 1, MaxStrLen(PriceListLine."Price List Code"));
        PriceListLine."Line No." := 10000;
        PriceListLine.Validate("Source Type", SourceType);
        PriceListLine.Validate("Source No.", SourceNo);
        PriceListLine.Validate("Asset Type", "Price Asset Type"::Resource);
        PriceListLine.Validate("Asset No.", ResourceNo);
        PriceListLine."Price Type" := PriceListLine."Price Type"::Sale;
        PriceListLine."Amount Type" := PriceListLine."Amount Type"::Discount;
        PriceListLine."Line Discount %" := Percent;
        PriceListLine.Status := PriceListLine.Status::Active;
        PriceListLine.Insert();
    end;
}
