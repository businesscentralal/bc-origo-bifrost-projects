namespace Origo.Bifrost.Projects;

using Microsoft.Projects.TimeSheet;

/// <summary>Opens the usage lines of the selected time sheet (#347).</summary>
pageextension 70013506 "Mgr. Time Sheet List Usage ori" extends "Manager Time Sheet List"
{
    actions
    {
        addlast("&Time Sheet")
        {
            action(UsageLinesori)
            {
                AccessByPermission = page "TS Usage Lines ori" = X;
                ApplicationArea = All;
                Caption = 'Usage Lines', Comment = 'is-IS=Notkunarlínur';
                ToolTip = 'Open the items and resources recorded as used on this time sheet.', Comment = 'is-IS=Opna vörur og forða sem skráð eru sem notkun á þessari tímaskýrslu.';
                Image = ResourceJournal;
                RunObject = page "TS Usage Lines ori";
                RunPageLink = "Time Sheet No." = field("No.");
            }
        }
        addlast(Category_Process)
        {
            actionref(UsageLinesPromotedori; UsageLinesori)
            {
            }
        }
    }
}
