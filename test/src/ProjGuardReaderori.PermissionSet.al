namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.TimeSheet;
using Microsoft.Purchases.Document;
using Microsoft.Sales.Customer;

/// <summary>
/// #312: a user with data rights on native tables and no object of the Projects app. Used on top of Foundation's
/// BIFROST DashView ori or BIFROST API ori, which this app does not extend.
/// </summary>
permissionset 97197 "ProjGuardReader ori"
{
    Assignable = false;
    Access = Internal;

    Permissions =
        // Execute on table objects only, for Foundation's and Business Central's own triggers. It gives no data and no codeunit.
        table * = X,
        tabledata Customer = R,
        tabledata "Purchase Line" = RIMD,
        // The rights are there, so a refusal of these tables can only come from the guards.
        tabledata "Time Sheet Header" = RIMD,
        tabledata "Time Sheet Line" = R,
        tabledata "Time Sheet Detail" = R,
        tabledata "Time Sheet Comment Line" = R,
        tabledata "Time Sheet Posting Entry" = R,
        tabledata "Time Sheet Header Archive" = R,
        tabledata "Time Sheet Line Archive" = R,
        tabledata "Time Sheet Detail Archive" = R,
        tabledata "Time Sheet Cmt. Line Archive" = R,
        codeunit "Library - Lower Permissions" = X,
        codeunit System.TestLibraries.Utilities."Library Assert" = X,
        codeunit System.TestLibraries.Security.AccessControl."Permissions Mock" = X;
}
