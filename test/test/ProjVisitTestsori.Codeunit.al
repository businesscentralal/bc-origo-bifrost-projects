namespace Origo.Bifrost.Projects.Test;

using Microsoft.Foundation.Period;
using Microsoft.Foundation.UOM;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Microsoft.Utilities;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Diagnostics;
using System.TestLibraries.Utilities;

/// <summary>Behavior tests for Projects.Visit.Start, Stop and Complete (projects#83).</summary>
codeunit 97186 "Proj. Visit Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Library: Codeunit "Projects Test Library ori";
        Assert: Codeunit "Library Assert";
        OtherOwnerTok: Label 'X83OTHER', Locked = true;
        LastProject: Code[20];
        LastTask: Code[20];

    [Test]
    procedure Scenario_AC02_197_DirectImplCallIsRefused()
    begin
        // Story #197 AC2, 1033: a direct Impl call without a licensed caller is refused and writes nothing.
        RefuseDirectStart(1033);
    end;

    [Test]
    procedure Scenario_AC02_197_DirectImplCallIsRefused1039()
    begin
        // Story #197 AC2, clarify answer 2: 1039 compares Foundation's localized licence text, not hard-coded English.
        RefuseDirectStart(1039);
    end;

    [Test]
    procedure Scenario_AC01_TravelThenWork_WritesHours()
    var
        Detail: Record "Time Sheet Detail";
        Line: Record "Time Sheet Line";
        Visit: Record "Proj. Field Visit ori";
        Response: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        TravelType: Code[10];
        Day: Date;
    begin
        // [GIVEN] A planned task, a travel work type and an open week for the caller.
        Day := Today();
        TravelType := CopyStr(Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false), 1, MaxStrLen(TravelType));
        // [WHEN] Travel starts at 08:00, work starts at 08:30 with autoStop, and work stops at 11:00.
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'travel', Clock(Day, 080000T), false, ''));
        Assert.AreEqual('Success', TextOf(Response, 'status'), 'Travel start.');
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 083000T), true, ''));
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
        Assert.AreEqual(0.5, DecimalOf(Child(Response, 'stopped'), 'hours'), 'Travel hours.');
        Visit.Get(NumberOf(Child(Response, 'stopped'), 'visitId'));
        Assert.AreEqual(Visit.Status::Stopped, Visit.Status, 'Travel visit is stopped.');
        Assert.AreEqual(0.5, Visit."Hours Written", 'Stored travel hours.');
        Response := Run("Message Type ori"::"Projects.Visit.Stop", StopJson(NumberOf(Response, 'visitId'), Clock(Day, 110000T)));
        Assert.AreEqual('Success', TextOf(Response, 'status'), 'Work stop.');
        Assert.AreEqual(2.5, DecimalOf(Response, 'hours'), 'Work hours.');
        // [THEN] The hours sit on two open job lines for that day and nothing is submitted.
        Line.SetRange("Time Sheet No.", SheetNo);
        Line.SetRange("Work Type Code", TravelType);
        if not Line.FindFirst() then begin
            Line.SetRange("Work Type Code");
            Line.Get(Visit."Time Sheet No.", Visit."Time Sheet Line No.");
            Assert.AreEqual(TravelType, Line."Work Type Code", 'Travel work type');
        end;
        Assert.AreEqual(Line.Status::Open, Line.Status, 'Travel line stays open.');
        Detail.Get(SheetNo, Line."Line No.", Day);
        Assert.AreEqual(0.5, Detail.Quantity, 'Travel quantity.');
        Line.SetRange("Work Type Code", '');
        Assert.IsTrue(Line.FindFirst(), 'Work line.');
        Assert.AreEqual(Line.Status::Open, Line.Status, 'Work line stays open.');
        Detail.Get(SheetNo, Line."Line No.", Day);
        Assert.AreEqual(2.5, Detail.Quantity, 'Work quantity.');
    end;

    [Test]
    procedure Scenario_AC02_CompleteMileage_StaysOpen()
    var
        Visit: Record "Proj. Field Visit ori";
        Usage: Record "TS Usage Line ori";
        Line: Record "Time Sheet Line";
        Response: JsonObject;
        ResourceNo: Code[20];
        MileageNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        VisitId: Integer;
    begin
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        MileageNo := MileageResource();
        VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 090000T));
        Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 100000T)));
        Response := Run("Message Type ori"::"Projects.Visit.Complete", CompleteJson(VisitId, ProjectNo, TaskNo, 42, 'Done', ''));
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
        Visit.Get(VisitId);
        Assert.AreEqual(Visit.Status::Completed, Visit.Status, 'The dispatched visit is completed.');
        Usage.Get(NumberOf(Response, 'usageEntryNo'));
        Assert.AreEqual(Usage.Status::Open, Usage.Status, 'Usage stays open.');
        Assert.AreEqual(42, Usage.Quantity, 'Kilometres.');
        Assert.AreEqual(MileageNo, Usage."No.", 'Mileage resource.');
        Assert.AreEqual('', Usage."Journal Template Name", 'Nothing is transferred.');
        Line.Get(SheetNo, Usage."Time Sheet Line No.");
        Assert.AreEqual(Line.Status::Open, Line.Status, 'The sheet line is not submitted.');
        Assert.AreEqual('', Line."Work Type Code", 'Mileage uses the work line.');
    end;

    [Test]
    procedure Scenario_AC03_SameClientRequestId_WritesNothingNew()
    var
        Visit: Record "Proj. Field Visit ori";
        First: JsonObject;
        Second: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
    begin
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        First := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 080000T), false, 'same-83'));
        Second := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 090000T), false, 'same-83'));
        Assert.AreEqual(TextOf(First, 'visitId'), TextOf(Second, 'visitId'), 'The first result is returned.');
        Visit.SetRange("Resource No.", ResourceNo);
        Assert.AreEqual(1, Visit.Count(), 'A repeat writes nothing new.');
    end;

    [Test]
    procedure Scenario_AC04_PlannedCreatesLine_UnplannedRefused()
    var
        Line: Record "Time Sheet Line";
        Setup: Record "Projects Setup ori";
        Response: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        VisitId: Integer;
    begin
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, false, 1, false);
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 080000T), false, ''));
        AssertRefusal(Response, 'PreconditionFailed', 'taskNo', Library.LocalizedText('Allow Unplanned Tasks', 'Leyfa óáætlaða verkþætti'));
        Setup.Get();
        Setup."Allow Unplanned Tasks" := true;
        Setup.Modify(true);
        VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 080000T));
        Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 090000T)));
        Line.SetRange("Time Sheet No.", SheetNo);
        Line.SetRange("Job No.", ProjectNo);
        Line.SetRange("Job Task No.", TaskNo);
        Assert.IsFalse(Line.IsEmpty(), 'A planned-or-allowed stop creates the job line.');
    end;

    [Test]
    procedure Scenario_AC04_PlannedCaller_MissingLineIsCreated()
    var
        Line: Record "Time Sheet Line";
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        VisitId: Integer;
    begin
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 080000T));
        Line.SetRange("Time Sheet No.", SheetNo);
        Assert.IsTrue(Line.IsEmpty(), 'Start does not invent a line before hours exist.');
        Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 090000T)));
        Assert.IsFalse(Line.IsEmpty(), 'Stop creates the missing job line.');
    end;

    [Test]
    procedure Scenario_AC05_Refusals_ChangeNothing()
    var
        Visit: Record "Proj. Field Visit ori";
        Job: Record Job;
        JobTask: Record "Job Task";
        LibraryJob: Codeunit "Library - Job";
        Response: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        OtherTask: Code[20];
        Day: Date;
        VisitId: Integer;
        Before: Integer;
    begin
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson('', TaskNo, 'work', Clock(Day, 080000T), false, ''));
        AssertRefusal(Response, 'MissingParameter', 'projectNo', Library.LocalizedText('missing key', 'lykilinn sem vantar'));
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'fly', Clock(Day, 080000T), false, ''));
        AssertRefusal(Response, 'InvalidParameterFormat', 'kind', Library.LocalizedText('documented type', 'skráðri tegund'));
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', 'yesterday', false, ''));
        AssertRefusal(Response, 'InvalidParameterFormat', 'at', Library.LocalizedText('documented type', 'skráðri tegund'));
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, 'MISSING', 'work', Clock(Day, 080000T), false, ''));
        AssertRefusal(Response, 'RecordNotFound', 'taskNo', Library.LocalizedText('exists', 'er til'));
        Response := Run("Message Type ori"::"Projects.Visit.Start", UnknownStart(ProjectNo, TaskNo));
        AssertRefusal(Response, 'UnknownParameter', 'extra', 'Help.Implementation.Get'); // dispatched: Foundation validates the keys, language-neutral next step
        Response := Run("Message Type ori"::"Projects.Visit.Stop", StopJson(0, Clock(Day, 090000T)));
        AssertRefusal(Response, 'RecordNotFound', 'visitId', Library.LocalizedText('exists', 'er til'));
        Visit.SetRange("Resource No.", ResourceNo);
        Assert.AreEqual(0, Visit.Count(), 'Refusals write no visit.');

        VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 100000T));
        Before := Visit.Count();
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 110000T), false, ''));
        AssertRefusal(Response, 'PreconditionFailed', 'autoStop', 'Projects.Visit.Stop');
        Response := Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 090000T)));
        AssertRefusal(Response, 'PreconditionFailed', 'at', Library.LocalizedText('after the start', 'á eða eftir upphafi'));
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', Clock(Day - 3, 080000T), false, ''));
        AssertRefusal(Response, 'PreconditionFailed', 'at', Library.LocalizedText('client time tolerance', 'vikmarka biðlaratíma'));
        Job.Get(ProjectNo);
        LibraryJob.CreateJobTask(Job, JobTask);
        OtherTask := JobTask."Job Task No.";
        Response := Run("Message Type ori"::"Projects.Visit.Complete", CompleteJson(VisitId, ProjectNo, OtherTask, 0, '', ''));
        AssertRefusal(Response, 'ConflictingIdentifiers', 'visitId', Library.LocalizedText('omit the project', 'slepptu verkefni'));
        Response := Run("Message Type ori"::"Projects.Visit.Complete", CompleteJson(VisitId, ProjectNo, TaskNo, -5, '', ''));
        AssertRefusal(Response, 'InvalidParameterFormat', 'mileageKm', Library.LocalizedText('documented type', 'skráðri tegund'));
        Visit.Get(VisitId);
        Assert.AreEqual(Visit.Status::Running, Visit.Status, 'A refused complete leaves the visit running.');
        Assert.AreEqual(Before, Visit.Count(), 'A refused call adds no visit.');
    end;

    [Test]
    procedure Scenario_AC05_NoSheet_LockedLine_AndOtherVisit()
    var
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Visit: Record "Proj. Field Visit ori";
        Response: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        ForeignId: Integer;
    begin
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        Header.Get(SheetNo);
        Header.Delete(true);
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 080000T), false, ''));
        AssertRefusal(Response, 'PreconditionFailed', '', 'Projects.MyTimeSheet.Create');
        SheetNo := InsertSheet(ResourceNo, Day);
        Line.Init();
        Line."Time Sheet No." := SheetNo;
        Line."Line No." := 10000;
        Line."Time Sheet Starting Date" := Day;
        Line.Type := Line.Type::Job;
        Line."Job No." := ProjectNo;
        Line."Job Task No." := TaskNo;
        Line.Status := Line.Status::Submitted;
        Line.Insert(false);
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 080000T), false, ''));
        AssertRefusal(Response, 'PreconditionFailed', 'taskNo', Library.LocalizedText('open or rejected', 'opna eða hafnaða'));
        Visit.Init();
        Visit."Resource No." := 'X83OTHER';
        Visit."Project No." := ProjectNo;
        Visit."Task No." := TaskNo;
        Visit.Date := Day;
        Visit.Status := Visit.Status::Running;
        Visit."Started At" := CurrentDateTime();
        Visit.Insert(true);
        ForeignId := Visit."Entry No.";
        Response := Run("Message Type ori"::"Projects.Visit.Stop", StopJson(ForeignId, Clock(Day, 120000T)));
        AssertRefusal(Response, 'PermissionDenied', 'visitId', Library.LocalizedText('your own resource', 'þínum eigin forða'));
        Visit.Get(ForeignId);
        Assert.AreEqual(Visit.Status::Running, Visit.Status, 'Another technician''s visit is unchanged.');
    end;

    [Test]
    procedure Scenario_Edge_Rounding15_AndZeroHours()
    var
        Detail: Record "Time Sheet Detail";
        Visit: Record "Proj. Field Visit ori";
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        VisitId: Integer;
    begin
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 15, false);
        VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 080000T));
        Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 081000T)));
        Visit.Get(VisitId);
        Assert.AreEqual(0.25, Visit."Hours Written", 'Ten minutes rounds to 15. Status ' + Format(Visit.Status));
        Detail.SetRange("Time Sheet No.", SheetNo);
        Detail.CalcSums(Quantity);
        Assert.AreEqual(0.25, Detail.Quantity, 'The rounded hours are added.');
        VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 090000T));
        Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 090000T)));
        Visit.Get(VisitId);
        Assert.AreEqual(0, Visit."Hours Written", 'Zero duration writes zero hours.');
        Assert.AreEqual(0, Visit."Time Sheet Line No.", 'Zero hours does not claim a line.');
        Assert.AreEqual(1, Detail.Count(), 'Zero hours does not insert a detail.');
    end;

    [Test]
    procedure Scenario_AC08_GenericFieldWrite_Refused()
    var
        Visit: Record "Proj. Field Visit ori";
        Response: JsonObject;
        Fields: JsonObject;
    begin
        // Do not turn change logging on here. The platform caches that choice for the session,
        // and the later PROJ VISIT ori test cannot insert change log entries.
        ClearVisitChangeLog();
        Visit.Init();
        Visit."Resource No." := 'X83HINT';
        Visit.Status := Visit.Status::Running;
        Visit.Insert(true);
        Fields.Add('Status', 'Stopped');
        Response := GenericWrite(Visit."Entry No.", Fields);
        Assert.AreEqual('Error', TextOf(Response, 'status'), 'Status is closed.');
        Assert.AreEqual('PermissionDenied', TextOf(Response, 'code'), 'Dedicated refusal.');
        Assert.IsTrue(TextOf(Response, 'nextStep').Contains('Projects.Visit.Start'), 'The hint names the visit types.');
        Visit.Get(Visit."Entry No.");
        Assert.AreEqual(Visit.Status::Running, Visit.Status, 'Status is unchanged.');
    end;

    [Test]
    procedure Scenario_198_AC2_StopImplDirect_RefusedUnlicensed_NothingWritten()
    var
        Visit: Record "Proj. Field Visit ori";
        TempArgument: Record "Message Argument ori" temporary;
        TempMessageTask: Record "Message Argument ori" temporary;
        StopImpl: Codeunit "Proj. Visit Stop Impl ori";
        QueuedMessage: RecordRef;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        VisitId: Integer;
        TaskCountBefore: Integer;
        QueueCountBefore: Integer;
        StoppedAtBefore: DateTime;
        CountBefore: Integer;
    begin
        // [GIVEN] A running visit and an argument that did not come through Message Task ori.
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 090000T));
        Visit.Get(VisitId);
        StoppedAtBefore := Visit."Stopped At";
        CountBefore := Visit.Count();
        TaskCountBefore := TempMessageTask.Count();
        QueuedMessage.Open(10077897); // Foundation's internal Message ori queue; count only.
        QueueCountBefore := QueuedMessage.Count();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.Visit.Stop";
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(StopJson(VisitId, Clock(Day, 100000T)));
        Commit();
        // [WHEN] The implementation is called directly.
        asserterror StopImpl.ExecuteBifrostTask(TempArgument);
        // [THEN] The licence error is raised; 1033 asserts the exact Foundation text, 1039 only that an error is raised.
        Assert.AreNotEqual('', GetLastErrorText(), 'An error is raised.');
        if GlobalLanguage() = 1033 then
            Assert.ExpectedError('This operation requires a valid license.');
        ClearLastError();
        // [THEN] The visit is unchanged and no response was produced.
        Visit.Get(VisitId);
        Assert.AreEqual(Visit.Status::Running, Visit.Status, 'Visit is still running.');
        Assert.AreEqual(0, Visit."Hours Written", 'No hours written.');
        Assert.AreEqual(CountBefore, Visit.Count(), 'No visit added.');
        Assert.AreEqual(StoppedAtBefore, Visit."Stopped At", 'Stopped At is unchanged.');
        Assert.AreEqual(TaskCountBefore, TempMessageTask.Count(), 'No message task is written.');
        Assert.AreEqual(QueueCountBefore, QueuedMessage.Count(), 'No outbound message is queued.');
        QueuedMessage.Close();
        Assert.IsFalse(TempArgument.GetResponseJson().Contains('status'), 'No response was written.');
    end;

    [Test]
    procedure Scenario_198_AC3_StopThroughDispatcher_StopsVisit()
    var
        Visit: Record "Proj. Field Visit ori";
        Response: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        VisitId: Integer;
    begin
        // [GIVEN] A running visit.
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 090000T));
        // [WHEN] Projects.Visit.Stop goes through Dispatcher ori, which supplies the licensed caller.
        Response := DispatchStop198(StopJson(VisitId, Clock(Day, 100000T)));
        // [THEN] The guard passes and the visit is stopped.
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
        Visit.Get(VisitId);
        Assert.AreEqual(Visit.Status::Stopped, Visit.Status, 'The dispatched stop stops the visit.');
        Assert.AreNotEqual(0DT, Visit."Stopped At", 'Stopped At is set.');
    end;

    [Test]
    procedure Scenario_AC09_Help_TranslatedChapters_TranslatedDiscovery()
    begin
        AssertHelp("Message Type ori"::"Projects.Visit.Start");
        AssertHelp("Message Type ori"::"Projects.Visit.Stop");
        AssertHelp("Message Type ori"::"Projects.Visit.Complete");
    end;

    [Test]
    procedure Scenario_AC01_StartManyResConflict()
    var
        Response: JsonObject;
        First: Code[20];
        Second: Code[20];
    begin
        Response := ManyStart(First, Second, '');
        AssertRefusal(Response, 'ConflictingIdentifiers', 'resourceNo', 'resourceNo');
        Assert.IsTrue(TextOf(Response, 'expected').Contains(First) and TextOf(Response, 'expected').Contains(Second), 'Both owned resources are listed: ' + TextOf(Response, 'expected'));
    end;

    [Test]
    procedure Scenario_AC02_StartManyResNoVisit()
    var
        Visit: Record "Proj. Field Visit ori";
        Before: Integer;
        First: Code[20];
        Second: Code[20];
    begin
        Before := Visit.Count();
        ManyStart(First, Second, '');
        Assert.AreEqual(Before, Visit.Count(), 'No visit row is written.');
    end;

    [Test]
    procedure Scenario_Start_SelectedOwnResource_Starts()
    var
        Visit: Record "Proj. Field Visit ori";
        Response: JsonObject;
        First: Code[20];
        Second: Code[20];
    begin
        ManyStart(First, Second, '');
        Response := ManyStart(First, Second, First);
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
        Visit.SetRange("Resource No.", First);
        Assert.AreEqual(1, Visit.Count(), 'The visit belongs to the selected resource.');
    end;

    [Test]
    procedure Scenario_AC04_StartForeignRes()
    var
        First: Code[20];
        Second: Code[20];
    begin
        AssertRefusal(ManyStart(First, Second, CreateResource('X127FOREIGN')), 'PermissionDenied', 'resourceNo', 'Time Sheet Owner');
    end;

    [Test]
    procedure Scenario_AC05_StartUnknownRes()
    var
        First: Code[20];
        Second: Code[20];
    begin
        AssertRefusal(ManyStart(First, Second, 'NOSUCHRES127'), 'RecordNotFound', 'resourceNo', 'Time Sheet Owner');
    end;

    [Test]
    procedure Scenario_AC06_StopManyRes()
    var
        Response: JsonObject;
        First: Code[20];
        Second: Code[20];
    begin
        ManyStart(First, Second, '');
        Response := Run("Message Type ori"::"Projects.Visit.Stop", StopJson(0, Clock(Today(), 090000T)));
        AssertRefusal(Response, 'ConflictingIdentifiers', 'resourceNo', 'resourceNo');
    end;

    [Test]
    procedure Scenario_AC08_StopForeignRes()
    var
        Request: JsonObject;
        First: Code[20];
        Second: Code[20];
    begin
        ManyStart(First, Second, '');
        Request := StopJson(0, Clock(Today(), 090000T));
        Request.Add('resourceNo', CreateResource('X127FOREIGN'));
        AssertRefusal(Run("Message Type ori"::"Projects.Visit.Stop", Request), 'PermissionDenied', 'resourceNo', 'Time Sheet Owner');
    end;

    [Test]
    procedure Scenario_AC09_CompleteManyRes()
    var
        Response: JsonObject;
        First: Code[20];
        Second: Code[20];
    begin
        ManyStart(First, Second, '');
        Response := Run("Message Type ori"::"Projects.Visit.Complete", CompleteJson(0, '', '', 0, '', ''));
        AssertRefusal(Response, 'ConflictingIdentifiers', 'resourceNo', 'resourceNo');
    end;

    [Test]
    procedure Scenario_AC11_CompleteForeignRes()
    var
        Request: JsonObject;
        First: Code[20];
        Second: Code[20];
    begin
        ManyStart(First, Second, '');
        Request := CompleteJson(0, '', '', 0, '', '');
        Request.Add('resourceNo', CreateResource('X127FOREIGN'));
        AssertRefusal(Run("Message Type ori"::"Projects.Visit.Complete", Request), 'PermissionDenied', 'resourceNo', 'Time Sheet Owner');
    end;

    [Test]
    procedure Scenario_AC07_StopOwnRes()
    var
        Request: JsonObject;
        Response: JsonObject;
        First: Code[20];
        Second: Code[20];
    begin
        ManyStart(First, Second, '');
        Assert.AreEqual('Success', TextOf(ManyStart(First, Second, First), 'status'), 'Started for the selected resource.');
        Request := StopJson(0, Clock(Today(), 090000T));
        Request.Add('resourceNo', First);
        Response := Run("Message Type ori"::"Projects.Visit.Stop", Request);
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
    end;

    [Test]
    procedure Scenario_AC10_CompleteOwnRes()
    var
        Request: JsonObject;
        Response: JsonObject;
        First: Code[20];
        Second: Code[20];
    begin
        ManyStart(First, Second, '');
        Assert.AreEqual('Success', TextOf(ManyStart(First, Second, First), 'status'), 'Started for the selected resource.');
        Request := CompleteJson(0, LastProject, LastTask, 0, '', '');
        Request.Add('resourceNo', First);
        Response := Run("Message Type ori"::"Projects.Visit.Complete", Request);
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
    end;

    /// <summary>Seeds a caller who owns two time sheet resources and starts work, sending resourceNo when it is not empty.</summary>
    [Test]
    procedure Scenario_180_AC1_TravelWithoutWorkType_RefusedNoVisit()
    var
        Setup: Record "Projects Setup ori";
        Visit: Record "Proj. Field Visit ori";
        Response: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        Before: Integer;
    begin
        // [GIVEN] Projects Setup without a travel work type.
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        SetTravelWorkType('');
        Before := Visit.Count();
        // [WHEN] Travel starts. [THEN] PreconditionFailed on kind with the setup nextStep, and no visit.
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'travel', Clock(Day, 080000T), false, ''));
        AssertRefusal(Response, 'PreconditionFailed', 'kind', Library.LocalizedText('travel work type in Projects Setup', 'uppsetningu verkefna'));
        Assert.IsFalse(TextOf(Response, 'nextStep').Contains('discard'), 'A new travel start does not suggest discard.');
        Assert.AreEqual(Before, Visit.Count(), 'No visit without a travel work type.');
        // [GIVEN] A travel work type code that does not exist. [THEN] The same refusal and no visit.
        SetTravelWorkType('X180NONE');
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'travel', Clock(Day, 080000T), false, ''));
        AssertRefusal(Response, 'PreconditionFailed', 'kind', Library.LocalizedText('travel work type in Projects Setup', 'uppsetningu verkefna'));
        Assert.AreEqual(Before, Visit.Count(), 'No visit with an unknown travel work type.');
        Setup.Get();
        Assert.AreEqual('X180NONE', Setup."Travel Work Type Code", 'Setup unchanged by the refusal.');
    end;

    [Test]
    procedure Scenario_180_AC2_StuckTravel_DiscardByOwner_ThenWork()
    var
        Line: Record "Time Sheet Line";
        Visit: Record "Proj. Field Visit ori";
        Response: JsonObject;
        Request: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        VisitId: Integer;
        LinesBefore: Integer;
    begin
        // [GIVEN] A travel visit started with valid setup, then the travel work type is cleared.
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        VisitId := StartedVisit(ProjectNo, TaskNo, 'travel', Clock(Day, 080000T));
        SetTravelWorkType('');
        Line.SetRange("Time Sheet No.", SheetNo);
        LinesBefore := Line.Count();
        // [WHEN] A plain Stop. [THEN] Refused on kind with a nextStep that names discard.
        Response := Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 090000T)));
        AssertRefusal(Response, 'PreconditionFailed', 'kind', 'discard');
        // [WHEN] Start work with autoStop. [THEN] Refused with the same discard nextStep.
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 090000T), true, ''));
        AssertRefusal(Response, 'PreconditionFailed', 'kind', 'discard');
        Visit.Get(VisitId);
        Assert.AreEqual(Visit.Status::Running, Visit.Status, 'Refusals leave the travel running.');
        // [WHEN] The owner stops it with discard true.
        Request := StopJson(VisitId, Clock(Day, 091500T));
        Request.Add('discard', true);
        Request.Add('clientRequestId', 'X180-DISCARD');
        Response := Run("Message Type ori"::"Projects.Visit.Stop", Request);
        // [THEN] Success, discarded true, zero hours, Stopped, and no time sheet line.
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
        Assert.IsTrue(BooleanOf(Response, 'discarded'), 'discarded flag.');
        Assert.AreEqual(0, DecimalOf(Response, 'hours'), 'Zero hours.');
        Assert.IsTrue(TextOf(Response, 'summary').Contains(Library.LocalizedText('No time was recorded', 'Enginn tími var skráður')), TextOf(Response, 'summary'));
        Visit.Get(VisitId);
        Assert.AreEqual(Visit.Status::Stopped, Visit.Status, 'Discarded visit is stopped.');
        Assert.AreEqual(0, Visit."Hours Written", 'No hours stored.');
        Assert.AreEqual('', Visit."Time Sheet No.", 'No time sheet reference.');
        Assert.AreEqual(0, Visit."Time Sheet Line No.", 'No time sheet line reference.');
        Assert.AreEqual(LinesBefore, Line.Count(), 'Discard writes no time sheet line.');
        // [WHEN] The same clientRequestId is sent again. [THEN] The first answer returns.
        Response := Run("Message Type ori"::"Projects.Visit.Stop", Request);
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
        Assert.IsTrue(BooleanOf(Response, 'discarded'), 'Replay keeps the discarded answer.');
        // [THEN] Work can start.
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 093000T), false, ''));
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
    end;

    [Test]
    procedure Scenario_180_DiscardWorkVisit_AndRefusals()
    var
        Line: Record "Time Sheet Line";
        Visit: Record "Proj. Field Visit ori";
        Response: JsonObject;
        Request: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        VisitId: Integer;
        ForeignId: Integer;
        LinesBefore: Integer;
    begin
        // [GIVEN] A running work visit.
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 080000T));
        Line.SetRange("Time Sheet No.", SheetNo);
        LinesBefore := Line.Count();
        // [WHEN] discard is not a JSON boolean. [THEN] InvalidParameterFormat on discard and the visit keeps running.
        Request := StopJson(VisitId, Clock(Day, 090000T));
        Request.Add('discard', 'yes');
        Response := Run("Message Type ori"::"Projects.Visit.Stop", Request);
        AssertRefusal(Response, 'InvalidParameterFormat', 'discard', Library.LocalizedText('documented type', 'skráðri tegund'));
        Request := StopJson(VisitId, Clock(Day, 090000T));
        Request.Add('discard', 'true');
        Response := Run("Message Type ori"::"Projects.Visit.Stop", Request);
        AssertRefusal(Response, 'InvalidParameterFormat', 'discard', Library.LocalizedText('documented type', 'skráðri tegund'));
        Visit.Get(VisitId);
        Assert.AreEqual(Visit.Status::Running, Visit.Status, 'A refused discard leaves the visit running.');
        // [WHEN] Another technician's visit is discarded. [THEN] Refused as today, unchanged.
        Clear(Visit);
        Visit.Init();
        Visit."Resource No." := OtherOwnerTok;
        Visit."Project No." := ProjectNo;
        Visit."Task No." := TaskNo;
        Visit.Date := Day;
        Visit.Status := Visit.Status::Running;
        Visit."Started At" := CurrentDateTime();
        Visit.Insert(true);
        ForeignId := Visit."Entry No.";
        Request := StopJson(ForeignId, Clock(Day, 120000T));
        Request.Add('discard', true);
        Response := Run("Message Type ori"::"Projects.Visit.Stop", Request);
        AssertRefusal(Response, 'PermissionDenied', 'visitId', Library.LocalizedText('your own resource', 'þínum eigin forða'));
        Visit.Get(ForeignId);
        Assert.AreEqual(Visit.Status::Running, Visit.Status, 'Another technician''s visit is unchanged.');
        // [WHEN] The owner discards the work visit. [THEN] Stopped with no hours and no line.
        Request := StopJson(VisitId, Clock(Day, 100000T));
        Request.Add('discard', true);
        Response := Run("Message Type ori"::"Projects.Visit.Stop", Request);
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
        Assert.IsTrue(BooleanOf(Response, 'discarded'), 'discarded flag.');
        Assert.AreEqual(0, DecimalOf(Response, 'hours'), 'Zero hours.');
        Visit.Get(VisitId);
        Assert.AreEqual(Visit.Status::Stopped, Visit.Status, 'Discarded work visit is stopped.');
        Assert.AreEqual(0, Visit."Hours Written", 'No hours stored.');
        Assert.AreEqual(LinesBefore, Line.Count(), 'Discard writes no time sheet line.');
        // [WHEN] discard false on a visit that is no longer running. [THEN] Refused as not running.
        Request := StopJson(VisitId, Clock(Day, 110000T));
        Request.Add('discard', false);
        Response := Run("Message Type ori"::"Projects.Visit.Stop", Request);
        AssertRefusal(Response, 'PreconditionFailed', 'visitId', Library.LocalizedText('Start a visit', 'Byrjaðu heimsókn'));
    end;

    [Test]
    procedure Scenario_284_StopAndCompleteSummaries()
    var
        Language: Integer;
        OldLanguage: Integer;
        Hour: Integer;
        VisitId: Integer;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        IsoDay: Text;
    begin
        // [GIVEN] A planned task, an open week and a mileage resource for the caller.
        Day := Today();
        IsoDay := Format(Day, 0, 9);
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        OldLanguage := GlobalLanguage();
        Hour := 1;
        foreach Language in Library.RefusalLanguages() do begin
            GlobalLanguage(Language);
            // [WHEN] A visit with decimal hours and mileage is stopped and completed.
            VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 000000T + Hour * 3600000));
            // [THEN] ISO date, the decimal separator of the message language and a space between the sentences.
            AssertSummary(
                Library.LocalizedText('1.5 hours written on ', '1,5 stundir skrifaðar þann ') + IsoDay + '.',
                Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 000000T + Hour * 3600000 + 5400000))));
            AssertSummary(
                StrSubstNo(Library.LocalizedText('Visit %1 completed. Mileage 42.5.', 'Heimsókn %1 lokið. Akstur 42,5.'), VisitId),
                Run("Message Type ori"::"Projects.Visit.Complete", CompleteJson(VisitId, ProjectNo, TaskNo, 42.5, '', '')));
            // [WHEN] A visit with whole hours and whole mileage. [THEN] No decimal separator.
            VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 000000T + (Hour + 2) * 3600000));
            AssertSummary(
                Library.LocalizedText('2 hours written on ', '2 stundir skrifaðar þann ') + IsoDay + '.',
                Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 000000T + (Hour + 4) * 3600000))));
            AssertSummary(
                StrSubstNo(Library.LocalizedText('Visit %1 completed. Mileage 42.', 'Heimsókn %1 lokið. Akstur 42.'), VisitId),
                Run("Message Type ori"::"Projects.Visit.Complete", CompleteJson(VisitId, ProjectNo, TaskNo, 42, '', '')));
            // [WHEN] No mileage. [THEN] One sentence without a trailing space.
            VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 000000T + (Hour + 5) * 3600000));
            Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 000000T + (Hour + 6) * 3600000)));
            AssertSummary(
                StrSubstNo(Library.LocalizedText('Visit %1 completed.', 'Heimsókn %1 lokið.'), VisitId),
                Run("Message Type ori"::"Projects.Visit.Complete", CompleteJson(VisitId, ProjectNo, TaskNo, 0, '', '')));
            // [WHEN] A running visit is discarded. [THEN] The date is ISO.
            VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 000000T + (Hour + 7) * 3600000));
            AssertSummary(
                Library.LocalizedText('The visit was ended on ', 'Heimsókninni var lokið þann ') + IsoDay +
                Library.LocalizedText('. No time was recorded.', '. Enginn tími var skráður.'),
                Run("Message Type ori"::"Projects.Visit.Stop", DiscardJson(VisitId, Clock(Day, 000000T + (Hour + 8) * 3600000))));
            Hour += 9;
        end;
        GlobalLanguage(OldLanguage);
    end;

    local procedure AssertSummary(Expected: Text; Response: JsonObject)
    begin
        Assert.AreEqual(Expected, TextOf(Response, 'summary'), Dump(Response));
    end;

    local procedure DiscardJson(VisitId: Integer; At: Text) Request: JsonObject
    begin
        Request.Add('visitId', VisitId);
        Request.Add('at', At);
        Request.Add('discard', true);
    end;

    local procedure SetTravelWorkType(WorkTypeCode: Code[10])
    var
        Setup: Record "Projects Setup ori";
    begin
        Setup.Get();
        Setup."Travel Work Type Code" := WorkTypeCode;
        Setup.Modify(false);
        Commit();
    end;

    local procedure BooleanOf(Response: JsonObject; Name: Text): Boolean
    var
        Token: JsonToken;
    begin
        if Response.Get(Name, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsBoolean());
    end;

    local procedure ManyStart(var First: Code[20]; var Second: Code[20]; Selected: Code[20]) Response: JsonObject
    var
        Request: JsonObject;
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
    begin
        Day := Today();
        if First = '' then begin
            Prepare(First, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
            Second := CreateResource(UserId());
            LastProject := ProjectNo;
            LastTask := TaskNo;
        end;
        Request := StartJson(LastProject, LastTask, 'work', Clock(Day, 080000T), false, '');
        if Selected <> '' then
            Request.Add('resourceNo', Selected);
        Response := Run("Message Type ori"::"Projects.Visit.Start", Request);
    end;

    local procedure AssertHelp(MessageType: Enum "Message Type ori")
    var
        Api: Interface "Msg Interface ori";
        Contract: Interface "Msg Contract ori";
        Discovery: Interface "Msg Discovery ori";
        English: Text;
        Icelandic: Text;
        EnglishKeywords: Text;
        IcelandicKeywords: Text;
        Overview: Text;
        IcelandicOverview: Text;
        Notes: Text;
        IcelandicNotes: Text;
        Previous: Integer;
    begin
        Api := MessageType;
        Contract := MessageType;
        Discovery := MessageType;
        Previous := GlobalLanguage();
        GlobalLanguage(1033);
        English := Api.GetDescription();
        EnglishKeywords := Discovery.GetKeywords();
        Assert.IsTrue(Contract.GetOverview(Overview), 'Overview.');
        Assert.IsTrue(Contract.GetNotes(Notes), 'Notes.');
        Assert.IsFalse(English.Contains('message type'), 'No message type wording.');
        Assert.IsFalse(Overview.Contains('codeunit'), 'No AL object name.');
        GlobalLanguage(1039);
        Icelandic := Api.GetDescription();
        IcelandicKeywords := Discovery.GetKeywords();
        Assert.IsTrue(Contract.GetOverview(IcelandicOverview), 'Icelandic overview.');
        Assert.AreNotEqual(English, Icelandic, 'Discovery is translated.');
        Assert.AreEqual(EnglishKeywords.Split(',').Count(), IcelandicKeywords.Split(',').Count(), 'Keyword counts match.');
        Assert.AreNotEqual(Overview, IcelandicOverview, 'Overview is translated (#106).');
        Assert.IsTrue(Contract.GetNotes(IcelandicNotes), 'Icelandic notes.');
        Assert.AreNotEqual(Notes, IcelandicNotes, 'Notes are translated (#106).');
        GlobalLanguage(Previous);
    end;

    local procedure Prepare(var ResourceNo: Code[20]; var SheetNo: Code[20]; var ProjectNo: Code[20]; var TaskNo: Code[20]; Day: Date; Planned: Boolean; Rounding: Integer; Unplanned: Boolean): Code[20]
    var
        Job: Record Job;
        JobTask: Record "Job Task";
        Planning: Record "Job Planning Line";
        Setup: Record "Projects Setup ori";
        Mileage: Record Resource;
        WorkType: Record "Work Type";
        LibraryJob: Codeunit "Library - Job";
        LibraryTimeSheet: Codeunit "Library - Time Sheet";
        MileageNo: Code[20];
    begin
        Isolate();
        ClearVisitChangeLog();
        OpenAccountingPeriod(Day);
        ResourceNo := CreateResource(UserId());
        MileageNo := CreateResource(OtherOwnerTok);
        Mileage.Get(ResourceNo);
        WorkType.Init();
        WorkType.Code := CopyStr('T83' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(WorkType.Code));
        WorkType.Description := 'Travel';
        // Time Sheet Line rejects a work type whose unit differs from the resource.
        WorkType.Validate("Unit of Measure Code", Mileage."Base Unit of Measure");
        WorkType.Insert(true);
        Setup.InsertIfNotExists();
        Setup.Get();
        Setup."Travel Work Type Code" := WorkType.Code;
        Setup."Mileage Resource No." := MileageNo;
        Setup."Rounding Minutes" := Rounding;
        Setup."Client Time Tolerance Hours" := 24;
        Setup."Allow Unplanned Tasks" := Unplanned;
        Setup.Modify(true);
        LibraryJob.CreateJob(Job);
        LibraryJob.CreateJobTask(Job, JobTask);
        ProjectNo := Job."No.";
        TaskNo := JobTask."Job Task No.";
        if Planned then
            LibraryTimeSheet.CreateJobPlanningLine(Planning, ProjectNo, TaskNo, ResourceNo, Day);
        SheetNo := InsertSheet(ResourceNo, Day);
        exit(WorkType.Code);
    end;

    local procedure ClearVisitChangeLog()
    var
        LogTable: Record "Change Log Setup (Table)";
        LogField: Record "Change Log Setup (Field)";
        ChangeLogMgt: Codeunit "Change Log Management";
    begin
        LogField.SetRange("Table No.", Database::"Proj. Field Visit ori");
        if not LogField.IsEmpty() then
            LogField.DeleteAll();
        if LogTable.Get(Database::"Proj. Field Visit ori") then
            LogTable.Delete();
        Clear(ChangeLogMgt);
    end;

    local procedure OpenAccountingPeriod(Day: Date)
    var
        AccountingPeriod: Record "Accounting Period";
    begin
        // CRONUS Ísland keeps the current month closed. Hour lines refuse a closed period.
        AccountingPeriod.SetFilter("Starting Date", '..%1', Day);
        if not AccountingPeriod.FindLast() then
            exit;
        if not AccountingPeriod.Closed then
            exit;
        AccountingPeriod.Closed := false;
        AccountingPeriod.Modify();
    end;

    local procedure MileageResource(): Code[20]
    var
        Setup: Record "Projects Setup ori";
    begin
        Setup.Get();
        exit(Setup."Mileage Resource No.");
    end;

    local procedure StartedVisit(ProjectNo: Code[20]; TaskNo: Code[20]; Kind: Text; At: Text): Integer
    var
        Response: JsonObject;
    begin
        Response := Run("Message Type ori"::"Projects.Visit.Start", StartJson(ProjectNo, TaskNo, Kind, At, false, ''));
        Assert.AreEqual('Success', TextOf(Response, 'status'), 'Visit start.');
        exit(NumberOf(Response, 'visitId'));
    end;

    // Issue 199 AC2: a direct Impl call without a licensed caller is refused before any work and writes nothing.
    // Issue 199 AC3: Scenario_AC02 dispatches through Dispatcher ori and asserts Success and Completed.
    [Test]
    procedure Scenario_199_AC2_DirectCompleteImplIsRefused()
    var
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        AssertDirectCompleteIsRefused();
        GlobalLanguage(1039);
        AssertDirectCompleteIsRefused();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertDirectCompleteIsRefused()
    var
        Visit: Record "Proj. Field Visit ori";
        Detail: Record "Time Sheet Detail";
        Planning: Record "Job Planning Line";
        Usage: Record "TS Usage Line ori";
        Ledger: Record "Job Ledger Entry";
        ChangeLog: Record "Change Log Entry";
        RequestLog: Record "Request Log ori";
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "Proj. Visit Complete Impl ori";
        QueuedMessage: RecordRef;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        VisitId: Integer;
        VisitCount: Integer;
        DetailCount: Integer;
        PlanningCount: Integer;
        UsageCount: Integer;
        LedgerCount: Integer;
        ChangeLogCount: Integer;
        RequestLogCount: Integer;
        OutboundCount: Integer;
        ExpectedLicenseError: Text;
    begin
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        VisitId := StartedVisit(ProjectNo, TaskNo, 'work', Clock(Day, 090000T));
        Run("Message Type ori"::"Projects.Visit.Stop", StopJson(VisitId, Clock(Day, 100000T)));
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the state check is real
        Visit.Get(VisitId);
        VisitCount := Visit.Count();
        DetailCount := Detail.Count();
        PlanningCount := Planning.Count();
        UsageCount := Usage.Count();
        LedgerCount := Ledger.Count();
        ChangeLogCount := ChangeLog.Count();
        RequestLogCount := RequestLog.Count();
        QueuedMessage.Open(10077897); // Foundation's internal Message ori queue; count only.
        OutboundCount := QueuedMessage.Count();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.Visit.Complete";
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(CompleteJson(VisitId, ProjectNo, TaskNo, 42, 'Done', ''));
        // Foundation owns the translated error; obtain it in the language under test.
        asserterror TempArgument.AssertIsLicensed();
        ExpectedLicenseError := GetLastErrorText();
        if GlobalLanguage() = 1033 then
            Assert.AreEqual('This operation requires a valid license.', ExpectedLicenseError, 'English licence error.');
        ClearLastError();
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenseError);
        Visit.Get(VisitId);
        Assert.AreEqual(Visit.Status::Stopped, Visit.Status, 'A refused direct call completes nothing.');
        Assert.AreEqual(VisitCount, Visit.Count(), 'No visit is written.');
        Assert.AreEqual(DetailCount, Detail.Count(), 'No time sheet detail is written.');
        Assert.AreEqual(PlanningCount, Planning.Count(), 'No planning line is written.');
        Assert.AreEqual(UsageCount, Usage.Count(), 'No usage is written.');
        Assert.AreEqual(LedgerCount, Ledger.Count(), 'No project ledger entry is written.');
        Assert.AreEqual(ChangeLogCount, ChangeLog.Count(), 'No change log entry is written.');
        Assert.AreEqual(RequestLogCount, RequestLog.Count(), 'No request log entry is written.');
        Assert.AreEqual(OutboundCount, QueuedMessage.Count(), 'No message is queued, including outbound messages.');
        QueuedMessage.Close();
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call sends no response.');
    end;

    /// <summary>Issue 199: Projects.Visit.Complete needs a licensed caller, so it runs through Dispatcher ori (no forged licence state).</summary>
    local procedure DispatchStop198(Request: JsonObject) Response: JsonObject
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
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.Visit.Stop", "Message Version ori"::"1.0", '', 'XVISITSTOP198', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure DispatchComplete199(Request: JsonObject) Response: JsonObject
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
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.Visit.Complete", "Message Version ori"::"1.0", '', 'XVISITCOMPLETE199', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    /// <summary>Issue #197 AC2: direct Visit.Start is refused in the given language and writes nothing.</summary>
    local procedure RefuseDirectStart(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Visit: Record "Proj. Field Visit ori";
        Detail: Record "Time Sheet Detail";
        Line: Record "Time Sheet Line";
        Impl: Codeunit "Proj. Visit Start Impl ori";
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        Day: Date;
        PreviousLanguage: Integer;
        VisitsBefore: Integer;
        DetailsBefore: Integer;
        LinesBefore: Integer;
        ExpectedLicenseError: Text;
    begin
        Day := Today();
        Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
        Commit(); // asserterror rolls back to the last commit: keep the fixture
        VisitsBefore := Visit.Count();
        DetailsBefore := Detail.Count();
        LinesBefore := Line.Count();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.Visit.Start";
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 080000T), false, ''));
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // Foundation owns the translated error; obtain it in the language under test.
        asserterror TempArgument.AssertIsLicensed();
        ExpectedLicenseError := GetLastErrorText();
        Assert.AreEqual(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'), ExpectedLicenseError, 'Foundation licence text for this language.');
        ClearLastError();
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        GlobalLanguage(PreviousLanguage);
        Assert.ExpectedError(ExpectedLicenseError);
        Assert.AreEqual(VisitsBefore, Visit.Count(), 'A refused direct call writes no visit.');
        Assert.AreEqual(DetailsBefore, Detail.Count(), 'A refused direct call writes no time.');
        Assert.AreEqual(LinesBefore, Line.Count(), 'A refused direct call writes no time sheet line.');
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call sends no response.');
    end;

    local procedure Run(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        MsgInterface: Interface "Msg Interface ori";
    begin
        if MessageType = "Message Type ori"::"Projects.Visit.Start" then
            exit(DispatchStart(Request));
        if MessageType = "Message Type ori"::"Projects.Visit.Complete" then
            exit(DispatchComplete199(Request));
        if MessageType = "Message Type ori"::"Projects.Visit.Stop" then
            exit(DispatchStop198(Request));
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        MsgInterface := TempArgument.GetMessageTypeInterface();
        Commit();
        MsgInterface.ExecuteBifrostTask(TempArgument);
        Response := TempArgument.GetResponseJson();
    end;

    /// <summary>Issue #197: Visit.Start needs a licensed caller, so it runs through Foundation dispatch.</summary>
    local procedure DispatchStart(Request: JsonObject) Response: JsonObject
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
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.Visit.Start", "Message Version ori"::"1.0", '', 'XVISIT197', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure StartJson(ProjectNo: Code[20]; TaskNo: Code[20]; Kind: Text; At: Text; AutoStop: Boolean; RequestId: Text) Request: JsonObject
    begin
        if ProjectNo <> '' then
            Request.Add('projectNo', ProjectNo);
        if TaskNo <> '' then
            Request.Add('taskNo', TaskNo);
        Request.Add('kind', Kind);
        Request.Add('at', At);
        if AutoStop then
            Request.Add('autoStop', true);
        if RequestId <> '' then
            Request.Add('clientRequestId', RequestId);
    end;

    local procedure StopJson(VisitId: Integer; At: Text) Request: JsonObject
    begin
        if VisitId <> 0 then
            Request.Add('visitId', VisitId);
        Request.Add('at', At);
    end;

    local procedure CompleteJson(VisitId: Integer; ProjectNo: Code[20]; TaskNo: Code[20]; Mileage: Decimal; Outcome: Text; RequestId: Text) Request: JsonObject
    begin
        if VisitId <> 0 then
            Request.Add('visitId', VisitId);
        if ProjectNo <> '' then
            Request.Add('projectNo', ProjectNo);
        if TaskNo <> '' then
            Request.Add('taskNo', TaskNo);
        if Mileage <> 0 then
            Request.Add('mileageKm', Mileage);
        if Outcome <> '' then
            Request.Add('outcome', Outcome);
        if RequestId <> '' then
            Request.Add('clientRequestId', RequestId);
    end;

    local procedure UnknownStart(ProjectNo: Code[20]; TaskNo: Code[20]) Request: JsonObject
    begin
        Request := StartJson(ProjectNo, TaskNo, 'work', Clock(Today(), 080000T), false, '');
        Request.Add('extra', 'no');
    end;

    local procedure AssertRefusal(Response: JsonObject; ExpectedCode: Text; ExpectedParameter: Text; ExpectedNextPart: Text)
    begin
        Assert.AreEqual('Error', TextOf(Response, 'status'), 'Refused.');
        Assert.AreEqual(ExpectedCode, TextOf(Response, 'code'), 'Refusal code.');
        Assert.AreEqual(ExpectedParameter, TextOf(Response, 'parameter'), 'Refusal parameter.');
        Assert.IsTrue(TextOf(Response, 'nextStep').Contains(ExpectedNextPart), TextOf(Response, 'nextStep'));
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
        Request.Add('tableId', Database::"Proj. Field Visit ori");
        Request.Add('data', Rows);
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.Execute("Message Type ori"::"Data.Records.Set", "Message Version ori"::"1.0", '', 'XVISIT83', 'application/json', RequestContent, ResponseContent, ContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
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
        if not Response.Get(Name, Token) then
            exit('');
        if Token.IsValue() then
            exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure DecimalOf(Response: JsonObject; Name: Text): Decimal
    var
        Token: JsonToken;
        Value: Decimal;
    begin
        if Response.Get(Name, Token) then
            if Token.IsValue() then
                Evaluate(Value, Token.AsValue().AsText(), 9);
        exit(Value);
    end;

    local procedure NumberOf(Response: JsonObject; Name: Text): Integer
    var
        Token: JsonToken;
    begin
        if Response.Get(Name, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsInteger());
    end;

    local procedure Child(Response: JsonObject; Name: Text) Node: JsonObject
    var
        Token: JsonToken;
    begin
        Response.Get(Name, Token);
        Node := Token.AsObject();
    end;

    local procedure Clock(Day: Date; At: Time): Text
    begin
        exit(Format(CreateDateTime(Day, At), 0, 9));
    end;

    local procedure Today(): Date
    begin
        exit(DT2Date(CurrentDateTime()));
    end;

    local procedure Isolate()
    var
        Resource: Record Resource;
    begin
        Resource.SetRange("Time Sheet Owner User ID", CopyStr(UpperCase(UserId()), 1, 50));
        Resource.ModifyAll("Time Sheet Owner User ID", OtherOwnerTok, false);
    end;

    local procedure CreateResource(Owner: Text): Code[20]
    var
        Resource: Record Resource;
        UnitOfMeasure: Record "Unit of Measure";
        LibraryResource: Codeunit "Library - Resource";
    begin
        LibraryResource.CreateResourceNew(Resource);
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
        Resource."Time Sheet Owner User ID" := CopyStr(UpperCase(Owner), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
        Resource."Time Sheet Approver User ID" := Resource."Time Sheet Owner User ID";
        Resource.Modify(true);
        exit(Resource."No.");
    end;

    local procedure InsertSheet(ResourceNo: Code[20]; Day: Date): Code[20]
    var
        Header: Record "Time Sheet Header";
    begin
        Header.Init();
        Header."No." := CopyStr('X83' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Header."No."));
        Header."Resource No." := ResourceNo;
        Header."Starting Date" := Day;
        Header."Ending Date" := Day + 6;
        Header."Owner User ID" := CopyStr(UpperCase(UserId()), 1, MaxStrLen(Header."Owner User ID"));
        Header.Insert(false);
        exit(Header."No.");
    end;

    /// <summary>#176 AC1/AC3/AC4 and the stale rule for the visit resolver (Visit.Start/Stop/Complete/Request, Item.Register), seeded through the User Setup editor.</summary>
    [Test]
    procedure Caller176_VisitResolver_UserSetup()
    var
        TempArgument: Record "Message Argument ori" temporary;
        VisitMgt: Codeunit "Proj. Visit Mgt ori";
        Fixture: Codeunit "Proj. Field Fixture ori";
        First: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
        Explicit: JsonObject;
        ResourceNo: Code[20];
        Previous: Code[20];
        CreatedRow: Boolean;
    begin
        Caller176IsolateCaller();
        First := Fixture.Seed(1);
        Second := Fixture.Seed(1);
        Caller176SetSetup(CopyStr(Second.GetText('resourceNo'), 1, 20), Previous, CreatedRow);
        // AC1: the setup resource wins among two owned resources.
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.Visit.Start", Data);
        Assert.IsTrue(VisitMgt.SelectOwnResource(TempArgument, Data, true, 'x', ResourceNo), 'AC1: setup resource used');
        Assert.AreEqual(Second.GetText('resourceNo'), ResourceNo, 'AC1: the setup resource, not a list');
        // AC3: a setup resource owned by someone else is refused, never replaced.
        Caller176SetOwner(Second.GetText('resourceNo'), 'XOTHER176');
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.Visit.Start", Data);
        Assert.IsFalse(VisitMgt.SelectOwnResource(TempArgument, Data, true, 'x', ResourceNo), 'AC3: foreign setup refused');
        Caller176AssertSetupRefusal(TempArgument.GetResponseJson(), Second.GetText('resourceNo'));
        // AC4: an explicit resourceNo wins over the bad setup, no setup refusal.
        Explicit.Add('resourceNo', First.GetText('resourceNo'));
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.Visit.Start", Explicit);
        Assert.IsTrue(VisitMgt.SelectOwnResource(TempArgument, Explicit, true, 'x', ResourceNo), 'AC4: explicit resourceNo');
        Assert.AreEqual(First.GetText('resourceNo'), ResourceNo, 'AC4: the explicit resource');
        // Stale: the setup resource no longer exists, so the single owned resource is used.
        Caller176SetOwner(Second.GetText('resourceNo'), Caller176Me());
        Fixture.Cleanup(Second);
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.Visit.Start", Data);
        Assert.IsTrue(VisitMgt.SelectOwnResource(TempArgument, Data, true, 'x', ResourceNo), 'Stale setup counts as none');
        Assert.AreEqual(First.GetText('resourceNo'), ResourceNo, 'Stale setup: the single owned resource');
        Caller176RestoreSetup(Previous, CreatedRow);
        Fixture.Cleanup(First);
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

    [Test]
    procedure Scenario_283_AC3_VisitAnswersAreInHelp()
    var
        Request: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        ProjectNo: Code[20];
        TaskNo: Code[20];
        LanguageId: Integer;
        VisitId: Integer;
        Day: Date;
    begin
        // [SCENARIO] #283: every code and field that Start, Stop and Complete return is in their help, in 1033 and 1039.
        Day := Today();
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.Visit.Start");
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.Visit.Stop");
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.Visit.Complete");
        foreach LanguageId in Library.SupportedLanguages() do begin
            Prepare(ResourceNo, SheetNo, ProjectNo, TaskNo, Day, true, 1, false);
            Request := StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 080000T), false, '');
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Visit.Start", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Visit.Start", Request), '');
            // A second start while the visit runs.
            Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Start", Request, 'PreconditionFailed');
            Request := StartJson(ProjectNo, TaskNo, 'work', Clock(Day, 090000T), true, '');
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Visit.Start", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Visit.Start", Request), '');
            VisitId := RunningVisitId(ResourceNo);
            Request := StopJson(VisitId, Clock(Day, 100000T));
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Visit.Stop", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Visit.Stop", Request), '');
            Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Stop", Request, 'PreconditionFailed');
            Request := CompleteJson(VisitId, '', '', 0, 'Done', '');
            Library.AssertAnswerInHelp("Message Type ori"::"Projects.Visit.Complete", Library.DispatchInLanguage(LanguageId, "Message Type ori"::"Projects.Visit.Complete", Request), '');
            Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Complete", Request, 'PreconditionFailed');
        end;
        Clear(Request);
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Start", Request, 'MissingParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Complete", Request, 'MissingParameter');
        Request.Add('resourceNo', 'X283NONE');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Start", Request, 'RecordNotFound');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Stop", Request, 'RecordNotFound');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Complete", Request, 'RecordNotFound');
        Request.Replace('resourceNo', CreateResource(OtherOwnerTok));
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Start", Request, 'PermissionDenied');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Stop", Request, 'PermissionDenied');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Complete", Request, 'PermissionDenied');
        Clear(Request);
        Request.Add('at', 'not a time');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Stop", Request, 'InvalidParameterFormat');
        Request := StartJson(ProjectNo, TaskNo, 'walk', '', false, '');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Start", Request, 'InvalidParameterFormat');
        Clear(Request);
        Request.Add('visitId', 'x');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Complete", Request, 'InvalidParameterFormat');
        Clear(Request);
        Request.Add('x283', true);
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Start", Request, 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Stop", Request, 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Complete", Request, 'UnknownParameter');
        CreateResource(UserId());
        Clear(Request);
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Start", Request, 'ConflictingIdentifiers');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Stop", Request, 'ConflictingIdentifiers');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.Complete", Request, 'ConflictingIdentifiers');
        Assert.IsFalse(Library.HelpListsCode("Message Type ori"::"Projects.Visit.Stop", 'MissingParameter'), 'Stop has no required key.');
    end;

    local procedure RunningVisitId(ResourceNo: Code[20]): Integer
    var
        Visit: Record "Proj. Field Visit ori";
    begin
        Visit.SetRange("Resource No.", ResourceNo);
        Visit.SetRange(Status, Visit.Status::Running);
        Visit.FindFirst();
        exit(Visit."Entry No.");
    end;
}
