namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Foundation.Period;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Setup;
using Microsoft.Projects.TimeSheet;
using Microsoft.Sales.Customer;
using System.TestLibraries.Utilities;

/// <summary>Restricted-role tests prove caller and permission denial before native writes.</summary>
codeunit 97103 "Projects Permission Tests ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;
    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Projects Test Library ori";
    [Test]
    procedure Scenario_AC01_NoNativeRights_AllTypesDenied()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Setup: Record "Projects Setup ori";
        Dispatcher: Codeunit "Dispatcher ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        NativeMgt: Codeunit "TS Native Mgt ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        Impl: Interface "Msg Interface ori";
        MessageType: Enum "Message Type ori";
        Response: JsonObject;
        Names: List of [Text];
        Ordinals: List of [Integer];
        Name: Text;
        ResponseText: Text;
        ContentType: Text[100];
        PreviousLanguage: Integer;
    begin
        // Story #1/#2, AC01 | Time: no date dependency | Risk: None
        // [GIVEN] The caller can inspect Projects setup and execute the catalogue, but has no native business-table rights.
        // The domains are switched on under an elevated set so that the domain gate cannot hide the native-permission refusal.
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        Setup.InsertIfNotExists();
        Setup.Enabled := true;
        Setup.SetAllDomains(true);
        Setup.Modify(true);
        LowerPermissions.PushPermissionSetWithoutDefaults('ProjAllocTest ori');
        // The supported dispatcher needs Foundation Read; it grants no native Projects table rights.
        LowerPermissions.AddPermissionSet('BIFROST Read ori');
        Names := MessageType.Names();
        Ordinals := MessageType.Ordinals();
        foreach Name in Names do
            if (Ordinals.Get(Names.IndexOf(Name)) >= 70013500) and (Ordinals.Get(Names.IndexOf(Name)) <= 70013599) then begin
                Assert.IsTrue(Name.StartsWith('Projects.'), 'Every owned enum value must use the Projects prefix');
                Clear(TempArgument);
                MessageType := Enum::"Message Type ori".FromInteger(Ordinals.Get(Names.IndexOf(Name)));
                TempArgument.Type := MessageType;
                TempArgument.Version := "Message Version ori"::"1.0";
                TempArgument.Insert(true);
                Impl := MessageType;
                // [WHEN] Each shipping implementation is called.
                Assert.IsFalse(Impl.IsEnabled(), 'Without native rights the role must not advertise enabled operations: ' + Name);
                case MessageType of
                    "Message Type ori"::"Projects.TimeSheet.Get":
                        begin
                            Clear(RequestContent);
                            RequestContent.AddText('{}');
                            Dispatcher.Execute(MessageType, "Message Version ori"::"1.0", '', 'XGET222ALLPERM', 'application/json', RequestContent, ResponseContent, ContentType);
                            ResponseContent.GetSubText(ResponseText, 1);
                            Response.ReadFrom(ResponseText);
                            // [THEN] PermissionDenied is returned before business reads, writes or input processing.
                            Assert.AreEqual('PermissionDenied', Response.GetText('code'), Name + ' must reject the native write');
                        end;
                    MessageType::"Projects.MyTimeSheet.Get": begin
                        // #215: this handler refuses an unlicensed direct call first (the dispatcher cannot run with the lowered set), so the licence error is the expected refusal.
                        asserterror Impl.ExecuteBifrostTask(TempArgument);
                        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
                        ClearLastError();
                    end;
                    MessageType::"Projects.Absence.Register": begin
                        // #214: this handler refuses an unlicensed direct call first (the dispatcher cannot run with the lowered set).
                        asserterror Impl.ExecuteBifrostTask(TempArgument);
                        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
                        ClearLastError();
                    end;
                    MessageType::"Projects.VisitItem.Register": begin
                        // #200: this handler refuses an unlicensed direct call first, so the licence error is the expected refusal here.
                        // The permission refusal is covered through the dispatcher by Proj. Van Tests ori (Scenario_AC42/AC43).
                        asserterror Impl.ExecuteBifrostTask(TempArgument);
                        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
                        ClearLastError();
                    end;
                    MessageType::"Projects.MyTimeSheetLine.Set": begin
                        // #220: this handler refuses an unlicensed direct call first (the dispatcher cannot run with the lowered set), so the licence error is the expected refusal.
                        asserterror Impl.ExecuteBifrostTask(TempArgument);
                        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
                        ClearLastError();
                    end;
                    MessageType::"Projects.MyTimeSheet.Submit", MessageType::"Projects.TimeSheetLine.CopyFromPrevious", MessageType::"Projects.TimeSheet.Approve", MessageType::"Projects.TimeSheetApproval.Approve", MessageType::"Projects.TimeSheet.Archive", MessageType::"Projects.TimeSheet.Reject", MessageType::"Projects.TimeSheetApproval.Reject", MessageType::"Projects.TimeSheet.Reopen", MessageType::"Projects.TimeSheet.Create", MessageType::"Projects.TimeSheetApproval.Get", MessageType::"Projects.TimeSheet.Post", MessageType::"Projects.MyTimeSheet.Create", MessageType::"Projects.PendingApproval.Get": begin
                        // Issues #216 (MyTimeSheet.Submit), #212, #205, #206, #208, #209, #210, #211, #217, #218, #219, #221 and #204: the caller guard precedes permission and input processing; Archive PermissionDenied is covered in TS Native Bulk Tests (97147).
                        PreviousLanguage := GlobalLanguage();
                        GlobalLanguage(1033);
                        asserterror Impl.ExecuteBifrostTask(TempArgument);
                        GlobalLanguage(PreviousLanguage);
                        Assert.ExpectedError('This operation requires a valid license.');
                        ClearLastError();
                    end;
                    MessageType::"Projects.TimeSheetLine.CreateFromPlanning": begin
                        // #213: this handler refuses an unlicensed direct call first, so the licence error is the expected refusal.
                        asserterror Impl.ExecuteBifrostTask(TempArgument);
                        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
                        ClearLastError();
                    end;
                    MessageType::"Projects.TimeSheetLine.Set": begin
                        // #223: the caller guard precedes permission and input processing.
                        asserterror Impl.ExecuteBifrostTask(TempArgument);
                        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
                        ClearLastError();
                    end;
                    else begin
                        if MessageType = "Message Type ori"::"Projects.TimeSheet.Submit" then begin
                            asserterror Impl.ExecuteBifrostTask(TempArgument);
                            Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
                            // Retain the native permission check behind the new caller boundary.
                            NativeMgt.ExecuteSubmit(TempArgument);
                        end else
                            Impl.ExecuteBifrostTask(TempArgument);
                        Response := TempArgument.GetResponseJson();
                        // [THEN] Unguarded implementations still refuse missing native rights.
                        Assert.AreEqual('PermissionDenied', Response.GetText('code'), Name + ' must reject the native write');
                    end;
                end;
            end;
    end;

    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_279_TimeSheetLineSet_WithoutRight_Refused()
    var
        Fixture: Codeunit "Proj. Field Fixture ori";
        Manifest: JsonObject;
        Request: JsonObject;
        Line: JsonObject;
        Hour: JsonObject;
        Hours: JsonArray;
        Lines: JsonArray;
        Texts: List of [Text];
        SeededNumbers: List of [Text];
        ClosedPeriods: List of [Date];
    begin
        // #279: the loop above meets the licence guard first, so this test goes through the dispatcher.
        Library.EnableAllDomains();
        Manifest := Fixture.Seed(1);
        // A closed accounting period stops time sheet entry, so the successful call needs them open.
        ClosedPeriods := OpenAccountingPeriods();
        Line.Add('lineNo', 10000);
        Line.Add('description', 'X279 rights check');
        // The fixture has 1.5 hours today; another quantity makes the call write the detail too (#314).
        Hour.Add('date', Format(Today(), 0, 9));
        Hour.Add('quantity', 2);
        Hours.Add(Hour);
        Line.Add('hours', Hours);
        Lines.Add(Line);
        Request.Add('timeSheetNo', Manifest.GetText('timeSheetNo'));
        Request.Add('lines', Lines);
        Texts.Add('The caller cannot write time sheets.');
        Texts.Add('Kallandinn getur ekki skrifað tímaskýrslur.');
        Texts.Add('Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets.');
        Texts.Add('Úthlutaðu heimildasamstæðunum BIFROST Full ori og PROJ TS ADMIN ori.');
        SeededNumbers.Add(Manifest.GetText('timeSheetNo'));
        SeededNumbers.Add(Manifest.GetText('resourceNo'));
        SeededNumbers.Add(Manifest.GetText('projectNo'));
        CheckMissingRight("Message Type ori"::"Projects.TimeSheetLine.Set", Request, Texts, SeededNumbers);
        Fixture.Cleanup(Manifest);
        CloseAccountingPeriods(ClosedPeriods);
    end;

    local procedure OpenAccountingPeriods() ClosedPeriods: List of [Date]
    var
        AccountingPeriod: Record "Accounting Period";
    begin
        AccountingPeriod.SetRange(Closed, true);
        if AccountingPeriod.FindSet() then
            repeat
                ClosedPeriods.Add(AccountingPeriod."Starting Date");
            until AccountingPeriod.Next() = 0;
        AccountingPeriod.ModifyAll(Closed, false, false);
    end;

    local procedure CloseAccountingPeriods(ClosedPeriods: List of [Date])
    var
        AccountingPeriod: Record "Accounting Period";
        StartingDate: Date;
    begin
        foreach StartingDate in ClosedPeriods do begin
            AccountingPeriod.Get(StartingDate);
            AccountingPeriod.Closed := true;
            AccountingPeriod.Modify(false);
        end;
    end;

    /// <summary>
    /// Sends the request in 1033 and 1039 as a caller who holds BIFROST Full ori only, then once with full rights,
    /// which must succeed, so that only the right was missing (#279). In between, a caller with exactly the two
    /// permission sets that the next step names must succeed (#314).
    /// </summary>
    local procedure CheckMissingRight(MessageType: Enum "Message Type ori"; Request: JsonObject; Texts: List of [Text]; SeededNumbers: List of [Text])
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
            Library.AssertRightRefusal(Response, Index, Texts, SeededNumbers, Before);
        end;
        // This call comes before the one with full rights, which would write the same values.
        CheckNamedSetsAreEnough(MessageType, Request);
        Library.AssertStatus(Library.SendPublic(MessageType, Request), 'Success');
    end;

    /// <summary>Sends the time sheet line request with only the permission sets of the next step and reads the written line and hours (#314).</summary>
    local procedure CheckNamedSetsAreEnough(MessageType: Enum "Message Type ori"; Request: JsonObject)
    var
        TimeSheetLine: Record "Time Sheet Line";
        TimeSheetDetail: Record "Time Sheet Detail";
        Lower: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
    begin
        TimeSheetDetail.Get(Request.GetText('timeSheetNo'), 10000, Today());
        Assert.AreEqual(1.5, TimeSheetDetail.Quantity, 'The refused calls must leave the hours unchanged.');
        Commit();
        Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        Lower.AddPermissionSet('PROJ TS ADMIN ori');
        Response := Library.SendPublic(MessageType, Request);
        Lower.SetOutsideO365Scope();
        Library.AssertStatus(Response, 'Success');
        TimeSheetLine.Get(Request.GetText('timeSheetNo'), 10000);
        Assert.AreEqual('X279 rights check', TimeSheetLine.Description, 'The two named sets must be enough to change the line.');
        TimeSheetDetail.Get(Request.GetText('timeSheetNo'), 10000, Today());
        Assert.AreEqual(2, TimeSheetDetail.Quantity, 'The two named sets must be enough to change the hours.');
    end;
}
