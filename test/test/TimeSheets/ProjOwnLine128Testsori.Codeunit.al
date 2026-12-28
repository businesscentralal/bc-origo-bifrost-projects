namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.Project.Job;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Issue #128: own-line billing, zero-total deletion, compatible keys and project-comment guidance.</summary>
codeunit 97132 "Proj. Own Line 128 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Fixture: Codeunit "TS Self Service Fixture ori";
        DayNextEnTok: Label 'Use dates inside the time sheet period and hours from 0 to 24.', Locked = true;
        DayNextIsTok: Label 'Notaðu dagsetningar innan tímabils tímaskýrslunnar og stundir frá 0 til 24.', Locked = true;

    [Test]
    procedure AC01_NewLine_ChargeableFalse()
    var
        Line: Record "Time Sheet Line";
        Response: JsonObject;
    begin
        Seed();
        Response := Run('{"type":"resource","chargeable":false,"hours":[{"date":"2099-11-02","quantity":3}]}');
        AssertSuccess(Response);
        Line.Get('X38M-OWN1', 30000);
        Assert.IsFalse(Line.Chargeable, 'New line must not be chargeable.');
        Assert.IsFalse(Response.GetArray('lines').GetObject(0).GetBoolean('chargeable'), 'Response reports false.');
        Assert.IsFalse(Response.GetArray('lines').GetObject(0).GetBoolean('deleted'), 'New line stays.');
        Fixture.Cleanup();
    end;

    [Test]
    procedure AC02_Open_ChargeableOnlyPreserves()
    begin
        AssertChargeableOnly(10000);
    end;

    [Test]
    procedure AC02_Rejected_ChargeableOnlyPreserves()
    begin
        AssertChargeableOnly(20000);
    end;

    [Test]
    procedure AC03_Submitted_Refused()
    begin
        AssertProtected("Time Sheet Status"::Submitted, false);
    end;

    [Test]
    procedure AC03_Approved_Refused()
    begin
        AssertProtected("Time Sheet Status"::Approved, false);
    end;

    [Test]
    procedure AC03_PostedOpen_Refused()
    begin
        AssertProtected("Time Sheet Status"::Open, true);
    end;

    [Test]
    procedure AC03_PostedRejected_Refused()
    begin
        AssertProtected("Time Sheet Status"::Rejected, true);
    end;

    [Test]
    procedure AC04_Open_ZeroDeletesOnlyLine()
    begin
        AssertZeroDeletes(10000);
    end;

    [Test]
    procedure AC04_Rejected_ZeroDeletesOnlyLine()
    begin
        AssertZeroDeletes(20000);
    end;

    [Test]
    procedure AC04_ZeroDay_OtherDayRemains()
    var
        Detail: Record "Time Sheet Detail";
        Line: Record "Time Sheet Line";
        Response: JsonObject;
    begin
        Seed();
        Response := Run('{"lineNo":10000,"days":[{"date":"2099-11-03","hours":2}]}');
        AssertSuccess(Response);
        Response := Run('{"lineNo":10000,"days":[{"date":"2099-11-02","hours":0}]}');
        AssertSuccess(Response);
        Assert.IsTrue(Line.Get('X38M-OWN1', 10000), 'Another day keeps the line.');
        Detail.Get('X38M-OWN1', 10000, 20991102D);
        Assert.AreEqual(0, Detail.Quantity, 'The zero day stays.');
        Detail.Get('X38M-OWN1', 10000, 20991103D);
        Assert.AreEqual(2, Detail.Quantity, 'Other day unchanged.');
        Assert.IsFalse(Response.GetArray('lines').GetObject(0).GetBoolean('deleted'), 'Not deleted.');
        Fixture.Cleanup();
    end;

    [Test]
    procedure AC04_NewEmptyLine_IsKept()
    var
        Line: Record "Time Sheet Line";
        Response: JsonObject;
    begin
        Seed();
        Response := Run('{"type":"Resource","days":[{"date":"2099-11-02","hours":0}]}');
        AssertSuccess(Response);
        Assert.IsTrue(Line.Get('X38M-OWN1', 30000), 'Only edits delete zero-total lines.');
        Fixture.Cleanup();
    end;

    [Test]
    procedure AC02_EmptyLine_BillingEditPreserves()
    var
        Detail: Record "Time Sheet Detail";
        Line: Record "Time Sheet Line";
        Response: JsonObject;
    begin
        Seed();
        Detail.Get('X38M-OWN1', 10000, 20991102D);
        Detail.Quantity := 0;
        Detail.Modify(false);
        Response := Run('{"lineNo":10000,"chargeable":false}');
        AssertSuccess(Response);
        Assert.IsTrue(Line.Get('X38M-OWN1', 10000), 'Billing edit must not delete an empty line.');
        Fixture.Cleanup();
    end;

    [Test]
    procedure AC04_DeleteThenNativeError_RollsBack()
    var
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Response: JsonObject;
    begin
        Seed();
        Response := RunBatch('[{"lineNo":10000,"hours":[{"date":"2099-11-02","quantity":0}]},{"type":"project","projectNo":"X128-NOT-FOUND","projectTaskNo":"1010"}]');
        AssertCode(Response, 'BusinessCentralError');
        Assert.IsTrue(Line.Get('X38M-OWN1', 10000), 'Failed batch restores deleted line.');
        Detail.Get('X38M-OWN1', 10000, 20991102D);
        Assert.AreEqual(4, Detail.Quantity, 'Failed batch restores day details.');
        Fixture.Cleanup();
    end;

    [Test]
    procedure AC05_LegacyAndAlignedProjectKeys()
    var
        Job: Record Job;
        Task: Record "Job Task";
        Line: Record "Time Sheet Line";
        Response: JsonObject;
    begin
        Seed();
        Job.Init();
        Job."No." := 'X128-PROJECT';
        Job.Status := Job.Status::Open;
        Job.Insert(false);
        Task.Init();
        Task."Job No." := Job."No.";
        Task."Job Task No." := '1010';
        Task."Job Task Type" := Task."Job Task Type"::Posting;
        Task.Insert(false);
        Response := RunBatch('[{"type":"Job","projectNo":"X128-PROJECT","taskNo":"1010","days":[{"date":"2099-11-02","hours":1}]},{"type":"project","projectNo":"X128-PROJECT","projectTaskNo":"1010","hours":[{"date":"2099-11-02","quantity":1}]}]');
        AssertSuccess(Response);
        Line.Get('X38M-OWN1', 30000);
        Assert.AreEqual(Job."No.", Line."Job No.", 'Legacy project.');
        Line.Get('X38M-OWN1', 40000);
        Assert.AreEqual('1010', Line."Job Task No.", 'Aligned task key.');
        Fixture.Cleanup();
        Task.Delete(false);
        Job.Delete(false);
    end;

    [Test]
    procedure AC05_TaskAliasesConflict_Refused()
    begin
        AssertInvalid('{"type":"project","projectNo":"X128","taskNo":"1","projectTaskNo":"2"}', 'InvalidParameter');
    end;

    [Test]
    procedure AC05_HoursAliasesConflict_Refused()
    begin
        AssertInvalid('{"lineNo":10000,"days":[],"hours":[{"date":"2099-11-02","quantity":0}]}', 'InvalidParameter');
    end;

    [Test]
    procedure AC05_DayAliasesConflict_Refused()
    begin
        AssertInvalid('{"lineNo":10000,"days":[{"date":"2099-11-02","hours":2,"quantity":3}]}', 'InvalidParameter');
    end;

    [Test]
    procedure AC05_100Lines_Accepted()
    begin
        AssertLineLimit(100, true);
    end;

    [Test]
    procedure AC05_101Lines_Refused()
    begin
        AssertLineLimit(101, false);
    end;

    [Test]
    procedure AC01_StringBoolean_Refused()
    begin
        AssertInvalid('{"lineNo":10000,"chargeable":"false"}', 'InvalidParameterFormat');
    end;

    [Test]
    procedure AC01_NullBoolean_Refused()
    begin
        AssertInvalid('{"lineNo":10000,"chargeable":null}', 'InvalidParameterFormat');
    end;

    [Test]
    procedure AC01_NumberBoolean_Refused()
    begin
        AssertInvalid('{"lineNo":10000,"chargeable":0}', 'InvalidParameterFormat');
    end;

    [Test]
    procedure AC05_AlignedInvalidHours_Refused()
    begin
        AssertInvalid('{"lineNo":10000,"hours":[{"date":"2099-11-02","quantity":25}]}', 'InvalidParameter');
    end;

    [Test]
    procedure AC05_AlignedUnknownDayKey_Refused()
    begin
        AssertInvalid('{"lineNo":10000,"hours":[{"date":"2099-11-02","quantity":2,"extra":0}]}', 'InvalidParameterFormat');
    end;

    [Test]
    procedure AC06_AC07_Help_ProjectCommentsBothLanguages()
    var
        Parts: Codeunit "TS Contract Parts ori";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        ContractInterface: Interface "Msg Contract ori";
        Notes: Text;
        Contract: JsonObject;
        MessageType: Enum "Message Type ori";
        Types: List of [Enum "Message Type ori"];
        LanguageId: Integer;
        Languages: List of [Integer];
        PreviousLanguage: Integer;
        TextValue: Text;
    begin
        Types.Add("Message Type ori"::"Projects.MyTimeSheetLine.Set");
        Types.Add("Message Type ori"::"Projects.TimeSheetLine.Set");
        Types.Add("Message Type ori"::"Projects.MyTimeSheet.Get");
        Types.Add("Message Type ori"::"Projects.MyDay.Get");
        PreviousLanguage := GlobalLanguage();
        Languages.Add(1033);
        Languages.Add(1039);
        foreach LanguageId in Languages do begin
            GlobalLanguage(LanguageId);
            foreach MessageType in Types do begin
                Clear(Contract);
                Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), 'Contract exists.');
                Contract.WriteTo(TextValue);
                Assert.IsTrue(TextValue.Contains('Data.Records.Get'), 'Exact reader named.');
                Assert.IsTrue(TextValue.Contains('WHERE(Table Name=CONST(Job),No.=CONST(<projectNo>))'), 'Exact comments filter.');
                ContractInterface := MessageType;
                Assert.IsTrue(ContractInterface.GetNotes(Notes), 'Notes exist.');
                Assert.IsTrue(Notes.Contains(Parts.GetProjectGuidance()), 'Localized project guidance is included.');
            end;
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    procedure AC03_PartiallyPostedDay_Refused()
    var
        Detail: Record "Time Sheet Detail";
        Response: JsonObject;
    begin
        Seed();
        Detail.Get('X38M-OWN1', 10000, 20991102D);
        Detail."Posted Quantity" := 1;
        Detail.Modify(false);
        Response := Run('{"lineNo":10000,"chargeable":false,"days":[{"date":"2099-11-02","hours":0}]}');
        AssertCode(Response, 'PreconditionFailed');
        Detail.Get('X38M-OWN1', 10000, 20991102D);
        Assert.AreEqual(4, Detail.Quantity, 'Partially posted hours are protected.');
        Fixture.Cleanup();
    end;

    [Test]
    procedure AC04_EmptyDays_DoesNotDelete()
    var
        Detail: Record "Time Sheet Detail";
        Line: Record "Time Sheet Line";
        Response: JsonObject;
    begin
        Seed();
        Detail.Get('X38M-OWN1', 10000, 20991102D);
        Detail.Quantity := 0;
        Detail.Modify(false);
        Response := Run('{"lineNo":10000,"hours":[]}');
        AssertSuccess(Response);
        Assert.IsTrue(Line.Get('X38M-OWN1', 10000), 'An empty edit does not set hours to zero.');
        Fixture.Cleanup();
    end;

    [Test]
    procedure AC06_SelfRole_BillingAndDelete()
    var
        PermissionsMock: Codeunit "Permissions Mock";
        Response: JsonObject;
    begin
        Seed();
        PermissionsMock.Start();
        PermissionsMock.ClearAssignments();
        PermissionsMock.Assign('PROJ TS SELF ori');
        PermissionsMock.Assign('BIFROST Read ori');
        PermissionsMock.Assign('All Objects');
        Response := Run('{"lineNo":10000,"chargeable":false}');
        AssertSuccess(Response);
        Response := Run('{"lineNo":10000,"hours":[{"date":"2099-11-02","quantity":0}]}');
        AssertSuccess(Response);
        Assert.IsTrue(Response.GetArray('lines').GetObject(0).GetBoolean('deleted'), 'Existing self role can delete own zero-total line.');
        PermissionsMock.Stop();
        Fixture.Cleanup();
    end;

    // Issue 220: caller guard. A direct Impl call without a licensed caller is refused before any work.
    [Test]
    procedure AC02_220_DirectImplCallIsRefused()
    begin
        // Story #220 AC2 | Time: fixture week 2099 | Risk: None
        AssertDirectCallRefused(1033);
        AssertDirectCallRefused(1039);
    end;

    // Issue 220: the licensed route through Dispatcher ori writes the line (AC3; AC01_NewLine_ChargeableFalse and AC05_LegacyAndAlignedProjectKeys also dispatch).
    [Test]
    procedure AC03_220_DispatcherLineSetSucceeds()
    var
        Detail: Record "Time Sheet Detail";
        Line: Record "Time Sheet Line";
        Response: JsonObject;
    begin
        // Story #220 AC3 | Time: fixture week 2099 | Risk: None
        Seed();
        Response := Run('{"type":"resource","hours":[{"date":"2099-11-02","quantity":2}]}');
        AssertSuccess(Response);
        Line.SetRange("Time Sheet No.", 'X38M-OWN1');
        Assert.AreEqual(3, Line.Count(), 'Dispatched Line.Set adds one line.');
        Detail.Get('X38M-OWN1', 30000, 20991102D);
        Assert.AreEqual(2, Detail.Quantity, 'Dispatched Line.Set writes the hours.');
        Fixture.Cleanup();
    end;

    local procedure AssertDirectCallRefused(Language: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Detail: Record "Time Sheet Detail";
        Line: Record "Time Sheet Line";
        Impl: Codeunit "TS My Line Set Impl ori";
        Request: JsonObject;
        LineCount: Integer;
        DetailCount: Integer;
        PreviousLanguage: Integer;
    begin
        Seed();
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the counts compare real state
        Line.SetRange("Time Sheet No.", 'X38M-OWN1');
        Detail.SetRange("Time Sheet No.", 'X38M-OWN1');
        LineCount := Line.Count();
        DetailCount := Detail.Count();
        Request.ReadFrom('{"timeSheetNo":"X38M-OWN1","lines":[{"type":"resource","hours":[{"date":"2099-11-02","quantity":3}]}]}');
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.MyTimeSheetLine.Set";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(Language);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        GlobalLanguage(PreviousLanguage);
        // Foundation owns the licence text (no Projects label); 1039 is Foundation's is-IS translation.
        if Language = 1033 then
            Assert.ExpectedError('This operation requires a valid license.')
        else
            Assert.ExpectedError('Þessi aðgerð krefst gilds leyfis.');
        Assert.AreEqual(LineCount, Line.Count(), 'A refused direct call writes no time sheet line.');
        Assert.AreEqual(DetailCount, Detail.Count(), 'A refused direct call writes no time sheet detail.');
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call sends no response.');
        Fixture.Cleanup();
    end;

    /// <summary>#293 AC1: the same date twice on one line is refused for both key names, languages and equal hours.</summary>
    [Test]
    procedure AC01_293_SameDateTwice_Refused()
    var
        Day: Text;
        LanguageId: Integer;
        LanguageIds: List of [Integer];
        PreviousLanguage: Integer;
    begin
        LanguageIds.Add(1033);
        LanguageIds.Add(1039);
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in LanguageIds do begin
            GlobalLanguage(LanguageId);
            Day := '{"date":"2099-11-03","hours":1}';
            AssertDuplicateRefused('[{"type":"Resource","days":[' + Day + ',{"date":"2099-11-03","hours":2}]}]');
            AssertDuplicateRefused('[{"type":"Resource","days":[' + Day + ',' + Day + ']}]');
            AssertDuplicateRefused('[{"lineNo":10000,"days":[' + Day + ',{"date":"2099-11-04","hours":1},{"date":"2099-11-03","hours":0}]}]');
            Day := '{"date":"2099-11-03","quantity":1}';
            AssertDuplicateRefused('[{"type":"resource","hours":[' + Day + ',{"date":"2099-11-03","quantity":2}]}]');
            AssertDuplicateRefused('[{"lineNo":10000,"hours":[' + Day + ',' + Day + ']}]');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>#293: a correct line before the wrong one is not written either.</summary>
    [Test]
    procedure AC01_293_OneWrongLine_RefusesWholeCall()
    begin
        AssertDuplicateRefused('[{"type":"resource","hours":[{"date":"2099-11-03","quantity":1}]},{"type":"resource","hours":[{"date":"2099-11-04","quantity":1},{"date":"2099-11-04","quantity":2}]}]');
    end;

    /// <summary>#293 AC2: the same date on two different lines is stored on both.</summary>
    [Test]
    procedure AC02_293_SameDateOnTwoLines_Accepted()
    var
        Detail: Record "Time Sheet Detail";
    begin
        Seed();
        AssertSuccess(RunBatch('[{"type":"resource","hours":[{"date":"2099-11-03","quantity":1}]},{"type":"Resource","days":[{"date":"2099-11-03","hours":2}]}]'));
        Detail.Get('X38M-OWN1', 30000, 20991103D);
        Assert.AreEqual(1, Detail.Quantity, 'Hours of the first line.');
        Detail.Get('X38M-OWN1', 40000, 20991103D);
        Assert.AreEqual(2, Detail.Quantity, 'Hours of the second line.');
        Fixture.Cleanup();
    end;

    local procedure AssertDuplicateRefused(Entries: Text)
    var
        Detail: Record "Time Sheet Detail";
        Line: Record "Time Sheet Line";
        Library: Codeunit "Projects Test Library ori";
        Response: JsonObject;
        DetailCount: Integer;
    begin
        Seed();
        Detail.SetRange("Time Sheet No.", 'X38M-OWN1');
        DetailCount := Detail.Count();
        Response := RunBatch(Entries);
        AssertCode(Response, 'InvalidParameter');
        Assert.AreEqual('lines.days', Response.GetText('parameter'), 'Refused parameter.');
        Assert.AreEqual(Library.LocalizedText(DayNextEnTok, DayNextIsTok), Response.GetText('nextStep'), 'Refusal next step.');
        Line.SetRange("Time Sheet No.", 'X38M-OWN1');
        Assert.AreEqual(2, Line.Count(), 'A refused call writes no line.');
        Assert.AreEqual(DetailCount, Detail.Count(), 'A refused call writes no hours.');
        Fixture.Cleanup();
    end;

    local procedure Seed()
    begin
        // Assumption: CRONUS own tenant; this fixture owns every X38M record it touches.
        Fixture.Cleanup();
        Fixture.Seed();
    end;

    local procedure AssertChargeableOnly(LineNo: Integer)
    var
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Response: JsonObject;
        Description: Text;
        Hours: Decimal;
    begin
        Seed();
        Line.Get('X38M-OWN1', LineNo);
        Description := Line.Description;
        Line.Chargeable := true;
        Line.Modify(false);
        Detail.Get('X38M-OWN1', LineNo, 20991102D);
        Hours := Detail.Quantity;
        Response := Run('{"lineNo":' + Format(LineNo, 0, 9) + ',"chargeable":false}');
        AssertSuccess(Response);
        Line.Get('X38M-OWN1', LineNo);
        Assert.IsFalse(Line.Chargeable, 'Chargeable changed.');
        Assert.AreEqual(Description, Line.Description, 'Description preserved.');
        Detail.Get('X38M-OWN1', LineNo, 20991102D);
        Assert.AreEqual(Hours, Detail.Quantity, 'Hours preserved.');
        Fixture.Cleanup();
    end;

    local procedure AssertProtected(Status: Enum "Time Sheet Status"; Posted: Boolean)
    var
        Line: Record "Time Sheet Line";
        Response: JsonObject;
    begin
        Seed();
        Line.Get('X38M-OWN1', 10000);
        Line.Status := Status;
        Line.Posted := Posted;
        Line.Chargeable := true;
        Line.Modify(false);
        Response := Run('{"lineNo":10000,"chargeable":false,"hours":[{"date":"2099-11-02","quantity":0}]}');
        AssertCode(Response, 'PreconditionFailed');
        Line.Get('X38M-OWN1', 10000);
        Assert.IsTrue(Line.Chargeable, 'Locked billing unchanged.');
        Assert.AreEqual(Status, Line.Status, 'Locked status unchanged.');
        Fixture.Cleanup();
    end;

    local procedure AssertZeroDeletes(LineNo: Integer)
    var
        Line: Record "Time Sheet Line";
        Detail: Record "Time Sheet Detail";
        Comment: Record "Time Sheet Comment Line";
        Response: JsonObject;
        OtherLineNo: Integer;
    begin
        Seed();
        Response := Run('{"lineNo":' + Format(LineNo, 0, 9) + ',"days":[{"date":"2099-11-02","hours":0}]}');
        AssertSuccess(Response);
        Assert.IsTrue(Response.GetArray('lines').GetObject(0).GetBoolean('deleted'), 'Deletion is explicit in response.');
        Assert.IsFalse(Line.Get('X38M-OWN1', LineNo), 'Zero-total line deleted.');
        Detail.SetRange("Time Sheet No.", 'X38M-OWN1');
        Detail.SetRange("Time Sheet Line No.", LineNo);
        Assert.IsTrue(Detail.IsEmpty(), 'Only deleted line details removed.');
        Comment.SetRange("No.", 'X38M-OWN1');
        Comment.SetRange("Time Sheet Line No.", LineNo);
        Assert.IsTrue(Comment.IsEmpty(), 'No orphan line comments.');
        OtherLineNo := 30000 - LineNo;
        Assert.IsTrue(Line.Get('X38M-OWN1', OtherLineNo), 'Other line preserved.');
        Detail.Reset();
        Detail.Get('X38M-OWN1', OtherLineNo, 20991102D);
        Assert.IsTrue(Detail.Quantity > 0, 'Other line hours preserved.');
        Fixture.Cleanup();
    end;

    local procedure AssertInvalid(Entry: Text; Code: Text)
    var
        Line: Record "Time Sheet Line";
        Response: JsonObject;
    begin
        Seed();
        Response := Run(Entry);
        AssertCode(Response, Code);
        Line.SetRange("Time Sheet No.", 'X38M-OWN1');
        Assert.AreEqual(2, Line.Count(), 'Invalid request makes no business writes.');
        Fixture.Cleanup();
    end;

    local procedure AssertLineLimit(Count: Integer; Accepted: Boolean)
    var
        Entries: JsonArray;
        Entry: JsonObject;
        Response: JsonObject;
        TextValue: Text;
        Index: Integer;
    begin
        Seed();
        Entry.Add('type', 'resource');
        for Index := 1 to Count do
            Entries.Add(Entry);
        Entries.WriteTo(TextValue);
        Response := RunBatch(TextValue);
        if Accepted then begin
            AssertSuccess(Response);
            Assert.AreEqual(Count, Response.GetArray('lines').Count(), 'Every entry returned.');
        end else
            AssertCode(Response, 'InvalidParameterFormat');
        Fixture.Cleanup();
    end;

    local procedure Run(Entry: Text): JsonObject
    begin
        exit(RunBatch('[' + Entry + ']'));
    end;

    local procedure RunBatch(Entries: Text): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        Request.ReadFrom('{"timeSheetNo":"X38M-OWN1","lines":' + Entries + '}');
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.MyTimeSheetLine.Set";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        // #220: the type needs a licensed caller, so the call runs through Dispatcher ori (Projects Test Library ori).
        Commit();
        Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure AssertSuccess(Response: JsonObject)
    var
        TextValue: Text;
    begin
        Response.WriteTo(TextValue);
        Assert.AreEqual('Success', Response.GetText('status'), TextValue);
    end;

    local procedure AssertCode(Response: JsonObject; Code: Text)
    var
        TextValue: Text;
    begin
        Response.WriteTo(TextValue);
        Assert.AreEqual('Error', Response.GetText('status'), TextValue);
        Assert.AreEqual(Code, Response.GetText('code'), TextValue);
    end;
}
