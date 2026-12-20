namespace Origo.Bifrost.Projects.Test;

using Microsoft.Foundation.UOM;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using System.Security.User;
using System.TestLibraries.Utilities;

/// <summary>
/// #215: Projects.MyTimeSheet.Get requires a licensed caller.
/// Kept in its own codeunit (clarify answer 5) so it does not collide with sibling guard PRs that edit TS Self Service Tests.
/// </summary>
codeunit 97136 "TS My Get Licence Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Library: Codeunit "Projects Test Library ori";
        Assert: Codeunit "Library Assert";
        OtherApproverTok: Label 'XAPPR38', Locked = true;

    /// <summary>#215 AC2: an unlicensed direct call is refused with the licence error and nothing is written or produced.</summary>
    [Test]
    procedure AC02_MyGet_UnlicensedDirectCall_RefusedWritesNothing()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Header: Record "Time Sheet Header";
        Line: Record "Time Sheet Line";
        Request: JsonObject;
        Response: JsonObject;
        HeaderCount: Integer;
        LineCount: Integer;
        StartDate: Date;
        OwnNo: Code[20];
    begin
        // [GIVEN] An own sheet that the licensed path would list
        StartDate := UniqueWeek();
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), StartDate, UserId(), OtherApproverTok);
        CreateLine(OwnNo, 10000);
        HeaderCount := Header.Count();
        LineCount := Line.Count();
        Request.Add('from', Format(StartDate, 0, 9));
        Request.Add('to', Format(StartDate + 6, 0, 9));
        Commit(); // the refusal rolls back the failed call only, not the fixture
        // [WHEN] The Impl is called directly on an argument that did not come through Message Task
        asserterror ExecuteDirect(TempArgument, Request);
        // [THEN] The licence error is raised, no sheet or line changed and no response was produced
        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
        Assert.AreEqual(HeaderCount, Header.Count(), 'No sheet header is written.');
        Assert.AreEqual(LineCount, Line.Count(), 'No sheet line is written.');
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual(0, Response.Keys().Count(), 'No response is produced.');
    end;

    /// <summary>#215 AC3: Projects.MyTimeSheet.Get succeeds through the dispatcher and lists the own sheet.</summary>
    [Test]
    procedure AC03_MyGet_ThroughDispatcher_Succeeds()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        StartDate: Date;
        OwnNo: Code[20];
    begin
        StartDate := UniqueWeek();
        OwnNo := CreateSheet(CreateResource(UserId(), OtherApproverTok), StartDate, UserId(), OtherApproverTok);
        CreateLine(OwnNo, 10000);
        Request.Add('from', Format(StartDate, 0, 9));
        Request.Add('to', Format(StartDate + 6, 0, 9));
        // The licensed flag is set only on the dispatcher route (Message Task ori).
        PrepareArgument(TempArgument, Request);
        Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
        Assert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'The dispatcher call should succeed: ' + FullResponse(TempArgument));
        Assert.IsTrue(ReadText(TempArgument.GetResponseJson(), 'timeSheets').Contains(OwnNo), 'The own sheet is listed.');
    end;

    local procedure PrepareArgument(var TempArgument: Record "Message Argument ori" temporary; RequestJson: JsonObject)
    begin
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.MyTimeSheet.Get";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(RequestJson);
    end;

    local procedure ExecuteDirect(var TempArgument: Record "Message Argument ori" temporary; RequestJson: JsonObject)
    var
        MsgInterface: Interface "Msg Interface ori";
    begin
        PrepareArgument(TempArgument, RequestJson);
        MsgInterface := TempArgument.GetMessageTypeInterface();
        MsgInterface.ExecuteBifrostTask(TempArgument);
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
        // A far-future week nobody else uses, so list assertions are not disturbed by demo data.
        exit(DMY2Date(5, 1, 2099) + 7 * Random(2000));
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
        // Direct assignment: the simulated approver does not exist as a BC user.
        Resource."Time Sheet Owner User ID" := CopyStr(UpperCase(Owner), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
        Resource."Time Sheet Approver User ID" := CopyStr(UpperCase(Approver), 1, MaxStrLen(Resource."Time Sheet Approver User ID"));
        Resource.Modify(true);
        exit(Resource."No.");
    end;

    local procedure EnsureUserSetup()
    var
        UserSetup: Record "User Setup";
    begin
        // Keep the caller a non-admin, as in TS Self Service Tests.
        if not UserSetup.Get(UserId()) then begin
            UserSetup.Init();
            UserSetup.Validate("User ID", CopyStr(UserId(), 1, MaxStrLen(UserSetup."User ID")));
            UserSetup.Insert(true);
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
        exit(Header."No.");
    end;

    local procedure CreateLine(SheetNo: Code[20]; LineNo: Integer)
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
        Line.Status := Line.Status::Open;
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
}
