namespace Origo.Bifrost.Projects;

using Microsoft.Projects.Resources.Resource;
using Origo.Bifrost;

/// <summary>Issue #176: one rule for every Projects type that resolves the caller's own resource when resourceNo is omitted.
/// Order: (a) the Resource No. of the caller's Bifröst user setup when that resource exists, (b) otherwise the single resource the caller owns.
/// A setup resource the caller does not own is refused, never replaced silently; several owned resources are refused with the list.</summary>
codeunit 70013494 "Proj. Caller Resource ori"
{
    Access = Internal;

    var
        SetupNextLbl: Label 'Fix Resource No. in your Bifröst user setup, or send resourceNo.', Comment = 'is-IS=Lagaðu forðanúmerið í Bifröst-notandauppsetningunni þinni, eða sendu resourceNo.';
        ChooseWhenLbl: Label 'resourceNo is missing, you own more than one time sheet resource and your Bifröst user setup names none of them; expected lists them.', Locked = true;
        SetupWhenLbl: Label 'resourceNo is missing and your Bifröst user setup names a resource you do not own or that does not use time sheets.', Locked = true;

    /// <summary>Resolves the caller's resource without an explicit resourceNo. Returns true with ResourceNo set.
    /// Returns false with a refusal written (setup resource not usable, or several owned resources), or with NoneOwned = true and no refusal written: the caller then keeps its own "no resource" refusal.</summary>
    procedure ResolveOmitted(var Argument: Record "Message Argument ori"; RequireTimeSheet: Boolean; RefusalText: Text; var ResourceNo: Code[20]; var NoneOwned: Boolean): Boolean
    begin
        exit(ResolveOmittedWithSetup(Argument, SetupResourceNo(), RequireTimeSheet, RefusalText, ResourceNo, NoneOwned));
    end;

    /// <summary>Same as ResolveOmitted with the setup Resource No. given; the seam lets tests prove the setup rules.</summary>
    procedure ResolveOmittedWithSetup(var Argument: Record "Message Argument ori"; SetupNo: Code[20]; RequireTimeSheet: Boolean; RefusalText: Text; var ResourceNo: Code[20]; var NoneOwned: Boolean): Boolean
    var
        Resource: Record Resource;
        Owned: Text;
    begin
        NoneOwned := false;
        ResourceNo := '';
        // (a) A setup Resource No. that names no existing resource counts as no setup.
        if SetupNo <> '' then
            if Resource.Get(SetupNo) then begin
                if (CallerId() = '') or (UpperCase(Resource."Time Sheet Owner User ID") <> CallerId()) or (RequireTimeSheet and not Resource."Use Time Sheet") then begin
                    Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, RefusalText, 'resourceNo', Resource."No.", '', SetupNextLbl);
                    exit(false);
                end;
                ResourceNo := Resource."No.";
                exit(true);
            end;
        // (b) The single resource the caller owns.
        Clear(Resource);
        Resource.ReadIsolation := IsolationLevel::ReadCommitted;
        Resource.SetCurrentKey("No.");
        Resource.SetRange("Time Sheet Owner User ID", CallerId());
        if RequireTimeSheet then
            Resource.SetRange("Use Time Sheet", true);
        if (CallerId() = '') or not Resource.FindSet() then begin
            NoneOwned := true;
            exit(false);
        end;
        ResourceNo := Resource."No.";
        if Resource.Next() = 0 then
            exit(true);
        ResourceNo := '';
        Resource.FindSet();
        repeat
            if Owned <> '' then
                Owned += ', ';
            Owned += Resource."No.";
        until Resource.Next() = 0;
        Argument.RespondWithError("Bifrost Error Code ori"::ConflictingIdentifiers, RefusalText, 'resourceNo', '', Owned, ChooseNext());
        exit(false);
    end;

    /// <summary>Documents both refusals of the rule for the types that need a time sheet resource. The fix texts are the next steps served in the refusals.</summary>
    procedure AddErrors(var Errors: JsonArray)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, SetupWhenLbl, SetupNextLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ChooseWhenLbl, ChooseNext()));
    end;

    /// <summary>Next step of the several-resources refusal.</summary>
    procedure ChooseNext(): Text
    var
        VisitContract: Codeunit "Proj. Visit Contract ori";
    begin
        exit(VisitContract.ChooseNext());
    end;

    /// <summary>Next step of the setup refusal.</summary>
    procedure SetupNext(): Text
    begin
        exit(SetupNextLbl);
    end;

    local procedure SetupResourceNo(): Code[20]
    var
        CallerUserSetup: Codeunit "Caller User Setup ori";
    begin
        // #176 change 1(a): the caller's own Bifröst user setup Resource No. through the public Foundation getter (core#1914, Foundation 28.0.26.0).
        exit(CallerUserSetup.GetCallerResourceNo());
    end;

    local procedure CallerId(): Code[50]
    begin
        exit(CopyStr(UpperCase(UserId()), 1, 50));
    end;
}
