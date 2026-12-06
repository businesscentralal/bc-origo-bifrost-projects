namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Subscribes to Foundation app status discovery for Projects only (#135).</summary>
codeunit 70013458 "Projects App Status Subs ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Help Apps Events ori", OnGetAppStatus, '', false, false)]
    local procedure OnGetAppStatus(AppId: Guid; Detail: Boolean; var AppStatus: Codeunit "Help App Status ori")
    var
        ProjectsAppStatus: Codeunit "Projects App Status ori";
        Status: JsonObject;
    begin
        if ProjectsAppStatus.Compute(AppId, Detail, Status) then
            ProjectsAppStatus.Apply(Status, AppStatus);
    end;
}
