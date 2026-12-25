namespace Origo.Bifrost.Projects;

using Microsoft.Finance.GeneralLedger.Preview;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Posting;

/// <summary>Atomic suggestions followed, only in preview, by standard whole-batch posting.</summary>
codeunit 70013479 "TS Journal Runner ori"
{
    Access = Internal;

    trigger OnRun()
    begin
        RunOperation();
    end;

    [CommitBehavior(CommitBehavior::Error)]
    local procedure RunOperation()
    var
        Line: Record "Job Journal Line";
        Context: Codeunit "TS Journal Context ori";
        Suggest: Codeunit "TS Journal Suggest ori";
        JobPost: Codeunit "Job Jnl.-Post";
        CheckLine: Codeunit "Job Jnl.-Check Line";
        PreviewPosting: Codeunit "Gen. Jnl.-Post Preview";
        Request: JsonObject;
    begin
        Suggest.CreateLines();
        if not Context.IsPreview() then
            exit;
        Request := Context.GetRequest();
        Line.SetRange("Journal Template Name", Request.GetText('journalTemplate'));
        Line.SetRange("Journal Batch Name", Request.GetText('journalBatch'));
        if not Line.FindFirst() then
            PreviewPosting.ThrowError();
        repeat
            Context.SetSource(Line);
            CheckLine.RunCheck(Line);
        until Line.Next() = 0;
        Line.FindFirst();
        Context.SetSource(Line);
        JobPost.SetHideDialog(true);
        JobPost.SetSuppressCommit(true);
        // A direct call stays inside the preview runner's rollback transaction.
        JobPost.Run(Line);
        PreviewPosting.ThrowError();
    end;
}
