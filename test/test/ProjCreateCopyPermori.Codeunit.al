namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.Project.Job;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>Issue #121 AC04: a caller without native task insert is refused before anything is inserted.</summary>
codeunit 97159 "Proj Create Copy Perm ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    [Test]
    procedure AC04_NoTaskInsert_IsPermissionDenied()
    var
        Project: Record Job;
        Lower: Codeunit "Library - Lower Permissions";
        Library: Codeunit "Projects Test Library ori";
        Assert: Codeunit "Library Assert";
        Source: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        TargetNo: Code[20];
    begin
        Lower.PushPermissionSetWithoutDefaults('SUPER');
        Source := Library.NewProjectRequest();
        Library.AssertStatus(Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Source), 'Success');
        TargetNo := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20);
        Request.Add('projectNo', TargetNo);
        Request.Add('billToCustomerNo', Source.GetText('projectNo'));
        Request.Add('copyTasksFrom', Source.GetText('projectNo'));
        Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        Lower.AddPermissionSet('ProjCopyNoInsert ori');
        Response := Library.ExecuteNative("Message Type ori"::"Projects.Project.Create", Request);
        Lower.PushPermissionSetWithoutDefaults('SUPER');
        Library.AssertStatus(Response, 'Error');
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'Missing task insert refused');
        Assert.IsFalse(Project.Get(TargetNo), 'Nothing inserted');
    end;
}
