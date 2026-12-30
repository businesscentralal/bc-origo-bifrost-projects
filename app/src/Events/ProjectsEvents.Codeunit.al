namespace Origo.Bifrost.Projects;

using Microsoft.Finance.GeneralLedger.Preview;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;

/// <summary>
/// The only place in Projects that reports events to Foundation (#270). Call it after the change is written, in the same transaction.
/// It writes nothing, commits nothing and does not catch the error of a listener: containing failures is the duty of the listener.
/// The values hold identity and status only, never a name, resource, quantity, note, comment or approver.
/// </summary>
codeunit 70013492 "Projects Events ori"
{
    Access = Internal;
    // Journal posting reaches this code for users who have no Projects role.
    InherentPermissions = X;
    InherentEntitlements = X;
    Permissions = tabledata "Time Sheet Line" = r,
                  tabledata "Time Sheet Line Archive" = r;

    /// <summary>Reports a visit that got the status Completed; a visit that already had it gives no event.</summary>
    /// <param name="Visit">The visit as written.</param>
    /// <param name="OldStatus">The status read after the visit was locked.</param>
    procedure ReportVisitCompleted(Visit: Record "Proj. Field Visit ori"; OldStatus: Enum "Proj. Visit Status ori")
    var
        Snapshot: Record "Proj. Field Visit ori";
        MainRecord: RecordRef;
    begin
        if (Visit.Status <> Visit.Status::Completed) or (OldStatus = Visit.Status) then
            exit;
        Snapshot := Visit;
        MainRecord.GetTable(Snapshot);
        Report("Bifrost Event Type ori"::"Field Visit Completed ori", MainRecord, VisitValues(Visit));
    end;

    /// <summary>Reports a new follow-up request.</summary>
    procedure ReportNewFollowUp(Request: Record "Proj. Follow-up Request ori")
    begin
        ReportFollowUp(Request, '');
    end;

    /// <summary>Reports a decided follow-up request; an unchanged status gives no event.</summary>
    procedure ReportFollowUpChange(Request: Record "Proj. Follow-up Request ori"; OldStatus: Enum "Proj. Follow-up Status ori")
    begin
        if OldStatus <> Request.Status then
            ReportFollowUp(Request, StatusName(OldStatus));
    end;

    /// <summary>Reports a new usage line.</summary>
    procedure ReportNewUsage(Usage: Record "TS Usage Line ori")
    begin
        ReportUsage(Usage, '');
    end;

    /// <summary>Reports a usage line that got another status; an unchanged status gives no event.</summary>
    procedure ReportUsageChange(Usage: Record "TS Usage Line ori"; OldStatus: Enum "TS Usage Status ori")
    begin
        if OldStatus <> Usage.Status then
            ReportUsage(Usage, StatusName(OldStatus));
    end;

    /// <summary>The values of Field Visit Completed.</summary>
    procedure VisitValues(Visit: Record "Proj. Field Visit ori") Values: JsonObject
    begin
        Values.Add(ProjectNoTok, Visit."Project No.");
        Values.Add(TaskNoTok, Visit."Task No.");
    end;

    /// <summary>The values of Follow-up Request Status Changed. OldStatus is empty for a new request.</summary>
    procedure FollowUpValues(Request: Record "Proj. Follow-up Request ori"; OldStatus: Text) Values: JsonObject
    begin
        Values.Add(OldStatusTok, OldStatus);
        Values.Add(NewStatusTok, StatusName(Request.Status));
        Values.Add(ProjectNoTok, Request."Project No.");
        Values.Add(TaskNoTok, Request."Task No.");
        Values.Add(ConvertedTaskNoTok, Request."Converted Task No.");
    end;

    /// <summary>The values of Time Sheet Usage Status Changed. OldStatus is empty for a new line.</summary>
    procedure UsageValues(Usage: Record "TS Usage Line ori"; OldStatus: Text) Values: JsonObject
    var
        ProjectNo: Code[20];
        TaskNo: Code[20];
    begin
        FindProject(Usage, ProjectNo, TaskNo);
        Values.Add(OldStatusTok, OldStatus);
        Values.Add(NewStatusTok, StatusName(Usage.Status));
        Values.Add(ProjectNoTok, ProjectNo);
        Values.Add(TaskNoTok, TaskNo);
    end;

    /// <summary>The untranslated name of a usage status.</summary>
    procedure StatusName(Status: Enum "TS Usage Status ori"): Text
    begin
        exit(Status.Names().Get(Status.Ordinals().IndexOf(Status.AsInteger())));
    end;

    /// <summary>The untranslated name of a follow-up request status.</summary>
    procedure StatusName(Status: Enum "Proj. Follow-up Status ori"): Text
    begin
        exit(Status.Names().Get(Status.Ordinals().IndexOf(Status.AsInteger())));
    end;

    /// <summary>Appends one text value to the definitions of an event.</summary>
    procedure AddDefinition(var Definitions: JsonArray; Name: Text; Description: Text)
    var
        Definition: JsonObject;
    begin
        Definition.Add('name', Name);
        Definition.Add('type', 'text');
        Definition.Add('description', Description);
        Definitions.Add(Definition);
    end;

    /// <summary>Copies only the defined values to the request, so nothing else can reach it.</summary>
    procedure CopyDefinedValues(Definitions: JsonArray; Values: JsonObject; var Data: JsonObject)
    var
        Definition: JsonToken;
        Value: JsonToken;
        Name: Text;
    begin
        foreach Definition in Definitions do begin
            Name := Definition.AsObject().GetText('name');
            if Values.Get(Name, Value) then
                if Data.Contains(Name) then
                    Data.Replace(Name, Value)
                else
                    Data.Add(Name, Value);
        end;
    end;

    local procedure ReportFollowUp(Request: Record "Proj. Follow-up Request ori"; OldStatus: Text)
    var
        Snapshot: Record "Proj. Follow-up Request ori";
        MainRecord: RecordRef;
    begin
        Snapshot := Request;
        MainRecord.GetTable(Snapshot);
        Report("Bifrost Event Type ori"::"Follow-up Status Changed ori", MainRecord, FollowUpValues(Request, OldStatus));
    end;

    local procedure ReportUsage(Usage: Record "TS Usage Line ori"; OldStatus: Text)
    var
        Snapshot: Record "TS Usage Line ori";
        MainRecord: RecordRef;
    begin
        // The assignment copies the fields but not the filters that the caller used to find the line.
        Snapshot := Usage;
        MainRecord.GetTable(Snapshot);
        Report("Bifrost Event Type ori"::"TS Usage Status Changed ori", MainRecord, UsageValues(Usage, OldStatus));
    end;

    local procedure Report(EventType: Enum "Bifrost Event Type ori"; MainRecord: RecordRef; Values: JsonObject)
    var
        Events: Codeunit "Bifrost Events ori";
    begin
        if IsPostingPreview() then
            exit;
        Events.Raise(EventType, MainRecord, Values);
    end;

    /// <summary>One read for a line on an open time sheet, two for an archived one. A missing line, or a user without the right to read it, gives empty numbers.</summary>
    local procedure FindProject(Usage: Record "TS Usage Line ori"; var ProjectNo: Code[20]; var TaskNo: Code[20])
    var
        Line: Record "Time Sheet Line";
        ArchivedLine: Record "Time Sheet Line Archive";
    begin
        Line.SecurityFiltering(SecurityFilter::Filtered);
        Line.SetLoadFields("Job No.", "Job Task No.");
        if Line.ReadPermission() then
            if Line.Get(Usage."Time Sheet No.", Usage."Time Sheet Line No.") then begin
                ProjectNo := Line."Job No.";
                TaskNo := Line."Job Task No.";
                exit;
            end;
        ArchivedLine.SecurityFiltering(SecurityFilter::Filtered);
        ArchivedLine.SetLoadFields("Job No.", "Job Task No.");
        if ArchivedLine.ReadPermission() then
            if ArchivedLine.Get(Usage."Time Sheet No.", Usage."Time Sheet Line No.") then begin
                ProjectNo := ArchivedLine."Job No.";
                TaskNo := ArchivedLine."Job Task No.";
            end;
    end;

    /// <summary>A preview runs codeunit 19 itself, so a user who may not run it is not in one and must not be stopped here.</summary>
    local procedure IsPostingPreview(): Boolean
    var
        Active: Boolean;
    begin
        if not TryGetPostingPreview(Active) then
            exit(false);
        exit(Active);
    end;

    [TryFunction]
    local procedure TryGetPostingPreview(var Active: Boolean)
    var
        GenJnlPostPreview: Codeunit "Gen. Jnl.-Post Preview";
    begin
        Active := GenJnlPostPreview.IsActive();
    end;

    var
        ProjectNoTok: Label 'projectNo', Locked = true;
        TaskNoTok: Label 'taskNo', Locked = true;
        OldStatusTok: Label 'oldStatus', Locked = true;
        NewStatusTok: Label 'newStatus', Locked = true;
        ConvertedTaskNoTok: Label 'convertedTaskNo', Locked = true;
}
