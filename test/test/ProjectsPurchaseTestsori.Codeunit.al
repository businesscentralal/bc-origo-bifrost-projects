namespace Origo.Bifrost.Projects.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.Vendor;
using Microsoft.Utilities;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>Exercises native purchase project-field validation and refusal paths on fresh unposted documents, and the generic write guards of the app in Foundation setup mode (#326).</summary>
codeunit 97124 "Projects Purchase Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        AccessKeys: Dictionary of [Integer, Integer];
        SavedStartedAt: DateTime;
        SavedStartedBy: Guid;
        SavedUntil: DateTime;
        SavedActive: Boolean;
        IsSaved: Boolean;
        DocumentEnTok: Label 'Send documentNo with the number of an existing unposted purchase document of the type in documentType.', Locked = true;
        DocumentIsTok: Label 'Sendu documentNo með númeri óbókaðs innkaupaskjals sem er til og er af tegundinni í documentType.', Locked = true;
        PlanNoEnTok: Label 'Send planningLineNo with a planning line that has the same No. as the purchase line (%1).', Locked = true, Comment = '%1 = No. of the purchase line';
        PlanNoIsTok: Label 'Sendu planningLineNo með áætlunarlínu sem er með sama númer og innkaupalínan (%1).', Locked = true, Comment = '%1 = No. of the purchase line';
        PlanTypeEnTok: Label 'Send planningLineNo with a planning line of the same type as the purchase line (%1).', Locked = true, Comment = '%1 = type of the purchase line';
        PlanTypeIsTok: Label 'Sendu planningLineNo með áætlunarlínu af sömu tegund og innkaupalínan (%1).', Locked = true, Comment = '%1 = type of the purchase line';
        TaskTypeEnTok: Label 'Send taskNo with the number of a posting task. This task is a heading or a total.', Locked = true;
        TaskTypeIsTok: Label 'Sendu taskNo með númeri bókunarverkhluta. Þessi verkhluti er fyrirsögn eða samtala.', Locked = true;
        FollowUpHintTok: Label 'Projects.FollowUp.', Locked = true;
        PurchaseHintTok: Label 'Projects.PurchaseLine.Link', Locked = true;
        SourceTok: Label 'XSETUP326', Locked = true;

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

    /// <summary>AC1: every field of Projects Setup is written in setup mode, and the answer carries no hint.</summary>
    [Test]
    procedure Issue326_AC1_ProjectsSetup_AllFieldsWritten()
    var
        ProjectsSetup: Record "Projects Setup ori";
        SavedSetup: Record "Projects Setup ori";
        Resource: Record Resource;
        WorkType: Record "Work Type";
        Fields: JsonObject;
        Existed: Boolean;
    begin
        // [GIVEN] Setup mode with a source approved in the window, and saved setup values.
        RestoreSetupMode();
        Existed := SavedSetup.Get();
        WorkType.Code := CopyStr(NewCode(), 1, MaxStrLen(WorkType.Code));
        WorkType.Insert(false);
        Resource."No." := NewCode();
        Resource.Insert(false);
        ActivateSetupMode();
        // [WHEN] All fields are sent.
        Fields.Add('Enabled', true);
        Fields.Add('TravelWorkTypeCode', WorkType.Code);
        Fields.Add('MileageResourceNo_', Resource."No.");
        Fields.Add('RoundingMinutes', 17);
        Fields.Add('ClientTimeToleranceHours', 13);
        Fields.Add('AllowUnplannedTasks', not SavedSetup."Allow Unplanned Tasks");
        Fields.Add('ProjectOperations', not SavedSetup."Project Operations");
        Fields.Add('TimeSheets', not SavedSetup."Time Sheets");
        Fields.Add('TimeSheetUsage', not SavedSetup."Time Sheet Usage");
        Fields.Add('FieldServiceandVan', not SavedSetup."Field Service and Van");
        Fields.Add('FollowupRequests', not SavedSetup."Follow-up Requests");
        Fields.Add('ReportsandStatistics', not SavedSetup."Reports and Statistics");
        Fields.Add('FollowupTaskIncrement', 37);
        AssertWritten(Send(SetupRequest(Fields), 1033));
        // [THEN] All of them are stored.
        ProjectsSetup.Get();
        Assert.IsTrue(ProjectsSetup.Enabled, 'Enabled.');
        Assert.AreEqual(WorkType.Code, ProjectsSetup."Travel Work Type Code", 'Travel work type.');
        Assert.AreEqual(Resource."No.", ProjectsSetup."Mileage Resource No.", 'Mileage resource.');
        Assert.AreEqual(17, ProjectsSetup."Rounding Minutes", 'Rounding minutes.');
        Assert.AreEqual(13, ProjectsSetup."Client Time Tolerance Hours", 'Client time tolerance.');
        Assert.AreEqual(not SavedSetup."Allow Unplanned Tasks", ProjectsSetup."Allow Unplanned Tasks", 'Unplanned tasks.');
        Assert.AreEqual(not SavedSetup."Project Operations", ProjectsSetup."Project Operations", 'Project operations.');
        Assert.AreEqual(not SavedSetup."Time Sheets", ProjectsSetup."Time Sheets", 'Time sheets.');
        Assert.AreEqual(not SavedSetup."Time Sheet Usage", ProjectsSetup."Time Sheet Usage", 'Time sheet usage.');
        Assert.AreEqual(not SavedSetup."Field Service and Van", ProjectsSetup."Field Service and Van", 'Field service.');
        Assert.AreEqual(not SavedSetup."Follow-up Requests", ProjectsSetup."Follow-up Requests", 'Follow-up requests.');
        Assert.AreEqual(not SavedSetup."Reports and Statistics", ProjectsSetup."Reports and Statistics", 'Reports.');
        Assert.AreEqual(37, ProjectsSetup."Follow-up Task Increment", 'Task increment.');
        // Cleanup
        ProjectsSetup.Delete(false);
        if Existed then begin
            ProjectsSetup := SavedSetup;
            ProjectsSetup.Insert(false);
        end;
        WorkType.Delete(false);
        Resource.Delete(false);
        RestoreSetupMode();
    end;

    /// <summary>AC1: the four project link fields of an open purchase order line are written in setup mode.</summary>
    [Test]
    procedure Issue326_AC1_PurchaseLine_ProjectLinkWritten()
    var
        PlanningLine: Record "Job Planning Line";
        PurchaseLine: Record "Purchase Line";
        Fields: JsonObject;
    begin
        // [GIVEN] An open order line, a project task with a planning line for the same item, and setup mode.
        RestoreSetupMode();
        CreatePurchaseLine(PurchaseLine, PlanningLine);
        ActivateSetupMode();
        // [WHEN] The link is sent in the order of its dependencies.
        Fields.Add('JobNo_', PlanningLine."Job No.");
        Fields.Add('JobTaskNo_', PlanningLine."Job Task No.");
        Fields.Add('JobLineType', 'Budget');
        Fields.Add('JobPlanningLineNo_', PlanningLine."Line No.");
        AssertWritten(Send(IdRequest(Database::"Purchase Line", PurchaseLine.SystemId, Fields), 1039));
        // [THEN] All four fields are stored.
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual(PlanningLine."Job No.", PurchaseLine."Job No.", 'Project.');
        Assert.AreEqual(PlanningLine."Job Task No.", PurchaseLine."Job Task No.", 'Project task.');
        Assert.AreEqual(PurchaseLine."Job Line Type"::Budget, PurchaseLine."Job Line Type", 'Line type.');
        Assert.AreEqual(PlanningLine."Line No.", PurchaseLine."Job Planning Line No.", 'Planning line.');
        RestoreSetupMode();
    end;

    /// <summary>AC1: a decided request of another person and its lines are written with all fields, and can be corrected.</summary>
    [Test]
    procedure Issue326_AC1_FollowUp_AllFieldsWritten()
    var
        Line: Record "Proj. Follow-up Req. Line ori";
        Request: Record "Proj. Follow-up Request ori";
        Fields: JsonObject;
        PrimaryKey: JsonObject;
        DecidedBy: Guid;
        RequestedBy: Guid;
        RequestNo: Integer;
        Photo: InStream;
        PhotoText: Text;
    begin
        // [GIVEN] Setup mode, and the next free request number.
        RestoreSetupMode();
        RequestNo := NextRequestNo();
        RequestedBy := CreateGuid();
        DecidedBy := CreateGuid();
        ActivateSetupMode();
        // [WHEN] A converted request made by another person is sent with every field.
        Fields.Add('ProjectNo_', 'X326PROJECT');
        Fields.Add('TaskNo_', 'X326TASK');
        Fields.Add('ResourceNo_', 'X326RES');
        Fields.Add('Description', 'X326 request');
        Fields.Add('EstimatedHours', 2.5);
        Fields.Add('PreferredDate', '2026-03-04');
        Fields.Add('Urgency', 'High');
        Fields.Add('Status', 'Converted');
        Fields.Add('ConvertedTaskNo_', 'X326NEW');
        Fields.Add('ResourcePlanningLineNo_', 20000);
        Fields.Add('DecidedBy', Format(DecidedBy, 0, 4));
        Fields.Add('DecidedAt', '2026-03-05T10:00:00Z');
        Fields.Add('ClientRequestId', 'x326-client');
        Fields.Add('RequestedBy', Format(RequestedBy, 0, 4));
        Fields.Add('RejectionReason', 'X326 reason');
        PrimaryKey.Add('EntryNo_', RequestNo);
        AssertWritten(Send(KeyRequest(Database::"Proj. Follow-up Request ori", PrimaryKey, Fields), 1033));
        // [THEN] Every field of the request is stored under the number that was sent.
        Request.Get(RequestNo);
        Assert.AreEqual('X326PROJECT', Request."Project No.", 'Project.');
        Assert.AreEqual('X326TASK', Request."Task No.", 'Task.');
        Assert.AreEqual('X326RES', Request."Resource No.", 'Resource.');
        Assert.AreEqual('X326 request', Request.Description, 'Description.');
        Assert.AreEqual(2.5, Request."Estimated Hours", 'Estimated hours.');
        Assert.AreEqual(DMY2Date(4, 3, 2026), Request."Preferred Date", 'Preferred date.');
        Assert.AreEqual('High', Request.Urgency, 'Urgency.');
        Assert.AreEqual(Request.Status::Converted, Request.Status, 'Status.');
        Assert.AreEqual('X326NEW', Request."Converted Task No.", 'Converted task.');
        Assert.AreEqual(20000, Request."Resource Planning Line No.", 'Resource planning line.');
        Assert.AreEqual(DecidedBy, Request."Decided By", 'Decided by.');
        Assert.AreNotEqual(0DT, Request."Decided At", 'Decided at.');
        Assert.AreEqual('x326-client', Request."Client Request Id", 'Client request.');
        Assert.AreEqual(RequestedBy, Request."Requested By", 'Requested by.');
        Assert.AreEqual('X326 reason', Request."Rejection Reason", 'Reason.');
        // [WHEN] An item line of the converted request is sent.
        Clear(Fields);
        Fields.Add('ItemNo_', 'X326ITEM');
        Fields.Add('Description', 'X326 part');
        Fields.Add('Quantity', 3);
        Fields.Add('PlanningLineNo_', 30000);
        AssertWritten(Send(LineRequest(RequestNo, 10000, Fields), 1033));
        // [WHEN] A photo line is sent without a quantity.
        Clear(Fields);
        Fields.Add('Photo', 'WDMyNg==');
        Fields.Add('FileName', 'x326.png');
        Fields.Add('ContentType', 'image/png');
        Fields.Add('IsPhoto', true);
        AssertWritten(Send(LineRequest(RequestNo, 20000, Fields), 1039));
        // [THEN] Every field of the lines is stored.
        Line.Get(RequestNo, 10000);
        Assert.AreEqual('X326ITEM', Line."Item No.", 'Item.');
        Assert.AreEqual('X326 part', Line.Description, 'Line description.');
        Assert.AreEqual(3, Line.Quantity, 'Quantity.');
        Assert.AreEqual(30000, Line."Planning Line No.", 'Planning line.');
        Line.Get(RequestNo, 20000);
        Line.CalcFields(Photo);
        Line.Photo.CreateInStream(Photo);
        Photo.ReadText(PhotoText);
        Assert.AreEqual('X326', PhotoText, 'Photo.');
        Assert.AreEqual('x326.png', Line."File Name", 'File name.');
        Assert.AreEqual('image/png', Line."Content Type", 'Content type.');
        Assert.IsTrue(Line."Is Photo", 'Photo flag.');
        // [THEN] The content of the decided request can still be corrected in setup mode.
        Clear(Fields);
        Fields.Add('Description', 'X326 corrected');
        AssertWritten(Send(KeyRequest(Database::"Proj. Follow-up Request ori", PrimaryKey, Fields), 1033));
        Request.Get(RequestNo);
        Assert.AreEqual('X326 corrected', Request.Description, 'Corrected description.');
        // [THEN] Outside setup mode the same correction is refused again.
        DeactivateSetupMode();
        Clear(Fields);
        Fields.Add('Description', 'X326 late');
        AssertRejected(Send(KeyRequest(Database::"Proj. Follow-up Request ori", PrimaryKey, Fields), 1033));
        AssertRejected(Send(LineRequest(RequestNo, 10000, Fields), 1033));
        Request.Get(RequestNo);
        Assert.AreEqual('X326 corrected', Request.Description, 'Refused request correction.');
        Line.Get(RequestNo, 10000);
        Assert.AreEqual('X326 part', Line.Description, 'Refused line correction.');
        // Cleanup
        Line.SetRange("Request No.", RequestNo);
        Line.DeleteAll(false);
        Request.Delete(false);
        RestoreSetupMode();
    end;

    /// <summary>A line of an unknown request is refused in setup mode and nothing is stored.</summary>
    [Test]
    procedure Issue326_AC1_FollowUpLine_UnknownRequest_Refused()
    var
        Line: Record "Proj. Follow-up Req. Line ori";
        Fields: JsonObject;
        RequestNo: Integer;
    begin
        RestoreSetupMode();
        RequestNo := NextRequestNo();
        ActivateSetupMode();
        Fields.Add('Description', 'X326 orphan');
        AssertRejected(Send(LineRequest(RequestNo, 10000, Fields), 1033));
        Assert.IsFalse(Line.Get(RequestNo, 10000), 'A line without a request must not be stored.');
        RestoreSetupMode();
    end;

    /// <summary>Validation of the tables still applies in setup mode.</summary>
    [Test]
    procedure Issue326_AC1_FollowUp_InvalidHours_Refused()
    var
        Request: Record "Proj. Follow-up Request ori";
        Fields: JsonObject;
        PrimaryKey: JsonObject;
        RequestNo: Integer;
    begin
        RestoreSetupMode();
        RequestNo := NextRequestNo();
        ActivateSetupMode();
        Fields.Add('EstimatedHours', 0);
        PrimaryKey.Add('EntryNo_', RequestNo);
        AssertRejected(Send(KeyRequest(Database::"Proj. Follow-up Request ori", PrimaryKey, Fields), 1033));
        Assert.IsFalse(Request.Get(RequestNo), 'Zero hours must not be stored.');
        RestoreSetupMode();
    end;

    /// <summary>AC1: a user with the Full role and no other rights writes Projects Setup in setup mode.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Issue326_AC1_ProjectsSetup_RestrictedUser_Written()
    var
        ProjectsSetup: Record "Projects Setup ori";
        SavedSetup: Record "Projects Setup ori";
        Item: Record Item;
        Fields: JsonObject;
        Response: JsonObject;
        Existed: Boolean;
        Restricted: Boolean;
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        RestoreSetupMode();
        Existed := SavedSetup.Get();
        ActivateSetupMode();
        Fields.Add('RoundingMinutes', 19);
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('ProjGuardReader ori');
        LowerPermissions.AddPermissionSet('BIFROST API ori');
        LowerPermissions.AddPermissionSet('BIFROST Full ori');
        Restricted := not Item.WritePermission();
        Response := Send(SetupRequest(Fields), 1033);
        LowerPermissions.StopLoggingNAVPermissions();
        Assert.IsTrue(Restricted, 'Restricted permissions must be active.');
        AssertWritten(Response);
        ProjectsSetup.Get();
        Assert.AreEqual(19, ProjectsSetup."Rounding Minutes", 'Rounding minutes.');
        ProjectsSetup.Delete(false);
        if Existed then begin
            ProjectsSetup := SavedSetup;
            ProjectsSetup.Insert(false);
        end;
        RestoreSetupMode();
    end;

    /// <summary>AC2: Projects Setup is refused with the same answer without a window, after it, and for another source.</summary>
    [Test]
    procedure Issue326_AC2_ProjectsSetup_InactiveModes_Refused()
    var
        ProjectsSetup: Record "Projects Setup ori";
        Fields: JsonObject;
        Before: Text;
    begin
        RestoreSetupMode();
        if ProjectsSetup.Get() then;
        Before := Format(ProjectsSetup);
        Fields.Add('RoundingMinutes', 23);
        AssertRefusedWhenInactive(SetupRequest(Fields), '');
        Clear(ProjectsSetup);
        if ProjectsSetup.Get() then;
        Assert.AreEqual(Before, Format(ProjectsSetup), 'Projects Setup is unchanged.');
        RestoreSetupMode();
    end;

    /// <summary>AC2: each project link field is refused with the same answer in every inactive state.</summary>
    [Test]
    procedure Issue326_AC2_PurchaseLine_InactiveModes_Refused()
    var
        PlanningLine: Record "Job Planning Line";
        PurchaseLine: Record "Purchase Line";
        AllFields: JsonObject;
        Fields: JsonObject;
        Token: JsonToken;
        FieldName: Text;
    begin
        RestoreSetupMode();
        CreatePurchaseLine(PurchaseLine, PlanningLine);
        AllFields.Add('JobNo_', PlanningLine."Job No.");
        AllFields.Add('JobTaskNo_', PlanningLine."Job Task No.");
        AllFields.Add('JobLineType', 'Budget');
        AllFields.Add('JobPlanningLineNo_', PlanningLine."Line No.");
        foreach FieldName in AllFields.Keys() do begin
            AllFields.Get(FieldName, Token);
            Clear(Fields);
            Fields.Add(FieldName, Token);
            AssertRefusedWhenInactive(IdRequest(Database::"Purchase Line", PurchaseLine.SystemId, Fields), PurchaseHintTok);
        end;
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual('', PurchaseLine."Job No.", 'The line has no project link.');
        RestoreSetupMode();
    end;

    /// <summary>AC2: managed fields of a follow-up request and its line are refused with the same answer in every inactive state.</summary>
    [Test]
    procedure Issue326_AC2_FollowUp_InactiveModes_Refused()
    var
        Line: Record "Proj. Follow-up Req. Line ori";
        Request: Record "Proj. Follow-up Request ori";
        Fields: JsonObject;
        PrimaryKey: JsonObject;
    begin
        RestoreSetupMode();
        CreateRequest(Request, Line);
        PrimaryKey.Add('EntryNo_', Request."Entry No.");
        Fields.Add('Status', 'Converted');
        AssertRefusedWhenInactive(KeyRequest(Database::"Proj. Follow-up Request ori", PrimaryKey, Fields), FollowUpHintTok);
        Clear(Fields);
        Fields.Add('PlanningLineNo_', 10000);
        AssertRefusedWhenInactive(LineRequest(Request."Entry No.", Line."Line No.", Fields), FollowUpHintTok);
        Request.Get(Request."Entry No.");
        Assert.AreEqual(Request.Status::Open, Request.Status, 'The request stays open.');
        Line.Get(Line."Request No.", Line."Line No.");
        Assert.AreEqual(0, Line."Planning Line No.", 'The line has no planning line.');
        Line.Delete(false);
        Request.Delete(false);
        RestoreSetupMode();
    end;

    /// <summary>AC3: visit status, times, hours, time sheet keys and signature stay closed in setup mode.</summary>
    [Test]
    procedure Issue326_AC3_FieldVisit_StaysClosed()
    var
        Visit: Record "Proj. Field Visit ori";
        AllFields: JsonObject;
        Fields: JsonObject;
        Token: JsonToken;
        FieldName: Text;
        Hint: Text;
    begin
        RestoreSetupMode();
        Visit.Init();
        Visit."Project No." := 'X326PROJECT';
        Visit.Insert(false);
        ActivateSetupMode();
        AllFields.Add('Status', 1);
        AllFields.Add('StartedAt', '2026-03-05T10:00:00Z');
        AllFields.Add('StoppedAt', '2026-03-05T11:00:00Z');
        AllFields.Add('HoursWritten', 1);
        AllFields.Add('TimeSheetNo_', 'X326');
        AllFields.Add('TimeSheetLineNo_', 10000);
        AllFields.Add('SignerName', 'X326 signer');
        AllFields.Add('SignedAt', '2026-03-05T11:00:00Z');
        AllFields.Add('Signed', true);
        AllFields.Add('Locked', true);
        AllFields.Add('Signature', 'WDMyNg==');
        foreach FieldName in AllFields.Keys() do begin
            AllFields.Get(FieldName, Token);
            Clear(Fields);
            Fields.Add(FieldName, Token);
            Hint := 'Projects.Visit.Start';
            if FieldName in ['SignerName', 'SignedAt', 'Signed', 'Locked', 'Signature'] then
                Hint := 'Projects.Visit.SignOff';
            AssertRefused(Send(IdRequest(Database::"Proj. Field Visit ori", Visit.SystemId, Fields), 1033), Hint);
        end;
        Visit.GetBySystemId(Visit.SystemId);
        Assert.AreEqual(0DT, Visit."Started At", 'No start time.');
        Assert.IsFalse(Visit.Signed or Visit.Locked, 'No signature.');
        Visit.Delete(false);
        RestoreSetupMode();
    end;

    /// <summary>AC3: usage lines stay closed in setup mode: managed fields and new lines are refused, a description is free.</summary>
    [Test]
    procedure Issue326_AC3_UsageLine_StaysClosed()
    var
        Usage: Record "TS Usage Line ori";
        Fields: JsonObject;
        PrimaryKey: JsonObject;
        EntryNo: Integer;
    begin
        RestoreSetupMode();
        Usage.Init();
        Usage."Time Sheet No." := 'X326';
        Usage.Insert(false);
        EntryNo := Usage."Entry No.";
        ActivateSetupMode();
        Fields.Add('Status', 1);
        AssertRefused(Send(IdRequest(Database::"TS Usage Line ori", Usage.SystemId, Fields), 1033), 'Projects.Usage.');
        Clear(Fields);
        Fields.Add('Quantity', 5);
        AssertRefused(Send(IdRequest(Database::"TS Usage Line ori", Usage.SystemId, Fields), 1039), 'Projects.Usage.');
        Clear(Fields);
        Fields.Add('Description', 'X326 usage');
        AssertWritten(Send(IdRequest(Database::"TS Usage Line ori", Usage.SystemId, Fields), 1033));
        PrimaryKey.Add('EntryNo_', EntryNo + 1);
        AssertRefused(Send(KeyRequest(Database::"TS Usage Line ori", PrimaryKey, Fields), 1033), '');
        Usage.Get(EntryNo);
        Assert.AreEqual(0, Usage.Quantity, 'Quantity unchanged.');
        Assert.AreEqual('X326 usage', Usage.Description, 'Description written.');
        Assert.IsFalse(Usage.Get(EntryNo + 1), 'No new usage line.');
        Usage.Get(EntryNo);
        Usage.Delete(false);
        RestoreSetupMode();
    end;

    /// <summary>AC3: a time sheet header stays closed in setup mode and the answer names the creation type.</summary>
    [Test]
    procedure Issue326_AC3_TimeSheetHeader_StaysClosed()
    var
        Header: Record "Time Sheet Header";
        Fields: JsonObject;
        PrimaryKey: JsonObject;
        SheetNo: Code[20];
    begin
        RestoreSetupMode();
        SheetNo := NewCode();
        ActivateSetupMode();
        PrimaryKey.Add('No_', SheetNo);
        Fields.Add('Description', 'X326');
        AssertRefused(Send(KeyRequest(Database::"Time Sheet Header", PrimaryKey, Fields), 1033), 'Projects.TimeSheet.Create');
        Assert.IsFalse(Header.Get(SheetNo), 'No time sheet is created.');
        RestoreSetupMode();
    end;

    /// <summary>AC3: time sheet lines, details, posting entries and archives stay closed in setup mode.</summary>
    [Test]
    procedure Issue326_AC3_TimeSheetTables_StayClosed()
    var
        Fields: JsonObject;
        PrimaryKey: JsonObject;
        Hints: Dictionary of [Integer, Text];
        TableNo: Integer;
    begin
        RestoreSetupMode();
        ActivateSetupMode();
        Hints.Add(Database::"Time Sheet Line", 'Projects.TimeSheet.');
        Hints.Add(Database::"Time Sheet Detail", 'Projects.TimeSheet.');
        Hints.Add(Database::"Time Sheet Posting Entry", 'Projects.TimeSheet.Post');
        Hints.Add(Database::"Time Sheet Header Archive", 'Projects.TimeSheet.Archive');
        Hints.Add(Database::"Time Sheet Line Archive", 'Projects.TimeSheet.Archive');
        Hints.Add(Database::"Time Sheet Detail Archive", 'Projects.TimeSheet.Archive');
        Hints.Add(Database::"Time Sheet Cmt. Line Archive", 'Projects.TimeSheet.Archive');
        PrimaryKey.Add('No_', 'X326');
        Fields.Add('Description', 'X326');
        foreach TableNo in Hints.Keys() do
            AssertRefused(Send(KeyRequest(TableNo, PrimaryKey, Fields), 1033), Hints.Get(TableNo));
        RestoreSetupMode();
    end;

    /// <summary>An explicit Field Access row of type Write or Both still closes an opened field, without the hint of the lifted guard.</summary>
    [Test]
    procedure Issue326_FieldAccessRow_StillClosesOpenedFields()
    var
        Line: Record "Proj. Follow-up Req. Line ori";
        PlanningLine: Record "Job Planning Line";
        PurchaseLine: Record "Purchase Line";
        Request: Record "Proj. Follow-up Request ori";
        Fields: JsonObject;
        PrimaryKey: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] Setup mode, a Write row on the project of purchase lines and a Both row on the request status.
        RestoreSetupMode();
        CreatePurchaseLine(PurchaseLine, PlanningLine);
        CreateRequest(Request, Line);
        ActivateSetupMode();
        RestrictField(Database::"Purchase Line", PurchaseLine.FieldNo("Job No."), 2);
        RestrictField(Database::"Proj. Follow-up Request ori", Request.FieldNo(Status), 0);
        // [WHEN] Both fields are sent. [THEN] They are refused and nothing is written.
        Fields.Add('JobNo_', PlanningLine."Job No.");
        Response := Send(IdRequest(Database::"Purchase Line", PurchaseLine.SystemId, Fields), 1033);
        AssertClosedByFieldAccess(Response, 'JobNo_', PurchaseHintTok);
        Clear(Fields);
        Fields.Add('Status', 'Converted');
        PrimaryKey.Add('EntryNo_', Request."Entry No.");
        Response := Send(KeyRequest(Database::"Proj. Follow-up Request ori", PrimaryKey, Fields), 1033);
        AssertClosedByFieldAccess(Response, 'Status', FollowUpHintTok);
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual('', PurchaseLine."Job No.", 'No project link.');
        Request.Get(Request."Entry No.");
        Assert.AreEqual(Request.Status::Open, Request.Status, 'The request stays open.');
        Line.Delete(false);
        Request.Delete(false);
        RestoreSetupMode();
    end;

    /// <summary>AC4: the setup mode text of the app follows earlier lines, in English and Icelandic.</summary>
    [Test]
    procedure Issue326_AC4_ScopeText_BothLanguages()
    var
        PreviousLanguage: Integer;
        English: Text;
        Icelandic: Text;
    begin
        PreviousLanguage := GlobalLanguage();
        English := ScopeText(1033);
        Icelandic := ScopeText(1039);
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(English.StartsWith('X326 earlier line'), 'Earlier lines are kept.');
        Assert.IsTrue(English.Contains('for Projects Setup, for the project link of purchase lines'), 'Opened tables: ' + English);
        Assert.IsTrue(English.Contains('all fields of project follow-up requests and their lines'), 'Opened requests: ' + English);
        Assert.IsTrue(English.Contains('time sheet posting entries stay in force'), 'Closed tables: ' + English);
        Assert.IsTrue(Icelandic.Contains('fyrir uppsetningu verkefna, verkefnistengingu innkaupalína'), 'Opened tables: ' + Icelandic);
        Assert.IsTrue(Icelandic.Contains('alla reiti eftirfylgnibeiðna verkefna og lína þeirra'), 'Opened requests: ' + Icelandic);
        Assert.IsTrue(Icelandic.Contains('bókunarfærslum tímaskýrslna gilda áfram'), 'Closed tables: ' + Icelandic);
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

    /// <summary>#305 AC1/AC2/AC3: the PurchaseLine.Link help lists every field and code, each code once.</summary>
    [Test]
    procedure Issue305_AC3_PurchaseLink_AnswersAreInHelp()
    var
        PurchaseLine: Record "Purchase Line";
        OtherLine: Record "Purchase Line";
        Request: JsonObject;
        ConflictRequest: JsonObject;
    begin
        Request := NewRequest(PurchaseLine);
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.PurchaseLine.Link");
        Library.AssertSharedRefusalsInHelp("Message Type ori"::"Projects.PurchaseLine.Link", Request, 'projectNo');
        ConflictRequest := NewRequest(OtherLine);
        ConflictRequest.Add('documentType', 'Order');
        ConflictRequest.Add('documentNo', PurchaseLine."Document No.");
        ConflictRequest.Add('lineNo', PurchaseLine."Line No.");
        Library.AssertCallInHelp("Message Type ori"::"Projects.PurchaseLine.Link", ConflictRequest, 'ConflictingIdentifiers');
        Library.AssertCallInHelp("Message Type ori"::"Projects.PurchaseLine.Link", Request, '');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        PurchaseLine."Quantity Received" := 1;
        PurchaseLine.Modify(false);
        Library.AssertCallInHelp("Message Type ori"::"Projects.PurchaseLine.Link", Request, 'PreconditionFailed');
        Request.Replace('systemId', Format(CreateGuid(), 0, 4));
        Library.AssertCallInHelp("Message Type ori"::"Projects.PurchaseLine.Link", Request, 'RecordNotFound');
        Assert.IsTrue(Library.HelpListsCode("Message Type ori"::"Projects.PurchaseLine.Link", 'BusinessCentralError'), 'A refusal by Business Central is documented');
    end;

    /// <summary>#305 AC2: an incomplete document key is refused even when systemId names the line, and the help says so.</summary>
    [Test]
    procedure Issue305_AC2_PurchaseLinkIncompleteKeyWithSystemId_IsInHelp()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
        Words: List of [Text];
    begin
        Request := NewRequest(PurchaseLine);
        AssertIncompleteKey(Request, '', '', PurchaseLine."Line No.", 'documentType');
        AssertIncompleteKey(Request, '', PurchaseLine."Document No.", 0, 'documentType');
        AssertIncompleteKey(Request, '', PurchaseLine."Document No.", PurchaseLine."Line No.", 'documentType');
        AssertIncompleteKey(Request, 'Order', '', 0, 'documentNo');
        AssertIncompleteKey(Request, 'Order', '', PurchaseLine."Line No.", 'documentNo');
        AssertIncompleteKey(Request, 'Order', ' ', PurchaseLine."Line No.", 'documentNo');
        AssertIncompleteKey(Request, 'Order', PurchaseLine."Document No.", 0, 'lineNo');
        Library.ErrorHelpWords(Library.ErrorHelp(1033, "Message Type ori"::"Projects.PurchaseLine.Link"), "Bifrost Error Code ori"::MissingParameter, Words);
        Assert.IsTrue(Words.Contains('incomplete') and Words.Contains('even') and Words.Contains('systemId'), 'The help says that an incomplete document key is refused also with systemId');
        PurchaseLine.GetBySystemId(PurchaseLine.SystemId);
        Assert.AreEqual('', PurchaseLine."Job No.", 'A refused call links nothing');
    end;

    /// <summary>Adds the given parts of the document key to a request with systemId; an empty text or 0 leaves the part out.</summary>
    local procedure AssertIncompleteKey(ValidRequest: JsonObject; DocumentType: Text; DocumentNo: Text; LineNo: Integer; MissingKey: Text)
    var
        Request: JsonObject;
    begin
        Request := ValidRequest.Clone().AsObject();
        if DocumentType <> '' then
            Request.Add('documentType', DocumentType);
        if DocumentNo <> '' then
            Request.Add('documentNo', DocumentNo);
        if LineNo <> 0 then
            Request.Add('lineNo', LineNo);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.PurchaseLine.Link", Request, "Bifrost Error Code ori"::MissingParameter, MissingKey);
    end;

    local procedure ScopeText(LanguageId: Integer): Text
    var
        BifrostSetupMode: Codeunit "Bifrost Setup Mode ori";
        Scope: TextBuilder;
    begin
        GlobalLanguage(LanguageId);
        Scope.AppendLine('X326 earlier line');
        BifrostSetupMode.OnCollectSetupModeScope(Scope);
        exit(Scope.ToText());
    end;

    /// <summary>Setup mode off is today's answer. An ended window and a source approved before the window give the same one.</summary>
    local procedure AssertRefusedWhenInactive(Request: JsonObject; Hint: Text)
    var
        LanguageId: Integer;
        Languages: List of [Integer];
        Today: Text;
    begin
        Languages.AddRange(1033, 1039);
        foreach LanguageId in Languages do begin
            DeactivateSetupMode();
            Today := AssertRefused(Send(Request, LanguageId), Hint);
            ExpireSetupMode();
            Assert.AreEqual(Today, AssertRefused(Send(Request, LanguageId), Hint), 'Ended window.');
            ActivateSetupModeForOthers();
            Assert.AreEqual(Today, AssertRefused(Send(Request, LanguageId), Hint), 'Source approved before the window.');
        end;
    end;

    local procedure AssertRefused(Response: JsonObject; Hint: Text): Text
    begin
        AssertRejected(Response);
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), Format(Response));
        Assert.IsTrue(Response.GetText('nextStep').Contains(Hint), 'The next step names the message type: ' + Format(Response));
        exit(Response.GetText('code') + '|' + Response.GetText('error') + '|' + Response.GetText('nextStep'));
    end;

    /// <summary>Foundation answers a field that only a Field Access row closes as a field that cannot be written, and names it.</summary>
    local procedure AssertClosedByFieldAccess(Response: JsonObject; FieldName: Text; LiftedHint: Text)
    begin
        AssertRejected(Response);
        Assert.AreEqual('InvalidParameter', Response.GetText('code'), Format(Response));
        Assert.AreEqual('data[0].fields.' + FieldName, Response.GetText('parameter'), Format(Response));
        Assert.IsFalse(Format(Response).Contains(LiftedHint), 'The lifted guard gives no hint: ' + Format(Response));
    end;

    local procedure AssertRejected(Response: JsonObject)
    begin
        Assert.AreEqual('Error', Response.GetText('status'), Format(Response));
    end;

    local procedure AssertWritten(Response: JsonObject)
    begin
        Assert.AreEqual('Success', Response.GetText('status'), Format(Response));
        Assert.IsFalse(Format(Response).Contains('"nextStep"') or Format(Response).Contains('Projects.'), 'A successful write gives no message type hint: ' + Format(Response));
    end;

    local procedure Send(Request: JsonObject; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseTime: Duration;
        EmptyTaskId: Guid;
        MessageId: Guid;
        RequestText: Text;
        ResponseText: Text;
        ContentType: Text[100];
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Data.Records.Set", "Message Version ori"::"1.0", '', SetupModeSource(), 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'Foundation must answer with JSON: ' + CopyStr(ResponseText, 1, 1000));
    end;

    local procedure SetupRequest(Fields: JsonObject): JsonObject
    var
        PrimaryKey: JsonObject;
    begin
        PrimaryKey.Add('PrimaryKey', '');
        exit(KeyRequest(Database::"Projects Setup ori", PrimaryKey, Fields));
    end;

    local procedure LineRequest(RequestNo: Integer; LineNo: Integer; Fields: JsonObject): JsonObject
    var
        PrimaryKey: JsonObject;
    begin
        PrimaryKey.Add('RequestNo_', RequestNo);
        PrimaryKey.Add('LineNo_', LineNo);
        exit(KeyRequest(Database::"Proj. Follow-up Req. Line ori", PrimaryKey, Fields));
    end;

    local procedure KeyRequest(TableNo: Integer; PrimaryKey: JsonObject; Fields: JsonObject): JsonObject
    var
        Row: JsonObject;
    begin
        Row.Add('primaryKey', PrimaryKey);
        exit(RowRequest(TableNo, Row, Fields));
    end;

    local procedure IdRequest(TableNo: Integer; Id: Guid; Fields: JsonObject): JsonObject
    var
        Row: JsonObject;
    begin
        Row.Add('id', Format(Id, 0, 4));
        exit(RowRequest(TableNo, Row, Fields));
    end;

    local procedure RowRequest(TableNo: Integer; Row: JsonObject; Fields: JsonObject) Request: JsonObject
    var
        Rows: JsonArray;
    begin
        Row.Add('fields', Fields);
        Rows.Add(Row);
        Request.Add('tableId', TableNo);
        Request.Add('data', Rows);
    end;

    local procedure CreatePurchaseLine(var PurchaseLine: Record "Purchase Line"; var PlanningLine: Record "Job Planning Line")
    var
        Item: Record Item;
        Project: Record Job;
        Task: Record "Job Task";
        Header: Record "Purchase Header";
        Vendor: Record Vendor;
        InventoryLibrary: Codeunit "Library - Inventory";
        JobLibrary: Codeunit "Library - Job";
        PurchaseLibrary: Codeunit "Library - Purchase";
    begin
        Library.Initialize();
        PurchaseLibrary.CreateVendor(Vendor);
        InventoryLibrary.CreateItem(Item);
        PurchaseLibrary.CreatePurchaseDocumentWithItem(Header, PurchaseLine, Header."Document Type"::Order, Vendor."No.", Item."No.", 1, '', WorkDate());
        JobLibrary.CreateJob(Project);
        Project.Validate("Apply Usage Link", true);
        Project.Validate(Status, Project.Status::Open);
        Project.Modify(true);
        JobLibrary.CreateJobTask(Project, Task);
        JobLibrary.CreateJobPlanningLine(PlanningLine."Line Type"::Budget, PlanningLine.Type::Item, Task, PlanningLine);
        PlanningLine.Validate("No.", Item."No.");
        PlanningLine.Validate(Quantity, 1);
        PlanningLine.Validate("Usage Link", true);
        PlanningLine.Modify(true);
    end;

    local procedure CreateRequest(var Request: Record "Proj. Follow-up Request ori"; var Line: Record "Proj. Follow-up Req. Line ori")
    begin
        Request.Init();
        Request."Project No." := 'X326PROJECT';
        Request.Description := 'X326 request';
        Request."Requested By" := UserSecurityId();
        Request.Insert(false);
        Line.Init();
        Line."Request No." := Request."Entry No.";
        Line."Line No." := 10000;
        Line.Description := 'X326 part';
        Line.Insert(false);
    end;

    local procedure NextRequestNo(): Integer
    var
        Request: Record "Proj. Follow-up Request ori";
    begin
        if Request.FindLast() then;
        exit(Request."Entry No." + 1);
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('X326' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20));
    end;

    // Foundation has no public way to start setup mode, so the window and the approval are written with RecordRef (#326).

    /// <summary>The session source that the tests send.</summary>
    local procedure SetupModeSource(): Text[250]
    begin
        exit(SourceTok);
    end;

    /// <summary>Setup mode is on and the source was approved in the window.</summary>
    local procedure ActivateSetupMode()
    var
        StartedAt: DateTime;
    begin
        StartedAt := CurrentDateTime() - 60000;
        ApproveSource(true, OpenWindow(StartedAt, CurrentDateTime() + 1800000));
    end;

    /// <summary>The source was approved in a window that has ended.</summary>
    local procedure ExpireSetupMode()
    var
        StartedAt: DateTime;
    begin
        StartedAt := CurrentDateTime() - 7200000;
        ApproveSource(true, OpenWindow(StartedAt, CurrentDateTime() - 60000));
    end;

    /// <summary>Setup mode is on, but the source was approved before the window.</summary>
    local procedure ActivateSetupModeForOthers()
    var
        StartedAt: DateTime;
    begin
        StartedAt := CurrentDateTime() - 60000;
        OpenWindow(StartedAt, CurrentDateTime() + 1800000);
        ApproveSource(false, 0DT);
    end;

    /// <summary>Setup mode is off and the source is approved.</summary>
    local procedure DeactivateSetupMode()
    begin
        SaveSetupMode();
        WriteWindow(false, 0DT, 0DT, SavedStartedBy);
        ApproveSource(false, 0DT);
    end;

    /// <summary>Closes a field for the current user with a Field Access row.</summary>
    /// <param name="RestrictionType">0 = Both, 2 = Write.</param>
    local procedure RestrictField(TableNo: Integer; FieldNo: Integer; RestrictionType: Integer)
    var
        AccessRef: RecordRef;
    begin
        RemoveFieldAccess(TableNo, FieldNo);
        AccessRef.Open(FieldAccessTableNo());
        AccessRef.Init();
        AccessRef.Field(1).Value := UserSecurityId();
        AccessRef.Field(2).Value := TableNo;
        AccessRef.Field(3).Value := FieldNo;
        AccessRef.Field(10).Value := RestrictionType;
        AccessRef.Insert(false);
        AccessRef.Close();
        AccessKeys.Set(TableNo, FieldNo);
        Commit();
    end;

    /// <summary>Puts the window back and removes the approved source and the Field Access rows of the tests.</summary>
    local procedure RestoreSetupMode()
    var
        SourceRef: RecordRef;
        TableNo: Integer;
    begin
        foreach TableNo in AccessKeys.Keys() do
            RemoveFieldAccess(TableNo, AccessKeys.Get(TableNo));
        Clear(AccessKeys);
        if IsSaved then
            WriteWindow(SavedActive, SavedStartedAt, SavedUntil, SavedStartedBy);
        IsSaved := false;
        SourceRef.Open(ApprovedSourceTableNo());
        if FindSource(SourceRef) then
            SourceRef.Delete(false);
        SourceRef.Close();
        Commit();
    end;

    local procedure SaveSetupMode()
    var
        SetupRef: RecordRef;
    begin
        if IsSaved then
            exit;
        SetupRef.Open(SetupTableNo());
        SetupRef.FindFirst();
        SavedActive := SetupRef.Field(39).Value();
        SavedStartedAt := SetupRef.Field(40).Value();
        SavedUntil := SetupRef.Field(41).Value();
        SavedStartedBy := SetupRef.Field(42).Value();
        SetupRef.Close();
        IsSaved := true;
    end;

    local procedure OpenWindow(StartedAt: DateTime; EndsAt: DateTime): DateTime
    begin
        SaveSetupMode();
        exit(WriteWindow(true, StartedAt, EndsAt, UserSecurityId()));
    end;

    /// <summary>Returns the end time as it is stored. The approval must carry exactly that value.</summary>
    local procedure WriteWindow(Active: Boolean; StartedAt: DateTime; EndsAt: DateTime; StartedBy: Guid) StoredEnd: DateTime
    var
        SetupRef: RecordRef;
    begin
        SetupRef.Open(SetupTableNo());
        SetupRef.FindFirst();
        SetupRef.Field(39).Value := Active;
        SetupRef.Field(40).Value := StartedAt;
        SetupRef.Field(41).Value := EndsAt;
        SetupRef.Field(42).Value := StartedBy;
        SetupRef.Modify(false);
        SetupRef.FindFirst();
        StoredEnd := SetupRef.Field(41).Value();
        SetupRef.Close();
    end;

    local procedure ApproveSource(InWindow: Boolean; EndsAt: DateTime)
    var
        SourceRef: RecordRef;
    begin
        SourceRef.Open(ApprovedSourceTableNo());
        if FindSource(SourceRef) then
            SourceRef.Delete(false);
        SourceRef.Init();
        SourceRef.Field(1).Value := UserSecurityId();
        SourceRef.Field(2).Value := SetupModeSource();
        SourceRef.Field(3).Value := CurrentDateTime();
        SourceRef.Field(4).Value := UserSecurityId();
        SourceRef.Field(8).Value := InWindow;
        SourceRef.Field(9).Value := EndsAt;
        SourceRef.Insert(false);
        SourceRef.Close();
        Commit();
    end;

    local procedure FindSource(var SourceRef: RecordRef): Boolean
    begin
        SourceRef.Field(1).SetRange(UserSecurityId());
        SourceRef.Field(2).SetRange(SetupModeSource());
        exit(SourceRef.FindFirst());
    end;

    local procedure RemoveFieldAccess(TableNo: Integer; FieldNo: Integer)
    var
        AccessRef: RecordRef;
    begin
        AccessRef.Open(FieldAccessTableNo());
        AccessRef.Field(1).SetRange(UserSecurityId());
        AccessRef.Field(2).SetRange(TableNo);
        AccessRef.Field(3).SetRange(FieldNo);
        if AccessRef.FindFirst() then
            AccessRef.Delete(false);
        AccessRef.Close();
    end;

    // The three Foundation tables are internal, so their numbers stand here instead of Database:: references.
    local procedure SetupTableNo(): Integer
    begin
        exit(10077901);
    end;

    local procedure ApprovedSourceTableNo(): Integer
    begin
        exit(10078327);
    end;

    local procedure FieldAccessTableNo(): Integer
    begin
        exit(10077889);
    end;
}
