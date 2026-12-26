namespace Origo.Bifrost.Projects.Test;

using Microsoft.HumanResources.Absence;
using Microsoft.HumanResources.Employee;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.Resources.Setup;
using Microsoft.Projects.TimeSheet;
using Origo.Bifrost.Projects;

/// <summary>Projects #273: every read the time-sheet write guard and the domain gate need, without time-sheet line or detail writes.</summary>
permissionset 97101 "TSReadNoWrite ori"
{
    Assignable = false;
    Access = Internal;
    Permissions =
        tabledata "Projects Setup ori" = R,
        tabledata "Time Sheet Header" = R,
        tabledata "Time Sheet Line" = R,
        tabledata "Time Sheet Detail" = R,
        tabledata "Cause of Absence" = R,
        tabledata Employee = R,
        tabledata Resource = R,
        tabledata "Resources Setup" = R;
}
