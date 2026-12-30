namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Opens the Projects pages that are not searchable from the Bifröst page (#342).</summary>
pageextension 70013504 "Bifrost Projects Setup ori" extends "Bifrost ori"
{
    actions
    {
        addlast(Category_Setup)
        {
            actionref(ProjectsSetup_Promoted; ProjectsSetup)
            {
            }
            actionref(ProjTechnicianSetup_Promoted; ProjTechnicianSetup)
            {
            }
        }
        addlast(Category_Tools)
        {
            actionref(TimeSheetUsageLines_Promoted; TimeSheetUsageLines)
            {
            }
        }
        addafter(BifrostSetup)
        {
            action(ProjectsSetup)
            {
                ApplicationArea = All;
                Caption = 'Projects Setup', Comment = 'is-IS=Uppsetning verkefna';
                ToolTip = 'Open the Projects setup for this company.', Comment = 'is-IS=Opna uppsetningu verkefna fyrir þetta fyrirtæki.';
                Image = Setup;
                RunObject = page "Projects Setup ori";
            }
            action(ProjTechnicianSetup)
            {
                AccessByPermission = page "Proj. Technician Setup ori" = X;
                ApplicationArea = All;
                Caption = 'Technician Setup', Comment = 'is-IS=Uppsetning tæknimanna';
                ToolTip = 'Open the van location and default bin of each technician.', Comment = 'is-IS=Opna bílstaðsetningu og sjálfgefið hólf hvers tæknimanns.';
                Image = ServiceSetup;
                RunObject = page "Proj. Technician Setup ori";
            }
        }
        addlast(NavTools)
        {
            action(TimeSheetUsageLines)
            {
                AccessByPermission = page "TS Usage Lines ori" = X;
                ApplicationArea = All;
                Caption = 'Time Sheet Usage Lines', Comment = 'is-IS=Notkunarlínur tímaskýrslna';
                ToolTip = 'Open the items and resources recorded as used on time sheets.', Comment = 'is-IS=Opna vörur og forða sem skráð eru sem notkun á tímaskýrslum.';
                Image = ResourceJournal;
                RunObject = page "TS Usage Lines ori";
            }
        }
    }
}
