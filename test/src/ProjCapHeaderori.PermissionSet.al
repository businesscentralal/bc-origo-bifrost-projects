namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.TimeSheet;

/// <summary>Test-only role: the two time sheet header reads that ProjCapNoHeader ori lacks.</summary>
permissionset 97103 "ProjCapHeader ori"
{
    Assignable = false;
    Permissions = tabledata "Time Sheet Header" = R,
        tabledata "Time Sheet Header Archive" = R;
}
