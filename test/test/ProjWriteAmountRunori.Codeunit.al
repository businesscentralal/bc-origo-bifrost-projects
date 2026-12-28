namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.Project.Planning;

/// <summary>
/// While bound, planning line amounts are calculated as in a session without a user interface, like a web service call.
/// There the standard UpdateAmountsAndDiscounts reads xRec again from the database before it calculates. The tests run in a
/// session with a user interface, and the isolated test runner refuses background sessions. So the standard calculation
/// is run here on a copy of the line, with xRec set to the saved row.
/// </summary>
codeunit 97135 "Proj. Write Amount Run ori"
{
    EventSubscriberInstance = Manual;

    var
        CurrentLine: Record "Job Planning Line";
        SavedLine: Record "Job Planning Line";
        Recalculating: Boolean;

    [EventSubscriber(ObjectType::Table, Database::"Job Planning Line", 'OnBeforeUpdateAmountsAndDiscounts', '', false, false)]
    local procedure CalculateAgainstSavedRow(var JobPlanningLine: Record "Job Planning Line"; xJobPlanningLine: Record "Job Planning Line"; var IsHandled: Boolean)
    var
        Recalculated: Record "Job Planning Line";
    begin
        if IsHandled then
            exit;
        if Recalculating then begin
            // Start the standard calculation from the values of the real line.
            JobPlanningLine := CurrentLine;
            exit;
        end;
        if not SavedLine.Get(xJobPlanningLine.RecordId()) then
            exit;

        CurrentLine := JobPlanningLine;
        Recalculated := JobPlanningLine;
        Recalculating := true;
        Recalculated.UpdateAllAmounts();
        Recalculating := false;

        JobPlanningLine."Line Amount" := Recalculated."Line Amount";
        JobPlanningLine."Line Amount (LCY)" := Recalculated."Line Amount (LCY)";
        JobPlanningLine."Line Discount %" := Recalculated."Line Discount %";
        JobPlanningLine."Line Discount Amount" := Recalculated."Line Discount Amount";
        JobPlanningLine."Line Discount Amount (LCY)" := Recalculated."Line Discount Amount (LCY)";
        IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Job Planning Line", 'OnBeforeUpdateAllAmounts', '', false, false)]
    local procedure UseSavedRowAsXRec(var xJobPlanningLine: Record "Job Planning Line")
    begin
        if Recalculating then
            xJobPlanningLine := SavedLine;
    end;
}
