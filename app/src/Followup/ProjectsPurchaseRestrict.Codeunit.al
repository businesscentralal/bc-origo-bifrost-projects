namespace Origo.Bifrost.Projects;

using Microsoft.Purchases.Document;
using Origo.Bifrost;

/// <summary>Routes generic writes to purchase project-link fields to the dedicated safe project messages, except in setup mode (#326).</summary>
codeunit 70013545 "Projects Purchase Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsFieldWriteRestrictedForDataRecords, '', false, false)]
    local procedure RestrictPurchaseProjectFields(TableNo: Integer; FieldNo: Integer; Force: Boolean; var IsRestricted: Boolean)
    begin
        if IsClosedProjectLinkField(TableNo, FieldNo) then
            IsRestricted := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnGetDedicatedMessageTypeHintForField, '', false, false)]
    local procedure ProjectLinkHint(TableNo: Integer; FieldNo: Integer; var Hint: Text)
    begin
        if IsClosedProjectLinkField(TableNo, FieldNo) then
            Hint := 'Projects.PurchaseLine.Link, Projects.ItemUsage.Post';
    end;

    /// <summary>A project link field is closed unless setup mode is active for the calling source.</summary>
    local procedure IsClosedProjectLinkField(TableNo: Integer; FieldNo: Integer): Boolean
    var
        BifrostSetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        if not IsProjectLinkField(TableNo, FieldNo) then
            exit(false);
        exit(not BifrostSetupMode.IsActive());
    end;

    local procedure IsProjectLinkField(TableNo: Integer; FieldNo: Integer): Boolean
    var
        PurchaseLine: Record "Purchase Line";
    begin
        exit((TableNo = Database::"Purchase Line") and
             (FieldNo in [PurchaseLine.FieldNo("Job No."), PurchaseLine.FieldNo("Job Task No."), PurchaseLine.FieldNo("Job Line Type"), PurchaseLine.FieldNo("Job Planning Line No.")]));
    end;
}
