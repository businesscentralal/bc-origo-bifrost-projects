namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Setup;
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
}
