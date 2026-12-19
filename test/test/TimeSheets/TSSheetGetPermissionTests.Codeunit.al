namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>Projects #49: native read permissions remain mandatory even with Foundation Read.</summary>
codeunit 97165 "TS Sheet Get Permission Tests"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    /// <summary>Discovery and execution both refuse callers lacking native table reads.</summary>
    [Test]
    procedure AC02_MissingNativeRead_Denied()
    var
        Impl: Codeunit "TS Sheet Get Impl ori";
        Dispatcher: Codeunit "Dispatcher ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Assert: Codeunit "Library Assert";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseText: Text;
        ContentType: Text[100];
        Response: JsonObject;
    begin
        // [GIVEN] The caller has Foundation Read without native time-sheet read permissions.
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        // [WHEN] Discovery and execution evaluate the native permissions.
        Assert.IsFalse(Impl.IsEnabled(), 'Discovery requires native reads.');
        RequestContent.AddText('{}');
        Dispatcher.Execute("Message Type ori"::"Projects.TimeSheet.Get", "Message Version ori"::"1.0", '', 'XGET222PERM', 'application/json', RequestContent, ResponseContent, ContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
        // [THEN] The error is typed, actionable and contains no data.
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'Native permissions required.');
        Assert.AreNotEqual('', Response.GetText('nextStep'), 'Actionable refusal.');
        Assert.IsFalse(Response.Contains('timeSheets'), 'No data returned.');
    end;
}
