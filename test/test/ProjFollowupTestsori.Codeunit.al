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
    procedure Mcp295SeedOwnedFixture()
    var
        Project: Record Job;
        Manifest: JsonObject;
        Saved: Text;
    begin
        Assert.IsTrue(Fixture.IsEnabled(), 'MCP fixture is limited to CRONUS.');
        Mcp295CleanupOwnedFixture();
        Manifest := Fixture.Seed();
        Manifest.WriteTo(Saved);
        IsolatedStorage.Set('Projects295.McpFixture', Saved, DataScope::Company);
        Project.Get(Manifest.GetText('projectNo'));
        Project.Description := 'X295 MCP descriptive parts';
        Project.Modify(false);
        Commit();
    end;

    [Test]
    procedure Mcp295CleanupOwnedFixture()
    var
        Manifest: JsonObject;
        Saved: Text;
    begin
        if IsolatedStorage.Get('Projects295.McpFixture', DataScope::Company, Saved) then begin
            Manifest.ReadFrom(Saved);
            Fixture.Cleanup(Manifest);
            IsolatedStorage.Delete('Projects295.McpFixture', DataScope::Company);
            Commit();
        end;
    end;

    [Test]
    procedure Scenario_295_AC1_AC3_TwoDescriptiveParts()
    begin
        AssertDescriptiveConversion(2, 'Hose 3 m', '2 x Hose 3 m', true);
    end;

    [Test]
    procedure Scenario_295_AC1_OneStillHasPrefix()
    begin
        AssertDescriptiveConversion(1, 'Hose 3 m', '1 x Hose 3 m', false);
    end;

    [Test]
    procedure Scenario_295_AC1_DecimalIsInvariant()
    var
        OldLanguage: Integer;
    begin
        OldLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        AssertDescriptiveConversion(1.5, 'Hose 3 m', '1.5 x Hose 3 m', true);
        GlobalLanguage(1039);
        AssertDescriptiveConversion(1.5, 'Hose 3 m', '1.5 x Hose 3 m', true);
        GlobalLanguage(OldLanguage);
    end;

    [Test]
    procedure Scenario_295_AC1_LongDescriptionKeepsQuantity()
    var
        Description: Text;
    begin
        Description := PadStr('X Hose ', 96, 'a');
        AssertDescriptiveConversion(2, Description, '2 x ' + Description, false);
        Description := PadStr('X Hose ', 97, 'a');
        AssertDescriptiveConversion(2, Description, '2 x ' + CopyStr(Description, 1, 96), false);
        Description := PadStr('X Hose ', 100, 'a');
        AssertDescriptiveConversion(2, Description, '2 x ' + CopyStr(Description, 1, 96), false);
    end;

    [Test]
    procedure Scenario_295_AC2_HelpExplainsDescriptiveParts()
    var
        Contract: Interface "Msg Contract ori";
        Notes: Text;
    begin
        Contract := "Message Type ori"::"Projects.FollowUp.Convert";
        Assert.IsTrue(Contract.GetNotes(Notes), 'Conversion notes exist.');
        Assert.IsTrue(Notes.Contains('2 x Hose 3 m'), 'Help shows the quantity prefix.');
        Assert.IsTrue(Notes.Contains('including 1'), 'Help includes quantity one.');
        Assert.IsTrue(Notes.Contains('no trailing zeros'), 'Help explains invariant number formatting.');
        Assert.IsTrue(Notes.Contains('100 characters'), 'Help explains truncation.');
        Assert.IsTrue(Notes.Contains('request keeps its original description and quantity'), 'Help explains retained request.');
        Assert.IsTrue(Notes.Contains('Preview shows the same description'), 'Help explains preview parity.');
        Assert.IsTrue(Notes.Contains('Parts with itemNo keep their item number and quantity'), 'Help explains item lines.');
    end;

    local procedure AssertDescriptiveConversion(Quantity: Decimal; Description: Text; Expected: Text; ExistingTask: Boolean)
    var
        Header: Record "Proj. Follow-up Request ori";
        Source: Record "Proj. Follow-up Req. Line ori";
        Planning: Record "Job Planning Line";
        Manifest: JsonObject;
        Request: JsonObject;
        Part: JsonObject;
        Items: JsonArray;
        Response: JsonObject;
        Preview: JsonArray;
        Converted: JsonArray;
        Token: JsonToken;
        Proposed: JsonObject;
        Actual: JsonObject;
        TaskNo: Text;
        Index: Integer;
        Id: Integer;
    begin
        // [GIVEN] A descriptive part beside an unchanged item with decimal quantity.
        Manifest := Fixture.Seed();
        Request := RequestJson(Manifest);
        Request.Remove('estimatedHours');
        Part.Add('itemNo', Manifest.GetText('itemNo'));
        Part.Add('quantity', 1.5);
        Items.Add(Part);
        Clear(Part);
        Part.Add('description', Description);
        Part.Add('quantity', Quantity);
        Items.Add(Part);
        Request.Replace('items', Items);
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", Request);
        Success(Response);
        Id := Response.GetInteger('requestId');
        Request := ConvertJson(Id, true);
        TaskNo := '1100';
        if ExistingTask then begin
            TaskNo := Manifest.GetText('taskNo');
            Request.Replace('target', 'existingTask');
            Request.Replace('taskNo', TaskNo);
        end;
        // [WHEN] Preview proposes the exact text and rolls back its native lines.
        Response := Run("Message Type ori"::"Projects.FollowUp.Convert", Request);
        Success(Response);
        Preview := Response.GetObject('created').GetArray('planningLines');
        Assert.AreEqual(2, Preview.Count(), 'Item and descriptive part are proposed.');
        Preview.Get(1, Token);
        Proposed := Token.AsObject();
        Assert.AreEqual('Text', Proposed.GetText('type'), 'Descriptive part remains a text line.');
        Assert.AreEqual(Expected, Proposed.GetText('description'), 'Preview retains invariant quantity first.');
        Assert.IsFalse(Proposed.Contains('quantity'), 'Text lines have no numeric quantity.');
        Planning.SetRange("Job No.", Manifest.GetText('projectNo'));
        Assert.AreEqual(0, Planning.Count(), 'Preview retained no planning lines.');
        Header.Get(Id);
        Assert.AreEqual(Header.Status::Open, Header.Status, 'Preview leaves the request open.');
        Source.SetRange("Request No.", Id);
        Source.SetRange("Item No.", '');
        Source.FindFirst();
        Assert.AreEqual(Description, Source.Description, 'Preview preserves the full original request text.');
        Assert.AreEqual(Quantity, Source.Quantity, 'Preview preserves the requested quantity.');
        Assert.AreEqual(0, Source."Planning Line No.", 'Preview retains no planning link.');
        // [THEN] Conversion returns and stores precisely the same two descriptions.
        Request.Replace('preview', false);
        Response := Run("Message Type ori"::"Projects.FollowUp.Convert", Request);
        Success(Response);
        Converted := Response.GetObject('created').GetArray('planningLines');
        Assert.AreEqual(2, Converted.Count(), 'Both lines are converted.');
        for Index := 0 to 1 do begin
            Preview.Get(Index, Token);
            Proposed := Token.AsObject();
            Converted.Get(Index, Token);
            Actual := Token.AsObject();
            Assert.AreEqual(Proposed.GetText('description'), Actual.GetText('description'), 'Preview and conversion match.');
            Planning.Get(Manifest.GetText('projectNo'), TaskNo, Actual.GetInteger('lineNo'));
            Assert.AreEqual(Actual.GetText('description'), Planning.Description, 'Persisted description matches the response.');
            if Index = 0 then begin
                Assert.AreEqual(Planning.Type::Item, Planning.Type, 'Item remains an item line.');
                Assert.AreEqual(Manifest.GetText('itemNo'), Planning."No.", 'Item number is unchanged.');
                Assert.AreEqual(1.5, Planning.Quantity, 'Native item quantity is unchanged.');
                Assert.AreEqual('X Replacement valve', Planning.Description, 'Item description has no quantity prefix.');
            end else begin
                Assert.AreEqual(Planning.Type::Text, Planning.Type, 'Descriptive part persists as text.');
                Assert.AreEqual(0, Planning.Quantity, 'Native text quantity stays zero.');
            end;
        end;
        Source.FindFirst();
        Assert.AreEqual(Description, Source.Description, 'Conversion preserves the full original request text.');
        Assert.AreEqual(Quantity, Source.Quantity, 'Conversion preserves the requested quantity.');
        Header.Get(Id);
        Assert.AreEqual(Header.Status::Converted, Header.Status, 'Conversion closes the request.');
        // A repeated conversion must still refuse without adding lines.
        Response := Run("Message Type ori"::"Projects.FollowUp.Convert", Request);
        Refused(Response, 'PreconditionFailed');
        Assert.AreEqual(2, Planning.Count(), 'Refused retry retains only two lines.');
        Fixture.Cleanup(Manifest);
    end;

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

    // Issue 193 AC2: a direct Impl call without a licensed caller is refused before any work and writes nothing.
    // The handler makes no outbound send (contract notes: no email is sent), so no send mock is needed; the counts cover every write.
    // Issue 193 AC3: the licensed route is Scenario_AC01_AC02_RequestPreviewConvert, which runs Projects.FollowUp.Request through Dispatcher ori (Run) and asserts Success and the stored row.
    [Test]
    procedure Scenario_193_AC2_DirectRequestImplIsRefused()
    var
        Header: Record "Proj. Follow-up Request ori";
        Line: Record "Proj. Follow-up Req. Line ori";
        Task: Record "Job Task";
        Planning: Record "Job Planning Line";
        TempArgument: Record "Message Argument ori" temporary;
        Library: Codeunit "Projects Test Library ori";
        Manifest: JsonObject;
        ProjectNo: Code[20];
        HeaderCount: Integer;
        LineCount: Integer;
        TaskCount: Integer;
        PlanningCount: Integer;
    begin
        Manifest := Fixture.Seed();
        ProjectNo := CopyStr(Manifest.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        Task.SetRange("Job No.", ProjectNo);
        Planning.SetRange("Job No.", ProjectNo);
        HeaderCount := Header.Count();
        LineCount := Line.Count();
        TaskCount := Task.Count();
        PlanningCount := Planning.Count();
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the state check is real

        asserterror RunDirect("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest), TempArgument);

        Assert.ExpectedError(Library.LocalizedText('This operation requires a valid license.', 'Þessi aðgerð krefst gilds leyfis.'));
        Assert.AreEqual(HeaderCount, Header.Count(), 'A refused direct call writes no follow-up request.');
        Assert.AreEqual(LineCount, Line.Count(), 'A refused direct call writes no follow-up request line.');
        Assert.AreEqual(TaskCount, Task.Count(), 'A refused direct call writes no project task.');
        Assert.AreEqual(PlanningCount, Planning.Count(), 'A refused direct call writes no planning line.');
        Fixture.Cleanup(Manifest);
    end;

    [Test]
    procedure Z_CleanupLastFixture()
    begin
        Fixture.CleanupLast();
        Commit();
    end;

    // Issue 194 AC2: a direct Impl call without a licensed caller is refused before any work and sends no response.
    // Issue 194 AC3: the licensed route is Scenario_AC01_AC02_RequestPreviewConvert and the other list tests, which now run Projects.FollowUp.List through Dispatcher ori (Run) and assert Success.
    // Issue 194 AC4: Run routes List through the dispatcher; no test is skipped or weakened.
    [Test]
    procedure Scenario_194_AC2_DirectListImplIsRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "Proj. FU List Impl ori";
        Request: JsonObject;
        Manifest: JsonObject;
        PreviousLanguage: Integer;
    begin
        Manifest := Fixture.Seed();
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the check is real
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.FollowUp.List";
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError('This operation requires a valid license.');
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call sends no response.');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>Issue 194: Projects.FollowUp.List needs a licensed caller, so it runs through Dispatcher ori (no forged licence state).</summary>
    local procedure DispatchList194(Request: JsonObject) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        RequestText: Text;
        ResponseText: Text;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Commit();
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.FollowUp.List", "Message Version ori"::"1.0", '', 'XFOLLOWUPLIST194', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    // Issue 196 AC2: a direct Impl call without a licensed caller is refused before any work and writes nothing.
    // Issue 196 AC3: the licensed route is Scenario_AC03_RejectRetainsReason, which runs Projects.FollowUp.Reject through Dispatcher ori and asserts Success.
    [Test]
    procedure Scenario_196_AC2_DirectRejectImplIsRefused()
    var
        Header: Record "Proj. Follow-up Request ori";
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "Proj. FU Reject Impl ori";
        Manifest: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Id: Integer;
        PreviousLanguage: Integer;
    begin
        Manifest := Fixture.Seed();
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest));
        Success(Response);
        Id := Response.GetInteger('requestId');
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the state check is real
        Request.Add('requestId', Id);
        Request.Add('reason', 'Already covered');
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.FollowUp.Reject";
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError('This operation requires a valid license.');
        GlobalLanguage(PreviousLanguage);
        Header.Get(Id);
        Assert.AreEqual(Header.Status::Open, Header.Status, 'A refused direct call rejects nothing.');
        Assert.AreEqual('', Header."Rejection Reason", 'No reason is written.');
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call sends no response.');
        Fixture.Cleanup(Manifest);
    end;

    // Issue 195 AC2: a direct Impl call without a licensed caller is refused before any work and writes nothing.
    // Convert has no send path (contract notes: no email is sent), so no send spy is needed (ruling 7873190409 point 2).
    // Issue 195 AC3: the licensed route is Scenario_AC01_AC02_RequestPreviewConvert, which runs Projects.FollowUp.Convert through Dispatcher ori (Run), as preview and as a real conversion, and asserts Success.
    [Test]
    procedure Scenario_195_AC2_DirectConvertImplIsRefused()
    var
        Header: Record "Proj. Follow-up Request ori";
        Task: Record "Job Task";
        Planning: Record "Job Planning Line";
        TempArgument: Record "Message Argument ori" temporary;
        Manifest: JsonObject;
        Response: JsonObject;
        Id: Integer;
        PlanningCount: Integer;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] An open follow-up request on a raw project, committed so the no-write check is real.
        Manifest := Fixture.Seed();
        Response := Run("Message Type ori"::"Projects.FollowUp.Request", RequestJson(Manifest));
        Success(Response);
        Id := Response.GetInteger('requestId');
        Planning.SetRange("Job No.", Manifest.GetText('projectNo'));
        PlanningCount := Planning.Count();
        Commit(); // asserterror rolls back to the last commit: keep the fixture so the state check is real

        // [WHEN] The Convert implementation is called directly, without Dispatcher ori.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror RunDirect("Message Type ori"::"Projects.FollowUp.Convert", ConvertJson(Id, false), TempArgument);
        Assert.ExpectedError('This operation requires a valid license.');
        GlobalLanguage(PreviousLanguage);

        // [THEN] Nothing was converted, created or returned.
        Header.Get(Id);
        Assert.AreEqual(Header.Status::Open, Header.Status, 'A refused direct call converts nothing.');
        Assert.AreEqual('', Header."Converted Task No.", 'No converted task number is written.');
        Assert.IsFalse(Task.Get(Manifest.GetText('projectNo'), '1100'), 'A refused direct call creates no project task.');
        Assert.AreEqual(PlanningCount, Planning.Count(), 'A refused direct call creates no planning line.');
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused direct call sends no response.');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>Issue 196: Projects.FollowUp.Reject needs a licensed caller, so it runs through Dispatcher ori (no forged licence state).</summary>
    local procedure DispatchReject196(Request: JsonObject) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        RequestText: Text;
        ResponseText: Text;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Commit();
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.FollowUp.Reject", "Message Version ori"::"1.0", '', 'XFOLLOWUPREJECT196', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    /// <summary>Runs a message type through Dispatcher ori (licensed caller, #193) after committing only test setup.</summary>
    procedure Run(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        if MessageType = "Message Type ori"::"Projects.FollowUp.List" then
            exit(DispatchList194(Request));
        if MessageType = "Message Type ori"::"Projects.FollowUp.Reject" then
            exit(DispatchReject196(Request));
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        Commit();
        Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    /// <summary>Calls the implementation directly on a temporary argument, without the dispatcher (no licensed caller, #193 AC2).</summary>
    local procedure RunDirect(MessageType: Enum "Message Type ori"; Request: JsonObject; var TempArgument: Record "Message Argument ori" temporary)
    var
        Impl: Interface "Msg Interface ori";
    begin
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        Impl := TempArgument.GetMessageTypeInterface();
        Impl.ExecuteBifrostTask(TempArgument);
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

    /// <summary>#296: every code and field that the four FollowUp types return is in the help of that type in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_296_AC1_FollowUpHelp()
    var
        Library: Codeunit "Projects Test Library ori";
        Manifest: JsonObject;
        Request: JsonObject;
        List: JsonObject;
        Convert: JsonObject;
        Reject: JsonObject;
    begin
        Manifest := Fixture.Seed();
        Library.EnableAllDomains();
        Request := RequestJson(Manifest);
        Library.AssertWritesInHelp("Message Type ori"::"Projects.FollowUp.Request", Request, Request);
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Request", Library.RequestWithout(Request, 'description'), 'MissingParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Request", Library.RequestWith(Request, 'urgency', '"x"'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Request", Library.RequestWith(Request, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Request", Library.RequestWith(Request, 'projectNo', '"XDOESNOTEXIST"'), 'RecordNotFound');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Request", Library.RequestWith(Request, 'stagingIds', '["' + Manifest.GetText('stagingId') + '","' + Manifest.GetText('stagingId') + '"]'), 'ConflictingIdentifiers');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.FollowUp.Request", Request, 'PermissionDenied');

        List.Add('status', 'Open');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.List", List, '');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.List", Library.RequestWith(List, 'status', '"x"'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.List", Library.RequestWith(List, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.List", Library.RequestWith(List, 'projectNo', '"XDOESNOTEXIST"'), 'RecordNotFound');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.FollowUp.List", List, 'PermissionDenied');

        Convert := ConvertJson(Run("Message Type ori"::"Projects.FollowUp.Request", Request).GetInteger('requestId'), true);
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Convert", Convert, '');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Convert", Library.RequestWithout(Convert, 'target'), 'MissingParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Convert", Library.RequestWith(Convert, 'target', '"x"'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Convert", Library.RequestWith(Convert, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Convert", Library.RequestWith(Convert, 'requestId', '2147483000'), 'RecordNotFound');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Convert", Library.RequestWith(Convert, 'taskNo', '"1000"'), 'ConflictingIdentifiers');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.FollowUp.Convert", Convert, 'PermissionDenied');
        Library.AssertWritesInHelp("Message Type ori"::"Projects.FollowUp.Convert", Library.RequestWith(Convert, 'preview', 'false'), Library.RequestWith(ConvertJson(Run("Message Type ori"::"Projects.FollowUp.Request", Request).GetInteger('requestId'), false), 'taskNo', '"1101"'));

        Reject.Add('requestId', Run("Message Type ori"::"Projects.FollowUp.Request", Request).GetInteger('requestId'));
        Reject.Add('reason', 'Already covered');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Reject", Library.RequestWithout(Reject, 'reason'), 'MissingParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Reject", Library.RequestWith(Reject, 'reason', '5'), 'InvalidParameterFormat');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Reject", Library.RequestWith(Reject, 'unknownKey', '1'), 'UnknownParameter');
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Reject", Library.RequestWith(Reject, 'requestId', '2147483000'), 'RecordNotFound');
        Library.AssertGatesInHelp("Message Type ori"::"Projects.FollowUp.Reject", Reject, 'PermissionDenied');
        Library.AssertWritesInHelp("Message Type ori"::"Projects.FollowUp.Reject", Reject, Library.RequestWith(Reject, 'requestId', Format(Run("Message Type ori"::"Projects.FollowUp.Request", Request).GetInteger('requestId'), 0, 9)));
        // A second rejection of the same request.
        Library.AssertCallInHelp("Message Type ori"::"Projects.FollowUp.Reject", Reject, 'PreconditionFailed');
        Fixture.Cleanup(Manifest);
    end;

    /// <summary>#296: each FollowUp type lists only its own fields, codes and texts, and its example answer has every declared field.</summary>
    [Test]
    procedure Scenario_296_AC2_FollowUpHelpOwnContent()
    var
        Library: Codeunit "Projects Test Library ori";
    begin
        Library.AssertHelpComplete("Message Type ori"::"Projects.FollowUp.Request", '');
        Library.AssertHelpComplete("Message Type ori"::"Projects.FollowUp.List", 'MissingParameter,BusinessCentralError');
        Library.AssertHelpComplete("Message Type ori"::"Projects.FollowUp.Convert", '');
        Library.AssertHelpComplete("Message Type ori"::"Projects.FollowUp.Reject", 'ConflictingIdentifiers');
        AssertOwnFields296("Message Type ori"::"Projects.FollowUp.Request", 'requestId,requestStatus,request,summary');
        AssertOwnFields296("Message Type ori"::"Projects.FollowUp.List", 'requests,summary');
        AssertOwnFields296("Message Type ori"::"Projects.FollowUp.Convert", 'requestId,requestStatus,request,created,preview,nextSteps,summary');
        AssertOwnFields296("Message Type ori"::"Projects.FollowUp.Reject", 'requestId,requestStatus,request,summary');
        Assert.IsFalse(Library.HelpChapter("Message Type ori"::"Projects.FollowUp.Request", 'parameters').Contains('newTask'), 'The taskNo text of Request does not describe Convert.');
        Assert.IsTrue(Library.HelpChapter("Message Type ori"::"Projects.FollowUp.Convert", 'parameters').Contains('newTask'), 'The taskNo text of Convert names its targets.');
        Assert.IsTrue(Library.HelpChapter("Message Type ori"::"Projects.FollowUp.List", 'examples').Contains('1 follow-up requests returned.'), 'The example of List shows the summary that the call returns.');
        Assert.IsTrue(Library.HelpChapter("Message Type ori"::"Projects.FollowUp.List", 'errors').Contains('own no resource that uses time sheets; you are not a manager and resourceNo names'), 'List separates the causes of PermissionDenied.');
    end;

    local procedure AssertOwnFields296(MessageType: Enum "Message Type ori"; FieldNames: Text)
    var
        Contract: Interface "Msg Contract ori";
        Response: JsonObject;
        Examples: JsonArray;
        ExamplesText: Text;
        Declared: Text;
        Field: JsonToken;
        FieldName: Text;
    begin
        Contract := MessageType;
        Contract.GetResponse(Response);
        foreach Field in Response.GetArray('fields') do
            if Field.AsObject().GetText('name') <> 'status' then
                Declared += ',' + Field.AsObject().GetText('name');
        Assert.AreEqual(FieldNames, Declared.TrimStart(','), 'Own fields: ' + Format(MessageType));
        Contract.GetExamples(Examples);
        Examples.WriteTo(ExamplesText);
        foreach FieldName in FieldNames.Split(',') do
            Assert.IsTrue(ExamplesText.Contains('"' + FieldName + '"') or ExamplesText.Contains('\"' + FieldName + '\"'), 'The example shows ' + FieldName + ': ' + Format(MessageType));
    end;
}
