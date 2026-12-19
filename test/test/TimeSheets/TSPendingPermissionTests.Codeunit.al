namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Globalization;
using System.TestLibraries.Utilities;

/// <summary>Exercises the real native permission refusal under restrictive permissions.</summary>
codeunit 97150 "TS Pending Permission Tests"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    /// <summary>Names the assignable Projects role in the English native permission refusal.</summary>
    [Test]
    procedure Scenario_AC05_EnglishNoNativeRead_NamesProjectsRole()
    begin
        // Story #59, AC05 | Time: independent of dates | Risk: None
        AssertPermissionHint(1033, 'Assign the PROJ TS ADMIN ori permission set together with BIFROST Read ori or BIFROST Full ori.');
    end;

    /// <summary>Names the same role in the Icelandic native permission refusal.</summary>
    [Test]
    procedure Scenario_AC05_IcelandicNoNativeRead_NamesProjectsRole()
    begin
        // Story #59, AC05 | Time: independent of dates | Risk: None
        AssertPermissionHint(1039, 'Úthlutaðu heimildasamstæðunni PROJ TS ADMIN ori ásamt BIFROST Read ori eða BIFROST Full ori.');
    end;

    local procedure AssertPermissionHint(LanguageId: Integer; ExpectedHint: Text)
    var
        UserSetup: Record "User Setup ori";
        Impl: Codeunit "TS Pending Approval ori";
        Dispatcher: Codeunit "Dispatcher ori";
        Language: Codeunit Language;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Assert: Codeunit "Library Assert";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseText: Text;
        ContentType: Text[100];
        Response: JsonObject;
        PreviousLanguageCode: Code[10];
        HadUserSetup: Boolean;
    begin
        // [GIVEN] The Foundation roles without Projects native time-sheet data grants (Full only lets the test edit Foundation's user setup).
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('BIFROST Full ori');
        // [GIVEN] Dispatcher resolves the language from Foundation's user setup (issue #204 AC4).
        HadUserSetup := UserSetup.Get(UserSecurityId());
        if not HadUserSetup then begin
            UserSetup."User Security ID" := UserSecurityId();
            UserSetup.Insert(false);
        end;
        PreviousLanguageCode := UserSetup."Language Code";
        UserSetup."Language Code" := Language.GetLanguageCode(LanguageId);
        UserSetup.Modify(false);
        // [WHEN] Discovery and execution check all native read permissions.
        Assert.IsFalse(Impl.IsEnabled(), 'Missing native reads disable discovery.');
        RequestContent.AddText('{}');
        Dispatcher.Execute("Message Type ori"::"Projects.PendingApproval.Get", "Message Version ori"::"1.0", '', 'XGET204PERM', 'application/json', RequestContent, ResponseContent, ContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
        // [THEN] Refusal precedes data access and identifies the assignable Projects role.
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'Permission denial.');
        Assert.AreEqual(ExpectedHint, Response.GetText('nextStep'), 'Localized Projects permission hint.');
        if HadUserSetup then begin
            UserSetup."Language Code" := PreviousLanguageCode;
            UserSetup.Modify(false);
        end else
            UserSetup.Delete(false);
    end;

    /// <summary>#65: BIFROST Read ori together with PROJ TS ADMIN ori enables the pending-approval read again.</summary>
    [Test]
    procedure Scenario_65_ReadAndAdmin_EnablesPendingApproval()
    var
        Impl: Codeunit "TS Pending Approval ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Assert: Codeunit "Library Assert";
    begin
        // [GIVEN] The Foundation Read role and the Base App data set.
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('PROJ TS ADMIN ori');
        // [WHEN] Discovery checks the native read permissions.
        // [THEN] The type is enabled.
        Assert.IsTrue(Impl.IsEnabled(), 'BIFROST Read ori and PROJ TS ADMIN ori grant every native read the type needs.');
    end;
}
