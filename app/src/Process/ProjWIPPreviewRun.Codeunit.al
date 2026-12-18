namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Runs Projects.WIP.PreviewPost through the native WIP posting and always rolls every write back (#183).
/// SingleInstance keeps the simulated result across the rollback error.</summary>
codeunit 70013491 "Proj. WIP Preview Run ori"
{
    Access = Internal;
    SingleInstance = true;
    TableNo = "Message Argument ori";

    var
        Result: JsonObject;
        HasResult: Boolean;
        RollbackErr: Label 'Projects WIP preview rollback.', Locked = true;

    trigger OnRun()
    begin
        RunPreview(Rec);
    end;

    [CommitBehavior(CommitBehavior::Error)]
    local procedure RunPreview(var Argument: Record "Message Argument ori")
    var
        WIP: Codeunit "Projects WIP ori";
    begin
        WIP.Execute(Argument);
        if not HasResult then
            SetResponse(Argument.GetResponseJson());
        // Always fail so the platform rolls back WIP, ledger, register and number series changes.
        Error(RollbackErr);
    end;

    /// <summary>Stores the simulated or refused response before the rollback.</summary>
    procedure SetResponse(Response: JsonObject)
    begin
        Result := Response.Clone().AsObject();
        HasResult := true;
    end;

    /// <summary>Returns true and the stored response when the preview reached its rollback point.</summary>
    procedure TakeResponse(var Response: JsonObject): Boolean
    var
        Found: Boolean;
    begin
        Found := HasResult and (GetLastErrorText() = RollbackErr);
        if Found then
            Response := Result.Clone().AsObject();
        Reset();
        exit(Found);
    end;

    /// <summary>Clears any stored preview state.</summary>
    procedure Reset()
    begin
        Clear(Result);
        HasResult := false;
    end;
}
