namespace Origo.Bifrost.Projects.Test;

using Microsoft.Inventory.Item;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Resources.Resource;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>Follow-up lifecycle, refusal, preview and generic-write regression tests (#87).</summary>
codeunit 97198 "Proj. Follow-up Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    var
        Assert: Codeunit "Library Assert";
        Fixture: Codeunit "Proj. Follow-up Fixture ori";
        LastReplay: JsonObject;
        LastId: Integer;

    [Test]
    procedure Scenario_AC01_AC02_RequestPreviewConvert()
    var
        Header: Record "Proj. Follow-up Request ori";
        Task: Record "Job Task";
        Planning: Record "Job Planning Line";
        Manifest: JsonObject;
        Response: JsonObject;
        Request: JsonObject;
        Id: Integer;
    begin
        // [GIVEN] Raw project, item and caller resource, independent of demo data.
        Manifest := Fixture.Seed();
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest));
        Success(Response);
        Id := Response.GetInteger('requestId');
        Header.Get(Id);
        Assert.AreEqual(Header.Status::Open, Header.Status, 'Request stays open.');
        Assert.AreEqual(3, Header."Estimated Hours", 'Three hours retained.');
        Request.Add('projectNo', Manifest.GetText('projectNo'));
        Response := Run("Message Type ori"::"Projects.FollowUp.List", Request);
        Success(Response);
        Assert.AreEqual(1, Response.GetArray('requests').Count(), 'Manager sees own project.');
        Request := ConvertJson(Id, true);
        // [WHEN] Preview runs native task and planning triggers, then rolls back.
        Response := Run("Message Type ori"::"Projects.FollowUp.Convert", Request);
        Success(Response);
        Assert.AreEqual(2, Response.GetObject('created').GetArray('planningLines').Count(), 'Resource and item preview.');
        Assert.AreEqual('Open', Response.GetObject('request').GetText('status'), 'Preview reports the retained open request.');
        Assert.IsFalse(Task.Get(Manifest.GetText('projectNo'), '1100'), 'Preview creates no task.');
        Planning.SetRange("Job No.", Manifest.GetText('projectNo'));
        Assert.AreEqual(0, Planning.Count(), 'Preview creates no lines.');
        Header.Get(Id);
        Assert.AreEqual(Header.Status::Open, Header.Status, 'Preview retains Open.');
        Request.Replace('preview', false);
        // [THEN] Real conversion stores both planning keys and closes the request.
        Response := Run("Message Type ori"::"Projects.FollowUp.Convert", Request);
        Success(Response);
        Assert.IsTrue(Task.Get(Manifest.GetText('projectNo'), '1100'), 'Task exists.');
        Assert.AreEqual(2, Planning.Count(), 'Two native lines.');
        Header.Get(Id);
        Assert.AreEqual(Header.Status::Converted, Header.Status, 'Converted.');
        Assert.AreEqual('1100', Header."Converted Task No.", 'Linked task.');
        Assert.AreEqual(10000, Header."Resource Planning Line No.", 'Linked resource line.');
        Response := Run("Message Type ori"::"Projects.FollowUp.Convert", Request);
        Refused(Response, 'PreconditionFailed');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC03_RejectRetainsReason()
    var
        Header: Record "Proj. Follow-up Request ori";
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Id: Integer;
    begin
        Manifest := Fixture.Seed();
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest));
        Success(Response);
        Id := Response.GetInteger('requestId');
        Request.Add('requestId', Id);
        Request.Add('reason', 'Already covered');
        Response := Run("Message Type ori"::"Projects.FollowUp.Reject", Request);
        Success(Response);
        Header.Get(Id);
        Assert.AreEqual(Header.Status::Rejected, Header.Status, 'Rejected.');
        Assert.AreEqual('Already covered', Header."Rejection Reason", 'Reason retained.');
        Response := Run("Message Type ori"::"Projects.FollowUp.Reject", Request);
        Refused(Response, 'PreconditionFailed');
        Response := Run("Message Type ori"::"Projects.FollowUp.Convert", ConvertJson(Id, false));
        Refused(Response, 'PreconditionFailed');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC04_RefusalsLeaveNoRequests()
    var
        Header: Record "Proj. Follow-up Request ori";
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
    begin
        Manifest := Fixture.Seed();
        Request := RequestJson(Manifest);
        Request.Remove('description');
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'MissingParameter');
        Request := RequestJson(Manifest);
        Request.Replace('estimatedHours', 0);
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'InvalidParameterFormat');
        Request.Replace('estimatedHours', -1);
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'InvalidParameterFormat');
        Request := RequestJson(Manifest);
        Request.Add('preferredDate', '2026-02-30');
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'InvalidParameterFormat');
        Request := RequestJson(Manifest);
        Request.Add('surprise', true);
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'UnknownParameter');
        Request := RequestJson(Manifest);
        Request.Replace('projectNo', 'X87MISSING');
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'RecordNotFound');
        Request := RequestJson(Manifest);
        Request.Replace('taskNo', 'X87MISSING');
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'RecordNotFound');
        Header.SetRange("Project No.", Manifest.GetText('projectNo'));
        Assert.AreEqual(0, Header.Count(), 'All refusals leave no request.');
        Response := Run("Message Type ori"::"Projects.FollowUp.Convert", ConvertJson(2147483647, false));
        Refused(Response, 'RecordNotFound');
        Clear(Request);
        Request.Add('requestId', 2147483647);
        Request.Add('reason', 'Missing');
        Refused(Run("Message Type ori"::"Projects.FollowUp.Reject", Request), 'RecordNotFound');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC02_AC04_ConflictAndNativeRollback()
    var
        Item: Record Item;
        Task: Record "Job Task";
        Header: Record "Proj. Follow-up Request ori";
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Id: Integer;
    begin
        Manifest := Fixture.Seed();
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest));
        Success(Response);
        Id := Response.GetInteger('requestId');
        Request := ConvertJson(Id, false);
        Request.Replace('taskNo', '1000');
        Refused(Run("Message Type ori"::"Projects.FollowUp.Convert", Request), 'ConflictingIdentifiers');
        Item.Get(Manifest.GetText('itemNo'));
        Item.Blocked := true;
        Item.Modify(false);
        Request.Replace('taskNo', '1100');
        Refused(Run("Message Type ori"::"Projects.FollowUp.Convert", Request), 'BusinessCentralError');
        Assert.IsFalse(Task.Get(Manifest.GetText('projectNo'), '1100'), 'Native failure rolls task back.');
        Header.Get(Id);
        Assert.AreEqual(Header.Status::Open, Header.Status, 'Native failure leaves request open.');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC01_DuplicateAndExistingTask()
    var
        Header: Record "Proj. Follow-up Request ori";
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Id: Integer;
    begin
        Manifest := Fixture.Seed();
        Request := RequestJson(Manifest);
        Request.Add('clientRequestId', 'duplicate-key');
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", Request);
        Success(Response);
        Id := Response.GetInteger('requestId');
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", Request);
        Success(Response);
        Assert.AreEqual(Id, Response.GetInteger('requestId'), 'Duplicate returns the same request.');
        Header.SetRange("Project No.", Manifest.GetText('projectNo'));
        Assert.AreEqual(1, Header.Count(), 'No duplicate.');
        Request := ConvertJson(Id, false);
        Request.Replace('target', 'existingTask');
        Request.Remove('taskNo');
        Response := Run("Message Type ori"::"Projects.FollowUp.Convert", Request);
        Success(Response);
        Header.Get(Id);
        Assert.AreEqual('1000', Header."Converted Task No.", 'Uses original task by default.');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC07_ManagedFieldsAreRestricted()
    var
        Header: Record "Proj. Follow-up Request ori";
        Manifest: JsonObject;
        Response: JsonObject;
        Fields: JsonObject;
        Id: Integer;
        Dump: Text;
    begin
        Manifest := Fixture.Seed();
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest));
        Success(Response);
        Id := Response.GetInteger('requestId');
        Fields.Add('Status', 1);
        Response := GenericWrite(Id, Fields);
        Response.WriteTo(Dump);
        Assert.IsTrue(Dump.Contains('Projects.FollowUp.'), 'Dedicated operation hint.');
        Header.Get(Id);
        Assert.AreEqual(Header.Status::Open, Header.Status, 'Generic status write refused.');
        Clear(Fields);
        Fields.Add('ConvertedTaskNo_', 'HACKED');
        Response := GenericWrite(Id, Fields);
        Header.Get(Id);
        Assert.AreEqual('', Header."Converted Task No.", 'Generic result-key write refused.');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC08_HelpContractsBothLanguages()
    var
        MessageType: Enum "Message Type ori";
        Impl: Interface "Msg Interface ori";
        Contract: Interface "Msg Contract ori";
        Parameters: JsonArray;
        Errors: JsonArray;
        Overview: Text;
        OldLanguage: Integer;
        Language: Integer;
        Languages: List of [Integer];
        Types: List of [Enum "Message Type ori"];
    begin
        OldLanguage := GlobalLanguage();
        Types.Add("Message Type ori"::"Projects.FollowUp.Request");
        Types.Add("Message Type ori"::"Projects.FollowUp.List");
        Types.Add("Message Type ori"::"Projects.FollowUp.Convert");
        Types.Add("Message Type ori"::"Projects.FollowUp.Reject");
        Languages.Add(1033);
        Languages.Add(1039);
        foreach Language in Languages do begin
            GlobalLanguage(Language);
            foreach MessageType in Types do begin
                Impl := MessageType;
                Contract := MessageType;
                Clear(Parameters);
                Clear(Errors);
                Assert.IsTrue(Contract.GetParameters(Parameters), 'Parameters supplied.');
                Assert.IsTrue(Contract.GetErrors(Errors), 'Refusals supplied.');
                Assert.IsTrue(Contract.GetOverview(Overview), 'English overview supplied.');
                Assert.IsFalse(Overview.Contains('message type'), 'Plain help.');
                Assert.IsTrue(Parameters.Count() > 0, 'Schema exists.');
                Assert.IsTrue(Impl.GetDescription() <> '', 'Discovery exists.');
            end;
        end;
        GlobalLanguage(OldLanguage);
    end;

    [Test]
    procedure Scenario_AC01_PhotoAndRetryRetainBytes()
    var
        Line: Record "Proj. Follow-up Req. Line ori";
        Staging: Codeunit "Blob Staging ori";
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Photos: JsonArray;
        StagingId: Guid;
        Id: Integer;
    begin
        Manifest := Fixture.Seed();
        Request := RequestJson(Manifest);
        Photos.Add(Manifest.GetText('stagingId'));
        Request.Add('stagingIds', Photos);
        Request.Add('clientRequestId', 'photo-retry');
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", Request);
        Success(Response);
        Id := Response.GetInteger('requestId');
        Line.SetRange("Request No.", Id);
        Line.SetRange("Is Photo", true);
        Assert.IsTrue(Line.FindFirst(), 'Photo retained.');
        Line.CalcFields(Photo);
        Assert.IsTrue(Line.Photo.Length() > 0, 'Photo bytes retained.');
        Evaluate(StagingId, Manifest.GetText('stagingId'));
        Assert.IsFalse(Staging.Exists(StagingId), 'Upload consumed atomically.');
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", Request);
        Success(Response);
        Assert.AreEqual(Id, Response.GetInteger('requestId'), 'Retry works after staging consumption.');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC04_InvalidItemsAndPhotos()
    var
        Manifest: JsonObject;
        Request: JsonObject;
        Item: JsonObject;
        Items: JsonArray;
        Photos: JsonArray;
    begin
        Manifest := Fixture.Seed();
        Request := RequestJson(Manifest);
        Item.Add('description', 'Valve');
        Item.Add('quantity', 0);
        Items.Add(Item);
        Request.Replace('items', Items);
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'InvalidParameterFormat');
        Clear(Items);
        Item.Replace('quantity', 1);
        Item.Add('unknown', true);
        Items.Add(Item);
        Request.Replace('items', Items);
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'UnknownParameter');
        Request := RequestJson(Manifest);
        Photos.Add(123);
        Request.Add('stagingIds', Photos);
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'InvalidParameterFormat');
        Clear(Photos);
        Photos.Add(Format(CreateGuid(), 0, 4));
        Request.Replace('stagingIds', Photos);
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'RecordNotFound');
        Clear(Photos);
        Photos.Add(Manifest.GetText('stagingId'));
        Photos.Add(Manifest.GetText('stagingId'));
        Request.Replace('stagingIds', Photos);
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'ConflictingIdentifiers');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC04_BlockedAndCompletedProject()
    var
        Project: Record Job;
        Manifest: JsonObject;
        Request: JsonObject;
    begin
        Manifest := Fixture.Seed();
        Request := RequestJson(Manifest);
        Project.Get(Manifest.GetText('projectNo'));
        Project.Blocked := Project.Blocked::All;
        Project.Modify(false);
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'PreconditionFailed');
        Project.Blocked := Project.Blocked::" ";
        Project.Status := Project.Status::Completed;
        Project.Modify(false);
        Refused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'PreconditionFailed');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC01_ListBoundariesAndEmptyWindow()
    var
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
    begin
        Manifest := Fixture.Seed();
        Request.Add('projectNo', Manifest.GetText('projectNo'));
        Request.Add('take', 1);
        Response := Run("Message Type ori"::"Projects.FollowUp.List", Request);
        Success(Response);
        Assert.AreEqual(0, Response.GetArray('requests').Count(), 'Empty list is successful.');
        Request.Replace('take', 100);
        Success(Run("Message Type ori"::"Projects.FollowUp.List", Request));
        Request.Replace('take', 101);
        Refused(Run("Message Type ori"::"Projects.FollowUp.List", Request), 'InvalidParameterFormat');
        Request.Replace('take', 0);
        Refused(Run("Message Type ori"::"Projects.FollowUp.List", Request), 'InvalidParameterFormat');
        Request.Replace('take', 1);
        Request.Add('skip', -1);
        Refused(Run("Message Type ori"::"Projects.FollowUp.List", Request), 'InvalidParameterFormat');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC02_DescriptionOnlyAndAutomaticNumber()
    var
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Id: Integer;
    begin
        Manifest := Fixture.Seed();
        Request := RequestJson(Manifest);
        Request.Remove('items');
        Request.Remove('estimatedHours');
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", Request);
        Success(Response);
        Id := Response.GetInteger('requestId');
        Request := ConvertJson(Id, false);
        Request.Remove('taskNo');
        Response := Run("Message Type ori"::"Projects.FollowUp.Convert", Request);
        Success(Response);
        Assert.IsTrue(Response.GetObject('created').GetObject('task').GetText('taskNo') > '1000', 'Automatic task number follows source.');
        Assert.AreEqual(0, Response.GetObject('created').GetArray('planningLines').Count(), 'Description-only task has no invented quantities.');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC17_RequestManyResConflict()
    var
        Manifest: JsonObject;
        Response: JsonObject;
        Second: Code[20];
    begin
        Manifest := Fixture.Seed();
        Second := OwnedCopy(Manifest, UserId());
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest));
        ResourceRefused(Response, 'ConflictingIdentifiers');
        Assert.IsTrue(Response.GetText('expected').Contains(Manifest.GetText('resourceNo')) and Response.GetText('expected').Contains(Second), 'Both owned resources are listed.');
        DropCopy(Second);
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC18_RequestManyResNoRow()
    var
        Header: Record "Proj. Follow-up Request ori";
        Manifest: JsonObject;
        Second: Code[20];
    begin
        Manifest := Fixture.Seed();
        Second := OwnedCopy(Manifest, UserId());
        Run("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest));
        Header.SetRange("Project No.", Manifest.GetText('projectNo'));
        Assert.AreEqual(0, Header.Count(), 'No request row.');
        DropCopy(Second);
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC19_RequestStoresSelectedRes()
    var
        Header: Record "Proj. Follow-up Request ori";
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Second: Code[20];
    begin
        Manifest := Fixture.Seed();
        Second := OwnedCopy(Manifest, UserId());
        Request := RequestJson(Manifest);
        Request.Add('resourceNo', Second);
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", Request);
        Success(Response);
        Header.Get(Response.GetInteger('requestId'));
        Assert.AreEqual(Second, Header."Resource No.", 'The selected resource is stored.');
        DropCopy(Second);
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC21_RequestForeignRes()
    var
        Manifest: JsonObject;
        Request: JsonObject;
        Foreign: Code[20];
    begin
        Manifest := Fixture.Seed();
        Foreign := OwnedCopy(Manifest, 'X127FOREIGN');
        Request := RequestJson(Manifest);
        Request.Add('resourceNo', Foreign);
        ResourceRefused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'PermissionDenied');
        DropCopy(Foreign);
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC22_RequestUnknownRes()
    var
        Manifest: JsonObject;
        Request: JsonObject;
    begin
        Manifest := Fixture.Seed();
        Request := RequestJson(Manifest);
        Request.Add('resourceNo', 'NOSUCHRES127');
        ResourceRefused(Run("Message Type ori"::"Projects.FollowUp.Request", Request), 'RecordNotFound');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC23_ReplayUnknownRes()
    var
        Manifest: JsonObject;
        Second: Code[20];
    begin
        Manifest := Fixture.Seed();
        Second := OwnedCopy(Manifest, UserId());
        ReplayWith(Manifest, 'NOSUCHRES127');
        ResourceRefused(LastReplay, 'RecordNotFound');
        DropCopy(Second);
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC24_ReplayForeignRes()
    var
        Manifest: JsonObject;
        Foreign: Code[20];
    begin
        Manifest := Fixture.Seed();
        Foreign := OwnedCopy(Manifest, 'X127FOREIGN');
        ReplayWith(Manifest, Foreign);
        ResourceRefused(LastReplay, 'PermissionDenied');
        DropCopy(Foreign);
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC25_ReplayOtherOwnedRes()
    var
        Manifest: JsonObject;
        Second: Code[20];
    begin
        Manifest := Fixture.Seed();
        Second := OwnedCopy(Manifest, UserId());
        ReplayWith(Manifest, Second);
        ResourceRefused(LastReplay, 'ConflictingIdentifiers');
        DropCopy(Second);
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC26_ReplaySameResSameId()
    var
        Manifest: JsonObject;
        Second: Code[20];
    begin
        Manifest := Fixture.Seed();
        Second := OwnedCopy(Manifest, UserId());
        ReplayWith(Manifest, Manifest.GetText('resourceNo'));
        Success(LastReplay);
        Assert.AreEqual(LastId, LastReplay.GetInteger('requestId'), 'The replay returns the original request.');
        DropCopy(Second);
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC50_ReplaySameResNoNewRow()
    var
        Header: Record "Proj. Follow-up Request ori";
        Manifest: JsonObject;
        Second: Code[20];
    begin
        Manifest := Fixture.Seed();
        Second := OwnedCopy(Manifest, UserId());
        ReplayWith(Manifest, Manifest.GetText('resourceNo'));
        Header.SetRange("Project No.", Manifest.GetText('projectNo'));
        Assert.AreEqual(1, Header.Count(), 'The replay writes no new row.');
        DropCopy(Second);
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC38_ConvertKeepsAssignment()
    var
        Planning: Record "Job Planning Line";
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Assigned: Code[20];
        Id: Integer;
    begin
        Manifest := Fixture.Seed();
        Assigned := OwnedCopy(Manifest, 'X127FOREIGN');
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest));
        Success(Response);
        Id := Response.GetInteger('requestId');
        Request := ConvertJson(Id, false);
        Request.Add('resourceNo', Assigned);
        Success(Run("Message Type ori"::"Projects.FollowUp.Convert", Request));
        Planning.SetRange("Job No.", Manifest.GetText('projectNo'));
        Planning.SetRange(Type, Planning.Type::Resource);
        Planning.SetRange("No.", Assigned);
        Assert.AreEqual(1, Planning.Count(), 'Planned on the manager-assigned resource.');
        Planning.SetRange("No.");
        Planning.DeleteAll(false);
        DropCopy(Assigned);
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Scenario_AC39_RejectNoResourceNo()
    var
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
    begin
        Manifest := Fixture.Seed();
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest));
        Success(Response);
        Request.Add('requestId', Response.GetInteger('requestId'));
        Request.Add('reason', 'No longer needed');
        Request.Add('resourceNo', Manifest.GetText('resourceNo'));
        Refused(Run("Message Type ori"::"Projects.FollowUp.Reject", Request), 'UnknownParameter');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>First call sends the fixture resource with a repeat key; the second call sends Selected.</summary>
    local procedure ReplayWith(Manifest: JsonObject; Selected: Text)
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request := RequestJson(Manifest);
        Request.Add('clientRequestId', 'x127-replay');
        Request.Add('resourceNo', Manifest.GetText('resourceNo'));
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", Request);
        Success(Response);
        LastId := Response.GetInteger('requestId');
        Request.Replace('resourceNo', Selected);
        LastReplay := Run("Message Type ori"::"Projects.FollowUp.Request", Request);
    end;

    /// <summary>Copies the fixture resource under a new number and owner.</summary>
    local procedure OwnedCopy(Manifest: JsonObject; Owner: Text): Code[20]
    var
        Resource: Record Resource;
        ResourceUnit: Record "Resource Unit of Measure";
        Source: Record "Resource Unit of Measure";
    begin
        Resource.Get(Manifest.GetText('resourceNo'));
        Resource."No." := CopyStr('X127' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20);
        Resource."Time Sheet Owner User ID" := CopyStr(UpperCase(Owner), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
        Resource.Insert(false);
        Source.SetRange("Resource No.", Manifest.GetText('resourceNo'));
        Source.FindFirst();
        ResourceUnit := Source;
        ResourceUnit."Resource No." := Resource."No.";
        ResourceUnit.Insert(false);
        exit(Resource."No.");
    end;

    local procedure DropCopy(ResourceNo: Code[20])
    var
        Resource: Record Resource;
        ResourceUnit: Record "Resource Unit of Measure";
    begin
        ResourceUnit.SetRange("Resource No.", ResourceNo);
        ResourceUnit.DeleteAll(false);
        if Resource.Get(ResourceNo) then
            Resource.Delete(false);
    end;

    local procedure ResourceRefused(Response: JsonObject; Code: Text)
    begin
        Refused(Response, Code);
        Assert.AreEqual('resourceNo', Response.GetText('parameter'), 'The refusal names resourceNo.');
    end;

    [Test]
    procedure Z_CleanupLastFixture()
    begin
        Fixture.CleanupLast();
        Commit();
    end;

    /// <summary>Runs the public implementation boundary after committing only test setup.</summary>
    procedure Run(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Interface "Msg Interface ori";
    begin
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        Impl := TempArgument.GetMessageTypeInterface();
        Commit();
        Impl.ExecuteBifrostTask(TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    /// <summary>Builds a request with one item and three resource hours.</summary>
    procedure RequestJson(Manifest: JsonObject) Request: JsonObject
    var
        Item: JsonObject;
        Items: JsonArray;
    begin
        Request.Add('projectNo', Manifest.GetText('projectNo'));
        Request.Add('taskNo', Manifest.GetText('taskNo'));
        Request.Add('description', 'Replace the second valve');
        Request.Add('estimatedHours', 3);
        Item.Add('itemNo', Manifest.GetText('itemNo'));
        Item.Add('quantity', 1);
        Items.Add(Item);
        Request.Add('items', Items);
    end;

    local procedure ConvertJson(Id: Integer; Preview: Boolean) Request: JsonObject
    begin
        Request.Add('requestId', Id);
        Request.Add('target', 'newTask');
        Request.Add('taskNo', '1100');
        Request.Add('preview', Preview);
    end;

    local procedure GenericWrite(EntryNo: Integer; Fields: JsonObject) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        PrimaryKey: JsonObject;
        Row: JsonObject;
        Rows: JsonArray;
        Request: JsonObject;
        ContentType: Text[100];
        RequestText: Text;
        ResponseText: Text;
    begin
        PrimaryKey.Add('EntryNo_', EntryNo);
        Row.Add('primaryKey', PrimaryKey);
        Row.Add('fields', Fields);
        Rows.Add(Row);
        Request.Add('tableId', Database::"Proj. Follow-up Request ori");
        Request.Add('data', Rows);
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.Execute("Message Type ori"::"Data.Records.Set", "Message Version ori"::"1.0", '', 'XFOLLOWUP87', 'application/json', RequestContent, ResponseContent, ContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure Success(Response: JsonObject)
    var
        Dump: Text;
    begin
        Response.WriteTo(Dump);
        Assert.AreEqual('Success', Response.GetText('status'), Dump);
    end;

    local procedure Refused(Response: JsonObject; Code: Text)
    var
        Dump: Text;
    begin
        Response.WriteTo(Dump);
        Assert.AreEqual('Error', Response.GetText('status'), Dump);
        Assert.AreEqual(Code, Response.GetText('code'), Dump);
        Assert.IsTrue(Response.GetText('nextStep') <> '', 'Actionable refusal.');
    end;

    /// <summary>#176 AC1/AC3 and the stale rule for the follow-up resolver (FollowUp.List/Request without resourceNo), seeded through the User Setup editor. An explicit resourceNo never reads the setup (OwnsResource).</summary>
    [Test]
    procedure Caller176_FollowUpResolver_UserSetup()
    var
        TempArgument: Record "Message Argument ori" temporary;
        FollowUpMgt: Codeunit "Proj. Follow-up Mgt ori";
        FieldFixture: Codeunit "Proj. Field Fixture ori";
        First: JsonObject;
        Second: JsonObject;
        Data: JsonObject;
        ResourceNo: Code[20];
        Previous: Code[20];
        CreatedRow: Boolean;
    begin
        Caller176IsolateCaller();
        First := FieldFixture.Seed(1);
        Second := FieldFixture.Seed(1);
        Caller176SetSetup(CopyStr(Second.GetText('resourceNo'), 1, 20), Previous, CreatedRow);
        // AC1: the setup resource wins among two owned resources.
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.FollowUp.List", Data);
        Assert.IsTrue(FollowUpMgt.OwnResource(TempArgument, ResourceNo), 'AC1: setup resource used');
        Assert.AreEqual(Second.GetText('resourceNo'), ResourceNo, 'AC1: the setup resource');
        // AC3: a setup resource owned by someone else is refused, never replaced.
        Caller176SetOwner(Second.GetText('resourceNo'), 'XOTHER176');
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.FollowUp.List", Data);
        Assert.IsFalse(FollowUpMgt.OwnResource(TempArgument, ResourceNo), 'AC3: foreign setup refused');
        Caller176AssertSetupRefusal(TempArgument.GetResponseJson(), Second.GetText('resourceNo'));
        // Stale: the setup resource no longer exists, so the single owned resource is used.
        Caller176SetOwner(Second.GetText('resourceNo'), Caller176Me());
        FieldFixture.Cleanup(Second);
        Caller176Argument(TempArgument, "Message Type ori"::"Projects.FollowUp.List", Data);
        Assert.IsTrue(FollowUpMgt.OwnResource(TempArgument, ResourceNo), 'Stale setup counts as none');
        Assert.AreEqual(First.GetText('resourceNo'), ResourceNo, 'Stale setup: the single owned resource');
        Caller176RestoreSetup(Previous, CreatedRow);
        FieldFixture.Cleanup(First);
    end;

    local procedure Caller176IsolateCaller()
    var
        Resource: Record Resource;
    begin
        // The test transaction restores pre-existing mappings after the test.
        Resource.SetRange("Time Sheet Owner User ID", CopyStr(UpperCase(UserId()), 1, 50));
        Resource.ModifyAll("Time Sheet Owner User ID", 'XOTHER176', false);
    end;

    /// <summary>#176: seeds the caller's own Bifröst user setup Resource No. through the public TestPage "User Setup Editor ori" (ruling 7838244553 point 1).</summary>
    local procedure Caller176SetSetup(ResourceNo: Code[20]; var Previous: Code[20]; var CreatedRow: Boolean)
    var
        BifrostUserSetup: Record "User Setup ori";
        CallerUserSetup: Codeunit "Caller User Setup ori";
        Editor: TestPage "User Setup Editor ori";
    begin
        Previous := CallerUserSetup.GetCallerResourceNo();
        CreatedRow := not BifrostUserSetup.Get(UserSecurityId());
        if CreatedRow then begin
            BifrostUserSetup.Init();
            BifrostUserSetup."User Security ID" := UserSecurityId();
            BifrostUserSetup.Insert(true);
        end;
        Editor.OpenEdit();
        Editor.GoToRecord(BifrostUserSetup);
        Editor."Resource No.".SetValue(ResourceNo);
        Editor.Close();
        Assert.AreEqual(ResourceNo, CallerUserSetup.GetCallerResourceNo(), 'The editor stores the setup Resource No.');
    end;

    /// <summary>#176: puts the caller's Bifröst user setup back as it was before the test.</summary>
    local procedure Caller176RestoreSetup(Previous: Code[20]; CreatedRow: Boolean)
    var
        BifrostUserSetup: Record "User Setup ori";
        Editor: TestPage "User Setup Editor ori";
    begin
        if not BifrostUserSetup.Get(UserSecurityId()) then
            exit;
        if CreatedRow then begin
            BifrostUserSetup.Delete(false);
            exit;
        end;
        Editor.OpenEdit();
        Editor.GoToRecord(BifrostUserSetup);
        Editor."Resource No.".SetValue(Previous);
        Editor.Close();
    end;

    local procedure Caller176SetOwner(ResourceNo: Text; Owner: Code[50])
    var
        Resource: Record Resource;
    begin
        Resource.Get(ResourceNo);
        Resource."Time Sheet Owner User ID" := Owner;
        Resource.Modify(false);
    end;

    local procedure Caller176Me(): Code[50]
    begin
        exit(CopyStr(UpperCase(UserId()), 1, 50));
    end;

    local procedure Caller176Argument(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; Data: JsonObject)
    begin
        TempArgument.Reset();
        TempArgument.DeleteAll(false);
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert(false);
        TempArgument.SetRequestJson(Data);
    end;

    local procedure Caller176AssertSetupRefusal(Response: JsonObject; SetupNo: Text)
    begin
        Assert.AreEqual('Error', Response.GetText('status'), 'AC3: refused');
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), 'AC3: PermissionDenied');
        Assert.AreEqual('resourceNo', Response.GetText('parameter'), 'AC3: the refusal names resourceNo');
        Assert.AreEqual(SetupNo, Response.GetText('received'), 'AC3: received is the setup Resource No.');
        Assert.IsTrue(Response.GetText('nextStep') <> '', 'AC3: actionable next step');
    end;
}
