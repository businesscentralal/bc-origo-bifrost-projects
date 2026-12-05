namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost.Projects;

/// <summary>Turns on every Projects domain in the test company (#113): new companies start with all domains off, and the component tests exercise every domain. Domain tests switch domains off themselves.</summary>
codeunit 97192 "Projects Test Install ori"
{
    Access = Internal;
    Subtype = Install;

    trigger OnInstallAppPerCompany()
    var
        Setup: Record "Projects Setup ori";
    begin
        Setup.InsertIfNotExists();
        Setup.Get();
        Setup."Project Operations" := true;
        Setup."Time Sheets" := true;
        Setup."Time Sheet Usage" := true;
        Setup."Field Service and Van" := true;
        Setup."Follow-up Requests" := true;
        Setup."Reports and Statistics" := true;
        Setup.Modify(true);
    end;
}
