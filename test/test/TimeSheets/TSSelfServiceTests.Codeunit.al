namespace Origo.Bifrost.Projects.Test;

using Microsoft.Foundation.NoSeries;
using Microsoft.Foundation.UOM;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.Resources.Setup;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Security.AccessControl;
using System.Security.User;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// projects#38 PR (a): own-only and approver-only time-sheet message types.
/// The session user is the caller. Other employees and approvers are simulated by the user IDs
/// stored on the sheets (XEMPA38, XEMPB38, XAPPR38), which is exactly what the checks compare.
/// </summary>
codeunit 97160 "TS Self Service Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Library: Codeunit "Projects Test Library ori";
        Assert: Codeunit "Library Assert";
        OtherEmployeeTok: Label 'XEMPA38', Locked = true;
        SecondEmployeeTok: Label 'XEMPB38', Locked = true;
        OtherApproverTok: Label 'XAPPR38', Locked = true;
        CommittedSheetNos: List of [Code[20]];
        CommittedResourceNos: List of [Code[20]];
        IsolatedResourceNos: List of [Code[20]];
        CommittedTemplateNames: List of [Code[10]];
        CommittedSeriesCodes: List of [Code[20]];
        UserSetupInserted: Boolean;

    [Test]
    procedure AC01_RoleSets_GrantOnlyTheirOwnTypes()
    begin
        // [SCENARIO] #38 condition 3 (Architect 18.11.2026): Self, Approver and Post are separable role sets.
        // The implementation codeunits are internal to the app, so they are named by object ID.
        // [THEN] Self executes the four My* types and none of the Approval or Post types.
        AssertGrant('PROJ TS SELF ori', 70013584, true); // TS My Sheet Get Impl ori
        AssertGrant('PROJ TS SELF ori', 70013591, true); // TS My Sheet Create Impl ori
        AssertGrant('PROJ TS SELF ori', 70013589, true); // TS My Line Set Impl ori
        AssertGrant('PROJ TS SELF ori', 70013585, true); // TS My Sheet Submit Impl ori
        AssertGrant('PROJ TS SELF ori', 70013586, false); // TS Approval Get Impl ori
        AssertGrant('PROJ TS SELF ori', 70013587, false); // TS Approval Approve Impl ori
        AssertGrant('PROJ TS SELF ori', 70013588, false); // TS Approval Reject Impl ori
        AssertGrant('PROJ TS SELF ori', 70013572, false); // TS Sheet Post Impl ori
        // [THEN] Approver executes the three Approval types and none of the My* or Post types.
        AssertGrant('PROJ TS APPROVER ori', 70013586, true); // TS Approval Get Impl ori
        AssertGrant('PROJ TS APPROVER ori', 70013587, true); // TS Approval Approve Impl ori
        AssertGrant('PROJ TS APPROVER ori', 70013588, true); // TS Approval Reject Impl ori
        AssertGrant('PROJ TS APPROVER ori', 70013584, false); // TS My Sheet Get Impl ori
        AssertGrant('PROJ TS APPROVER ori', 70013589, false); // TS My Line Set Impl ori
        AssertGrant('PROJ TS APPROVER ori', 70013572, false); // TS Sheet Post Impl ori
        AssertGrant('PROJ TS APPROVER ori', 70013570, false); // TS Sheet Archive Impl ori
    end;

    [Test]
    procedure AC01_PostRoleSet_IsSeparateFromSelfAndApprover()
    begin
        // [SCENARIO] Edge case: the posting role cannot use the employee or approver types.
        AssertGrant('PROJ TS POST ori', 70013572, true); // TS Sheet Post Impl ori
        AssertGrant('PROJ TS POST ori', 70013570, true); // TS Sheet Archive Impl ori
        AssertGrant('PROJ TS POST ori', 70013584, false); // TS My Sheet Get Impl ori
        AssertGrant('PROJ TS POST ori', 70013585, false); // TS My Sheet Submit Impl ori
        AssertGrant('PROJ TS POST ori', 70013586, false); // TS Approval Get Impl ori
        AssertGrant('PROJ TS POST ori', 70013587, false); // TS Approval Approve Impl ori
        // [THEN] Ruling C: the sets are direct-tabledata bundles, and only the posting set carries journal and ledger data.
        AssertBundleShape('PROJ TS SELF ori', false);
        AssertBundleShape('PROJ TS APPROVER ori', false);
        AssertBundleShape('PROJ TS POST ori', true);
    end;

    /// <summary>Ruling C: Self + Read runs the own-sheet types and is refused on another user's sheet, on approval and on posting.</summary>
    [Test]
    procedure AC05_SelfRole_OwnTypesRun_ForeignApprovePostRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        PostRequest: JsonObject;
        OwnNo: Code[20];
        ForeignNo: Code[20];
        QueueNo: Code[20];
        IsEnabled: Boolean;
    begin
        // [GIVEN] An own sheet with an open line, a foreign sheet, a submitted sheet the caller does not approve and a journal
        IsolateOwnResources();
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        CreateLine(OwnNo, 10000, 'Open');
        ForeignNo := CreateSheet(CreateResource(OtherEmployeeTok, OtherApproverTok), UniqueWeek(), OtherEmployeeTok, OtherApproverTok);
        CreateLine(ForeignNo, 10000, 'Open');
        QueueNo := CreateSheet(CreateResource(SecondEmployeeTok, OtherApproverTok), UniqueWeek(), SecondEmployeeTok, OtherApproverTok);
        CreateLine(QueueNo, 10000, 'Submitted');
        CreateJournal(PostRequest);
        Header.Get(OwnNo);
        // [WHEN/THEN] Own Get, Line.Set and Submit run under PROJ TS SELF ori + BIFROST Read ori
        Request.Add('timeSheetNo', OwnNo);
        RunAsRole('PROJ TS SELF ori', TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Get", Request, IsEnabled);
        Assert.IsTrue(IsEnabled, 'Own Get must be discoverable for Self + Read.');
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Own Get as Self + Read: ' + FullResponse(TempArgument));
        Request.Add('lines', OneEntry(NewEntry('Resource', 'Role check', Header."Starting Date", 2, Header."Starting Date" + 1, 1)));
        RunAsRole('PROJ TS SELF ori', TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request, IsEnabled);
        Assert.IsTrue(IsEnabled, 'Own Line.Set must be discoverable for Self + Read.');
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Own Line.Set as Self + Read: ' + FullResponse(TempArgument));
        Clear(Request);
        Request.Add('timeSheetNo', OwnNo);
        RunAsRole('PROJ TS SELF ori', TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Submit", Request, IsEnabled);
        Assert.IsTrue(IsEnabled, 'Own Submit must be discoverable for Self + Read.');
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Own Submit as Self + Read: ' + FullResponse(TempArgument));
        Line.Get(OwnNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'The own line is submitted.');
        // [WHEN/THEN] Another user's sheet is refused
        Clear(Request);
        Request.Add('timeSheetNo', ForeignNo);
        AssertRoleRefused('PROJ TS SELF ori', TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Submit", Request, 'Self + Read submit of a foreign sheet');
        Line.Get(ForeignNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'The foreign line stays open.');
        // [WHEN/THEN] Approval of a sheet the caller does not approve is refused
        Clear(Request);
        Request.Add('timeSheetNo', QueueNo);
        AssertRoleRefused('PROJ TS SELF ori', TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Approve", Request, 'Self + Read approve');
        Line.Get(QueueNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'The line stays submitted.');
        // [WHEN/THEN] Posting is refused: the set carries no journal or ledger data
        AssertRoleRefused('PROJ TS SELF ori', TempArgument, "Message Type ori"::"Projects.TimeSheet.Post", PostRequest, 'Self + Read post');
        CleanupCommittedFixtures(); // #216: Submit ran through the dispatcher, which commits
    end;

    /// <summary>Ruling C: Self + Read (+ read-only D365 READ for the native report's master-data and caption reads) discovers Projects.MyTimeSheet.Create, creates the own sheet and a retry is a typed no-op.</summary>
    [Test]
    procedure AC05_SelfRole_MyCreate_Discoverable_Creates_ThenNoOp()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        StartDate: Date;
        ResourceNo: Code[20];
        IsEnabled: Boolean;
    begin
        // [GIVEN] The caller owns one time sheet resource and has no sheet for the week
        IsolateOwnResources();
        ResourceNo := CreateResource(UserId(), OtherApproverTok);
        StartDate := FirstWeekdayWeek();
        Request.Add('startingDate', Format(StartDate, 0, 9));
        // [WHEN] Create runs under PROJ TS SELF ori + BIFROST Read ori (+ D365 READ, read-only)
        RunAsRoles('PROJ TS SELF ori', 'D365 READ', TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request, IsEnabled);
        // [THEN] It is discoverable and creates exactly one own sheet
        Assert.IsTrue(IsEnabled, 'Create must be discoverable for Self + Read.');
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Own Create as Self + Read: ' + FullResponse(TempArgument));
        Assert.AreEqual('true', ReadText(TempArgument.GetResponseJson(), 'created'), 'A new sheet is created.');
        Header.SetRange("Resource No.", ResourceNo);
        Header.SetRange("Starting Date", StartDate);
        Assert.AreEqual(1, Header.Count(), 'Exactly one sheet is created.');
        Header.FindFirst();
        Assert.AreEqual(CopyStr(UpperCase(UserId()), 1, 50), Header."Owner User ID", 'The caller owns the new sheet.');
        // [WHEN] The same call is retried under the same role [THEN] it is a typed no-op
        RunAsRoles('PROJ TS SELF ori', 'D365 READ', TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request, IsEnabled);
        Assert.IsTrue(IsEnabled, 'Create stays discoverable for Self + Read.');
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Retry as Self + Read: ' + FullResponse(TempArgument));
        Assert.AreEqual('false', ReadText(TempArgument.GetResponseJson(), 'created'), 'A retry creates nothing.');
        Assert.AreEqual(1, Header.Count(), 'Still exactly one sheet.');
    end;

    /// <summary>Ruling C: Approver + Read approves as the sheet's approver and is refused when it is not the approver and on posting.</summary>
    [Test]
    procedure AC05_ApproverRole_ApprovesAsApprover_ForeignAndPostRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        PostRequest: JsonObject;
        QueueNo: Code[20];
        ForeignNo: Code[20];
        IsEnabled: Boolean;
    begin
        // [GIVEN] A submitted sheet the caller approves, and one another approver owns
        QueueNo := CreateSheet(CreateResource(OtherEmployeeTok, UserId()), UniqueWeek(), OtherEmployeeTok, UserId());
        CreateLine(QueueNo, 10000, 'Submitted');
        ForeignNo := CreateSheet(CreateResource(SecondEmployeeTok, OtherApproverTok), UniqueWeek(), SecondEmployeeTok, OtherApproverTok);
        CreateLine(ForeignNo, 10000, 'Submitted');
        CreateJournal(PostRequest);
        // [WHEN/THEN] The queue and the approval run under PROJ TS APPROVER ori + BIFROST Read ori
        RunAsRole('PROJ TS APPROVER ori', TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Get", Request, IsEnabled);
        Assert.IsTrue(IsEnabled, 'Approval Get must be discoverable for Approver + Read.');
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Approval Get as Approver + Read: ' + FullResponse(TempArgument));
        Request.Add('timeSheetNo', QueueNo);
        RunAsRole('PROJ TS APPROVER ori', TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Approve", Request, IsEnabled);
        Assert.IsTrue(IsEnabled, 'Approve must be discoverable for Approver + Read.');
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Approve as Approver + Read: ' + FullResponse(TempArgument));
        Line.Get(QueueNo, 10000);
        Assert.AreEqual(Line.Status::Approved, Line.Status, 'The queue line is approved.');
        // [WHEN/THEN] A sheet with another approver is refused by identity
        Clear(Request);
        Request.Add('timeSheetNo', ForeignNo);
        AssertRoleRefused('PROJ TS APPROVER ori', TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Approve", Request, 'Approver + Read approve of another approver''s sheet');
        Assert.AreEqual('PermissionDenied', ReadText(TempArgument.GetResponseJson(), 'code'), 'Identity refusal code: ' + FullResponse(TempArgument));
        Line.Get(ForeignNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'The foreign line stays submitted.');
        // [WHEN/THEN] Posting is refused: the set carries no journal or ledger data
        AssertRoleRefused('PROJ TS APPROVER ori', TempArgument, "Message Type ori"::"Projects.TimeSheet.Post", PostRequest, 'Approver + Read post');
    end;

    /// <summary>Ruling C: Post + Read (+ read-only D365 READ for the engine's master data) posts an approved project line and is refused on approval when it is not the approver.</summary>
    [Test]
    procedure AC05_PostRole_Posts_ApproveRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Job: Record Job;
        JobTask: Record "Job Task";
        LedgerEntry: Record "Job Ledger Entry";
        Detail: Record "Time Sheet Detail";
        Line: Record "Time Sheet Line";
        LibraryJob: Codeunit "Library - Job";
        Request: JsonObject;
        PostRequest: JsonObject;
        SheetNo: Code[20];
        QueueNo: Code[20];
        IsEnabled: Boolean;
    begin
        // [GIVEN] An approved project line with hours, a journal with a number series, and a submitted sheet of another approver
        LibraryJob.CreateJob(Job);
        Job.Validate(Status, Job.Status::Open);
        Job.Modify(true);
        LibraryJob.CreateJobTask(Job, JobTask);
        SheetNo := CreateSheet(CreateResource(OtherEmployeeTok, OtherApproverTok), WorkDate(), OtherEmployeeTok, OtherApproverTok);
        CreateLine(SheetNo, 10000, 'Approved');
        Line.Get(SheetNo, 10000);
        Line.Type := Line.Type::Job;
        Line."Job No." := Job."No.";
        Line."Job Task No." := JobTask."Job Task No.";
        // This role test posts a billable line; the existing Post path requires chargeable hours.
        Line.Chargeable := true;
        Line.Modify(false);
        Detail.Get(SheetNo, 10000, WorkDate());
        Detail.CopyFromTimeSheetLine(Line);
        Detail.Validate(Quantity, 2);
        Detail.Modify(true);
        CreateJournal(PostRequest);
        QueueNo := CreateSheet(CreateResource(SecondEmployeeTok, OtherApproverTok), UniqueWeek(), SecondEmployeeTok, OtherApproverTok);
        CreateLine(QueueNo, 10000, 'Submitted');
        // [WHEN/THEN] Post runs under PROJ TS POST ori + BIFROST Read ori and posts through the BC engine
        // The BC posting engine reads master data (customer, posting groups, prices); D365 READ adds read only, so every write right still comes from PROJ TS POST ori.
        RunAsRoles('PROJ TS POST ori', 'D365 READ', TempArgument, "Message Type ori"::"Projects.TimeSheet.Post", PostRequest, IsEnabled);
        Assert.IsTrue(IsEnabled, 'Post must be discoverable for Post + Read.');
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Post as Post + Read: ' + GetLastErrorText() + ' ' + FullResponse(TempArgument));
        LedgerEntry.SetRange("Job No.", Job."No.");
        Assert.IsTrue(LedgerEntry.FindFirst(), 'A project ledger entry is posted.');
        Assert.AreEqual(2, LedgerEntry.Quantity, 'Posted quantity matches the approved hours.');
        // [WHEN/THEN] Approval of a sheet the caller does not approve is refused
        Request.Add('timeSheetNo', QueueNo);
        AssertRoleRefused('PROJ TS POST ori', TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Approve", Request, 'Post + Read approve');
        Line.Get(QueueNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'The line stays submitted.');
    end;

    /// <summary>Runs one message type with only RoleId, BIFROST Read ori and All Objects (no tabledata) assigned. Not a TryFunction: the self-service writers commit.</summary>
    local procedure RunAsRole(RoleId: Code[20]; var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; Request: JsonObject; var IsEnabled: Boolean)
    begin
        RunAsRoles(RoleId, '', TempArgument, MessageType, Request, IsEnabled);
    end;

    /// <summary>As RunAsRole, plus one read-only business role (ReadRoleId, blank for none).</summary>
    local procedure RunAsRoles(RoleId: Code[20]; ReadRoleId: Code[20]; var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; Request: JsonObject; var IsEnabled: Boolean)
    var
        PermissionsMock: Codeunit "Permissions Mock";
        MsgInterface: Interface "Msg Interface ori";
    begin
        PermissionsMock.Start();
        PermissionsMock.ClearAssignments();
        PermissionsMock.Assign(RoleId);
        PermissionsMock.Assign('BIFROST Read ori');
        PermissionsMock.Assign('All Objects'); // object execution only, no tabledata: separation is data rights + identity
        if ReadRoleId <> '' then
            PermissionsMock.Assign(ReadRoleId);
        MsgInterface := MessageType;
        IsEnabled := MsgInterface.IsEnabled();
        Execute(TempArgument, MessageType, Request);
        PermissionsMock.Stop();
    end;

    /// <summary>Runs a call that must be refused; returns false on a raw runtime error.</summary>
    local procedure TryRunAsRole(RoleId: Code[20]; var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; Request: JsonObject; var IsEnabled: Boolean) Executed: Boolean
    var
        PermissionsMock: Codeunit "Permissions Mock";
        MsgInterface: Interface "Msg Interface ori";
    begin
        PermissionsMock.Start();
        PermissionsMock.ClearAssignments();
        PermissionsMock.Assign(RoleId);
        PermissionsMock.Assign('BIFROST Read ori');
        PermissionsMock.Assign('All Objects'); // object execution only, no tabledata: separation is data rights + identity
        MsgInterface := MessageType;
        IsEnabled := MsgInterface.IsEnabled();
        case true of
            MessageType = "Message Type ori"::"Projects.TimeSheet.Post":
                begin
                    // The request must live on an inserted temporary record: OnRun reads it back with GetRequestJson.
                    Clear(TempArgument);
                    TempArgument.DeleteAll();
                    TempArgument.ID := CreateGuid();
                    TempArgument.Type := MessageType;
                    TempArgument.Version := "Message Version ori"::"1.0";
                    TempArgument.Insert();
                    TempArgument.SetRequestJson(Request);
                    Executed := Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
                end;
            MessageType in ["Message Type ori"::"Projects.MyTimeSheet.Submit", "Message Type ori"::"Projects.TimeSheetApproval.Approve"]:
                begin
                    // #216 and issue 218: the dispatcher commits, which a TryFunction forbids; it turns raw errors into an Error response itself.
                    Execute(TempArgument, MessageType, Request);
                    Executed := true;
                end;
            else
                Executed := TryExecute(TempArgument, MessageType, Request);
        end;
        PermissionsMock.Stop();
    end;

    /// <summary>A refusal is either no discovery, or a typed refusal with no raw error; never a success.</summary>
    local procedure AssertRoleRefused(RoleId: Code[20]; var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; Request: JsonObject; What: Text)
    var
        IsEnabled: Boolean;
        Executed: Boolean;
    begin
        Executed := TryRunAsRole(RoleId, TempArgument, MessageType, Request, IsEnabled);
        if Executed then
            Assert.AreNotEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), What + ' must be refused: ' + FullResponse(TempArgument))
        else
            Assert.IsFalse(IsEnabled, What + ' raised a raw error while discoverable: ' + GetLastErrorText());
    end;

    [TryFunction]
    local procedure TryExecute(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; Request: JsonObject)
    begin
        Execute(TempArgument, MessageType, Request);
    end;

    local procedure CreateJournal(var Request: JsonObject)
    var
        Batch: Record "Job Journal Batch";
        JournalTemplate: Record "Job Journal Template";
        Series: Record "No. Series";
        SeriesLine: Record "No. Series Line";
    begin
        JournalTemplate.Init();
        JournalTemplate.Name := CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(JournalTemplate.Name));
        JournalTemplate.Insert(true);
        CommittedTemplateNames.Add(JournalTemplate.Name);
        Series.Init();
        Series.Code := CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Series.Code));
        Series."Default Nos." := true;
        Series.Insert(true);
        CommittedSeriesCodes.Add(Series.Code);
        SeriesLine.Init();
        SeriesLine."Series Code" := Series.Code;
        SeriesLine."Line No." := 10000;
        SeriesLine."Starting No." := 'X38P000001';
        SeriesLine."Ending No." := 'X38P999999';
        SeriesLine."Increment-by No." := 1;
        SeriesLine.Insert(true);
        Batch.Init();
        Batch."Journal Template Name" := JournalTemplate.Name;
        Batch.Name := 'X38ROLE';
        Batch."No. Series" := Series.Code;
        Batch.Insert(true);
        Request.Add('journalTemplate', JournalTemplate.Name);
        Request.Add('journalBatch', Batch.Name);
    end;

    [Test]
    procedure AC01_AllSevenTypes_HaveContracts_1033_1039()
    begin
        // [SCENARIO] Each new type publishes a contract with parameters in both languages.
        AssertContract("Message Type ori"::"Projects.MyTimeSheet.Get");
        AssertContract("Message Type ori"::"Projects.MyTimeSheet.Submit");
        AssertContract("Message Type ori"::"Projects.TimeSheetApproval.Get");
        AssertContract("Message Type ori"::"Projects.TimeSheetApproval.Approve");
        AssertContract("Message Type ori"::"Projects.TimeSheetApproval.Reject");
        AssertContract("Message Type ori"::"Projects.MyTimeSheetLine.Set");
        AssertContract("Message Type ori"::"Projects.MyTimeSheet.Create");
    end;

    [Test]
    procedure AC02_MyGet_ListsOnlyOwnSheets()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        ResponseText: Text;
        StartDate: Date;
        OwnNo: Code[20];
        ForeignNo: Code[20];
    begin
        // [GIVEN] One own sheet and one sheet of another employee in the same week
        StartDate := UniqueWeek();
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), StartDate, UserId(), OtherApproverTok);
        CreateLine(OwnNo, 10000, 'Open');
        ForeignNo := CreateSheet(CreateResource(OtherEmployeeTok, UserId()), StartDate, OtherEmployeeTok, UserId());
        CreateLine(ForeignNo, 10000, 'Open');
        // [WHEN] The caller reads own sheets for that week
        Request.Add('from', Format(StartDate, 0, 9));
        Request.Add('to', Format(StartDate + 6, 0, 9));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Get", Request);
        // [THEN] Only the own sheet is returned
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'MyTimeSheet.Get should succeed.');
        ResponseText := ReadText(TempArgument.GetResponseJson(), 'timeSheets');
        Assert.IsTrue(ResponseText.Contains(OwnNo), 'The own sheet must be listed.');
        Assert.IsFalse(ResponseText.Contains(ForeignNo), 'Another employee''s sheet must not be listed.');
    end;

    [Test]
    procedure AC02_MyGet_ForeignSheet_Refused_NoData_1033()
    begin
        MyGetForeignSheetRefused(1033);
    end;

    [Test]
    procedure AC02_MyGet_ForeignSheet_Refused_NoData_1039()
    begin
        MyGetForeignSheetRefused(1039);
    end;

    [Test]
    procedure AC02_MyGet_StatusFilter_ReturnsMatchingLinesOnly()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        ResponseText: Text;
        OwnNo: Code[20];
    begin
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        CreateLine(OwnNo, 10000, 'Open');
        CreateLine(OwnNo, 20000, 'Rejected');
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('status', 'Rejected');
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Get", Request);
        ResponseText := ReadText(TempArgument.GetResponseJson(), 'timeSheets');
        Assert.IsTrue(ResponseText.Contains('"lineNo":20000'), 'The rejected line must be returned.');
        Assert.IsFalse(ResponseText.Contains('"lineNo":10000'), 'The open line must be filtered out.');
    end;

    [Test]
    procedure AC02_MyGet_InvalidInput_Refused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        CreateResource(UserId(), OtherApproverTok);
        Request.Add('userId', 'SOMEONE');
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Get", Request);
        AssertCode(TempArgument, 'UnknownParameter', 'userId');

        Clear(Request);
        Request.Add('from', '2026-11-16');
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Get", Request);
        AssertCode(TempArgument, 'MissingParameter', 'from,to');

        Clear(Request);
        Request.Add('take', 0);
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Get", Request);
        AssertCode(TempArgument, 'InvalidParameterFormat', 'take');

        Clear(Request);
        Request.Add('status', 'Posted');
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Get", Request);
        AssertCode(TempArgument, 'InvalidParameterFormat', 'status');
    end;

    [Test]
    procedure AC02_Unmapped_Caller_Refused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        // [GIVEN] The caller owns and approves no resource and no sheet
        RemoveCallerMapping();
        // [WHEN/THEN] Every self-service and approval read is refused with no data
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Get", Request);
        AssertCode(TempArgument, 'PermissionDenied', '');
        Assert.AreEqual('', ReadText(TempArgument.GetResponseJson(), 'timeSheets'), 'No data for an unmapped caller.');
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Get", Request);
        AssertCode(TempArgument, 'PermissionDenied', '');
        Assert.AreEqual('', ReadText(TempArgument.GetResponseJson(), 'timeSheets'), 'No queue for an unmapped caller.');
    end;

    [Test]
    procedure AC02_MySubmit_ForeignSheet_Refused_WritesNothing()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        ForeignNo: Code[20];
    begin
        CreateResource(UserId(), OtherApproverTok);
        ForeignNo := CreateSheet(CreateResource(OtherEmployeeTok, UserId()), UniqueWeek(), OtherEmployeeTok, UserId());
        CreateLine(ForeignNo, 10000, 'Open');
        Request.Add('timeSheetNo', ForeignNo);
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Submit", Request);
        AssertCode(TempArgument, 'PermissionDenied', 'timeSheetNo');
        Line.Get(ForeignNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'A refused submit must leave the line open.');
        CleanupCommittedFixtures();
    end;

    /// <summary>#216 AC2: an unlicensed direct call of the Submit Impl is refused with the licence error and submits nothing.</summary>
    [Test]
    procedure AC02_MySubmit_UnlicensedDirectCall_RefusedWritesNothing()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        OwnNo: Code[20];
        PreviousLanguage: Integer;
    begin
        // [GIVEN] A committed own sheet with an open line that the licensed path would submit
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        CreateLine(OwnNo, 10000, 'Open');
        Request.Add('timeSheetNo', OwnNo);
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the state check is real
        // [WHEN] The Impl is called directly on an argument that did not come through Message Task ori
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033); // Foundation owns the licence text; assert the exact English text in both suite languages
        asserterror ExecuteDirect(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Submit", Request);
        GlobalLanguage(PreviousLanguage);
        // [THEN] The licence error is raised, the line stays open and no response was produced
        Assert.ExpectedError('This operation requires a valid license.');
        ClearLastError();
        Line.Get(OwnNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'A refused direct call must leave the line open.');
        Assert.AreEqual('', ReadText(TempArgument.GetResponseJson(), 'status'), 'A refused direct call must send no response.');
        CleanupCommittedFixtures();
    end;

    [Test]
    procedure AC03_MySubmit_OwnSheet_Submits()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        OwnNo: Code[20];
    begin
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        CreateLine(OwnNo, 10000, 'Open');
        Request.Add('timeSheetNo', OwnNo);
        // #216 AC3: Execute routes Projects.MyTimeSheet.Submit through Dispatcher ori (the licensed caller).
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Submit", Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Own submit should succeed: ' + FullResponse(TempArgument));
        Line.Get(OwnNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'The own open line should be submitted.');
        CleanupCommittedFixtures();
    end;

    [Test]
    procedure AC02_ApprovalGet_ListsOnlyCallersQueue()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        ResponseText: Text;
        StartDate: Date;
        QueueNo: Code[20];
        OtherQueueNo: Code[20];
        OwnNo: Code[20];
    begin
        // [GIVEN] Two employees and one approver: a sheet in the caller's queue, a sheet for another approver, and the caller's own sheet (owner = approver)
        StartDate := UniqueWeek();
        QueueNo := CreateSheet(CreateResource(OtherEmployeeTok, UserId()), StartDate, OtherEmployeeTok, UserId());
        CreateLine(QueueNo, 10000, 'Submitted');
        CreateLine(QueueNo, 20000, 'Open');
        OtherQueueNo := CreateSheet(CreateResource(SecondEmployeeTok, OtherApproverTok), StartDate, SecondEmployeeTok, OtherApproverTok);
        CreateLine(OtherQueueNo, 10000, 'Submitted');
        OwnNo := CreateSheet(CreateResource(UserId(), UserId()), StartDate, UserId(), UserId());
        CreateLine(OwnNo, 10000, 'Submitted');
        Request.Add('from', Format(StartDate, 0, 9));
        Request.Add('to', Format(StartDate + 6, 0, 9));
        // [WHEN]
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Get", Request);
        // [THEN] Only the sheet waiting for the caller is listed, with its submitted line only
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Approval.Get should succeed.');
        ResponseText := ReadText(TempArgument.GetResponseJson(), 'timeSheets');
        Assert.IsTrue(ResponseText.Contains(QueueNo), 'The queued sheet must be listed.');
        Assert.IsFalse(ResponseText.Contains(OtherQueueNo), 'Another approver''s sheet must not be listed.');
        Assert.IsTrue(ResponseText.Contains(OwnNo), 'The caller''s own sheet is in the queue when the caller is also its approver (#181).');
        Assert.IsFalse(ResponseText.Contains('"lineNo":20000'), 'Open lines are not in the queue.');
    end;

    [Test]
    procedure AC02_ApprovalGet_ForeignSheet_Refused_1033()
    begin
        ApprovalGetForeignRefused(1033);
    end;

    [Test]
    procedure AC02_ApprovalGet_ForeignSheet_Refused_1039()
    begin
        ApprovalGetForeignRefused(1039);
    end;

    [Test]
    procedure Story181_Approve_OwnerIsApprover_Succeeds()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        OwnNo: Code[20];
    begin
        // [GIVEN] The caller is both owner and named approver (BC approver setup)
        OwnNo := CreateSheet(CreateResource(UserId(), UserId()), UniqueWeek(), UserId(), UserId());
        CreateLine(OwnNo, 10000, 'Submitted');
        Request.Add('timeSheetNo', OwnNo);
        // [WHEN/THEN] Approval follows BC: it succeeds
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Approve", Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Owner = approver approves: ' + FullResponse(TempArgument));
        Line.Get(OwnNo, 10000);
        Assert.AreEqual(Line.Status::Approved, Line.Status, 'The line is approved.');
    end;

    [Test]
    procedure Story181_Reject_OwnerIsApprover_Succeeds()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        OwnNo: Code[20];
    begin
        OwnNo := CreateSheet(CreateResource(UserId(), UserId()), UniqueWeek(), UserId(), UserId());
        CreateLine(OwnNo, 10000, 'Submitted');
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('comment', 'Please split the job.');
        ExecuteLicensed(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Reject", Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Owner = approver rejects: ' + FullResponse(TempArgument));
        Line.Get(OwnNo, 10000);
        Assert.AreEqual(Line.Status::Rejected, Line.Status, 'The line is rejected.');
        CleanupCommittedFixtures();
    end;

    [Test]
    procedure Story181_ApprovalGet_OwnerIsApprover_SheetInQueue()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        OwnNo: Code[20];
    begin
        OwnNo := CreateSheet(CreateResource(UserId(), UserId()), UniqueWeek(), UserId(), UserId());
        CreateLine(OwnNo, 10000, 'Submitted');
        Request.Add('timeSheetNo', OwnNo);
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Get", Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'The own sheet is in the approver queue: ' + FullResponse(TempArgument));
    end;

    [Test]
    procedure Story181_Reject_OtherApproversSheet_Refused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        CreateResource(OtherEmployeeTok, UserId());
        SheetNo := CreateSheet(CreateResource(SecondEmployeeTok, OtherApproverTok), UniqueWeek(), SecondEmployeeTok, OtherApproverTok);
        CreateLine(SheetNo, 10000, 'Submitted');
        Request.Add('timeSheetNo', SheetNo);
        ExecuteLicensed(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Reject", Request);
        AssertCode(TempArgument, 'PermissionDenied', 'timeSheetNo');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'A refused rejection must leave the line submitted.');
        CleanupCommittedFixtures();
    end;

    [Test]
    procedure Story274_ApproveHelp_AllowsOwnerAsApprover_1033()
    begin
        AssertDecisionHelp("Message Type ori"::"Projects.TimeSheetApproval.Approve", 1033);
    end;

    [Test]
    procedure Story274_ApproveHelp_AllowsOwnerAsApprover_1039()
    begin
        AssertDecisionHelp("Message Type ori"::"Projects.TimeSheetApproval.Approve", 1039);
    end;

    [Test]
    procedure Story274_RejectHelp_AllowsOwnerAsApprover_1033()
    begin
        AssertDecisionHelp("Message Type ori"::"Projects.TimeSheetApproval.Reject", 1033);
    end;

    [Test]
    procedure Story274_RejectHelp_AllowsOwnerAsApprover_1039()
    begin
        AssertDecisionHelp("Message Type ori"::"Projects.TimeSheetApproval.Reject", 1039);
    end;

    /// <summary>
    /// Checks the decision help in one language, in the contract itself and in the public Help.Implementation.Get response:
    /// the configured approver may also be the owner, another user's sheet stays refused, and no text excludes the owner (#274).
    /// </summary>
    local procedure AssertDecisionHelp(MessageType: Enum "Message Type ori"; LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Request: JsonObject;
        Types: JsonArray;
        Token: JsonToken;
        PreviousLanguage: Integer;
        HasContract: Boolean;
    begin
        // [GIVEN] The contract of the type, built in a session with the requested language (Foundation returns contracts in English)
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        HasContract := ContractMgt.GetContract(MessageType, Contract);
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(HasContract, 'The type must have a contract.');
        AssertDecisionTexts(Contract);

        // [WHEN] A caller reads the public help of the type
        Types.Add(MessageType.Names().Get(MessageType.Ordinals().IndexOf(MessageType.AsInteger())));
        Request.Add('messageTypes', Types);
        Request.Add('detail', 'full');
        Request.Add('lcid', LanguageId);
        PrepareArgument(TempArgument, "Message Type ori"::"Help.Implementation.Get", Request);
        Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);

        // [THEN] The public help carries the same rule; help chapters are English in both languages
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'The help call succeeds: ' + FullResponse(TempArgument));
        Assert.IsTrue(TempArgument.GetResponseJson().SelectToken('result[0]', Token), 'The help lists the type.');
        AssertDecisionTexts(Token.AsObject());
    end;

    local procedure AssertDecisionTexts(Help: JsonObject)
    var
        Errors: JsonToken;
        ErrorEntry: JsonToken;
        Token: JsonToken;
        ExclusionTexts: List of [Text];
        ExclusionText: Text;
        HelpText: Text;
        OtherApproverRefused: Boolean;
    begin
        Assert.IsTrue(Help.SelectToken('effect.preconditions[0]', Token), 'The help lists the approver precondition.');
        Assert.AreEqual(
            'The caller is Time Sheet Approver User ID of the sheet, who may also be its owner, and has the PROJ TS APPROVER ori permission set.',
            Token.AsValue().AsText(), 'The configured approver may also be the owner.');

        Assert.IsTrue(Help.Get('errors', Errors), 'The help lists errors.');
        Assert.IsTrue(Help.SelectToken('errors[0].when', Token), 'The first refusal has a condition.');
        Assert.AreEqual(
            'The caller cannot write the time sheet tables, is not an approver of any resource, or is not the Approver User ID of this sheet.',
            Token.AsValue().AsText(), 'The permission refusal does not name the owner.');
        Assert.IsTrue(Help.SelectToken('errors[0].fix', Token), 'The first refusal has a fix.');
        Assert.AreEqual(
            'Assign PROJ TS APPROVER ori with BIFROST Read ori and decide only on sheets from your queue.',
            Token.AsValue().AsText(), 'The fix does not exclude own sheets.');
        foreach ErrorEntry in Errors.AsArray() do
            if (ReadText(ErrorEntry.AsObject(), 'code') = 'PermissionDenied') and (ReadText(ErrorEntry.AsObject(), 'when') = 'The time sheet names another user as Approver User ID.') then
                OtherApproverRefused := true;
        Assert.IsTrue(OtherApproverRefused, 'A sheet with another approver is still refused.');

        HelpText := (ReadText(Help, 'errors') + ReadText(Help, 'effect')).ToLower();
        ExclusionTexts.AddRange('owns the sheet', 'do not own', 'does not own', 'á skýrsluna', 'á hana ekki', 'þú átt ekki');
        foreach ExclusionText in ExclusionTexts do
            Assert.IsFalse(HelpText.Contains(ExclusionText), 'The help must not exclude the owner: ' + ExclusionText);
    end;

    [Test]
    procedure AC02_Approve_OtherApproversSheet_Refused_1033()
    begin
        ApproveForeignRefused(1033);
    end;

    [Test]
    procedure AC02_Approve_OtherApproversSheet_Refused_1039()
    begin
        ApproveForeignRefused(1039);
    end;

    [Test]
    procedure AC04_Approve_PerLine_ThenWholeSheet()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        LineNos: JsonArray;
        QueueNo: Code[20];
    begin
        QueueNo := CreateSheet(CreateResource(OtherEmployeeTok, UserId()), UniqueWeek(), OtherEmployeeTok, UserId());
        CreateLine(QueueNo, 10000, 'Submitted');
        CreateLine(QueueNo, 20000, 'Submitted');
        // [WHEN] One line is approved
        LineNos.Add(10000);
        Request.Add('timeSheetNo', QueueNo);
        Request.Add('lineNos', LineNos);
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Approve", Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Per-line approval should succeed.');
        Line.Get(QueueNo, 10000);
        Assert.AreEqual(Line.Status::Approved, Line.Status, 'The selected line is approved.');
        Line.Get(QueueNo, 20000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'The other line stays submitted.');
        // [WHEN] The whole sheet is approved
        Clear(Request);
        Request.Add('timeSheetNo', QueueNo);
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Approve", Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Whole-sheet approval should succeed.');
        Line.Get(QueueNo, 20000);
        Assert.AreEqual(Line.Status::Approved, Line.Status, 'The remaining line is approved.');
    end;

    [Test]
    procedure AC04_Reject_ReasonReachesEmployeeGet()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        // [GIVEN] A sheet of another employee in the caller's queue
        SheetNo := CreateSheet(CreateResource(OtherEmployeeTok, UserId()), UniqueWeek(), OtherEmployeeTok, UserId());
        CreateLine(SheetNo, 10000, 'Submitted');
        // [WHEN] The approver rejects with a reason
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('comment', 'Split the task, please.');
        ExecuteLicensed(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Reject", Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Reject should succeed.');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Rejected, Line.Status, 'The line is rejected.');
        // [THEN] The employee's own read shows the reason. The session cannot change user, so the
        // sheet is handed to the caller as owner (and another approver) to read it through the owner path.
        Header.Get(SheetNo);
        Header."Owner User ID" := CopyStr(UserId(), 1, MaxStrLen(Header."Owner User ID"));
        Header."Approver User ID" := OtherApproverTok;
        Header.Modify(false);
        Clear(Request);
        Request.Add('timeSheetNo', SheetNo);
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Get", Request);
        Assert.IsTrue(ReadText(TempArgument.GetResponseJson(), 'timeSheets').Contains('Split the task, please.'), 'The rejection reason must reach the employee''s Get.');
        Assert.IsTrue(ReadText(TempArgument.GetResponseJson(), 'timeSheets').Contains('"status":"Rejected"'), 'The line status must be Rejected.');
        CleanupCommittedFixtures();
    end;

    [Test]
    procedure AC02_Reject_DirectImplCall_RefusedWithoutLicensedCaller()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        // [GIVEN] A submitted sheet in the caller's approval queue
        SheetNo := CreateSheet(CreateResource(OtherEmployeeTok, UserId()), UniqueWeek(), OtherEmployeeTok, UserId());
        CreateLine(SheetNo, 10000, 'Submitted');
        Request.Add('timeSheetNo', SheetNo);
        // [WHEN] The Impl is called directly, not through the dispatcher
        asserterror Execute(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Reject", Request);
        // [THEN] The licence guard refuses, and nothing was written
        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
        ClearLastError();
        // asserterror rolls the fixtures back, so nothing can have been written; the refused call also sent no response.
        Assert.IsFalse(Line.Get(SheetNo, 10000), 'A refused direct call must not leave a changed line.');
        Assert.AreEqual('', ReadText(TempArgument.GetResponseJson(), 'status'), 'A refused direct call must send no response.');
    end;

    [Test]
    procedure AC04_Reject_OpenLine_Refused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        LineNos: JsonArray;
        SheetNo: Code[20];
    begin
        SheetNo := CreateSheet(CreateResource(OtherEmployeeTok, UserId()), UniqueWeek(), OtherEmployeeTok, UserId());
        CreateLine(SheetNo, 10000, 'Open');
        LineNos.Add(10000);
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('lineNos', LineNos);
        ExecuteLicensed(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Reject", Request);
        AssertCode(TempArgument, 'InvalidLine', 'lineNos');
        CleanupCommittedFixtures();
    end;

    [Test]
    procedure AC03_LineSet_AddLineWithHours()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        OwnNo: Code[20];
    begin
        // [GIVEN] An own sheet without lines
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        Header.Get(OwnNo);
        // [WHEN] The owner adds a resource line with two days
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('lines', OneEntry(NewEntry('Resource', 'Workshop', Header."Starting Date", 4, Header."Starting Date" + 1, 3)));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request);
        // [THEN] The line and its hours exist and the answer reports them
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'LineSet should succeed: ' + FullResponse(TempArgument));
        Assert.IsTrue(ReadText(TempArgument.GetResponseJson(), 'lines').Contains('"created":true'), 'The new line is reported as created.');
        Line.SetRange("Time Sheet No.", OwnNo);
        Assert.AreEqual(1, Line.Count(), 'One line is added.');
        Line.FindFirst();
        Assert.AreEqual('Workshop', Line.Description, 'Description is stored.');
        Detail.SetRange("Time Sheet No.", OwnNo);
        Detail.SetRange("Time Sheet Line No.", Line."Line No.");
        Detail.CalcSums(Quantity);
        Assert.AreEqual(7, Detail.Quantity, 'Daily hours are stored.');
    end;

    [Test]
    procedure AC03_LineSet_EditOpenLine_ChangesHours()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Detail: Record "Time Sheet Detail";
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Entry: JsonObject;
        OwnNo: Code[20];
    begin
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        CreateLine(OwnNo, 10000, 'Open');
        Header.Get(OwnNo);
        Entry := NewEntry('', '', Header."Starting Date", 5, 0D, 0);
        Entry.Add('lineNo', 10000);
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('lines', OneEntry(Entry));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Editing an open line should succeed: ' + FullResponse(TempArgument));
        Detail.Get(OwnNo, 10000, Header."Starting Date");
        Assert.AreEqual(5, Detail.Quantity, 'The day is changed from 8 to 5 hours.');
    end;

    [Test]
    procedure AC03_LineSet_SubmittedLine_Refused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Detail: Record "Time Sheet Detail";
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Entry: JsonObject;
        OwnNo: Code[20];
    begin
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        CreateLine(OwnNo, 10000, 'Submitted');
        Header.Get(OwnNo);
        Entry := NewEntry('', '', Header."Starting Date", 1, 0D, 0);
        Entry.Add('lineNo', 10000);
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('lines', OneEntry(Entry));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request);
        AssertCode(TempArgument, 'PreconditionFailed', 'lines.lineNo');
        Detail.Get(OwnNo, 10000, Header."Starting Date");
        Assert.AreEqual(8, Detail.Quantity, 'A submitted line keeps its hours.');
    end;

    [Test]
    procedure AC03_LineSet_RejectedLine_EditReopens()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Entry: JsonObject;
        OwnNo: Code[20];
    begin
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        CreateLine(OwnNo, 10000, 'Rejected');
        Header.Get(OwnNo);
        Entry := NewEntry('', '', Header."Starting Date", 6, 0D, 0);
        Entry.Add('lineNo', 10000);
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('lines', OneEntry(Entry));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Editing a rejected line should succeed: ' + FullResponse(TempArgument));
        Line.Get(OwnNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'An edited rejected line is open again for a new submit.');
    end;

    [Test]
    procedure AC02_LineSet_ForeignSheet_Refused_1033()
    begin
        LineSetForeignRefused(1033);
    end;

    [Test]
    procedure AC02_LineSet_ForeignSheet_Refused_1039()
    begin
        LineSetForeignRefused(1039);
    end;

    [Test]
    procedure AC03_LineSet_InvalidInput_Refused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Entry: JsonObject;
        OwnNo: Code[20];
    begin
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        Header.Get(OwnNo);
        // Unknown key on an entry
        Entry := NewEntry('Resource', 'X', Header."Starting Date", 1, 0D, 0);
        Entry.Add('status', 'Approved');
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('lines', OneEntry(Entry));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request);
        AssertCode(TempArgument, 'UnknownParameter', 'lines.status');
        // Day outside the sheet period
        Clear(Request);
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('lines', OneEntry(NewEntry('Resource', 'X', Header."Ending Date" + 1, 1, 0D, 0)));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request);
        AssertCode(TempArgument, 'InvalidParameter', 'lines.days');
        // New line without a type
        Clear(Request);
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('lines', OneEntry(NewEntry('', 'X', Header."Starting Date", 1, 0D, 0)));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request);
        AssertCode(TempArgument, 'MissingParameter', 'lines.type');
        // New Job line without a project
        Clear(Request);
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('lines', OneEntry(NewEntry('Job', 'X', Header."Starting Date", 1, 0D, 0)));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request);
        AssertCode(TempArgument, 'MissingParameter', 'lines.projectNo');
    end;

    [Test]
    procedure AC03_LineSet_NativeError_RollsBackWholeCall()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Entries: JsonArray;
        BadEntry: JsonObject;
        OwnNo: Code[20];
    begin
        // [GIVEN] One valid entry and one entry on a project that does not exist
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        Header.Get(OwnNo);
        Entries.Add(NewEntry('Resource', 'Valid', Header."Starting Date", 2, 0D, 0));
        BadEntry := NewEntry('Job', 'Bad', Header."Starting Date", 2, 0D, 0);
        BadEntry.Add('projectNo', 'XNOPROJ38');
        BadEntry.Add('taskNo', 'XNOTASK38');
        Entries.Add(BadEntry);
        Request.Add('timeSheetNo', OwnNo);
        Request.Add('lines', Entries);
        // [WHEN]
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request);
        // [THEN] The call is refused and the valid entry is rolled back too
        AssertCode(TempArgument, 'BusinessCentralError', 'lines');
        Line.SetRange("Time Sheet No.", OwnNo);
        Assert.IsTrue(Line.IsEmpty(), 'No line may remain after a failed call.');
    end;

    local procedure LineSetForeignRefused(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        ForeignNo: Code[20];
        PreviousLanguage: Integer;
    begin
        CreateResource(UserId(), OtherApproverTok);
        ForeignNo := CreateSheet(CreateResource(OtherEmployeeTok, UserId()), UniqueWeek(), OtherEmployeeTok, UserId());
        Header.Get(ForeignNo);
        Request.Add('timeSheetNo', ForeignNo);
        Request.Add('lines', OneEntry(NewEntry('Resource', 'Intrusion', Header."Starting Date", 8, 0D, 0)));
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheetLine.Set", Request);
        GlobalLanguage(PreviousLanguage);
        AssertCode(TempArgument, 'PermissionDenied', 'timeSheetNo');
        Assert.AreNotEqual('', ReadText(TempArgument.GetResponseJson(), 'nextStep'), 'The refusal names a next step.');
        Line.SetRange("Time Sheet No.", ForeignNo);
        Assert.IsTrue(Line.IsEmpty(), 'No line may be added to another employee''s sheet.');
    end;

    local procedure NewEntry(LineType: Text; Description: Text; Day1: Date; Hours1: Decimal; Day2: Date; Hours2: Decimal) Entry: JsonObject
    var
        Days: JsonArray;
        Day: JsonObject;
    begin
        if LineType <> '' then
            Entry.Add('type', LineType);
        if Description <> '' then
            Entry.Add('description', Description);
        Day.Add('date', Format(Day1, 0, 9));
        Day.Add('hours', Hours1);
        Days.Add(Day);
        if Day2 <> 0D then begin
            Clear(Day);
            Day.Add('date', Format(Day2, 0, 9));
            Day.Add('hours', Hours2);
            Days.Add(Day);
        end;
        Entry.Add('days', Days);
    end;

    local procedure OneEntry(Entry: JsonObject) Entries: JsonArray
    begin
        Entries.Add(Entry);
    end;

    [Test]
    procedure AC01_MyCreate_CreatesOwnSheet_ThenNoOp()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        StartDate: Date;
        ResourceNo: Code[20];
    begin
        // [GIVEN] The caller owns one time sheet resource; the caller is not a time sheet administrator
        IsolateOwnResources();
        ResourceNo := CreateResource(UserId(), OtherApproverTok);
        StartDate := FirstWeekdayWeek();
        // [WHEN] The caller creates the own sheet
        Request.Add('startingDate', Format(StartDate, 0, 9));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request);
        // [THEN] One native sheet exists for the own resource and the caller owns it
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Own create should succeed: ' + FullResponse(TempArgument));
        Assert.AreEqual('true', ReadText(TempArgument.GetResponseJson(), 'created'), 'A new sheet is created.');
        Header.SetRange("Resource No.", ResourceNo);
        Header.SetRange("Starting Date", StartDate);
        Assert.AreEqual(1, Header.Count(), 'Exactly one sheet is created.');
        Header.FindFirst();
        Assert.AreEqual(CopyStr(UpperCase(UserId()), 1, 50), Header."Owner User ID", 'The caller owns the new sheet.');
        // [WHEN] The same call is sent again [THEN] it is a typed no-op
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'A retry should succeed.');
        Assert.AreEqual('false', ReadText(TempArgument.GetResponseJson(), 'created'), 'A retry creates nothing.');
        Assert.AreEqual(1, Header.Count(), 'Still exactly one sheet.');
    end;

    [Test]
    procedure AC02_MyCreate_ForeignResource_Refused_1033_1039()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        ForeignResourceNo: Code[20];
        StartDate: Date;
        PreviousLanguage: Integer;
    begin
        CreateResource(UserId(), OtherApproverTok);
        ForeignResourceNo := CreateResource(OtherEmployeeTok, UserId());
        StartDate := FirstWeekdayWeek();
        Request.Add('startingDate', Format(StartDate, 0, 9));
        Request.Add('resourceNo', ForeignResourceNo);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request);
        GlobalLanguage(PreviousLanguage);
        AssertCode(TempArgument, 'PermissionDenied', 'resourceNo');
        GlobalLanguage(1039);
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request);
        GlobalLanguage(PreviousLanguage);
        AssertCode(TempArgument, 'PermissionDenied', 'resourceNo');
        Header.SetRange("Resource No.", ForeignResourceNo);
        Assert.IsTrue(Header.IsEmpty(), 'No sheet may be created for another employee''s resource.');
    end;

    [Test]
    procedure AC02_MyCreate_ReassignedForeignSheet_Refused_NoData_1033_1039()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        ResourceNo: Code[20];
        ForeignNo: Code[20];
        StartDate: Date;
        PreviousLanguage: Integer;
    begin
        // [SCENARIO] Worker review AMEND at 2480654: a resource reassigned to the caller must not
        // expose the previous owner's existing sheet through the no-op path of Create.
        IsolateOwnResources();
        ResourceNo := CreateResource(UserId(), OtherApproverTok);
        StartDate := FirstWeekdayWeek();
        ForeignNo := CreateSheet(ResourceNo, StartDate, OtherEmployeeTok, OtherApproverTok);
        Request.Add('startingDate', Format(StartDate, 0, 9));
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request);
        GlobalLanguage(PreviousLanguage);
        AssertCode(TempArgument, 'PermissionDenied', 'resourceNo');
        Assert.IsFalse(FullResponse(TempArgument).Contains(ForeignNo), 'The refusal must not carry the foreign sheet (1033).');
        GlobalLanguage(1039);
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request);
        GlobalLanguage(PreviousLanguage);
        AssertCode(TempArgument, 'PermissionDenied', 'resourceNo');
        Assert.IsFalse(FullResponse(TempArgument).Contains(ForeignNo), 'The refusal must not carry the foreign sheet (1039).');
        // [THEN] Nothing was created and the foreign sheet is unchanged.
        Header.SetRange("Resource No.", ResourceNo);
        Assert.AreEqual(1, Header.Count(), 'Create must not add a second sheet.');
        Header.Get(ForeignNo);
        Assert.AreEqual(CopyStr(UpperCase(OtherEmployeeTok), 1, 50), Header."Owner User ID", 'The foreign owner is unchanged.');
    end;

    [Test]
    procedure AC02_SubmitWriter_OwnerChangedAfterPreflight_WritesNothing()
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Context: Codeunit "TS Native Context ori";
        SheetNo: Code[20];
        Succeeded: Boolean;
    begin
        // [SCENARIO] Worker review AMEND at 2480654: the writer re-checks the current owner inside the
        // submit transaction. The manager's preflight passed for the caller; then the owner changed.
        SheetNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        CreateLine(SheetNo, 10000, 'Open');
        Header.Get(SheetNo);
        Header."Owner User ID" := CopyStr(UpperCase(OtherEmployeeTok), 1, MaxStrLen(Header."Owner User ID"));
        Header.Modify(false);
        Commit();
        // [WHEN] The writer runs the submit that was prepared for the caller
        Context.SetSubmit(SheetNo, '*');
        Succeeded := Codeunit.Run(Codeunit::"TS Native Runner ori");
        Context.Clear();
        // [THEN] It stops and the line stays open
        Assert.IsFalse(Succeeded, 'The writer must refuse a sheet the caller no longer owns.');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'The line must stay open.');
        // [WHEN] A blank owner [THEN] it is refused as well
        Header.Get(SheetNo);
        Header."Owner User ID" := '';
        Header.Modify(false);
        Commit();
        Context.SetSubmit(SheetNo, '*');
        Succeeded := Codeunit.Run(Codeunit::"TS Native Runner ori");
        Context.Clear();
        Assert.IsFalse(Succeeded, 'The writer must refuse a sheet with a blank owner.');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Open, Line.Status, 'The line must stay open after the blank-owner refusal.');
        CleanupSheet(SheetNo);
    end;

    [Test]
    procedure AC02_SubmitWriter_CurrentOwner_Submits()
    var
        Line: Record "Time Sheet Line";
        Context: Codeunit "TS Native Context ori";
        SheetNo: Code[20];
    begin
        // [SCENARIO] The new writer check does not stop the real owner.
        SheetNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), UniqueWeek(), UserId(), OtherApproverTok);
        CreateLine(SheetNo, 10000, 'Open');
        Commit();
        Context.SetSubmit(SheetNo, '*');
        Assert.IsTrue(Codeunit.Run(Codeunit::"TS Native Runner ori"), 'The owner submit must run: ' + GetLastErrorText());
        Context.Clear();
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'The line is submitted.');
    end;

    local procedure CleanupSheet(SheetNo: Code[20])
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
    begin
        // The writer test commits, so remove its fixture explicitly.
        Detail.SetRange("Time Sheet No.", SheetNo);
        Detail.DeleteAll(false);
        Line.SetRange("Time Sheet No.", SheetNo);
        Line.DeleteAll(false);
        if Header.Get(SheetNo) then
            Header.Delete(false);
        Commit();
    end;

    [Test]
    procedure AC01_MyCreate_InvalidInput_Refused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        IsolateOwnResources();
        CreateResource(UserId(), OtherApproverTok);
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request);
        AssertCode(TempArgument, 'MissingParameter', 'startingDate');
        Request.Add('startingDate', Format(FirstWeekdayWeek() + 1, 0, 9));
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request);
        AssertCode(TempArgument, 'InvalidParameter', 'startingDate');
        Clear(Request);
        Request.Add('startingDate', Format(FirstWeekdayWeek(), 0, 9));
        Request.Add('userId', 'SOMEONE');
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Request);
        AssertCode(TempArgument, 'UnknownParameter', 'userId');
    end;

    local procedure MyGetForeignSheetRefused(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        ForeignNo: Code[20];
        PreviousLanguage: Integer;
    begin
        CreateResource(UserId(), OtherApproverTok);
        ForeignNo := CreateSheet(CreateResource(OtherEmployeeTok, UserId()), UniqueWeek(), OtherEmployeeTok, UserId());
        CreateLine(ForeignNo, 10000, 'Open');
        Request.Add('timeSheetNo', ForeignNo);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Execute(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Get", Request);
        GlobalLanguage(PreviousLanguage);
        AssertCode(TempArgument, 'PermissionDenied', 'timeSheetNo');
        Assert.AreNotEqual('', ReadText(TempArgument.GetResponseJson(), 'nextStep'), 'The refusal names a next step.');
        Assert.AreEqual('', ReadText(TempArgument.GetResponseJson(), 'timeSheets'), 'A refused read returns no data.');
        Assert.IsFalse(FullResponse(TempArgument).Contains('"lineNo"'), 'No line data may leak.');
    end;

    local procedure ApprovalGetForeignRefused(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        SheetNo: Code[20];
        PreviousLanguage: Integer;
    begin
        CreateResource(OtherEmployeeTok, UserId());
        SheetNo := CreateSheet(CreateResource(SecondEmployeeTok, OtherApproverTok), UniqueWeek(), SecondEmployeeTok, OtherApproverTok);
        CreateLine(SheetNo, 10000, 'Submitted');
        Request.Add('timeSheetNo', SheetNo);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Get", Request);
        GlobalLanguage(PreviousLanguage);
        AssertCode(TempArgument, 'PermissionDenied', 'timeSheetNo');
        Assert.AreEqual('', ReadText(TempArgument.GetResponseJson(), 'timeSheets'), 'A refused read returns no data.');
        Assert.IsFalse(FullResponse(TempArgument).Contains(SecondEmployeeTok), 'No owner data may leak.');
    end;

    local procedure ApproveForeignRefused(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        SheetNo: Code[20];
        PreviousLanguage: Integer;
    begin
        CreateResource(OtherEmployeeTok, UserId());
        SheetNo := CreateSheet(CreateResource(SecondEmployeeTok, OtherApproverTok), UniqueWeek(), SecondEmployeeTok, OtherApproverTok);
        CreateLine(SheetNo, 10000, 'Submitted');
        Request.Add('timeSheetNo', SheetNo);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Execute(TempArgument, "Message Type ori"::"Projects.TimeSheetApproval.Approve", Request);
        GlobalLanguage(PreviousLanguage);
        AssertCode(TempArgument, 'PermissionDenied', 'timeSheetNo');
        Assert.AreEqual('', ReadText(TempArgument.GetResponseJson(), 'lines'), 'A refused approval returns no line data.');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'A refused approval must leave the line submitted.');
    end;

    local procedure AssertContract(MessageType: Enum "Message Type ori")
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Token: JsonToken;
        LanguageId: Integer;
        LanguageIds: List of [Integer];
        PreviousLanguage: Integer;
        HasContract: Boolean;
    begin
        PreviousLanguage := GlobalLanguage();
        LanguageIds.Add(1033);
        LanguageIds.Add(1039);
        foreach LanguageId in LanguageIds do begin
            Clear(Contract);
            GlobalLanguage(LanguageId);
            HasContract := ContractMgt.GetContract(MessageType, Contract);
            GlobalLanguage(PreviousLanguage);
            Assert.IsTrue(HasContract, 'The type must have a contract in ' + Format(LanguageId) + '.');
            Assert.IsTrue(Contract.Get('parameters', Token), 'The contract lists parameters.');
            Assert.IsTrue(Token.AsArray().Count() > 0, 'The parameter list is not empty.');
        end;
    end;

    local procedure ExecuteLicensed(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; RequestJson: JsonObject)
    begin
        // The dispatcher is the licensed caller (Message Task marks the argument). It commits its queue writes,
        // so the fixtures are committed first and removed by CleanupCommittedFixtures at the end of the test.
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := MessageType;
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(RequestJson);
        Commit();
        Assert.IsTrue(Library.Run(TempArgument), 'The dispatcher call should complete: ' + GetLastErrorText());
    end;

    // Issue 218: Approve needs a licensed caller, so it runs through Foundation dispatch (no forged licence state).
    /// <summary>Runs one type. Guarded types go to their internal TS Self Service Mgt entry point, the same native code as production, without fabricating licence state (#217, #221, ruling 7870022395); other types keep the interface call.</summary>
    local procedure Execute(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; RequestJson: JsonObject)
    begin
        if MessageType in ["Message Type ori"::"Projects.MyTimeSheet.Get", "Message Type ori"::"Projects.MyTimeSheet.Submit"] then begin
            // #215, #216: the licensed flag is set only on the dispatcher route (Message Task ori), so these types run through it (main's route, ruling 7895811095: no Commit).
            PrepareArgument(TempArgument, MessageType, RequestJson);
            Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
            exit;
        end;
        ExecuteDirect(TempArgument, MessageType, RequestJson);
    end;

    local procedure PrepareArgument(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; RequestJson: JsonObject)
    begin
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := MessageType;
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(RequestJson);
    end;

    /// <summary>Removes the fixtures a dispatched call committed and gives isolated resources back to the caller (#216).</summary>
    local procedure CleanupCommittedFixtures()
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Resource: Record Resource;
        UserSetup: Record "User Setup";
        Batch: Record "Job Journal Batch";
        JournalTemplate: Record "Job Journal Template";
        Series: Record "No. Series";
        SeriesLine: Record "No. Series Line";
        No: Code[20];
        TemplateName: Code[10];
    begin
        foreach No in CommittedSheetNos do begin
            Detail.SetRange("Time Sheet No.", No);
            Detail.DeleteAll();
            Line.SetRange("Time Sheet No.", No);
            Line.DeleteAll();
            if Header.Get(No) then
                Header.Delete();
        end;
        foreach No in IsolatedResourceNos do
            if Resource.Get(No) then begin
                Resource."Time Sheet Owner User ID" := CopyStr(UpperCase(UserId()), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
                Resource.Modify(false);
            end;
        foreach No in CommittedResourceNos do
            if Resource.Get(No) then
                Resource.Delete();
        foreach TemplateName in CommittedTemplateNames do begin
            Batch.SetRange("Journal Template Name", TemplateName);
            Batch.DeleteAll();
            if JournalTemplate.Get(TemplateName) then
                JournalTemplate.Delete();
        end;
        foreach No in CommittedSeriesCodes do begin
            SeriesLine.SetRange("Series Code", No);
            SeriesLine.DeleteAll();
            if Series.Get(No) then
                Series.Delete();
        end;
        if UserSetupInserted then
            if UserSetup.Get(UserId()) then
                UserSetup.Delete();
        Clear(CommittedSheetNos);
        Clear(CommittedResourceNos);
        Clear(IsolatedResourceNos);
        Clear(CommittedTemplateNames);
        Clear(CommittedSeriesCodes);
        UserSetupInserted := false;
        Commit();
    end;

    local procedure ExecuteDirect(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; RequestJson: JsonObject)
    var
        SelfMgt: Codeunit "TS Self Service Mgt ori";
        MsgInterface: Interface "Msg Interface ori";
    begin
        if MessageType = "Message Type ori"::"Projects.TimeSheetApproval.Approve" then begin
            DispatchApprove218(TempArgument, RequestJson);
            exit;
        end;
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := MessageType;
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(RequestJson);
        if MessageType = "Message Type ori"::"Projects.MyTimeSheetLine.Set" then begin
            // #220: this type needs a licensed caller, so it runs through Dispatcher ori (Projects Test Library ori).
            Commit();
            Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
            exit;
        end;
        case MessageType of
            "Message Type ori"::"Projects.MyTimeSheet.Get":
                SelfMgt.ExecuteMyGet(TempArgument);
            "Message Type ori"::"Projects.TimeSheetApproval.Get":
                SelfMgt.ExecuteApprovalGet(TempArgument);
            "Message Type ori"::"Projects.TimeSheet.Post":
                DispatchPost(TempArgument, RequestJson);
            "Message Type ori"::"Projects.MyTimeSheet.Create":
                SelfMgt.ExecuteMyCreate(TempArgument);
            "Message Type ori"::"Projects.MyTimeSheetLine.Set":
                SelfMgt.ExecuteMyLineSet(TempArgument);
            else begin
                MsgInterface := TempArgument.GetMessageTypeInterface();
                MsgInterface.ExecuteBifrostTask(TempArgument);
            end;
        end;
    end;

    // Issue 217 AC2: a direct Impl call without a licensed caller is refused before any work, and nothing is read out or changed.
    [Test]
    procedure Scenario_AC02_217_DirectApprovalGetImplCallIsRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Impl: Codeunit "TS Approval Get Impl ori";
        Request: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        HeaderCount: Integer;
        LineCount: Integer;
        PreviousLanguage: Integer;
    begin
        // Story #217 AC2 | Time: n/a | Risk: None
        ResourceNo := CreateResource(OtherEmployeeTok, UserId());
        SheetNo := CreateSheet(ResourceNo, UniqueWeek(), OtherEmployeeTok, UserId());
        CreateLine(SheetNo, 10000, 'Submitted');
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the state check is real
        HeaderCount := Header.Count();
        LineCount := Line.Count();
        Request.Add('timeSheetNo', SheetNo);
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.TimeSheetApproval.Get";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError('This operation requires a valid license.');
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call sends no response.');
        Assert.AreEqual(HeaderCount, Header.Count(), 'A refused direct call writes no time sheet header.');
        Assert.AreEqual(LineCount, Line.Count(), 'A refused direct call writes no time sheet line.');
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'The seeded line stays submitted.');
        CleanupSheet(SheetNo);
        CleanupResource(ResourceNo);
    end;

    // Issue 217 AC3: the licensed route through Dispatcher ori lists the sheet waiting for the caller.
    [Test]
    procedure Scenario_AC03_217_DispatcherApprovalGetSucceeds()
    var
        Header: Record "Time Sheet Header";
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        Request: JsonObject;
        Response: JsonObject;
        RequestText: Text;
        ResponseText: Text;
        ResponseContentType: Text[100];
        ResponseStream: InStream;
        ResponseTime: Duration;
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResourceNo: Code[20];
        SheetNo: Code[20];
    begin
        // Story #217 AC3 | Time: n/a | Risk: None
        ResourceNo := CreateResource(OtherEmployeeTok, UserId());
        SheetNo := CreateSheet(ResourceNo, UniqueWeek(), OtherEmployeeTok, UserId());
        CreateLine(SheetNo, 10000, 'Submitted');
        Header.Get(SheetNo);
        Assert.AreEqual(UpperCase(UserId()), Header."Approver User ID", 'The seeded sheet waits for the caller.');
        Commit();
        Request.Add('timeSheetNo', SheetNo);
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.TimeSheetApproval.Get", "Message Version ori"::"1.0", '', 'X217APPGET', 'application/json', RequestContent, EmptyTaskId, 1033, MessageId, ResponseBlob, ResponseContentType, ResponseTime, true);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        Response.ReadFrom(ResponseStream);
        Response.WriteTo(ResponseText);
        CleanupSheet(SheetNo);
        CleanupResource(ResourceNo);
        Assert.AreEqual('Success', ReadText(Response, 'status'), 'Dispatched Approval.Get succeeds: ' + ResponseText);
        Assert.IsTrue(ReadText(Response, 'timeSheets').Contains(SheetNo), 'The seeded sheet is listed: ' + ResponseText);
    end;

    /// <summary>Issue 221 AC2: a direct Impl call without a licensed caller is refused in 1033 and 1039 before any sheet is created, and no response is produced.</summary>
    [Test]
    procedure Scenario_AC02_221_DirectMyCreateImplCallIsRefused()
    begin
        // Story #221 AC2 | Time: far-future unique week | Risk: None
        DirectMyCreateRefused(1033);
        DirectMyCreateRefused(1039);
    end;

    local procedure DirectMyCreateRefused(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Impl: Codeunit "TS My Sheet Create Impl ori";
        Request: JsonObject;
        ResourceNo: Code[20];
        StartDate: Date;
        PreviousLanguage: Integer;
        LineCount: Integer;
        ExpectedError: Text;
    begin
        // [GIVEN] A resource the caller owns and a period with no sheet: the licensed route would create one.
        ResourceNo := CreateResource(UserId(), OtherApproverTok);
        StartDate := FirstWeekdayWeek();
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the state check is real
        Header.SetRange("Resource No.", ResourceNo);
        Detail.SetRange("Resource No.", ResourceNo);
        Assert.AreEqual(0, Header.Count() + Detail.Count(), 'The fixture resource starts without sheets.');
        LineCount := Line.Count(); // Time Sheet Line has no resource field: compare the whole table
        Request.Add('startingDate', Format(StartDate, 0, 9));
        Request.Add('resourceNo', ResourceNo);
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.MyTimeSheet.Create";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        // [WHEN] The Impl is called directly, not through Message Task ori / Dispatcher ori.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ExpectedError := Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.');
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        GlobalLanguage(PreviousLanguage);
        // [THEN] The licence error is raised; no sheet or detail exists for the resource, the line count is unchanged; no response.
        Assert.ExpectedError(ExpectedError);
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call produces no response.');
        Assert.AreEqual(0, Header.Count(), 'A refused direct call creates no time sheet header.');
        Assert.AreEqual(LineCount, Line.Count(), 'A refused direct call creates no time sheet line.');
        Assert.AreEqual(0, Detail.Count(), 'A refused direct call creates no time sheet detail.');
        CleanupResource(ResourceNo);
    end;

    /// <summary>Issue 221 AC3: Projects.MyTimeSheet.Create through Dispatcher ori (licensed route) creates the caller's own sheet.</summary>
    [Test]
    procedure Scenario_AC03_221_DispatcherMyCreateSucceeds()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        StartDate: Date;
        Status: Text;
        Created: Text;
        SheetCount: Integer;
    begin
        // Story #221 AC3 | Time: far-future unique week | Risk: None
        // [GIVEN] A resource the caller owns and a period with no sheet.
        ResourceNo := CreateResource(UserId(), OtherApproverTok);
        StartDate := FirstWeekdayWeek();
        Request.Add('startingDate', Format(StartDate, 0, 9));
        Request.Add('resourceNo', ResourceNo);
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.MyTimeSheet.Create";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        Commit();
        // [WHEN] The type runs through the test library, whose OnRun calls Dispatcher ori.EnqueueAndProcess.
        Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
        // [THEN] The call succeeds and exactly one own sheet exists for the resource and period.
        Status := ReadText(TempArgument.GetResponseJson(), 'status');
        Created := ReadText(TempArgument.GetResponseJson(), 'created');
        Header.SetRange("Resource No.", ResourceNo);
        Header.SetRange("Starting Date", StartDate);
        SheetCount := Header.Count();
        if Header.FindFirst() then
            SheetNo := Header."No.";
        if SheetNo <> '' then
            CleanupSheet(SheetNo);
        CleanupResource(ResourceNo);
        Assert.AreEqual('Success', Status, 'Dispatched MyTimeSheet.Create succeeds: ' + FullResponse(TempArgument));
        Assert.AreEqual('true', Created, 'The dispatched call creates the sheet.');
        Assert.AreEqual(1, SheetCount, 'Exactly one own sheet is created.');
    end;

    local procedure CleanupResource(ResourceNo: Code[20])
    var
        Resource: Record Resource;
    begin
        if Resource.Get(ResourceNo) then
            Resource.Delete(false);
        Commit();
    end;

    local procedure DispatchPost(var TempArgument: Record "Message Argument ori" temporary; Request: JsonObject)
    begin
        Library.DispatchPost(TempArgument, Request);
    end;

    /// <summary>Issue 218: runs Projects.TimeSheetApproval.Approve through Dispatcher ori and keeps the response on TempArgument.</summary>
    local procedure DispatchApprove218(var TempArgument: Record "Message Argument ori" temporary; RequestJson: JsonObject)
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
        Response: JsonObject;
    begin
        RequestJson.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Commit();
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.TimeSheetApproval.Approve", "Message Version ori"::"1.0", '', 'XTSAPPROVE218', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.TimeSheetApproval.Approve";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetResponseJson(Response);
    end;

    // Issue 218 AC2: a direct Impl call without a licensed caller is refused before any work.
    [Test]
    procedure Scenario_AC02_218_DirectImplCallIsRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Impl: Codeunit "TS Approval Approve Impl ori";
        Request: JsonObject;
        SheetNo: Code[20];
        PreviousLanguage: Integer;
    begin
        // Story #218 AC2 | Time: n/a | Risk: None
        SheetNo := CreateSheet(CreateResource(UserId(), UserId()), UniqueWeek(), UserId(), UserId());
        CreateLine(SheetNo, 10000, 'Submitted');
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the state check is real
        Request.Add('timeSheetNo', SheetNo);
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.TimeSheetApproval.Approve";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError('This operation requires a valid license.');
        GlobalLanguage(PreviousLanguage);
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Submitted, Line.Status, 'A refused direct call approves nothing.');
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call sends no response.');
    end;

    // Issue 218 AC3: the licensed route through Dispatcher ori succeeds.
    [Test]
    procedure Scenario_AC03_218_DispatcherApproveSucceeds()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        SheetNo: Code[20];
    begin
        // Story #218 AC3 | Time: n/a | Risk: None
        SheetNo := CreateSheet(CreateResource(UserId(), UserId()), UniqueWeek(), UserId(), UserId());
        CreateLine(SheetNo, 10000, 'Submitted');
        Request.Add('timeSheetNo', SheetNo);
        DispatchApprove218(TempArgument, Request);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Dispatched approval succeeds: ' + FullResponse(TempArgument));
        Line.Get(SheetNo, 10000);
        Assert.AreEqual(Line.Status::Approved, Line.Status, 'The line is approved.');
    end;

    local procedure AssertCode(var TempArgument: Record "Message Argument ori" temporary; ExpectedCode: Text; ExpectedParameter: Text)
    var
        Response: JsonObject;
    begin
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('Error', ReadText(Response, 'status'), 'The call should be refused: ' + FullResponse(TempArgument));
        Assert.AreEqual(ExpectedCode, ReadText(Response, 'code'), 'Refusal code.');
        Assert.AreEqual(ExpectedParameter, ReadText(Response, 'parameter'), 'Refusal parameter.');
    end;

    local procedure FullResponse(var TempArgument: Record "Message Argument ori" temporary) Result: Text
    begin
        TempArgument.GetResponseJson().WriteTo(Result);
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

    local procedure UniqueWeek(): Date
    begin
        // A far-future Monday-based week nobody else uses, so list assertions are not disturbed by demo data.
        exit(DMY2Date(5, 1, 2099) + 7 * Random(2000));
    end;

    local procedure FirstWeekdayWeek(): Date
    var
        ResourcesSetup: Record "Resources Setup";
        Day: Date;
    begin
        EnsureTimeSheetNos(ResourcesSetup);
        Day := UniqueWeek();
        while Date2DWY(Day, 1) <> ResourcesSetup."Time Sheet First Weekday" + 1 do
            Day += 1;
        exit(Day);
    end;

    local procedure EnsureTimeSheetNos(var ResourcesSetup: Record "Resources Setup")
    var
        LibraryUtility: Codeunit "Library - Utility";
    begin
        if not ResourcesSetup.Get() then begin
            ResourcesSetup.Init();
            ResourcesSetup.Insert();
        end;
        if ResourcesSetup."Time Sheet Nos." = '' then begin
            ResourcesSetup."Time Sheet Nos." := LibraryUtility.GetGlobalNoSeriesCode();
            ResourcesSetup.Modify();
        end;
    end;

    local procedure IsolateOwnResources()
    var
        Resource: Record Resource;
    begin
        // The caller may own demo or earlier fixture resources; keep exactly the one the test creates.
        Resource.SetRange("Time Sheet Owner User ID", CopyStr(UpperCase(UserId()), 1, 50));
        if Resource.FindSet() then
            repeat
                IsolatedResourceNos.Add(Resource."No."); // restored by CleanupCommittedFixtures when a dispatched call committed
            until Resource.Next() = 0;
        Resource.ModifyAll("Time Sheet Owner User ID", OtherEmployeeTok, false);
    end;

    local procedure RemoveCallerMapping()
    var
        Resource: Record Resource;
        Header: Record "Time Sheet Header";
        Caller: Code[50];
    begin
        Caller := CopyStr(UpperCase(UserId()), 1, MaxStrLen(Caller));
        Resource.SetRange("Time Sheet Owner User ID", Caller);
        Resource.ModifyAll("Time Sheet Owner User ID", '', false);
        Resource.Reset();
        Resource.SetRange("Time Sheet Approver User ID", Caller);
        Resource.ModifyAll("Time Sheet Approver User ID", '', false);
        Header.SetRange("Owner User ID", Caller);
        Header.ModifyAll("Owner User ID", OtherEmployeeTok, false);
        Header.Reset();
        Header.SetRange("Approver User ID", Caller);
        Header.ModifyAll("Approver User ID", OtherApproverTok, false);
    end;

    local procedure CreateResource(Owner: Text; Approver: Text): Code[20]
    var
        Resource: Record Resource;
        UnitOfMeasure: Record "Unit of Measure";
        LibraryResource: Codeunit "Library - Resource";
    begin
        EnsureUserSetup();
        LibraryResource.CreateResourceNew(Resource);
        Resource.Rename(CopyStr('X38' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Resource."No.")));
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
        Resource.Validate("Use Time Sheet", true);
        // Direct assignment: the simulated users do not exist as BC users.
        Resource."Time Sheet Owner User ID" := CopyStr(UpperCase(Owner), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
        Resource."Time Sheet Approver User ID" := CopyStr(UpperCase(Approver), 1, MaxStrLen(Resource."Time Sheet Approver User ID"));
        Resource.Modify(true);
        CommittedResourceNos.Add(Resource."No.");
        exit(Resource."No.");
    end;

    local procedure EnsureUserSetup()
    var
        UserSetup: Record "User Setup";
    begin
        // Native approval lets time-sheet administrators bypass the approver check; keep the caller a non-admin.
        if not UserSetup.Get(UserId()) then begin
            UserSetup.Init();
            UserSetup.Validate("User ID", CopyStr(UserId(), 1, MaxStrLen(UserSetup."User ID")));
            UserSetup.Insert(true);
            UserSetupInserted := true;
        end;
        UserSetup.Validate("Time Sheet Admin.", false);
        UserSetup.Modify(true);
    end;

    local procedure CreateSheet(ResourceNo: Code[20]; StartingDate: Date; Owner: Text; Approver: Text): Code[20]
    var
        Header: Record "Time Sheet Header";
    begin
        Header.Init();
        Header."No." := CopyStr('X38' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Header."No."));
        Header."Resource No." := ResourceNo;
        Header."Starting Date" := StartingDate;
        Header."Ending Date" := StartingDate + 6;
        Header."Owner User ID" := CopyStr(UpperCase(Owner), 1, MaxStrLen(Header."Owner User ID"));
        Header."Approver User ID" := CopyStr(UpperCase(Approver), 1, MaxStrLen(Header."Approver User ID"));
        Header.Insert(false);
        CommittedSheetNos.Add(Header."No.");
        exit(Header."No.");
    end;

    local procedure CreateLine(SheetNo: Code[20]; LineNo: Integer; StatusName: Text)
    var
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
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
            'Rejected':
                Line.Status := Line.Status::Rejected;
            else
                Line.Status := Line.Status::Open;
        end;
        Line."Approver ID" := Header."Approver User ID";
        Line.Insert(false);
        Detail.Init();
        Detail."Time Sheet No." := SheetNo;
        Detail."Time Sheet Line No." := LineNo;
        Detail.Date := Header."Starting Date";
        Detail.Quantity := 8;
        Detail.Status := Line.Status;
        Detail.Insert(false);
    end;

    local procedure AssertGrant(RoleId: Code[20]; CodeunitId: Integer; Expected: Boolean)
    var
        ExpandedPermission: Record "Expanded Permission";
        GrantMsg: Label '%1 execute grant on codeunit %2', Locked = true;
    begin
        ExpandedPermission.SetRange("Role ID", RoleId);
        ExpandedPermission.SetRange("Object Type", ExpandedPermission."Object Type"::Codeunit);
        ExpandedPermission.SetRange("Object ID", CodeunitId);
        ExpandedPermission.SetRange("Execute Permission", ExpandedPermission."Execute Permission"::Yes);
        Assert.AreEqual(Expected, not ExpandedPermission.IsEmpty(), StrSubstNo(GrantMsg, RoleId, CodeunitId));
    end;

    local procedure AssertBundleShape(RoleId: Code[20]; ExpectPosting: Boolean)
    var
        ExpandedPermission: Record "Expanded Permission";
    begin
        ExpandedPermission.SetRange("Role ID", RoleId);
        ExpandedPermission.SetRange("Object Type", ExpandedPermission."Object Type"::"Table Data");
        ExpandedPermission.SetRange("Object ID", Database::"Time Sheet Line");
        ExpandedPermission.SetRange("Read Permission", ExpandedPermission."Read Permission"::Yes);
        Assert.IsFalse(ExpandedPermission.IsEmpty(), RoleId + ' must grant the time-sheet tables directly (ruling C bundle)');
        ExpandedPermission.SetRange("Read Permission");
        ExpandedPermission.SetFilter("Object ID", '%1|%2', Database::"Job Journal Line", Database::"Job Ledger Entry");
        ExpandedPermission.SetRange("Insert Permission", ExpandedPermission."Insert Permission"::Yes);
        Assert.AreEqual(ExpectPosting, not ExpandedPermission.IsEmpty(), RoleId + ' journal and ledger insert rights');
    end;

    /// <summary>#176 AC1/AC3/AC4 and the stale rule for Projects.MyTimeSheet.Create, seeded through the User Setup editor.</summary>
    [Test]
    procedure Caller176_TimeSheetCreate_UserSetup()
    var
        Resource: Record Resource;
        TempArgument: Record "Message Argument ori" temporary;
        SelfMgt: Codeunit "TS Self Service Mgt ori";
        Data: JsonObject;
        Explicit: JsonObject;
        Response: JsonObject;
        First: Code[20];
        Second: Code[20];
        Stale: Code[20];
        Previous: Code[20];
        Ignored: Code[20];
        CreatedRow: Boolean;
        IgnoredRow: Boolean;
    begin
        Caller176IsolateCaller();
        First := CreateResource(UserId(), OtherApproverTok);
        Second := CreateResource(UserId(), OtherApproverTok);
        Caller176SetSetup(Second, Previous, CreatedRow);
        Data.Add('startingDate', Format(FirstWeekdayWeek(), 0, 9));
        // AC3: a setup resource owned by someone else is refused and nothing is written.
        Caller176SetOwner(Second, 'XOTHER176');
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Data);
        SelfMgt.ExecuteMyCreate(TempArgument);
        Response := TempArgument.GetResponseJson();
        Caller176AssertSetupRefusal(Response, Second);
        Assert.IsFalse(Response.Contains('timeSheet'), 'AC3: no time sheet');
        // AC4: an explicit resourceNo wins over the bad setup.
        Explicit.Add('startingDate', Data.GetText('startingDate'));
        Explicit.Add('resourceNo', First);
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Explicit);
        SelfMgt.ExecuteMyCreate(TempArgument);
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('Success', Response.GetText('status'), 'AC4: explicit resourceNo: ' + Format(Response));
        Assert.AreEqual(First, Response.GetObject('timeSheet').GetText('resourceNo'), 'AC4: the explicit resource');
        // Stale: the setup names a resource that no longer exists, so the single owned resource is used.
        Stale := CreateResource('XOTHER176', OtherApproverTok);
        Caller176SetSetup(Stale, Ignored, IgnoredRow);
        Resource.Get(Stale);
        Resource.Delete(false);
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Data);
        SelfMgt.ExecuteMyCreate(TempArgument);
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('Success', Response.GetText('status'), 'Stale setup counts as none: ' + Format(Response));
        Assert.AreEqual(First, Response.GetObject('timeSheet').GetText('resourceNo'), 'Stale setup: the single owned resource');
        // AC1: the setup resource wins among two owned resources.
        Caller176SetOwner(Second, Caller176Me());
        Caller176SetSetup(Second, Ignored, IgnoredRow);
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.MyTimeSheet.Create", Data);
        SelfMgt.ExecuteMyCreate(TempArgument);
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('Success', Response.GetText('status'), 'AC1: setup resource used: ' + Format(Response));
        Assert.AreEqual(Second, Response.GetObject('timeSheet').GetText('resourceNo'), 'AC1: the setup resource');
        Caller176RestoreSetup(Previous, CreatedRow);
    end;

    local procedure Caller176IsolateCaller()
    var
        Resource: Record Resource;
    begin
        // The test transaction restores pre-existing mappings after the test.
        Resource.SetRange("Time Sheet Owner User ID", CopyStr(UpperCase(UserId()), 1, 50));
        Resource.ModifyAll("Time Sheet Owner User ID", 'XOTHER176', false);
    end;

    /// <summary>#176: seeds the caller's own Bifröst user setup Resource No. through the public TestPage "User Setup Editor ori" (ruling 7838244553 point 1).</summary>
    local procedure Caller176SetSetup(ResourceNo: Code[20]; var Previous: Code[20]; var CreatedRow: Boolean)
    var
        BifrostUserSetup: Record "User Setup ori";
        CallerUserSetup: Codeunit "Caller User Setup ori";
        Editor: TestPage "User Setup Editor ori";
    begin
        Previous := CallerUserSetup.GetCallerResourceNo();
        CreatedRow := not BifrostUserSetup.Get(UserSecurityId());
        if CreatedRow then begin
            BifrostUserSetup.Init();
            BifrostUserSetup."User Security ID" := UserSecurityId();
            BifrostUserSetup.Insert(true);
        end;
        Editor.OpenEdit();
        Editor.GoToRecord(BifrostUserSetup);
        Editor."Resource No.".SetValue(ResourceNo);
        Editor.Close();
        Assert.AreEqual(ResourceNo, CallerUserSetup.GetCallerResourceNo(), 'The editor stores the setup Resource No.');
    end;

    /// <summary>#176: puts the caller's Bifröst user setup back as it was before the test.</summary>
    local procedure Caller176RestoreSetup(Previous: Code[20]; CreatedRow: Boolean)
    var
        BifrostUserSetup: Record "User Setup ori";
        Editor: TestPage "User Setup Editor ori";
    begin
        if not BifrostUserSetup.Get(UserSecurityId()) then
            exit;
        if CreatedRow then begin
            BifrostUserSetup.Delete(false);
            exit;
        end;
        Editor.OpenEdit();
        Editor.GoToRecord(BifrostUserSetup);
        Editor."Resource No.".SetValue(Previous);
        Editor.Close();
    end;

    local procedure Caller176SetOwner(ResourceNo: Text; Owner: Code[50])
    var
        Resource: Record Resource;
    begin
        Resource.Get(ResourceNo);
        Resource."Time Sheet Owner User ID" := Owner;
        Resource.Modify(false);
    end;

    local procedure Caller176Me(): Code[50]
    begin
        exit(CopyStr(UpperCase(UserId()), 1, 50));
    end;

    local procedure Caller176Argument(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; Data: JsonObject)
    begin
        TempArgument.Reset();
        TempArgument.DeleteAll(false);
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert(false);
        TempArgument.SetRequestJson(Data);
    end;

    local procedure Caller176AssertSetupRefusal(Response: JsonObject; SetupNo: Text)
    begin
        Assert.AreEqual('Error', Response.GetText('status'), 'AC3: refused');
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'AC3: PermissionDenied');
        Assert.AreEqual('resourceNo', Response.GetText('parameter'), 'AC3: the refusal names resourceNo');
        Assert.AreEqual(SetupNo, Response.GetText('received'), 'AC3: received is the setup Resource No.');
        Assert.IsTrue(Response.GetText('nextStep') <> '', 'AC3: actionable next step');
    end;
}
