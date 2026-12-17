namespace Origo.Bifrost.Projects;

using Microsoft.Projects.Project.Journal;

/// <summary>Indexes waiting time-sheet days across every project journal batch for duplicate checks.</summary>
tableextension 70013489 "TS Journal Source ori" extends "Job Journal Line"
{
    keys
    {
        key(TSSource172ori; "Time Sheet No.", "Time Sheet Line No.", "Time Sheet Date")
        {
        }
    }
}
