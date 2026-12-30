namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>Field Visit Completed, Follow-up Request Status Changed and the usage lines that a visit or a van writes (#270).</summary>
codeunit 95003 "Proj. Visit Event Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "Proj. Event Fixture ori";
        FollowUpFixture: Codeunit "Proj. Follow-up Fixture ori";
        Assert: Codeunit "Library Assert";

    [Test]
    procedure Issue270_AC2_AC3_VisitCompletedOnce()
    var
        Visit: Record "Proj. Field Visit ori";
        VisitRunner: Codeunit "Proj. Visit Runner ori";
        Listener: Codeunit "Proj. Event Listener ori";
        Request: JsonObject;
        Response: JsonObject;
        ProjectNo: Code[20];
        TaskNo: Code[20];
        VisitId: Integer;
        UsageEntryNo: Integer;
        Index: Integer;
    begin
        Fixture.PrepareVisits(ProjectNo, TaskNo);
        BindSubscription(Listener);
        // [WHEN] A visit is started and stopped.
        VisitId := Fixture.Send("Message Type ori"::"Projects.Visit.Start", Fixture.StartRequest(ProjectNo, TaskNo, 080000T)).GetInteger('visitId');
        Request.Add('visitId', VisitId);
        Request.Add('at', Fixture.Clock(090000T));
        Fixture.Send("Message Type ori"::"Projects.Visit.Stop", Request);
        Assert.AreEqual(0, Listener.Total(), 'Start and stop give no event.');
        // [WHEN] It is completed with mileage.
        Request.Remove('at');
        Request.Add('mileageKm', 42);
        Request.Add('outcome', 'X270 done');
        Request.Add('clientRequestId', 'X270-' + Fixture.Unique());
        Response := Fixture.Send("Message Type ori"::"Projects.Visit.Complete", Request);
        // [THEN] The visit and its mileage line are reported once each.
        Assert.AreEqual(1, Listener.Positions(VisitType(), VisitId).Count(), 'Completed is reported once.');
        UsageEntryNo := Response.GetInteger('usageEntryNo');
        Assert.AreEqual('>Open', Listener.Trace(UsageEventType(), UsageEntryNo), 'The mileage line is a new usage line.');
        Assert.AreEqual(2, Listener.Total(), 'Nothing else is reported.');
        Index := Listener.Positions(UsageEventType(), UsageEntryNo).Get(1);
        Assert.AreEqual(ProjectNo, Listener.ValuesOf(Index).GetText('projectNo'), 'Project of the mileage line.');
        Index := Listener.Positions(VisitType(), VisitId).Get(1);
        Assert.IsTrue(Listener.WasWritten(Index), 'Written before the event.');
        Assert.AreEqual(ProjectNo, Listener.ValuesOf(Index).GetText('projectNo'), 'Project of the visit.');
        Assert.AreEqual(TaskNo, Listener.ValuesOf(Index).GetText('taskNo'), 'Task of the visit.');
        // [THEN] A filter on one project finds this visit and not a visit on another project.
        Visit.SetRange("Project No.", ProjectNo);
        Assert.IsTrue(Listener.Matches(Index, Visit.GetView(false)), 'Its own project.');
        Visit.SetRange("Project No.", 'X270OTHER');
        Assert.IsFalse(Listener.Matches(Index, Visit.GetView(false)), 'Another project.');
        // [THEN] A repeated call answers from memory and reports nothing.
        Fixture.Send("Message Type ori"::"Projects.Visit.Complete", Request);
        Assert.AreEqual(2, Listener.Total(), 'A replayed request gives no event.');
        // [THEN] A second completion that gets past the check, because two calls came at once, gives no event.
        Clear(Request);
        Request.Add('visitId', VisitId);
        VisitRunner.SetCall(3, Request);
        VisitRunner.Run();
        Visit.Get(VisitId);
        Assert.AreEqual(Visit.Status::Completed, Visit.Status, 'Still completed.');
        Assert.AreEqual(2, Listener.Total(), 'A visit that was already completed gives no event.');
    end;

    [Test]
    procedure Issue270_AC2_RunningVisitCompletedInOneCall()
    var
        Listener: Codeunit "Proj. Event Listener ori";
        Request: JsonObject;
        ProjectNo: Code[20];
        TaskNo: Code[20];
        VisitId: Integer;
    begin
        Fixture.PrepareVisits(ProjectNo, TaskNo);
        // Complete stops a running visit at the current time, so the visit starts just before it.
        Request := Fixture.StartRequest(ProjectNo, TaskNo, DT2Time(CurrentDateTime() - 60000));
        VisitId := Fixture.Send("Message Type ori"::"Projects.Visit.Start", Request).GetInteger('visitId');
        BindSubscription(Listener);
        Clear(Request);
        Request.Add('visitId', VisitId);
        Fixture.Send("Message Type ori"::"Projects.Visit.Complete", Request);
        Assert.AreEqual(1, Listener.Positions(VisitType(), VisitId).Count(), 'Stopping and completing in one call is one event.');
        Assert.AreEqual(1, Listener.Total(), 'No mileage, no usage event.');
    end;

    [Test]
    procedure Issue270_AC2_VanLinesReportedOnceEach()
    var
        Usage: Record "TS Usage Line ori";
        Listener: Codeunit "Proj. Event Listener ori";
        Item: JsonObject;
        Items: JsonArray;
        Request: JsonObject;
        ProjectNo: Code[20];
        TaskNo: Code[20];
        SheetNo: Code[20];
        Index: Integer;
    begin
        SheetNo := Fixture.PrepareVisits(ProjectNo, TaskNo);
        Fixture.PrepareVan(SheetNo);
        for Index := 1 to 2 do begin
            Clear(Item);
            Item.Add('itemNo', Fixture.NewItem());
            Item.Add('quantity', Index);
            Items.Add(Item);
        end;
        Request.Add('projectNo', ProjectNo);
        Request.Add('taskNo', TaskNo);
        Request.Add('items', Items);
        Request.Add('clientRequestId', 'X270-' + Fixture.Unique());
        BindSubscription(Listener);
        Fixture.Send("Message Type ori"::"Projects.VisitItem.Register", Request);
        Usage.SetRange("Time Sheet No.", SheetNo);
        Assert.AreEqual(2, Usage.Count(), 'Two lines.');
        Usage.FindSet();
        repeat
            Assert.AreEqual('>Open', Listener.Trace(UsageEventType(), Usage."Entry No."), 'Each line once.');
        until Usage.Next() = 0;
        Assert.AreEqual(ProjectNo, Listener.ValuesOf(1).GetText('projectNo'), 'Project of the sheet line.');
        Fixture.Send("Message Type ori"::"Projects.VisitItem.Register", Request);
        Assert.AreEqual(2, Listener.Total(), 'A replayed request gives no event.');
    end;

    [Test]
    procedure Issue270_AC2_AC3_AC4_FollowUpConverted()
    var
        FollowUp: Record "Proj. Follow-up Request ori";
        Listener: Codeunit "Proj. Event Listener ori";
        Manifest: JsonObject;
        Request: JsonObject;
        Convert: JsonObject;
        Found: List of [Integer];
        ConvertedView: Text;
        Id: Integer;
    begin
        Manifest := FollowUpFixture.Seed();
        Request := NewRequest(Manifest);
        BindSubscription(Listener);
        // [WHEN] A request with one item and one photo is made, and the same call is sent again.
        Id := Fixture.Send("Message Type ori"::"Projects.FollowUp.Request", Request).GetInteger('requestId');
        Fixture.Send("Message Type ori"::"Projects.FollowUp.Request", Request);
        // [THEN] It is reported once, after its lines and photos are written.
        Assert.AreEqual('>Open', Listener.Trace(FollowUpType(), Id), 'A new request is a change from empty to Open.');
        Assert.AreEqual(1, Listener.Total(), 'A replayed request gives no event.');
        Assert.AreEqual(2, Listener.FollowUpLines(1), 'The item and the photo are written before the event.');
        Assert.AreEqual('', Listener.ValuesOf(1).GetText('convertedTaskNo'), 'Not converted yet.');
        // [WHEN] The conversion is previewed.
        Convert.Add('requestId', Id);
        Convert.Add('target', 'newTask');
        Convert.Add('taskNo', '1100');
        Convert.Add('preview', true);
        Fixture.Send("Message Type ori"::"Projects.FollowUp.Convert", Convert);
        Assert.AreEqual(1, Listener.Total(), 'A preview gives no event.');
        // [WHEN] It is converted.
        Convert.Replace('preview', false);
        Fixture.Send("Message Type ori"::"Projects.FollowUp.Convert", Convert);
        Assert.AreEqual('>Open,Open>Converted', Listener.Trace(FollowUpType(), Id), 'Converted once.');
        Assert.AreEqual(Manifest.GetText('projectNo'), Listener.ValuesOf(2).GetText('projectNo'), 'Project.');
        Assert.AreEqual('1000', Listener.ValuesOf(2).GetText('taskNo'), 'Task of the request.');
        Assert.AreEqual('1100', Listener.ValuesOf(2).GetText('convertedTaskNo'), 'New task.');
        Assert.IsTrue(Listener.WasWritten(1) and Listener.WasWritten(2), 'Written before the event.');
        // [THEN] Filters on status and on project choose the right event.
        FollowUp.SetRange(Status, FollowUp.Status::Converted);
        ConvertedView := FollowUp.GetView(false);
        Found := Listener.Positions(FollowUpType(), Id);
        Assert.IsFalse(Listener.Matches(Found.Get(1), ConvertedView), 'Open at the first event.');
        Assert.IsTrue(Listener.Matches(Found.Get(2), ConvertedView), 'Converted at the second event.');
        FollowUp.Reset();
        FollowUp.SetRange("Project No.", Manifest.GetText('projectNo'));
        Assert.IsTrue(Listener.Matches(Found.Get(2), FollowUp.GetView(false)), 'Its own project.');
        FollowUp.SetRange("Project No.", 'X270OTHER');
        Assert.IsFalse(Listener.Matches(Found.Get(2), FollowUp.GetView(false)), 'Another project.');
        // [THEN] A refused second conversion gives no event.
        Fixture.SendRefused("Message Type ori"::"Projects.FollowUp.Convert", Convert);
        Assert.AreEqual(2, Listener.Total(), 'A refused request gives no event.');
        FollowUpFixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Issue270_AC2_FollowUpRejected()
    var
        Listener: Codeunit "Proj. Event Listener ori";
        Manifest: JsonObject;
        Reject: JsonObject;
        Id: Integer;
    begin
        Manifest := FollowUpFixture.Seed();
        BindSubscription(Listener);
        Id := Fixture.Send("Message Type ori"::"Projects.FollowUp.Request", NewRequest(Manifest)).GetInteger('requestId');
        Reject.Add('requestId', Id);
        Reject.Add('reason', 'X270 already covered');
        Fixture.Send("Message Type ori"::"Projects.FollowUp.Reject", Reject);
        Assert.AreEqual('>Open,Open>Rejected', Listener.Trace(FollowUpType(), Id), 'Rejected once.');
        Assert.AreEqual('', Listener.ValuesOf(2).GetText('convertedTaskNo'), 'No task.');
        FollowUpFixture.Cleanup(Manifest);
    end;

    local procedure NewRequest(Manifest: JsonObject) Request: JsonObject
    var
        Item: JsonObject;
        Items: JsonArray;
        Photos: JsonArray;
    begin
        Request.Add('projectNo', Manifest.GetText('projectNo'));
        Request.Add('taskNo', Manifest.GetText('taskNo'));
        Request.Add('description', 'X270 replace the valve');
        Request.Add('estimatedHours', 3);
        Item.Add('itemNo', Manifest.GetText('itemNo'));
        Item.Add('quantity', 1);
        Items.Add(Item);
        Request.Add('items', Items);
        Photos.Add(Manifest.GetText('stagingId'));
        Request.Add('stagingIds', Photos);
        Request.Add('clientRequestId', 'X270-' + Fixture.Unique());
    end;

    local procedure VisitType(): Enum "Bifrost Event Type ori"
    begin
        exit("Bifrost Event Type ori"::"Field Visit Completed ori");
    end;

    local procedure FollowUpType(): Enum "Bifrost Event Type ori"
    begin
        exit("Bifrost Event Type ori"::"Follow-up Status Changed ori");
    end;

    local procedure UsageEventType(): Enum "Bifrost Event Type ori"
    begin
        exit("Bifrost Event Type ori"::"TS Usage Status Changed ori");
    end;
}
