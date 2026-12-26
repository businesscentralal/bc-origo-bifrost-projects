namespace Origo.Bifrost.Projects.Test;

using Microsoft.Foundation.Period;
using Microsoft.Foundation.UOM;
using Microsoft.HumanResources.Absence;
using Microsoft.HumanResources.Employee;
using Microsoft.HumanResources.Setup;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Security.User;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>No-permission path of Projects.Absence.Register.</summary>
codeunit 97139 "TS Absence Reg Perm Tests"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Library: Codeunit "Projects Test Library ori";
        Assert: Codeunit "Library Assert";
        LibraryLowerPermissions: Codeunit "Library - Lower Permissions";

    [Test]
    procedure Absence_WithoutTimeSheetWrite_IsDisabledAndUnlicensedRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        AbsenceImpl: Codeunit "TS Absence Reg Impl ori";
        Request: JsonObject;
    begin
        // [GIVEN] a caller whose permissions do not include writing time sheets
        LibraryLowerPermissions.SetCustomerView();
        Assert.IsFalse(Header.WritePermission(), 'The lowered caller must not write time sheet headers.');

        // [WHEN] the type is asked whether it is enabled and is executed
        Assert.IsFalse(AbsenceImpl.IsEnabled(), 'The type must be disabled without write permission.');
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.Absence.Register";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        Request.Add('timeSheetNo', 'TS-NONE');
        Request.Add('causeOfAbsenceCode', 'VAC');
        TempArgument.SetRequestJson(Request);
        // [THEN] the unlicensed direct call is refused with the licence error first (#214; the dispatcher cannot run with the lowered set)
        asserterror AbsenceImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
    end;

    /// <summary>#273: a licensed caller who reads but cannot write time sheets gets PermissionDenied in English.</summary>
    [Test]
    procedure Absence_ReadOnlyCaller_PermissionDenied_English()
    begin
        AssertReadOnlyCallerDenied(1033, 'The caller cannot write time sheets.', 'Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets.');
    end;

    /// <summary>#273: a licensed caller who reads but cannot write time sheets gets PermissionDenied in Icelandic.</summary>
    [Test]
    procedure Absence_ReadOnlyCaller_PermissionDenied_Icelandic()
    begin
        AssertReadOnlyCallerDenied(1039, 'Kallandinn getur ekki skrifað tímaskýrslur.', 'Úthlutaðu heimildasamstæðunum BIFROST Full ori og PROJ TS ADMIN ori.');
    end;

    local procedure AssertReadOnlyCallerDenied(LanguageId: Integer; ExpectedMessage: Text; ExpectedNextStep: Text)
    var
        Detail: Record "Time Sheet Detail";
        EmployeeAbsence: Record "Employee Absence";
        Line: Record "Time Sheet Line";
        PermissionsMock: Codeunit "Permissions Mock";
        Request: JsonObject;
        Response: JsonObject;
        EmployeeNo: Code[20];
        SheetNo: Code[20];
        AbsenceCount: Integer;
        DetailCount: Integer;
        LineCount: Integer;
        SuccessKey: Text;
    begin
        // [GIVEN] the Time Sheets domain, an open sheet of an employee-linked resource and a request that would write
        PermissionsMock.Start();
        PermissionsMock.Assign('SUPER');
        SeedSheet(SheetNo, EmployeeNo, Request);
        Line.SetRange("Time Sheet No.", SheetNo);
        Detail.SetRange("Time Sheet No.", SheetNo);
        EmployeeAbsence.SetRange("Employee No.", EmployeeNo);
        LineCount := Line.Count();
        DetailCount := Detail.Count();
        AbsenceCount := EmployeeAbsence.Count();

        // [GIVEN] a caller with Foundation read access and every native read, but no time-sheet line or detail write
        PermissionsMock.ClearAssignments();
        PermissionsMock.Assign('BIFROST Read ori');
        PermissionsMock.Assign('TSReadNoWrite ori');
        // The queue runs only with Foundation's dispatch set (#193); it grants no time sheet line or detail write.
        PermissionsMock.Assign('BIFROST API ori');
        Assert.IsTrue(Line.ReadPermission(), 'The caller must read time sheet lines.');
        Assert.IsTrue(Detail.ReadPermission(), 'The caller must read time sheet details.');
        Assert.IsFalse(Line.WritePermission(), 'The caller must not write time sheet lines.');
        Assert.IsFalse(Detail.WritePermission(), 'The caller must not write time sheet details.');

        // [WHEN] the request is sent through the public dispatcher
        Response := Dispatch(Request, LanguageId);

        // [THEN] the refusal is typed, localized and actionable, and returns no business data
        PermissionsMock.ClearAssignments();
        PermissionsMock.Assign('SUPER');
        Assert.AreEqual('Error', Response.GetText('status'), 'The call must be refused.');
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'Refusal code.');
        Assert.AreEqual(ExpectedMessage, Response.GetText('error'), 'Localized refusal.');
        Assert.AreEqual(ExpectedNextStep, Response.GetText('nextStep'), 'Localized next step.');
        foreach SuccessKey in SuccessKeys() do
            Assert.IsFalse(Response.Contains(SuccessKey), 'The refusal must not return ' + SuccessKey + '.');

        // [THEN] nothing was written
        Assert.AreEqual(LineCount, Line.Count(), 'No time sheet line is written.');
        Assert.AreEqual(DetailCount, Detail.Count(), 'No time sheet detail is written.');
        Assert.AreEqual(AbsenceCount, EmployeeAbsence.Count(), 'No employee absence is written.');

        // [THEN] the same request succeeds for a permitted caller, so only the missing rights caused the refusal
        Response := Dispatch(Request, LanguageId);
        Assert.AreEqual('Success', Response.GetText('status'), 'The permitted caller must register the absence.');
        Assert.AreEqual(LineCount + 1, Line.Count(), 'The permitted caller writes the line.');
        PermissionsMock.Stop();
    end;

    local procedure Dispatch(Request: JsonObject; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        RequestText: Text;
        ResponseText: Text;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.Absence.Register", "Message Version ori"::"1.0", '', 'XABSPERM273', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure SuccessKeys() Keys: List of [Text]
    begin
        Keys.Add('timeSheetNo');
        Keys.Add('lineNo');
        Keys.Add('causeOfAbsenceCode');
        Keys.Add('resourceNo');
        Keys.Add('hours');
        Keys.Add('warnings');
    end;

    local procedure SeedSheet(var SheetNo: Code[20]; var EmployeeNo: Code[20]; var Request: JsonObject)
    var
        AccountingPeriod: Record "Accounting Period";
        Cause: Record "Cause of Absence";
        Employee: Record Employee;
        Header: Record "Time Sheet Header";
        HumanResourcesSetup: Record "Human Resources Setup";
        HumanResourceUnitOfMeasure: Record "Human Resource Unit of Measure";
        ProjectsSetup: Record "Projects Setup ori";
        Resource: Record Resource;
        UnitOfMeasure: Record "Unit of Measure";
        UserSetup: Record "User Setup";
        LibraryResource: Codeunit "Library - Resource";
        LibraryTimeSheet: Codeunit "Library - Time Sheet";
        Hour: JsonObject;
        Hours: JsonArray;
    begin
        ProjectsSetup.InsertIfNotExists();
        ProjectsSetup.Get();
        ProjectsSetup."Time Sheets" := true;
        ProjectsSetup.Modify(true);

        if not UserSetup.Get(UserId()) then begin
            UserSetup.Init();
            UserSetup.Validate("User ID", CopyStr(UserId(), 1, MaxStrLen(UserSetup."User ID")));
            UserSetup.Insert(true);
        end;
        if not HumanResourcesSetup.Get() then begin
            HumanResourcesSetup.Init();
            HumanResourcesSetup.Insert();
        end;
        if HumanResourcesSetup."Base Unit of Measure" = '' then begin
            LibraryTimeSheet.CreateHRUnitOfMeasure(HumanResourceUnitOfMeasure, 1);
            HumanResourcesSetup."Base Unit of Measure" := HumanResourceUnitOfMeasure.Code;
            HumanResourcesSetup.Modify();
        end;
        AccountingPeriod.SetFilter("Starting Date", '<=%1', WorkDate());
        if AccountingPeriod.IsEmpty() then begin
            AccountingPeriod.Init();
            AccountingPeriod."Starting Date" := CalcDate('<-CY>', WorkDate());
            AccountingPeriod."New Fiscal Year" := true;
            AccountingPeriod.Insert(false);
        end;

        LibraryResource.CreateResourceNew(Resource);
        Resource.Validate(Type, Resource.Type::Person);
        if not UnitOfMeasure.Get('HOUR') then begin
            UnitOfMeasure.Init();
            UnitOfMeasure.Code := 'HOUR';
            UnitOfMeasure.Insert(true);
        end;
        if Resource."Base Unit of Measure" <> UnitOfMeasure.Code then
            Resource.Validate("Base Unit of Measure", UnitOfMeasure.Code);
        Resource.Validate("Use Time Sheet", true);
        Resource."Time Sheet Owner User ID" := CopyStr(UserId(), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
        Resource."Time Sheet Approver User ID" := Resource."Time Sheet Owner User ID";
        Resource.Modify(true);

        Employee.Init();
        Employee."No." := CopyStr('E' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Employee."No."));
        Employee."Resource No." := Resource."No.";
        Employee.Insert(false);
        EmployeeNo := Employee."No.";

        Header.Init();
        Header."No." := CopyStr('P273' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Header."No."));
        Header."Resource No." := Resource."No.";
        Header."Starting Date" := WorkDate();
        Header."Ending Date" := WorkDate() + 6;
        Header."Owner User ID" := Resource."Time Sheet Owner User ID";
        Header."Approver User ID" := Resource."Time Sheet Owner User ID";
        Header.Insert(false);
        SheetNo := Header."No.";

        LibraryTimeSheet.CreateCauseOfAbsence(Cause);
        Hour.Add('date', Format(WorkDate(), 0, 9));
        Hour.Add('quantity', 4);
        Hours.Add(Hour);
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('causeOfAbsenceCode', Cause.Code);
        Request.Add('hours', Hours);
    end;
}
