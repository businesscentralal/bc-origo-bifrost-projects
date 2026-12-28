namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Prevents generic Data.Records.Set calls from changing Projects Setup, except in setup mode, and describes the setup mode scope of this app (#326).</summary>
codeunit 70013503 "Projects Setup Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsTableWriteRestrictedForDataRecords, '', false, false)]
    local procedure RestrictSetupTable(TableNo: Integer; var IsRestricted: Boolean)
    var
        BifrostSetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        if TableNo <> Database::"Projects Setup ori" then
            exit;
        if BifrostSetupMode.IsActive() then
            exit;
        IsRestricted := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Bifrost Setup Mode ori", OnCollectSetupModeScope, '', false, false)]
    local procedure AppendSetupModeScope(var ScopeText: TextBuilder)
    var
        ScopeLbl: Label 'Bifrost Projects: setup mode opens Data.Records.Set writes for Projects Setup, for the project link of purchase lines (project, project task, project line type and project planning line) and for all fields of project follow-up requests and their lines. The write restrictions on field visits and their signatures, time sheet usage lines, time sheets, their details and archives, and time sheet posting entries stay in force. Explicit Field Access rows and Business Central permissions and validation still apply.', Comment = 'is-IS=Bifrost Projects: Uppsetningarhamur opnar skrif með Data.Records.Set fyrir uppsetningu verkefna, verkefnistengingu innkaupalína (verkefni, verkhluta, tegund verkefnislínu og áætlunarlínu verkefnis) og alla reiti eftirfylgnibeiðna verkefna og lína þeirra. Skrifhömlur á vettvangsheimsóknum og undirskriftum þeirra, notkunarlínum tímaskýrslna, tímaskýrslum, sundurliðun þeirra og geymslu og bókunarfærslum tímaskýrslna gilda áfram. Skráðar línur reitaaðgangs og heimildir og sannprófun Business Central gilda einnig áfram.';
    begin
        ScopeText.AppendLine(ScopeLbl);
    end;
}
