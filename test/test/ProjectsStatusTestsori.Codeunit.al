namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Setup;
using Microsoft.Projects.TimeSheet;
using Microsoft.Sales.Customer;
using System.TestLibraries.Utilities;

/// <summary>Issue #4 native status, completion, block and unblock component tests.</summary>
codeunit 97105 "Projects Status Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";

    [Test]
    procedure Scenario_AC01_StatusPlanningQuoteOpen_UsesNativeValues()
    var
        Project: Record Job;
        Request: JsonObject;
        ChangeRequest: JsonObject;
    begin
        // Story #4, AC01 | Time: native Today modification field only | Risk: None
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        ChangeRequest.Add('projectNo', Request.GetText('projectNo'));
        ChangeRequest.Add('status', 'Planning');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", ChangeRequest), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Project.Status::Planning, Project.Status, 'Planning must persist');
        ChangeRequest.Replace('status', 'Quote');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", ChangeRequest), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Project.Status::Quote, Project.Status, 'Quote must persist');
        ChangeRequest.Replace('status', 'Open');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", ChangeRequest), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Project.Status::Open, Project.Status, 'Open must persist');
    end;

    [Test]
    procedure Scenario_AC01_BlockAndUnblock_PreservesStatus()
    var
        Project: Record Job;
        Request: JsonObject;
        ChangeRequest: JsonObject;
    begin
        // Story #4, AC01 | Time: no date dependency | Risk: None
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        ChangeRequest.Add('projectNo', Request.GetText('projectNo'));
        ChangeRequest.Add('blocked', 'All');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", ChangeRequest), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Project.Blocked::All, Project.Blocked, 'All block must persist');
        Assert.AreEqual(Project.Status::Open, Project.Status, 'Omitted status must be preserved');
        ChangeRequest.Replace('blocked', 'Posting');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", ChangeRequest), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Project.Blocked::Posting, Project.Blocked, 'Posting block must persist');
        ChangeRequest.Replace('blocked', 'None');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", ChangeRequest), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Project.Blocked::" ", Project.Blocked, 'None must unblock');
    end;

    [Test]
    procedure Scenario_PRJ20_CompleteWithUnpostedTimeSheetLine_RefusesBeforeChange()
    var
        Project: Record Job;
        TimeSheetLine: Record "Time Sheet Line";
        Request: JsonObject;
        ChangeRequest: JsonObject;
        Response: JsonObject;
    begin
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        TimeSheetLine.Init();
        TimeSheetLine."Time Sheet No." := 'TSX182';
        TimeSheetLine."Line No." := 10000;
        TimeSheetLine.Type := TimeSheetLine.Type::Job;
        TimeSheetLine."Job No." := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(TimeSheetLine."Job No."));
        TimeSheetLine.Posted := false;
        TimeSheetLine.Insert(false);
        ChangeRequest.Add('projectNo', Request.GetText('projectNo'));
        ChangeRequest.Add('status', 'Completed');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", ChangeRequest);
        TimeSheetLine.Delete(false);
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('PreconditionFailed', Response.GetText('code'), 'Open time sheet lines refuse completion');
        Assert.AreEqual('status', Response.GetText('parameter'), 'Names the status parameter');
        Assert.IsTrue(Response.GetText('nextStep').Contains('TSX182 / 10000'), 'Next step names time sheet no. and line no.');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreNotEqual(Project.Status::Completed, Project.Status, 'Status unchanged');
    end;

    [Test]
    [HandlerFunctions('CompletionMessageHandler')]
    procedure Scenario_AC01_Complete_InvokesNativeCompleteFlag()
    var
        Project: Record Job;
        Request: JsonObject;
        ChangeRequest: JsonObject;
    begin
        // Story #4, AC01 | Time: native WorkDate for default Ending Date; no WIP or ledger fixtures | Risk: None
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        ChangeRequest.Add('projectNo', Request.GetText('projectNo'));
        ChangeRequest.Add('status', 'Completed');
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", ChangeRequest), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Project.Status::Completed, Project.Status, 'Completed must persist');
        Assert.IsTrue(Project.Complete, 'Status validation must execute native completion, not only assign the enum');
        Assert.IsTrue(Project."Ending Date" >= WorkDate(), 'Native completion must set its ending date');
    end;

    [Test]
    procedure Scenario_AC01_NoStateChange_ReturnsMissingParameter()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #4, AC01 | Time: no date dependency | Risk: None
        Library.Initialize();
        Request.Add('projectNo', 'XDOESNOTEXIST');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", Request);
        Assert.AreEqual('MissingParameter', Response.GetText('code'), 'A no-op must not silently report Success');
    end;

    [Test]
    procedure Scenario_AC01_InvalidState_ReturnsFormatError()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Story #4, AC01 | Time: no date dependency | Risk: None
        Library.Initialize();
        Request.Add('projectNo', 'XDOESNOTEXIST');
        Request.Add('status', 'Released');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", Request);
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Unknown native status must fail before lookup');
    end;
    /// <summary>Proves native completion date validation returns a contract error without changing state.</summary>
    [Test]
    procedure Scenario_AC01_CompleteBeforeStartingDate_ReturnsBCErrorAndRollsBack()
    var
        Project: Record Job;
        Request: JsonObject;
        ChangeRequest: JsonObject;
        Response: JsonObject;
    begin
        // Story #4, AC01 | Time: starting date is one day after WorkDate | Risk: None
        // [GIVEN] An owned open project cannot end before its starting date.
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        Project.Get(Request.GetText('projectNo'));
        Project.Validate("Starting Date", CalcDate('<+1D>', WorkDate()));
        Project.Modify(true);
        ChangeRequest.Add('projectNo', Project."No.");
        ChangeRequest.Add('status', 'Completed');
        ChangeRequest.Add('blocked', 'All');

        // [WHEN] Native completion validates the default ending date.
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", ChangeRequest);

        // [THEN] The native validation error uses the Bifrost contract and no state change persists.
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('BusinessCentralError', Response.GetText('code'), 'Native field validation must surface as a contract error');
        Project.Get(Project."No.");
        Assert.AreEqual(Project.Status::Open, Project.Status, 'Failed completion must roll back status');
        Assert.IsFalse(Project.Complete, 'Failed completion must roll back the completion flag');
        Assert.AreEqual(0D, Project."Ending Date", 'Failed completion must preserve the ending date');
        Assert.AreEqual(Project.Blocked::" ", Project.Blocked, 'Failed status must not apply blocking');
    end;

    /// <summary>Proves invalid blocking is rejected before applying an otherwise valid status.</summary>
    [Test]
    procedure Scenario_AC01_InvalidBlocked_ReturnsFormatErrorWithoutChangingStatus()
    var
        Project: Record Job;
        Request: JsonObject;
        ChangeRequest: JsonObject;
        Response: JsonObject;
    begin
        // Story #4, AC01 | Time: no date dependency | Risk: None
        // [GIVEN] An owned open project receives a valid status and an invalid block value.
        Request := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        ChangeRequest.Add('projectNo', Request.GetText('projectNo'));
        ChangeRequest.Add('status', 'Planning');
        ChangeRequest.Add('blocked', 'Invalid');

        // [WHEN] The complete request is validated before writing.
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.SetStatus", ChangeRequest);

        // [THEN] The contract rejects the invalid value before either change persists.
        Assert.AreEqual('InvalidParameterFormat', Response.GetText('code'), 'Unknown blocking values must fail contract validation');
        Project.Get(Request.GetText('projectNo'));
        Assert.AreEqual(Project.Status::Open, Project.Status, 'Invalid blocking must not apply status');
        Assert.AreEqual(Project.Blocked::" ", Project.Blocked, 'Invalid blocking must preserve the block state');
    end;

    [Test]
    procedure G6_SetStatusErrors_DoNotNameCopyParameters()
    var
        StatusImpl: Codeunit "Proj. Status Impl ori";
        Errors: JsonArray;
        ErrorsText: Text;
    begin
        // Issue #182 AC1 item 4 (G6) | Time: none | Risk: None
        // [WHEN] The SetStatus contract declares its errors.
        Assert.IsTrue(StatusImpl.GetErrors(Errors), 'SetStatus must declare errors');

        // [THEN] Only projectNo, status and blocked are named; copy parameters are gone.
        Errors.WriteTo(ErrorsText);
        Assert.IsTrue(StrPos(ErrorsText, 'projectNo') > 0, 'Errors must name projectNo');
        Assert.AreEqual(0, StrPos(ErrorsText, 'copyTasksFrom'), 'Errors must not name copyTasksFrom');
        Assert.AreEqual(0, StrPos(ErrorsText, 'tasks'), 'Errors must not name tasks');
        Assert.AreEqual(0, StrPos(ErrorsText, 'taskNo'), 'Errors must not name taskNo');
        Assert.AreEqual(0, StrPos(ErrorsText, 'RecordNotFound'), 'Missing projects use the native BusinessCentralError, not RecordNotFound');
        Assert.IsTrue(StrPos(ErrorsText, 'BusinessCentralError') > 0, 'Errors must cover native status and blocked validation failures');
    end;

    [MessageHandler]
    procedure CompletionMessageHandler(MessageText: Text[1024])
    var
        Project: Record Job;
    begin
        Assert.IsTrue(StrPos(MessageText, Project.FieldCaption("Ending Date")) > 0, 'Native completion must report its ending date change');
    end;

    [Test]
    procedure Scenario_275_SetStatus_RequiredInputNamesCorrection()
    var
        Request: JsonObject;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] An existing project and a new block state.
        Request.Add('projectNo', Library.NewSentinelProject());
        Request.Add('blocked', 'All');
        // [WHEN] Each required field is left out, or sent with the wrong JSON type, in 1033 and 1039.
        // [THEN] The public answer names the correction and no business data changes.
        Library.AssertRequiredFieldGuidance("Message Type ori"::"Projects.Project.SetStatus", Request, 'projectNo', 20);
    end;

    [Test]
    procedure Scenario_275_SetStatusWithoutChange_NamesStatusAndBlocked()
    var
        Request: JsonObject;
        Response: JsonObject;
        Before: Text;
        LanguageId: Integer;
        PreviousLanguage: Integer;
    begin
        // Issue #275 | Time: no date dependency | Risk: None
        // [GIVEN] A request with projectNo but neither status nor blocked.
        Request.Add('projectNo', Library.NewSentinelProject());
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in Library.RefusalLanguages() do begin
            GlobalLanguage(LanguageId);
            // [WHEN] The request goes through the public dispatcher.
            Before := Library.BusinessSnapshot();
            Response := Library.DispatchPublic("Message Type ori"::"Projects.Project.SetStatus", Request);
            // [THEN] The answer names both keys with their values, and the project is unchanged.
            Assert.AreEqual('MissingParameter', Response.GetText('code'), 'The stable code must stay.');
            Assert.AreEqual('status', Response.GetText('parameter'), 'The parameter must stay.');
            Assert.AreEqual(Library.LocalizedText('Add status (Planning, Quote, Open or Completed), blocked (None, Posting or All) or both to data.', 'Bættu status (Planning, Quote, Open eða Completed), blocked (None, Posting eða All) eða hvoru tveggja við data.'), Response.GetText('nextStep'), 'The nextStep must name both keys.');
            Assert.IsTrue(Before = Library.BusinessSnapshot(), 'The refused request must not change business data.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>#296: every code and field that Project.SetStatus returns is in its help in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_296_AC1_SetStatusHelp()
    var
        Source: JsonObject;
        Request: JsonObject;
    begin
        Source := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Source), 'Success');
        Request.Add('projectNo', Source.GetText('projectNo'));
        Request.Add('status', 'Open');
        Library.AssertWritesInHelp("Message Type ori"::"Projects.Project.SetStatus", Request, Library.RequestWith(Request, 'status', '"Quote"'));
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.SetStatus", Library.RequestWithout(Request, 'status'), 'MissingParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.SetStatus", Library.RequestWith(Request, 'status', '"Released"'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.SetStatus", Library.RequestWith(Request, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Project.SetStatus", Library.RequestWith(Request, 'projectNo', '"XDOESNOTEXIST"'), 'BusinessCentralError');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.Project.SetStatus", Request, 'InvalidParameter');
        Library.AssertHelpComplete("Message Type ori"::"Projects.Project.SetStatus", '');
    end;
}
