namespace Origo.Bifrost.Projects;

using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;

/// <summary>Bound only while Projects.Project.Update validates the Bill-to customer (#307).</summary>
codeunit 70013433 "Proj. Bill-to Update ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;

    // Without a user interface the standard amount calculation reads xRec again from the database. The standard code
    // sets Line Amount to 0 before it recalculates, which then looks like a typed amount and becomes a 100% discount.
    // Saving the two amounts as 0 first makes the calculation start from the discount per cent, as on the Project Card.
    [EventSubscriber(ObjectType::Table, Database::Job, 'OnUpdateCostPricesOnRelatedJobPlanningLinesOnBeforeConfirmUpdate', '', false, false)]
    local procedure ResetSavedAmounts(var Job: Record Job; var ConfirmResult: Boolean; var IsHandled: Boolean)
    var
        PlanningLine: Record "Job Planning Line";
    begin
        if IsHandled then
            exit;
        PlanningLine.SetRange("Job No.", Job."No.");
        PlanningLine.SetFilter(Type, '<>%1', PlanningLine.Type::Text);
        PlanningLine.SetFilter("No.", '<>%1', '');
        if PlanningLine.FindSet(true) then
            repeat
                PlanningLine."Line Amount" := 0;
                PlanningLine."Total Price" := 0;
                PlanningLine.Modify(false);
            until PlanningLine.Next() = 0;
        ConfirmResult := true;
        IsHandled := true;
    end;
}
