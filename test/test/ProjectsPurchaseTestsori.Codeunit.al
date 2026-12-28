namespace Origo.Bifrost.Projects.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.Vendor;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>Exercises native purchase project-field validation and refusal paths on fresh unposted documents.</summary>
codeunit 97124 "Projects Purchase Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";
        DocumentEnTok: Label 'Send documentNo with the number of an existing unposted purchase document of the type in documentType.', Locked = true;
        DocumentIsTok: Label 'Sendu documentNo með númeri óbókaðs innkaupaskjals sem er til og er af tegundinni í documentType.', Locked = true;
        PlanNoEnTok: Label 'Send planningLineNo with a planning line that has the same No. as the purchase line (%1).', Locked = true, Comment = '%1 = No. of the purchase line';
        PlanNoIsTok: Label 'Sendu planningLineNo með áætlunarlínu sem er með sama númer og innkaupalínan (%1).', Locked = true, Comment = '%1 = No. of the purchase line';
        PlanTypeEnTok: Label 'Send planningLineNo with a planning line of the same type as the purchase line (%1).', Locked = true, Comment = '%1 = type of the purchase line';
        PlanTypeIsTok: Label 'Sendu planningLineNo með áætlunarlínu af sömu tegund og innkaupalínan (%1).', Locked = true, Comment = '%1 = type of the purchase line';
        TaskTypeEnTok: Label 'Send taskNo with the number of a posting task. This task is a heading or a total.', Locked = true;
        TaskTypeIsTok: Label 'Sendu taskNo með númeri bókunarverkhluta. Þessi verkhluti er fyrirsögn eða samtala.', Locked = true;

    /// <summary>The MCP fixture creates compatible owned posting setup before creating its inventory purchase.</summary>
    [Test]
    procedure Scenario_AC01_SelfSeededInventoryPurchaseHasValidPostingSetup()
    var
        PurchaseLine: Record "Purchase Line";
        ItemLedger: Record "Item Ledger Entry";
        Fixture: Codeunit "Proj. Purchase MCP Fixture ori";
        Manifest: JsonObject;
        PurchaseSystemId: Guid;
    begin
        // [SCENARIO] A fresh localized company can seed an unposted purchase and its own tracked stock.
        // [GIVEN] No pre-existing purchase or inventory fixture is supplied.
        // [WHEN] The MCP fixture creates all required master data and posting setup.
        Manifest := Fixture.Seed();
        // [THEN] The purchase is unposted and exactly ten owned tracked units exist.
        Evaluate(PurchaseSystemId, Manifest.GetText('purchaseSystemId'));
        PurchaseLine.GetBySystemId(PurchaseSystemId);
        Assert.AreEqual(Manifest.GetText('itemNo'), PurchaseLine."No.", 'Owned inventory purchase item');
        Assert.AreEqual(0, PurchaseLine."Quantity Received", 'The fixture does not receive the purchase');
        Assert.AreEqual(0, PurchaseLine."Quantity Invoiced", 'The fixture does not invoice the purchase');
        ItemLedger.SetRange("Item No.", Manifest.GetText('itemNo'));
        ItemLedger.SetRange("Lot No.", Manifest.GetText('lotNo'));
        ItemLedger.CalcSums(Quantity);
        Assert.AreEqual(10, ItemLedger.Quantity, 'Native posting created the owned tracked stock');
    end;

    /// <summary>Happy Path: Links Through Native Validation.</summary>
    [Test]
    procedure HappyPath_LinksThroughNativeValidation()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request := NewRequest(PurchaseLine);
        Response := Execute(Request);
        Library.AssertStatus(Response, 'Success');
        Assert.IsTrue(Response.GetBoolean('changed'), 'Initial native link changed');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual(Request.GetText('projectNo'), PurchaseLine."Job No.", 'Project native field validated');
        Assert.AreEqual(Request.GetText('taskNo'), PurchaseLine."Job Task No.", 'Task native field validated');
        Assert.AreEqual(0, PurchaseLine."Quantity Received", 'No receipt posted');
        Assert.AreEqual(0, PurchaseLine."Quantity Invoiced", 'No invoice posted');
    end;

    /// <summary>G5: lineType also accepts the enum names, case-insensitively.</summary>
    [Test]
    procedure LineType_AcceptsEnumNamesAndShortForms()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request := NewRequest(PurchaseLine);
        Request.Add('lineType', 'Both Budget and Billable');
        Response := Execute(Request);
        Library.AssertStatus(Response, 'Success');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual(PurchaseLine."Job Line Type"::"Both Budget and Billable", PurchaseLine."Job Line Type", 'Enum name accepted');
        Request.Replace('lineType', 'BILLABLE');
        Library.AssertStatus(Execute(Request), 'Success');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual(PurchaseLine."Job Line Type"::Billable, PurchaseLine."Job Line Type", 'Upper-case enum name accepted');
        Request.Replace('lineType', 'budget');
        Library.AssertStatus(Execute(Request), 'Success');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual(PurchaseLine."Job Line Type"::Budget, PurchaseLine."Job Line Type", 'Short form kept');
        Request.Replace('lineType', 'nonsense');
        Response := Execute(Request);
        Assert.AreEqual('lineType', Response.GetText('parameter'), 'Invalid value still refused');
    end;

    /// <summary>Edge: Repeat Link Is Unchanged.</summary>
    [Test]
    procedure Edge_RepeatLinkIsUnchanged()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request := NewRequest(PurchaseLine);
        Response := Execute(Request);
        Library.AssertStatus(Response, 'Success');
        Response := Execute(Request);
        Library.AssertStatus(Response, 'Success');
        Assert.IsFalse(Response.GetBoolean('changed'), 'Repeated link is idempotent');
    end;

    /// <summary>Blocked Project: Refuses Without Linking.</summary>
    [Test]
    procedure BlockedProject_RefusesWithoutLinking()
    var
        PurchaseLine: Record "Purchase Line";
        Project: Record Job;
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request := NewRequest(PurchaseLine);
        Project.Get(Request.GetText('projectNo'));
        Project.Blocked := Project.Blocked::All;
        Project.Modify(true);
        Response := Execute(Request);
        Assert.AreEqual('PreconditionFailed', Response.GetText('code'), 'Blocked project');
        Assert.AreEqual(Library.LocalizedText('Unblock the project: call Projects.Project.SetStatus with blocked None.', 'Opnaðu verkefnið: kallaðu á Projects.Project.SetStatus með blocked None.'), Response.GetText('nextStep'), 'Actionable blocked next step');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual('', PurchaseLine."Job No.", 'Refusal writes nothing');
    end;

    /// <summary>Received Line: Refuses Without Linking.</summary>
    [Test]
    procedure ReceivedLine_RefusesWithoutLinking()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request := NewRequest(PurchaseLine);
        PurchaseLine."Quantity Received" := 1;
        PurchaseLine.Modify(false);
        Response := Execute(Request);
        Assert.AreEqual('PreconditionFailed', Response.GetText('code'), 'Received line');
        Assert.AreEqual(Library.LocalizedText('Link before receiving; correct posted lines with a credit memo.', 'Tengdu fyrir móttöku; leiðréttu bókaðar línur með kreditreikningi.'), Response.GetText('nextStep'), 'Actionable posted-line next step');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual('', PurchaseLine."Job No.", 'Refusal preserves native line');
    end;

    /// <summary>Conflicting System Id And Document Key: Refuses.</summary>
    [Test]
    procedure ConflictingSystemIdAndDocumentKey_Refuses()
    var
        PurchaseLine: Record "Purchase Line";
        OtherLine: Record "Purchase Line";
        Request: JsonObject;
        OtherRequest: JsonObject;
        Response: JsonObject;
    begin
        Request := NewRequest(PurchaseLine);
        OtherRequest := NewRequest(OtherLine);
        Request.Add('documentType', 'Order');
        Request.Add('documentNo', OtherLine."Document No.");
        Request.Add('lineNo', OtherLine."Line No.");
        Response := Execute(Request);
        Assert.AreEqual('ConflictingIdentifiers', Response.GetText('code'), 'Different purchase lines');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        OtherLine.GetBySystemId(OtherLine.SystemId);
        Assert.AreEqual('', PurchaseLine."Job No.", 'First line unchanged');
        Assert.AreEqual('', OtherLine."Job No.", 'Second line unchanged');
    end;

    /// <summary>Common Refusals: Validate Before Writing.</summary>
    [Test]
    procedure CommonRefusals_ValidateBeforeWriting()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Library.Initialize();
        Response := Execute(Request);
        Assert.AreEqual('MissingParameter', Response.GetText('code'), 'Required project/task');
        Request := NewRequest(PurchaseLine);
        Request.Add('unknown', true);
        Response := Execute(Request);
        Assert.AreEqual('UnknownParameter', Response.GetText('code'), 'Unknown key');
        Request.Remove('unknown');
        Request.Replace('systemId', 'invalid-guid');
        Response := Execute(Request);
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Malformed SystemId');
        Request.Replace('systemId', Format(CreateGuid(), 0, 4));
        Response := Execute(Request);
        Assert.AreEqual('RecordNotFound', Response.GetText('code'), 'Missing line');
    end;

    /// <summary>An unknown document is refused on documentNo, also when the number exists for another document type.</summary>
    [Test]
    procedure Scenario_301_AC01_UnknownDocument_NamesDocumentNo()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
    begin
        // [SCENARIO #301] An unknown document is refused on documentNo, also when the number exists for another document type.
        // [GIVEN] A purchase order line selected by its document key.
        Request := NewKeyRequest(PurchaseLine);
        // [WHEN] The type has no document with that number, [THEN] documentNo is named.
        Request.Replace('documentType', 'Invoice');
        AssertRefused(Request, PurchaseLine, 'RecordNotFound', 'documentNo', DocumentEnTok, DocumentIsTok);
        // [WHEN] The number does not exist at all, [THEN] documentNo is named.
        Request.Replace('documentType', 'Order');
        Request.Replace('documentNo', 'X301NONE');
        AssertRefused(Request, PurchaseLine, 'RecordNotFound', 'documentNo', DocumentEnTok, DocumentIsTok);
    end;

    /// <summary>The right document with a wrong line is refused on lineNo.</summary>
    [Test]
    procedure Scenario_301_AC01_UnknownLine_NamesLineNo()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
    begin
        // [SCENARIO #301] The right document with a wrong line is refused on lineNo.
        Request := NewKeyRequest(PurchaseLine);
        Request.Replace('lineNo', PurchaseLine."Line No." + 1);
        AssertRefused(Request, PurchaseLine, 'RecordNotFound', 'lineNo', 'Send lineNo with the number of an existing line in this purchase document.', 'Sendu lineNo með númeri línu sem er til í þessu innkaupaskjali.');
    end;

    /// <summary>An unknown systemId is refused with its own next step.</summary>
    [Test]
    procedure Scenario_301_AC01_UnknownSystemId_NamesSystemId()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
    begin
        // [SCENARIO #301] An unknown systemId is refused with its own next step.
        Request := NewRequest(PurchaseLine);
        Request.Replace('systemId', Format(CreateGuid(), 0, 4));
        AssertRefused(Request, PurchaseLine, 'RecordNotFound', 'systemId', 'Send systemId with the ID of an existing purchase line, or send documentType, documentNo and lineNo instead.', 'Sendu systemId með auðkenni innkaupalínu sem er til, eða sendu documentType, documentNo og lineNo í staðinn.');
    end;

    /// <summary>An unknown project is refused on projectNo and an unknown task on taskNo.</summary>
    [Test]
    procedure Scenario_301_AC01_UnknownProjectOrTask_NamesTheWrongOne()
    var
        PurchaseLine: Record "Purchase Line";
        OtherLine: Record "Purchase Line";
        OtherRequest: JsonObject;
        TaskNo: Text;
        Request: JsonObject;
    begin
        // [SCENARIO #301] An unknown project is refused on projectNo and an unknown task on taskNo.
        Request := NewRequest(PurchaseLine);
        TaskNo := Request.GetText('taskNo');
        Request.Replace('taskNo', 'X301NONE');
        AssertRefused(Request, PurchaseLine, 'RecordNotFound', 'taskNo', 'Send taskNo with the number of an existing posting task in this project.', 'Sendu taskNo með númeri bókunarverkhluta sem er til í þessu verkefni.');
        // [WHEN] The project is unknown, with or without a known task number, [THEN] projectNo is named.
        Request.Replace('projectNo', 'X301NONE');
        AssertRefused(Request, PurchaseLine, 'RecordNotFound', 'projectNo', 'Send projectNo with the number of an existing project.', 'Sendu projectNo með númeri verkefnis sem er til.');
        Request.Replace('taskNo', TaskNo);
        AssertRefused(Request, PurchaseLine, 'RecordNotFound', 'projectNo', 'Send projectNo with the number of an existing project.', 'Sendu projectNo með númeri verkefnis sem er til.');
        // [THEN] The refusals did not depend on a broken fixture: the other line links.
        OtherRequest := NewRequest(OtherLine);
        Library.AssertStatus(Library.SendPublic("Message Type ori"::"Projects.PurchaseLine.Link", OtherRequest), 'Success');
    end;

    /// <summary>A total task and a heading task are refused on taskNo with a next step about posting tasks.</summary>
    [Test]
    procedure Scenario_301_AC01_TotalTask_AsksForPostingTask()
    var
        PurchaseLine: Record "Purchase Line";
        Task: Record "Job Task";
        Request: JsonObject;
    begin
        // [SCENARIO #301] A total task and a heading task are refused on taskNo with a next step about posting tasks.
        Request := NewRequest(PurchaseLine);
        Task.Get(Request.GetText('projectNo'), Request.GetText('taskNo'));
        Task."Job Task Type" := Task."Job Task Type"::Total;
        Task.Modify(false);
        AssertRefused(Request, PurchaseLine, 'PreconditionFailed', 'taskNo', TaskTypeEnTok, TaskTypeIsTok);
        Task."Job Task Type" := Task."Job Task Type"::Heading;
        Task.Modify(false);
        AssertRefused(Request, PurchaseLine, 'PreconditionFailed', 'taskNo', TaskTypeEnTok, TaskTypeIsTok);
    end;

    /// <summary>A planning line that the task does not have is refused on planningLineNo.</summary>
    [Test]
    procedure Scenario_301_AC01_UnknownPlanningLine_NamesPlanningLineNo()
    var
        PurchaseLine: Record "Purchase Line";
        Planning: Record "Job Planning Line";
        Request: JsonObject;
    begin
        // [SCENARIO #301] A planning line that the task does not have is refused on planningLineNo.
        Request := NewPlanningRequest(PurchaseLine, Planning);
        Request.Replace('planningLineNo', Planning."Line No." + 1);
        AssertRefused(Request, PurchaseLine, 'RecordNotFound', 'planningLineNo', 'Send planningLineNo with the number of an existing planning line of this task, or 0 to clear the link.', 'Sendu planningLineNo með númeri áætlunarlínu sem er til í þessum verkhluta, eða 0 til að hreinsa tenginguna.');
    end;

    /// <summary>A planning line of another type than the purchase line is refused, for an item line and for a G/L account line.</summary>
    [Test]
    procedure Scenario_301_AC01_PlanningLineOfAnotherType_Refused()
    var
        PurchaseLine: Record "Purchase Line";
        Planning: Record "Job Planning Line";
        Request: JsonObject;
    begin
        // [SCENARIO #301] A planning line of another type than the purchase line is refused, for an item line and for a G/L account line.
        // [GIVEN] An item purchase line and a G/L account planning line with the same No.
        Request := NewPlanningRequest(PurchaseLine, Planning);
        Planning.Type := Planning.Type::"G/L Account";
        Planning.Modify(false);
        AssertTypeRefused(Request, PurchaseLine);
        // [GIVEN] The reverse: a G/L account purchase line and an item planning line.
        PurchaseLine.Type := PurchaseLine.Type::"G/L Account";
        PurchaseLine.Modify(false);
        Planning.Type := Planning.Type::Item;
        Planning.Modify(false);
        AssertTypeRefused(Request, PurchaseLine);
    end;

    /// <summary>A planning line with another item is refused with the No. of the purchase line.</summary>
    [Test]
    procedure Scenario_301_AC01_PlanningLineWithAnotherItem_Refused()
    var
        PurchaseLine: Record "Purchase Line";
        Planning: Record "Job Planning Line";
        Item: Record Item;
        InventoryLibrary: Codeunit "Library - Inventory";
        Request: JsonObject;
    begin
        // [SCENARIO #301] A planning line with another item is refused with the No. of the purchase line.
        Request := NewPlanningRequest(PurchaseLine, Planning);
        InventoryLibrary.CreateItem(Item);
        Planning."No." := Item."No.";
        Planning.Modify(false);
        AssertRefused(Request, PurchaseLine, 'InvalidParameter', 'planningLineNo', StrSubstNo(PlanNoEnTok, PurchaseLine."No."), StrSubstNo(PlanNoIsTok, PurchaseLine."No."));
    end;

    /// <summary>A planning line without Usage Link is refused with a next step about Usage Link.</summary>
    [Test]
    procedure Scenario_301_AC01_PlanningLineWithoutUsageLink_Refused()
    var
        PurchaseLine: Record "Purchase Line";
        Planning: Record "Job Planning Line";
        Request: JsonObject;
    begin
        // [SCENARIO #301] A planning line without Usage Link is refused with a next step about Usage Link.
        Request := NewPlanningRequest(PurchaseLine, Planning);
        Planning."Usage Link" := false;
        Planning.Modify(false);
        AssertRefused(Request, PurchaseLine, 'InvalidParameter', 'planningLineNo', 'Send planningLineNo with a planning line where Usage Link is turned on.', 'Sendu planningLineNo með áætlunarlínu þar sem kveikt er á reitnum Notkunartengill.');
    end;

    /// <summary>A planning line that the system created is refused with its own next step.</summary>
    [Test]
    procedure Scenario_301_AC01_SystemCreatedPlanningLine_Refused()
    var
        PurchaseLine: Record "Purchase Line";
        Planning: Record "Job Planning Line";
        Request: JsonObject;
    begin
        // [SCENARIO #301] A planning line that the system created is refused with its own next step.
        Request := NewPlanningRequest(PurchaseLine, Planning);
        Planning."System-Created Entry" := true;
        Planning.Modify(false);
        AssertRefused(Request, PurchaseLine, 'InvalidParameter', 'planningLineNo', 'Send planningLineNo with a planning line that the system did not create.', 'Sendu planningLineNo með áætlunarlínu sem kerfið stofnaði ekki.');
    end;

    /// <summary>A planning line that fits is linked, a repeat changes nothing and zero clears the link.</summary>
    [Test]
    procedure Scenario_301_FittingPlanningLine_LinksRepeatsAndClears()
    var
        PurchaseLine: Record "Purchase Line";
        Planning: Record "Job Planning Line";
        Response: JsonObject;
        Request: JsonObject;
    begin
        // [SCENARIO #301] A planning line that fits is linked, a repeat changes nothing and zero clears the link.
        Request := NewPlanningRequest(PurchaseLine, Planning);
        Response := Library.SendPublic("Message Type ori"::"Projects.PurchaseLine.Link", Request);
        Library.AssertStatus(Response, 'Success');
        Assert.IsTrue(Response.GetBoolean('changed'), 'First link');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual(Planning."Line No.", PurchaseLine."Job Planning Line No.", 'Planning line linked');
        // [WHEN] The linked planning line loses Usage Link and the same request is repeated, [THEN] nothing is written or refused.
        Planning.Get(Planning."Job No.", Planning."Job Task No.", Planning."Line No.");
        Planning."Usage Link" := false;
        Planning.Modify(false);
        Response := Library.SendPublic("Message Type ori"::"Projects.PurchaseLine.Link", Request);
        Library.AssertStatus(Response, 'Success');
        Assert.IsFalse(Response.GetBoolean('changed'), 'Repeat of an existing link');
        Request.Replace('planningLineNo', 0);
        Library.AssertStatus(Library.SendPublic("Message Type ori"::"Projects.PurchaseLine.Link", Request), 'Success');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual(0, PurchaseLine."Job Planning Line No.", 'Zero clears the link');
        Assert.AreEqual(Request.GetText('taskNo'), PurchaseLine."Job Task No.", 'The task link stays');
    end;

    /// <summary>The two line type refusals keep code and parameter and each has its own next step.</summary>
    [Test]
    procedure Scenario_301_LineTypeAgainstPlanningLine_OwnTexts()
    var
        PurchaseLine: Record "Purchase Line";
        Planning: Record "Job Planning Line";
        Request: JsonObject;
    begin
        // [SCENARIO #301] The two line type refusals keep code and parameter and each has its own next step.
        // [WHEN] lineType differs from the line type of the planning line in the same call.
        Request := NewPlanningRequest(PurchaseLine, Planning);
        Request.Add('lineType', 'billable');
        AssertRefused(Request, PurchaseLine, 'ConflictingIdentifiers', 'lineType', 'Send lineType with the line type of the planning line (budget), or omit lineType.', 'Sendu lineType með línutegund áætlunarlínunnar (budget) eða slepptu lineType.');
        // [WHEN] The planning line is linked and a later call changes only lineType.
        Request.Replace('lineType', 'budget');
        Library.AssertStatus(Library.SendPublic("Message Type ori"::"Projects.PurchaseLine.Link", Request), 'Success');
        Request.Remove('planningLineNo');
        Request.Replace('lineType', 'billable');
        AssertRefused(Request, PurchaseLine, 'PreconditionFailed', 'planningLineNo', 'This purchase line is linked to a planning line of another line type. Send planningLineNo as well: a planning line of the type in lineType, or 0 to clear the link.', 'Þessi innkaupalína er tengd áætlunarlínu af annarri línutegund. Sendu líka planningLineNo: áætlunarlínu af tegundinni í lineType, eða 0 til að hreinsa tenginguna.');
    end;

    /// <summary>A project that is not open and a blocked project keep code and parameter and each has its own next step.</summary>
    [Test]
    procedure Scenario_301_StatusAndBlocked_OwnTexts()
    var
        PurchaseLine: Record "Purchase Line";
        Project: Record Job;
        Request: JsonObject;
    begin
        // [SCENARIO #301] A project that is not open and a blocked project keep code and parameter and each has its own next step.
        Request := NewRequest(PurchaseLine);
        Project.Get(Request.GetText('projectNo'));
        Project.Status := Project.Status::Planning;
        Project.Modify(false);
        AssertRefused(Request, PurchaseLine, 'PreconditionFailed', 'projectNo', 'Change the status with Projects.Project.SetStatus.', 'Breyttu stöðunni með Projects.Project.SetStatus.');
        Project.Status := Project.Status::Open;
        Project.Blocked := Project.Blocked::Posting;
        Project.Modify(false);
        AssertRefused(Request, PurchaseLine, 'PreconditionFailed', 'projectNo', 'Unblock the project: call Projects.Project.SetStatus with blocked None.', 'Opnaðu verkefnið: kallaðu á Projects.Project.SetStatus með blocked None.');
    end;

    /// <summary>Part of the document key is refused as missing, also when systemId identifies the line.</summary>
    [Test]
    procedure Scenario_301_AC02_PartOfDocumentKey_IsMissingParameter()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
    begin
        // [SCENARIO #301] The help says that all three keys are required when any one of them is sent.
        Request := NewRequest(PurchaseLine);
        Request.Add('documentNo', PurchaseLine."Document No.");
        AssertRefused(Request, PurchaseLine, 'MissingParameter', 'documentType', 'Pass systemId or documentType, documentNo and lineNo.', 'Sendu systemId eða documentType, documentNo og lineNo.');
        Request.Add('documentType', 'Order');
        AssertRefused(Request, PurchaseLine, 'MissingParameter', 'lineNo', 'Pass systemId or documentType, documentNo and lineNo.', 'Sendu systemId eða documentType, documentNo og lineNo.');
    end;

    /// <summary>The errors help lists each code once and names every parameter that the code can return.</summary>
    [Test]
    procedure Scenario_301_AC02_ErrorsHelp_SaysWhenEachCodeOccurs()
    begin
        // [SCENARIO #301] The errors chapter gives each code its own condition.
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.PurchaseLine.Link");
        AssertHelpNames("Bifrost Error Code ori"::RecordNotFound, 'systemId,documentNo,lineNo,projectNo,taskNo,planningLineNo');
        AssertHelpNames("Bifrost Error Code ori"::PreconditionFailed, 'projectNo,taskNo,lineNo,planningLineNo,domain');
        AssertHelpNames("Bifrost Error Code ori"::InvalidParameter, 'documentType,lineType,lineNo,planningLineNo');
        AssertHelpNames("Bifrost Error Code ori"::ConflictingIdentifiers, 'systemId,lineType');
        AssertHelpNames("Bifrost Error Code ori"::MissingParameter, 'projectNo,taskNo,documentType,documentNo,lineNo');
        AssertHelpNames("Bifrost Error Code ori"::InvalidParameterFormat, 'lineNo,planningLineNo');
        Assert.IsTrue(Library.HelpListsCode("Message Type ori"::"Projects.PurchaseLine.Link", 'UnknownParameter'), 'UnknownParameter documented');
        Assert.IsTrue(Library.HelpListsCode("Message Type ori"::"Projects.PurchaseLine.Link", 'PermissionDenied'), 'PermissionDenied documented');
        Assert.IsTrue(Library.HelpListsCode("Message Type ori"::"Projects.PurchaseLine.Link", 'BusinessCentralError'), 'BusinessCentralError documented');
    end;

    local procedure AssertHelpNames(ErrorCode: Enum "Bifrost Error Code ori"; ParameterNames: Text)
    var
        Words: List of [Text];
        Conditions: List of [Text];
        Entry: JsonToken;
        ParameterName: Text;
        Condition: Text;
    begin
        Assert.AreEqual(1, Library.ErrorHelpWords(Library.ErrorHelp(1033, "Message Type ori"::"Projects.PurchaseLine.Link"), ErrorCode, Words), 'One entry: ' + Format(ErrorCode));
        foreach ParameterName in ParameterNames.Split(',') do
            Assert.IsTrue(Words.Contains(ParameterName), Format(ErrorCode) + ' names ' + ParameterName);
        foreach Entry in Library.ErrorHelp(1033, "Message Type ori"::"Projects.PurchaseLine.Link") do begin
            Condition := Entry.AsObject().GetText('when');
            Assert.IsFalse(Conditions.Contains(Condition), 'Each code has its own condition: ' + Condition);
            Conditions.Add(Condition);
        end;
    end;

    local procedure AssertTypeRefused(Request: JsonObject; PurchaseLine: Record "Purchase Line")
    var
        English: Text;
        Icelandic: Text;
        OldLanguage: Integer;
    begin
        // The type caption comes from Business Central, so read it in each language.
        OldLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        English := StrSubstNo(PlanTypeEnTok, PurchaseLine.Type);
        GlobalLanguage(1039);
        Icelandic := StrSubstNo(PlanTypeIsTok, PurchaseLine.Type);
        GlobalLanguage(OldLanguage);
        AssertRefused(Request, PurchaseLine, 'InvalidParameter', 'planningLineNo', English, Icelandic);
    end;

    /// <summary>Sends the request in 1033 and 1039 and requires the refusal, its next step and an unchanged purchase line.</summary>
    local procedure AssertRefused(Request: JsonObject; PurchaseLine: Record "Purchase Line"; ExpectedCode: Text; ExpectedParameter: Text; EnglishNextStep: Text; IcelandicNextStep: Text)
    var
        Response: JsonObject;
        LanguageId: Integer;
        Before: Text;
        ExpectedNextStep: Text;
        Context: Text;
    begin
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Before := Format(PurchaseLine);
        foreach LanguageId in Library.SupportedLanguages() do begin
            Response := Library.SendPublicInLanguage(LanguageId, "Message Type ori"::"Projects.PurchaseLine.Link", Request);
            Context := Format(LanguageId) + ' ' + Format(Response);
            Library.AssertStatus(Response, 'Error');
            Assert.AreEqual(ExpectedCode, Response.GetText('code'), 'Code: ' + Context);
            Assert.AreEqual(ExpectedParameter, Response.GetText('parameter'), 'Parameter: ' + Context);
            ExpectedNextStep := EnglishNextStep;
            if LanguageId = 1039 then
                ExpectedNextStep := IcelandicNextStep;
            Assert.AreEqual(ExpectedNextStep, Response.GetText('nextStep'), 'Next step: ' + Context);
            PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
            Assert.AreEqual(Before, Format(PurchaseLine), 'The refusal changes nothing: ' + Context);
        end;
    end;

    /// <summary>Selects the purchase line by its document key instead of systemId.</summary>
    local procedure NewKeyRequest(var PurchaseLine: Record "Purchase Line") Request: JsonObject
    begin
        Request := NewRequest(PurchaseLine);
        Request.Remove('systemId');
        Request.Add('documentType', 'Order');
        Request.Add('documentNo', PurchaseLine."Document No.");
        Request.Add('lineNo', PurchaseLine."Line No.");
    end;

    /// <summary>Adds a budget planning line that fits the purchase line: same item, Usage Link on and not created by the system.</summary>
    local procedure NewPlanningRequest(var PurchaseLine: Record "Purchase Line"; var Planning: Record "Job Planning Line") Request: JsonObject
    var
        Task: Record "Job Task";
        JobLibrary: Codeunit "Library - Job";
    begin
        Request := NewRequest(PurchaseLine);
        Task.Get(Request.GetText('projectNo'), Request.GetText('taskNo'));
        JobLibrary.CreateJobPlanningLine(Planning."Line Type"::Budget, Planning.Type::Item, Task, Planning);
        Planning.Validate("No.", PurchaseLine."No.");
        Planning.Validate(Quantity, 5);
        Planning.Validate("Usage Link", true);
        Planning.Modify(true);
        Request.Add('planningLineNo', Planning."Line No.");
    end;

    /// <summary>Dedicated Fields: Block Generic Writes And Advertise Hint.</summary>
    [Test]
    procedure DedicatedFields_BlockGenericWritesAndAdvertiseHint()
    var
        PurchaseLine: Record "Purchase Line";
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        RequestText: Text;
        ResponseText: Text;
        ResponseContentType: Text[100];
        Request: JsonObject;
        Fixture: JsonObject;
        Row: JsonObject;
        Fields: JsonObject;
        Data: JsonArray;
        Response: JsonObject;
        FieldNames: List of [Text];
        FieldName: Text;
    begin
        Fixture := NewRequest(PurchaseLine);
        FieldNames.Add('Job No.');
        FieldNames.Add('Job Task No.');
        FieldNames.Add('Job Line Type');
        FieldNames.Add('Job Planning Line No.');
        foreach FieldName in FieldNames do begin
            Clear(RequestContent);
            Clear(ResponseContent);
            Clear(Request);
            Clear(Row);
            Clear(Fields);
            Clear(Data);
            Fields.Add(FieldName, Fixture.GetText('projectNo'));
            Row.Add('id', Format(PurchaseLine.SystemId, 0, 4));
            Row.Add('fields', Fields);
            Data.Add(Row);
            Request.Add('data', Data);
            Request.WriteTo(RequestText);
            RequestContent.AddText(RequestText);
            // The supported dispatcher performs the real company/licensing checks and keeps rollback enabled.
            Dispatcher.Execute("Message Type ori"::"Data.Records.Set", "Message Version ori"::"1.0", '39', '', 'application/json', RequestContent, ResponseContent, ResponseContentType);
            ResponseContent.GetSubText(ResponseText, 1);
            Response.ReadFrom(ResponseText);
            Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'Dedicated project-link field refused: ' + FieldName);
            Assert.IsTrue(Response.GetText('nextStep').Contains('Projects.PurchaseLine.Link'), 'Dedicated message hint');
        end;
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual('', PurchaseLine."Job No.", 'Generic writes changed no project link');
    end;

    /// <summary>Public Foundation hint events route all four dedicated project-link fields.</summary>
    [Test]
    procedure DedicatedHints_AllFieldsRegistered()
    var
        PurchaseLine: Record "Purchase Line";
        TempArgument: Record "Message Argument ori" temporary;
        FieldNos: List of [Integer];
        FieldNo: Integer;
        Hint: Text;
    begin
        FieldNos.Add(PurchaseLine.FieldNo("Job No."));
        FieldNos.Add(PurchaseLine.FieldNo("Job Task No."));
        FieldNos.Add(PurchaseLine.FieldNo("Job Line Type"));
        FieldNos.Add(PurchaseLine.FieldNo("Job Planning Line No."));
        foreach FieldNo in FieldNos do begin
            Hint := TempArgument.GetDedicatedMessageTypeHintForField(Database::"Purchase Line", FieldNo);
            Assert.IsTrue(Hint.Contains('Projects.PurchaseLine.Link'), 'Real Foundation hint publisher is wired');
            Assert.IsTrue(Hint.Contains('Projects.ItemUsage.Post'), 'Both dedicated type hints');
        end;
    end;

    local procedure Execute(Request: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Purchase: Codeunit "Projects Purchase ori";
    begin
        TempArgument.ID := CreateGuid();
        TempArgument."Omit Commit" := true;
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Purchase.Execute(TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure NewRequest(var PurchaseLine: Record "Purchase Line") Request: JsonObject
    var
        Header: Record "Purchase Header";
        Vendor: Record Vendor;
        Item: Record Item;
        Project: Record Job;
        Task: Record "Job Task";
        PurchaseLibrary: Codeunit "Library - Purchase";
        InventoryLibrary: Codeunit "Library - Inventory";
        JobLibrary: Codeunit "Library - Job";
    begin
        Library.Initialize();
        PurchaseLibrary.CreateVendor(Vendor);
        InventoryLibrary.CreateItem(Item);
        PurchaseLibrary.CreatePurchaseDocumentWithItem(Header, PurchaseLine, Header."Document Type"::Order, Vendor."No.", Item."No.", 1, '', WorkDate());
        JobLibrary.CreateJob(Project);
        Project.Validate(Status, Project.Status::Open);
        Project.Modify(true);
        JobLibrary.CreateJobTask(Project, Task);
        Request.Add('systemId', Format(PurchaseLine.SystemId, 0, 4));
        Request.Add('projectNo', Project."No.");
        Request.Add('taskNo', Task."Job Task No.");
    end;
}
