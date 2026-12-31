namespace Origo.Bifrost.Projects;

using Microsoft.Projects.TimeSheet;

/// <summary>Opens the usage lines of the time sheet on the card (#347).</summary>
pageextension 70013505 "Time Sheet Card Usage ori" extends "Time Sheet Card"
{
    actions
    {
        addlast(navigation)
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
