namespace Origo.Bifrost.Projects;

using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Posting;

/// <summary>Captures only ledger entries created by the currently bound native journal source.</summary>
codeunit 70013547 "Proj. Usage Entry Capture ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;

    var
        TempSource: Record "Job Journal Line" temporary;
        Entries: List of [Integer];

    /// <summary>Scopes the capture to one exact native journal source in this local binding.</summary>
    procedure ExpectSource(Journal: Record "Job Journal Line" temporary)
    begin
        TempSource := Journal;
    end;

    /// <summary>Returns the exact created ledger identifiers, including native cost-layer splits.</summary>
    procedure EntryNos() Result: JsonArray
    var
        EntryNo: Integer;
    begin
        foreach EntryNo in Entries do
            Result.Add(EntryNo);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Jnl.-Post Line", 'OnAfterJobLedgEntryInsert', '', false, false)]
    local procedure OnNativeLedgerInserted(var JobLedgerEntry: Record "Job Ledger Entry"; JobJournalLine: Record "Job Journal Line")
    begin
        if (JobJournalLine."Journal Template Name" <> TempSource."Journal Template Name") or
           (JobJournalLine."Journal Batch Name" <> TempSource."Journal Batch Name") or
           (JobJournalLine."Line No." <> TempSource."Line No.") or
           (JobJournalLine."Job No." <> TempSource."Job No.") or
           (JobJournalLine."Job Task No." <> TempSource."Job Task No.") or
           (JobJournalLine."Document No." <> TempSource."Document No.") then
            exit;
        if not Entries.Contains(JobLedgerEntry."Entry No.") then
            Entries.Add(JobLedgerEntry."Entry No.");
    end;

    // An API session cannot answer the native question, so unmatched usage is posted without a
    // link, as when the user answers Yes in the Project Journal. No planning line is created (#288).
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Link Usage", OnMatchUsageUnspecifiedOnBeforeConfirm, '', false, false)]
    local procedure PostUnmatchedUsage(JobPlanningLine: Record "Job Planning Line"; JobLedgerEntry: Record "Job Ledger Entry"; var Confirmed: Boolean)
    begin
        Confirmed := true;
    end;
}
