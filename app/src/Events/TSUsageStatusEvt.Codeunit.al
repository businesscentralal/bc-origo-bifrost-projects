namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Time Sheet Usage Status Changed: reported once for each usage line that is created or gets another status (#270).</summary>
codeunit 70013496 "TS Usage Status Evt ori" implements "Bifrost Event ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>The table that a listener can filter.</summary>
    procedure GetMainTableId(SetupCode: Code[20]): Integer
    begin
        exit(Database::"TS Usage Line ori");
    end;

    /// <summary>False: the event is always reported inside the transaction that writes the change.</summary>
    procedure IsSyncAllowed(SetupCode: Code[20]): Boolean
    begin
        exit(false);
    end;

    /// <summary>Appends the values of the event.</summary>
    procedure GetValueDefinitions(SetupCode: Code[20]; var Definitions: JsonArray)
    var
        ProjectsEvents: Codeunit "Projects Events ori";
    begin
        ProjectsEvents.AddDefinition(Definitions, 'oldStatus', OldStatusLbl);
        ProjectsEvents.AddDefinition(Definitions, 'newStatus', NewStatusLbl);
        ProjectsEvents.AddDefinition(Definitions, 'projectNo', ProjectNoLbl);
        ProjectsEvents.AddDefinition(Definitions, 'taskNo', TaskNoLbl);
    end;

    /// <summary>Adds the defined values and nothing from the record.</summary>
    procedure BuildRequest(SetupCode: Code[20]; MainRecord: RecordRef; Values: JsonObject; var Data: JsonObject)
    var
        ProjectsEvents: Codeunit "Projects Events ori";
        Definitions: JsonArray;
    begin
        GetValueDefinitions(SetupCode, Definitions);
        ProjectsEvents.CopyDefinedValues(Definitions, Values, Data);
    end;

    /// <summary>Returns the newest usage line, or false when there is none or the user may not read usage lines.</summary>
    procedure GetSample(SetupCode: Code[20]; var MainRecord: RecordRef; var Values: JsonObject): Boolean
    var
        Usage: Record "TS Usage Line ori";
        ProjectsEvents: Codeunit "Projects Events ori";
    begin
        Usage.SecurityFiltering(SecurityFilter::Filtered);
        if not Usage.ReadPermission() then
            exit(false);
        if not Usage.FindLast() then
            exit(false);
        MainRecord.GetTable(Usage);
        Values := ProjectsEvents.UsageValues(Usage, UsualOldStatus(Usage.Status));
        exit(true);
    end;

    /// <summary>The status that normally comes before the given one.</summary>
    local procedure UsualOldStatus(Status: Enum "TS Usage Status ori"): Text
    var
        ProjectsEvents: Codeunit "Projects Events ori";
    begin
        case Status of
            Status::Submitted:
                exit(ProjectsEvents.StatusName(Status::Open));
            Status::Approved, Status::Rejected:
                exit(ProjectsEvents.StatusName(Status::Submitted));
            Status::Transferred:
                exit(ProjectsEvents.StatusName(Status::Approved));
            Status::Posted:
                exit(ProjectsEvents.StatusName(Status::Transferred));
        end;
    end;

    var
        OldStatusLbl: Label 'Status before the change: Open, Submitted, Approved, Rejected or Transferred. Empty for a new line.', Comment = 'is-IS=Staða fyrir breytinguna: Open, Submitted, Approved, Rejected eða Transferred. Autt fyrir nýja línu.';
        NewStatusLbl: Label 'Status after the change: Open, Submitted, Approved, Rejected, Transferred or Posted.', Comment = 'is-IS=Staða eftir breytinguna: Open, Submitted, Approved, Rejected, Transferred eða Posted.';
        ProjectNoLbl: Label 'Project number on the time sheet line. Empty when the line is not for a project. The event cannot be filtered by project.', Comment = 'is-IS=Verkefnisnúmer á tímaskýrslulínunni. Autt ef línan er ekki á verkefni. Ekki er hægt að sía atburðinn eftir verkefni.';
        TaskNoLbl: Label 'Project task number on the time sheet line. Empty when the line is not for a project.', Comment = 'is-IS=Verkhlutanúmer á tímaskýrslulínunni. Autt ef línan er ekki á verkefni.';
}
