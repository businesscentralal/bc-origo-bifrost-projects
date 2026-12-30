namespace Origo.Bifrost.Projects.Test;

using Microsoft.Finance.GeneralLedger.Preview;
using Microsoft.Foundation.AuditCodes;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Posting;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.Posting;
using Microsoft.Projects.Resources.Journal;
using Microsoft.Projects.Resources.Ledger;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>Time Sheet Usage Status Changed: one event for each change of a usage line, and none in a preview or without a change (#270).</summary>
codeunit 95002 "Proj. Usage Event Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "Proj. Event Fixture ori";
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        SqlTok: Label '%1 statements for %2 lines.', Locked = true, Comment = '%1 = statements, %2 = lines';

    [Test]
    procedure Issue270_AC2_RegisterReportsNewLineWithProject()
    var
        Listener: Codeunit "Proj. Event Listener ori";
        Response: JsonObject;
        ProjectNo: Code[20];
        TaskNo: Code[20];
        SheetNo: Code[20];
        Index: Integer;
    begin
        SheetNo := Fixture.NewSheet(ProjectNo, TaskNo);
        BindSubscription(Listener);
        Response := Fixture.Send("Message Type ori"::"Projects.Usage.Register", Fixture.RegisterRequest(SheetNo, 10000, Fixture.NewResource()));
        Assert.AreEqual('>Open', Listener.Trace(UsageEventType(), EntryNoOf(Response)), 'A new line is one change from empty to Open.');
        Assert.AreEqual(1, Listener.Total(), 'Nothing else is reported.');
        Index := Listener.Positions(UsageEventType(), EntryNoOf(Response)).Get(1);
        Assert.IsTrue(Listener.WasWritten(Index), 'The line is written before the event, in the same transaction.');
        Assert.AreEqual(ProjectNo, Listener.ValuesOf(Index).GetText('projectNo'), 'Project of the sheet line.');
        Assert.AreEqual(TaskNo, Listener.ValuesOf(Index).GetText('taskNo'), 'Task of the sheet line.');

        // A sheet line that is not for a project gives empty numbers, and the values are still there.
        Response := Fixture.Send("Message Type ori"::"Projects.Usage.Register", Fixture.RegisterRequest(SheetNo, 20000, Fixture.NewResource()));
        Index := Listener.Positions(UsageEventType(), EntryNoOf(Response)).Get(1);
        Assert.AreEqual('', Listener.ValuesOf(Index).GetText('projectNo'), 'No project.');
        Assert.AreEqual('', Listener.ValuesOf(Index).GetText('taskNo'), 'No task.');

        // A refused request reports nothing.
        Fixture.SendRefused("Message Type ori"::"Projects.Usage.Register", Fixture.RegisterRequest(SheetNo, 30000, Fixture.NewResource()));
        Assert.AreEqual(2, Listener.Total(), 'A refused request gives no event.');
    end;

    [Test]
    procedure Issue270_AC2_AC3_EachChangeOnceAndFilterFindsApproved()
    var
        ItemJournalLine: Record "Item Journal Line";
        Usage: Record "TS Usage Line ori";
        Listener: Codeunit "Proj. Event Listener ori";
        Request: JsonObject;
        EntryNos: List of [Integer];
        Found: List of [Integer];
        ApprovedView: Text;
        ProjectNo: Code[20];
        TaskNo: Code[20];
        SheetNo: Code[20];
        EntryNo: Integer;
        Index: Integer;
    begin
        SheetNo := Fixture.NewSheet(ProjectNo, TaskNo);
        for Index := 1 to 3 do begin
            Usage := Fixture.NewUsage(SheetNo, 20000, Usage.Type::Item, Fixture.NewItem(), Usage.Status::Open);
            EntryNos.Add(Usage."Entry No.");
        end;
        Request := Fixture.EntryRequest(SheetNo, EntryNos);
        BindSubscription(Listener);
        // [WHEN] Three lines are submitted and approved in one call each, transferred, and one journal line is deleted.
        Fixture.Send("Message Type ori"::"Projects.Usage.Submit", Request);
        Assert.AreEqual(3, Listener.Total(), 'One event for each submitted line.');
        Fixture.Send("Message Type ori"::"Projects.Usage.Approve", Request);
        Assert.AreEqual(6, Listener.Total(), 'One event for each approved line.');
        Fixture.Send("Message Type ori"::"Projects.Usage.Transfer", Fixture.TransferRequest(SheetNo));
        Assert.AreEqual(9, Listener.Total(), 'One event for each transferred line.');
        foreach EntryNo in EntryNos do
            Assert.AreEqual('Open>Submitted,Submitted>Approved,Approved>Transferred', Listener.Trace(UsageEventType(), EntryNo), 'Every change once, in order.');
        Usage.Get(EntryNo);
        ItemJournalLine.Get(Usage."Journal Template Name", Usage."Journal Batch Name", Usage."Journal Line No.");
        ItemJournalLine.Delete(true);
        // [THEN] The usage goes back to Approved, once.
        Assert.AreEqual('Open>Submitted,Submitted>Approved,Approved>Transferred,Transferred>Approved', Listener.Trace(UsageEventType(), EntryNo), 'A deleted journal line.');
        Assert.AreEqual(10, Listener.Total(), 'Only that line is reported.');
        // [THEN] A filter on Approved fits the record as it was at each event, not as it is now.
        Usage.Reset();
        Usage.SetRange(Status, Usage.Status::Approved);
        ApprovedView := Usage.GetView(false);
        Found := Listener.Positions(UsageEventType(), EntryNo);
        Assert.IsFalse(Listener.Matches(Found.Get(1), ApprovedView), 'Submitted.');
        Assert.IsTrue(Listener.Matches(Found.Get(2), ApprovedView), 'Approved.');
        Assert.IsFalse(Listener.Matches(Found.Get(3), ApprovedView), 'Transferred.');
        Assert.IsTrue(Listener.Matches(Found.Get(4), ApprovedView), 'Approved again.');
        foreach Index in Found do
            Assert.IsTrue(Listener.WasWritten(Index), 'Written before the event.');
        // [THEN] A repeated approval changes nothing and reports nothing.
        Fixture.SendRefused("Message Type ori"::"Projects.Usage.Approve", Fixture.EntryRequest(SheetNo, EntryNos));
        Assert.AreEqual(10, Listener.Total(), 'A refused decision gives no event.');
    end;

    [Test]
    procedure Issue270_AC2_RejectAndSubmitAgain()
    var
        Usage: Record "TS Usage Line ori";
        Listener: Codeunit "Proj. Event Listener ori";
        Request: JsonObject;
        EntryNos: List of [Integer];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        SheetNo: Code[20];
    begin
        SheetNo := Fixture.NewSheet(ProjectNo, TaskNo);
        Usage := Fixture.NewUsage(SheetNo, 10000, Usage.Type::Resource, Fixture.NewResource(), Usage.Status::Submitted);
        EntryNos.Add(Usage."Entry No.");
        Request := Fixture.EntryRequest(SheetNo, EntryNos);
        BindSubscription(Listener);
        Request.Add('comment', 'X270 wrong day');
        Fixture.Send("Message Type ori"::"Projects.Usage.Reject", Request);
        Request.Remove('comment');
        Fixture.Send("Message Type ori"::"Projects.Usage.Submit", Request);
        Assert.AreEqual('Submitted>Rejected,Rejected>Submitted', Listener.Trace(UsageEventType(), Usage."Entry No."), 'Reject and submit again.');
        Assert.AreEqual(2, Listener.Total(), 'Nothing else is reported.');
    end;

    [Test]
    procedure Issue270_AC2_PostingItemJournalReportsPosted()
    var
        Usage: Record "TS Usage Line ori";
        Listener: Codeunit "Proj. Event Listener ori";
    begin
        TransferredUsage(Usage, 20000, Usage.Type::Item);
        BindSubscription(Listener);
        LibraryInventory.PostItemJournalLine(Usage."Journal Template Name", Usage."Journal Batch Name");
        AssertPostedOnce(Usage, Listener);
    end;

    [Test]
    procedure Issue270_AC2_PostingResourceJournalReportsPosted()
    var
        Usage: Record "TS Usage Line ori";
        ResJournalLine: Record "Res. Journal Line";
        Listener: Codeunit "Proj. Event Listener ori";
    begin
        TransferredUsage(Usage, 20000, Usage.Type::Resource);
        ResJournalLine.SetRange("Journal Template Name", Usage."Journal Template Name");
        ResJournalLine.SetRange("Journal Batch Name", Usage."Journal Batch Name");
        ResJournalLine.FindFirst();
        BindSubscription(Listener);
        // The batch deletes the posted journal line, which must not report the usage again.
        Codeunit.Run(Codeunit::"Res. Jnl.-Post Batch", ResJournalLine);
        AssertPostedOnce(Usage, Listener);
    end;

    [Test]
    procedure Issue270_AC2_PostingProjectJournalReportsPosted()
    var
        Usage: Record "TS Usage Line ori";
        JobJournalLine: Record "Job Journal Line";
        Listener: Codeunit "Proj. Event Listener ori";
        ProjectNo: Code[20];
        Index: Integer;
    begin
        // An item on a project gives an item ledger entry and a project ledger entry, but one event.
        TransferredUsage(Usage, 10000, Usage.Type::Item);
        JobJournalLine.SetRange("Journal Template Name", Usage."Journal Template Name");
        JobJournalLine.SetRange("Journal Batch Name", Usage."Journal Batch Name");
        JobJournalLine.FindFirst();
        ProjectNo := JobJournalLine."Job No.";
        BindSubscription(Listener);
        Codeunit.Run(Codeunit::"Job Jnl.-Post Batch", JobJournalLine);
        AssertPostedOnce(Usage, Listener);
        Index := Listener.Positions(UsageEventType(), Usage."Entry No.").Get(1);
        Assert.AreEqual(ProjectNo, Listener.ValuesOf(Index).GetText('projectNo'), 'Project.');
    end;

    [Test]
    procedure Issue270_AC4_ItemJournalPreviewGivesNoEvent()
    var
        Usage: Record "TS Usage Line ori";
        ItemJournalLine: Record "Item Journal Line";
        ItemJnlPost: Codeunit "Item Jnl.-Post";
        Listener: Codeunit "Proj. Event Listener ori";
        PreviewPage: TestPage "G/L Posting Preview";
    begin
        TransferredUsage(Usage, 20000, Usage.Type::Item);
        ItemJournalLine.Get(Usage."Journal Template Name", Usage."Journal Batch Name", Usage."Journal Line No.");
        Commit();
        BindSubscription(Listener);
        PreviewPage.Trap();
        asserterror ItemJnlPost.Preview(ItemJournalLine);
        Assert.ExpectedError('');
        PreviewPage.Close();
        AssertPreview(Usage, Listener);
    end;

    [Test]
    procedure Issue270_AC4_ProjectJournalPreviewGivesNoEvent()
    var
        Usage: Record "TS Usage Line ori";
        JobJournalLine: Record "Job Journal Line";
        JobJnlPost: Codeunit "Job Jnl.-Post";
        GenJnlPostPreview: Codeunit "Gen. Jnl.-Post Preview";
        Listener: Codeunit "Proj. Event Listener ori";
        PreviewPage: TestPage "G/L Posting Preview";
    begin
        TransferredUsage(Usage, 10000, Usage.Type::Item);
        JobJournalLine.Get(Usage."Journal Template Name", Usage."Journal Batch Name", Usage."Journal Line No.");
        Commit();
        BindSubscription(Listener);
        PreviewPage.Trap();
        BindSubscription(JobJnlPost);
        asserterror GenJnlPostPreview.Preview(JobJnlPost, JobJournalLine);
        Assert.ExpectedError('');
        PreviewPage.Close();
        AssertPreview(Usage, Listener);
    end;

    [Test]
    procedure Issue270_AC4_TemporaryLedgerEntriesChangeNothing()
    var
        Usage: Record "TS Usage Line ori";
        TempItemLedgerEntry: Record "Item Ledger Entry" temporary;
        TempResLedgerEntry: Record "Res. Ledger Entry" temporary;
        TempJobLedgerEntry: Record "Job Ledger Entry" temporary;
        Listener: Codeunit "Proj. Event Listener ori";
    begin
        TransferredUsage(Usage, 20000, Usage.Type::Item);
        BindSubscription(Listener);
        TempItemLedgerEntry."Document No." := Usage."Document No.";
        TempItemLedgerEntry.Insert(false);
        TempResLedgerEntry."Document No." := Usage."Document No.";
        TempResLedgerEntry.Insert(false);
        TempJobLedgerEntry."Document No." := Usage."Document No.";
        TempJobLedgerEntry.Insert(false);
        Usage.Get(Usage."Entry No.");
        Assert.AreEqual(Usage.Status::Transferred, Usage.Status, 'A temporary entry is not a posting.');
        Assert.AreEqual(0, Listener.Total(), 'No change, no event.');
    end;

    [Test]
    procedure Issue270_AC2_ReversalKeepsStatusAndGivesNoEvent()
    var
        Usage: Record "TS Usage Line ori";
        Listener: Codeunit "Proj. Event Listener ori";
        Request: JsonObject;
        ProjectNo: Code[20];
        TaskNo: Code[20];
        SheetNo: Code[20];
    begin
        SheetNo := Fixture.NewSheet(ProjectNo, TaskNo);
        Usage := Fixture.NewUsage(SheetNo, 20000, Usage.Type::Item, Fixture.NewItem(), Usage.Status::Posted);
        Request.Add('entryNo', Usage."Entry No.");
        Request.Add('createJournalLine', true);
        Fixture.AddJournals(Request);
        BindSubscription(Listener);
        Fixture.Send("Message Type ori"::"Projects.Usage.Reverse", Request);
        Usage.Get(Usage."Entry No.");
        Assert.IsTrue(Usage.Reversed, 'Reversed.');
        Assert.AreEqual(Usage.Status::Posted, Usage.Status, 'The status stays Posted.');
        Assert.AreEqual(0, Listener.Total(), 'An unchanged status gives no event.');
    end;

    [Test]
    procedure Issue270_AC4_RolledBackTransferTakesListenerWorkWithIt()
    var
        Item: Record Item;
        ReasonCode: Record "Reason Code";
        Usage: Record "TS Usage Line ori";
        Listener: Codeunit "Proj. Event Listener ori";
        ProjectNo: Code[20];
        TaskNo: Code[20];
        SheetNo: Code[20];
        Marker: Code[10];
        FirstNo: Integer;
    begin
        // [GIVEN] Two approved lines, the second for a blocked item, and a listener that writes a row.
        SheetNo := Fixture.NewSheet(ProjectNo, TaskNo);
        Usage := Fixture.NewUsage(SheetNo, 20000, Usage.Type::Item, Fixture.NewItem(), Usage.Status::Approved);
        FirstNo := Usage."Entry No.";
        Usage := Fixture.NewUsage(SheetNo, 20000, Usage.Type::Item, Fixture.NewItem(), Usage.Status::Approved);
        Item.Get(Usage."No.");
        Item.Blocked := true;
        Item.Modify(false);
        Marker := CopyStr('X' + Fixture.Unique(), 1, MaxStrLen(Marker));
        Listener.WriteReasonCode(Marker);
        BindSubscription(Listener);
        // [WHEN] The transfer fails at the second line.
        Fixture.SendRefused("Message Type ori"::"Projects.Usage.Transfer", Fixture.TransferRequest(SheetNo));
        // [THEN] The first line was reported, and the row of the listener is gone together with the change.
        Assert.AreEqual('Approved>Transferred', Listener.Trace(UsageEventType(), FirstNo), 'Reported before the failure.');
        Assert.IsFalse(ReasonCode.Get(Marker), 'The work of the listener is rolled back.');
        Usage.Get(FirstNo);
        Assert.AreEqual(Usage.Status::Approved, Usage.Status, 'The change is rolled back.');
        // [THEN] Without the blocked item the same listener keeps its row.
        Item.Get(Item."No.");
        Item.Blocked := false;
        Item.Modify(false);
        Fixture.Send("Message Type ori"::"Projects.Usage.Transfer", Fixture.TransferRequest(SheetNo));
        Assert.IsTrue(ReasonCode.Get(Marker), 'The work of the listener is saved with the change.');
    end;

    [Test]
    procedure Issue270_AC4_UncontainedListenerErrorRollsBackTheCall()
    var
        Usage: Record "TS Usage Line ori";
        Listener: Codeunit "Proj. Event Listener ori";
        ProjectNo: Code[20];
        TaskNo: Code[20];
        SheetNo: Code[20];
    begin
        // Containing failures is the duty of the listener. This is what docs/projects.md says about one that does not.
        SheetNo := Fixture.NewSheet(ProjectNo, TaskNo);
        Listener.FailWith('X270 listener failed');
        BindSubscription(Listener);
        Fixture.SendRefused("Message Type ori"::"Projects.Usage.Register", Fixture.RegisterRequest(SheetNo, 10000, Fixture.NewResource()));
        Assert.AreEqual(1, Listener.Total(), 'The listener was called.');
        Usage.SetRange("Time Sheet No.", SheetNo);
        Assert.IsTrue(Usage.IsEmpty(), 'The new line is rolled back.');
        // [THEN] Without a listener the same request works.
        UnbindSubscription(Listener);
        Fixture.Send("Message Type ori"::"Projects.Usage.Register", Fixture.RegisterRequest(SheetNo, 10000, Fixture.NewResource()));
        Assert.AreEqual(1, Usage.Count(), 'The line is written without a listener.');
    end;

    [Test]
    procedure Issue270_Rule4_ReportingCostsOneReadForEachLine()
    var
        Line: Record "Time Sheet Line";
        ArchivedLine: Record "Time Sheet Line Archive";
        Usage: Record "TS Usage Line ori";
        ProjectsEvents: Codeunit "Projects Events ori";
        SheetNo: Code[20];
        Index: Integer;
        Statements: BigInteger;
    begin
        SheetNo := CopyStr('X270' + Fixture.Unique(), 1, MaxStrLen(SheetNo));
        for Index := 1 to 11 do begin
            Line."Time Sheet No." := SheetNo;
            Line."Line No." := Index;
            Line.Insert(false);
            ArchivedLine."Time Sheet No." := SheetNo;
            ArchivedLine."Line No." := 100 + Index;
            ArchivedLine.Insert(false);
        end;
        Usage."Time Sheet No." := SheetNo;
        Usage.Status := Usage.Status::Approved;
        // Empty the cache, then run the code once: loading it and the first read after SelectLatestVersion are not a cost of each line.
        SelectLatestVersion();
        Usage."Time Sheet Line No." := 11;
        ProjectsEvents.ReportUsageChange(Usage, Usage.Status::Submitted);
        Statements := SessionInformation.SqlStatementsExecuted();
        for Index := 1 to 10 do begin
            Usage."Time Sheet Line No." := Index;
            ProjectsEvents.ReportUsageChange(Usage, Usage.Status::Submitted);
        end;
        Statements := SessionInformation.SqlStatementsExecuted() - Statements;
        Assert.IsTrue(Statements <= 10, 'Open time sheet: ' + StrSubstNo(SqlTok, Statements, 10));

        SelectLatestVersion();
        Usage."Time Sheet Line No." := 111;
        ProjectsEvents.ReportUsageChange(Usage, Usage.Status::Submitted);
        Statements := SessionInformation.SqlStatementsExecuted();
        for Index := 1 to 10 do begin
            Usage."Time Sheet Line No." := 100 + Index;
            ProjectsEvents.ReportUsageChange(Usage, Usage.Status::Submitted);
        end;
        Statements := SessionInformation.SqlStatementsExecuted() - Statements;
        Assert.IsTrue(Statements <= 20, 'Archived time sheet: ' + StrSubstNo(SqlTok, Statements, 10));

        // An unchanged status is not even looked up.
        Statements := SessionInformation.SqlStatementsExecuted();
        ProjectsEvents.ReportUsageChange(Usage, Usage.Status::Approved);
        Assert.AreEqual(0, SessionInformation.SqlStatementsExecuted() - Statements, 'No change, no read.');
    end;

    [Test]
    procedure Issue270_ProjectFromArchiveOrEmpty()
    var
        ArchivedLine: Record "Time Sheet Line Archive";
        Usage: Record "TS Usage Line ori";
        ProjectsEvents: Codeunit "Projects Events ori";
        Listener: Codeunit "Proj. Event Listener ori";
    begin
        Usage."Entry No." := 1;
        Usage."Time Sheet No." := CopyStr('X270' + Fixture.Unique(), 1, MaxStrLen(Usage."Time Sheet No."));
        Usage."Time Sheet Line No." := 10000;
        Usage.Status := Usage.Status::Posted;
        BindSubscription(Listener);
        // [WHEN] The sheet line does not exist at all.
        ProjectsEvents.ReportUsageChange(Usage, Usage.Status::Transferred);
        Assert.AreEqual('', Listener.ValuesOf(1).GetText('projectNo'), 'Empty project, no error.');
        Assert.AreEqual('', Listener.ValuesOf(1).GetText('taskNo'), 'Empty task, no error.');
        // [WHEN] The sheet is archived.
        ArchivedLine."Time Sheet No." := Usage."Time Sheet No.";
        ArchivedLine."Line No." := 10000;
        ArchivedLine."Job No." := 'X270ARCH';
        ArchivedLine."Job Task No." := 'X270TASK';
        ArchivedLine.Insert(false);
        ProjectsEvents.ReportUsageChange(Usage, Usage.Status::Transferred);
        Assert.AreEqual('X270ARCH', Listener.ValuesOf(2).GetText('projectNo'), 'Project from the archive.');
        Assert.AreEqual('X270TASK', Listener.ValuesOf(2).GetText('taskNo'), 'Task from the archive.');
        // [WHEN] The status is the same as before.
        ProjectsEvents.ReportUsageChange(Usage, Usage.Status::Posted);
        Assert.AreEqual(2, Listener.Total(), 'An unchanged status gives no event.');
    end;

    local procedure UsageEventType(): Enum "Bifrost Event Type ori"
    begin
        exit("Bifrost Event Type ori"::"TS Usage Status Changed ori");
    end;

    local procedure EntryNoOf(Response: JsonObject): Integer
    var
        Line: JsonToken;
    begin
        Response.GetArray('lines').Get(0, Line);
        exit(Line.AsObject().GetInteger('entryNo'));
    end;

    /// <summary>One usage line that is transferred to its journal. Items have stock.</summary>
    local procedure TransferredUsage(var Usage: Record "TS Usage Line ori"; LineNo: Integer; UsageType: Enum "TS Usage Type ori")
    var
        ProjectNo: Code[20];
        TaskNo: Code[20];
        SheetNo: Code[20];
        No: Code[20];
    begin
        SheetNo := Fixture.NewSheet(ProjectNo, TaskNo);
        if UsageType = UsageType::Item then begin
            No := Fixture.NewItem();
            Fixture.PostStock(No);
        end else
            No := Fixture.NewResource();
        Usage := Fixture.NewUsage(SheetNo, LineNo, UsageType, No, Usage.Status::Approved);
        Fixture.Send("Message Type ori"::"Projects.Usage.Transfer", Fixture.TransferRequest(SheetNo));
        Usage.Get(Usage."Entry No.");
        Usage.TestField(Status, Usage.Status::Transferred);
    end;

    local procedure AssertPostedOnce(var Usage: Record "TS Usage Line ori"; var Listener: Codeunit "Proj. Event Listener ori")
    begin
        Usage.Get(Usage."Entry No.");
        Assert.AreEqual(Usage.Status::Posted, Usage.Status, 'Posted.');
        Assert.AreEqual('Transferred>Posted', Listener.Trace(UsageEventType(), Usage."Entry No."), 'Posting is one change.');
        Assert.AreEqual(1, Listener.Total(), 'Nothing else is reported.');
        Assert.IsTrue(Listener.WasWritten(1), 'Written before the event.');
    end;

    local procedure AssertPreview(var Usage: Record "TS Usage Line ori"; var Listener: Codeunit "Proj. Event Listener ori")
    begin
        Assert.IsTrue(Listener.PostedStatusWrites() > 0, 'The preview reached the status write.');
        Assert.AreEqual(0, Listener.Total(), 'A posting preview gives no event.');
        Usage.Get(Usage."Entry No.");
        Assert.AreEqual(Usage.Status::Transferred, Usage.Status, 'The preview changes nothing.');
    end;
}
