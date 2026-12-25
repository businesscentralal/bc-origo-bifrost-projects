namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Registers the Projects setup guide in Foundation's application registry.</summary>
codeunit 70013501 "Projects Registration ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"App Registry ori", OnRegisterApps, '', false, false)]
    local procedure RegisterApp(var Apps: Record "Registered App ori" temporary)
    var
        Registry: Codeunit "App Registry ori";
        AppInfo: ModuleInfo;
    begin
        NavApp.GetCurrentModuleInfo(AppInfo);
        // HttpRequired = false: no HttpClient in app/src (licensing calls are Foundation's and do not count).
        Registry.AddApp(Apps, AppInfo.Id(), CopyStr(AppInfo.Name(), 1, 250), Page::"Projects Setup Wizard ori", false);
    end;
}
