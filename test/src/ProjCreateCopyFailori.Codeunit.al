namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.Project.Job;

/// <summary>Test-only subscriber that fails the insert of one copied task to prove the Create rollback (#121 AC05).</summary>
codeunit 97193 "Proj Create Copy Fail ori"
{
    EventSubscriberInstance = Manual;
    var
        FailJobNo: Code[20];
        FailTaskNo: Code[20];

    /// <summary>Names the task whose insert must fail.</summary>
    procedure SetFailure(JobNo: Code[20]; TaskNo: Code[20])
    begin
        FailJobNo := JobNo;
        FailTaskNo := TaskNo;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Job Task", 'OnAfterInsertEvent', '', false, false)]
    local procedure FailInsert(var Rec: Record "Job Task"; RunTrigger: Boolean)
    var
        InjectedErr: Label 'Injected task insert failure.';
    begin
        if (FailJobNo <> '') and (Rec."Job No." = FailJobNo) and (Rec."Job Task No." = FailTaskNo) then
            Error(InjectedErr);
    end;
}
