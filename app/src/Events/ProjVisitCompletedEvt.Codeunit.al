namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Field Visit Completed: reported once, when a field visit gets the status Completed (#270).</summary>
codeunit 70013493 "Proj. Visit Completed Evt ori" implements "Bifrost Event ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>The table that a listener can filter.</summary>
    procedure GetMainTableId(SetupCode: Code[20]): Integer
    begin
        exit(Database::"Proj. Field Visit ori");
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

    /// <summary>Returns the newest completed visit, or false when there is none or the user may not read visits.</summary>
    procedure GetSample(SetupCode: Code[20]; var MainRecord: RecordRef; var Values: JsonObject): Boolean
    var
        Visit: Record "Proj. Field Visit ori";
        ProjectsEvents: Codeunit "Projects Events ori";
    begin
        Visit.SecurityFiltering(SecurityFilter::Filtered);
        if not Visit.ReadPermission() then
            exit(false);
        Visit.SetRange(Status, Visit.Status::Completed);
        if not Visit.FindLast() then
            exit(false);
        Visit.SetRange(Status);
        MainRecord.GetTable(Visit);
        Values := ProjectsEvents.VisitValues(Visit);
        exit(true);
    end;

    var
        ProjectNoLbl: Label 'Project number of the visit.', Comment = 'is-IS=Verkefnisnúmer heimsóknarinnar.';
        TaskNoLbl: Label 'Project task number of the visit.', Comment = 'is-IS=Verkhlutanúmer heimsóknarinnar.';
}
