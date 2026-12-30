namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Follow-up Request Status Changed: reported for a new request and when a request is converted or rejected (#270).</summary>
codeunit 70013495 "Proj. Follow-up Status Evt ori" implements "Bifrost Event ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>The table that a listener can filter.</summary>
    procedure GetMainTableId(SetupCode: Code[20]): Integer
    begin
        exit(Database::"Proj. Follow-up Request ori");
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
        ProjectsEvents.AddDefinition(Definitions, 'convertedTaskNo', ConvertedTaskNoLbl);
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

    /// <summary>Returns the newest follow-up request, or false when there is none or the user may not read requests.</summary>
    procedure GetSample(SetupCode: Code[20]; var MainRecord: RecordRef; var Values: JsonObject): Boolean
    var
        Request: Record "Proj. Follow-up Request ori";
        ProjectsEvents: Codeunit "Projects Events ori";
        OldStatus: Text;
    begin
        Request.SecurityFiltering(SecurityFilter::Filtered);
        if not Request.ReadPermission() then
            exit(false);
        if not Request.FindLast() then
            exit(false);
        if Request.Status <> Request.Status::Open then
            OldStatus := ProjectsEvents.StatusName(Request.Status::Open);
        MainRecord.GetTable(Request);
        Values := ProjectsEvents.FollowUpValues(Request, OldStatus);
        exit(true);
    end;

    var
        OldStatusLbl: Label 'Status before the change: Open. Empty for a new request.', Comment = 'is-IS=Staða fyrir breytinguna: Open. Autt fyrir nýja beiðni.';
        NewStatusLbl: Label 'Status after the change: Open, Converted or Rejected.', Comment = 'is-IS=Staða eftir breytinguna: Open, Converted eða Rejected.';
        ProjectNoLbl: Label 'Project number of the request.', Comment = 'is-IS=Verkefnisnúmer beiðninnar.';
        TaskNoLbl: Label 'Project task number of the request.', Comment = 'is-IS=Verkhlutanúmer beiðninnar.';
        ConvertedTaskNoLbl: Label 'Project task that holds the work after the request is converted. Empty until then.', Comment = 'is-IS=Verkhlutinn sem geymir vinnuna eftir að beiðninni er umbreytt. Autt þangað til.';
}
