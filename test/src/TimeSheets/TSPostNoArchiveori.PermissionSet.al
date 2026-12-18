namespace Origo.Bifrost.Projects.Test;

using Microsoft.Finance.Dimension;
using Microsoft.Foundation.NoSeries;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Resources.Journal;
using Microsoft.Projects.Resources.Ledger;
using Microsoft.Projects.TimeSheet;

/// <summary>#173: test-only posting rights without the time sheet archive tables, for the archive=true preflight refusal.</summary>
permissionset 97100 "TSPostNoArchive ori"
{
    Assignable = false;
    Permissions = tabledata * = R,
        tabledata "Time Sheet Header" = RIMD,
        tabledata "Time Sheet Line" = RIMD,
        tabledata "Time Sheet Detail" = RIMD,
        tabledata "Time Sheet Comment Line" = RIMD,
        tabledata "Time Sheet Posting Entry" = RIMD,
        tabledata "Job Journal Line" = RIMD,
        tabledata Job = RIMD,
        tabledata "Job Ledger Entry" = RIMD,
        tabledata "Job Planning Line" = RIMD,
        tabledata "Job Register" = RIMD,
        tabledata "No. Series Line" = RIMD,
        tabledata "Res. Ledger Entry" = RIMD,
        tabledata "Resource Register" = RIMD,
        tabledata "Dimension Set Entry" = RIMD,
        tabledata "Dimension Set Tree Node" = RIMD,
        codeunit * = X,
        report * = X,
        page * = X;
}
