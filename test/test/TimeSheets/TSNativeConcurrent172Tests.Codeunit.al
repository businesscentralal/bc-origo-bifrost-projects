/// <summary>Issue 172 round 4 question 5: two independent sessions transfer the same source day to different batches.</summary>
codeunit 97136 "TS Native Concurrent Tests"
{
    Subtype = Test;
    RequiredTestIsolation = Disabled;
    TestPermissions = Disabled;

    [Test]
    procedure Scenario_Q5_172_TwoSessionsSameSourceDifferentBatch()
    var
        BatchA: Record "Job Journal Batch";
        BatchB: Record "Job Journal Batch";
        Journal: Record "Job Journal Line";
        Buffer: Record "Name/Value Buffer";
        Bulk: Codeunit "TS Native Bulk Tests";
        Assert: Codeunit "Library Assert";
        Request: JsonObject;
        OtherRequest: JsonObject;
        Result: JsonObject;
        RequestText: Text;
        SheetNo: Code[20];
        SessionA: Integer;
        SessionB: Integer;
        Waited: Integer;
    begin
        // Story #172 round 4 question 5 | Time: controlled WorkDate fixture | Risk: committed fixture, removed by Mcp172CleanupOwnedFixture
        Bulk.Mcp172CleanupOwnedFixture();
        Bulk.Fixture172(Request, true, 1);
        SheetNo := CopyStr(Request.GetText('timeSheetNo'), 1, MaxStrLen(SheetNo));
        BatchA.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        BatchA.Description := 'W7TS172-X:' + SheetNo;
        BatchA.Modify();
        Bulk.CreateNativeJournal(OtherRequest);
        BatchB.Get(OtherRequest.GetText('journalTemplate'), OtherRequest.GetText('journalBatch'));
        BatchB.Description := 'W7TS172-X:' + SheetNo;
        BatchB.Validate("No. Series", BatchA."No. Series");
        BatchB.Modify(true);
        OtherRequest.Add('timeSheetNo', SheetNo);
        Commit();

        // Two independent sessions transfer the same source day to different batches at the same time.
        Request.WriteTo(RequestText);
        Buffer.Value := CopyStr(RequestText, 1, MaxStrLen(Buffer.Value));
        Assert.IsTrue(StartSession(SessionA, Codeunit::"TS Native Session 172", CompanyName(), Buffer), 'First session starts.');
        OtherRequest.WriteTo(RequestText);
        Buffer.Value := CopyStr(RequestText, 1, MaxStrLen(Buffer.Value));
        Assert.IsTrue(StartSession(SessionB, Codeunit::"TS Native Session 172", CompanyName(), Buffer), 'Second session starts.');
        while (IsSessionActive(SessionA) or IsSessionActive(SessionB)) and (Waited < 300) do begin
            Sleep(200);
            Waited += 1;
        end;
        Assert.IsTrue(Waited < 300, 'Both sessions finish within one minute.');

        Journal.SetRange("Time Sheet No.", SheetNo);
        Assert.AreEqual(1, Journal.Count(), 'The same source day is persisted at most once across both batches.');
        Journal.FindFirst();

        // A later call to the batch that lost the race skips the queued day, or refuses a stale expectedCount.
        if (Journal."Journal Template Name" = BatchA."Journal Template Name") and (Journal."Journal Batch Name" = BatchA.Name) then
            Request := OtherRequest;
        Result := Bulk.Call172(Request, false);
        Assert.AreEqual(0, Result.GetInteger('created'), 'The later call creates nothing.');
        Request.Add('expectedCount', 1);
        Result := Bulk.Call172(Request, false);
        Assert.AreEqual('Error', Result.GetText('status'), 'A stale expectedCount is refused.');
        Assert.AreEqual(1, Journal.Count(), 'Still one persisted line for the source day.');
        Bulk.Mcp172CleanupOwnedFixture();
    end;
}
