namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Globalization;
using System.TestLibraries.Utilities;

/// <summary>Projects #49: caller isolation, typed selection, daily hours, paging and localized help.</summary>
codeunit 97164 "TS Sheet Get Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    /// <summary>Issue #222 AC2: an unlicensed direct call refuses before reading or changing data in English.</summary>
    [Test]
    procedure Issue222_AC02_DirectUnlicensed1033()
    begin
        // Story #222, AC2 | Time: fixed 2099 fixture; Today/WorkDate ignored | Risk: None
        AssertUnlicensedRefusal(1033, 'This operation requires a valid license.');
    end;

    /// <summary>Issue #222 AC2: the same refusal uses Foundation's Icelandic licence error.</summary>
    [Test]
    procedure Issue222_AC02_DirectUnlicensed1039()
    begin
        // Story #222, AC2 | Time: fixed 2099 fixture; Today/WorkDate ignored | Risk: None
        AssertUnlicensedRefusal(1039, 'Þessi aðgerð krefst gilds leyfis.');
    end;

    /// <summary>Owners read the header, all line statuses and daily hours in English.</summary>
    [Test]
    procedure AC01_OwnerRead_1033()
    begin
        AssertOwnerRead(1033);
    end;

    /// <summary>Icelandic calls retain stable machine-readable status names.</summary>
    [Test]
    procedure AC01_OwnerRead_1039()
    begin
        AssertOwnerRead(1039);
    end;

    /// <summary>The approver can read a sheet belonging to another employee.</summary>
    [Test]
    procedure AC02_ApproverRead()
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] Another employee owns a sheet addressed to the caller.
        CreateSheet(Header, NewResource(), 'XOTHER', UserId(), 20990105D);
        Request.Add('timeSheetNo', Header."No.");
        // [WHEN] The approver reads it.
        Response := Execute(Request);
        // [THEN] Header data is available, including an empty line list.
        Assert.AreEqual('Success', Response.GetText('status'), 'Approver has access.');
        Assert.AreEqual(0, FirstSheet(Response).GetArray('lines').Count(), 'Empty sheet has no lines.');
    end;

    /// <summary>Unrelated callers receive no sheet data in English.</summary>
    [Test]
    procedure AC02_ForeignSheet_1033()
    begin
        AssertForeignSheet(1033);
    end;

    /// <summary>Unrelated callers receive no sheet data in Icelandic.</summary>
    [Test]
    procedure AC02_ForeignSheet_1039()
    begin
        AssertForeignSheet(1039);
    end;

    /// <summary>Blank owner and approver never grant access.</summary>
    [Test]
    procedure AC02_BlankAssignments_Denied()
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
    begin
        CreateSheet(Header, NewResource(), '', '', 20990105D);
        Request.Add('timeSheetNo', Header."No.");
        AssertRefusal(Request, 'PermissionDenied');
    end;

    /// <summary>Resource-and-date selection enforces the same authorization as number selection.</summary>
    [Test]
    procedure AC02_ForeignResourceDate_Denied()
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
    begin
        CreateSheet(Header, NewResource(), 'XOTHER', 'XAPPROVER', 20990105D);
        Request.Add('resourceNo', Header."Resource No.");
        Request.Add('date', '2099-01-05');
        AssertRefusal(Request, 'PermissionDenied');
    end;

    /// <summary>An explicitly foreign resource list is refused.</summary>
    [Test]
    procedure AC02_ForeignResourceList_Denied()
    var
        Resource: Record Resource;
        Request: JsonObject;
    begin
        Resource.Get(NewResource());
        Resource."Time Sheet Owner User ID" := 'XOTHER';
        Resource.Modify();
        Request.Add('resourceNo', Resource."No.");
        AssertRefusal(Request, 'PermissionDenied');
    end;

    /// <summary>List calls from a caller with no resource or sheet mapping fail closed.</summary>
    [Test]
    procedure AC02_UnmappedCaller_Denied()
    var
        Resource: Record Resource;
        Header: Record "Time Sheet Header";
        Request: JsonObject;
    begin
        // [GIVEN] Isolate this test session from any demo mappings; test isolation restores them.
        Resource.SetRange("Time Sheet Owner User ID", UpperCase(UserId()));
        Resource.ModifyAll("Time Sheet Owner User ID", 'XOTHER');
        Resource.Reset();
        Resource.SetRange("Time Sheet Approver User ID", UpperCase(UserId()));
        Resource.ModifyAll("Time Sheet Approver User ID", 'XOTHER');
        Header.SetRange("Owner User ID", UpperCase(UserId()));
        Header.ModifyAll("Owner User ID", 'XOTHER');
        Header.Reset();
        Header.SetRange("Approver User ID", UpperCase(UserId()));
        Header.ModifyAll("Approver User ID", 'XOTHER');
        // [WHEN/THEN] An unfiltered read is refused without data.
        AssertRefusal(Request, 'PermissionDenied');
    end;

    /// <summary>The starting and ending dates both select the same sheet.</summary>
    [Test]
    procedure AC01_ResourceDate_InclusiveBoundaries()
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreateSheet(Header, NewResource(), UserId(), 'XAPPROVER', 20990105D);
        Request.Add('resourceNo', Header."Resource No.");
        Request.Add('date', '2099-01-05');
        Response := Execute(Request);
        Assert.AreEqual(Header."No.", FirstSheet(Response).GetText('timeSheetNo'), 'First day is included.');
        Request.Replace('date', '2099-01-11');
        Response := Execute(Request);
        Assert.AreEqual(Header."No.", FirstSheet(Response).GetText('timeSheetNo'), 'Last day is included.');
        Request.Replace('date', '2099-01-12');
        AssertRefusal(Request, 'RecordNotFound');
    end;

    /// <summary>Paging counts only authorized sheets, includes owner and approver, and has no duplicates.</summary>
    [Test]
    procedure AC03_Paging_ExcludesForeignSheets()
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Response: JsonObject;
        ResourceNo: Code[20];
        FirstNo: Text;
    begin
        ResourceNo := NewResource();
        CreateSheet(Header, ResourceNo, UserId(), 'XOTHER', 20990105D);
        CreateSheet(Header, ResourceNo, 'XOTHER', UserId(), 20990112D);
        CreateSheet(Header, ResourceNo, 'XOTHER', 'XAPPROVER', 20990119D);
        Request.Add('resourceNo', ResourceNo);
        Request.Add('take', 1);
        Response := Execute(Request);
        Assert.IsTrue(Response.GetBoolean('hasMore'), 'Second authorized sheet remains.');
        FirstNo := FirstSheet(Response).GetText('timeSheetNo');
        Request.Add('skip', 1);
        Response := Execute(Request);
        Assert.IsFalse(Response.GetBoolean('hasMore'), 'Foreign sheet does not count.');
        Assert.AreNotEqual(FirstNo, FirstSheet(Response).GetText('timeSheetNo'), 'No duplicate across pages.');
        Request.Replace('skip', 2);
        Response := Execute(Request);
        Assert.AreEqual(0, Response.GetArray('timeSheets').Count(), 'Offset at end is empty.');
        Assert.IsFalse(Response.GetBoolean('hasMore'), 'No next page.');
    end;

    /// <summary>Overlap filters include boundary dates and retain all days on a selected sheet.</summary>
    [Test]
    procedure AC03_OverlapRange_KeepsAllHours()
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Response: JsonObject;
        Line: JsonToken;
    begin
        CreateSheet(Header, NewResource(), UserId(), 'XOTHER', 20990105D);
        CreateLine(Header, "Time Sheet Status"::Submitted, 0);
        Request.Add('resourceNo', Header."Resource No.");
        Request.Add('from', '2099-01-11');
        Request.Add('to', '2099-01-11');
        Response := Execute(Request);
        FirstSheet(Response).GetArray('lines').Get(0, Line);
        Assert.AreEqual(3.5, Line.AsObject().GetDecimal('totalHours'), 'Hours on the first day are retained.');
        Request.Replace('from', '2099-01-12');
        Request.Replace('to', '2099-01-12');
        Response := Execute(Request);
        Assert.AreEqual(0, Response.GetArray('timeSheets').Count(), 'Next day no longer overlaps.');
    end;

    /// <summary>Mapped resources without sheets return a successful empty list.</summary>
    [Test]
    procedure AC03_EmptyResource_Success()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request.Add('resourceNo', NewResource());
        Request.Add('take', 100);
        Request.Add('skip', 2147483647);
        Response := Execute(Request);
        Assert.AreEqual('Success', Response.GetText('status'), 'Empty mapped scope succeeds.');
        Assert.AreEqual(0, Response.GetArray('timeSheets').Count(), 'No sheets.');
        Assert.IsFalse(Response.GetBoolean('hasMore'), 'No more sheets.');
    end;

    /// <summary>Malformed scalar, null and compound values fail with typed errors.</summary>
    [Test]
    procedure AC04_InvalidValues_Refused()
    begin
        AssertJsonError('{"take":0}', 'InvalidParameterFormat');
        AssertJsonError('{"take":101}', 'InvalidParameterFormat');
        AssertJsonError('{"take":1.5}', 'InvalidParameterFormat');
        AssertJsonError('{"take":"1"}', 'InvalidParameterFormat');
        AssertJsonError('{"take":true}', 'InvalidParameterFormat');
        AssertJsonError('{"skip":-1}', 'InvalidParameterFormat');
        AssertJsonError('{"skip":2147483648}', 'InvalidParameterFormat');
        AssertJsonError('{"resourceNo":null}', 'InvalidParameterFormat');
        AssertJsonError('{"resourceNo":{}}', 'InvalidParameterFormat');
        AssertJsonError('{"resourceNo":[]}', 'InvalidParameterFormat');
        AssertJsonError('{"resourceNo":" "}', 'InvalidParameterFormat');
        AssertJsonError('{"timeSheetNo":"123456789012345678901"}', 'InvalidParameterFormat');
        AssertJsonError('{"date":"2099-99-99"}', 'InvalidParameterFormat');
        AssertJsonError('{"from":"2099-01-06","to":"2099-01-05"}', 'InvalidParameter');
    end;

    /// <summary>Missing, conflicting and unknown selectors have actionable refusals.</summary>
    [Test]
    procedure AC04_InvalidSelectors_Refused()
    begin
        AssertJsonError('{"date":"2099-01-05"}', 'MissingParameter');
        AssertJsonError('{"from":"2099-01-05"}', 'MissingParameter');
        AssertJsonError('{"timeSheetNo":"X49","take":1}', 'ConflictingIdentifiers');
        AssertJsonError('{"resourceNo":"X49","date":"2099-01-05","skip":0}', 'ConflictingIdentifiers');
        AssertJsonError('{"userId":"XOTHER"}', 'UnknownParameter');
        AssertJsonError('{"timeSheetNo":"X49-NONEXISTENT"}', 'RecordNotFound');
        AssertJsonError('{"resourceNo":"X49-NONEXISTENT"}', 'RecordNotFound');
    end;

    /// <summary>The public contract is complete and translated into both supported locales.</summary>
    [Test]
    procedure AC04_AC05_BilingualContract_ThreePartName()
    var
        Impl: Codeunit "TS Sheet Get Impl ori";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        EnglishDescription: Text;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        EnglishDescription := Impl.GetDescription();
        Assert.IsTrue(ContractMgt.GetContract("Message Type ori"::"Projects.TimeSheet.Get", Contract), 'English contract exists.');
        Assert.IsTrue(Contract.Contains('parameters'), 'Parameters are documented.');
        Clear(Contract);
        GlobalLanguage(1039);
        Assert.IsTrue(ContractMgt.GetContract("Message Type ori"::"Projects.TimeSheet.Get", Contract), 'Icelandic contract exists.');
        Assert.AreNotEqual(EnglishDescription, Impl.GetDescription(), 'Description is translated.');
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual(3, 'Projects.TimeSheet.Get'.Split('.').Count(), 'Exactly three name parts.');
    end;

    local procedure AssertOwnerRead(LanguageId: Integer)
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        Response: JsonObject;
        Sheet: JsonObject;
        Line: JsonToken;
        Day: JsonToken;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] An owned sheet contains each native line status and fractional hours.
        CreateSheet(Header, NewResource(), UserId(), 'XOTHER', 20990105D);
        CreateLine(Header, "Time Sheet Status"::Open, 0);
        CreateLine(Header, "Time Sheet Status"::Submitted, 1);
        CreateLine(Header, "Time Sheet Status"::Rejected, 2);
        CreateLine(Header, "Time Sheet Status"::Approved, 3);
        Request.Add('timeSheetNo', Header."No.");
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [WHEN] Read through the licensed dispatcher (issue #222 AC3/AC4).
        Response := Execute(Request);
        GlobalLanguage(PreviousLanguage);
        // [THEN] All header, line and day values survive, without writes.
        Sheet := FirstSheet(Response);
        Assert.AreEqual(Header."Resource No.", Sheet.GetText('resourceNo'), 'Resource identity.');
        Assert.AreEqual(4, Sheet.GetArray('lines').Count(), 'All statuses included.');
        Sheet.GetArray('lines').Get(0, Line);
        Assert.AreEqual('Open', Line.AsObject().GetText('status'), 'Stable status name.');
        Assert.AreEqual(3.5, Line.AsObject().GetDecimal('totalHours'), 'Fractional total.');
        Line.AsObject().GetArray('days').Get(0, Day);
        Assert.AreEqual('2099-01-05', Day.AsObject().GetText('date'), 'ISO date.');
        Assert.AreEqual(3.5, Day.AsObject().GetDecimal('hours'), 'Daily hours.');
        Assert.AreEqual('Open', Day.AsObject().GetText('status'), 'Daily status.');
        Sheet.GetArray('lines').Get(1, Line);
        Assert.AreEqual('Submitted', Line.AsObject().GetText('status'), 'Submitted lines included.');
        Sheet.GetArray('lines').Get(2, Line);
        Assert.AreEqual('Rejected', Line.AsObject().GetText('status'), 'Rejected lines included.');
        Sheet.GetArray('lines').Get(3, Line);
        Assert.AreEqual('Approved', Line.AsObject().GetText('status'), 'Approved lines included.');
        Assert.IsFalse(Response.GetBoolean('hasMore'), 'Single result never paged.');
    end;

    local procedure AssertForeignSheet(LanguageId: Integer)
    var
        Header: Record "Time Sheet Header";
        Request: JsonObject;
        PreviousLanguage: Integer;
    begin
        CreateSheet(Header, NewResource(), 'XOTHER', 'XAPPROVER', 20990105D);
        CreateLine(Header, "Time Sheet Status"::Open, 0);
        Request.Add('timeSheetNo', Header."No.");
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        AssertRefusal(Request, 'PermissionDenied');
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertJsonError(RequestText: Text; ExpectedCode: Text)
    var
        Request: JsonObject;
    begin
        Request.ReadFrom(RequestText);
        AssertRefusal(Request, ExpectedCode);
    end;

    local procedure AssertRefusal(Request: JsonObject; ExpectedCode: Text)
    var
        Response: JsonObject;
        ResponseText: Text;
    begin
        Response := Execute(Request);
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Error', Response.GetText('status'), ResponseText);
        Assert.AreEqual(ExpectedCode, Response.GetText('code'), ResponseText);
        Assert.AreNotEqual('', Response.GetText('nextStep'), 'Refusal gives a next step.');
        Assert.IsFalse(Response.Contains('timeSheets'), 'No sheet data on refusal.');
    end;

    local procedure FirstSheet(Response: JsonObject): JsonObject
    var
        Sheet: JsonToken;
    begin
        Assert.AreEqual('Success', Response.GetText('status'), 'Read succeeds.');
        Assert.AreEqual(1, Response.GetArray('timeSheets').Count(), 'Exactly one sheet.');
        Response.GetArray('timeSheets').Get(0, Sheet);
        exit(Sheet.AsObject());
    end;

    local procedure Execute(Request: JsonObject): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        RequestText: Text;
        ResponseText: Text;
        ContentType: Text[100];
        Response: JsonObject;
        TaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.TimeSheet.Get", "Message Version ori"::"1.0", '', 'XGET222', 'application/json', RequestContent, TaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
        exit(Response);
    end;

    local procedure AssertUnlicensedRefusal(LanguageId: Integer; ExpectedError: Text)
    var
        Resource: Record Resource;
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "TS Sheet Get Impl ori";
        Request: JsonObject;
        Sentinel: JsonObject;
        Response: JsonObject;
        ResourceNo: Code[20];
        SheetNo: Code[20];
        PreviousLanguage: Integer;
        ActualError: Text;
    begin
        // [GIVEN] A valid owned sheet and a response that must survive refusal unchanged.
        ResourceNo := NewResource();
        CreateSheet(Header, ResourceNo, UserId(), 'XOTHER', 20990105D);
        SheetNo := Header."No.";
        CreateLine(Header, "Time Sheet Status"::Open, 0);
        Request.Add('timeSheetNo', SheetNo);
        Sentinel.Add('sentinel', 'XGET222');
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.TimeSheet.Get";
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        TempArgument.SetResponseJson(Sentinel);
        // asserterror rolls back the current transaction; keep the owned baseline outside it.
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [WHEN] Bypass Dispatcher without marking the temporary argument licensed.
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        ActualError := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
        // [THEN] The exact Foundation error precedes response projection and business reads.
        Assert.AreEqual(ExpectedError, ActualError, 'Unlicensed direct calls must fail at the caller guard.');
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual(1, Response.Keys().Count(), 'The sentinel response is unchanged.');
        Assert.AreEqual('XGET222', Response.GetText('sentinel'), 'No time sheet payload replaces the sentinel.');
        Resource.SetRange("No.", ResourceNo);
        Assert.RecordCount(Resource, 1);
        Resource.FindFirst();
        Assert.AreEqual(UpperCase(UserId()), Resource."Time Sheet Owner User ID", 'Resource owner unchanged.');
        Header.SetRange("No.", SheetNo);
        Assert.RecordCount(Header, 1);
        Header.FindFirst();
        Assert.AreEqual(ResourceNo, Header."Resource No.", 'Sheet resource unchanged.');
        Assert.AreEqual(UpperCase(UserId()), Header."Owner User ID", 'Sheet owner unchanged.');
        Assert.AreEqual('XOTHER', Header."Approver User ID", 'Sheet approver unchanged.');
        Assert.AreEqual(20990105D, Header."Starting Date", 'Starting date unchanged.');
        Assert.AreEqual(20990111D, Header."Ending Date", 'Ending date unchanged.');
        Line.SetRange("Time Sheet No.", SheetNo);
        Assert.RecordCount(Line, 1);
        Line.FindFirst();
        Assert.AreEqual(10000, Line."Line No.", 'Line identity unchanged.');
        Assert.AreEqual(Line.Type::Resource, Line.Type, 'Line type unchanged.');
        Assert.AreEqual("Time Sheet Status"::Open, Line.Status, 'Line status unchanged.');
        Assert.AreEqual('X49 read fixture', Line.Description, 'Line description unchanged.');
        Detail.SetRange("Time Sheet No.", SheetNo);
        Assert.RecordCount(Detail, 1);
        Detail.FindFirst();
        Assert.AreEqual(10000, Detail."Time Sheet Line No.", 'Detail line unchanged.');
        Assert.AreEqual(20990105D, Detail.Date, 'Detail date unchanged.');
        Assert.AreEqual(3.5, Detail.Quantity, 'Detail hours unchanged.');
        Assert.AreEqual("Time Sheet Status"::Open, Detail.Status, 'Detail status unchanged.');
        Detail.DeleteAll(false);
        Line.DeleteAll(false);
        Header.DeleteAll(false);
        Resource.DeleteAll(false);
        Commit();
    end;

    local procedure NewResource(): Code[20]
    var
        Resource: Record Resource;
    begin
        Resource."No." := CopyStr('X49' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20);
        Resource."Time Sheet Owner User ID" := CopyStr(UpperCase(UserId()), 1, 50);
        Resource.Insert(false);
        exit(Resource."No.");
    end;

    local procedure CreateSheet(var Header: Record "Time Sheet Header"; ResourceNo: Code[20]; Owner: Text; Approver: Text; StartDate: Date)
    begin
        Clear(Header);
        Header."No." := CopyStr('X49' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20);
        Header."Resource No." := ResourceNo;
        Header."Owner User ID" := CopyStr(UpperCase(Owner), 1, 50);
        Header."Approver User ID" := CopyStr(UpperCase(Approver), 1, 50);
        Header."Starting Date" := StartDate;
        Header."Ending Date" := StartDate + 6;
        Header.Insert(false);
    end;

    local procedure CreateLine(Header: Record "Time Sheet Header"; Status: Enum "Time Sheet Status"; Index: Integer)
    var
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
    begin
        Line."Time Sheet No." := Header."No.";
        Line."Line No." := (Index + 1) * 10000;
        Line.Type := Line.Type::Resource;
        Line.Status := Status;
        Line.Description := 'X49 read fixture';
        Line.Insert(false);
        Detail."Time Sheet No." := Line."Time Sheet No.";
        Detail."Time Sheet Line No." := Line."Line No.";
        Detail.Date := Header."Starting Date";
        Detail.Quantity := 3.5;
        Detail.Status := Status;
        Detail.Insert(false);
    end;

    /// <summary>#305 AC2/AC3: the TimeSheet.Get help lists every field and code, each code once.</summary>
    [Test]
    procedure Issue305_AC3_SheetGet_AnswersAreInHelp()
    var
        Header: Record "Time Sheet Header";
        Library: Codeunit "Projects Test Library ori";
        Request: JsonObject;
        SelectorRequest: JsonObject;
    begin
        CreateSheet(Header, NewResource(), UserId(), 'XOTHER', 20990105D);
        CreateLine(Header, "Time Sheet Status"::Open, 0);
        Request.Add('timeSheetNo', Header."No.");
        Library.AssertErrorHelpOncePerCode("Message Type ori"::"Projects.TimeSheet.Get");
        Library.AssertCallInHelp("Message Type ori"::"Projects.TimeSheet.Get", Request, '');
        // Without a selector the type returns every sheet of the caller; date needs resourceNo.
        SelectorRequest.Add('date', '2099-01-05');
        SelectorRequest.Add('resourceNo', Header."Resource No.");
        Library.AssertSharedRefusalsInHelp("Message Type ori"::"Projects.TimeSheet.Get", SelectorRequest, 'resourceNo');
        SelectorRequest.Add('take', 1);
        Library.AssertCallInHelp("Message Type ori"::"Projects.TimeSheet.Get", SelectorRequest, 'ConflictingIdentifiers');
        Header."Owner User ID" := 'XOTHER';
        Header.Modify(false);
        Library.AssertCallInHelp("Message Type ori"::"Projects.TimeSheet.Get", Request, 'PermissionDenied');
        Request.Replace('timeSheetNo', 'X-NOT-FOUND');
        Library.AssertCallInHelp("Message Type ori"::"Projects.TimeSheet.Get", Request, 'RecordNotFound');
    end;
}
