namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Resources.Journal;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Microsoft.Utilities;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Diagnostics;
using System.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Permission tests for field visits (projects#83, AC06). Team Member on SaaS stays NOT_RUN.</summary>
codeunit 97187 "Proj. Visit Perm Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";
        VisitRefusedTxt: Label 'The visit request cannot be processed.', Locked = true;
        VisitRefusedIsTxt: Label 'Ekki er hægt að vinna úr beiðni um heimsókn.', Locked = true;
        VisitNextStepTxt: Label 'Assign BIFROST Read ori together with PROJ TS SELF ori and PROJ VISIT ori.', Locked = true;
        VisitNextStepIsTxt: Label 'Úthlutaðu BIFROST Read ori ásamt PROJ TS SELF ori og PROJ VISIT ori.', Locked = true;

    [Test]
    procedure ReadOnly_IsRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Mgt: Codeunit "Proj. Visit Mgt ori";
        Lower: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
    begin
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Assert.IsFalse(Mgt.CanRun(), 'Read alone cannot record a visit.');
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        Mgt.ExecuteStart(TempArgument);
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('PermissionDenied', TextOf(Response, 'code'), 'Missing PROJ VISIT ori is PermissionDenied.');
        Assert.IsTrue(TextOf(Response, 'nextStep').Contains('PROJ VISIT ori'), 'The next step names PROJ VISIT ori.');
    end;

    [Test]
    procedure TechGrants_CanStart()
    var
        Lower: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
    begin
        // A run with test isolation disabled can leave All Fields logging on the visit table.
        // Clear it before any write, so the change log does not cache that choice for this session.
        ClearVisitChangeLog();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo);
        Commit();
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Lower.AddPermissionSet('PROJ FIELD TECH ori');
        Assert.AreEqual('', MissingGrants(), MissingGrants());
        Response := Run("Message Type ori"::"Projects.Visit.Start", ProjectNo, TaskNo);
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
    end;

    [Test]
    procedure ProjVisit_HasNoJournalTableData()
    var
        Expanded: Record "Expanded Permission";
    begin
        Expanded.SetRange("Object Type", Expanded."Object Type"::"Table Data");
        Expanded.SetFilter("Object ID", '%1|%2|%3', Database::"Job Journal Line", Database::"Job Ledger Entry", Database::"Res. Journal Line");
        Expanded.SetRange("Insert Permission", Expanded."Insert Permission"::Yes);
        Expanded.SetRange("Role ID", 'PROJ VISIT ori');
        Assert.IsTrue(Expanded.IsEmpty(), 'PROJ VISIT ori grants no journal or ledger insert.');
        Expanded.SetRange("Role ID", 'PROJ FIELD TECH ori');
        Assert.IsTrue(Expanded.IsEmpty(), 'PROJ FIELD TECH ori grants no journal or ledger insert.');
    end;

    [Test]
    procedure Scenario_AC40_StartNoPermDenied()
    var
        Lower: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
    begin
        Response := StartWithoutPermissions(Lower);
        Assert.AreEqual('PermissionDenied', TextOf(Response, 'code'), Dump(Response));
        Assert.AreEqual('', TextOf(Response, 'parameter'), Dump(Response));
    end;

    [Test]
    procedure Scenario_AC41_StartNoPermNoRow()
    var
        Visit: Record "Proj. Field Visit ori";
        Lower: Codeunit "Library - Lower Permissions";
        Before: Integer;
    begin
        Before := Visit.Count();
        StartWithoutPermissions(Lower);
        Assert.AreEqual(Before, Visit.Count(), 'No visit row is written.');
    end;

    [Test]
    procedure Scenario_279_VisitStop_WithoutRight_Refused()
    var
        Fixture: Codeunit "Proj. Field Fixture ori";
        Manifest: JsonObject;
        Request: JsonObject;
    begin
        // #279: a running visit of the caller, stopped by a caller who holds BIFROST Full ori only.
        Request := StartedVisit(Fixture, Manifest);
        CheckMissingRight("Message Type ori"::"Projects.Visit.Stop", Request, VisitTexts(), SeededNumbers(Manifest));
        CleanupVisit(Fixture, Manifest);
    end;

    [Test]
    procedure Scenario_279_VisitComplete_WithoutRight_Refused()
    var
        Fixture: Codeunit "Proj. Field Fixture ori";
        Manifest: JsonObject;
        Request: JsonObject;
    begin
        // #279: a stopped visit of the caller, completed by a caller who holds BIFROST Full ori only.
        Request := StartedVisit(Fixture, Manifest);
        Library.AssertStatus(Library.SendPublic("Message Type ori"::"Projects.Visit.Stop", Request), 'Success');
        Request.Add('outcome', 'X279 rights check');
        CheckMissingRight("Message Type ori"::"Projects.Visit.Complete", Request, VisitTexts(), SeededNumbers(Manifest));
        CleanupVisit(Fixture, Manifest);
    end;

    local procedure StartedVisit(var Fixture: Codeunit "Proj. Field Fixture ori"; var Manifest: JsonObject) Request: JsonObject
    var
        StartRequest: JsonObject;
        Response: JsonObject;
    begin
        ClearVisitChangeLog();
        Library.EnableAllDomains();
        Manifest := Fixture.Seed(1);
        StartRequest.Add('projectNo', Manifest.GetText('projectNo'));
        StartRequest.Add('taskNo', Manifest.GetText('taskNo'));
        StartRequest.Add('kind', 'work');
        StartRequest.Add('resourceNo', Manifest.GetText('resourceNo'));
        Response := Library.SendPublic("Message Type ori"::"Projects.Visit.Start", StartRequest);
        Library.AssertStatus(Response, 'Success');
        Request.Add('visitId', Response.GetInteger('visitId'));
        Request.Add('resourceNo', Manifest.GetText('resourceNo'));
    end;

    local procedure CleanupVisit(var Fixture: Codeunit "Proj. Field Fixture ori"; Manifest: JsonObject)
    var
        Visit: Record "Proj. Field Visit ori";
    begin
        Visit.SetRange("Resource No.", Manifest.GetText('resourceNo'));
        Visit.DeleteAll(false);
        Fixture.Cleanup(Manifest);
    end;

    local procedure VisitTexts() Texts: List of [Text]
    begin
        Texts.Add(VisitRefusedTxt);
        Texts.Add(VisitRefusedIsTxt);
        Texts.Add(VisitNextStepTxt);
        Texts.Add(VisitNextStepIsTxt);
    end;

    local procedure SeededNumbers(Manifest: JsonObject) Numbers: List of [Text]
    begin
        Numbers.Add(Manifest.GetText('timeSheetNo'));
        Numbers.Add(Manifest.GetText('resourceNo'));
        Numbers.Add(Manifest.GetText('projectNo'));
    end;

    local procedure StartWithoutPermissions(var Lower: Codeunit "Library - Lower Permissions") Response: JsonObject
    var
        Request: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
    begin
        ClearVisitChangeLog();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo);
        Commit();
        Request.Add('projectNo', ProjectNo);
        Request.Add('taskNo', TaskNo);
        Request.Add('kind', 'work');
        Request.Add('resourceNo', ResourceNo);
        Lower.PushPermissionSetWithoutDefaults('ProjVisit86None ori');
        Lower.AddPermissionSet('BIFROST Read ori'); // Foundation dispatch reads the app list; no Projects visit grant
        Response := Dispatch197("Message Type ori"::"Projects.Visit.Start", Request);
        Lower.SetO365Full();
        Lower.AddPermissionSet('PROJ VISIT ori');
    end;

    local procedure ClearVisitChangeLog()
    var
        LogTable: Record "Change Log Setup (Table)";
        LogField: Record "Change Log Setup (Field)";
        ChangeLogMgt: Codeunit "Change Log Management";
    begin
        // AC08 can leave All Fields logging on this table. The change log keeps that choice
        // in a single-instance codeunit for the session, so a later restricted start still tries
        // to insert a change log entry. PROJ VISIT ori does not include that table.
        LogField.SetRange("Table No.", Database::"Proj. Field Visit ori");
        if not LogField.IsEmpty() then
            LogField.DeleteAll();
        if LogTable.Get(Database::"Proj. Field Visit ori") then
            LogTable.Delete();
        Clear(ChangeLogMgt);
    end;

    local procedure Prepare(var ResourceNo: Code[20]; var SheetNo: Code[20]; var ProjectNo: Code[20]; var TaskNo: Code[20])
    var
        Resource: Record Resource;
        Job: Record Job;
        JobTask: Record "Job Task";
        Planning: Record "Job Planning Line";
        Header: Record "Time Sheet Header";
        Setup: Record "Projects Setup ori";
        WorkType: Record "Work Type";
        LibraryJob: Codeunit "Library - Job";
        LibraryResource: Codeunit "Library - Resource";
        LibraryTimeSheet: Codeunit "Library - Time Sheet";
        Day: Date;
    begin
        Day := DT2Date(CurrentDateTime());
        Resource.SetRange("Time Sheet Owner User ID", CopyStr(UpperCase(UserId()), 1, 50));
        Resource.ModifyAll("Time Sheet Owner User ID", 'X83OTHER', false);
        LibraryResource.CreateResourceNew(Resource);
        Resource.Validate("Use Time Sheet", true);
        Resource."Time Sheet Owner User ID" := CopyStr(UpperCase(UserId()), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
        Resource."Time Sheet Approver User ID" := Resource."Time Sheet Owner User ID";
        Resource.Modify(true);
        ResourceNo := Resource."No.";
        WorkType.Init();
        WorkType.Code := CopyStr('P83' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(WorkType.Code));
        WorkType.Insert(true);
        Setup.InsertIfNotExists();
        Setup.Get();
        Setup."Travel Work Type Code" := WorkType.Code;
        Setup."Rounding Minutes" := 1;
        Setup."Client Time Tolerance Hours" := 24;
        Setup."Allow Unplanned Tasks" := false;
        Setup.Modify(true);
        LibraryJob.CreateJob(Job);
        LibraryJob.CreateJobTask(Job, JobTask);
        ProjectNo := Job."No.";
        TaskNo := JobTask."Job Task No.";
        LibraryTimeSheet.CreateJobPlanningLine(Planning, ProjectNo, TaskNo, ResourceNo, Day);
        Header.Init();
        Header."No." := CopyStr('P83' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Header."No."));
        Header."Resource No." := ResourceNo;
        Header."Starting Date" := Day;
        Header."Ending Date" := Day + 6;
        Header."Owner User ID" := CopyStr(UpperCase(UserId()), 1, MaxStrLen(Header."Owner User ID"));
        Header.Insert(false);
        SheetNo := Header."No.";
    end;

    local procedure Run(MessageType: Enum "Message Type ori"; ProjectNo: Code[20]; TaskNo: Code[20]) Response: JsonObject
    var
        Request: JsonObject;
    begin
        Request.Add('projectNo', ProjectNo);
        Request.Add('taskNo', TaskNo);
        Request.Add('kind', 'work');
        Response := Dispatch197(MessageType, Request);
    end;

    /// <summary>Issue #197: Visit.Start needs a licensed caller, so it runs through Foundation dispatch.</summary>
    local procedure Dispatch197(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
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
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', 'XVISIT197', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure MissingGrants() Reason: Text
    var
        Visit: Record "Proj. Field Visit ori";
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Usage: Record "TS Usage Line ori";
        Job: Record Job;
        JobTask: Record "Job Task";
        Planning: Record "Job Planning Line";
        WorkType: Record "Work Type";
        Resource: Record Resource;
        Setup: Record "Projects Setup ori";
    begin
        if not Visit.ReadPermission() then
            Reason += 'visitR ';
        if not Visit.WritePermission() then
            Reason += 'visitW ';
        if not Header.ReadPermission() then
            Reason += 'headerR ';
        if not Line.ReadPermission() then
            Reason += 'lineR ';
        if not Line.WritePermission() then
            Reason += 'lineW ';
        if not Detail.ReadPermission() then
            Reason += 'detailR ';
        if not Detail.WritePermission() then
            Reason += 'detailW ';
        if not Usage.ReadPermission() then
            Reason += 'usageR ';
        if not Usage.WritePermission() then
            Reason += 'usageW ';
        if not Job.ReadPermission() then
            Reason += 'jobR ';
        if not JobTask.ReadPermission() then
            Reason += 'taskR ';
        if not Planning.ReadPermission() then
            Reason += 'planR ';
        if not WorkType.ReadPermission() then
            Reason += 'workTypeR ';
        if not Resource.ReadPermission() then
            Reason += 'resourceR ';
        if not Setup.ReadPermission() then
            Reason += 'setupR ';
    end;

    local procedure Dump(Response: JsonObject) Result: Text
    begin
        Response.WriteTo(Result);
        Result := CopyStr(Result, 1, 240);
    end;

    local procedure TextOf(Response: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(Name, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsText());
    end;

    /// <summary>
    /// Sends the request in 1033 and 1039 as a caller who holds BIFROST Full ori only, then once with full rights,
    /// which must succeed, so that only the right was missing (#279).
    /// </summary>
    local procedure CheckMissingRight(MessageType: Enum "Message Type ori"; Request: JsonObject; Texts: List of [Text]; HiddenNumbers: List of [Text])
    var
        Lower: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
        Before: Text;
        Index: Integer;
    begin
        for Index := 1 to Library.RefusalLanguages().Count() do begin
            Before := Library.RightsSnapshot();
            Commit();
            Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
            Response := Library.SendPublicInLanguage(Library.RefusalLanguages().Get(Index), MessageType, Request);
            Lower.SetOutsideO365Scope();
            Library.AssertRightRefusal(Response, Index, Texts, HiddenNumbers, Before);
        end;
        Library.AssertStatus(Library.SendPublic(MessageType, Request), 'Success');
    end;
}
