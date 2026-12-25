namespace Origo.Bifrost.Projects;

using Microsoft.Assembly.Document;
using Microsoft.Finance.Dimension;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Finance.Currency;
using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Foundation.NoSeries;
using Microsoft.Foundation.UOM;
using Microsoft.Pricing.Calculation;
using Microsoft.Pricing.PriceList;
using Microsoft.Projects.Project.Pricing;
using Microsoft.Manufacturing.Setup;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Setup;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Resources.Ledger;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.Resources.Setup;
using Microsoft.Projects.TimeSheet;
using Microsoft.Purchases.Setup;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Setup;
using Microsoft.Utilities;
using System.Security.User;

/// <summary>
/// Convenience bundle for the time-sheet posting role (#38, Architect ruling C, 18.11.2026). Direct tabledata.
/// Posting is separated by journal and posting rights: only this set carries the journal, ledger and register data a post needs.
/// Assign together with BIFROST Read ori. Grants the Projects.TimeSheet.Post and .Archive types; #38 PR (b) adds PreviewPost and the one-call Post here.
/// </summary>
permissionset 70013588 "PROJ TS POST ori"
{
    Assignable = true;
    Caption = 'Projects Time Sheet Post', Comment = 'is-IS=Verkefni - bókun tímaskýrslna';
    Permissions =
        report "Suggest Job Jnl. Lines" = X,
        tabledata "Manufacturing Setup" = R,
        tabledata Customer = R,
        tabledata "Assemble-to-Order Link" = R,
        tabledata "Sales & Receivables Setup" = R,
        tabledata "Purchases & Payables Setup" = R,
        tabledata "Default Dimension" = R,
        tabledata "Default Dimension Priority" = R,
        tabledata "Job Task Dimension" = R,
        tabledata Dimension = R,
        tabledata "Dimension Value" = R,
        tabledata "Dimension Combination" = R,
        tabledata "Dimension Value Combination" = R,
        tabledata "Unit of Measure" = R,
        tabledata "Resource Unit of Measure" = R,
        tabledata "Resource Group" = R,
        tabledata "Work Type" = R,
        tabledata "Job Posting Group" = R,
        tabledata "Job Resource Price" = R,
        tabledata "Price Calculation Setup" = R,
        tabledata "Price List Header" = R,
        tabledata "Price List Line" = R,
        tabledata "General Posting Setup" = R,
        tabledata "G/L Account" = R,
        tabledata Currency = R,
        tabledata "Currency Exchange Rate" = R,
        codeunit "TS Journal Contract ori" = X,
        codeunit "TS Journal Mgt ori" = X,
        codeunit "TS Journal Suggest ori" = X,
        codeunit "TS Journal Context ori" = X,
        codeunit "TS Journal Runner ori" = X,
        codeunit "TS Journal Subscribers ori" = X,
        codeunit "TS Preview Post Impl ori" = X,
        codeunit "TS Transfer Journal Impl ori" = X,

        codeunit "TS Native Mgt ori" = X,
        codeunit "TS Native Context ori" = X,
        codeunit "TS Native Runner ori" = X,
        codeunit "TS Contract Parts ori" = X,
        codeunit "TS Bulk Mgt ori" = X,
        codeunit "TS Post Confirm ori" = X,
        codeunit "TS Sheet Post Impl ori" = X,
        codeunit "TS Sheet Archive Impl ori" = X,
        tabledata "Time Sheet Header" = RIMD,
        tabledata "Time Sheet Line" = RIMD,
        tabledata "Time Sheet Detail" = RIMD,
        tabledata "Time Sheet Comment Line" = RIMD,
        tabledata "Time Sheet Posting Entry" = RIMD,
        tabledata "Time Sheet Header Archive" = RIMD,
        tabledata "Time Sheet Line Archive" = RIMD,
        tabledata "Time Sheet Detail Archive" = RIMD,
        tabledata "Time Sheet Cmt. Line Archive" = RIMD,
        tabledata "Job Journal Template" = R,
        tabledata "Job Journal Batch" = R,
        tabledata "Job Journal Line" = RIMD,
        tabledata Resource = R,
        tabledata "Resources Setup" = R,
        tabledata "User Setup" = R,
        tabledata Job = RIMD,
        tabledata "Job Task" = R,
        tabledata "General Ledger Setup" = R,
        tabledata "Jobs Setup" = R,
        tabledata "Job Ledger Entry" = RIMD,
        tabledata "Job Planning Line" = RIMD,
        tabledata "Job Planning Line Invoice" = R,
        tabledata "Job Register" = RIMD,
        tabledata "Res. Ledger Entry" = RIMD,
        tabledata "Resource Register" = RIMD,
        tabledata "No. Series" = R,
        tabledata "No. Series Line" = RIMD,
        tabledata "Job Entry No." = rim,
        tabledata "Job Usage Link" = RI,
        tabledata "Dimension Set Entry" = Ri,
        tabledata "Dimension Set Tree Node" = rim;
}
