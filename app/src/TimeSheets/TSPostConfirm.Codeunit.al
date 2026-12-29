namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Counts the project journal lines Projects.TimeSheet.Post would create, so the Foundation gate can confirm it (#54).</summary>
codeunit 70013582 "TS Post Confirm ori" implements "Msg Confirm ori"
{
    Access = Internal;

    /// <summary>Counts without writing; the count equals postedLines of a successful post.</summary>
    /// <param name="Argument">The request.</param>
    /// <param name="Count">Receives the number of project journal lines a post would create.</param>
    /// <param name="Summary">Receives a localized description of the counted lines.</param>
    /// <returns>False after a refusal: the post's own checks run first, so a call that cannot run is never offered for confirmation (#302).</returns>
    procedure GetConfirmCount(var Argument: Record "Message Argument ori"; var Count: Integer; var Summary: Text): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        NativeMgt: Codeunit "TS Native Mgt ori";
        LinesTxt: Label 'project journal lines for approved time sheet entries', Comment = 'is-IS=verkbókarlínur fyrir samþykktar tímaskýrslufærslur';
    begin
        Count := 0;
        Summary := LinesTxt;
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.TimeSheet.Post") then
            exit(false);
        if not NativeMgt.ValidatePost(Argument) then
            exit(false);
        // Same filters and selection as the post itself and PreviewPost (#173 AC6).
        if not TryCount(Argument.GetRequestJson(), Count) then
            Count := 0;
        exit(true);
    end;

    [TryFunction]
    local procedure TryCount(Request: JsonObject; var Count: Integer)
    var
        Suggest: Codeunit "TS Journal Suggest ori";
    begin
        Count := Suggest.CountSelected(Request);
    end;
}
