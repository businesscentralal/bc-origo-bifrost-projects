namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.Resources.Ledger;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using Origo.Bifrost.Projects;

/// <summary>Test-only role: every native read of the capacity call except the two time sheet headers.</summary>
permissionset 97102 "ProjCapNoHeader ori"
{
    Assignable = false;
    Permissions = tabledata "Projects Setup ori" = R,
        tabledata "Message Argument ori" = RIMD,
        tabledata Resource = R,
        tabledata "Resource Group" = R,
        tabledata "Res. Capacity Entry" = R,
        tabledata "Res. Ledger Entry" = R,
        tabledata "Time Sheet Detail" = R,
        tabledata "Time Sheet Detail Archive" = R,
        codeunit "Projects Gate ori" = X,
        codeunit "Projects Followup Input ori" = X,
        codeunit "Projects Capacity ori" = X;
}
