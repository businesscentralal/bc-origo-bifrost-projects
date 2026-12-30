namespace Origo.Bifrost.Projects.Test;

using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Resources.Journal;
using Microsoft.Projects.Resources.Ledger;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Diagnostics;
using System.TestLibraries.Utilities;

/// <summary>Behavior tests for the Projects.Usage.* message types (projects#52).</summary>
codeunit 97153 "TS Usage Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryJob: Codeunit "Library - Job";
        LibraryResource: Codeunit "Library - Resource";

    [Test]
    procedure Register_Item_CreatesOpenLine()
    var
        Item: Record Item;
        Usage: Record "TS Usage Line ori";
        Response: JsonObject;
        SheetNo: Code[20];
        ItemNo: Code[20];
    begin
        // [SCENARIO] AC01: the owner registers an item on an own sheet line.
        SheetNo := NewSheet(true);
        ItemNo := NewItem();
        Response := Run("Message Type ori"::"Projects.Usage.Register", RegisterRequest(SheetNo, 10000, 'Item', ItemNo, 3));
        Assert.AreEqual('Success', Text(Response, 'status'), 'Register succeeds.');
        Usage.SetRange("Time Sheet No.", SheetNo);
        Assert.AreEqual(1, Usage.Count(), 'One usage line.');
        Usage.FindFirst();
        Assert.AreEqual(Usage.Status::Open, Usage.Status, 'Starts Open.');
        Assert.AreEqual(3, Usage.Quantity, 'Quantity.');
        Assert.AreEqual(ItemNo, Usage."No.", 'Item number.');
        Item.Get(ItemNo);
        Assert.AreEqual(Item."Base Unit of Measure", Usage."Unit of Measure Code", 'Defaults to the item base unit.');
    end;

    [Test]
    procedure Register_Resource_CreatesOpenLine()
    var
        Usage: Record "TS Usage Line ori";
        Response: JsonObject;
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(true);
        Response := Run("Message Type ori"::"Projects.Usage.Register", RegisterRequest(SheetNo, 10000, 'Resource', NewResource(), 120));
        Assert.AreEqual('Success', Text(Response, 'status'), 'Register succeeds.');
        Usage.SetRange("Time Sheet No.", SheetNo);
        Usage.FindFirst();
        Assert.AreEqual(Usage.Type::Resource, Usage.Type, 'Resource type.');
    end;

    [Test]
    procedure Register_MissingLineNo_Refused()
    var
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(true);
        Request := RegisterRequest(SheetNo, 10000, 'Item', NewItem(), 1);
        Request.Remove('lineNo');
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Register", Request), 'MissingParameter', 'lineNo');
    end;

    [Test]
    procedure Register_ForeignSheet_Refused()
    var
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(false);
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Register", RegisterRequest(SheetNo, 10000, 'Item', NewItem(), 1)), 'PermissionDenied', 'timeSheetNo');
    end;

    [Test]
    procedure Register_UnknownLine_Refused()
    var
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(true);
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Register", RegisterRequest(SheetNo, 99000, 'Item', NewItem(), 1)), 'RecordNotFound', 'lineNo');
    end;

    [Test]
    procedure Register_ZeroQuantity_Refused()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(true);
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Register", RegisterRequest(SheetNo, 10000, 'Item', NewItem(), 0)), 'InvalidParameterFormat', 'quantity');
        Usage.SetRange("Time Sheet No.", SheetNo);
        Assert.IsTrue(Usage.IsEmpty(), 'Nothing registered.');
    end;

    [Test]
    procedure Register_UnknownItem_Refused()
    var
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(true);
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Register", RegisterRequest(SheetNo, 10000, 'Item', 'NOSUCHITEM-X', 1)), 'RecordNotFound', 'no');
    end;

    [Test]
    procedure Register_BlockedItem_Refused()
    var
        Item: Record Item;
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(true);
        Item.Get(NewItem());
        Item.Blocked := true;
        Item.Modify();
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Register", RegisterRequest(SheetNo, 10000, 'Item', Item."No.", 1)), 'PreconditionFailed', 'no');
    end;

    [Test]
    procedure Register_DateOutsideWeek_Refused()
    var
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(true);
        Request := RegisterRequest(SheetNo, 10000, 'Item', NewItem(), 1);
        Request.Replace('date', Format(WorkDate() + 30, 0, 9));
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Register", Request), 'InvalidParameterFormat', 'date');
    end;

    [Test]
    procedure Register_UnknownKey_Refused()
    var
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(true);
        Request := RegisterRequest(SheetNo, 10000, 'Item', NewItem(), 1);
        Request.Add('surprise', 1);
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Register", Request), 'UnknownParameter', 'surprise');
    end;

    [Test]
    procedure Submit_OpenAndRejected_Submitted_ApprovedRefused()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
        Entries: JsonArray;
        Request: JsonObject;
    begin
        // [SCENARIO] AC03: only Open or Rejected lines can be submitted.
        SheetNo := NewSheet(true);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Open);
        Request.Add('timeSheetNo', SheetNo);
        Assert.AreEqual('Success', Text(Run("Message Type ori"::"Projects.Usage.Submit", Request), 'status'), 'Submit succeeds.');
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Submitted, Usage.Status, 'Submitted.');
        Entries.Add(EntryNo);
        Request.Add('entryNos', Entries);
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Submit", Request), 'PreconditionFailed', 'entryNos');
    end;

    [Test]
    procedure Approve_ByApprover_Approved()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
        Request: JsonObject;
    begin
        // [SCENARIO] AC04: the sheet approver approves a Submitted line.
        SheetNo := NewSheet(false);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Add('timeSheetNo', SheetNo);
        Assert.AreEqual('Success', Text(Run("Message Type ori"::"Projects.Usage.Approve", Request), 'status'), 'Approve succeeds.');
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Approved, Usage.Status, 'Approved.');
        Assert.AreNotEqual('', Usage."Approved By", 'Approver stored.');
    end;

    [Test]
    procedure Approve_ByOwner_Refused()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
        Request: JsonObject;
    begin
        SheetNo := NewSheet(true);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Add('timeSheetNo', SheetNo);
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Approve", Request), 'PermissionDenied', 'timeSheetNo');
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Submitted, Usage.Status, 'Unchanged.');
    end;

    [Test]
    procedure Reject_ByNonApprover_Refused()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
        Request: JsonObject;
    begin
        // [SCENARIO] #181: the owner who is not the named approver cannot reject.
        SheetNo := NewSheet(true);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Add('timeSheetNo', SheetNo);
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Reject", Request), 'PermissionDenied', 'timeSheetNo');
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Submitted, Usage.Status, 'Unchanged.');
    end;

    [Test]
    procedure Approve_ByOwner_RefusalTextsNameOnlyApprover_1033_1039()
    begin
        // [SCENARIO] #282: the Approve refusal names only the approver, in English and Icelandic.
        AssertApproverRefusalTexts("Message Type ori"::"Projects.Usage.Approve");
    end;

    [Test]
    procedure Reject_ByOwner_RefusalTextsNameOnlyApprover_1033_1039()
    begin
        // [SCENARIO] #282: the Reject refusal names only the approver, in English and Icelandic.
        AssertApproverRefusalTexts("Message Type ori"::"Projects.Usage.Reject");
    end;

    [Test]
    procedure Approve_OwnerIsApprover_Succeeds()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
        Request: JsonObject;
    begin
        // [SCENARIO] #181: segregation of duties follows the approver setup; owner = approver may approve.
        SheetNo := NewSelfApprovedSheet();
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Add('timeSheetNo', SheetNo);
        Assert.AreEqual('Success', Text(Run("Message Type ori"::"Projects.Usage.Approve", Request), 'status'), 'Owner as approver approves.');
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Approved, Usage.Status, 'Approved.');
    end;

    [Test]
    procedure Reject_OwnerIsApprover_Succeeds()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
        Request: JsonObject;
    begin
        // [SCENARIO] #181: owner = approver may reject.
        SheetNo := NewSelfApprovedSheet();
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('comment', 'Wrong quantity');
        Assert.AreEqual('Success', Text(Run("Message Type ori"::"Projects.Usage.Reject", Request), 'status'), 'Owner as approver rejects.');
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Rejected, Usage.Status, 'Rejected.');
    end;

    [Test]
    procedure Approve_OpenLine_Refused()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        Entries: JsonArray;
        Request: JsonObject;
    begin
        SheetNo := NewSheet(false);
        Entries.Add(NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Open));
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('entryNos', Entries);
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Approve", Request), 'PreconditionFailed', 'entryNos');
    end;

    [Test]
    procedure Reject_WithComment_Rejected()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
        Request: JsonObject;
    begin
        SheetNo := NewSheet(false);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('comment', 'Wrong quantity');
        Assert.AreEqual('Success', Text(Run("Message Type ori"::"Projects.Usage.Reject", Request), 'status'), 'Reject succeeds.');
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Rejected, Usage.Status, 'Rejected.');
        Assert.AreEqual('Wrong quantity', Usage."Reject Comment", 'Comment stored.');
    end;

    [Test]
    procedure Reject_TooLongComment_Refused()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        Request: JsonObject;
    begin
        SheetNo := NewSheet(false);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('comment', PadStr('', 251, 'x'));
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Reject", Request), 'InvalidParameterFormat', 'comment');
    end;

    [Test]
    procedure Transfer_Item_CreatesItemJournalLine_RepeatCreatesNothing()
    var
        ItemJournalLine: Record "Item Journal Line";
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
        Request: JsonObject;
    begin
        // [SCENARIO] AC05: an Approved item line becomes an item journal line, once.
        SheetNo := NewSheet(false);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
        Request := TransferRequest(SheetNo);
        Assert.AreEqual('Success', Text(Run("Message Type ori"::"Projects.Usage.Transfer", Request), 'status'), 'Transfer succeeds.');
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Transferred, Usage.Status, 'Transferred.');
        ItemJournalLine.Get(Usage."Journal Template Name", Usage."Journal Batch Name", Usage."Journal Line No.");
        Assert.AreEqual(Usage."No.", ItemJournalLine."Item No.", 'Journal item.');
        Assert.AreEqual(Usage.Quantity, ItemJournalLine.Quantity, 'Journal quantity.');
        ItemJournalLine.SetRange("Journal Template Name", Usage."Journal Template Name");
        ItemJournalLine.SetRange("Journal Batch Name", Usage."Journal Batch Name");
        ItemJournalLine.SetRange("Document No.", Usage."Document No.");
        Assert.AreEqual(1, ItemJournalLine.Count(), 'One journal line.');
        Run("Message Type ori"::"Projects.Usage.Transfer", Request);
        Assert.AreEqual(1, ItemJournalLine.Count(), 'The repeat creates nothing.');
    end;

    [Test]
    procedure Transfer_Resource_CreatesResourceJournalLine()
    var
        ResJournalLine: Record "Res. Journal Line";
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
    begin
        SheetNo := NewSheet(false);
        EntryNo := NewUsage(SheetNo, 'Resource', NewResource(), Usage.Status::Approved);
        Assert.AreEqual('Success', Text(Run("Message Type ori"::"Projects.Usage.Transfer", TransferRequest(SheetNo)), 'status'), 'Transfer succeeds.');
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Transferred, Usage.Status, 'Transferred.');
        ResJournalLine.Get(Usage."Journal Template Name", Usage."Journal Batch Name", Usage."Journal Line No.");
        Assert.AreEqual(Usage."No.", ResJournalLine."Resource No.", 'Journal resource.');
    end;

    [Test]
    procedure Transfer_LineWithJob_CreatesJobJournalLine()
    var
        Job: Record Job;
        JobTask: Record "Job Task";
        JobJournalLine: Record "Job Journal Line";
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
    begin
        LibraryJob.CreateJob(Job);
        LibraryJob.CreateJobTask(Job, JobTask);
        SheetNo := NewSheet(false);
        SetLineJob(SheetNo, Job."No.", JobTask."Job Task No.");
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
        Assert.AreEqual('Success', Text(Run("Message Type ori"::"Projects.Usage.Transfer", TransferRequest(SheetNo)), 'status'), 'Transfer succeeds.');
        Usage.Get(EntryNo);
        JobJournalLine.Get(Usage."Journal Template Name", Usage."Journal Batch Name", Usage."Journal Line No.");
        Assert.AreEqual(Job."No.", JobJournalLine."Job No.", 'Job journal job.');
    end;

    [Test]
    procedure Transfer_MissingTemplateKey_Refused()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        Request: JsonObject;
    begin
        SheetNo := NewSheet(false);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
        Request.Add('timeSheetNo', SheetNo);
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Transfer", Request), 'MissingParameter', 'itemTemplate');
    end;

    [Test]
    procedure Transfer_OneInvalidLine_RollsEverythingBack()
    var
        Item: Record Item;
        ItemJournalLine: Record "Item Journal Line";
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        FirstNo: Integer;
        SecondNo: Integer;
        Request: JsonObject;
        Response: JsonObject;
    begin
        // [SCENARIO] AC06: a failing line leaves no journal line and no state change.
        SheetNo := NewSheet(false);
        FirstNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
        Item.Get(NewItem());
        SecondNo := NewUsage(SheetNo, 'Item', Item."No.", Usage.Status::Approved);
        Item.Blocked := true;
        Item.Modify();
        Request := TransferRequest(SheetNo);
        Response := Run("Message Type ori"::"Projects.Usage.Transfer", Request);
        Assert.AreEqual('Error', Text(Response, 'status'), 'The transfer is refused.');
        Usage.Get(FirstNo);
        Assert.AreEqual(Usage.Status::Approved, Usage.Status, 'First line unchanged.');
        Usage.Get(SecondNo);
        Assert.AreEqual(Usage.Status::Approved, Usage.Status, 'Second line unchanged.');
        ItemJournalLine.SetRange("Document No.", Usage."Document No.");
        ItemJournalLine.SetFilter("Document No.", 'TSU*');
        ItemJournalLine.SetRange("Item No.", Usage."No.");
        Assert.IsTrue(ItemJournalLine.IsEmpty(), 'No journal line remains.');
    end;

    [Test]
    procedure LedgerEntry_MarksPosted_JournalDelete_ReturnsToApproved()
    var
        ItemLedgerEntry: Record "Item Ledger Entry";
        ItemJournalLine: Record "Item Journal Line";
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        PostedNo: Integer;
        DeletedNo: Integer;
    begin
        // [SCENARIO] AC07: a ledger entry marks Posted; deleting the journal line returns to Approved.
        SheetNo := NewSheet(false);
        PostedNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
        DeletedNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
        Run("Message Type ori"::"Projects.Usage.Transfer", TransferRequest(SheetNo));
        Usage.Get(PostedNo);
        ItemLedgerEntry.Init();
        ItemLedgerEntry."Entry No." := LastItemLedgerEntryNo() + 1;
        ItemLedgerEntry."Document No." := Usage."Document No.";
        ItemLedgerEntry.Insert(true);
        Usage.Get(PostedNo);
        Assert.AreEqual(Usage.Status::Posted, Usage.Status, 'Posted.');
        Assert.AreEqual(ItemLedgerEntry."Entry No.", Usage."Ledger Entry No.", 'Ledger entry stored.');
        ItemLedgerEntry.Delete();
        Usage.Get(DeletedNo);
        ItemJournalLine.Get(Usage."Journal Template Name", Usage."Journal Batch Name", Usage."Journal Line No.");
        ItemJournalLine.Delete(true);
        Usage.Get(DeletedNo);
        Assert.AreEqual(Usage.Status::Approved, Usage.Status, 'Back to Approved.');
        Assert.AreEqual(0, Usage."Journal Line No.", 'Journal link cleared.');
    end;

    [Test]
    procedure Transfer_ThenPostJournal_MarksUsagePosted()
    var
        ItemJournalLine: Record "Item Journal Line";
        ItemJournalTemplate: Record "Item Journal Template";
        ItemJournalBatch: Record "Item Journal Batch";
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        ItemNo: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] AC07 with the real posting routine: posting the journal marks the usage Posted.
        ItemNo := NewItem();
        LibraryInventory.CreateItemJournalTemplate(ItemJournalTemplate);
        LibraryInventory.CreateItemJournalBatch(ItemJournalBatch, ItemJournalTemplate.Name);
        LibraryInventory.CreateItemJournalLine(ItemJournalLine, ItemJournalTemplate.Name, ItemJournalBatch.Name, ItemJournalLine."Entry Type"::"Positive Adjmt.", ItemNo, 10);
        LibraryInventory.PostItemJournalLine(ItemJournalTemplate.Name, ItemJournalBatch.Name);
        SheetNo := NewSheet(false);
        EntryNo := NewUsage(SheetNo, 'Item', ItemNo, Usage.Status::Approved);
        Run("Message Type ori"::"Projects.Usage.Transfer", TransferRequest(SheetNo));
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Transferred, Usage.Status, 'Transferred.');
        LibraryInventory.PostItemJournalLine(Usage."Journal Template Name", Usage."Journal Batch Name");
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Posted, Usage.Status, 'Posting the journal marks the usage Posted.');
        Assert.AreNotEqual(0, Usage."Ledger Entry No.", 'The ledger entry is stored.');
    end;

    [Test]
    procedure Reverse_PostedLine_FlagsAndCreatesReversingLine_SecondRefused()
    var
        ItemJournalLine: Record "Item Journal Line";
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
        Request: JsonObject;
    begin
        // [SCENARIO] AC08: Reverse flags once and creates a negative journal line.
        SheetNo := NewSheet(false);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Posted);
        Request := TransferRequest(SheetNo);
        Request.Remove('timeSheetNo');
        Request.Add('entryNo', EntryNo);
        Request.Add('createJournalLine', true);
        Assert.AreEqual('Success', Text(Run("Message Type ori"::"Projects.Usage.Reverse", Request), 'status'), 'Reverse succeeds.');
        Usage.Get(EntryNo);
        Assert.IsTrue(Usage.Reversed, 'Flagged reversed.');
        ItemJournalLine.SetFilter("Document No.", 'TSR*');
        ItemJournalLine.SetRange("Item No.", Usage."No.");
        ItemJournalLine.FindFirst();
        Assert.AreEqual(-Usage.Quantity, ItemJournalLine.Quantity, 'Negative quantity.');
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Reverse", Request), 'PreconditionFailed', 'entryNo');
    end;

    [Test]
    procedure Reverse_NotPosted_Refused()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        Request: JsonObject;
    begin
        SheetNo := NewSheet(false);
        Request.Add('entryNo', NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved));
        AssertRefusal(Run("Message Type ori"::"Projects.Usage.Reverse", Request), 'PreconditionFailed', 'entryNo');
    end;

    [Test]
    procedure List_OwnLines_ApproverPending_Paged()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        Response: JsonObject;
        Request: JsonObject;
        Lines: JsonToken;
    begin
        // [SCENARIO] AC10: List is read-only and paged.
        SheetNo := NewSheet(true);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Open);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Add('timeSheetNo', SheetNo);
        Response := Run("Message Type ori"::"Projects.Usage.List", Request);
        Response.Get('lines', Lines);
        Assert.AreEqual(2, Lines.AsArray().Count(), 'Owner sees both lines.');
        Request.Add('take', 1);
        Response := Run("Message Type ori"::"Projects.Usage.List", Request);
        Response.Get('lines', Lines);
        Assert.AreEqual(1, Lines.AsArray().Count(), 'Paged to one.');
        Assert.AreEqual('true', Text(Response, 'hasMore'), 'More pages.');
        SheetNo := NewSheet(false);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Open);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Clear(Request);
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('pending', true);
        Response := Run("Message Type ori"::"Projects.Usage.List", Request);
        Response.Get('lines', Lines);
        Assert.AreEqual(1, Lines.AsArray().Count(), 'Approver sees the submitted line only.');
    end;

    [Test]
    procedure Issue281_AC01_List_PendingAccepted()
    var
        Usage: Record "TS Usage Line ori";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        // [SCENARIO] #281 AC1: true/false and their texts are accepted; false, its texts and no key give the unfiltered own list.
        SheetNo := NewSheet(false);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Open);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('pending', true);
        AssertPendingCount(Request, 1);
        Request.Replace('pending', 'true');
        AssertPendingCount(Request, 1);
        Request.Replace('pending', 'True');
        AssertPendingCount(Request, 1);
        SheetNo := NewSheet(true);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Open);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Replace('timeSheetNo', SheetNo);
        Request.Replace('pending', false);
        AssertPendingCount(Request, 2);
        Request.Replace('pending', 'false');
        AssertPendingCount(Request, 2);
        Request.Replace('pending', 'False');
        AssertPendingCount(Request, 2);
        Request.Remove('pending');
        AssertPendingCount(Request, 2);
    end;

    [Test]
    procedure Issue281_AC01_AC04_List_PendingRefused()
    var
        Request: JsonObject;
        ObjectValue: JsonObject;
        ArrayValue: JsonArray;
        NullValue: JsonValue;
    begin
        // [SCENARIO] #281 AC1, AC4: every other value is refused in 1033 and 1039, also together with valid filters.
        ObjectValue.Add('value', true);
        ArrayValue.Add(true);
        NullValue.SetValueToNull();
        Request.Add('take', 10);
        Request.Add('pending', 'yes');
        AssertPendingRefused(Request);
        Request.Replace('pending', '');
        AssertPendingRefused(Request);
        Request.Replace('pending', 'TRUE');
        AssertPendingRefused(Request);
        Request.Replace('pending', 1);
        AssertPendingRefused(Request);
        Request.Replace('pending', 0);
        AssertPendingRefused(Request);
        Request.Replace('pending', NullValue);
        AssertPendingRefused(Request);
        Request.Replace('pending', ObjectValue);
        AssertPendingRefused(Request);
        Request.Replace('pending', ArrayValue);
        AssertPendingRefused(Request);
    end;

    local procedure AssertPendingCount(Request: JsonObject; Expected: Integer)
    var
        Response: JsonObject;
        RequestText: Text;
    begin
        Request.WriteTo(RequestText);
        Response := Run("Message Type ori"::"Projects.Usage.List", Request);
        Assert.AreEqual('Success', Text(Response, 'status'), RequestText);
        Assert.AreEqual(Expected, Response.GetArray('lines').Count(), RequestText);
    end;

    local procedure AssertPendingRefused(Request: JsonObject)
    var
        Library: Codeunit "Projects Test Library ori";
        English: JsonObject;
        Icelandic: JsonObject;
    begin
        English := Library.DispatchInLanguage(1033, "Message Type ori"::"Projects.Usage.List", Request);
        Icelandic := Library.DispatchInLanguage(1039, "Message Type ori"::"Projects.Usage.List", Request);
        AssertRefusal(English, 'InvalidParameterFormat', 'pending');
        AssertRefusal(Icelandic, 'InvalidParameterFormat', 'pending');
        Assert.IsFalse(English.Contains('lines') or Icelandic.Contains('lines'), 'A refusal returns no lines.');
        Assert.AreNotEqual(Text(English, 'error'), Text(Icelandic, 'error'), 'The refusal text is translated.');
        Assert.AreNotEqual(Text(English, 'nextStep'), Text(Icelandic, 'nextStep'), 'The next step is translated.');
        Assert.IsTrue(Text(Icelandic, 'nextStep').Contains('pending'), 'The next step names the parameter.');
    end;

    [Test]
    procedure GenericWrite_OfStatusAndJournalFields_Restricted()
    var
        Usage: Record "TS Usage Line ori";
    begin
        // [SCENARIO] AC09: generic writes of managed fields are refused.
        Assert.IsTrue(IsFieldRestricted(Usage.FieldNo(Status), 'writeRestricted'), 'Status.');
        Assert.IsTrue(IsFieldRestricted(Usage.FieldNo(Reversed), 'writeRestricted'), 'Reversed.');
        Assert.IsTrue(IsFieldRestricted(Usage.FieldNo("Journal Line No."), 'writeRestricted'), 'Journal line.');
        Assert.IsFalse(IsFieldRestricted(Usage.FieldNo(Description), 'writeRestricted'), 'Description is free.');
    end;

    [Test]
    procedure Scenario_AC09_GenericForeignOpenWrite_Refused()
    begin
        AssertGenericBusinessWrites(false, Enum::"TS Usage Status ori"::Open);
    end;

    [Test]
    procedure Scenario_AC09_GenericApprovedWrite_Refused()
    begin
        AssertGenericBusinessWrites(true, Enum::"TS Usage Status ori"::Approved);
    end;

    [Test]
    procedure Scenario_AC09_GenericPostedWrite_Refused()
    begin
        AssertGenericBusinessWrites(true, Enum::"TS Usage Status ori"::Posted);
    end;

    local procedure AssertGenericBusinessWrites(Owned: Boolean; Status: Enum "TS Usage Status ori")
    var
        Usage: Record "TS Usage Line ori";
        Original: Record "TS Usage Line ori";
        LogTable: Record "Change Log Setup (Table)";
        TempSavedLogTable: Record "Change Log Setup (Table)" temporary;
        Library: Codeunit "Projects Test Library ori";
        Fields: JsonObject;
        ControlResponse: JsonObject;
        Responses: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        FieldName: Text;
        SheetNo: Code[20];
        EntryNo: Integer;
    begin
        // [GIVEN] A real usage row and change-log coverage, so the generic guard permits normal writes.
        // The stored guard is kept ON; no licence state or Licensed Call flag is fabricated.
        SheetNo := NewSheet(Owned);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Status);
        Original.Get(EntryNo);
        Library.SaveChangeLogTable(Database::"TS Usage Line ori", TempSavedLogTable);
        if not LogTable.Get(Database::"TS Usage Line ori") then begin
            LogTable."Table No." := Database::"TS Usage Line ori";
            LogTable.Insert();
        end;
        LogTable."Log Modification" := LogTable."Log Modification"::"All Fields";
        LogTable.Modify();
        Fields.Add('Description', 'X generic write control');
        ControlResponse := GenericWrite(EntryNo, Fields);
        Clear(Fields);
        Fields.Add('Quantity', 99);
        Fields.Add('Type', 'Resource');
        Fields.Add('No_', 'XOTHER');
        Fields.Add('Date', Format(WorkDate() + 1, 0, 9));
        Fields.Add('UnitOfMeasureCode', 'XOTHER');
        Fields.Add('TimeSheetNo_', NewSheet(true));
        Fields.Add('TimeSheetLineNo_', 20000);
        Fields.Add('ResourceNo_', 'XOTHER');
        foreach FieldName in Fields.Keys() do begin
            // [WHEN] A caller uses the public Data.Records.Set dispatcher for each protected field.
            Fields.Get(FieldName, Token);
            Clear(Response);
            Response.Add(FieldName, Token);
            Responses.Add(FieldName, GenericWrite(EntryNo, Response));
        end;
        // Restore the change log choice before the first assertion. The commit keeps it when an assertion fails (#268).
        Library.RestoreChangeLogTable(Database::"TS Usage Line ori", TempSavedLogTable);
        Commit();
        Assert.AreEqual('Success', Text(ControlResponse, 'status'), 'A covered description write reaches the actual generic writer.');
        foreach FieldName in Fields.Keys() do begin
            Response := Responses.GetObject(FieldName);
            // [THEN] The dedicated-path restriction, rather than the change-log guard, refuses it.
            Assert.AreEqual('Error', Text(Response, 'status'), FieldName + ' must be refused.');
            Assert.AreEqual('PermissionDenied', Text(Response, 'code'), FieldName + ' is a managed field.');
            Assert.IsTrue(Text(Response, 'nextStep').Contains('Projects.Usage.'), 'Dedicated operation guidance.');
        end;
        Usage.Get(EntryNo);
        Assert.AreEqual(Original.Quantity, Usage.Quantity, 'Quantity unchanged.');
        Assert.AreEqual(Original.Type, Usage.Type, 'Type unchanged.');
        Assert.AreEqual(Original."No.", Usage."No.", 'Number unchanged.');
        Assert.AreEqual(Original.Date, Usage.Date, 'Date unchanged.');
        Assert.AreEqual(Original."Unit of Measure Code", Usage."Unit of Measure Code", 'Unit unchanged.');
        Assert.AreEqual(Original."Time Sheet No.", Usage."Time Sheet No.", 'Sheet unchanged.');
        Assert.AreEqual(Original."Time Sheet Line No.", Usage."Time Sheet Line No.", 'Line unchanged.');
        Assert.AreEqual(Original."Resource No.", Usage."Resource No.", 'Resource unchanged.');
        Assert.AreEqual(Status, Usage.Status, 'Status unchanged.');
    end;

    local procedure GenericWrite(EntryNo: Integer; Fields: JsonObject) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        PrimaryKey: JsonObject;
        Row: JsonObject;
        Rows: JsonArray;
        Request: JsonObject;
        ContentType: Text[100];
        RequestText: Text;
        ResponseText: Text;
    begin
        PrimaryKey.Add('EntryNo_', EntryNo);
        Row.Add('primaryKey', PrimaryKey);
        Row.Add('fields', Fields);
        Rows.Add(Row);
        Request.Add('tableId', Database::"TS Usage Line ori");
        Request.Add('data', Rows);
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.Execute("Message Type ori"::"Data.Records.Set", "Message Version ori"::"1.0", '', 'XUSAGE52', 'application/json', RequestContent, ResponseContent, ContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    [Test]
    procedure Scenario_AC04_StaleRejectAfterTransfer_PreservesJournal()
    var
        Usage: Record "TS Usage Line ori";
        JournalLine: Record "Item Journal Line";
        SheetNo: Code[20];
        EntryNo: Integer;
    begin
        // [GIVEN] Reject selected a Submitted entry, but an earlier decision already approved and transferred it.
        SheetNo := NewSheet(false);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
        Assert.AreEqual('Success', Text(Run("Message Type ori"::"Projects.Usage.Transfer", TransferRequest(SheetNo)), 'status'), 'Competing transfer succeeds.');
        // [WHEN] The delayed decision resumes inside the actual write runner, after manager preflight.
        AssertStaleDecisionRefused(SheetNo, EntryNo, 4);
        // [THEN] Both transferred state and its journal remain intact.
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Transferred, Usage.Status, 'Delayed rejection cannot overwrite Transferred.');
        Assert.IsTrue(JournalLine.Get(Usage."Journal Template Name", Usage."Journal Batch Name", Usage."Journal Line No."), 'Journal still exists.');
        Assert.AreEqual(Usage.Quantity, JournalLine.Quantity, 'Journal quantity unchanged.');
    end;

    [Test]
    procedure Scenario_AC03_StaleSubmitAfterApproval_Refused()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
    begin
        SheetNo := NewSheet(true);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
        AssertStaleDecisionRefused(SheetNo, EntryNo, 2);
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Approved, Usage.Status, 'Cannot resubmit approved usage.');
    end;

    [Test]
    procedure Scenario_AC04_StaleApproveAfterRejection_Refused()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
    begin
        SheetNo := NewSheet(false);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Rejected);
        AssertStaleDecisionRefused(SheetNo, EntryNo, 3);
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Rejected, Usage.Status, 'Cannot approve usage that was rejected meanwhile.');
    end;

    [Test]
    procedure Scenario_AC04_ChangedApprover_RefusedInRunner()
    var
        Header: Record "Time Sheet Header";
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
    begin
        SheetNo := NewSheet(false);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Header.Get(SheetNo);
        Header."Approver User ID" := 'XOTHER';
        Header.Modify();
        AssertStaleDecisionRefused(SheetNo, EntryNo, 3);
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Submitted, Usage.Status, 'Changed authorization prevents approval.');
    end;

    [Test]
    procedure Scenario_AC04_RelinkedSheet_RefusedInRunner()
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
    begin
        SheetNo := NewSheet(false);
        EntryNo := NewUsage(NewSheet(false), 'Item', NewItem(), Usage.Status::Submitted);
        AssertStaleDecisionRefused(SheetNo, EntryNo, 4);
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Submitted, Usage.Status, 'Cannot decide a line outside the selected sheet.');
    end;

    local procedure AssertStaleDecisionRefused(SheetNo: Code[20]; EntryNo: Integer; Operation: Integer)
    var
        Context: Codeunit "TS Usage Context ori";
        Params: JsonObject;
        Entries: JsonArray;
        Succeeded: Boolean;
    begin
        // Exercise the post-preflight transaction directly, deterministically reproducing a delayed decision.
        Entries.Add(EntryNo);
        Params.Add('timeSheetNo', SheetNo);
        Params.Add('entryNos', Entries);
        Params.Add('comment', 'X stale decision');
        Context.SetOperation(Operation, Params);
        Commit();
        Succeeded := Codeunit.Run(Codeunit::"TS Usage Runner ori");
        Context.Clear();
        Assert.IsFalse(Succeeded, 'The write transaction must reject stale state or authorization.');
    end;

    [Test]
    procedure Captions_1033_1039_AreTranslated()
    var
        Usage: Record "TS Usage Line ori";
        English: Text;
        Icelandic: Text;
        Previous: Integer;
    begin
        // [SCENARIO] The page and table captions exist in English and Icelandic.
        Previous := GlobalLanguage();
        GlobalLanguage(1033);
        English := Usage.TableCaption() + '|' + Usage.FieldCaption(Status) + '|' + Format(Usage.Status::Approved);
        GlobalLanguage(1039);
        Icelandic := Usage.TableCaption() + '|' + Usage.FieldCaption(Status) + '|' + Format(Usage.Status::Approved);
        GlobalLanguage(Previous);
        Assert.AreEqual('Time Sheet Usage Line|Status|Approved', English, 'English captions.');
        Assert.AreEqual('Notkunarlína tímaskýrslu|Staða|Samþykkt', Icelandic, 'Icelandic captions.');
    end;

    [Test]
    procedure Discovery_1033_1039_AllTypesDescribed()
    begin
        // [SCENARIO] AC12: every usage type has a description in English and Icelandic.
        AssertDescribed("Message Type ori"::"Projects.Usage.Register");
        AssertDescribed("Message Type ori"::"Projects.Usage.Submit");
        AssertDescribed("Message Type ori"::"Projects.Usage.Approve");
        AssertDescribed("Message Type ori"::"Projects.Usage.Reject");
        AssertDescribed("Message Type ori"::"Projects.Usage.Transfer");
        AssertDescribed("Message Type ori"::"Projects.Usage.Reverse");
        AssertDescribed("Message Type ori"::"Projects.Usage.List");
    end;

    [Test]
    procedure Scenario_272_AC03_Register_UnknownRecord_MatchesHelp()
    var
        Location: Record Location;
        Library: Codeunit "Projects Test Library ori";
        LibraryWarehouse: Codeunit "Library - Warehouse";
        Request: JsonObject;
        SheetNo: Code[20];
        ItemNo: Code[20];
    begin
        // Issue #272, AC01/AC03: each key the help names is returned by a real refusal.
        SheetNo := NewSheet(true);
        ItemNo := NewItem();
        Request := RegisterRequest(SheetNo, 10000, 'Item', ItemNo, 1);
        Request.Replace('timeSheetNo', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Usage.Register", Request, "Bifrost Error Code ori"::RecordNotFound, 'timeSheetNo');
        Request.Replace('timeSheetNo', SheetNo);
        Request.Replace('lineNo', 99000);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Usage.Register", Request, "Bifrost Error Code ori"::RecordNotFound, 'lineNo');
        Request.Replace('lineNo', 10000);
        Request.Replace('no', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Usage.Register", Request, "Bifrost Error Code ori"::RecordNotFound, 'no');
        Request.Replace('type', 'Resource');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Usage.Register", Request, "Bifrost Error Code ori"::RecordNotFound, 'no');
        Request.Replace('type', 'Item');
        Request.Replace('no', ItemNo);
        Request.Add('locationCode', 'X272NONE');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Usage.Register", Request, "Bifrost Error Code ori"::RecordNotFound, 'locationCode');
        LibraryWarehouse.CreateLocation(Location);
        Request.Replace('locationCode', Location.Code);
        Request.Add('binCode', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Usage.Register", Request, "Bifrost Error Code ori"::RecordNotFound, 'binCode');
    end;

    [Test]
    procedure Scenario_272_AC03_Decisions_UnknownRecord_MatchesHelp()
    var
        Usage: Record "TS Usage Line ori";
    begin
        // Issue #272, AC01/AC03: Submit, Approve and Reject; an entry of another sheet counts as not found.
        AssertDecisionHelp("Message Type ori"::"Projects.Usage.Submit", true, Usage.Status::Open);
        AssertDecisionHelp("Message Type ori"::"Projects.Usage.Approve", false, Usage.Status::Submitted);
        AssertDecisionHelp("Message Type ori"::"Projects.Usage.Reject", false, Usage.Status::Submitted);
    end;

    [Test]
    procedure Scenario_272_AC03_Transfer_UnknownRecord_MatchesHelp()
    var
        Usage: Record "TS Usage Line ori";
        Library: Codeunit "Projects Test Library ori";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        // Issue #272, AC01/AC03: sheet, entry and the journal keys of all three usage kinds.
        Request.Add('timeSheetNo', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Usage.Transfer", Request, "Bifrost Error Code ori"::RecordNotFound, 'timeSheetNo');
        Clear(Request);
        Request.Add('entryNos', UnknownEntryNos());
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Usage.Transfer", Request, "Bifrost Error Code ori"::RecordNotFound, 'entryNos');
        SheetNo := NewSheet(false);
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
        AssertJournalKeyHelp("Message Type ori"::"Projects.Usage.Transfer", TransferRequest(SheetNo), 'itemTemplate', 'itemBatch');
        SheetNo := NewSheet(false);
        NewUsage(SheetNo, 'Resource', NewResource(), Usage.Status::Approved);
        AssertJournalKeyHelp("Message Type ori"::"Projects.Usage.Transfer", TransferRequest(SheetNo), 'resourceTemplate', 'resourceBatch');
        SheetNo := NewSheet(false);
        SetLineJob(SheetNo, 'X272PROJECT', 'X100');
        NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
        AssertJournalKeyHelp("Message Type ori"::"Projects.Usage.Transfer", TransferRequest(SheetNo), 'jobTemplate', 'jobBatch');
    end;

    [Test]
    procedure Scenario_272_AC03_Reverse_UnknownRecord_MatchesHelp()
    var
        Usage: Record "TS Usage Line ori";
        Library: Codeunit "Projects Test Library ori";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        // Issue #272, AC01/AC03: Reverse also checks the journal when it creates a reversing line.
        Request.Add('entryNo', 2147483647);
        Library.AssertDocumentedRefusal("Message Type ori"::"Projects.Usage.Reverse", Request, "Bifrost Error Code ori"::RecordNotFound, 'entryNo');
        SheetNo := NewSheet(false);
        Request := TransferRequest(SheetNo);
        Request.Remove('timeSheetNo');
        Request.Add('entryNo', NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Posted));
        Request.Add('createJournalLine', true);
        AssertJournalKeyHelp("Message Type ori"::"Projects.Usage.Reverse", Request, 'itemTemplate', 'itemBatch');
    end;

    [Test]
    procedure Scenario_272_AC01_List_UnknownSheet_IsEmptyNotRefused()
    var
        Library: Codeunit "Projects Test Library ori";
        Request: JsonObject;
        Response: JsonObject;
        LanguageId: Integer;
    begin
        // Issue #272, AC01: List filters by sheet, so its help rightly has no RecordNotFound entry.
        Request.Add('timeSheetNo', 'X272UNKNOWN');
        foreach LanguageId in Library.SupportedLanguages() do begin
            Response := Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Usage.List", Request);
            Library.AssertStatus(Response, 'Success');
            Assert.AreEqual(0, Response.GetArray('lines').Count(), 'No line for an unknown sheet.');
        end;
    end;

    local procedure AssertDecisionHelp(MessageType: Enum "Message Type ori"; CallerIsOwner: Boolean; Status: Enum "TS Usage Status ori")
    var
        Library: Codeunit "Projects Test Library ori";
        Request: JsonObject;
        Entries: JsonArray;
    begin
        Request.Add('timeSheetNo', 'X272UNKNOWN');
        Library.AssertDocumentedRefusal(MessageType, Request, "Bifrost Error Code ori"::RecordNotFound, 'timeSheetNo');
        Request.Replace('timeSheetNo', NewSheet(CallerIsOwner));
        Request.Add('entryNos', UnknownEntryNos());
        Library.AssertDocumentedRefusal(MessageType, Request, "Bifrost Error Code ori"::RecordNotFound, 'entryNos');
        Entries.Add(NewUsage(NewSheet(CallerIsOwner), 'Item', NewItem(), Status));
        Request.Replace('entryNos', Entries);
        Library.AssertDocumentedRefusal(MessageType, Request, "Bifrost Error Code ori"::RecordNotFound, 'entryNos');
    end;

    // An unknown template and an unknown batch are both reported on the template key.
    local procedure AssertJournalKeyHelp(MessageType: Enum "Message Type ori"; Request: JsonObject; TemplateKey: Text; BatchKey: Text)
    var
        Library: Codeunit "Projects Test Library ori";
        TemplateName: Text;
    begin
        TemplateName := Request.GetText(TemplateKey);
        Request.Replace(TemplateKey, 'X272NONE');
        Library.AssertDocumentedRefusal(MessageType, Request, "Bifrost Error Code ori"::RecordNotFound, TemplateKey);
        Request.Replace(TemplateKey, TemplateName);
        Request.Replace(BatchKey, 'X272NONE');
        Library.AssertDocumentedRefusal(MessageType, Request, "Bifrost Error Code ori"::RecordNotFound, TemplateKey);
    end;

    local procedure UnknownEntryNos() Entries: JsonArray
    begin
        Entries.Add(2147483647);
    end;

    local procedure AssertDescribed(MessageType: Enum "Message Type ori")
    var
        Discovery: Interface "Msg Interface ori";
        English: Text;
        Icelandic: Text;
        Previous: Integer;
    begin
        Discovery := MessageType;
        Previous := GlobalLanguage();
        GlobalLanguage(1033);
        English := Discovery.GetDescription();
        GlobalLanguage(1039);
        Icelandic := Discovery.GetDescription();
        GlobalLanguage(Previous);
        Assert.AreNotEqual('', English, 'English description.');
        Assert.AreNotEqual('', Icelandic, 'Icelandic description.');
        Assert.AreNotEqual(English, Icelandic, 'The Icelandic description is translated.');
    end;

    local procedure IsFieldRestricted(FieldNumber: Integer; RestrictionName: Text): Boolean
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        FieldJson: JsonObject;
        FieldNumbers: JsonArray;
        Fields: JsonArray;
        Token: JsonToken;
    begin
        TempArgument.Init();
        TempArgument."Type" := TempArgument."Type"::"Help.Fields.Get";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        RequestJson.Add('tableId', Database::"TS Usage Line ori");
        FieldNumbers.Add(FieldNumber);
        RequestJson.Add('fieldNumbers', FieldNumbers);
        TempArgument.SetRequestJson(RequestJson);
        Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
        ResponseJson := TempArgument.GetResponseJson();
        ResponseJson.Get('result', Token);
        Fields := Token.AsArray();
        Fields.Get(0, Token);
        FieldJson := Token.AsObject();
        FieldJson.Get(RestrictionName, Token);
        exit(Token.AsValue().AsBoolean());
    end;

    local procedure Run(MessageType: Enum "Message Type ori"; RequestJson: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Mgt: Codeunit "TS Usage Mgt ori";
    begin
        // Called through the manager: the license check sits in ExecuteBifrostTask and is a licence-path check (NOT_RUN per PR).
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := MessageType;
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(RequestJson);
        Mgt.Execute(TempArgument, OperationOf(MessageType));
        exit(TempArgument.GetResponseJson());
    end;

    local procedure OperationOf(MessageType: Enum "Message Type ori"): Integer
    begin
        case MessageType of
            "Message Type ori"::"Projects.Usage.Register":
                exit(1);
            "Message Type ori"::"Projects.Usage.Submit":
                exit(2);
            "Message Type ori"::"Projects.Usage.Approve":
                exit(3);
            "Message Type ori"::"Projects.Usage.Reject":
                exit(4);
            "Message Type ori"::"Projects.Usage.Transfer":
                exit(5);
            "Message Type ori"::"Projects.Usage.Reverse":
                exit(6);
        end;
        exit(7);
    end;

    local procedure AssertRefusal(Response: JsonObject; ExpectedCode: Text; ExpectedParameter: Text)
    begin
        Assert.AreEqual('Error', Text(Response, 'status'), 'The call should be refused.');
        Assert.AreEqual(ExpectedCode, Text(Response, 'code'), 'Refusal code.');
        Assert.AreEqual(ExpectedParameter, Text(Response, 'parameter'), 'Refusal parameter.');
        Assert.AreNotEqual('', Text(Response, 'nextStep'), 'A next step is given.');
    end;

    // The caller owns the sheet but is not its approver.
    local procedure AssertApproverRefusalTexts(MessageType: Enum "Message Type ori")
    var
        Usage: Record "TS Usage Line ori";
        SheetNo: Code[20];
        EntryNo: Integer;
        Previous: Integer;
        Request: JsonObject;
        English: JsonObject;
        Icelandic: JsonObject;
    begin
        SheetNo := NewSheet(true);
        EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted);
        Request.Add('timeSheetNo', SheetNo);
        Previous := GlobalLanguage();
        GlobalLanguage(1033);
        English := Run(MessageType, Request);
        GlobalLanguage(1039);
        Icelandic := Run(MessageType, Request);
        GlobalLanguage(Previous);

        AssertRefusal(English, 'PermissionDenied', 'timeSheetNo');
        Assert.AreEqual('The caller is not the approver named on the time sheet.', Text(English, 'error'), 'English message.');
        Assert.AreEqual('Only the approver named on the time sheet can do this.', Text(English, 'nextStep'), 'English next step.');
        AssertRefusal(Icelandic, 'PermissionDenied', 'timeSheetNo');
        Assert.AreEqual('Kallandinn er ekki samþykktaraðilinn sem er nefndur á tímaskýrslunni.', Text(Icelandic, 'error'), 'Icelandic message.');
        Assert.AreEqual('Aðeins samþykktaraðilinn sem er nefndur á tímaskýrslunni getur gert þetta.', Text(Icelandic, 'nextStep'), 'Icelandic next step.');
        Usage.Get(EntryNo);
        Assert.AreEqual(Usage.Status::Submitted, Usage.Status, 'Unchanged.');
    end;

    local procedure Text(Response: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if not Response.Get(Name, Token) then
            exit('');
        if Token.IsValue() then
            exit(Token.AsValue().AsText());
    end;

    local procedure RegisterRequest(SheetNo: Code[20]; LineNo: Integer; TypeName: Text; No: Code[20]; Quantity: Decimal) Request: JsonObject
    begin
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('lineNo', LineNo);
        Request.Add('type', TypeName);
        Request.Add('no', No);
        Request.Add('date', Format(WorkDate(), 0, 9));
        Request.Add('quantity', Quantity);
    end;

    local procedure TransferRequest(SheetNo: Code[20]) Request: JsonObject
    var
        ItemTemplate: Record "Item Journal Template";
        ItemBatch: Record "Item Journal Batch";
        ResTemplate: Record "Res. Journal Template";
        ResBatch: Record "Res. Journal Batch";
        JobTemplate: Record "Job Journal Template";
        JobBatch: Record "Job Journal Batch";
    begin
        LibraryInventory.CreateItemJournalTemplate(ItemTemplate);
        LibraryInventory.CreateItemJournalBatch(ItemBatch, ItemTemplate.Name);
        ResTemplate.Init();
        ResTemplate.Name := CopyStr('TU' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 10);
        ResTemplate.Insert();
        ResBatch.Init();
        ResBatch."Journal Template Name" := ResTemplate.Name;
        ResBatch.Name := 'B1';
        ResBatch.Insert();
        LibraryJob.CreateJobJournalTemplate(JobTemplate);
        LibraryJob.CreateJobJournalBatch(JobTemplate.Name, JobBatch);
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('itemTemplate', ItemTemplate.Name);
        Request.Add('itemBatch', ItemBatch.Name);
        Request.Add('resourceTemplate', ResTemplate.Name);
        Request.Add('resourceBatch', ResBatch.Name);
        Request.Add('jobTemplate', JobTemplate.Name);
        Request.Add('jobBatch', JobBatch.Name);
    end;

    local procedure NewItem(): Code[20]
    var
        Item: Record Item;
    begin
        LibraryInventory.CreateItem(Item);
        exit(Item."No.");
    end;

    local procedure NewResource(): Code[20]
    var
        Resource: Record Resource;
    begin
        LibraryResource.CreateResourceNew(Resource);
        exit(Resource."No.");
    end;

    // The sheet belongs to the caller (owner) or is approved by the caller (approver); never both.
    local procedure NewSheet(CallerIsOwner: Boolean): Code[20]
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
    begin
        Header.Init();
        Header."No." := CopyStr('XU52' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Header."No."));
        Header."Resource No." := NewResource();
        Header."Starting Date" := WorkDate();
        Header."Ending Date" := WorkDate() + 6;
        if CallerIsOwner then begin
            Header."Owner User ID" := CopyStr(UserId(), 1, MaxStrLen(Header."Owner User ID"));
            Header."Approver User ID" := 'XAPPROVER';
        end else begin
            Header."Owner User ID" := 'XOWNER';
            Header."Approver User ID" := CopyStr(UserId(), 1, MaxStrLen(Header."Approver User ID"));
        end;
        Header.Insert(false);
        Line.Init();
        Line."Time Sheet No." := Header."No.";
        Line."Line No." := 10000;
        Line."Time Sheet Starting Date" := Header."Starting Date";
        Line.Type := Line.Type::Resource;
        Line.Insert(false);
        exit(Header."No.");
    end;

    local procedure NewSelfApprovedSheet(): Code[20]
    var
        Header: Record "Time Sheet Header";
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(true);
        Header.Get(SheetNo);
        Header."Approver User ID" := Header."Owner User ID";
        Header.Modify(false);
        exit(SheetNo);
    end;

    local procedure SetLineJob(SheetNo: Code[20]; JobNo: Code[20]; TaskNo: Code[20])
    var
        Line: Record "Time Sheet Line";
    begin
        Line.Get(SheetNo, 10000);
        Line."Job No." := JobNo;
        Line."Job Task No." := TaskNo;
        Line.Modify(false);
    end;

    local procedure NewUsage(SheetNo: Code[20]; TypeName: Text; No: Code[20]; Status: Enum "TS Usage Status ori"): Integer
    var
        Header: Record "Time Sheet Header";
        Usage: Record "TS Usage Line ori";
    begin
        Header.Get(SheetNo);
        Usage.Init();
        Usage."Time Sheet No." := SheetNo;
        Usage."Time Sheet Line No." := 10000;
        Usage."Resource No." := Header."Resource No.";
        if TypeName = 'Item' then
            Usage.Type := Usage.Type::Item
        else
            Usage.Type := Usage.Type::Resource;
        Usage."No." := No;
        Usage.Date := WorkDate();
        Usage.Quantity := 2;
        Usage.Status := Status;
        Usage.Insert();
        exit(Usage."Entry No.");
    end;

    local procedure LastItemLedgerEntryNo(): Integer
    var
        ItemLedgerEntry: Record "Item Ledger Entry";
    begin
        if ItemLedgerEntry.FindLast() then
            exit(ItemLedgerEntry."Entry No.");
    end;

    [Test]
    procedure Scenario_283_AC3_UsageAnswersAreInHelp()
    var
        Usage: Record "TS Usage Line ori";
        Library: Codeunit "Projects Test Library ori";
        Types: List of [Enum "Message Type ori"];
        MessageType: Enum "Message Type ori";
        Request: JsonObject;
        SheetNo: Code[20];
        EntryNo: Integer;
        LanguageId: Integer;
    begin
        // [SCENARIO] #283: every code of the table and every success field of the usage types is in the help, in 1033 and 1039.
        Types.AddRange("Message Type ori"::"Projects.Usage.Register", "Message Type ori"::"Projects.Usage.Submit", "Message Type ori"::"Projects.Usage.Approve",
            "Message Type ori"::"Projects.Usage.Reject", "Message Type ori"::"Projects.Usage.Transfer", "Message Type ori"::"Projects.Usage.Reverse",
            "Message Type ori"::"Projects.Usage.List");
        Request.Add('x283', true);
        foreach MessageType in Types do begin
            Library.AssertErrorHelpOncePerCode(MessageType);
            Library.AssertCallInHelp(MessageType, Request, 'UnknownParameter');
        end;
        foreach LanguageId in Library.SupportedLanguages() do begin
            SheetNo := NewSheet(true);
            NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Open);
            Clear(Request);
            Request.Add('timeSheetNo', SheetNo);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Usage.Submit", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Usage.Submit", Request), '');
            // Two lines: a page with more to read, then the last page.
            NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Open);
            Request.Add('take', 1);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Usage.List", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Usage.List", Request), '');
            Request.Add('skip', 1);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Usage.List", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Usage.List", Request), '');
            Clear(Request);
            Request.Add('timeSheetNo', SheetNo);
            Request.Add('entryNos', EntryArray(NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved)));
            Library.AssertCallInHelp("Message Type ori"::"Projects.Usage.Submit", Request, 'PreconditionFailed');

            SheetNo := NewSheet(false);
            Clear(Request);
            Request.Add('timeSheetNo', SheetNo);
            Request.Add('entryNos', EntryArray(NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted)));
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Usage.Approve", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Usage.Approve", Request), '');
            Request.Replace('entryNos', EntryArray(NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted)));
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Usage.Reject", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Usage.Reject", Request), '');
            Request.Replace('entryNos', EntryArray(NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Open)));
            Library.AssertCallInHelp("Message Type ori"::"Projects.Usage.Reject", Request, 'PreconditionFailed');

            EntryNo := NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Posted);
            Request := TransferRequest(SheetNo);
            Request.Remove('timeSheetNo');
            Request.Add('entryNo', EntryNo);
            Request.Add('createJournalLine', true);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Usage.Reverse", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Usage.Reverse", Request), '');
            Library.AssertCallInHelp("Message Type ori"::"Projects.Usage.Reverse", Request, 'PreconditionFailed');

            SheetNo := NewSheet(false);
            NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Usage.Transfer", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Usage.Transfer", TransferRequest(SheetNo)), '');
            SheetNo := NewSheet(true);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Usage.Register", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Usage.Register", RegisterRequest(SheetNo, 10000, 'Item', NewItem(), 1)), '');
        end;
    end;

    local procedure EntryArray(EntryNo: Integer) Entries: JsonArray
    begin
        Entries.Add(EntryNo);
    end;

    /// <summary>Issue #344 AC1, AC2 and AC4: the time sheet usage examples run and match the answers.</summary>
    [Test]
    procedure Issue344_AC2_UsageExamplesRun()
    var
        Usage: Record "TS Usage Line ori";
        Library: Codeunit "Projects Test Library ori";
        Data: JsonObject;
        Journal: JsonObject;
        SheetNo: Code[20];
        LanguageId: Integer;
    begin
        foreach LanguageId in Library.SupportedLanguages() do begin
            // [GIVEN] Other records hold the numbers in the examples.
            Library.OccupyExampleNumbers();
            // [GIVEN] The caller owns a sheet of the week in the example, with one item line.
            Data := Library.ExampleData("Message Type ori"::"Projects.Usage.Register");
            SheetNo := NewSheet(true);
            MoveSheetTo(SheetNo, Data.GetDate('date'));
            // [WHEN] The examples are sent with its numbers. [THEN] They succeed with the answers the help shows.
            Data.Replace('timeSheetNo', SheetNo);
            Data.Replace('no', NewItem());
            Library.AssertExampleRuns(LanguageId, "Message Type ori"::"Projects.Usage.Register", Data);
            Usage.SetRange("Time Sheet No.", SheetNo);
            Usage.FindLast();
            RunDecisionExample(LanguageId, "Message Type ori"::"Projects.Usage.Submit", SheetNo, Usage."Entry No.");
            Data := Library.ExampleData("Message Type ori"::"Projects.Usage.List");
            Data.Replace('timeSheetNo', SheetNo);
            Library.AssertExampleRuns(LanguageId, "Message Type ori"::"Projects.Usage.List", Data);

            // [GIVEN] The caller approves another sheet.
            SheetNo := NewSheet(false);
            RunDecisionExample(LanguageId, "Message Type ori"::"Projects.Usage.Approve", SheetNo, NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted));
            RunDecisionExample(LanguageId, "Message Type ori"::"Projects.Usage.Reject", SheetNo, NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Submitted));
            Journal := TransferRequest(SheetNo);
            Data := Library.ExampleData("Message Type ori"::"Projects.Usage.Transfer");
            Data.Replace('timeSheetNo', SheetNo);
            Data.Replace('entryNos', EntryArray(NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Approved)));
            Data.Replace('itemTemplate', Journal.GetText('itemTemplate'));
            Data.Replace('itemBatch', Journal.GetText('itemBatch'));
            Library.AssertExampleRuns(LanguageId, "Message Type ori"::"Projects.Usage.Transfer", Data);
            Data := Library.ExampleData("Message Type ori"::"Projects.Usage.Reverse");
            Data.Replace('entryNo', NewUsage(SheetNo, 'Item', NewItem(), Usage.Status::Posted));
            Data.Replace('itemTemplate', Journal.GetText('itemTemplate'));
            Data.Replace('itemBatch', Journal.GetText('itemBatch'));
            Library.AssertExampleRuns(LanguageId, "Message Type ori"::"Projects.Usage.Reverse", Data);
        end;
    end;

    local procedure RunDecisionExample(LanguageId: Integer; MessageType: Enum "Message Type ori"; SheetNo: Code[20]; EntryNo: Integer)
    var
        Library: Codeunit "Projects Test Library ori";
        Data: JsonObject;
    begin
        Data := Library.ExampleData(MessageType);
        Data.Replace('timeSheetNo', SheetNo);
        Data.Replace('entryNos', EntryArray(EntryNo));
        Library.AssertExampleRuns(LanguageId, MessageType, Data);
    end;

    local procedure MoveSheetTo(SheetNo: Code[20]; Day: Date)
    var
        Header: Record "Time Sheet Header";
    begin
        Header.Get(SheetNo);
        Header."Starting Date" := CalcDate('<-CW>', Day);
        Header."Ending Date" := Header."Starting Date" + 6;
        Header.Modify(false);
    end;
}
