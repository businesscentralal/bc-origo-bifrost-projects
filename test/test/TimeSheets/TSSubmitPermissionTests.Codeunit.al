namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Origo.Bifrost.Projects.Test;
using System.TestLibraries.Utilities;

/// <summary>Submit is hidden and refused for a read-only caller before any write.</summary>
codeunit 97151 "TS Submit Permission Tests"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    [Test]
    procedure Scenario_AC07_ReadOnly_DisabledAndDenied()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Library: Codeunit "Projects Test Library ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Assert: Codeunit "Library Assert";
        Impl: Codeunit "TS Sheet Submit Impl ori";
        NativeMgt: Codeunit "TS Native Mgt ori";
        Response: JsonObject;
    begin
        // [GIVEN] The read role has read rights but no line write permission.
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        TempArgument.Type := "Message Type ori"::"Projects.TimeSheet.Submit";
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.ID := CreateGuid();
        TempArgument.Insert();
        // [WHEN] Discovery and execution check the actual restricted caller.
        Assert.IsFalse(Impl.IsEnabled(), 'Read-only caller must not see Submit enabled.');
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
        NativeMgt.ExecuteSubmit(TempArgument);
        Response := TempArgument.GetResponseJson();
        // [THEN] The refusal identifies the permission set, before resolving any input.
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'Read role must be denied.');
        Assert.AreEqual(Library.LocalizedText('Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets.', 'Úthlutaðu heimildasamstæðunum BIFROST Full ori og PROJ TS ADMIN ori.'), Response.GetText('nextStep'), 'Name the assignable feature set.');
    end;
    [Test]
    procedure Scenario_AC07_NoDetailWrite_DisabledAndDenied()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Library: Codeunit "Projects Test Library ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Assert: Codeunit "Library Assert";
        Impl: Codeunit "TS Sheet Submit Impl ori";
        NativeMgt: Codeunit "TS Native Mgt ori";
        Response: JsonObject;
    begin
        // [GIVEN] Line write rights but only read rights on the details modified by BC's line trigger.
        LowerPermissions.PushPermissionSetWithoutDefaults('TS SUBMIT LINE ONLY');
        TempArgument.Type := "Message Type ori"::"Projects.TimeSheet.Submit";
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.ID := CreateGuid();
        TempArgument.Insert();
        // [WHEN] The transitive native write check runs before input resolution.
        Assert.IsFalse(Impl.IsEnabled(), 'Missing detail writes must disable Submit even with line writes.');
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
        NativeMgt.ExecuteSubmit(TempArgument);
        Response := TempArgument.GetResponseJson();
        // [THEN] The refusal is PermissionDenied, never InvalidLine after a partial write.
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'Native detail write permission must be checked.');
        Assert.AreEqual(Library.LocalizedText('Assign the BIFROST Full ori and PROJ TS ADMIN ori permission sets.', 'Úthlutaðu heimildasamstæðunum BIFROST Full ori og PROJ TS ADMIN ori.'), Response.GetText('nextStep'), 'Name the permission set.');
    end;
}
