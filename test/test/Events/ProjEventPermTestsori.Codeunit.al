namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>Reporting works for a user without any Projects role, and with the roles that use the message types (#270).</summary>
codeunit 95005 "Proj. Event Perm Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "Proj. Event Fixture ori";
        Assert: Codeunit "Library Assert";
        Lower: Codeunit "Library - Lower Permissions";

    [Test]
    procedure Issue270_UserWithoutRolesReportsWithoutProject()
    var
        Line: Record "Time Sheet Line";
        Usage: Record "TS Usage Line ori";
        Visit: Record "Proj. Field Visit ori";
        ProjectsEvents: Codeunit "Projects Events ori";
        Listener: Codeunit "Proj. Event Listener ori";
        MainRecord: RecordRef;
        Definitions: JsonArray;
        Values: JsonObject;
        Contract: Interface "Bifrost Event ori";
        EventType: Enum "Bifrost Event Type ori";
        CanReadLine: Boolean;
        CanReadUsage: Boolean;
        Ordinal: Integer;
        Samples: Integer;
    begin
        // [GIVEN] A usage line on a project, and a user who may read neither the usage nor the time sheet.
        Usage := NewProjectUsage();
        Visit.Status := Visit.Status::Completed;
        Visit.Insert(false);
        BindSubscription(Listener);
        Lower.SetExactPermissionSet('LOGIN');
        CanReadLine := Line.ReadPermission();
        CanReadUsage := Usage.ReadPermission();
        // [WHEN] The change is reported, as it is when that user posts a journal.
        ProjectsEvents.ReportUsageChange(Usage, Usage.Status::Transferred);
        // [WHEN] Every part of the contract is called.
        foreach Ordinal in ProjectsOrdinals() do begin
            EventType := Enum::"Bifrost Event Type ori".FromInteger(Ordinal);
            Contract := EventType;
            Contract.GetValueDefinitions('', Definitions);
            if Contract.GetSample('', MainRecord, Values) then
                Samples += 1;
        end;
        Lower.SetOutsideO365Scope();
        Assert.IsFalse(CanReadLine, 'The user may not read time sheets.');
        Assert.IsFalse(CanReadUsage, 'The user may not read usage lines.');
        // [THEN] The event is reported without a project and without an error.
        Assert.AreEqual(1, Listener.Total(), 'Reported.');
        Assert.AreEqual('Transferred>Posted', Listener.Trace(EventType::"TS Usage Status Changed ori", Usage."Entry No."), 'Status.');
        Assert.AreEqual('', Listener.ValuesOf(1).GetText('projectNo'), 'No project.');
        Assert.AreEqual('', Listener.ValuesOf(1).GetText('taskNo'), 'No task.');
        // [THEN] The texts can be read, and there is no sample.
        Assert.AreEqual(11, Definitions.Count(), 'All values are described.');
        Assert.AreEqual(0, Samples, 'No sample from tables the user may not read.');
    end;

    [Test]
    procedure Issue270_UsageRoleReportsProject()
    var
        Usage: Record "TS Usage Line ori";
        Listener: Codeunit "Proj. Event Listener ori";
        Request: JsonObject;
        Response: JsonObject;
        EntryNos: List of [Integer];
    begin
        // [GIVEN] A submitted usage line on a project, and a user with the two roles for usage.
        Usage := NewProjectUsage();
        Usage.Status := Usage.Status::Submitted;
        Usage.Modify(false);
        EntryNos.Add(Usage."Entry No.");
        Request := Fixture.EntryRequest(Usage."Time Sheet No.", EntryNos);
        BindSubscription(Listener);
        Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        Lower.AddPermissionSet('PROJ USAGE ori');
        // [WHEN] The user approves the line.
        Response := Approve(Request);
        Lower.SetOutsideO365Scope();
        // [THEN] The event has the project of the time sheet line.
        Assert.AreEqual('Success', Response.GetText('status'), Fixture.Dump(Response));
        Assert.AreEqual('Submitted>Approved', Listener.Trace("Bifrost Event Type ori"::"TS Usage Status Changed ori", Usage."Entry No."), 'Reported once.');
        Assert.AreNotEqual('', Listener.ValuesOf(1).GetText('projectNo'), 'Project.');
        Assert.AreNotEqual('', Listener.ValuesOf(1).GetText('taskNo'), 'Task.');
    end;

    local procedure Approve(Request: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Mgt: Codeunit "TS Usage Mgt ori";
    begin
        TempArgument.ID := CreateGuid();
        TempArgument.Type := TempArgument.Type::"Projects.Usage.Approve";
        TempArgument.Insert(false);
        TempArgument.SetRequestJson(Request);
        Mgt.Execute(TempArgument, 3);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure NewProjectUsage() Usage: Record "TS Usage Line ori"
    var
        ProjectNo: Code[20];
        TaskNo: Code[20];
        SheetNo: Code[20];
    begin
        SheetNo := Fixture.NewSheet(ProjectNo, TaskNo);
        Usage := Fixture.NewUsage(SheetNo, 10000, Usage.Type::Resource, Fixture.NewResource(), Usage.Status::Posted);
        Commit();
    end;

    local procedure ProjectsOrdinals() Ordinals: List of [Integer]
    begin
        Ordinals.Add("Bifrost Event Type ori"::"Field Visit Completed ori".AsInteger());
        Ordinals.Add("Bifrost Event Type ori"::"Follow-up Status Changed ori".AsInteger());
        Ordinals.Add("Bifrost Event Type ori"::"TS Usage Status Changed ori".AsInteger());
    end;
}
