namespace Origo.Bifrost.Projects.Test;

using Microsoft.Finance.Currency;
using Microsoft.Finance.Dimension;
using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Foundation.NoSeries;
using Microsoft.Foundation.Period;
using Microsoft.Foundation.UOM;
using Microsoft.HumanResources.Absence;
using Microsoft.HumanResources.Employee;
using Microsoft.HumanResources.Setup;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Posting;
using Microsoft.Projects.Project.Setup;
using Microsoft.Projects.Resources.Ledger;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.Resources.Setup;
using Microsoft.Projects.TimeSheet;
using Microsoft.Sales.Customer;
using Microsoft.Service.Document;
using Microsoft.Utilities;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Security.AccessControl;
using System.Security.User;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Issues 67 and 172: native time-sheet operations and standard journal preview/transfer acceptance.</summary>
codeunit 97147 "TS Native Bulk Tests"
{
    Subtype = Test;
    EventSubscriberInstance = Manual;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        PlanningLink172: Integer;
        PlanningSheet172: Code[20];
        Discount172: Decimal;
        FailAtLedgerEntry173: Integer;
        LedgerEntries173: Integer;
        OwnCustomer210: Boolean;
        GrantTok: Label '%1 %2 %3', Locked = true, Comment = '%1 = object type, %2 = object ID, %3 = granted levels';
        MovedTablesTok: Label '%1|%2|%3|%4|%5|%6|%7|%8|%9|%10|%11|%12', Locked = true, Comment = '%1..%12 = table IDs';

    /// <summary>Issue 210: an otherwise valid direct Post call is refused before any posting work.</summary>
    [Test]
    procedure Scenario_AC02_210_UnlicensedPostWritesNothing()
    var
        TempArgument: Record "Message Argument ori" temporary;
        LedgerEntry: Record "Job Ledger Entry";
        PostingEntry: Record "Time Sheet Posting Entry";
        JournalLine: Record "Job Journal Line";
        Line: Record "Time Sheet Line";
        PostImpl: Codeunit "TS Sheet Post Impl ori";
        Library: Codeunit "Projects Test Library ori";
        Subscriber: Codeunit "TS Native Bulk Tests";
        Request: JsonObject;
        LedgerCount: Integer;
        PostingCount: Integer;
        PreviousLanguage: Integer;
        LicenceError: Text;
    begin
        // [GIVEN] A valid approved project day and an empty series-backed journal.
        // The runner's codeunit transaction owns and rolls back the entire fixture.
        // Give only this fixture's customer an owned number; do not depend on the
        // standard library's shared GLOBAL customer-number series surviving rollback.
        Subscriber.SetOwnCustomer210();
        BindSubscription(Subscriber);
        Fixture172(Request, true, 1);
        UnbindSubscription(Subscriber);
        Line.Get(Request.GetText('timeSheetNo'), 10000);
        Assert.AreEqual(Line.Status::Approved, Line.Status, 'The direct call has a postable fixture.');
        LedgerCount := LedgerEntry.Count();
        PostingCount := PostingEntry.Count();
        InitArgument(TempArgument, Request);
        Commit();
        // [WHEN] An unlicensed temporary argument reaches the implementation directly.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror PostImpl.ExecuteBifrostTask(TempArgument);
        LicenceError := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
        // [THEN] Foundation refuses before the domain gate, journal writes or posting.
        Assert.AreEqual(Library.LicenceRefusalText(1033), LicenceError, 'The unlicensed caller is refused.');
        Assert.AreEqual(LedgerCount, LedgerEntry.Count(), 'No project ledger entry was written.');
        Assert.AreEqual(PostingCount, PostingEntry.Count(), 'No time sheet posting entry was written.');
        Line.Get(Request.GetText('timeSheetNo'), 10000);
        Assert.AreEqual(Line.Status::Approved, Line.Status, 'The approved line is unchanged.');
        JournalLine.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        JournalLine.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
        Assert.IsTrue(JournalLine.IsEmpty(), 'No journal lines were written.');
        Assert.AreEqual('{}', Format(TempArgument.GetResponseJson()), 'No response was written.');
        // No outbound path exists in Post, so no send mock is required.
    end;

    /// <summary>Scopes explicit customer numbering to the direct-call guard fixture.</summary>
    procedure SetOwnCustomer210()
    begin
        OwnCustomer210 := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Library - Sales", 'OnCreateCustomerOnBeforeInsertCustomer', '', false, false)]
    local procedure SetCustomerNumber210(var Customer: Record Customer)
    begin
        if OwnCustomer210 then
            Customer."No." := CopyStr('X210' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Customer."No."));
    end;

    // Issue 172: execute the public message interfaces and standard posting, never simulated effects.
    [Test]
    procedure Scenario_AC01_AC02_AC03_172_PreviewRollbackAndTransferParity()
    var
        Line: Record "Job Journal Line";
        Detail: Record "Time Sheet Detail";
        Planning: Record "Job Planning Line";
        ProjectEntry: Record "Job Ledger Entry";
        PostBatch: Codeunit "Job Jnl.-Post Batch";
        Request: JsonObject;
        Preview: JsonObject;
        Transfer: JsonObject;
        Before: Text;
        PreviewLines: JsonArray;
        TransferLines: JsonArray;
        Row: JsonToken;
        Entries: JsonArray;
    begin
        // Story #172 AC01/02/03 | Time: controlled WorkDate fixture | Risk: None
        // [GIVEN] One approved chargeable day and a series-backed empty journal.
        Fixture172(Request, true, 1);
        Before := Snapshot172();
        // [WHEN] Preview runs the real suggestion and posting paths.
        Preview := Call172(Request, true);
        Assert.AreEqual('Success', Preview.GetText('status'), 'Preview succeeds: ' + Format(Preview));
        Assert.AreEqual(Before, Snapshot172(), 'Preview must roll back journals, ledgers, registers, planning lines and series.');
        Entries := Preview.GetArray('entries');
        Assert.IsTrue(Entries.Count() >= 3, 'Observe project, resource and billable planning inserts.');
        Assert.IsTrue(HasEntry172(Entries, 'Job Planning Line'), 'Actual billable planning insert is captured.');
        // [THEN] Transfer creates exactly the previewed lines, with no posted effects.
        Transfer := Call172(Request, false);
        Assert.AreEqual('Success', Transfer.GetText('status'), 'Transfer succeeds.');
        PreviewLines := Preview.GetArray('lines');
        TransferLines := Transfer.GetArray('lines');
        Assert.AreEqual(Format(PreviewLines), Format(TransferLines), 'Sources, quantities, prices and dimensions match.');
        TransferLines.Get(0, Row);
        Assert.AreEqual('Billable', Row.AsObject().GetText('lineType'), 'Chargeable lines are Billable.');
        Line.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        Line.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
        Line.FindFirst();
        Detail.Get(Line."Time Sheet No.", Line."Time Sheet Line No.", Line."Time Sheet Date");
        Assert.IsFalse(Detail.Posted, 'Transfer never posts.');
        ProjectEntry.SetRange("Job No.", Line."Job No.");
        Assert.AreEqual(0, ProjectEntry.Count(), 'Transfer leaves project ledger untouched.');
        Planning.SetRange("Job No.", Line."Job No.");
        Assert.AreEqual(0, Planning.Count(), 'Transfer leaves planning untouched.');
        // [WHEN] Standard BC posts the transferred batch without renumbering.
        PostBatch.Run(Line);
        Clear(PostBatch);
        // [THEN] Standard posting creates the previewed effect and posts the day.
        Detail.Get(Detail."Time Sheet No.", Detail."Time Sheet Line No.", Detail.Date);
        Assert.IsTrue(Detail.Posted, 'Standard posting updates the time sheet.');
        Assert.AreEqual(1, ProjectEntry.Count(), 'One project ledger entry.');
        Assert.AreEqual(1, Planning.Count(), 'One billable planning line.');
        AssertEntries172(Entries);
    end;

    [Test]
    [HandlerFunctions('Confirm172')]
    procedure Scenario_AC14_172_NonChargeableCreatesNoPlanning()
    var
        Line: Record "Job Journal Line";
        Planning: Record "Job Planning Line";
        PostBatch: Codeunit "Job Jnl.-Post Batch";
        Request: JsonObject;
        Result: JsonObject;
        Transfer: JsonObject;
        Rows: JsonArray;
        Row: JsonToken;
    begin
        // Story #172 AC14 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, false, 1);
        Result := Call172(Request, true);
        Assert.AreEqual('Success', Result.GetText('status'), 'Non-chargeable preview succeeds: ' + Format(Result));
        Assert.IsFalse(HasEntry172(Result.GetArray('entries'), 'Job Planning Line'), 'Non-chargeable has no planning insert.');
        Rows := Result.GetArray('lines');
        Rows.Get(0, Row);
        Assert.AreEqual(' ', Row.AsObject().GetText('lineType'), 'Standard blank line type is retained.');
        Transfer := Call172(Request, false);
        Assert.AreEqual('Success', Transfer.GetText('status'), 'Non-chargeable transfer succeeds.');
        Line.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        Line.FindFirst();
        Planning.SetRange("Job No.", Line."Job No.");
        PostBatch.Run(Line);
        Clear(PostBatch);
        Assert.AreEqual(0, Planning.Count(), 'Standard non-chargeable posting creates no planning line.');
        AssertEntries172(Result.GetArray('entries'));
    end;

    [ConfirmHandler]
    procedure Confirm172(Question: Text[1024]; var Reply: Boolean)
    begin
        Reply := true;
    end;

    [Test]
    procedure Scenario_AC06_172_SecondTransferAndOtherBatchSkip()
    var
        Batch: Record "Job Journal Batch";
        Request: JsonObject;
        Result: JsonObject;
        Skipped: JsonArray;
        Row: JsonToken;
    begin
        // Story #172 AC06 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Result := Call172(Request, false);
        Assert.AreEqual(1, Result.GetInteger('created'), 'First call creates one line.');
        Request.Add('expectedCount', 0);
        Result := Call172(Request, false);
        Assert.AreEqual(0, Result.GetInteger('created'), 'Repeated call creates nothing.');
        Request.Remove('expectedCount');
        Result := Call172(Request, true);
        Assert.AreEqual('Success', Result.GetText('status'), 'All duplicates still preview the occupied batch.');
        Assert.AreEqual(1, Result.GetInteger('existingLineCount'), 'Preview identifies existing line.');
        Assert.IsTrue(Result.GetArray('entries').Count() >= 3, 'Existing-only preview returns real posting effects.');
        Batch.Init();
        Batch."Journal Template Name" := CopyStr(Request.GetText('journalTemplate'), 1, 10);
        Batch.Name := 'OTHER172';
        Batch.Insert(true);
        Request.Replace('journalBatch', Batch.Name);
        Result := Call172(Request, true);
        Assert.AreEqual('Success', Result.GetText('status'), 'Preview skips the day waiting elsewhere.');
        Assert.AreEqual(0, Result.GetInteger('created'), 'Other batch also skips the day.');
        Skipped := Result.GetArray('skipped');
        Skipped.Get(0, Row);
        Assert.AreEqual('NATIVE67', Row.AsObject().GetText('journalBatch'), 'Skipped response identifies the original batch.');
    end;

    [Test]
    procedure Scenario_AC07_172_PartlyPostedDayOnlyRemainder()
    var
        Detail: Record "Time Sheet Detail";
        Request: JsonObject;
        Result: JsonObject;
        Rows: JsonArray;
        Row: JsonToken;
    begin
        // Story #172 AC07 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Detail.Get(Request.GetText('timeSheetNo'), 10000, WorkDate());
        Detail."Posted Quantity" := 1;
        Detail.Modify();
        Result := Call172(Request, false);
        Assert.AreEqual('Success', Result.GetText('status'), 'Partly posted day transfers.');
        Rows := Result.GetArray('lines');
        Rows.Get(0, Row);
        Assert.AreEqual(1, Row.AsObject().GetDecimal('quantity'), 'Only the remaining quantity is suggested.');
    end;

    [Test]
    procedure Scenario_AC08_172_ExpectedCountFailureRollsBack()
    var
        Request: JsonObject;
        Result: JsonObject;
        Before: Text;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #172 AC08 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 3);
        Request.Add('expectedCount', 2);
        Before := Snapshot172();
        Result := Call172(Request, false);
        Assert.AreEqual('Error', Result.GetText('status'), 'Mismatched count refuses.');
        Assert.AreEqual(Before, Snapshot172(), 'A late failure leaves no suggested lines or other changes.');
        Request.Replace('expectedCount', 3);
        Result := Call172(Request, false);
        Assert.AreEqual(3, Result.GetInteger('created'), 'Matching expectedCount succeeds.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC10_172_NoApprovedHoursEmptySuccess()
    var
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        Result: JsonObject;
    begin
        // Story #172 AC10 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Line.Get(Request.GetText('timeSheetNo'), 10000);
        Line.Status := Line.Status::Open;
        Line.Modify();
        Result := Call172(Request, true);
        Assert.AreEqual('Success', Result.GetText('status'), 'No approved hours is a success.');
        Assert.AreEqual(0, Result.GetInteger('created'), 'No open line transfers.');
        Assert.IsTrue(Result.Contains('message'), 'Empty success explains the empty result.');
    end;

    [Test]
    procedure Scenario_AC04_172_OnlyApprovedUnpostedProjectDays()
    var
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Request: JsonObject;
        Result: JsonObject;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #172 AC04 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 3);
        Detail.Get(Request.GetText('timeSheetNo'), 10000, WorkDate());
        Detail.Posted := true;
        Detail.Modify();
        Result := Call172(Request, false);
        Assert.AreEqual(2, Result.GetInteger('created'), 'Posted day is excluded.');
        Line.Get(Request.GetText('timeSheetNo'), 10000);
        Line.Status := Line.Status::Submitted;
        Line.Modify();
        Result := Call172(Request, false);
        Assert.AreEqual(0, Result.GetInteger('created'), 'Submitted line is excluded.');
        Line.Status := Line.Status::Rejected;
        Line.Modify();
        Result := Call172(Request, false);
        Assert.AreEqual(0, Result.GetInteger('created'), 'Rejected line is excluded.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC05_172_AllFiltersAloneAndCombined()
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        AllFilters: JsonObject;
        OneFilter: JsonObject;
        Result: JsonObject;
        Name: Text;
        Value: JsonToken;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #172 AC05 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 3);
        Header.Get(Request.GetText('timeSheetNo'));
        Line.Get(Header."No.", 10000);
        AllFilters.Add('timeSheetNo', Header."No.");
        AllFilters.Add('resourceNo', Header."Resource No.");
        AllFilters.Add('projectNo', Line."Job No.");
        AllFilters.Add('taskNo', Line."Job Task No.");
        AllFilters.Add('startingDate', Format(WorkDate(), 0, 9));
        AllFilters.Add('endingDate', Format(WorkDate() + 2, 0, 9));
        Request.Remove('timeSheetNo');
        foreach Name in AllFilters.Keys() do begin
            OneFilter.ReadFrom(Format(Request));
            AllFilters.Get(Name, Value);
            OneFilter.Add(Name, Value);
            Result := Call172(OneFilter, true);
            Assert.AreEqual('Success', Result.GetText('status'), 'Each individual filter is valid: ' + Name + ': ' + Format(Result));
            Assert.IsTrue(Result.GetInteger('created') >= 3, 'Individual filter includes the owned three days: ' + Name);
        end;
        foreach Name in AllFilters.Keys() do begin
            AllFilters.Get(Name, Value);
            Request.Add(Name, Value);
        end;
        Result := Call172(Request, true);
        Assert.AreEqual(3, Result.GetInteger('created'), 'Combined AND filters select the three owned days.');
        Request.Replace('startingDate', Format(WorkDate() + 1, 0, 9));
        Request.Replace('endingDate', Format(WorkDate() + 1, 0, 9));
        Result := Call172(Request, true);
        Assert.AreEqual(1, Result.GetInteger('created'), 'Date boundaries are inclusive.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC05_172_UnknownIdentifiersNameParameter()
    var
        Request: JsonObject;
        Candidate: JsonObject;
        Result: JsonObject;
        Names: List of [Text];
        Name: Text;
    begin
        // Story #172 AC05 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Names.Add('resourceNo');
        Names.Add('projectNo');
        Names.Add('taskNo');
        Names.Add('timeSheetNo');
        foreach Name in Names do begin
            Candidate.ReadFrom(Format(Request));
            Candidate.Remove(Name);
            Candidate.Add(Name, 'UNKNOWN172');
            Result := Call172(Candidate, true);
            Assert.AreEqual('RecordNotFound', Result.GetText('code'), 'Unknown identifier refuses.');
            Assert.AreEqual(Name, Result.GetText('parameter'), 'The parameter is named.');
        end;
    end;

    [Test]
    procedure Scenario_AC17_AC19_172_NoSeriesGroupingRefusedAndStandardWarns()
    var
        Batch: Record "Job Journal Batch";
        Setup: Record "Jobs Setup";
        Request: JsonObject;
        Result: JsonObject;
    begin
        // Story #172 AC17/19 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        Batch."No. Series" := '';
        Batch.Modify();
        Setup.Get();
        Setup."Document No. Is Job No." := false;
        Setup.Modify();
        Request.Add('documentNoMethod', 'ByDate');
        Result := Call172(Request, false);
        Assert.AreEqual('PreconditionFailed', Result.GetText('code'), 'ByDate needs a series.');
        Request.Replace('documentNoMethod', 'Single');
        Result := Call172(Request, true);
        Assert.AreEqual('PreconditionFailed', Result.GetText('code'), 'Single needs a series.');
        Request.Replace('documentNoMethod', 'Standard');
        Result := Call172(Request, false);
        Assert.AreEqual('Success', Result.GetText('status'), 'Standard preserves the report result.');
        Assert.IsTrue(Result.GetArray('warnings').Count() > 0, 'Blank document number warns.');
    end;

    [Test]
    procedure Scenario_AC18_AC19_172_UnknownMethodAllowedValuesBothLanguages()
    var
        Request: JsonObject;
        Result: JsonObject;
        PreviousLanguage: Integer;
        Language: Integer;
    begin
        // Story #172 AC18/19 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Request.Add('documentNoMethod', 'Unknown');
        PreviousLanguage := GlobalLanguage();
        for Language := 1 to 2 do begin
            if Language = 1 then
                GlobalLanguage(1033)
            else
                GlobalLanguage(1039);
            Result := Call172(Request, true);
            Assert.AreEqual('InvalidParameterFormat', Result.GetText('code'), 'Unknown method refuses.');
            Assert.IsTrue(Format(Result).Contains('Standard, ByDate'), 'Refusal lists every allowed method.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    procedure Scenario_AC05_172_InvalidParametersWriteNothing()
    var
        Request: JsonObject;
        Candidate: JsonObject;
        Result: JsonObject;
        Before: Text;
    begin
        // Story #172 AC05 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Before := Snapshot172();
        Candidate.ReadFrom(Format(Request));
        Candidate.Replace('journalTemplate', 1);
        Result := Call172(Candidate, false);
        Assert.AreEqual('Error', Result.GetText('status'), 'Wrong JSON type refuses.');
        Candidate.ReadFrom(Format(Request));
        Candidate.Add('startingDate', '2026-13-01');
        Result := Call172(Candidate, true);
        Assert.AreEqual('Error', Result.GetText('status'), 'Invalid date refuses.');
        Candidate.ReadFrom(Format(Request));
        Candidate.Add('startingDate', '2026-12-20');
        Candidate.Add('endingDate', '2026-12-19');
        Result := Call172(Candidate, false);
        Assert.AreEqual('Error', Result.GetText('status'), 'Reversed dates refuse.');
        Candidate.ReadFrom(Format(Request));
        Candidate.Add('expectedCount', -1);
        Result := Call172(Candidate, false);
        Assert.AreEqual('Error', Result.GetText('status'), 'Negative count refuses.');
        Candidate.ReadFrom(Format(Request));
        Candidate.Add('force', true);
        Result := Call172(Candidate, false);
        Assert.AreEqual('UnknownParameter', Result.GetText('code'), 'Force is never accepted.');
        Assert.AreEqual(Before, Snapshot172(), 'Invalid requests change nothing.');
    end;

    [Test]
    procedure Scenario_AC16_AC18_172_StandardNumbersPostWithoutRenumbering()
    begin
        // Story #172 AC16/18 | Time: controlled WorkDate fixture | Risk: None
        Numbering172('Standard', false, false, false);
    end;

    [Test]
    procedure Scenario_AC16_AC18_172_ByDateNumbersPostWithoutRenumbering()
    begin
        // Story #172 AC16/18 | Time: controlled WorkDate fixture | Risk: None
        Numbering172('ByDate', false, false, false);
    end;

    [Test]
    procedure Scenario_AC16_AC18_172_SingleNumberPostsWithoutRenumbering()
    begin
        // Story #172 AC16/18 | Time: controlled WorkDate fixture | Risk: None
        Numbering172('Single', false, false, false);
    end;

    [Test]
    procedure Scenario_AC08_AC16_172_StandardOccupiedBatchJobNumbersOn()
    begin
        // Story #172 AC08/16 | Time: controlled WorkDate fixture | Risk: None
        Numbering172('Standard', true, true, false);
    end;

    [Test]
    procedure Scenario_AC08_AC16_172_ByDateOccupiedBatchJobNumbersOn()
    begin
        // Story #172 AC08/16 | Time: controlled WorkDate fixture | Risk: None
        Numbering172('ByDate', true, true, false);
    end;

    [Test]
    procedure Scenario_AC08_AC16_172_SingleOccupiedBatchJobNumbersOn()
    begin
        // Story #172 AC08/16 | Time: controlled WorkDate fixture | Risk: None
        Numbering172('Single', true, true, false);
    end;

    [Test]
    procedure Scenario_AC08_AC16_172_InvalidExistingNumberRefusesAtomically()
    var
        Line: Record "Job Journal Line";
        Request: JsonObject;
        Result: JsonObject;
        Before: Text;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #172 AC08/16 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 3);
        Request.Add('endingDate', Format(WorkDate(), 0, 9));
        Result := Call172(Request, false);
        Assert.AreEqual(1, Result.GetInteger('created'), 'One existing line.');
        Line.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        Line.FindFirst();
        Line."Document No." := 'GAP172';
        Line.Modify();
        Request.Remove('endingDate');
        Before := Snapshot172();
        Result := Call172(Request, false);
        Assert.AreEqual('Error', Result.GetText('status'), 'Existing non-series number refuses.');
        Assert.IsTrue(Format(Result).Contains('GAP172'), 'Error names actual number.');
        Assert.IsTrue(Format(Result).Contains('W172000001'), 'Error names expected number.');
        Assert.AreEqual(Before, Snapshot172(), 'Refusal changes no lines or series.');
        Result := Call172(Request, true);
        Assert.AreEqual('Error', Result.GetText('status'), 'Preview has the same refusal.');
        Assert.AreEqual(Before, Snapshot172(), 'Preview changes nothing.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC09_172_ReportSubscriberFieldSurvivesBothPaths()
    var
        Subscriber: Codeunit "TS Native Bulk Tests";
        Request: JsonObject;
        Preview: JsonObject;
        Transfer: JsonObject;
        Rows: JsonArray;
        Row: JsonToken;
    begin
        // Story #172 AC09 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        BindSubscription(Subscriber);
        Preview := Call172(Request, true);
        Transfer := Call172(Request, false);
        UnbindSubscription(Subscriber);
        Assert.AreEqual('Success', Preview.GetText('status'), 'Preview through report event.');
        Rows := Preview.GetArray('lines');
        Rows.Get(0, Row);
        Assert.AreEqual('EXTENSION172', Row.AsObject().GetText('description'), 'Standard event subscriber field appears in preview.');
        Rows := Transfer.GetArray('lines');
        Rows.Get(0, Row);
        Assert.AreEqual('EXTENSION172', Row.AsObject().GetText('description'), 'Standard event subscriber field survives transfer.');
    end;

    [Test]
    procedure Scenario_AC12_172_HelpAndDirectionBothLanguages()
    var
        MessageType: Enum "Message Type ori";
        Contract: Interface "Msg Contract ori";
        Msg: Interface "Msg Interface ori";
        Related: JsonArray;
        Workflow: JsonObject;
        Effect: JsonObject;
        PreviousLanguage: Integer;
        Language: Integer;
    begin
        // Story #172 AC12 | Time: not used | Risk: None
        PreviousLanguage := GlobalLanguage();
        for Language := 1 to 2 do begin
            if Language = 1 then
                GlobalLanguage(1033)
            else
                GlobalLanguage(1039);
            MessageType := MessageType::"Projects.TimeSheet.PreviewPost";
            Contract := MessageType;
            Msg := MessageType;
            Clear(Effect);
            Clear(Related);
            Clear(Workflow);
            Contract.GetEffect(Effect);
            Assert.AreEqual('read', Effect.GetText('effect'), 'Preview is read effect.');
            Assert.AreEqual("Msg Direction ori"::Outbound, Msg.GetMessageDirection(), 'Preview is outbound.');
            Contract.GetRelated(Related);
            Assert.IsTrue(Format(Related).Contains('Projects.TimeSheet.TransferToJournal'), 'Help links transfer.');
            Assert.IsTrue(Format(Related).Contains('Projects.TimeSheet.Post'), 'Help links immediate Post.');
            Contract.GetWorkflow(Workflow);
            Assert.IsTrue(Format(Workflow).Contains('Projects.TimeSheet.PreviewPost'), 'Workflow starts with preview.');
            MessageType := MessageType::"Projects.TimeSheet.TransferToJournal";
            Contract := MessageType;
            Msg := MessageType;
            Clear(Effect);
            Contract.GetEffect(Effect);
            Assert.AreEqual('write', Effect.GetText('effect'), 'Transfer is a write effect.');
            Assert.AreEqual("Msg Direction ori"::Inbound, Msg.GetMessageDirection(), 'Transfer is inbound.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    procedure Scenario_AC05_DateTypesAndZeroCount_Validated()
    var
        Request: JsonObject;
        Candidate: JsonObject;
        Result: JsonObject;
        Value: JsonToken;
        Values: JsonArray;
        Before: Text;
    begin
        // Story #172 AC05/08 | Time: WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Before := Snapshot172();
        Values.ReadFrom('[null,"",1,true,"not-a-date"]');
        foreach Value in Values do begin
            Candidate.ReadFrom(Format(Request));
            Candidate.Add('startingDate', Value);
            Result := Call172(Candidate, true);
            Assert.AreEqual('InvalidParameterFormat', Result.GetText('code'), 'Malformed date is refused: ' + Format(Result));
            Assert.AreEqual('startingDate', Result.GetText('parameter'), 'Refusal identifies the supplied date.');
        end;
        Candidate.ReadFrom(Format(Request));
        Candidate.Add('startingDate', Format(WorkDate() + 1, 0, 9));
        Candidate.Add('endingDate', Format(WorkDate(), 0, 9));
        Result := Call172(Candidate, false);
        Assert.AreEqual('endingDate', Result.GetText('parameter'), 'Inverted interval identifies endingDate.');
        Request.Add('expectedCount', 0);
        Result := Call172(Request, false);
        Assert.AreEqual('Error', Result.GetText('status'), 'Supplied zero is checked against nonzero suggestions.');
        Assert.AreEqual(Before, Snapshot172(), 'Refusals leave no writes.');
        Request.Add('startingDate', Format(WorkDate() + 1, 0, 9));
        Result := Call172(Request, false);
        Assert.AreEqual('Success', Result.GetText('status'), 'Zero matches empty selection.');
        Assert.AreEqual(0, Result.GetInteger('created'), 'One-sided lower bound excludes earlier hours.');
        Request.Remove('startingDate');
        Request.Add('endingDate', Format(WorkDate() - 1, 0, 9));
        Result := Call172(Request, false);
        Assert.AreEqual('Success', Result.GetText('status'), 'One-sided upper bound excludes later hours.');
    end;

    [Test]
    procedure Scenario_AC02_AC18_StandardOrderAndLCYTotals()
    var
        Header: Record "Time Sheet Header";
        SheetLine: Record "Time Sheet Line";
        OtherLine: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Resource: Record Resource;
        Unit: Record "Unit of Measure";
        Request: JsonObject;
        Preview: JsonObject;
        Transfer: JsonObject;
        Totals: JsonObject;
        Quantities: JsonObject;
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
        OtherSheet: Code[20];
        FirstSheet: Text;
        Index: Integer;
        Day: Integer;
        Cost: Decimal;
        Price: Decimal;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #172 AC02/18 | Time: WorkDate + 0..2 | Risk: standard report PK order
        Fixture172(Request, true, 3);
        Header.Get(Request.GetText('timeSheetNo'));
        SheetLine.Get(Header."No.", 10000);
        Unit.Init();
        Unit.Code := 'X172DAY';
        if not Unit.Insert() then;
        Resource.Get(CreateResource(true));
        Resource.Validate("Base Unit of Measure", Unit.Code);
        Resource.Validate("Unit Cost", 13.17);
        Resource.Validate("Unit Price", 31.29);
        Resource.Modify(true);
        OtherSheet := CreateSheet(Resource."No.", Header."Starting Date", UserId());
        OtherLine := SheetLine;
        OtherLine."Time Sheet No." := OtherSheet;
        OtherLine.Insert();
        for Day := 0 to 2 do begin
            Detail.Init();
            Detail."Time Sheet No." := OtherSheet;
            Detail."Time Sheet Line No." := 10000;
            Detail.Date := WorkDate() + Day;
            Detail.CopyFromTimeSheetLine(OtherLine);
            Detail.Validate(Quantity, 1.75);
            Detail.Insert(true);
        end;
        Request.Remove('timeSheetNo');
        Request.Add('projectNo', SheetLine."Job No.");
        Preview := Call172(Request, true);
        Assert.AreEqual('Success', Preview.GetText('status'), 'Mixed-unit preview succeeds: ' + Format(Preview));
        Rows := Preview.GetArray('lines');
        Assert.AreEqual(6, Rows.Count(), 'Two resources on three dates.');
        Rows.Get(0, Token);
        FirstSheet := Token.AsObject().GetText('timeSheetNo');
        for Index := 0 to 2 do begin
            Rows.Get(Index, Token);
            Assert.AreEqual(FirstSheet, Token.AsObject().GetText('timeSheetNo'), 'Standard preserves report sheet order before date order.');
        end;
        foreach Token in Rows do begin
            Row := Token.AsObject();
            Cost += Row.GetDecimal('totalCostLCY');
            Price += Row.GetDecimal('totalPriceLCY');
        end;
        Totals := Preview.GetObject('totals');
        Assert.AreEqual('LCY', Totals.GetText('currencyBasis'), 'Totals explicitly name LCY.');
        Assert.AreEqual(Cost, Totals.GetDecimal('cost'), 'Cost sums rounded extended LCY amounts.');
        Assert.AreEqual(Price, Totals.GetDecimal('price'), 'Price sums journal Total Price LCY.');
        Quantities := Totals.GetObject('quantityByUnitOfMeasure');
        Assert.AreEqual(2, Quantities.Keys().Count(), 'Different units remain separate.');
        Assert.IsFalse(Totals.Contains('quantity'), 'No misleading mixed-unit quantity.');
        Assert.AreEqual(5.25, Quantities.GetDecimal('X172DAY'), 'Non-unit quantities sum by unit.');
        Transfer := Call172(Request, false);
        Assert.AreEqual(Format(Rows), Format(Transfer.GetArray('lines')), 'Ordered source keys, line numbers, prices and units match.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC08_AC10_ZeroLines_StillChecksWholeBatch()
    var
        Modes: List of [Text];
        Mode: Text;
    begin
        // Story #172 AC08/10, round 4 Q1 | Time: WorkDate fixture | Risk: None
        Modes.Add('Empty');
        Modes.Add('Valid');
        Modes.Add('InvalidNumber');
        Modes.Add('PostingBlocker');
        foreach Mode in Modes do begin
            EmptyBatch172(Mode, false);
            EmptyBatch172(Mode, true);
        end;
    end;

    local procedure EmptyBatch172(Mode: Text; Duplicates: Boolean)
    var
        Line: Record "Job Journal Line";
        Request: JsonObject;
        OtherRequest: JsonObject;
        Preview: JsonObject;
        Transfer: JsonObject;
        Before: Text;
    begin
        Fixture172(Request, true, 1);
        if (Mode <> 'Empty') or Duplicates then begin
            Transfer := Call172(Request, false);
            Assert.AreEqual('Success', Transfer.GetText('status'), 'Queue the owned source.');
        end;
        if Mode = 'Empty' then begin
            if Duplicates then begin
                CreateNativeJournal(OtherRequest);
                OtherRequest.Add('timeSheetNo', Request.GetText('timeSheetNo'));
                Request := OtherRequest;
            end;
        end else begin
            Line.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
            Line.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
            Line.FindFirst();
            case Mode of
                'InvalidNumber':
                    Line."Document No." := 'XINVALID172';
                'PostingBlocker':
                    Line."Job Task No." := '';
            end;
            if Mode in ['InvalidNumber', 'PostingBlocker'] then
                Line.Modify();
        end;
        if not Duplicates then
            Request.Add('startingDate', Format(WorkDate() + 1, 0, 9));
        Before := Snapshot172();
        Preview := Call172(Request, true);
        if Mode in ['InvalidNumber', 'PostingBlocker'] then
            Assert.AreEqual('Error', Preview.GetText('status'), 'Existing batch failure survives zero suggestions: ' + Mode)
        else begin
            Assert.AreEqual('Success', Preview.GetText('status'), 'Valid empty suggestion succeeds: ' + Mode + ': ' + Format(Preview));
            Assert.AreEqual(0, Preview.GetInteger('created'), 'No new lines.');
            Assert.AreEqual(0, Preview.GetObject('totals').GetDecimal('quantity'), 'Zero quantity is explicit.');
            Assert.AreEqual(0, Preview.GetObject('totals').GetDecimal('cost'), 'Zero cost is explicit.');
            if Mode = 'Valid' then begin
                Assert.AreEqual(1, Preview.GetInteger('existingLineCount'), 'Whole occupied batch is counted.');
                Assert.IsTrue(Preview.GetArray('entries').Count() > 0, 'Whole occupied batch is previewed.');
            end;
        end;
        Assert.AreEqual(Before, Snapshot172(), 'Every preview is rolled back.');
        Request.Add('expectedCount', 0);
        Transfer := Call172(Request, false);
        if Mode = 'InvalidNumber' then
            Assert.AreEqual('Error', Transfer.GetText('status'), 'Invalid existing number refuses transfer without suggestions.')
        else begin
            Assert.AreEqual('Success', Transfer.GetText('status'), 'Posting-only blockers do not make transfer post.');
            Assert.AreEqual(0, Transfer.GetInteger('created'), 'Empty transfer creates nothing.');
        end;
        Assert.AreEqual(Before, Snapshot172(), 'Empty transfer leaves every existing line and posted effect alone.');
    end;

    [Test]
    procedure Scenario_AC02_AC03_ForeignCurrencyDiscount_UsesLCY()
    var
        Currency: Record Currency;
        Header: Record "Time Sheet Header";
        SheetLine: Record "Time Sheet Line";
        OtherLine: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Project: Record Job;
        OtherProject: Record Job;
        Task: Record "Job Task";
        Journal: Record "Job Journal Line";
        LibraryERM: Codeunit "Library - ERM";
        LibraryJob: Codeunit "Library - Job";
        Subscriber: Codeunit "TS Native Bulk Tests";
        PostBatch: Codeunit "Job Jnl.-Post Batch";
        Request: JsonObject;
        Preview: JsonObject;
        Transfer: JsonObject;
        Totals: JsonObject;
        OtherSheet: Code[20];
        Cost: Decimal;
        Price: Decimal;
        NetPrice: Decimal;
        Currencies: List of [Code[10]];
    begin
        // Story #172 AC02/03, round 4 Q4 | Time: WorkDate exchange rate | Risk: None
        Fixture172(Request, true, 1);
        Header.Get(Request.GetText('timeSheetNo'));
        SheetLine.Get(Header."No.", 10000);
        Project.Get(SheetLine."Job No.");
        LibraryERM.CreateCurrency(Currency);
        LibraryERM.CreateExchangeRate(Currency.Code, WorkDate() - 30, 200, 200);
        Project.Validate("Currency Code", Currency.Code);
        Project.Modify(true);
        LibraryJob.CreateJob(OtherProject);
        OtherProject.Validate(Status, OtherProject.Status::Open);
        OtherProject.Validate("Currency Code", '');
        OtherProject.Modify(true);
        LibraryJob.CreateJobTask(OtherProject, Task);
        OtherSheet := CreateSheet(Header."Resource No.", Header."Starting Date", UserId());
        OtherLine := SheetLine;
        OtherLine."Time Sheet No." := OtherSheet;
        OtherLine."Job No." := OtherProject."No.";
        OtherLine."Job Task No." := Task."Job Task No.";
        OtherLine.Insert();
        Detail.Init();
        Detail."Time Sheet No." := OtherSheet;
        Detail."Time Sheet Line No." := 10000;
        Detail.Date := WorkDate();
        Detail.CopyFromTimeSheetLine(OtherLine);
        Detail.Validate(Quantity, 1.75);
        Detail.Insert(true);
        Request.Remove('timeSheetNo');
        Request.Add('resourceNo', Header."Resource No.");
        Subscriber.SetDiscount172(25);
        BindSubscription(Subscriber);
        Preview := Call172(Request, true);
        Transfer := Call172(Request, false);
        UnbindSubscription(Subscriber);
        Assert.AreEqual('Success', Preview.GetText('status'), 'Foreign-currency preview posts: ' + Format(Preview));
        Assert.AreEqual('Success', Transfer.GetText('status'), 'Foreign-currency transfer succeeds: ' + Format(Transfer));
        Assert.AreEqual(Format(Preview.GetArray('lines')), Format(Transfer.GetArray('lines')), 'Currency amounts and dimension values agree.');
        Journal.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        Journal.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
        Assert.AreEqual(2, Journal.Count(), 'Same resource on two projects with different currencies.');
        Journal.FindSet();
        repeat
            Cost += Journal."Total Cost (LCY)";
            Price += Journal."Total Price (LCY)";
            NetPrice += Journal."Line Amount (LCY)";
            Assert.AreEqual(25, Journal."Line Discount %", 'Standard event discount is retained.');
            if not Currencies.Contains(Journal."Currency Code") then
                Currencies.Add(Journal."Currency Code");
        until Journal.Next() = 0;
        Assert.AreEqual(2, Currencies.Count(), 'Currency context differs across the project lines.');
        Totals := Preview.GetObject('totals');
        Assert.AreEqual(Cost, Totals.GetDecimal('cost'), 'Mixed project currencies aggregate only LCY cost.');
        Assert.AreEqual(Price, Totals.GetDecimal('price'), 'Price means Total Price LCY, before discounts.');
        Assert.IsTrue(Price > NetPrice, 'The discounted line amount is not substituted for Total Price.');
        Journal.FindFirst();
        PostBatch.Run(Journal);
        Clear(PostBatch);
        AssertEntries172(Preview.GetArray('entries'));
    end;

    /// <summary>Sets the scoped standard-report discount used to verify LCY totals.</summary>
    procedure SetDiscount172(Value: Decimal)
    begin
        Discount172 := Value;
    end;

    // Issue 225: caller guard. Direct Impl call without a licensed caller is refused before any work.
    [Test]
    procedure Scenario_AC02_225_DirectImplCallIsRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Library: Codeunit "Projects Test Library ori";
        Impl: Codeunit "TS Transfer Journal Impl ori";
        Request: JsonObject;
        Before: Text;
        PreviousLanguage: Integer;
        OriginalDate: Date;
        LicenceError: Text;
    begin
        // Story #225 AC2 | Time: controlled WorkDate fixture | Risk: None
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        Fixture172(Request, true, 1);
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the snapshot compares real state
        Before := Snapshot172();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.TimeSheet.TransferToJournal";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        LicenceError := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
        WorkDate(OriginalDate);
        Assert.AreEqual(Library.LicenceRefusalText(1033), LicenceError, 'The unlicensed caller is refused.');
        Assert.AreEqual(Before, Snapshot172(), 'A refused direct call writes nothing.');
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call sends no response.');
    end;

    // Issue 225: licensed route through Dispatcher ori succeeds and creates the journal lines.
    [Test]
    procedure Scenario_AC03_225_DispatcherTransferSucceeds()
    var
        Journal: Record "Job Journal Line";
        Request: JsonObject;
        Result: JsonObject;
        OriginalDate: Date;
    begin
        // Story #225 AC3 | Time: controlled WorkDate fixture | Risk: None
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        Fixture172(Request, true, 3);
        Result := DispatchTransfer225(Request);
        WorkDate(OriginalDate);
        Assert.AreEqual('Success', Result.GetText('status'), 'Dispatched transfer succeeds.');
        Assert.AreEqual(3, Result.GetInteger('created'), 'Response counts the created lines.');
        Journal.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        Journal.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
        Assert.AreEqual(3, Journal.Count(), 'The expected job journal lines exist.');
    end;

    local procedure Fixture172(var Request: JsonObject; Chargeable: Boolean; Days: Integer)
    var
        Project: Record Job;
        Resource: Record Resource;
        DimensionValue: Record "Dimension Value";
        DefaultDimension: Record "Default Dimension";
        Task: Record "Job Task";
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Batch: Record "Job Journal Batch";
        Series: Record "No. Series";
        SeriesLine: Record "No. Series Line";
        LibraryJob: Codeunit "Library - Job";
        LibraryDimension: Codeunit "Library - Dimension";
        SheetNo: Code[20];
        Day: Integer;
    begin
        Clear(Request);
        LibraryJob.CreateJob(Project);
        Project.Validate(Status, Project.Status::Open);
        Project.Modify(true);
        LibraryJob.CreateJobTask(Project, Task);
        Resource.Get(CreateResource(true));
        Resource.Validate("Unit Cost", 7.13);
        Resource.Validate("Unit Price", 19.91);
        Resource.Modify(true);
        LibraryDimension.CreateDimWithDimValue(DimensionValue);
        LibraryDimension.CreateDefaultDimensionResource(DefaultDimension, Resource."No.", DimensionValue."Dimension Code", DimensionValue.Code);
        SheetNo := CreateSheet(Resource."No.", CalcDate('<-CW>', WorkDate()), UserId());
        CreateLine(SheetNo, 10000, 'Approved');
        Line.Get(SheetNo, 10000);
        Line.Type := Line.Type::Job;
        Line."Job No." := Project."No.";
        Line."Job Task No." := Task."Job Task No.";
        Line.Chargeable := Chargeable;
        Line.Modify();
        for Day := 0 to Days - 1 do begin
            Detail.Init();
            Detail."Time Sheet No." := SheetNo;
            Detail."Time Sheet Line No." := Line."Line No.";
            Detail.Date := WorkDate() + Day;
            Detail.CopyFromTimeSheetLine(Line);
            Detail.Validate(Quantity, 2);
            Detail.Insert(true);
        end;
        CreateNativeJournal(Request);
        Series.Init();
        Series.Code := CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Series.Code));
        Series."Default Nos." := true;
        Series.Insert(true);
        SeriesLine.Init();
        SeriesLine."Series Code" := Series.Code;
        SeriesLine."Line No." := 10000;
        SeriesLine."Starting No." := 'W172000001';
        SeriesLine."Ending No." := 'W172999999';
        SeriesLine."Increment-by No." := 1;
        SeriesLine.Insert(true);
        Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        Batch.Validate("No. Series", Series.Code);
        Batch.Modify(true);
        Request.Add('timeSheetNo', SheetNo);
    end;

    local procedure Call172(Request: JsonObject; Preview: Boolean): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        if Preview then
            exit(DispatchPreview224(Request))
        else
            exit(DispatchTransfer225(Request));
        exit(TempArgument.GetResponseJson());
    end;

    /// <summary>Issue #225: TransferToJournal needs a licensed caller, so it runs through Foundation dispatch (no forged licence state).</summary>
    local procedure DispatchTransfer225(Request: JsonObject) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        RequestText: Text;
        ResponseText: Text;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Commit();
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.TimeSheet.TransferToJournal", "Message Version ori"::"1.0", '', 'XTSTRANSFER225', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    [Test]
    procedure Scenario_AC1_AC2_299_WrongExpectedCountIsConfirmationMismatch()
    var
        JournalLine: Record "Job Journal Line";
        Request: JsonObject;
        Response: JsonObject;
        PreviousLanguage: Integer;
        Language: Integer;
        WrongCount: Integer;
        OriginalDate: Date;
    begin
        // Story #299 AC1/AC2 | Risk: a wrong count blamed on the batch or on a day
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        PreviousLanguage := GlobalLanguage();
        Fixture172(Request, true, 3);
        Request.Add('expectedCount', 9);
        for Language := 1 to 2 do begin
            if Language = 1 then
                GlobalLanguage(1033)
            else
                GlobalLanguage(1039);
            // Too many and zero are both wrong for three days.
            foreach WrongCount in ListOfCounts299() do begin
                Request.Replace('expectedCount', WrongCount);
                Response := DispatchTransfer225(Request);
                Assert.AreEqual('Error', Response.GetText('status'), 'Refused.');
                Assert.AreEqual('ConfirmationMismatch', Response.GetText('code'), 'Code.');
                Assert.AreEqual('expectedCount', Response.GetText('parameter'), 'Parameter.');
                Assert.AreEqual(Format(WrongCount, 0, 9), Response.GetText('received'), 'Received is the count sent.');
                Assert.AreEqual('3', Response.GetText('expected'), 'Expected is the count of lines.');
                Assert.IsTrue(Response.GetText('nextStep').Contains('Projects.TimeSheet.PreviewPost'), 'Next step is to preview again.');
                Assert.AreEqual(0, Response.GetArray('blockingErrors').Count(), 'No day or batch is blamed.');
                JournalLine.SetRange("Time Sheet No.", Request.GetText('timeSheetNo'));
                Assert.IsTrue(JournalLine.IsEmpty(), 'No line stays.');
                Assert.AreEqual('', LastNoUsed173(Request), 'No number is used.');
            end;
        end;
        GlobalLanguage(PreviousLanguage);
        // The count in the answer transfers the same selection.
        Request.Replace('expectedCount', 3);
        Response := DispatchTransfer225(Request);
        Assert.AreEqual(3, Response.GetInteger('created'), 'The returned count is accepted.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC3_299_TransferHelpListsConfirmationMismatch()
    var
        Implementation: Interface "Msg Contract ori";
        MessageType: Enum "Message Type ori";
        Errors: JsonArray;
        Text: Text;
    begin
        // Story #299 AC3
        MessageType := MessageType::"Projects.TimeSheet.TransferToJournal";
        Implementation := MessageType;
        Assert.IsTrue(Implementation.GetErrors(Errors), 'Errors are documented.');
        Errors.WriteTo(Text);
        Assert.IsTrue(Text.Contains('ConfirmationMismatch'), 'The help of TransferToJournal lists the code.');
        // PreviewPost takes no expectedCount and so never answers it.
        MessageType := MessageType::"Projects.TimeSheet.PreviewPost";
        Implementation := MessageType;
        Clear(Errors);
        Assert.IsTrue(Implementation.GetErrors(Errors), 'Errors are documented.');
        Errors.WriteTo(Text);
        Assert.IsFalse(Text.Contains('ConfirmationMismatch'), 'PreviewPost does not list the code.');
    end;

    local procedure ListOfCounts299() Counts: List of [Integer]
    begin
        Counts.Add(9);
        Counts.Add(0);
    end;

    local procedure Snapshot172(): Text
    var
        Journal: Record "Job Journal Line";
        Project: Record "Job Ledger Entry";
        Planning: Record "Job Planning Line";
        Register: Record "Job Register";
        Resource: Record "Res. Ledger Entry";
        ResourceRegister: Record "Resource Register";
        GL: Record "G/L Entry";
        GLRegister: Record "G/L Register";
        Series: Record "No. Series Line";
        Result: JsonObject;
        SeriesState: JsonArray;
        State: JsonObject;
    begin
        Result.Add('journal', Journal.Count());
        Result.Add('project', Project.Count());
        Result.Add('planning', Planning.Count());
        Result.Add('projectRegister', Register.Count());
        Result.Add('resource', Resource.Count());
        Result.Add('resourceRegister', ResourceRegister.Count());
        Result.Add('gl', GL.Count());
        Result.Add('glRegister', GLRegister.Count());
        if Series.FindSet() then
            repeat
                Clear(State);
                State.Add('series', Series."Series Code");
                State.Add('lineNo', Series."Line No.");
                State.Add('lastNo', Series."Last No. Used");
                State.Add('lastDate', Format(Series."Last Date Used", 0, 9));
                SeriesState.Add(State);
            until Series.Next() = 0;
        Result.Add('series', SeriesState);
        exit(Format(Result));
    end;

    // Issue 224: caller guard. Direct Impl call without a licensed caller is refused before any work.
    [Test]
    procedure Scenario_AC02_224_DirectPreviewImplCallIsRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Library: Codeunit "Projects Test Library ori";
        Impl: Codeunit "TS Preview Post Impl ori";
        Request: JsonObject;
        Before: Text;
        PreviousLanguage: Integer;
        OriginalDate: Date;
        LicenceError: Text;
    begin
        // Story #224 AC2 | Time: controlled WorkDate fixture | Risk: None
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        Fixture172(Request, true, 1);
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the snapshot compares real state
        Before := Snapshot172();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.TimeSheet.PreviewPost";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        LicenceError := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
        WorkDate(OriginalDate);
        Assert.AreEqual(Library.LicenceRefusalText(1033), LicenceError, 'The unlicensed caller is refused.');
        Assert.AreEqual(Before, Snapshot172(), 'A refused direct preview writes nothing.');
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct preview sends no response.');
    end;

    // Issue 224: licensed route through Dispatcher ori succeeds, returns the preview and writes nothing.
    [Test]
    procedure Scenario_AC03_224_DispatcherPreviewSucceeds()
    var
        Request: JsonObject;
        Result: JsonObject;
        Before: Text;
        OriginalDate: Date;
    begin
        // Story #224 AC3 | Time: controlled WorkDate fixture | Risk: None
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        Fixture172(Request, true, 3);
        Commit();
        Before := Snapshot172();
        Result := DispatchPreview224(Request);
        WorkDate(OriginalDate);
        Assert.AreEqual('Success', Result.GetText('status'), 'Dispatched preview succeeds: ' + Format(Result));
        Assert.AreEqual(3, Result.GetInteger('expectedCount'), 'Dispatched preview counts the three approved days.');
        Assert.AreEqual(3, Result.GetArray('lines').Count(), 'Dispatched preview lists the three lines.');
        Assert.AreEqual(Before, Snapshot172(), 'Dispatched preview writes nothing.');
    end;

    /// <summary>Issue #224: PreviewPost needs a licensed caller, so it runs through Foundation dispatch (no forged licence state).</summary>
    local procedure DispatchPreview224(Request: JsonObject) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        RequestText: Text;
        ResponseText: Text;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Commit();
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.TimeSheet.PreviewPost", "Message Version ori"::"1.0", '', 'XTSPREVIEW224', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure HasEntry172(Entries: JsonArray; TableName: Text): Boolean
    var
        Entry: JsonToken;
    begin
        foreach Entry in Entries do
            if Entry.AsObject().GetText('table') = TableName then
                exit(true);
        exit(false);
    end;

    local procedure AssertEntries172(Entries: JsonArray)
    var
        ProjectEntry: Record "Job Ledger Entry";
        ResourceEntry: Record "Res. Ledger Entry";
        Planning: Record "Job Planning Line";
        Suggest: Codeunit "TS Journal Suggest ori";
        EntryToken: JsonToken;
        Entry: JsonObject;
        PostingDate: Date;
    begin
        // Compare observed preview effects with the records created by ordinary BC posting.
        foreach EntryToken in Entries do begin
            Entry := EntryToken.AsObject();
            case Entry.GetText('table') of
                'Job Ledger Entry':
                    begin
                        Evaluate(PostingDate, Entry.GetText('postingDate'), 9);
                        ProjectEntry.SetRange("Job No.", Entry.GetText('projectNo'));
                        ProjectEntry.SetRange("Job Task No.", Entry.GetText('taskNo'));
                        ProjectEntry.SetRange("No.", Entry.GetText('resourceNo'));
                        ProjectEntry.SetRange("Document No.", Entry.GetText('documentNo'));
                        ProjectEntry.SetRange("Posting Date", PostingDate);
                        Assert.AreEqual(1, ProjectEntry.Count(), 'One actual project entry matches each preview entry.');
                        ProjectEntry.FindFirst();
                        Assert.AreEqual(Entry.GetDecimal('quantity'), ProjectEntry.Quantity, 'Project quantity parity.');
                        Assert.AreEqual(Entry.GetDecimal('totalCost'), ProjectEntry."Total Cost", 'Project cost parity.');
                        Assert.AreEqual(Entry.GetDecimal('totalPrice'), ProjectEntry."Total Price", 'Project price parity.');
                        Assert.AreEqual(Format(Entry.GetObject('dimensions')), Format(Suggest.Dimensions(ProjectEntry."Dimension Set ID")), 'Project dimension values parity.');
                    end;
                'Res. Ledger Entry':
                    begin
                        Evaluate(PostingDate, Entry.GetText('postingDate'), 9);
                        ResourceEntry.SetRange("Resource No.", Entry.GetText('resourceNo'));
                        ResourceEntry.SetRange("Document No.", Entry.GetText('documentNo'));
                        ResourceEntry.SetRange("Posting Date", PostingDate);
                        Assert.AreEqual(1, ResourceEntry.Count(), 'One actual resource entry matches each preview entry.');
                        ResourceEntry.FindFirst();
                        Assert.AreEqual(Format(Entry.GetObject('dimensions')), Format(Suggest.Dimensions(ResourceEntry."Dimension Set ID")), 'Resource dimension values parity.');
                        Assert.AreEqual(Entry.GetDecimal('quantity'), ResourceEntry.Quantity, 'Resource quantity parity.');
                        Assert.AreEqual(Entry.GetDecimal('totalCost'), ResourceEntry."Total Cost", 'Resource cost parity.');
                        Assert.AreEqual(Entry.GetDecimal('totalPrice'), ResourceEntry."Total Price", 'Resource price parity.');
                    end;
                'Job Planning Line':
                    begin
                        Planning.Get(Entry.GetText('projectNo'), Entry.GetText('taskNo'), Entry.GetInteger('lineNo'));
                        Assert.AreEqual(Entry.GetText('resourceNo'), Planning."No.", 'Planning resource parity.');
                        Assert.AreEqual(Entry.GetDecimal('quantity'), Planning.Quantity, 'Planning quantity parity.');
                        Assert.AreEqual(Entry.GetDecimal('totalCost'), Planning."Total Cost", 'Planning cost parity.');
                        Assert.AreEqual(Entry.GetDecimal('totalPrice'), Planning."Line Amount", 'Planning price parity.');
                        Assert.AreEqual(Entry.GetText('lineType'), Planning."Line Type".Names().Get(Planning."Line Type".Ordinals().IndexOf(Planning."Line Type".AsInteger())), 'Planning line type parity.');
                    end;
            end;
        end;
    end;

    local procedure Numbering172(Method: Text; Occupied: Boolean; JobNumbers: Boolean; DateBoundary: Boolean)
    var
        Setup: Record "Jobs Setup";
        Line: Record "Job Journal Line";
        Existing: Record "Job Journal Line";
        Batch: Record "Job Journal Batch";
        Series: Record "No. Series Line";
        SheetLine: Record "Time Sheet Line";
        OtherLine: Record "Time Sheet Line";
        OtherDetail: Record "Time Sheet Detail";
        PostBatch: Codeunit "Job Jnl.-Post Batch";
        NoSeriesBatch: Codeunit "No. Series - Batch";
        Request: JsonObject;
        Preview: JsonObject;
        Transfer: JsonObject;
        Numbers: List of [Text];
        Rows: JsonArray;
        Row: JsonToken;
        BeforeNo: Code[20];
        BeforeLine: Text;
        ExpectedNextNo: Code[20];
        OtherSheet: Code[20];
        Day: Integer;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (Friday to Sunday otherwise overflow it).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        Fixture172(Request, true, 3);
        SheetLine.Get(Request.GetText('timeSheetNo'), 10000);
        OtherSheet := CreateSheet(CreateResource(true), CalcDate('<-CW>', WorkDate()), UserId());
        OtherLine := SheetLine;
        OtherLine."Time Sheet No." := OtherSheet;
        OtherLine.Insert();
        for Day := 0 to 2 do begin
            OtherDetail.Init();
            OtherDetail."Time Sheet No." := OtherSheet;
            OtherDetail."Time Sheet Line No." := 10000;
            OtherDetail.Date := WorkDate() + Day;
            OtherDetail.CopyFromTimeSheetLine(OtherLine);
            OtherDetail.Validate(Quantity, 2);
            OtherDetail.Insert(true);
        end;
        Request.Remove('timeSheetNo');
        Request.Add('projectNo', SheetLine."Job No.");
        if DateBoundary then begin
            Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
            Series.SetRange("Series Code", Batch."No. Series");
            Series.FindFirst();
            Series."Line No." := 20000;
            Series."Starting Date" := WorkDate() + 1;
            Series."Starting No." := 'W172B00001';
            Series."Ending No." := 'W172B99999';
            Series.Insert();
            Series.Reset();
        end;
        Setup.Get();
        Setup."Document No. Is Job No." := JobNumbers;
        Setup.Modify();
        Request.Add('documentNoMethod', Method);
        if Occupied then begin
            Request.Add('endingDate', Format(WorkDate(), 0, 9));
            Transfer := Call172(Request, false);
            Assert.AreEqual('Success', Transfer.GetText('status'), 'Create occupied prefix.');
            Existing.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
            Existing.FindFirst();
            BeforeLine := Format(Existing);
            Request.Remove('endingDate');
        end;
        Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        Series.SetRange("Series Code", Batch."No. Series");
        Series.FindFirst();
        BeforeNo := Series."Last No. Used";
        Preview := Call172(Request, true);
        Assert.AreEqual('Success', Preview.GetText('status'), 'Numbering preview must post: ' + Format(Preview));
        Transfer := Call172(Request, false);
        Assert.AreEqual('Success', Transfer.GetText('status'), 'Numbering transfer succeeds.');
        Assert.AreEqual(Format(Preview.GetArray('lines')), Format(Transfer.GetArray('lines')), 'Preview and transfer use identical series numbers.');
        Series.FindFirst();
        Assert.AreEqual(BeforeNo, Series."Last No. Used", 'Neither preview nor transfer consumes series numbers.');
        if Occupied then begin
            Existing.Get(Existing."Journal Template Name", Existing."Journal Batch Name", Existing."Line No.");
            Assert.AreEqual(BeforeLine, Format(Existing), 'Occupied line is untouched.');
        end;
        Rows := Transfer.GetArray('lines');
        foreach Row in Rows do
            if not Numbers.Contains(Row.AsObject().GetText('documentNo')) then
                Numbers.Add(Row.AsObject().GetText('documentNo'));
        case Method of
            'Single':
                Assert.AreEqual(1, Numbers.Count(), 'Single has one new document number.');
            'ByDate':
                Assert.AreEqual(Rows.Count() / 2, Numbers.Count(), 'Two resources share each date number.');
            else
                Assert.AreEqual(Rows.Count(), Numbers.Count(), 'Standard gives every resource/day its own number.');
        end;
        Line.SetRange("Journal Template Name", Batch."Journal Template Name");
        Line.SetRange("Journal Batch Name", Batch.Name);
        Line.FindFirst();
        PostBatch.Run(Line);
        Clear(PostBatch);
        Assert.AreEqual(0, Line.Count(), 'Standard posting accepts every group without renumbering.');
        AssertEntries172(Preview.GetArray('entries'));
        // A later transfer must continue from the number consumed by standard posting.
        OtherDetail.Init();
        OtherDetail."Time Sheet No." := OtherSheet;
        OtherDetail."Time Sheet Line No." := 10000;
        OtherDetail.Date := WorkDate() + 3;
        OtherDetail.CopyFromTimeSheetLine(OtherLine);
        OtherDetail.Validate(Quantity, 2);
        OtherDetail.Insert(true);
        OtherLine.Get(OtherSheet, 10000);
        OtherLine.Posted := false;
        OtherLine.Modify();
        ExpectedNextNo := NoSeriesBatch.GetNextNo(Batch."No. Series", OtherDetail.Date);
        Preview := Call172(Request, true);
        Transfer := Call172(Request, false);
        Assert.AreEqual('Success', Transfer.GetText('status'), 'Next transfer succeeds after posting.');
        Assert.AreEqual(Format(Preview.GetArray('lines')), Format(Transfer.GetArray('lines')), 'Next preview and transfer agree.');
        Rows := Transfer.GetArray('lines');
        Assert.AreEqual(1, Rows.Count(), 'Only the new day remains.');
        Rows.Get(0, Row);
        Assert.AreEqual(ExpectedNextNo, Row.AsObject().GetText('documentNo'), 'Next call continues the consumed series.');
        Line.FindFirst();
        PostBatch.Run(Line);
        Clear(PostBatch);
        Assert.AreEqual(0, Line.Count(), 'The next transferred batch also posts without renumbering.');
        WorkDate(OriginalDate);
    end;

    [EventSubscriber(ObjectType::Report, Report::"Suggest Job Jnl. Lines", OnAfterTransferTimeSheetDetailToJobJnlLine, '', false, false)]
    local procedure ExtensionField172(var JobJournalLine: Record "Job Journal Line"; JobJournalTemplate: Record "Job Journal Template"; var TempTimeSheetLine: Record "Time Sheet Line" temporary; TimeSheetDetail: Record "Time Sheet Detail"; JobJournalBatch: Record "Job Journal Batch"; var LineNo: Integer)
    begin
        JobJournalLine.Description := 'EXTENSION172';
        if Discount172 <> 0 then
            JobJournalLine.Validate("Line Discount %", Discount172);
        // The standard report walks every approved sheet in range; only the sheet under test owns the planning line.
        if (PlanningLink172 <> 0) and (TimeSheetDetail."Time Sheet No." = PlanningSheet172) then
            JobJournalLine.Validate("Job Planning Line No.", PlanningLink172);
    end;

    [Test]
    procedure Scenario_AC08_172_ExistingLineBlocksWholePreview()
    var
        Line: Record "Job Journal Line";
        Request: JsonObject;
        Result: JsonObject;
        Before: Text;
        Errors: JsonArray;
        Failure: JsonToken;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #172 AC08 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 3);
        Request.Add('endingDate', Format(WorkDate(), 0, 9));
        Result := Call172(Request, false);
        Assert.AreEqual('Success', Result.GetText('status'), 'One waiting source line.');
        Line.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        Line.FindFirst();
        Line."Job Task No." := '';
        Line.Modify();
        Request.Remove('endingDate');
        Before := Snapshot172();
        Result := Call172(Request, true);
        Assert.AreEqual('Error', Result.GetText('status'), 'An existing invalid line blocks whole-batch preview.');
        Errors := Result.GetArray('blockingErrors');
        Errors.Get(0, Failure);
        Assert.IsFalse(Failure.AsObject().Contains('timeSheetNo'), 'An existing non-source line has no fabricated source day.');
        Assert.AreEqual(Line."Line No.", Failure.AsObject().GetInteger('journalLineNo'), 'Error identifies the existing journal line.');
        Assert.AreEqual(Before, Snapshot172(), 'Preview failure leaves no suggestions or posted effects.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC03_172_SourceDayErrorIsAttributed()
    var
        Header: Record "Time Sheet Header";
        Resource: Record Resource;
        Request: JsonObject;
        Result: JsonObject;
        Errors: JsonArray;
        Failure: JsonToken;
        Before: Text;
    begin
        // Story #172 AC03 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Header.Get(Request.GetText('timeSheetNo'));
        Resource.Get(Header."Resource No.");
        Resource.Blocked := true;
        Resource.Modify();
        Before := Snapshot172();
        Result := Call172(Request, true);
        Assert.AreEqual('Error', Result.GetText('status'), 'Blocked source resource refuses.');
        Errors := Result.GetArray('blockingErrors');
        Errors.Get(0, Failure);
        Assert.AreEqual(Header."No.", Failure.AsObject().GetText('timeSheetNo'), 'Error identifies source time sheet.');
        Assert.AreEqual(10000, Failure.AsObject().GetInteger('timeSheetLineNo'), 'Error identifies source line.');
        Assert.AreEqual(Format(WorkDate(), 0, 9), Failure.AsObject().GetText('date'), 'Error identifies source day.');
        Assert.AreEqual(Before, Snapshot172(), 'Source error leaves no writes.');
        Resource.Blocked := false;
        Resource.Modify();
    end;

    [Test]
    procedure Scenario_AC05_172_UnrelatedInvalidSourceDoesNotStopSelection()
    var
        Header: Record "Time Sheet Header";
        Resource: Record Resource;
        Foreign: JsonObject;
        Request: JsonObject;
        Result: JsonObject;
        Transfer: JsonObject;
    begin
        // Story #172 AC05 (round-3 source-error ruling) | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Foreign, true, 1);
        Header.Get(Foreign.GetText('timeSheetNo'));
        Resource.Get(Header."Resource No.");
        Resource.Blocked := true;
        Resource.Modify();
        Fixture172(Request, true, 1);
        Result := Call172(Request, true);
        Assert.AreEqual('Success', Result.GetText('status'), 'Excluded invalid source does not stop preview: ' + Format(Result));
        Transfer := Call172(Request, false);
        Assert.AreEqual('Success', Transfer.GetText('status'), 'Excluded invalid source does not stop transfer: ' + Format(Transfer));
        Resource.Blocked := false;
        Resource.Modify();
    end;

    [Test]
    procedure Scenario_AC05_172_ExcludedSameSourceInvalidLines()
    var
        Header: Record "Time Sheet Header";
        Selected: Record "Time Sheet Line";
        ForeignLine: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        WorkType: Record "Work Type";
        Waiting: Record "Job Journal Line";
        Request: JsonObject;
        OtherBatch: JsonObject;
        Preview: JsonObject;
        Transfer: JsonObject;
        OtherSheet: Code[20];
        Before: Text;
    begin
        // Story #172 AC05 | Time: same resource/project/task/day | Risk: None
        Fixture172(Request, true, 1);
        Header.Get(Request.GetText('timeSheetNo'));
        Selected.Get(Header."No.", 10000);
        WorkType.Init();
        WorkType.Code := CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(WorkType.Code));
        WorkType.Insert();
        // Both an excluded sheet and an excluded line of the selected sheet have a deleted work type.
        OtherSheet := CreateSheet(Header."Resource No.", Header."Starting Date", UserId());
        ForeignLine := Selected;
        ForeignLine."Time Sheet No." := OtherSheet;
        ForeignLine."Work Type Code" := WorkType.Code;
        ForeignLine.Insert();
        Detail.Get(Header."No.", 10000, WorkDate());
        Detail."Time Sheet No." := OtherSheet;
        Detail.CopyFromTimeSheetLine(ForeignLine);
        Detail.Insert();
        ForeignLine."Time Sheet No." := Header."No.";
        ForeignLine."Line No." := 20000;
        ForeignLine.Insert();
        Detail."Time Sheet No." := Header."No.";
        Detail."Time Sheet Line No." := 20000;
        Detail.CopyFromTimeSheetLine(ForeignLine);
        Detail.Insert();
        WorkType.Delete();
        // The invalid line in the selected sheet is already queued elsewhere and must be skipped.
        CreateNativeJournal(OtherBatch);
        Waiting.Init();
        Waiting."Journal Template Name" := CopyStr(OtherBatch.GetText('journalTemplate'), 1, MaxStrLen(Waiting."Journal Template Name"));
        Waiting."Journal Batch Name" := CopyStr(OtherBatch.GetText('journalBatch'), 1, MaxStrLen(Waiting."Journal Batch Name"));
        Waiting."Line No." := 10000;
        Waiting."Time Sheet No." := Header."No.";
        Waiting."Time Sheet Line No." := 20000;
        Waiting."Time Sheet Date" := WorkDate();
        Waiting.Insert();
        Before := Snapshot172();
        Preview := Call172(Request, true);
        Assert.AreEqual('Success', Preview.GetText('status'), 'Excluded invalid sheet never reaches validation: ' + Format(Preview));
        Assert.AreEqual(1, Preview.GetInteger('created'), 'Only selected sheet is previewed.');
        Assert.AreEqual(1, Preview.GetArray('skipped').Count(), 'Invalid queued day is skipped before report validation.');
        Assert.AreEqual(Before, Snapshot172(), 'Preview leaves no changes.');
        Transfer := Call172(Request, false);
        Assert.AreEqual('Success', Transfer.GetText('status'), 'Excluded invalid sheet does not stop transfer: ' + Format(Transfer));
        Assert.AreEqual(Format(Preview.GetArray('lines')), Format(Transfer.GetArray('lines')), 'Selection and numbering agree.');
    end;

    [Test]
    procedure Scenario_AC16_172_FirstSeriesStartsInsideWeek()
    begin
        // Story #172 AC16 | Time: first valid series date is Thursday | Risk: None
        FirstSeriesInsideWeek172('Standard');
        FirstSeriesInsideWeek172('ByDate');
        FirstSeriesInsideWeek172('Single');
    end;

    local procedure FirstSeriesInsideWeek172(Method: Text)
    var
        Setup: Record "Jobs Setup";
        Batch: Record "Job Journal Batch";
        Series: Record "No. Series Line";
        Journal: Record "Job Journal Line";
        PostBatch: Codeunit "Job Jnl.-Post Batch";
        Request: JsonObject;
        Preview: JsonObject;
        Transfer: JsonObject;
        OriginalDate: Date;
        Before: Text;
    begin
        OriginalDate := WorkDate();
        WorkDate(DMY2Date(27, 1, 2028));
        Fixture172(Request, true, 3);
        Setup.Get();
        Setup."Document No. Is Job No." := false;
        Setup.Modify();
        Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        Series.SetRange("Series Code", Batch."No. Series");
        Series.FindFirst();
        Series."Starting Date" := WorkDate();
        Series.Modify();
        Request.Add('documentNoMethod', Method);
        Before := Snapshot172();
        Preview := Call172(Request, true);
        Assert.AreEqual('Success', Preview.GetText('status'), 'First series is valid on the selected posting date: ' + Format(Preview));
        Assert.AreEqual(Before, Snapshot172(), 'Preview rolls back the batch and posting effects.');
        Transfer := Call172(Request, false);
        Assert.AreEqual('Success', Transfer.GetText('status'), 'Midweek series transfer succeeds: ' + Format(Transfer));
        Assert.AreEqual(3, Transfer.GetInteger('created'), 'All selected days are transferred.');
        Assert.AreEqual(Format(Preview.GetArray('lines')), Format(Transfer.GetArray('lines')), 'Both paths assign the same numbers.');
        Series.FindFirst();
        Assert.AreEqual('', Series."Last No. Used", 'Neither operation consumes the series.');
        Journal.SetRange("Journal Template Name", Batch."Journal Template Name");
        Journal.SetRange("Journal Batch Name", Batch.Name);
        Journal.FindFirst();
        PostBatch.Run(Journal);
        Assert.AreEqual(0, Journal.Count(), 'Standard posting accepts the transferred numbers.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC11_172_PostRoleAndReadCanTransferAndPreview()
    var
        Journal: Record "Job Journal Line";
        PermissionsMock: Codeunit "Permissions Mock";
        Request: JsonObject;
        Preview: JsonObject;
        Transfer: JsonObject;
    begin
        // Story #172 AC11 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Commit();
        PermissionsMock.Start();
        PermissionsMock.ClearAssignments();
        // Standard BC user baseline includes installed Microsoft app setup reads.
        // Prove it provides no project-journal writes before adding the feature roles.
        PermissionsMock.Assign('All Objects');
        PermissionsMock.Assign('D365 BASIC');
        Assert.IsFalse(Journal.WritePermission(), 'The standard user baseline grants no journal writes.');
        PermissionsMock.Assign('BIFROST Read ori');
        PermissionsMock.Assign('PROJ TS POST ori');
        Preview := Call172(Request, true);
        Transfer := Call172(Request, false);
        PermissionsMock.Stop();
        Assert.AreEqual('Success', Preview.GetText('status'), 'Posting role can preview: ' + Format(Preview));
        Assert.AreEqual('Success', Transfer.GetText('status'), 'Posting role can transfer: ' + Format(Transfer));
    end;

    [Test]
    procedure Scenario_AC11_172_ReadWithoutJournalRightsRefused()
    var
        Journal: Record "Job Journal Line";
        PermissionsMock: Codeunit "Permissions Mock";
        Request: JsonObject;
        Preview: JsonObject;
        Transfer: JsonObject;
    begin
        // Story #172 AC11 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Commit();
        PermissionsMock.Start();
        PermissionsMock.ClearAssignments();
        // Standard BC user baseline includes installed Microsoft app setup reads.
        // Prove it provides no project-journal writes before adding the feature roles.
        PermissionsMock.Assign('All Objects');
        PermissionsMock.Assign('D365 BASIC');
        Assert.IsFalse(Journal.WritePermission(), 'The standard user baseline grants no journal writes.');
        PermissionsMock.Assign('BIFROST Read ori');
        Preview := Call172(Request, true);
        Transfer := Call172(Request, false);
        PermissionsMock.Stop();
        Assert.AreEqual('PermissionDenied', Preview.GetText('code'), 'Read role lacks journal writes.');
        Assert.AreEqual('PermissionDenied', Transfer.GetText('code'), 'Transfer requires journal writes.');
        Assert.IsTrue(Format(Preview).Contains('PROJ TS POST ori'), 'Permission refusal names the required role.');
    end;

    [Test]
    procedure Scenario_AC16_AC18_172_StandardDateBoundary()
    begin
        // Story #172 AC16/18 | Time: controlled WorkDate fixture | Risk: None
        Numbering172('Standard', false, true, true);
    end;

    [Test]
    procedure Scenario_AC16_AC18_172_ByDateDateBoundary()
    begin
        // Story #172 AC16/18 | Time: controlled WorkDate fixture | Risk: None
        Numbering172('ByDate', false, true, true);
    end;

    [Test]
    procedure Scenario_AC16_AC18_172_SingleDateBoundary()
    begin
        // Story #172 AC16/18 | Time: controlled WorkDate fixture | Risk: None
        Numbering172('Single', false, true, true);
    end;

    [Test]
    procedure Mcp172SeedChargeable()
    begin
        Seed172Mcp(true);
    end;

    [Test]
    procedure Mcp172SeedNonChargeable()
    begin
        Seed172Mcp(false);
    end;

    local procedure Seed172Mcp(Chargeable: Boolean)
    var
        Batch: Record "Job Journal Batch";
        Request: JsonObject;
    begin
        Fixture172(Request, Chargeable, 3);
        Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        if Chargeable then
            Batch.Description := 'W7TS172-C:' + Request.GetText('timeSheetNo')
        else
            Batch.Description := 'W7TS172-N:' + Request.GetText('timeSheetNo');
        Batch.Modify();
        Commit();
    end;

    [Test]
    procedure Scenario_AC14_172_LinkedPlanningLineRetainsType()
    var
        Planning: Record "Job Planning Line";
        Line: Record "Job Journal Line";
        PostBatch: Codeunit "Job Jnl.-Post Batch";
        Subscriber: Codeunit "TS Native Bulk Tests";
        Request: JsonObject;
        Result: JsonObject;
        Transfer: JsonObject;
        Rows: JsonArray;
        Row: JsonToken;
    begin
        // Story #172 AC14 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Planning172(Request, Planning);
        Planning.Validate("Line Type", Planning."Line Type"::"Both Budget and Billable");
        Planning.Validate("Usage Link", true);
        Planning.Modify(true);
        Subscriber.SetPlanningLink172(Planning."Line No.", CopyStr(Request.GetText('timeSheetNo'), 1, 20));
        BindSubscription(Subscriber);
        Result := Call172(Request, true);
        Transfer := Call172(Request, false);
        UnbindSubscription(Subscriber);
        Assert.AreEqual('Success', Result.GetText('status'), 'Linked preview succeeds: ' + Format(Result));
        Rows := Result.GetArray('lines');
        Rows.Get(0, Row);
        Assert.AreEqual(Planning."Line No.", Row.AsObject().GetInteger('planningLineNo'), 'The standard-report link is retained.');
        Assert.AreEqual('Both Budget and Billable', Row.AsObject().GetText('lineType'), 'Linked lines keep the standard linked planning line type.');
        Assert.IsFalse(HasEntry172(Result.GetArray('entries'), 'Job Planning Line'), 'Preview does not invent an extra planning line for retained link.');
        Assert.AreEqual(1, Result.GetArray('warnings').Count(), 'Retained link reports one exception, without the duplicate-billable warning.');
        Line.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        Line.FindFirst();
        PostBatch.Run(Line);
        Clear(PostBatch);
        Planning.SetRange("Job No.", Planning."Job No.");
        Assert.AreEqual(1, Planning.Count(), 'Standard posting uses the existing planning line.');
    end;

    [Test]
    procedure Scenario_AC15_172_UnlinkedBillablePlanningWarns()
    var
        Planning: Record "Job Planning Line";
        Line: Record "Job Journal Line";
        PostBatch: Codeunit "Job Jnl.-Post Batch";
        Request: JsonObject;
        Result: JsonObject;
        Transfer: JsonObject;
    begin
        // Story #172 AC15 | Time: controlled WorkDate fixture | Risk: None
        Fixture172(Request, true, 1);
        Planning172(Request, Planning);
        Result := Call172(Request, true);
        Assert.AreEqual('Success', Result.GetText('status'), 'Unlinked preview succeeds: ' + Format(Result));
        Assert.AreEqual(1, Result.GetArray('warnings').Count(), 'Existing billable work warns about another billable planning line.');
        Assert.IsTrue(HasEntry172(Result.GetArray('entries'), 'Job Planning Line'), 'Actual new planning line is captured.');
        Transfer := Call172(Request, false);
        Assert.AreEqual('Success', Transfer.GetText('status'), 'Transfer preserves the unlinked Billable line.');
        Line.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        Line.FindFirst();
        PostBatch.Run(Line);
        Clear(PostBatch);
        Planning.SetRange("Job No.", Planning."Job No.");
        Planning.SetFilter("Line Type", '%1|%2', Planning."Line Type"::Billable, Planning."Line Type"::"Both Budget and Billable");
        Assert.AreEqual(2, Planning.Count(), 'Standard posting creates the second billable line warned about.');
    end;

    local procedure Planning172(Request: JsonObject; var Planning: Record "Job Planning Line")
    var
        Header: Record "Time Sheet Header";
        SheetLine: Record "Time Sheet Line";
        LibraryTimeSheet: Codeunit "Library - Time Sheet";
    begin
        Header.Get(Request.GetText('timeSheetNo'));
        SheetLine.Get(Header."No.", 10000);
        LibraryTimeSheet.CreateJobPlanningLine(Planning, SheetLine."Job No.", SheetLine."Job Task No.", Header."Resource No.", WorkDate());
        Planning.Validate("Line Type", Planning."Line Type"::Billable);
        Planning.Validate(Quantity, 10);
        Planning.Modify(true);
    end;

    /// <summary>Configures the scoped report subscriber for the retained planning-link acceptance test.</summary>
    procedure SetPlanningLink172(LineNo: Integer; SheetNo: Code[20])
    begin
        PlanningLink172 := LineNo;
        PlanningSheet172 := SheetNo;
    end;

    [Test]
    procedure Mcp172SeedConcurrent()
    var
        Batch: Record "Job Journal Batch";
        Request: JsonObject;
        OtherRequest: JsonObject;
    begin
        Fixture172(Request, true, 1);
        Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        Batch.Description := 'W7TS172-X:' + Request.GetText('timeSheetNo');
        Batch.Modify();
        CreateNativeJournal(OtherRequest);
        Batch.Get(OtherRequest.GetText('journalTemplate'), OtherRequest.GetText('journalBatch'));
        Batch.Description := 'W7TS172-X:' + Request.GetText('timeSheetNo');
        Batch.Modify();
        Commit();
    end;

    [Test]
    procedure Mcp172CleanupOwnedFixture()
    var
        PostedEntry: Record "Job Ledger Entry";
        Batch: Record "Job Journal Batch";
        Journal: Record "Job Journal Line";
        Header: Record "Time Sheet Header";
        SheetLine: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Resource: Record Resource;
        Project: Record Job;
        Task: Record "Job Task";
        Planning: Record "Job Planning Line";
        Series: Record "No. Series";
        SeriesLine: Record "No. Series Line";
        JournalTemplateRecord: Record "Job Journal Template";
        SourceSheet: Code[20];
        SourceResource: Code[20];
        SourceProject: Code[20];
    begin
        // Restore the deliberate blocked-resource fixture from interrupted earlier runs.
        Header.SetFilter("No.", 'W17*');
        if Header.FindSet() then
            repeat
                if Resource.Get(Header."Resource No.") then
                    if Resource.Blocked then begin
                        Resource.Blocked := false;
                        Resource.Modify();
                    end;
            until Header.Next() = 0;
        Header.Reset();
        Batch.SetFilter(Description, 'W7TS172-*');
        if Batch.FindSet() then
            repeat
                SourceSheet := CopyStr(Batch.Description, StrPos(Batch.Description, ':') + 1, 20);
                if Header.Get(SourceSheet) then begin
                    SheetLine.Get(SourceSheet, 10000);
                    SourceResource := Header."Resource No.";
                    SourceProject := SheetLine."Job No.";
                    Journal.Reset();
                    Journal.SetRange("Time Sheet No.", SourceSheet);
                    Journal.DeleteAll(true);
                    // #173: a fixture posted by Projects.TimeSheet.Post keeps its project, resource and sheet;
                    // BC does not delete records with ledger entries in an open fiscal year. Journal, batch and series go.
                    PostedEntry.SetRange("Job No.", SourceProject);
                    if PostedEntry.IsEmpty() then begin
                        Detail.SetRange("Time Sheet No.", SourceSheet);
                        Detail.DeleteAll();
                        SheetLine.Delete(false);
                        Header.Delete(false);
                        Planning.SetRange("Job No.", SourceProject);
                        Planning.DeleteAll(true);
                        Resource.Get(SourceResource);
                        Resource.Delete(true);
                        Task.SetRange("Job No.", SourceProject);
                        Task.DeleteAll(true);
                        Project.Get(SourceProject);
                        Project.Delete(true);
                    end;
                end;
                if Batch."No. Series" <> '' then begin
                    SeriesLine.SetRange("Series Code", Batch."No. Series");
                    SeriesLine.DeleteAll(true);
                    Series.Get(Batch."No. Series");
                    Batch.Delete(true);
                    Series.Delete(true);
                end else
                    Batch.Delete(true);
                JournalTemplateRecord.Get(Batch."Journal Template Name");
                JournalTemplateRecord.Delete(true);
            until Batch.Next() = 0;
        // Retire approved hours from this codeunit’s native W17 fixtures before legacy unfiltered Post tests.
        SheetLine.Reset();
        SheetLine.SetFilter("Time Sheet No.", 'W17*');
        SheetLine.SetRange(Type, SheetLine.Type::Job);
        SheetLine.SetRange(Posted, false);
        SheetLine.SetRange(Status, SheetLine.Status::Approved);
        SheetLine.ModifyAll(Status, SheetLine.Status::Open);
        Commit();
    end;

    // [Test]
    // procedure LegacyArchive_WarnsToUseNativeName()
    // var
        // TempArgument: Record "Message Argument ori" temporary;
        // Request: JsonObject;
        // Response: JsonObject;
    // begin
        // Execute(TempArgument, "Message Type ori"::"Clockify.TimeSheet.Archive", Request);
        // Response := TempArgument.GetResponseJson();
        // Assert.AreEqual('Success', ReadText(Response, 'status'), 'The old archive name should still succeed.');
        // Assert.IsTrue(ReadText(Response, 'warnings').Contains('DeprecatedParameter'), 'The old name should warn DeprecatedParameter.');
        // Assert.IsTrue(ReadText(Response, 'warnings').Contains(GetExpectedNextStep('Use the native name.')), 'The warning next step should name the native name.');
    // end;

    [Test]
    procedure NativeArchive_HasNoLegacyWarning()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Response := DispatchArchive211(Request);
        Assert.AreEqual('Success', ReadText(Response, 'status'), 'The native archive name should succeed.');
        Assert.AreEqual('', ReadText(Response, 'warnings'), 'The native name should not add the legacy warning.');
    end;

    [Test]
    procedure Scenario_AC04_ReopenWrongDate_RefusesWithoutWriting()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        // Story #67, AC04 | Time: no date-dependent setup | Risk: None
        // [GIVEN] A boolean where the optional cutoff date belongs.
        Request.Add('endingDateTo', true);
        // [WHEN] The native message is executed.
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheet.Reopen", Request);
        // [THEN] The type returns a structured refusal before starting the write runner.
        AssertRefusal(TempArgument, 'InvalidParameterFormat', 'endingDateTo', 'Send the key with the documented type.');
    end;

    [Test]
    procedure Scenario_AC04_PostWrongTemplate_RefusesWithoutWriting()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        // Story #67, AC04 | Time: no date-dependent setup | Risk: None
        // [GIVEN] A numeric journal template.
        Request.Add('journalTemplate', 42);
        // [WHEN] The native message is executed.
        DispatchPost(TempArgument, Request);
        // [THEN] The numeric value is refused rather than coerced or truncated.
        AssertRefusal(TempArgument, 'InvalidParameterFormat', 'journalTemplate', 'Send the key with the documented type.');
    end;

    [Test]
    procedure Scenario_AC04_PostMissingTemplate_IsMissingParameter()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        // Story #33 | Time: no date-dependent setup | Risk: None
        // [GIVEN] A batch without a template; Projects has no setup fallback.
        Request.Add('journalBatch', 'DEFAULT');
        // [WHEN] The native message is executed.
        DispatchPost(TempArgument, Request);
        // [THEN] The missing template is named.
        AssertRefusal(TempArgument, 'MissingParameter', 'journalTemplate', 'Send the missing key.');
    end;

    [Test]
    procedure Scenario_AC04_PostMissingBatch_IsMissingParameter()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        // Story #33 | Time: no date-dependent setup | Risk: None
        // [GIVEN] A template without a batch.
        Request.Add('journalTemplate', 'JOB');
        // [WHEN] The native message is executed.
        DispatchPost(TempArgument, Request);
        // [THEN] The missing batch is named.
        AssertRefusal(TempArgument, 'MissingParameter', 'journalBatch', 'Send the missing key.');
    end;

    [Test]
    procedure Scenario_AC04_PostContract_RequiresJournalKeysAndNamesFullRole()
    var
        Contract: Interface "Msg Contract ori";
        Effect: JsonObject;
        Parameters: JsonArray;
        Entry: JsonToken;
        FoundTemplate: Boolean;
        FoundBatch: Boolean;
    begin
        // Story #33 | Time: no date-dependent setup | Risk: None
        // [GIVEN] The published Post contract.
        Contract := "Message Type ori"::"Projects.TimeSheet.Post";
        Assert.IsTrue(Contract.GetParameters(Parameters), 'Post declares parameters.');
        // [THEN] Both journal keys are required.
        foreach Entry in Parameters do begin
            if Entry.AsObject().GetText('name') = 'journalTemplate' then begin
                FoundTemplate := true;
                Assert.IsTrue(Entry.AsObject().GetBoolean('required'), 'journalTemplate is required.');
            end;
            if Entry.AsObject().GetText('name') = 'journalBatch' then begin
                FoundBatch := true;
                Assert.IsTrue(Entry.AsObject().GetBoolean('required'), 'journalBatch is required.');
            end;
        end;
        Assert.IsTrue(FoundTemplate and FoundBatch, 'Both journal keys are declared.');
        // [THEN] The advertised role is the Foundation role the Projects extension grants.
        Contract.GetEffect(Effect);
        Assert.AreEqual('BIFROST Full ori, PROJ TS ADMIN ori', Effect.GetText('permissionSet'), 'The permission sets name the Foundation role and the Base App data set (#65).');
    end;

    /// <summary>Verifies Post describes documentNoMethod without the preview promise that the series is never saved, and lists its response fields (#173 review).</summary>
    [Test]
    procedure Scenario_AC08_173_PostHelp_DescribesSeriesAndResponse()
    var
        Contract: Interface "Msg Contract ori";
        Response: JsonObject;
        Parameters: JsonArray;
        Fields: JsonToken;
        Entry: JsonToken;
        MethodCount: Integer;
        PreviousLanguage: Integer;
        LanguageIndex: Integer;
        FieldNames: Text;
        ExpectedNumberingText: Text;
        HasParameters: Boolean;
    begin
        // [GIVEN] The published Post contract in each supported language.
        Contract := "Message Type ori"::"Projects.TimeSheet.Post";
        PreviousLanguage := GlobalLanguage();
        for LanguageIndex := 1 to 2 do begin
            Clear(Parameters);
            MethodCount := 0;
            if LanguageIndex = 1 then
                GlobalLanguage(1033)
            else
                GlobalLanguage(1039);
            // Parameter help is English-only in both languages.
            ExpectedNumberingText := 'Post records every posted number in the batch number series.';
            HasParameters := Contract.GetParameters(Parameters);
            GlobalLanguage(PreviousLanguage);
            Assert.IsTrue(HasParameters, 'Post declares parameters.');
            // [THEN] documentNoMethod is declared once and states that Post saves each number.
            foreach Entry in Parameters do
                if Entry.AsObject().GetText('name') = 'documentNoMethod' then begin
                    MethodCount += 1;
                    Assert.IsFalse(Entry.AsObject().GetText('description').Contains('never saved'), 'Post saves the number series.');
                    Assert.IsTrue(Entry.AsObject().GetText('description').Contains(ExpectedNumberingText), 'Post states that it records the numbers in the requested language.');
                end;
            Assert.AreEqual(1, MethodCount, 'documentNoMethod is declared once.');
        end;
        // [THEN] The response lists every returned field.
        Assert.IsTrue(Contract.GetResponse(Response), 'Post declares a response.');
        Response.Get('fields', Fields);
        foreach Entry in Fields.AsArray() do
            FieldNames += Entry.AsObject().GetText('name') + ';';
        Assert.IsTrue(FieldNames.Contains('postedLines;lines;skipped;warnings;archivedTimeSheets;notArchivedTimeSheets;'), 'Post lists lines, skipped, warnings and the archive arrays.');
    end;

    /// <summary>Verifies platform posting confirmation reaches typed validation in the caller language without ledger writes.</summary>
    [Test]
    procedure Scenario_AC04_ConfirmedPost_InvalidTemplate_IsRefused()
    var
        LedgerEntry: Record "Job Ledger Entry";
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        Request: JsonObject;
        Response: JsonObject;
        RequestText: Text;
        ResponseContentType: Text[100];
        InitialLedgerCount: Integer;
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        ResponseStream: InStream;
    begin
        // Story #67, AC04/AC07 | Time: none | Risk: Foundation confirmation must reach handler validation
        // [GIVEN] The platform's confirmed count and a deliberately invalid journal identifier type.
        InitialLedgerCount := LedgerEntry.Count();
        // The count is the real number of postable lines (#54); read it through the gate so the test does not depend on demo data.
        Request.Add('journalTemplate', 42);
        Request.Add('expectedCount', 1);
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        // [WHEN] The public dispatcher validates confirmation in the explicit caller language.
        // Execute uses the company default; this overload preserves the test session LCID.
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.TimeSheet.Post", "Message Version ori"::"1.0", '', 'X67CONFIRM', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseBlob, ResponseContentType, ResponseTime, true);
        ResponseBlob.CreateInStream(ResponseStream);
        Response.ReadFrom(ResponseStream);
        // [THEN] The journal type is refused; the confirmed platform key is accepted and nothing is posted.
        Assert.AreEqual('Error', ReadText(Response, 'status'), 'The invalid journal identifier must be refused.');
        Assert.AreEqual('InvalidParameterFormat', ReadText(Response, 'code'), 'Confirmation must reach journal validation.');
        Assert.AreEqual('journalTemplate', ReadText(Response, 'parameter'), 'The journal identifier is the invalid key.');
        Assert.AreEqual(GetExpectedNextStep('Send the key with the documented type.'), ReadText(Response, 'nextStep'), 'Keep the exact localized next step.');
        Assert.AreEqual(InitialLedgerCount, LedgerEntry.Count(), 'The refused post must not create ledger entries.');
    end;

    [Test]
    procedure Scenario_AC04_ArchiveUnknownKey_RefusesWithoutWriting()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #67, AC04 | Time: no date-dependent setup | Risk: None
        // [GIVEN] Archive has no supported parameters.
        Request.Add('extra', 'unexpected');
        // [WHEN] An unknown parameter is sent.
        // [THEN] Execution stops with the removable key named.
        Response := DispatchArchive211(Request);
        Assert.AreEqual('Error', ReadText(Response, 'status'), 'The call should be refused.');
        Assert.AreEqual('UnknownParameter', ReadText(Response, 'code'), 'Refusal code.');
        Assert.AreEqual('extra', ReadText(Response, 'parameter'), 'Refusal parameter.');
        // Foundation owns the sentence; only the message type it names is a contract (#268).
        Assert.IsTrue(ReadText(Response, 'nextStep').Contains('Help.Implementation.Get'), 'The next step must name Help.Implementation.Get.');
    end;

    [Test]
    procedure Scenario_AC04_PostUnknownTemplate_ReturnsRecordNotFound()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        // Story #67, AC04 | Time: no date-dependent setup | Risk: None
        // [GIVEN] A random template that was not created.
        Request.Add('journalTemplate', CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 10));
        Request.Add('journalBatch', 'MISSING');
        // [WHEN] Posting resolves the journal identifiers.
        DispatchPost(TempArgument, Request);
        // [THEN] No raw Get failure escapes to the caller.
        AssertRefusal(TempArgument, 'RecordNotFound', 'journalTemplate', 'Use an identifier that exists.');
    end;

    [Test]
    procedure Scenario_AC01_ReopenSubmittedLine_ChangesItToOpen()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        Response: JsonObject;
        SheetNo: Code[20];
    begin
        RemovePendingFixtureLeftovers();
        // Story #67, AC01 | Time: WorkDate minus two weeks isolates the cutoff | Risk: bulk reopen
        // [GIVEN] An owned submitted line before the cutoff.
        SheetNo := CreateSheet(CreateResource(true), WorkDate() - 14, UserId());
        CreateLine(SheetNo, 10000, 'Submitted');
        Request.Add('endingDateTo', Format(WorkDate() - 8, 0, 9));
        // [WHEN] The native alias runs through its real implementation.
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheet.Reopen", Request);
        // [THEN] The standard approval engine reopens the line.
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('Success', ReadText(Response, 'status'), 'Native reopen should succeed.');
        Assert.IsTrue(Response.Contains('reopenedLines'), 'Keep the existing response count.');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'Submitted line must be open.');
    end;

    [Test]
    procedure Scenario_AC01_ReopenPostedSubmittedLine_IsSkippedWithoutError()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        RemovePendingFixtureLeftovers();
        // Story #33, AC04 | Time: WorkDate minus two weeks | Risk: posted lines abort the bulk run
        // [GIVEN] A posted line and an unposted submitted line before the cutoff.
        SheetNo := CreateSheet(CreateResource(true), WorkDate() - 14, UserId());
        CreateLine(SheetNo, 10000, 'Submitted');
        CreateLine(SheetNo, 20000, 'Submitted');
        Line.Get(SheetNo, 10000);
        Line.Posted := true;
        Line.Modify(false);
        Request.Add('endingDateTo', Format(WorkDate() - 8, 0, 9));
        // [WHEN] Reopening.
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheet.Reopen", Request);
        // [THEN] The run succeeds, the posted line is untouched and the other line is open.
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Posted lines must not abort the reopen.');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'The posted line is left alone.');
        Line.Get(SheetNo, 20000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'The unposted line is reopened.');
    end;

    [Test]
    procedure Scenario_AC05_ReopenOpenLine_LeavesItOpen()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        RemovePendingFixtureLeftovers();
        // Story #67, AC05 | Time: WorkDate minus two weeks | Risk: bulk reopen
        // [GIVEN] A line already in the target status.
        SheetNo := CreateSheet(CreateResource(true), WorkDate() - 14, UserId());
        CreateLine(SheetNo, 10000, 'Open');
        Request.Add('endingDateTo', Format(WorkDate() - 8, 0, 9));
        // [WHEN] Reopening the sheet.
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheet.Reopen", Request);
        // [THEN] It remains open and the response retains the count field.
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'Already-open line stays open.');
        Assert.IsTrue(TempArgument.GetResponseJson().Contains('reopenedLines'), 'Keep the existing response shape.');
    end;

    [Test]
    procedure Scenario_AC01_ReopenApprovedLine_ChangesItToOpenAndCountsOne()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        RemovePendingFixtureLeftovers();
        // Story #47, AC01 | Time: WorkDate minus two weeks isolates the cutoff | Risk: approved lines need two reopen steps
        // [GIVEN] An approved line before the cutoff and no other pending line on sheets ending before it.
        SheetNo := CreateSheet(CreateResource(true), WorkDate() - 14, UserId());
        CreateLine(SheetNo, 10000, 'Approved');
        Line.Get(SheetNo, 10000);
        // Standard Reopen checks the line approver against the caller (or a time-sheet administrator).
        Line."Approver ID" := CopyStr(UserId(), 1, MaxStrLen(Line."Approver ID"));
        Line.Modify(false);
        IsolateFromOtherPendingLines(SheetNo, WorkDate() - 8);
        Request.Add('endingDateTo', Format(WorkDate() - 8, 0, 9));
        // [WHEN] Reopening.
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheet.Reopen", Request);
        // [THEN] The line is Open again and exactly one line was reopened.
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Reopening an approved line should succeed.');
        Assert.AreEqual('1', ReadText(TempArgument.GetResponseJson(), 'reopenedLines'), 'One approved line was reopened.');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'Approved line must be open.');
    end;

    [Test]
    procedure Scenario_AC02_ReopenOpenLine_StaysOpenAndCountsZero()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        RemovePendingFixtureLeftovers();
        // Story #47, AC02 | Time: WorkDate minus two weeks isolates the cutoff | Risk: open lines counted as reopened
        // [GIVEN] An open line before the cutoff and no pending line on other sheets.
        SheetNo := CreateSheet(CreateResource(true), WorkDate() - 14, UserId());
        CreateLine(SheetNo, 10000, 'Open');
        IsolateFromOtherPendingLines(SheetNo, WorkDate() - 8);
        Request.Add('endingDateTo', Format(WorkDate() - 8, 0, 9));
        // [WHEN] Reopening.
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheet.Reopen", Request);
        // [THEN] The line stays Open and nothing was counted.
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Reopening an open line should succeed.');
        Assert.AreEqual('0', ReadText(TempArgument.GetResponseJson(), 'reopenedLines'), 'No line was reopened.');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'Open line stays open.');
    end;

    [Test]
    procedure Scenario_AC01_PostEmptyJournal_ReturnsSuccessCount()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #67, AC01 | Time: WorkDate | Risk: existing bulk posting semantics
        // [GIVEN] An owned journal template and batch.
        CreateNativeJournal(Request);
        // A new resource keeps approved rows of an earlier run out of the selection (#268).
        Request.Add('resourceNo', CreateResource(true));
        // [WHEN] The native alias invokes the existing posting engine.
        DispatchPost(TempArgument, Request);
        // [THEN] Even an empty operation uses the old success shape.
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('Success', ReadText(Response, 'status'), 'Empty posting should succeed.');
        Assert.IsTrue(Response.Contains('postedLines'), 'Keep postedLines in the response.');
        // #173: Post now answers the shared #172 warnings array; the native name still adds no legacy-name warning.
        if Response.Contains('warnings') then
            Assert.AreEqual(0, Response.GetArray('warnings').Count(), 'The native name has no legacy-name warning.');
    end;

    [Test]
    procedure Scenario_AC05_PostUnknownBatch_ReturnsStructuredRefusal()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        // Story #67, AC05 | Time: no date-dependent setup | Risk: None
        // [GIVEN] A real template but an absent batch.
        CreateNativeJournal(Request);
        Request.Replace('journalBatch', 'MISSING');
        // [WHEN] The native message resolves the batch.
        DispatchPost(TempArgument, Request);
        // [THEN] The caller receives a corrective next step.
        AssertRefusal(TempArgument, 'RecordNotFound', 'journalBatch', 'Use an identifier that exists.');
    end;

    [Test]
    procedure Scenario_AC01_ArchivePostedSheet_MovesOwnedRecord()
    var
        Header: Record "Time Sheet Header";
        HeaderArchive: Record "Time Sheet Header Archive";
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        Response: JsonObject;
        SheetNo: Code[20];
    begin
        // Story #67, AC01 | Time: WorkDate minus two weeks meets archive cutoff | Risk: bulk archive
        // [GIVEN] An owned posted line on an old time sheet.
        SheetNo := CreateSheet(CreateResource(true), WorkDate() - 14, UserId());
        CreateLine(SheetNo, 10000, 'Approved');
        Line.Get(SheetNo, 10000);
        Line.Posted := true;
        Line.Modify(false);
        // [WHEN] The native alias calls the standard archive engine.
        Response := DispatchArchive211(Request);
        // [THEN] The fixture is archived through the BC codeunit.
        Assert.AreEqual('Success', ReadText(Response, 'status'), 'Archive should succeed.');
        Assert.IsFalse(Header.Get(SheetNo), 'Active sheet must be removed.');
        Assert.IsTrue(HeaderArchive.Get(SheetNo), 'Archive must contain the owned sheet.');
    end;

    [Test]
    procedure Scenario_AC05_ArchiveOpenSheet_LeavesOwnedRecord()
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Response: JsonObject;
        SheetNo: Code[20];
    begin
        // Story #67, AC05 | Time: WorkDate minus two weeks | Risk: bulk archive
        // [GIVEN] An old sheet with an open line must not be archived.
        SheetNo := CreateSheet(CreateResource(true), WorkDate() - 14, UserId());
        CreateLine(SheetNo, 10000, 'Open');
        // [WHEN] Archiving eligible sheets.
        Response := DispatchArchive211(Request);
        // [THEN] The open fixture is preserved.
        Assert.IsTrue(Header.Get(SheetNo), 'Open sheet must remain active.');
        Assert.IsTrue(Response.Contains('archived'), 'Keep the old count field.');
    end;

    [Test]
    procedure Scenario_AC01_PostApprovedJobDetail_CreatesLedgerEntry()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Batch: Record "Job Journal Batch";
        Job: Record Job;
        JobTask: Record "Job Task";
        LedgerEntry: Record "Job Ledger Entry";
        Detail: Record "Time Sheet Detail";
        Line: Record "Time Sheet Line";
        Series: Record "No. Series";
        SeriesLine: Record "No. Series Line";
        LibraryJob: Codeunit "Library - Job";
        Request: JsonObject;
        Response: JsonObject;
        SheetNo: Code[20];
        Token: JsonToken;
    begin
        // Story #67, AC01/AC07 | Time: WorkDate for posting | Risk: real BC project posting path
        // [GIVEN] Self-created project, task, resource, journal and approved quantity.
        LibraryJob.CreateJob(Job);
        Job.Validate(Status, Job.Status::Open);
        Job.Modify(true);
        LibraryJob.CreateJobTask(Job, JobTask);
        SheetNo := CreateSheet(CreateResource(true), WorkDate(), UserId());
        CreateLine(SheetNo, 10000, 'Approved');
        Line.Get(SheetNo, 10000);
        Line.Type := Line.Type::Job;
        Line."Job No." := Job."No.";
        Line."Job Task No." := JobTask."Job Task No.";
        Line.Modify(false);
        Detail.Init();
        Detail."Time Sheet No." := SheetNo;
        Detail."Time Sheet Line No." := 10000;
        Detail.Date := WorkDate();
        Detail.CopyFromTimeSheetLine(Line);
        Detail.Validate(Quantity, 2);
        Detail.Insert(true);
        CreateNativeJournal(Request);
        Request.Get('journalTemplate', Token);
        Batch."Journal Template Name" := CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Batch."Journal Template Name"));
        Request.Get('journalBatch', Token);
        Batch.Name := CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Batch.Name));
        Batch.Get(Batch."Journal Template Name", Batch.Name);
        Series.Init();
        Series.Code := CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Series.Code));
        Series."Default Nos." := true;
        Series.Insert(true);
        SeriesLine.Init();
        SeriesLine."Series Code" := Series.Code;
        SeriesLine."Line No." := 10000;
        SeriesLine."Starting No." := 'W467000001';
        SeriesLine."Ending No." := 'W467999999';
        SeriesLine."Increment-by No." := 1;
        SeriesLine.Insert(true);
        Batch.Validate("No. Series", Series.Code);
        Batch.Modify(true);
        // [WHEN] The native name invokes the actual project posting engine.
        DispatchPost(TempArgument, Request);
        // [THEN] A real posted entry and the corresponding time sheet posting exist.
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('Success', ReadText(Response, 'status'), 'Posting must succeed through the BC engine. ' + ReadText(Response, 'error') + ' ' + ReadText(Response, 'nextStep') + ' ' + GetLastErrorText());
        Response.Get('postedLines', Token);
        Assert.AreEqual(1, Token.AsValue().AsInteger(), 'One owned detail must actually post.');
        LedgerEntry.SetRange("Job No.", Job."No.");
        Assert.IsTrue(LedgerEntry.FindFirst(), 'A project ledger entry must be posted, not merely counted.');
        Assert.AreEqual(2, LedgerEntry.Quantity, 'Posted resource quantity must match the owned detail.');
        Detail.Get(SheetNo, 10000, WorkDate());
        Assert.IsTrue(Detail.Posted, 'The BC posting path must mark the time sheet detail posted.');
    end;

    /// <summary>#54: Post is irreversible and its help names the count unit and the side-effect-free preview, in English at 1033 and 1039.</summary>
    [Test]
    procedure Scenario_54_PostHelp_NamesCountUnitAndPreview_BothLanguages()
    var
        ConfirmGate: Codeunit "Confirm Gate ori";
        Contract: Interface "Msg Contract ori";
        Effect: JsonObject;
        Parameters: JsonArray;
        Entry: JsonToken;
        PreviousLanguage: Integer;
        Language: Integer;
        Changes: Text;
        ParameterText: Text;
    begin
        PreviousLanguage := GlobalLanguage();
        Contract := "Message Type ori"::"Projects.TimeSheet.Post";
        Assert.IsTrue(ConfirmGate.IsConfirmRequired("Message Type ori"::"Projects.TimeSheet.Post"), 'Post stays irreversible.');
        for Language := 1 to 2 do begin
            if Language = 1 then
                GlobalLanguage(1033)
            else
                GlobalLanguage(1039);
            Clear(Effect);
            Clear(Parameters);
            Contract.GetEffect(Effect);
            Changes := Effect.GetText('changes');
            Assert.AreEqual('irreversible', Effect.GetText('effect'), 'Effect.');
            Assert.IsTrue(Changes.Contains('expectedCount counts the project journal lines the post creates'), 'effect.changes names the unit: ' + Changes);
            Assert.IsTrue(Changes.Contains('equals postedLines'), 'effect.changes ties the count to postedLines.');
            Assert.IsTrue(Changes.Contains('send the same request without expectedCount while confirmation is enabled and read expected'), 'effect.changes names the preview.');
            Contract.GetParameters(Parameters);
            ParameterText := '';
            foreach Entry in Parameters do
                if Entry.AsObject().GetText('name') = 'expectedCount' then begin
                    Assert.AreEqual('integer', Entry.AsObject().GetText('type'), 'expectedCount type.');
                    Assert.IsFalse(Entry.AsObject().GetBoolean('required'), 'expectedCount is optional.');
                    ParameterText := Entry.AsObject().GetText('description');
                end;
            Assert.IsTrue(ParameterText.StartsWith('expectedCount counts the project journal lines'), 'expectedCount carries the core#1378 marker and unit: ' + ParameterText);
            Assert.IsTrue(ParameterText.Contains('send the request without expectedCount and read expected'), 'expectedCount names the preview.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>#54: the gate counts the postable detail lines; a wrong count is refused with the real count and nothing posts, the right count passes.</summary>
    [Test]
    procedure Scenario_54_PostGate_CountsPostableLines()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Detail: Record "Time Sheet Detail";
        Job: Record Job;
        JobTask: Record "Job Task";
        Line: Record "Time Sheet Line";
        ConfirmGate: Codeunit "Confirm Gate ori";
        LibraryJob: Codeunit "Library - Job";
        Journal: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Before: Integer;
        SheetNo: Code[20];
    begin
        // [GIVEN] The count before and one more approved job detail of our own.
        CreateNativeJournal(Journal);
        Before := CountViaGate(Journal, 1000000, Response);
        LibraryJob.CreateJob(Job);
        Job.Validate(Status, Job.Status::Open);
        Job.Modify(true);
        LibraryJob.CreateJobTask(Job, JobTask);
        SheetNo := CreateSheet(CreateResource(true), WorkDate(), UserId());
        CreateLine(SheetNo, 10000, 'Approved');
        Line.Get(SheetNo, 10000);
        Line.Type := Line.Type::Job;
        Line."Job No." := Job."No.";
        Line."Job Task No." := JobTask."Job Task No.";
        Line.Modify(false);
        Detail.Init();
        Detail."Time Sheet No." := SheetNo;
        Detail."Time Sheet Line No." := 10000;
        Detail.Date := WorkDate();
        Detail.CopyFromTimeSheetLine(Line);
        Detail.Validate(Quantity, 2);
        Detail.Insert(true);
        // [WHEN] The gate runs with the old count.
        Clear(Response);
        // [THEN] It refuses and names the new count as expected; the preview needs no side effect.
        Assert.AreEqual(Before + 1, CountViaGate(Journal, Before, Response), 'The new approved detail adds exactly one line.');
        // [THEN] The matching count passes the gate.
        Request := Journal.Clone().AsObject();
        Request.Add('expectedCount', Before + 1);
        InitArgument(TempArgument, Request);
        Assert.IsTrue(ConfirmGate.Check(TempArgument, "Message Type ori"::"Projects.TimeSheet.Post"), 'The matching count passes.');
        Detail.Get(SheetNo, 10000, WorkDate());
        Assert.IsFalse(Detail.Posted, 'The gate itself posts nothing.');
    end;

    /// <summary>#54: a negative expectedCount is refused as InvalidParameterFormat before any count is used.</summary>
    [Test]
    procedure Scenario_54_PostGate_NegativeCountRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        ConfirmGate: Codeunit "Confirm Gate ori";
        Request: JsonObject;
    begin
        CreateNativeJournal(Request);
        Request.Add('expectedCount', -1);
        InitArgument(TempArgument, Request);
        Assert.IsFalse(ConfirmGate.Check(TempArgument, "Message Type ori"::"Projects.TimeSheet.Post"), 'Negative count refused.');
        Assert.AreEqual('InvalidParameterFormat', ReadText(TempArgument.GetResponseJson(), 'code'), 'Code.');
    end;

    /// <summary>#54/#302: the gate answers a caller without posting rights as the post does (PermissionDenied, no raw error), and with PROJ TS POST ori it answers ConfirmationMismatch with the real count.</summary>
    [Test]
    procedure Scenario_54_PostGate_RunsUnderBifrostFullRole()
    var
        TempArgument: Record "Message Argument ori" temporary;
        PermissionsMock: Codeunit "Permissions Mock";
        Journal: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Passed: Boolean;
        Ran: Boolean;
        Expected: Integer;
        RoleCount: Integer;
    begin
        // [GIVEN] The real count, read with full test permissions, and a request with a count that cannot match.
        CreateNativeJournal(Journal);
        Expected := CountViaGate(Journal, 1000000, Response);
        Request := Journal.Clone().AsObject();
        Request.Add('expectedCount', Expected + 1);
        InitArgument(TempArgument, Request);
        // [WHEN] The gate runs for a caller holding only BIFROST Full ori and PROJ TS ADMIN ori, who cannot post.
        Commit();
        PermissionsMock.Start();
        PermissionsMock.ClearAssignments();
        PermissionsMock.Assign('BIFROST Full ori');
        PermissionsMock.Assign('PROJ TS ADMIN ori');
        Ran := TryRunPostGate(TempArgument, Passed);
        PermissionsMock.Stop();
        // [THEN] The refusal of the post itself, not a request to confirm and not a raw permission error.
        Assert.IsTrue(Ran, 'The gate must answer without a permission error: ' + GetLastErrorText());
        Assert.IsFalse(Passed, 'A caller without posting rights must not pass the gate.');
        Assert.AreEqual('PermissionDenied', ReadText(TempArgument.GetResponseJson(), 'code'), 'Code without posting rights.');
        // [WHEN] The caller holds the posting role.
        InitArgument(TempArgument, Request);
        PermissionsMock.Start();
        PermissionsMock.ClearAssignments();
        PermissionsMock.Assign('All Objects');
        PermissionsMock.Assign('D365 BASIC');
        PermissionsMock.Assign('BIFROST Read ori');
        PermissionsMock.Assign('PROJ TS POST ori');
        Ran := TryRunPostGate(TempArgument, Passed);
        PermissionsMock.Stop();
        // [THEN] Restore permissions first; the counter ran and the mismatch names the real count.
        Assert.IsTrue(Ran, 'The gate must run under the posting role without a permission error: ' + GetLastErrorText());
        Assert.IsFalse(Passed, 'A wrong count must not pass the gate.');
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('ConfirmationMismatch', ReadText(Response, 'code'), 'Code.');
        Evaluate(RoleCount, ReadText(Response, 'expected'));
        Assert.AreEqual(Expected, RoleCount, 'The role-scoped count must equal the full-permission count.');
    end;

    [TryFunction]
    local procedure TryRunPostGate(var TempArgument: Record "Message Argument ori" temporary; var Passed: Boolean)
    var
        ConfirmGate: Codeunit "Confirm Gate ori";
    begin
        Passed := ConfirmGate.Check(TempArgument, "Message Type ori"::"Projects.TimeSheet.Post");
    end;

    /// <summary>Sends a deliberately wrong count and returns the count the gate reports as expected.</summary>
    local procedure CountViaGate(Journal: JsonObject; WrongCount: Integer; var Response: JsonObject) Actual: Integer
    var
        TempArgument: Record "Message Argument ori" temporary;
        ConfirmGate: Codeunit "Confirm Gate ori";
        Request: JsonObject;
        Expected: Text;
    begin
        Request := Journal.Clone().AsObject();
        Request.Add('expectedCount', WrongCount);
        InitArgument(TempArgument, Request);
        if ConfirmGate.Check(TempArgument, "Message Type ori"::"Projects.TimeSheet.Post") then begin
            Actual := WrongCount;
            exit;
        end;
        Response := TempArgument.GetResponseJson();
        Expected := ReadText(Response, 'expected');
        Evaluate(Actual, Expected);
    end;

    local procedure InitArgument(var TempArgument: Record "Message Argument ori" temporary; Request: JsonObject)
    begin
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.TimeSheet.Post";
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
    end;

    [Test]
    procedure Scenario_AC04_PostOverlongTemplate_IsNotTruncated()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        JournalToken: JsonToken;
    begin
        // Story #67, AC04 | Time: not used | Risk: truncation must not address another journal
        // [GIVEN] A real ten-character template, followed by an extra character.
        CreateNativeJournal(Request);
        Request.Get('journalTemplate', JournalToken);
        Request.Replace('journalTemplate', JournalToken.AsValue().AsText() + 'X');
        // [WHEN] The overlong identifier is submitted.
        DispatchPost(TempArgument, Request);
        // [THEN] It is refused rather than silently resolving to the existing prefix.
        AssertRefusal(TempArgument, 'InvalidParameterFormat', 'journalTemplate', 'Send the key with the documented type.');
    end;

    // [Test]
    // procedure Scenario_AC05_LegacyNames_PreserveNativeResponseFields()
    // var
        // Request: JsonObject;
    // begin
        // Story #67, AC05 | Time: old cutoff isolates reopen | Risk: both names can change records
        // [GIVEN] Valid requests for each old/native pair.
        // Request.Add('endingDateTo', '2020-01-01');
        // [WHEN/THEN] The success fields match, with warnings only on the old name.
        // AssertAliasCountField("Message Type ori"::"Clockify.TimeSheet.Reopen", "Message Type ori"::"Projects.TimeSheet.Reopen", Request, 'reopenedLines');
        // Clear(Request);
        // CreateNativeJournal(Request);
        // AssertAliasCountField("Message Type ori"::"Clockify.TimeSheet.Post", "Message Type ori"::"Projects.TimeSheet.Post", Request, 'postedLines');
        // Clear(Request);
        // AssertAliasCountField("Message Type ori"::"Clockify.TimeSheet.Archive", "Message Type ori"::"Projects.TimeSheet.Archive", Request, 'archived');
    // end;

    // local procedure AssertAliasCountField(LegacyType: Enum "Message Type ori"; NativeType: Enum "Message Type ori"; Request: JsonObject; CountField: Text)
    // var
        // TempArgument: Record "Message Argument ori" temporary;
        // LegacyResponse: JsonObject;
        // NativeResponse: JsonObject;
        // Counter: JsonToken;
    // begin
        // Execute(TempArgument, LegacyType, Request);
        // LegacyResponse := TempArgument.GetResponseJson();
        // Execute(TempArgument, NativeType, Request);
        // NativeResponse := TempArgument.GetResponseJson();
        // Assert.AreEqual('Success', ReadText(LegacyResponse, 'status'), 'Old name must keep working.');
        // Assert.AreEqual('Success', ReadText(NativeResponse, 'status'), 'Native name must work.');
        // Assert.IsTrue(LegacyResponse.Get(CountField, Counter), 'Old response count field.');
        // Assert.IsTrue(Counter.IsValue(), 'Old response count is a value.');
        // Assert.IsTrue(NativeResponse.Get(CountField, Counter), 'Native response count field.');
        // Assert.IsTrue(Counter.IsValue(), 'Native response count is a value.');
        // Assert.IsTrue(LegacyResponse.Contains('warnings'), 'Old name must warn about its replacement.');
        // Assert.IsFalse(NativeResponse.Contains('warnings'), 'Native name needs no deprecation warning.');
        // LegacyResponse.Remove('warnings');
        // Assert.AreEqual(LegacyResponse.Keys().Count(), NativeResponse.Keys().Count(), 'Optional warning is the only extra field.');
    // end;

    [Test]
    procedure Scenario_AC07_GenericStatusWrite_LeavesLineUnchanged()
    var
        Line: Record "Time Sheet Line";
        TempArgument: Record "Message Argument ori" temporary;
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        RequestText: Text;
        ResponseText: Text;
        ResponseContentType: Text[100];
        Fields: JsonObject;
        PrimaryKey: JsonObject;
        RecordData: JsonObject;
        Records: JsonArray;
        Request: JsonObject;
        Response: JsonObject;
        SheetNo: Code[20];
    begin
        // Story #67, AC07 | Time: WorkDate | Risk: subscriber must fire through public Data.Records.Set
        // [GIVEN] An owned open line and a generic request to bypass its workflow.
        SheetNo := CreateSheet(CreateResource(true), WorkDate(), UserId());
        CreateLine(SheetNo, 10000, 'Open');
        PrimaryKey.Add('TimeSheetNo_', SheetNo);
        PrimaryKey.Add('LineNo_', 10000);
        Fields.Add('Status', 'Approved');
        RecordData.Add('primaryKey', PrimaryKey);
        RecordData.Add('fields', Fields);
        Records.Add(RecordData);
        Request.Add('tableId', Database::"Time Sheet Line");
        Request.Add('data', Records);
        // [WHEN] Foundation checks the generic write and raises the real subscriber event.
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.Execute("Message Type ori"::"Data.Records.Set", "Message Version ori"::"1.0", '', 'W4ISSUE67', 'application/json', RequestContent, ResponseContent, ResponseContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
        // [THEN] The licensed public dispatcher reaches the real write restriction.
        // No Licensed Call flag or consent/trial/licence state is fabricated.
        Assert.AreEqual('Error', ReadText(Response, 'status'), 'Generic status write must be refused.');
        Assert.AreEqual('PermissionDenied', ReadText(Response, 'code'), 'Foundation reports protected fields as PermissionDenied.');
        Assert.AreEqual('tableId', ReadText(Response, 'parameter'), 'The absence table guard refuses the whole write before field validation.');
        Assert.IsTrue(TempArgument.GetDedicatedMessageTypeHintForField(Database::"Time Sheet Line", Line.FieldNo(Status)).Contains('Projects.TimeSheet.Reopen'), 'The status field subscriber must also retain native recovery guidance.');
        Assert.IsTrue(ReadText(Response, 'nextStep').Contains('Projects.TimeSheet.Reopen'), 'The real subscriber must name the dedicated native operation.');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'Refused write must leave the line open.');
    end;

    [Test]
    procedure Scenario_AC06_ReopenWithoutWritePermission_IsDenied()
    begin
        // Story #67, AC06 | Time: not used | Risk: mock must be stopped before assertions
        AssertNativePermissionRefusal("Message Type ori"::"Projects.TimeSheet.Reopen");
    end;

    [Test]
    procedure Scenario_AC06_PostWithoutWritePermission_IsDenied()
    begin
        // Story #67, AC06 | Time: not used | Risk: mock must be stopped before assertions
        AssertNativePermissionRefusal("Message Type ori"::"Projects.TimeSheet.Post");
    end;

    [Test]
    procedure Scenario_AC06_ArchiveWithoutWritePermission_IsDenied()
    begin
        // Story #67, AC06 | Time: not used | Risk: mock must be stopped before assertions
        AssertNativePermissionRefusal("Message Type ori"::"Projects.TimeSheet.Archive");
    end;

    local procedure AssertNativePermissionRefusal(MessageType: Enum "Message Type ori")
    begin
        AssertNativePermissionRefusal(MessageType, 'All Objects');
    end;

    local procedure AssertNativePermissionRefusal(MessageType: Enum "Message Type ori"; RoleId: Code[20])
    var
        TempArgument: Record "Message Argument ori" temporary;
        PermissionsMock: Codeunit "Permissions Mock";
        Library: Codeunit "Projects Test Library ori";
        MsgInterface: Interface "Msg Interface ori";
        Request: JsonObject;
        IsEnabled: Boolean;
        Executed: Boolean;
        LicenceError: Text;
    begin
        // [GIVEN] Object execution permission without the native time-sheet table data grants.
        PermissionsMock.Start();
        PermissionsMock.ClearAssignments();
        PermissionsMock.Assign(RoleId);
        if MessageType = "Message Type ori"::"Projects.TimeSheet.Post" then
            PermissionsMock.Assign('BIFROST Read ori');
        // [WHEN] Discovery and execution check this caller's real effective permissions.
        MsgInterface := MessageType;
        IsEnabled := MsgInterface.IsEnabled();
        if (MessageType = "Message Type ori"::"Projects.TimeSheet.Reopen") and (UpperCase(RoleId) = 'ALL OBJECTS') then begin
            // Issue #209: with object rights only, the dispatcher cannot read Foundation's licence tables, so the licensed route is
            // refused earlier. The direct call is refused by the caller guard before any permission check or write.
            asserterror MsgInterface.ExecuteBifrostTask(TempArgument);
            LicenceError := GetLastErrorText();
            PermissionsMock.Stop();
            Assert.IsFalse(IsEnabled, 'Write types must be disabled for a caller without data permissions.');
            Assert.AreEqual(Library.LicenceRefusalText(GlobalLanguage()), LicenceError, 'The unlicensed caller is refused.');
            Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call writes no response.');
            exit;
        end;
        case MessageType of
            "Message Type ori"::"Projects.TimeSheet.Post":
                begin
                    InitArgument(TempArgument, TempArgument.GetRequestJson());
                    Executed := Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
                end;
            "Message Type ori"::"Projects.TimeSheet.Reopen":
                begin
                    // Issue #209: Reopen runs through Dispatcher ori, which commits and writes, so it cannot run inside a TryFunction.
                    Execute(TempArgument, MessageType, Request);
                    Executed := true;
                end;
            else
                Executed := TryExecuteNativePermissionCall(TempArgument, MessageType);
        end;
        PermissionsMock.Stop();
        // [THEN] Restore permissions before asserting either outcome.
        Assert.IsFalse(IsEnabled, 'Write types must be disabled for a caller without data permissions.');
        Assert.IsTrue(Executed, 'Permission refusal must not raise a raw runtime exception.');
        AssertRefusal(TempArgument, 'PermissionDenied', '', 'Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets.');
    end;

    /// <summary>#65 AC03: BIFROST Full ori alone no longer grants Base App time-sheet data, so the write types are disabled and refused with the hint naming both sets.</summary>
    [Test]
    procedure Scenario_65_ReopenUnderBifrostFullOnly_IsDenied()
    begin
        AssertNativePermissionRefusal("Message Type ori"::"Projects.TimeSheet.Reopen", 'BIFROST Full ori');
    end;

    /// <summary>#65 AC03: Archive under BIFROST Full ori alone is refused with the hint naming both sets.</summary>
    [Test]
    procedure Scenario_65_ArchiveUnderBifrostFullOnly_IsDenied()
    begin
        AssertNativePermissionRefusal("Message Type ori"::"Projects.TimeSheet.Archive", 'BIFROST Full ori');
    end;

    /// <summary>#65 AC03: Post under BIFROST Full ori alone is refused with the hint naming both sets.</summary>
    [Test]
    procedure Scenario_65_PostUnderBifrostFullOnly_IsDenied()
    begin
        AssertNativePermissionRefusal("Message Type ori"::"Projects.TimeSheet.Post", 'BIFROST Full ori');
    end;

    /// <summary>#65 AC03: BIFROST Full ori together with PROJ TS ADMIN ori enables Reopen and Archive again.</summary>
    [Test]
    procedure Scenario_65_FullAndAdmin_EnablesReopenAndArchive()
    var
        PermissionsMock: Codeunit "Permissions Mock";
        ReopenType: Interface "Msg Interface ori";
        ArchiveType: Interface "Msg Interface ori";
        ReopenEnabled: Boolean;
        ArchiveEnabled: Boolean;
    begin
        // [GIVEN] A caller holding only BIFROST Full ori and PROJ TS ADMIN ori.
        ReopenType := "Message Type ori"::"Projects.TimeSheet.Reopen";
        ArchiveType := "Message Type ori"::"Projects.TimeSheet.Archive";
        PermissionsMock.Start();
        PermissionsMock.ClearAssignments();
        PermissionsMock.Assign('BIFROST Full ori');
        PermissionsMock.Assign('PROJ TS ADMIN ori');
        // [WHEN] Discovery checks the caller's effective permissions.
        ReopenEnabled := ReopenType.IsEnabled();
        ArchiveEnabled := ArchiveType.IsEnabled();
        PermissionsMock.Stop();
        // [THEN] Restore permissions first; both types are enabled.
        Assert.IsTrue(ReopenEnabled, 'Reopen must be enabled under BIFROST Full ori and PROJ TS ADMIN ori.');
        Assert.IsTrue(ArchiveEnabled, 'Archive must be enabled under BIFROST Full ori and PROJ TS ADMIN ori.');
    end;

    /// <summary>#65 AC02: PROJ TS ADMIN ori is assignable and holds exactly the 30 grants the Full extension had, including the two #50 read grants, at the same levels, plus the #84 Technician Setup table and page grants.</summary>
    [Test]
    procedure Scenario_65_AdminSet_HoldsMovedGrantsAtSameLevels()
    var
        MetadataPermissionSet: Record "Metadata Permission Set";
        MetadataPermission: Record "Metadata Permission";
        Expected: List of [Text];
        Actual: Text;
    begin
        // [GIVEN] The grants Projects TimeSheet Full ori had before #65.
        AddExpectedGrants(Expected);
        // [WHEN] The platform metadata of the new set is read.
        MetadataPermissionSet.SetRange("App ID", ProjectsAppId());
        MetadataPermissionSet.SetRange("Role ID", 'PROJ TS ADMIN ori');
        Assert.IsTrue(MetadataPermissionSet.FindFirst(), 'PROJ TS ADMIN ori must exist in the Projects app.');
        Assert.IsTrue(MetadataPermissionSet.Assignable, 'PROJ TS ADMIN ori must be assignable.');
        MetadataPermission.SetRange("App ID", ProjectsAppId());
        MetadataPermission.SetRange("Role ID", 'PROJ TS ADMIN ori');
        // [THEN] Every grant is one of the moved grants at the same level, and none is missing.
        Assert.AreEqual(Expected.Count(), MetadataPermission.Count(), 'PROJ TS ADMIN ori holds exactly the moved grants.');
        MetadataPermission.FindSet();
        repeat
            Actual := FormatGrant(MetadataPermission);
            Assert.IsTrue(Expected.Contains(Actual), 'Unexpected or widened grant: ' + Actual);
        until MetadataPermission.Next() = 0;
    end;

    /// <summary>#65 AC01: the effective BIFROST Full ori role no longer holds the moved Base App time-sheet, absence and project journal grants; PROJ TS ADMIN ori holds them.</summary>
    [Test]
    procedure Scenario_65_BifrostFull_HoldsNoMovedBaseAppTableData()
    var
        ExpandedPermission: Record "Expanded Permission";
        MovedTables: Text;
    begin
        // [GIVEN] The Base App tables whose grants moved to PROJ TS ADMIN ori and that Foundation does not grant itself.
        MovedTables := StrSubstNo(MovedTablesTok, Database::"Job Journal Line", Database::"Time Sheet Header", Database::"Time Sheet Line",
            Database::"Time Sheet Detail", Database::"Time Sheet Comment Line", Database::"Time Sheet Header Archive", Database::"Time Sheet Line Archive",
            Database::"Time Sheet Detail Archive", Database::"Time Sheet Cmt. Line Archive", Database::"Time Sheet Posting Entry",
            Database::"Employee Absence", Database::"Cause of Absence");
        ExpandedPermission.SetRange("Object Type", ExpandedPermission."Object Type"::"Table Data");
        ExpandedPermission.SetFilter("Object ID", MovedTables);
        // [WHEN] The effective grants of BIFROST Full ori (with every extension merged) are read.
        ExpandedPermission.SetRange("Role ID", 'BIFROST Full ori');
        // [THEN] None remains in the extended Foundation role.
        Assert.RecordIsEmpty(ExpandedPermission);
        // [THEN] PROJ TS ADMIN ori grants all twelve.
        ExpandedPermission.SetRange("Role ID", 'PROJ TS ADMIN ori');
        Assert.RecordCount(ExpandedPermission, 12);
    end;

    local procedure ProjectsAppId(): Guid
    begin
        exit('c847bab7-2525-4ff5-93c4-15512b3be1e5');
    end;

    local procedure FormatGrant(MetadataPermission: Record "Metadata Permission"): Text
    var
        ObjectType: Integer;
        Levels: Text;
    begin
        ObjectType := MetadataPermission."Object Type";
        if MetadataPermission."Read Permission" = MetadataPermission."Read Permission"::Yes then
            Levels += 'R';
        if MetadataPermission."Insert Permission" = MetadataPermission."Insert Permission"::Yes then
            Levels += 'I';
        if MetadataPermission."Modify Permission" = MetadataPermission."Modify Permission"::Yes then
            Levels += 'M';
        if MetadataPermission."Delete Permission" = MetadataPermission."Delete Permission"::Yes then
            Levels += 'D';
        if MetadataPermission."Execute Permission" = MetadataPermission."Execute Permission"::Yes then
            Levels += 'X';
        exit(StrSubstNo(GrantTok, ObjectType, MetadataPermission."Object ID", Levels));
    end;

    local procedure AddGrant(var Expected: List of [Text]; ObjectType: Integer; ObjectId: Integer; Levels: Text)
    begin
        Expected.Add(StrSubstNo(GrantTok, ObjectType, ObjectId, Levels));
    end;

    local procedure AddExpectedGrants(var Expected: List of [Text])
    var
        MetadataPermission: Record "Metadata Permission";
        PageType: Integer;
        ReportType: Integer;
        TableData: Integer;
    begin
        TableData := MetadataPermission."Object Type"::"Table Data";
        ReportType := MetadataPermission."Object Type"::Report;
        PageType := MetadataPermission."Object Type"::Page;
        AddGrant(Expected, TableData, Database::"Resources Setup", 'R');
        AddGrant(Expected, TableData, Database::"Job Task", 'R');
        AddGrant(Expected, TableData, Database::"Job Planning Line", 'R');
        AddGrant(Expected, TableData, Database::"Time Sheet Header", 'RIMD');
        AddGrant(Expected, TableData, Database::"Time Sheet Line", 'RIMD');
        AddGrant(Expected, TableData, Database::"Time Sheet Detail", 'RIMD');
        AddGrant(Expected, TableData, Database::"Time Sheet Comment Line", 'RIMD');
        AddGrant(Expected, TableData, Database::"Time Sheet Posting Entry", 'RI');
        AddGrant(Expected, TableData, Database::"Employee Absence", 'RI');
        AddGrant(Expected, TableData, Database::"Cause of Absence", 'R');
        AddGrant(Expected, TableData, Database::"Human Resource Unit of Measure", 'R');
        AddGrant(Expected, TableData, Database::"Human Resources Setup", 'R');
        AddGrant(Expected, TableData, Database::Employee, 'R');
        AddGrant(Expected, TableData, Database::Resource, 'R');
        AddGrant(Expected, TableData, Database::"User Setup", 'R');
        AddGrant(Expected, ReportType, Report::"Create Time Sheets", 'X');
        AddGrant(Expected, TableData, Database::"Resource Group", 'R');
        AddGrant(Expected, TableData, Database::"No. Series", 'R');
        AddGrant(Expected, TableData, Database::"No. Series Line", 'RIM');
        AddGrant(Expected, TableData, Database::"Accounting Period", 'R');
        AddGrant(Expected, TableData, Database::Job, 'R');
        AddGrant(Expected, TableData, Database::"Time Sheet Header Archive", 'RIMD');
        AddGrant(Expected, TableData, Database::"Time Sheet Line Archive", 'RIMD');
        AddGrant(Expected, TableData, Database::"Time Sheet Detail Archive", 'RIMD');
        AddGrant(Expected, TableData, Database::"Time Sheet Cmt. Line Archive", 'RIMD');
        AddGrant(Expected, TableData, Database::"Job Journal Template", 'R');
        AddGrant(Expected, TableData, Database::"Job Journal Batch", 'R');
        AddGrant(Expected, TableData, Database::"Job Journal Line", 'RIMD');
        AddGrant(Expected, TableData, Database::"Service Header", 'R');
        AddGrant(Expected, TableData, Database::"Work Type", 'R');
        // #84: the technician van setup is administered from this set.
        AddGrant(Expected, TableData, Database::"Proj. Technician Setup ori", 'RIMD');
        AddGrant(Expected, PageType, Page::"Proj. Technician Setup ori", 'X');
    end;

    [TryFunction]
    local procedure TryExecuteNativePermissionCall(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori")
    var
        NativeMgt: Codeunit "TS Native Mgt ori";
        Request: JsonObject;
    begin
        if MessageType = "Message Type ori"::"Projects.TimeSheet.Archive" then begin
            // #211: the Archive Impl now refuses unlicensed direct calls before any check, and the Foundation dispatcher cannot run under the mocked role. The permission decision lives in TS Native Mgt ori, so it is exercised there.
            TempArgument.DeleteAll();
            TempArgument.Init();
            TempArgument.ID := CreateGuid();
            TempArgument."Type" := MessageType;
            TempArgument."Version" := TempArgument."Version"::"1.0";
            TempArgument.Insert();
            TempArgument.SetRequestJson(Request);
            NativeMgt.ExecuteArchive(TempArgument);
            exit;
        end;
        Execute(TempArgument, MessageType, Request);
    end;

    /// <summary>Creates fresh owned MCP and UI fixtures without deleting or reusing earlier verification data.</summary>
    [Test]
    procedure McpFixtureSeed_FreshOwnedKeys_CreatesVerificationData()
    var
        Header: Record "Time Sheet Header";
        Job: Record Job;
        JobTask: Record "Job Task";
        JournalTemplateRecord: Record "Job Journal Template";
        Batch: Record "Job Journal Batch";
        Series: Record "No. Series";
        SeriesLine: Record "No. Series Line";
        UserSetup: Record "User Setup";
        LibraryJob: Codeunit "Library - Job";
        FixturePrefix: Code[10];
        ResourceNo: Code[20];
        StartingDate: Date;
    begin
        // Fixture utility for issue #67 MCP/UI, not a substitute for message acceptance.
        // Time: two weeks before WorkDate, so posting is current and archive is eligible.
        // Runs in the full isolated suite too. After that suite passes, an explicit focused
        // setup run on the owned container retains only these self-created fixture records.
        // Each invocation owns fresh keys, including retained MCP setup runs. Never delete
        // or reuse an earlier run's fixture: it may already have been posted or archived.
        FixturePrefix := CopyStr('X67' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(FixturePrefix));
        Assert.IsFalse(Header.Get(FixturePrefix + 'REOPEN'), 'Existing fixture: inspect before recovery.');
        Assert.IsFalse(Header.Get(FixturePrefix + 'POST'), 'Existing fixture: inspect before recovery.');
        Assert.IsFalse(Header.Get(FixturePrefix + 'EMPTY'), 'Existing fixture: inspect before recovery.');
        StartingDate := CalcDate('<-CW>', WorkDate() - 14);
        ResourceNo := CreateResource(true);
        UserSetup.Get(UserId());
        UserSetup."Time Sheet Admin." := true;
        UserSetup.Modify(true);
        SeedMcpHeader(FixturePrefix + 'REOPEN', ResourceNo, StartingDate);
        SeedMcpLine(FixturePrefix + 'REOPEN', '', '', 1);
        SeedMcpHeader(FixturePrefix + 'EMPTY', ResourceNo, StartingDate - 7);
        LibraryJob.CreateJob(Job);
        Job.Rename(FixturePrefix + 'JOB');
        Job.Validate(Status, Job.Status::Open);
        Job.Modify(true);
        LibraryJob.CreateJobTask(Job, JobTask);
        JobTask.Rename(Job."No.", 'OWN67');
        SeedMcpHeader(FixturePrefix + 'POST', CreateResource(true), StartingDate);
        SeedMcpLine(FixturePrefix + 'POST', Job."No.", JobTask."Job Task No.", 2);
        Series.Init();
        Series.Code := FixturePrefix;
        Series."Default Nos." := true;
        Series.Insert(true);
        SeriesLine.Init();
        SeriesLine."Series Code" := Series.Code;
        SeriesLine."Line No." := 10000;
        SeriesLine."Starting No." := FixturePrefix + '000001';
        SeriesLine."Ending No." := FixturePrefix + '999999';
        SeriesLine."Increment-by No." := 1;
        SeriesLine.Insert(true);
        JournalTemplateRecord.Init();
        JournalTemplateRecord.Name := FixturePrefix;
        JournalTemplateRecord.Insert(true);
        Batch.Init();
        Batch."Journal Template Name" := JournalTemplateRecord.Name;
        Batch.Name := 'OWN67';
        Batch.Validate("No. Series", Series.Code);
        Batch.Insert(true);
        Header.Get(FixturePrefix + 'REOPEN');
        Assert.AreEqual(ResourceNo, Header."Resource No.", 'The resource must be self-created for this fixture.');
        Header.Get(FixturePrefix + 'POST');
        Assert.AreEqual(StartingDate, Header."Starting Date", 'Owned project sheet date.');
        // No Foundation consent, EULA, trial, licence or Licensed Call state is written.
    end;

    /// <summary>Verifies repeated fixture setup retains both new record sets and all earlier owned fixtures.</summary>
    [Test]
    procedure Scenario_AC12_RepeatedFixtureSeed_PreservesEarlierRecords()
    var
        Header: Record "Time Sheet Header";
        Series: Record "No. Series";
        InitialHeaderCount: Integer;
        InitialSeriesCount: Integer;
    begin
        // Story #67, AC12 | Time: fixture dates follow WorkDate | Risk: earlier MCP setup may remain
        // [GIVEN] Any earlier owned fixtures remain in this company.
        Header.SetFilter("No.", 'X67*');
        InitialHeaderCount := Header.Count();
        Series.SetFilter(Code, 'X67*');
        InitialSeriesCount := Series.Count();
        // [WHEN] Two setup runs retain their data in the same transaction.
        McpFixtureSeed_FreshOwnedKeys_CreatesVerificationData();
        McpFixtureSeed_FreshOwnedKeys_CreatesVerificationData();
        // [THEN] Both own complete, distinct records; neither overwrites or removes earlier data.
        Assert.AreEqual(InitialHeaderCount + 6, Header.Count(), 'Both setup runs must retain their three time sheets.');
        Assert.AreEqual(InitialSeriesCount + 2, Series.Count(), 'Both setup runs must retain their own number series.');
    end;

    local procedure SeedMcpHeader(SheetNo: Code[20]; ResourceNo: Code[20]; StartingDate: Date)
    var
        Header: Record "Time Sheet Header";
    begin
        Header.Init();
        Header."No." := SheetNo;
        Header."Starting Date" := StartingDate;
        Header."Ending Date" := StartingDate + 6;
        Header.Validate("Resource No.", ResourceNo);
        Header.Description := 'Owned issue67 ' + SheetNo;
        Header.Insert(true);
    end;

    local procedure SeedMcpLine(SheetNo: Code[20]; JobNo: Code[20]; TaskNo: Code[20]; Quantity: Decimal)
    var
        Detail: Record "Time Sheet Detail";
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
    begin
        Header.Get(SheetNo);
        Line.Init();
        Line."Time Sheet No." := SheetNo;
        Line."Line No." := 10000;
        Line."Time Sheet Starting Date" := Header."Starting Date";
        if JobNo = '' then
            Line.Validate(Type, Line.Type::Resource)
        else begin
            Line.Validate(Type, Line.Type::Job);
            Line.Validate("Job No.", JobNo);
            Line.Validate("Job Task No.", TaskNo);
        end;
        Line.Description := 'Owned native67 line';
        Line.Insert(true);
        Detail.Init();
        Detail.Date := Header."Starting Date";
        Detail.CopyFromTimeSheetLine(Line);
        Detail.Validate(Quantity, Quantity);
        Detail.Insert(true);
    end;

    local procedure CreateNativeJournal(var Request: JsonObject)
    var
        Batch: Record "Job Journal Batch";
        JournalTemplateRecord: Record "Job Journal Template";
    begin
        JournalTemplateRecord.Init();
        JournalTemplateRecord.Name := CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(JournalTemplateRecord.Name));
        JournalTemplateRecord.Insert(true);
        Batch.Init();
        Batch."Journal Template Name" := JournalTemplateRecord.Name;
        Batch.Name := 'NATIVE67';
        Batch.Insert(true);
        Request.Add('journalTemplate', JournalTemplateRecord.Name);
        Request.Add('journalBatch', Batch.Name);
    end;

    local procedure DispatchPost(var TempArgument: Record "Message Argument ori" temporary; Request: JsonObject)
    var
        Library: Codeunit "Projects Test Library ori";
    begin
        Library.DispatchPost(TempArgument, Request);
    end;

    // Issue 211: caller guard. A direct Impl call without a licensed caller is refused before any work.
    [Test]
    procedure Scenario_AC02_211_DirectArchiveCallIsRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        HeaderArchive: Record "Time Sheet Header Archive";
        Line: Record "Time Sheet Line";
        RequestLog: Record "Request Log ori";
        Library: Codeunit "Projects Test Library ori";
        Impl: Codeunit "TS Sheet Archive Impl ori";
        MessageRef: RecordRef;
        Request: JsonObject;
        SheetNo: Code[20];
        HeaderCount: Integer;
        ArchiveCount: Integer;
        MessageCount: Integer;
        RequestLogCount: Integer;
        PreviousLanguage: Integer;
        LicenceError: Text;
        LicenceErrorIcelandic: Text;
    begin
        // Story #211 AC2 | Time: WorkDate minus two weeks meets archive cutoff | Risk: bulk archive
        SheetNo := CreateSheet(CreateResource(true), WorkDate() - 14, UserId());
        CreateLine(SheetNo, 10000, 'Approved');
        Line.Get(SheetNo, 10000);
        Line.Posted := true;
        Line.Modify(false);
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the counts compare real state
        HeaderCount := Header.Count();
        ArchiveCount := HeaderArchive.Count();
        MessageRef.Open(10077897); // Message ori (internal in Foundation, persistent outbound/queue messages)
        MessageCount := MessageRef.Count();
        MessageRef.Close();
        RequestLogCount := RequestLog.Count();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.TimeSheet.Archive";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        LicenceError := GetLastErrorText();
        GlobalLanguage(1039);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        LicenceErrorIcelandic := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual(Library.LicenceRefusalText(1033), LicenceError, 'The unlicensed caller is refused in 1033.');
        Assert.AreEqual(Library.LicenceRefusalText(1039), LicenceErrorIcelandic, 'The unlicensed caller is refused in 1039.');
        Assert.AreNotEqual(LicenceError, LicenceErrorIcelandic, 'The 1039 refusal is localized by Foundation.');
        Assert.IsTrue(Header.Get(SheetNo), 'The archivable sheet stays active.');
        Assert.IsFalse(HeaderArchive.Get(SheetNo), 'Nothing is archived by a refused call.');
        Assert.AreEqual(HeaderCount, Header.Count(), 'Active sheet count is unchanged.');
        Assert.AreEqual(ArchiveCount, HeaderArchive.Count(), 'Archive count is unchanged.');
        MessageRef.Open(10077897);
        Assert.AreEqual(MessageCount, MessageRef.Count(), 'No persistent message is created by a refused direct call.');
        Assert.AreEqual(RequestLogCount, RequestLog.Count(), 'No request log entry is created by a refused direct call.');
        MessageRef.Close();
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call sends no response.');
    end;

    // Issue 211 AC3: the licensed route through Dispatcher ori archives the sheet (also covered by Scenario_AC01 archive test at the same type).
    [Test]
    procedure Scenario_AC03_211_DispatcherArchiveSucceeds()
    var
        Header: Record "Time Sheet Header";
        HeaderArchive: Record "Time Sheet Header Archive";
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        Response: JsonObject;
        SheetNo: Code[20];
    begin
        // Story #211 AC3 | Time: WorkDate minus two weeks meets archive cutoff | Risk: bulk archive
        SheetNo := CreateSheet(CreateResource(true), WorkDate() - 14, UserId());
        CreateLine(SheetNo, 10000, 'Approved');
        Line.Get(SheetNo, 10000);
        Line.Posted := true;
        Line.Modify(false);
        Response := DispatchArchive211(Request);
        Assert.AreEqual('Success', ReadText(Response, 'status'), 'Dispatched archive succeeds.');
        Assert.IsFalse(Header.Get(SheetNo), 'Active sheet must be removed.');
        Assert.IsTrue(HeaderArchive.Get(SheetNo), 'Archive must contain the sheet.');
    end;

    /// <summary>Issue #211: Archive needs a licensed caller, so it runs through Foundation dispatch (no forged licence state).</summary>
    local procedure DispatchArchive211(Request: JsonObject) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        RequestText: Text;
        ResponseText: Text;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Commit();
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.TimeSheet.Archive", "Message Version ori"::"1.0", '', 'XTSARCHIVE211', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        if not Response.ReadFrom(ResponseText) then
            Error('Archive dispatch returned no JSON: %1 / %2', CopyStr(ResponseText, 1, 300), ContentType);
    end;

    local procedure Execute(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; RequestJson: JsonObject)
    var
        MsgInterface: Interface "Msg Interface ori";
    begin
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := MessageType;
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(RequestJson);
        if MessageType = "Message Type ori"::"Projects.TimeSheet.Reopen" then begin
            // Issue #209: Reopen needs a licensed caller, so it runs through Dispatcher ori (no forged licence state).
            Commit();
            Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
            exit;
        end;
        MsgInterface := TempArgument.GetMessageTypeInterface();
        MsgInterface.ExecuteBifrostTask(TempArgument);
    end;

    /// <summary>Issue 209 AC2: a direct Impl call without a licensed caller is refused and writes nothing.</summary>
    [Test]
    procedure Scenario_209_AC02_DirectReopenImplIsRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Library: Codeunit "Projects Test Library ori";
        Impl: Codeunit "TS Sheet Reopen Impl ori";
        Request: JsonObject;
        PreviousLanguage: Integer;
        LicenceError: Text;
    begin
        // Story #209, AC02 | Time: no date dependency | Risk: None
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.TimeSheet.Reopen";
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        LicenceError := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual(Library.LicenceRefusalText(1033), LicenceError, 'The unlicensed caller is refused.');
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call writes no response and sends nothing.');
    end;

    local procedure AssertRefusal(var TempArgument: Record "Message Argument ori" temporary; ExpectedCode: Text; ExpectedParameter: Text; ExpectedNext: Text)
    begin
        AssertRefusalResponse(TempArgument.GetResponseJson(), ExpectedCode, ExpectedParameter, ExpectedNext);
    end;

    local procedure AssertRefusalResponse(Response: JsonObject; ExpectedCode: Text; ExpectedParameter: Text; ExpectedNext: Text)
    begin
        Assert.AreEqual('Error', ReadText(Response, 'status'), 'The call should be refused.');
        Assert.AreEqual(ExpectedCode, ReadText(Response, 'code'), 'Refusal code.');
        Assert.AreEqual(ExpectedParameter, ReadText(Response, 'parameter'), 'Refusal parameter.');
        Assert.AreEqual(GetExpectedNextStep(ExpectedNext), ReadText(Response, 'nextStep'), 'Refusal next step.');
    end;

    local procedure GetExpectedNextStep(EnglishText: Text): Text
    begin
        if GlobalLanguage() <> 1039 then
            exit(EnglishText);
        case EnglishText of
            'Use the native name.':
                exit('Notaðu innlenda heitið.');
            'Send the key with the documented type.':
                exit('Sendu lykilinn með skráðu tagi.');
            'Send the missing key.':
                exit('Sendu lykilinn sem vantar.');
            'Remove the unknown key.':
                exit('Fjarlægðu óþekkta lykilinn.');
            'Use an identifier that exists.':
                exit('Notaðu auðkenni sem er til.');
            'Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets.':
                exit('Úthlutaðu heimildasamstæðunum BIFROST Full ori og PROJ TS ADMIN ori.');
        end;
        Error('Missing Icelandic test expectation for %1.', EnglishText);
    end;

    local procedure ReadText(Response: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
        Nested: Text;
    begin
        if not Response.Get(Name, Token) then
            exit('');
        if Token.IsValue() then
            exit(Token.AsValue().AsText());
        Token.WriteTo(Nested);
        exit(Nested);
    end;

    local procedure RemovePendingFixtureLeftovers()
    var
        PendingFixture: Codeunit "TS Pending Fixture ori";
    begin
        // The bulk reopen visits every sheet before the cutoff, also the TS62 sheets an interrupted run left behind (#268).
        PendingFixture.Cleanup();
    end;

    local procedure IsolateFromOtherPendingLines(OwnSheetNo: Code[20]; EndingDateTo: Date)
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
    begin
        // Reopen scans every sheet ending on or before the cutoff, so lines that already exist in the
        // database (demo data on a CI container) would change the count or fail the standard checks.
        // The test runner rolls this back.
        Header.SetFilter("Ending Date", '<=%1', EndingDateTo);
        Header.SetFilter("No.", '<>%1', OwnSheetNo);
        if Header.FindSet() then
            repeat
                Line.SetRange("Time Sheet No.", Header."No.");
                Line.SetFilter(Status, '%1|%2', Line.Status::Submitted, Line.Status::Approved);
                Line.ModifyAll(Status, Line.Status::Open, false);
            until Header.Next() = 0;
    end;

    local procedure CreateResource(UseTimeSheet: Boolean): Code[20]
    var
        Resource: Record Resource;
        UnitOfMeasure: Record "Unit of Measure";
        LibraryResource: Codeunit "Library - Resource";
    begin
        EnsureUserSetup();
        LibraryResource.CreateResourceNew(Resource);
        if Resource.Type <> Resource.Type::Person then
            Resource.Validate(Type, Resource.Type::Person);
        if Resource."Base Unit of Measure" = '' then begin
            if not UnitOfMeasure.Get('HOUR') then begin
                UnitOfMeasure.Init();
                UnitOfMeasure.Code := 'HOUR';
                UnitOfMeasure.Description := 'Hour';
                UnitOfMeasure.Insert(true);
            end;
            Resource.Validate("Base Unit of Measure", UnitOfMeasure.Code);
        end;
        Resource.Validate("Use Time Sheet", UseTimeSheet);
        Resource."Time Sheet Owner User ID" := CopyStr(UserId(), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
        Resource."Time Sheet Approver User ID" := Resource."Time Sheet Owner User ID";
        Resource.Modify(true);
        exit(Resource."No.");
    end;

    local procedure EnsureUserSetup()
    var
        UserSetup: Record "User Setup";
    begin
        // Standard approve and reject read User Setup for the caller before they compare the line approver.
        if UserSetup.Get(UserId()) then
            exit;
        UserSetup.Init();
        UserSetup.Validate("User ID", CopyStr(UserId(), 1, MaxStrLen(UserSetup."User ID")));
        UserSetup.Insert(true);
    end;

    local procedure CreateSheet(ResourceNo: Code[20]; StartingDate: Date; Owner: Text): Code[20]
    var
        Header: Record "Time Sheet Header";
    begin
        Header.Init();
        Header."No." := CopyStr('W17' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Header."No."));
        Header."Resource No." := ResourceNo;
        Header."Starting Date" := StartingDate;
        Header."Ending Date" := StartingDate + 6;
        Header."Owner User ID" := CopyStr(Owner, 1, MaxStrLen(Header."Owner User ID"));
        Header."Approver User ID" := CopyStr(Owner, 1, MaxStrLen(Header."Approver User ID"));
        Header.Insert(false);
        exit(Header."No.");
    end;

    local procedure CreateLine(SheetNo: Code[20]; LineNo: Integer; StatusName: Text)
    var
        Line: Record "Time Sheet Line";
        Header: Record "Time Sheet Header";
    begin
        Header.Get(SheetNo);
        Line.Init();
        Line."Time Sheet No." := SheetNo;
        Line."Line No." := LineNo;
        Line."Time Sheet Starting Date" := Header."Starting Date";
        Line.Type := Line.Type::Resource;
        case StatusName of
            'Submitted':
                Line.Status := Line.Status::Submitted;
            'Approved':
                Line.Status := Line.Status::Approved;
            else
                Line.Status := Line.Status::Open;
        end;
        Line.Insert(false);
    end;

    // ---------------- #173: one-call Post through the shared #172 selection ----------------

    [Test]
    procedure Scenario_AC01_AC03_173_PostUsesSharedSuggestionAndLineType()
    var
        LedgerEntry: Record "Job Ledger Entry";
        Subscriber: Codeunit "TS Native Bulk Tests";
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #173 AC1/AC3 | Time: WorkDate fixture | Risk: standard report event and line type reach the posted entry
        // [GIVEN] A chargeable approved day and a standard report subscriber that sets the description.
        Fixture172(Request, true, 1);
        BindSubscription(Subscriber);
        // [WHEN] Post runs with the time sheet filter.
        Response := Call173(Request);
        UnbindSubscription(Subscriber);
        // [THEN] The posted entry carries the extension field and line type Billable.
        Assert.AreEqual('Success', Response.GetText('status'), 'Post succeeds. ' + Response.GetText('nextStep'));
        Assert.AreEqual(1, Response.GetInteger('postedLines'), 'One day posted.');
        LedgerEntry.SetRange("Job No.", JobOf173(Request));
        LedgerEntry.FindFirst();
        Assert.AreEqual('EXTENSION172', LedgerEntry.Description, 'The standard event field reaches the posted entry.');
        Assert.AreEqual(LedgerEntry."Line Type"::Billable, LedgerEntry."Line Type", 'Chargeable posts as Billable, not Both Budget and Billable.');
        Assert.IsFalse(Response.Contains('archivedTimeSheets'), 'No archive fields without archive.');
    end;

    [Test]
    procedure Scenario_AC03_173_NonChargeablePostsBlankLineType()
    var
        LedgerEntry: Record "Job Ledger Entry";
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #173 AC3 | Time: WorkDate fixture | Risk: no budget line on non-chargeable work
        Fixture172(Request, false, 1);
        Response := Call173(Request);
        Assert.AreEqual('Success', Response.GetText('status'), 'Post succeeds.');
        LedgerEntry.SetRange("Job No.", JobOf173(Request));
        LedgerEntry.FindFirst();
        Assert.AreEqual(LedgerEntry."Line Type"::" ", LedgerEntry."Line Type", 'Non-chargeable posts with a blank line type.');
    end;

    [Test]
    procedure Scenario_AC08_173_TwoRunsTakeEveryNumberFromTheSeries()
    var
        LedgerEntry: Record "Job Ledger Entry";
        Numbers: List of [Code[20]];
        Request: JsonObject;
        First: JsonObject;
        Response: JsonObject;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #173 AC8 | Time: WorkDate fixture | Risk: GetNextNo once + IncStr left the series behind
        // [GIVEN] Four approved days; the first run posts two of them, the second run the other two.
        Fixture172(Request, true, 4);
        First := Request.Clone().AsObject();
        First.Add('endingDate', Format(WorkDate() + 1, 0, 9));
        Response := Call173(First);
        Assert.AreEqual(2, Response.GetInteger('postedLines'), 'First run posts two days.');
        Response := Call173(Request);
        Assert.AreEqual(2, Response.GetInteger('postedLines'), 'Second run posts the remaining two days.');
        // [THEN] Four different numbers, and the series records the last one.
        LedgerEntry.SetRange("Job No.", JobOf173(Request));
        LedgerEntry.FindSet();
        repeat
            Assert.IsFalse(Numbers.Contains(LedgerEntry."Document No."), 'No number is used twice: ' + LedgerEntry."Document No.");
            Numbers.Add(LedgerEntry."Document No.");
        until LedgerEntry.Next() = 0;
        Assert.AreEqual(4, Numbers.Count(), 'Four posted entries.');
        Assert.AreEqual('W172000004', LastNoUsed173(Request), 'The series records every posted number.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC04_173_QueuedDaySkippedAndExistingLineStays()
    var
        JournalLine: Record "Job Journal Line";
        Detail: Record "Time Sheet Detail";
        Request: JsonObject;
        Transfer: JsonObject;
        Response: JsonObject;
        Skipped: JsonToken;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #173 AC4, #298 ruling pt 2 | Time: WorkDate fixture | Risk: double posting of queued days
        // [GIVEN] Day 1 already waits in a batch without a number series.
        Fixture172(Request, true, 2);
        RemoveBatchSeries298(Request);
        Transfer := Request.Clone().AsObject();
        Transfer.Add('endingDate', Format(WorkDate(), 0, 9));
        Assert.AreEqual('Success', Call172(Transfer, false).GetText('status'), 'Day 1 queued.');
        // [WHEN] Post runs on the whole sheet.
        Response := Call173(Request);
        // [THEN] Only day 2 posts; day 1 is reported with its batch and stays queued.
        Assert.AreEqual('Success', Response.GetText('status'), 'Post succeeds on an occupied batch without a series.');
        Assert.AreEqual(1, Response.GetInteger('postedLines'), 'Only the new day posts.');
        Response.GetArray('skipped').Get(0, Skipped);
        Assert.AreEqual(Request.GetText('journalBatch'), Skipped.AsObject().GetText('journalBatch'), 'Skipped day names its batch.');
        JournalLine.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        JournalLine.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
        Assert.AreEqual(1, JournalLine.Count(), 'The queued line stays in the batch.');
        Detail.Get(Request.GetText('timeSheetNo'), 10000, WorkDate());
        Assert.IsFalse(Detail.Posted, 'The queued day is not posted by this call.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_298_WaitingLinesInNumberedBatchRefuseAndStayPostable()
    var
        JournalLine: Record "Job Journal Line";
        Detail: Record "Time Sheet Detail";
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        First: JsonObject;
        Waiting: JsonObject;
        Send: JsonObject;
        Methods: List of [Text];
        Method: Text;
        SheetDates: JsonObject;
        OriginalDate: Date;
        OriginalLanguage: Integer;
        Language: Integer;
    begin
        OriginalDate := WorkDate();
        OriginalLanguage := GlobalLanguage();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        Methods.Add('Standard');
        Methods.Add('ByDate');
        Methods.Add('Single');
        foreach Method in Methods do begin
            // [GIVEN] A numbered batch: day 1 posted (the series has a last number), day 2 waiting, day 3 approved.
            Fixture172(Request, true, 3);
            First := Request.Clone().AsObject();
            First.Add('endingDate', Format(WorkDate(), 0, 9));
            Assert.AreEqual('Success', Call173(First).GetText('status'), Method + ': day 1 posts.');
            Waiting := Request.Clone().AsObject();
            Waiting.Add('startingDate', Format(WorkDate() + 1, 0, 9));
            Waiting.Add('endingDate', Format(WorkDate() + 1, 0, 9));
            Assert.AreEqual('Success', Call172(Waiting, false).GetText('status'), Method + ': day 2 waits.');
            Request.Add('documentNoMethod', Method);
            foreach Language in LanguageIds298() do begin
                GlobalLanguage(Language);
                // [WHEN] Post is sent without and with expectedCount, and for an empty selection.
                // [THEN] The same refusal every time, with the batch as the received value.
                DispatchAsSent298(TempArgument, Request);
                AssertWaitingRefusal298(TempArgument, Request);
                Send := Request.Clone().AsObject();
                Send.Add('expectedCount', 1);
                DispatchAsSent298(TempArgument, Send);
                AssertWaitingRefusal298(TempArgument, Send);
                Send := Request.Clone().AsObject();
                Send.Add('startingDate', Format(WorkDate() + 6, 0, 9));
                Send.Add('expectedCount', 0);
                DispatchAsSent298(TempArgument, Send);
                AssertWaitingRefusal298(TempArgument, Send);
            end;
            GlobalLanguage(OriginalLanguage);
            // [THEN] Nothing is posted, no number is used and the waiting line is unchanged.
            Detail.Get(Request.GetText('timeSheetNo'), 10000, WorkDate() + 2);
            Assert.IsFalse(Detail.Posted, Method + ': day 3 is not posted.');
            Assert.AreEqual('W172000001', LastNoUsed173(Request), Method + ': the last number used is unchanged.');
            JournalLine.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
            JournalLine.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
            Assert.AreEqual(1, JournalLine.Count(), Method + ': only the waiting line is in the batch.');
            JournalLine.FindFirst();
            Assert.AreEqual('W172000002', JournalLine."Document No.", Method + ': the waiting number is unchanged.');
            // [THEN] Preview and transfer still work, and the waiting lines post as they are.
            Clear(SheetDates);
            SheetDates := Request.Clone().AsObject();
            SheetDates.Remove('documentNoMethod');
            Assert.AreEqual('Success', Call172(SheetDates, true).GetText('status'), Method + ': PreviewPost works.');
            Assert.AreEqual('Success', Call172(SheetDates, false).GetText('status'), Method + ': TransferToJournal works.');
            PostWaiting298(Request);
            Detail.Get(Request.GetText('timeSheetNo'), 10000, WorkDate() + 2);
            Assert.IsTrue(Detail.Posted, Method + ': the waiting lines post without editing numbers.');
            // [THEN] Post works on the emptied batch.
            Assert.AreEqual('Success', Call173(Request).GetText('status'), Method + ': Post works on the batch.');
        end;
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_302_RefusalIsTheSameWithAndWithoutExpectedCount()
    var
        TempArgument: Record "Message Argument ori" temporary;
        LedgerEntry: Record "Job Ledger Entry";
        Base: JsonObject;
        NoSeries: JsonObject;
        Cases: List of [Text];
        CaseText: Text;
        Request: JsonObject;
        Without: JsonObject;
        WithCount: JsonObject;
        OriginalLanguage: Integer;
        Language: Integer;
        Before: Integer;
    begin
        // [GIVEN] Confirmation is required, a numbered batch with approved hours, and a batch without a number series.
        RequireConfirmation302();
        Fixture172(Base, true, 1);
        CreateNativeJournal(NoSeries);
        Before := LedgerEntry.Count();
        OriginalLanguage := GlobalLanguage();
        Cases.Add('{}');
        Cases.Add(Change302(Base, 'journalTemplate', 'N302NO'));
        Cases.Add(Change302(Base, 'journalBatch', 'N302NO'));
        Cases.Add(Change302(Base, 'timeSheetNo', 'N302NO'));
        Cases.Add(Change302(Base, 'resourceNo', 'N302NO'));
        Cases.Add(Change302(Base, 'projectNo', 'N302NO'));
        Cases.Add(Change302(Base, 'taskNo', 'N302NO'));
        Cases.Add(Change302(Base, 'documentNoMethod', 'Other'));
        Cases.Add(Change302(Base, 'unknownKey', 'x'));
        Cases.Add(Change302(Base, 'startingDate', 'not a date'));
        Request := Base.Clone().AsObject();
        Request.Add('startingDate', '2027-01-06');
        Request.Add('endingDate', '2027-01-05');
        Request.WriteTo(CaseText);
        Cases.Add(CaseText);
        NoSeries.Add('documentNoMethod', 'Single');
        NoSeries.WriteTo(CaseText);
        Cases.Add(CaseText);
        foreach Language in LanguageIds298() do begin
            GlobalLanguage(Language);
            foreach CaseText in Cases do begin
                Clear(Request);
                Request.ReadFrom(CaseText);
                // [WHEN] The call is sent without and with expectedCount.
                DispatchAsSent298(TempArgument, Request);
                Without := TempArgument.GetResponseJson();
                Request.Add('expectedCount', 0);
                DispatchAsSent298(TempArgument, Request);
                WithCount := TempArgument.GetResponseJson();
                // [THEN] The same refusal, never a request to confirm.
                Assert.AreEqual('Error', ReadText(Without, 'status'), CaseText);
                Assert.AreNotEqual('ConfirmationRequired', ReadText(Without, 'code'), CaseText);
                Assert.AreEqual(ReadText(WithCount, 'code'), ReadText(Without, 'code'), CaseText);
                Assert.AreEqual(ReadText(WithCount, 'parameter'), ReadText(Without, 'parameter'), CaseText);
                Assert.AreEqual(ReadText(WithCount, 'error'), ReadText(Without, 'error'), CaseText);
                Assert.AreEqual(ReadText(WithCount, 'nextStep'), ReadText(Without, 'nextStep'), CaseText);
            end;
            // [THEN] AC2: a valid call without expectedCount still asks for confirmation with the right count.
            DispatchAsSent298(TempArgument, Base);
            Assert.AreEqual('ConfirmationRequired', ReadText(TempArgument.GetResponseJson(), 'code'), 'Valid call asks for confirmation.');
            Assert.AreEqual('1', ReadText(TempArgument.GetResponseJson(), 'expected'), 'One day would post.');
        end;
        GlobalLanguage(OriginalLanguage);
        Assert.AreEqual(Before, LedgerEntry.Count(), 'Nothing is posted.');
    end;

    local procedure RequireConfirmation302()
    var
        Setup: Record "Setup ori";
        SetupRef: RecordRef;
    begin
        if not Setup.Get() then begin
            Setup.Init();
            Setup.Insert();
        end;
        // Field 36 "Require Irreversible Confirm" is internal to Foundation; the runner rolls the change back.
        SetupRef.GetTable(Setup);
        SetupRef.Field(36).Value(true);
        SetupRef.Modify();
    end;

    local procedure Change302(Base: JsonObject; Name: Text; Value: Text) Result: Text
    var
        Request: JsonObject;
    begin
        Request := Base.Clone().AsObject();
        if not Request.Replace(Name, Value) then
            Request.Add(Name, Value);
        Request.WriteTo(Result);
    end;

    local procedure LanguageIds298() Result: List of [Integer]
    begin
        Result.Add(1033);
        Result.Add(1039);
    end;

    local procedure DispatchAsSent298(var TempArgument: Record "Message Argument ori" temporary; Request: JsonObject)
    var
        Library: Codeunit "Projects Test Library ori";
    begin
        Library.DispatchPostAsSent(TempArgument, Request);
    end;

    local procedure AssertWaitingRefusal298(var TempArgument: Record "Message Argument ori" temporary; Request: JsonObject)
    var
        Response: JsonObject;
    begin
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('PreconditionFailed', ReadText(Response, 'code'), 'Code.');
        Assert.AreEqual('journalBatch', ReadText(Response, 'parameter'), 'Parameter.');
        Assert.AreEqual(Request.GetText('journalBatch'), ReadText(Response, 'received'), 'Received batch.');
        Assert.AreNotEqual('', ReadText(Response, 'nextStep'), 'Next step.');
        if GlobalLanguage() = 1033 then
            Assert.AreEqual('Post or delete the waiting lines in that batch, or send a journalBatch without waiting lines.', ReadText(Response, 'nextStep'), 'Next step text.');
    end;

    local procedure RemoveBatchSeries298(Request: JsonObject)
    var
        Batch: Record "Job Journal Batch";
    begin
        Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        Batch."No. Series" := '';
        Batch.Modify();
    end;

    local procedure PostWaiting298(Request: JsonObject)
    var
        JournalLine: Record "Job Journal Line";
        JobPost: Codeunit "Job Jnl.-Post Batch";
    begin
        JournalLine.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        JournalLine.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
        JournalLine.FindFirst();
        JobPost.Run(JournalLine);
    end;

    [Test]
    procedure Scenario_AC04_173_BrokenExistingNumbersRefuseBeforePosting()
    var
        JournalLine: Record "Job Journal Line";
        Detail: Record "Time Sheet Detail";
        Request: JsonObject;
        Transfer: JsonObject;
        Response: JsonObject;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #173 ruling 7807688904 pt 1 | Time: WorkDate fixture | Risk: posting over a broken sequence
        Fixture172(Request, true, 2);
        Transfer := Request.Clone().AsObject();
        Transfer.Add('endingDate', Format(WorkDate(), 0, 9));
        Call172(Transfer, false);
        JournalLine.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        JournalLine.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
        JournalLine.FindFirst();
        JournalLine."Document No." := 'X173';
        JournalLine.Modify();
        Response := Call173(Request);
        Assert.AreNotEqual('Success', Response.GetText('status'), 'A broken existing sequence is refused.');
        Detail.Get(Request.GetText('timeSheetNo'), 10000, WorkDate() + 1);
        Assert.IsFalse(Detail.Posted, 'Nothing is posted.');
        JournalLine.FindFirst();
        Assert.AreEqual('X173', JournalLine."Document No.", 'The existing line is unchanged.');
        Assert.AreEqual(1, JournalLine.Count(), 'No new journal line stays.');
        Assert.AreEqual('', LastNoUsed173(Request), 'The series is unchanged.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC05_173_FailureAfterFirstPostingLeavesNothing()
    var
        LedgerEntry: Record "Job Ledger Entry";
        JournalLine: Record "Job Journal Line";
        Detail: Record "Time Sheet Detail";
        Subscriber: Codeunit "TS Native Bulk Tests";
        Request: JsonObject;
        Response: JsonObject;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #173 AC5 | Time: WorkDate fixture | Risk: partial posting
        // [GIVEN] Two days and a forced failure while the second day posts.
        Fixture172(Request, true, 2);
        Subscriber.SetFailAtLedgerEntry173(2);
        BindSubscription(Subscriber);
        Response := Call173(Request);
        UnbindSubscription(Subscriber);
        // [THEN] No entries, no journal lines, no posted days, series unchanged.
        Assert.AreNotEqual('Success', Response.GetText('status'), 'The forced failure refuses the call.');
        LedgerEntry.SetRange("Job No.", JobOf173(Request));
        Assert.IsTrue(LedgerEntry.IsEmpty(), 'No ledger entry stays.');
        JournalLine.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        JournalLine.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
        Assert.IsTrue(JournalLine.IsEmpty(), 'No journal line stays.');
        Detail.Get(Request.GetText('timeSheetNo'), 10000, WorkDate());
        Assert.IsFalse(Detail.Posted, 'The first day is not posted.');
        Assert.AreEqual('', LastNoUsed173(Request), 'The series is unchanged.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC05_AC06_173_ExpectedCountUsesFiltersAndPreview()
    var
        TempArgument: Record "Message Argument ori" temporary;
        LedgerEntry: Record "Job Ledger Entry";
        ConfirmGate: Codeunit "Confirm Gate ori";
        Request: JsonObject;
        Filtered: JsonObject;
        Preview: JsonObject;
        Response: JsonObject;
        OriginalDate: Date;
    begin
        // Keep every fixture day inside the sheet's week whatever the session WorkDate is (late-week days overflow it otherwise).
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        // Story #173 AC5/AC6 | Time: WorkDate fixture | Risk: count without filters
        Fixture172(Request, true, 3);
        Filtered := Request.Clone().AsObject();
        Filtered.Add('endingDate', Format(WorkDate(), 0, 9));
        // [WHEN] PreviewPost runs with the filter.
        Preview := Call172(Filtered, true);
        // [THEN] It returns the number to send.
        Assert.AreEqual(1, Preview.GetInteger('expectedCount'), 'PreviewPost returns the filtered count.');
        // [THEN] A wrong count refuses and posts nothing.
        Filtered.Add('expectedCount', 3);
        Response := Call173(Filtered);
        Assert.AreNotEqual('Success', Response.GetText('status'), 'A wrong expectedCount is refused.');
        LedgerEntry.SetRange("Job No.", JobOf173(Request));
        Assert.IsTrue(LedgerEntry.IsEmpty(), 'Nothing posted on a wrong count.');
        // [THEN] The Foundation gate counts with the filters, and the right count posts.
        Filtered.Replace('expectedCount', 1);
        InitArgument(TempArgument, Filtered);
        Assert.IsTrue(ConfirmGate.Check(TempArgument, "Message Type ori"::"Projects.TimeSheet.Post"), 'The gate counts with the filters.');
        Response := Call173(Filtered);
        Assert.AreEqual(1, Response.GetInteger('postedLines'), 'The previewed count posts.');
        WorkDate(OriginalDate);
    end;

    [Test]
    procedure Scenario_AC09_173_ArchiveDefaultOffAndPeriodNotEnded()
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Response: JsonObject;
        Entry: JsonToken;
        Reason: JsonToken;
    begin
        // Story #173 AC9/AC10/AC11 | Time: current period | Risk: archiving an unfinished period
        Fixture172(Request, true, 1);
        Request.Add('archive', true);
        Response := Call173(Request);
        Assert.AreEqual('Success', Response.GetText('status'), 'Post succeeds.');
        Assert.AreEqual(0, Response.GetArray('archivedTimeSheets').Count(), 'Current period is not archived.');
        Response.GetArray('notArchivedTimeSheets').Get(0, Entry);
        Assert.AreEqual(1, Entry.AsObject().GetArray('reasons').Count(), 'Only the period reason.');
        Entry.AsObject().GetArray('reasons').Get(0, Reason);
        Assert.AreEqual('PeriodNotEnded', Reason.AsValue().AsText(), 'Reason PeriodNotEnded.');
        Assert.IsTrue(Header.Get(Request.GetText('timeSheetNo')), 'The sheet stays.');
    end;

    [Test]
    procedure Scenario_AC09_173_FullyPostedEndedSheetArchivedOthersUntouched()
    var
        Header: Record "Time Sheet Header";
        HeaderArchive: Record "Time Sheet Header Archive";
        Request: JsonObject;
        Other: JsonObject;
        Response: JsonObject;
        SavedWorkDate: Date;
        EmptySheet: Code[20];
    begin
        // Story #173 AC9/AC11 | Time: work date moved past the period | Risk: archiving or deleting unrelated sheets
        Fixture172(Request, true, 1);
        Fixture172(Other, true, 1);
        Call173(Other);
        Header.Get(Request.GetText('timeSheetNo'));
        EmptySheet := CreateSheet(Header."Resource No.", Header."Starting Date" - 7, UserId());
        SavedWorkDate := WorkDate();
        WorkDate(Header."Ending Date" + 1);
        Request.Add('archive', true);
        Response := Call173(Request);
        WorkDate(SavedWorkDate);
        Assert.AreEqual('Success', Response.GetText('status'), 'Post succeeds.');
        Assert.AreEqual(1, Response.GetArray('archivedTimeSheets').Count(), 'The fully posted, ended sheet is archived.');
        Assert.IsFalse(Header.Get(Request.GetText('timeSheetNo')), 'Moved to the archive.');
        Assert.IsTrue(HeaderArchive.Get(Request.GetText('timeSheetNo')), 'Archive header exists.');
        Assert.IsTrue(Header.Get(Other.GetText('timeSheetNo')), 'A fully posted sheet outside the call stays.');
        Assert.IsTrue(Header.Get(EmptySheet), 'An empty old sheet is not deleted.');
    end;

    [Test]
    procedure Scenario_AC10_173_UnpostedAbsenceAndOverlappingReasons()
    var
        Line: Record "Time Sheet Line";
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Ended: JsonObject;
        Response: JsonObject;
        Entry: JsonToken;
        TimeSheetNo: Code[20];
        SavedWorkDate: Date;
    begin
        // Story #173 AC10/AC11 | Time: current and ended period | Risk: wrong or missing reasons
        // [GIVEN] Sheet A has an approved, unposted absence line; its period is ended.
        Fixture172(Ended, true, 1);
        TimeSheetNo := CopyStr(Ended.GetText('timeSheetNo'), 1, MaxStrLen(TimeSheetNo));
        CreateLine(TimeSheetNo, 20000, 'Approved');
        Line.Get(Ended.GetText('timeSheetNo'), 20000);
        Line.Type := Line.Type::Absence;
        Line.Modify(false);
        Header.Get(Ended.GetText('timeSheetNo'));
        SavedWorkDate := WorkDate();
        WorkDate(Header."Ending Date" + 1);
        Ended.Add('archive', true);
        Response := Call173(Ended);
        WorkDate(SavedWorkDate);
        Response.GetArray('notArchivedTimeSheets').Get(0, Entry);
        Assert.AreEqual('["UnpostedLines"]', JsonText173(Entry.AsObject().GetArray('reasons')), 'Unposted absence alone.');
        Assert.IsTrue(Header.Get(Ended.GetText('timeSheetNo')), 'The sheet stays and the posting stands.');
        Assert.AreEqual(1, Response.GetInteger('postedLines'), 'The posting stands.');
        // [GIVEN] Sheet B has an open line in the current period: every reason, in order.
        Fixture172(Request, true, 1);
        TimeSheetNo := CopyStr(Request.GetText('timeSheetNo'), 1, MaxStrLen(TimeSheetNo));
        CreateLine(TimeSheetNo, 20000, 'Open');
        Request.Add('archive', true);
        Response := Call173(Request);
        Response.GetArray('notArchivedTimeSheets').Get(0, Entry);
        Assert.AreEqual('["UnpostedLines","OpenLines","PeriodNotEnded"]', JsonText173(Entry.AsObject().GetArray('reasons')), 'Overlapping reasons in order.');
        Assert.AreNotEqual('', Entry.AsObject().GetText('message'), 'Translated explanation.');
    end;

    [Test]
    procedure Scenario_AC10_173_ArchiveWithNothingPostedReturnsEmptyArrays()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #173 ruling 7807688904 pt 2 | Time: WorkDate | Risk: missing fields on a no-op
        CreateNativeJournal(Request);
        Request.Add('resourceNo', CreateResource(true));
        Request.Add('archive', true);
        Response := Call173(Request);
        Assert.AreEqual('Success', Response.GetText('status'), 'Empty selection succeeds.');
        Assert.AreEqual(0, Response.GetInteger('postedLines'), 'Nothing posted.');
        Assert.AreEqual(0, Response.GetArray('archivedTimeSheets').Count(), 'Empty archived array.');
        Assert.AreEqual(0, Response.GetArray('notArchivedTimeSheets').Count(), 'Empty not-archived array.');
    end;

    [Test]
    procedure Scenario_AC11_173_ArchiveWithoutArchiveRightsRefusedBeforePosting()
    var
        TempArgument: Record "Message Argument ori" temporary;
        LedgerEntry: Record "Job Ledger Entry";
        Detail: Record "Time Sheet Detail";
        PermissionsMock: Codeunit "Permissions Mock";
        Request: JsonObject;
        Empty: JsonObject;
        Response: JsonObject;
        EmptyResponse: JsonObject;
    begin
        // Story #173 AC11, ruling 7807688904 pt 3 | Time: WorkDate fixture | Risk: posting before the archive refusal
        Fixture172(Request, true, 1);
        Request.Add('archive', true);
        CreateNativeJournal(Empty);
        Empty.Add('resourceNo', CreateResource(true));
        Empty.Add('archive', true);
        PermissionsMock.Start();
        PermissionsMock.ClearAssignments();
        PermissionsMock.Assign('TSPostNoArchive ori');
        DispatchPost(TempArgument, Request);
        Response := TempArgument.GetResponseJson();
        DispatchPost(TempArgument, Empty);
        EmptyResponse := TempArgument.GetResponseJson();
        PermissionsMock.Stop();
        Assert.AreEqual('PermissionDenied', ReadText(Response, 'code'), 'Postable selection refused. ' + ReadText(Response, 'error'));
        Assert.AreEqual('archive', ReadText(Response, 'parameter'), 'The refusal names archive.');
        Assert.AreEqual('PermissionDenied', ReadText(EmptyResponse, 'code'), 'Empty selection refused too.');
        LedgerEntry.SetRange("Job No.", JobOf173(Request));
        Assert.IsTrue(LedgerEntry.IsEmpty(), 'Nothing posted.');
        Detail.Get(Request.GetText('timeSheetNo'), 10000, WorkDate());
        Assert.IsFalse(Detail.Posted, 'The day stays unposted.');
        Assert.AreEqual('', LastNoUsed173(Request), 'No number taken.');
    end;

    local procedure Call173(Request: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        DispatchPost(TempArgument, Request);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure JobOf173(Request: JsonObject): Code[20]
    var
        Line: Record "Time Sheet Line";
    begin
        Line.Get(Request.GetText('timeSheetNo'), 10000);
        exit(Line."Job No.");
    end;

    local procedure LastNoUsed173(Request: JsonObject): Code[20]
    var
        Batch: Record "Job Journal Batch";
        SeriesLine: Record "No. Series Line";
    begin
        Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        SeriesLine.SetRange("Series Code", Batch."No. Series");
        SeriesLine.FindFirst();
        exit(SeriesLine."Last No. Used");
    end;

    local procedure JsonText173(Value: JsonArray) Result: Text
    begin
        Value.WriteTo(Result);
    end;

    procedure SetFailAtLedgerEntry173(Value: Integer)
    begin
        FailAtLedgerEntry173 := Value;
        LedgerEntries173 := 0;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Job Ledger Entry", OnAfterInsertEvent, '', false, false)]
    local procedure ForcedFailure173(var Rec: Record "Job Ledger Entry")
    var
        ForcedErr: Label 'Forced failure for #173 AC5.', Locked = true;
    begin
        if FailAtLedgerEntry173 = 0 then
            exit;
        LedgerEntries173 += 1;
        if LedgerEntries173 >= FailAtLedgerEntry173 then
            Error(ForcedErr);
    end;

    [Test]
    procedure Scenario_275_PreviewPost_RequiredInputNamesCorrection()
    var
        Library: Codeunit "Projects Test Library ori";
        Request: JsonObject;
    begin
        // Issue #275 | Time: controlled WorkDate fixture | Risk: None
        // [GIVEN] An approved time sheet day and an existing journal batch with a number series.
        Fixture172(Request, true, 1);
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.TimeSheet.PreviewPost", Request, 'journalTemplate', 10);
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.TimeSheet.PreviewPost", Request, 'journalBatch', 10);
    end;

    [Test]
    procedure Scenario_275_TransferToJournal_RequiredInputNamesCorrection()
    var
        Library: Codeunit "Projects Test Library ori";
        Request: JsonObject;
    begin
        // Issue #275 | Time: controlled WorkDate fixture | Risk: None
        // [GIVEN] An approved time sheet day and an existing journal batch with a number series.
        Fixture172(Request, true, 1);
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.TimeSheet.TransferToJournal", Request, 'journalTemplate', 10);
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.TimeSheet.TransferToJournal", Request, 'journalBatch', 10);
    end;

    [Test]
    procedure Scenario_275_PreviewPostEmptyData_NamesBothCorrections()
    begin
        // Issue #275 | Time: controlled WorkDate fixture | Risk: None
        AssertEmptyData275("Message Type ori"::"Projects.TimeSheet.PreviewPost", false);
    end;

    [Test]
    procedure Scenario_275_TransferEmptyData_NamesBothCorrections()
    begin
        // Issue #275 | Time: controlled WorkDate fixture | Risk: None
        AssertEmptyData275("Message Type ori"::"Projects.TimeSheet.TransferToJournal", false);
    end;

    [Test]
    procedure Scenario_275_EmptyDataUnderPostRole_NamesBothCorrections()
    begin
        // Issue #275 | Time: controlled WorkDate fixture | Risk: None
        AssertEmptyData275("Message Type ori"::"Projects.TimeSheet.PreviewPost", true);
        AssertEmptyData275("Message Type ori"::"Projects.TimeSheet.TransferToJournal", true);
    end;

    local procedure AssertEmptyData275(MessageType: Enum "Message Type ori"; RestrictedRole: Boolean)
    var
        PermissionsMock: Codeunit "Permissions Mock";
        Library: Codeunit "Projects Test Library ori";
        FixtureRequest: JsonObject;
        EmptyRequest: JsonObject;
        Response: JsonObject;
        Errors: JsonArray;
        ErrorToken: JsonToken;
        FieldNames: List of [Text];
        Before: Text;
        FieldName: Text;
        LanguageId: Integer;
        PreviousLanguage: Integer;
        Index: Integer;
    begin
        // [GIVEN] An approved time sheet day that a valid request would use.
        Fixture172(FixtureRequest, true, 1);
        FieldNames.Add('journalTemplate');
        FieldNames.Add('journalBatch');
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in Library.RefusalLanguages() do begin
            GlobalLanguage(LanguageId);
            Before := Library.BusinessSnapshot();
            // [WHEN] data is an empty object.
            if RestrictedRole then begin
                Commit();
                PermissionsMock.Start();
                PermissionsMock.ClearAssignments();
                PermissionsMock.Assign('All Objects');
                PermissionsMock.Assign('D365 BASIC');
                PermissionsMock.Assign('BIFROST Read ori');
                PermissionsMock.Assign('PROJ TS POST ori');
            end;
            Response := Library.DispatchPublic(MessageType, EmptyRequest);
            if RestrictedRole then
                PermissionsMock.Stop();
            // [THEN] Both errors stay in order with their own nextStep, and the top level names both corrections.
            Assert.AreEqual('Error', Response.GetText('status'), 'The request must be refused: ' + Format(Response));
            Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'The top-level code must stay.');
            Assert.IsTrue(Response.Contains('hint'), 'The help hint must stay.');
            Errors := Response.GetArray('errors');
            Assert.AreEqual(2, Errors.Count(), 'Both missing fields must be collected: ' + Format(Response));
            Index := 0;
            foreach FieldName in FieldNames do begin
                Errors.Get(Index, ErrorToken);
                Assert.AreEqual('MissingParameter', ErrorToken.AsObject().GetText('code'), 'The entry code must stay.');
                Assert.AreEqual(FieldName, ErrorToken.AsObject().GetText('parameter'), 'The entry order must stay.');
                Assert.AreEqual(Library.MissingNextStep(FieldName, 10), ErrorToken.AsObject().GetText('nextStep'), 'The entry must name its correction.');
                Index += 1;
            end;
            Assert.AreEqual(Library.MissingNextStep('journalTemplate', 10) + ' ' + Library.MissingNextStep('journalBatch', 10), Response.GetText('nextStep'), 'The top level must name both corrections.');
            Assert.IsTrue(Before = Library.BusinessSnapshot(), 'The refused request must not change business data.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>#305 AC1/AC3: PreviewPost, TransferToJournal and Post return only fields and codes their help lists, each code once.</summary>
    [Test]
    procedure Issue305_AC3_JournalTypes_AnswersAreInHelp()
    begin
        AssertJournalTypeInHelp305("Message Type ori"::"Projects.TimeSheet.PreviewPost");
        AssertJournalTypeInHelp305("Message Type ori"::"Projects.TimeSheet.TransferToJournal");
        AssertJournalTypeInHelp305("Message Type ori"::"Projects.TimeSheet.Post");
    end;

    local procedure AssertJournalTypeInHelp305(MessageType: Enum "Message Type ori")
    var
        Batch: Record "Job Journal Batch";
        Library: Codeunit "Projects Test Library ori";
        Request: JsonObject;
        BadRequest: JsonObject;
        LanguageId: Integer;
    begin
        Library.AssertErrorHelpOncePerCode(MessageType);
        foreach LanguageId in Library.SupportedLanguages() do begin
            // [WHEN] The first call has one new line, the second selects no days and answers with message.
            // The shared dispatch helper adds the count that Post needs.
            Fixture172(Request, true, 1);
            Library.AssertAnswerInHelp(MessageType, Library.DispatchInLanguage(LanguageId, MessageType, Request.Clone().AsObject()), '');
            Request.Add('startingDate', '2099-01-01');
            Library.AssertAnswerInHelp(MessageType, Library.DispatchInLanguage(LanguageId, MessageType, Request.Clone().AsObject()), '');
        end;
        Fixture172(Request, true, 1);
        // Preview takes no count; Transfer and Post refuse a wrong one with its own code (#299).
        Assert.AreEqual(MessageType <> MessageType::"Projects.TimeSheet.PreviewPost", Library.HelpListsCode(MessageType, 'ConfirmationMismatch'), Format(MessageType) + ' ConfirmationMismatch');
        if MessageType <> MessageType::"Projects.TimeSheet.PreviewPost" then begin
            BadRequest := Request.Clone().AsObject();
            BadRequest.Add('expectedCount', 7);
            Library.AssertCallInHelp(MessageType, BadRequest, 'ConfirmationMismatch');
        end;
        BadRequest := Request.Clone().AsObject();
        BadRequest.Add('unexpectedKey', 1);
        Library.AssertCallInHelp(MessageType, BadRequest, 'UnknownParameter');
        BadRequest := Request.Clone().AsObject();
        BadRequest.Remove('journalBatch');
        Library.AssertCallInHelp(MessageType, BadRequest, 'MissingParameter');
        BadRequest := Request.Clone().AsObject();
        BadRequest.Add('startingDate', 'not a date');
        Library.AssertCallInHelp(MessageType, BadRequest, 'InvalidParameterFormat');
        BadRequest := Request.Clone().AsObject();
        BadRequest.Replace('timeSheetNo', 'X-NOT-FOUND');
        Library.AssertCallInHelp(MessageType, BadRequest, 'RecordNotFound');
        BadRequest := Request.Clone().AsObject();
        BadRequest.Add('documentNoMethod', 'ByDate');
        Batch.Get(Request.GetText('journalTemplate'), Request.GetText('journalBatch'));
        Batch."No. Series" := '';
        Batch.Modify(false);
        Library.AssertCallInHelp(MessageType, BadRequest, 'PreconditionFailed');
    end;

    /// <summary>#305 AC2: only the Post help says that lines waiting in a numbered batch refuse the call (#298), with its other causes.</summary>
    [Test]
    procedure Issue305_AC2_PostWaitingLines_IsInHelp()
    var
        Library: Codeunit "Projects Test Library ori";
        Request: JsonObject;
        Waiting: JsonObject;
        PostHelp: Text;
        TransferHelp: Text;
        OriginalDate: Date;
    begin
        // [GIVEN] A numbered batch where day 1 waits and day 2 is approved.
        OriginalDate := WorkDate();
        WorkDate(CalcDate('<-CW>', OriginalDate));
        Fixture172(Request, true, 2);
        Waiting := Request.Clone().AsObject();
        Waiting.Add('endingDate', Format(WorkDate(), 0, 9));
        Assert.AreEqual('Success', Call172(Waiting, false).GetText('status'), 'Day 1 waits in the batch.');
        // [WHEN] Preview and Post are sent for the same batch. [THEN] Preview answers and Post is refused with a listed code.
        Library.AssertCallInHelp("Message Type ori"::"Projects.TimeSheet.PreviewPost", Request, '');
        Library.AssertCallInHelp("Message Type ori"::"Projects.TimeSheet.Post", Request, 'PreconditionFailed');
        // [THEN] The Post entry names every cause; the transfer entry does not name the waiting lines.
        PostHelp := ErrorEntryText305("Message Type ori"::"Projects.TimeSheet.Post", 'PreconditionFailed');
        TransferHelp := ErrorEntryText305("Message Type ori"::"Projects.TimeSheet.TransferToJournal", 'PreconditionFailed');
        Assert.IsTrue(PostHelp.Contains('lines waiting to be posted'), 'Waiting lines: ' + PostHelp);
        Assert.IsTrue(PostHelp.Contains('ByDate or Single'), 'Number series: ' + PostHelp);
        Assert.IsTrue(PostHelp.Contains('turned off'), 'Domain: ' + PostHelp);
        Assert.IsFalse(TransferHelp.Contains('waiting'), 'Transfer accepts waiting lines: ' + TransferHelp);
        Assert.IsFalse(ErrorEntryText305("Message Type ori"::"Projects.TimeSheet.Post", 'BusinessCentralError').Contains('waiting'), 'Post never reaches a waiting line with a wrong number.');
        WorkDate(OriginalDate);
    end;

    local procedure ErrorEntryText305(MessageType: Enum "Message Type ori"; ErrorCode: Text): Text
    var
        Library: Codeunit "Projects Test Library ori";
        Entry: JsonToken;
    begin
        foreach Entry in Library.ErrorHelp(1033, MessageType) do
            if Entry.AsObject().GetText('code') = ErrorCode then
                exit(Format(Entry));
    end;

    /// <summary>#305 AC2/AC3: the Post help example works with confirmation turned on when only the identifiers and the count are replaced.</summary>
    [Test]
    procedure Issue305_AC2_PostHelpExample_WorksWithConfirmationOn()
    var
        Library: Codeunit "Projects Test Library ori";
        Contract: Interface "Msg Contract ori";
        Fixture: JsonObject;
        ExampleRequest: JsonObject;
        WithoutCount: JsonObject;
        Response: JsonObject;
        Examples: JsonArray;
        LanguageId: Integer;
        SavedConfirmation: Boolean;
        KeyName: Text;
    begin
        // [GIVEN] Confirmation for irreversible messages is turned on.
        SavedConfirmation := SetConfirmation305(true);
        Contract := "Message Type ori"::"Projects.TimeSheet.Post";
        foreach LanguageId in Library.SupportedLanguages() do begin
            Fixture172(Fixture, true, 1);
            Clear(Examples);
            Contract.GetExamples(Examples);
            Assert.IsTrue(Examples.GetObject(0).GetText('title').Contains('Projects.TimeSheet.PreviewPost'), 'The example says how to read the count first.');
            ExampleRequest := ExampleData305(Examples.GetObject(0));
            // [GIVEN] The example with only its identifiers replaced, and the count read with PreviewPost.
            foreach KeyName in Fixture.Keys() do
                Assert.IsTrue(ExampleRequest.Replace(KeyName, Fixture.GetText(KeyName)), 'The example sends ' + KeyName);
            Response := Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.TimeSheet.PreviewPost", Fixture);
            Assert.IsTrue(ExampleRequest.Replace('expectedCount', Response.GetInteger('expectedCount')), 'The example sends expectedCount');
            // [WHEN] The count is left out or wrong. [THEN] The call is refused with a listed code.
            WithoutCount := ExampleRequest.Clone().AsObject();
            WithoutCount.Remove('expectedCount');
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.TimeSheet.Post", DispatchRaw305(LanguageId, WithoutCount), 'ConfirmationRequired');
            WithoutCount.Add('expectedCount', 7);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.TimeSheet.Post", DispatchRaw305(LanguageId, WithoutCount), 'ConfirmationMismatch');
            // [WHEN] The example runs. [THEN] It posts the counted line.
            Response := DispatchRaw305(LanguageId, ExampleRequest);
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.TimeSheet.Post", Response, '');
            Assert.AreEqual(1, Response.GetInteger('postedLines'), 'The example posts the counted line.');
        end;
        SetConfirmation305(SavedConfirmation);
    end;

    /// <summary>Sets Require Confirmation for Irreversible Messages and returns the previous value. The field is internal to Foundation, so it is set by number.</summary>
    local procedure SetConfirmation305(Value: Boolean) Previous: Boolean
    var
        SetupRef: RecordRef;
        ConfirmationField: FieldRef;
    begin
        SetupRef.Open(Database::"Setup ori");
        SetupRef.FindFirst();
        ConfirmationField := SetupRef.Field(36);
        Previous := ConfirmationField.Value();
        ConfirmationField.Value(Value);
        SetupRef.Modify(false);
    end;

    local procedure ExampleData305(Example: JsonObject): JsonObject
    var
        Request: JsonObject;
        RequestToken: JsonToken;
    begin
        Example.Get('request', RequestToken);
        if RequestToken.IsObject() then
            Request := RequestToken.AsObject()
        else
            Request.ReadFrom(RequestToken.AsValue().AsText());
        exit(Request.GetObject('data'));
    end;

    /// <summary>Sends Post as written; the shared dispatch helper adds the count when it is missing.</summary>
    local procedure DispatchRaw305(LanguageId: Integer; Request: JsonObject) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        PreviousLanguage: Integer;
        RequestText: Text;
        ResponseText: Text;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.TimeSheet.Post", "Message Version ori"::"1.0", '', 'XPROJECTS305', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseContent, ContentType, ResponseTime);
        GlobalLanguage(PreviousLanguage);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    /// <summary>#305 AC2/AC3: Reopen and Archive list only codes they can answer, each once, and every returned field.</summary>
    [Test]
    procedure Issue305_AC3_ReopenAndArchive_AnswersAreInHelp()
    var
        Library: Codeunit "Projects Test Library ori";
        MessageTypes: List of [Enum "Message Type ori"];
        MessageType: Enum "Message Type ori";
        Request: JsonObject;
        RemovedCodes: List of [Text];
        RemovedCode: Text;
    begin
        RemovePendingFixtureLeftovers();
        MessageTypes.Add("Message Type ori"::"Projects.TimeSheet.Reopen");
        MessageTypes.Add("Message Type ori"::"Projects.TimeSheet.Archive");
        RemovedCodes.Add('MissingParameter');
        RemovedCodes.Add('RecordNotFound');
        RemovedCodes.Add('ConflictingIdentifiers');
        foreach MessageType in MessageTypes do begin
            Library.AssertErrorHelpOncePerCode(MessageType);
            foreach RemovedCode in RemovedCodes do
                Assert.IsFalse(Library.HelpListsCode(MessageType, RemovedCode), Format(MessageType) + ' cannot answer ' + RemovedCode);
        end;
        Assert.IsFalse(Library.HelpListsCode("Message Type ori"::"Projects.TimeSheet.Archive", 'InvalidParameterFormat'), 'Archive has no parameters');
        // [WHEN] Each type refuses an unknown key and Reopen a wrong date. [THEN] The help lists the codes.
        Request.Add('unexpectedKey', 1);
        foreach MessageType in MessageTypes do
            Library.AssertCallInHelp(MessageType, Request, 'UnknownParameter');
        Clear(Request);
        Request.Add('endingDateTo', 'not a date');
        Library.AssertCallInHelp("Message Type ori"::"Projects.TimeSheet.Reopen", Request, 'InvalidParameterFormat');
        // [WHEN] The cutoff precedes every sheet. [THEN] The success fields are listed.
        Request.Replace('endingDateTo', '1900-01-07');
        Library.AssertCallInHelp("Message Type ori"::"Projects.TimeSheet.Reopen", Request, '');
        Clear(Request);
        Library.AssertCallInHelp("Message Type ori"::"Projects.TimeSheet.Archive", Request, '');
    end;
}
