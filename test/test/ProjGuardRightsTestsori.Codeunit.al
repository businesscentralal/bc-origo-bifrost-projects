namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.TimeSheet;
using Microsoft.Purchases.Document;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.Environment;
using System.Reflection;
using System.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// #312: Foundation raises the data guard events in the caller's session. A user without any permission set of this app
/// must read unrelated tables, and the guards must still refuse the protected tables and fields for that user.
/// The reader is a dashboard viewer (BIFROST DashView ori), a role without execute on the guard codeunits. BIFROST API ori
/// is used only for Data.Records.Set, which the viewer may not run.
/// </summary>
codeunit 97197 "Proj. Guard Rights Tests ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;
    RequiredTestIsolation = Function;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        ApiRoleTok: Label 'BIFROST API ori', Locked = true;
        CustomerViewTok: Label 'WHERE(No.=CONST(%1))', Comment = '%1 = customer number', Locked = true;
        DashboardViewerRoleTok: Label 'BIFROST DashView ori', Locked = true;
        FieldClosedTok: Label 'Table %1 field %2 must stay write restricted.', Comment = '%1 = table number, %2 = field number', Locked = true;
        FieldHintTok: Label 'Table %1 field %2 must keep its message type hint.', Comment = '%1 = table number, %2 = field number', Locked = true;
        FieldOpenTok: Label 'Table %1 field %2 must stay open.', Comment = '%1 = table number, %2 = field number', Locked = true;
        InsertClosedTok: Label 'Table %1 must stay closed to inserts.', Comment = '%1 = table number', Locked = true;
        MissingPropertyTok: Label '%1 %2: InherentPermissions "%3", InherentEntitlements "%4"', Comment = '%1 = codeunit ID, %2 = codeunit name, %3 = inherent permissions, %4 = inherent entitlements', Locked = true;
        ReadClosedTok: Label 'Table %1 must stay read restricted.', Comment = '%1 = table number', Locked = true;
        ReaderRoleTok: Label 'ProjGuardReader ori', Locked = true;
        WriteClosedTok: Label 'Table %1 must stay write restricted.', Comment = '%1 = table number', Locked = true;

    /// <summary>A user without this app's permission sets reads an unrelated table in English.</summary>
    [Test]
    procedure Issue312_ReadUnrelatedTable_NoAppRights_English()
    begin
        // Issue #312, test 1 | Time: no date dependency | Risk: permissions
        AssertCustomerIsRead(1033);
    end;

    /// <summary>A user without this app's permission sets reads an unrelated table in Icelandic.</summary>
    [Test]
    procedure Issue312_ReadUnrelatedTable_NoAppRights_Icelandic()
    begin
        // Issue #312, test 1 | Time: no date dependency | Risk: permissions
        AssertCustomerIsRead(1039);
    end;

    /// <summary>The generic read of a time sheet table is refused by the guard, not by a missing right.</summary>
    [Test]
    procedure Issue312_ReadTimeSheetHeader_NoAppRights_Refused()
    var
        Request: JsonObject;
    begin
        // Issue #312, test 2 | Time: no date dependency | Risk: permissions
        Request.Add('tableId', Database::"Time Sheet Header");
        AssertRefusedInBothLanguages("Message Type ori"::"Data.Records.Get", Request, Format(Database::"Time Sheet Header", 0, 9));
    end;

    /// <summary>The generic write of a time sheet header is refused as a guarded table and creates no row.</summary>
    [Test]
    procedure Issue312_WriteTimeSheetHeader_NoAppRights_Refused()
    var
        TimeSheetHeader: Record "Time Sheet Header";
        PrimaryKey: JsonObject;
        SheetNo: Code[20];
    begin
        // Issue #312, test 2 | Time: no date dependency | Risk: permissions
        SheetNo := NewCode();
        PrimaryKey.Add('No.', SheetNo);
        AssertRefusedInBothLanguages("Message Type ori"::"Data.Records.Set", SetRequest(Database::"Time Sheet Header", PrimaryKey, 'Description', 'X312'), 'Projects.TimeSheet.Create');
        Assert.IsFalse(TimeSheetHeader.Get(SheetNo), 'A refused write must not create a row.');
    end;

    /// <summary>The generic write of a project link on a purchase line is refused as a guarded field and the line is unchanged.</summary>
    [Test]
    procedure Issue312_WritePurchaseProjectLink_NoAppRights_Refused()
    var
        PurchaseLine: Record "Purchase Line";
        PrimaryKey: JsonObject;
    begin
        // Issue #312, test 2 | Time: no date dependency | Risk: permissions
        LowerPermissions.StopLoggingNAVPermissions();
        PurchaseLine.Init();
        PurchaseLine."Document Type" := PurchaseLine."Document Type"::Quote;
        PurchaseLine."Document No." := NewCode();
        PurchaseLine."Line No." := 10000;
        PurchaseLine.Insert(false);
        PrimaryKey.Add('Document Type', 'Quote');
        PrimaryKey.Add('Document No.', PurchaseLine."Document No.");
        PrimaryKey.Add('Line No.', 10000);
        AssertRefusedInBothLanguages("Message Type ori"::"Data.Records.Set", SetRequest(Database::"Purchase Line", PrimaryKey, 'Job No.', 'X312'), 'Projects.PurchaseLine.Link');
        PurchaseLine.Get(PurchaseLine."Document Type", PurchaseLine."Document No.", PurchaseLine."Line No.");
        Assert.AreEqual('', PurchaseLine."Job No.", 'A refused write must not change the line.');
    end;

    /// <summary>Every guarded table has the same answer for that user, and a table next to them stays open.</summary>
    [Test]
    procedure Issue312_GuardedTables_NoAppRights_StayClosed()
    var
        TempArgument: Record "Message Argument ori" temporary;
        InsertRef: RecordRef;
        TableNo: Integer;
    begin
        // Issue #312, expected 2 | Time: no date dependency | Risk: permissions
        LowerToReader();
        foreach TableNo in TimeSheetTables() do begin
            Assert.IsTrue(TempArgument.IsTableReadRestrictedForDataRecords(TableNo), StrSubstNo(ReadClosedTok, TableNo));
            Assert.AreNotEqual('', TempArgument.GetDedicatedMessageTypeHintForRead(TableNo), StrSubstNo(ReadClosedTok, TableNo));
        end;
        foreach TableNo in WriteRestrictedTables() do begin
            Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(TableNo, false), StrSubstNo(WriteClosedTok, TableNo));
            Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(TableNo, true), StrSubstNo(WriteClosedTok, TableNo));
            Assert.AreNotEqual('', TempArgument.GetDedicatedMessageTypeHintForWrite(TableNo), StrSubstNo(WriteClosedTok, TableNo));
        end;
        InsertRef.Open(Database::"TS Usage Line ori", true);
        Assert.IsTrue(TempArgument.IsTableInsertRestrictedForDataRecords(Database::"TS Usage Line ori", InsertRef, false, false), StrSubstNo(InsertClosedTok, Database::"TS Usage Line ori"));
        InsertRef.Close();
        InsertRef.Open(Database::Customer, true);
        Assert.IsFalse(TempArgument.IsTableInsertRestrictedForDataRecords(Database::Customer, InsertRef, false, false), 'Customer is open to inserts.');
        InsertRef.Close();
        Assert.IsFalse(TempArgument.IsTableReadRestrictedForDataRecords(Database::Customer), 'Customer is not read restricted.');
        Assert.IsFalse(TempArgument.IsTableWriteRestrictedForDataRecords(Database::Customer, false), 'Customer is not write restricted.');
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    /// <summary>Every guarded field has the same answer and hint for that user, and the open fields next to them stay open.</summary>
    [Test]
    procedure Issue312_GuardedFields_NoAppRights_StayClosed()
    var
        FollowUpLine: Record "Proj. Follow-up Req. Line ori";
        FollowUpRequest: Record "Proj. Follow-up Request ori";
        PurchaseLine: Record "Purchase Line";
        TimeSheetDetail: Record "Time Sheet Detail";
        TimeSheetLine: Record "Time Sheet Line";
        UsageLine: Record "TS Usage Line ori";
        Visit: Record "Proj. Field Visit ori";
    begin
        // Issue #312, expected 2 | Time: no date dependency | Risk: permissions
        LowerToReader();
        AssertFields(Database::"Proj. Follow-up Request ori", FieldRange(1, 4), true);
        AssertFields(Database::"Proj. Follow-up Request ori", FieldRange(FollowUpRequest.FieldNo(Description), FollowUpRequest.FieldNo(Urgency)), false);
        AssertFields(Database::"Proj. Follow-up Request ori", FieldRange(FollowUpRequest.FieldNo(Status), FollowUpRequest.FieldNo("Rejection Reason")), true);
        AssertFields(Database::"Proj. Follow-up Req. Line ori", FieldRange(1, 2), true);
        AssertFields(Database::"Proj. Follow-up Req. Line ori", FieldRange(FollowUpLine.FieldNo("Item No."), FollowUpLine.FieldNo(Quantity)), false);
        AssertFields(Database::"Proj. Follow-up Req. Line ori", FieldRange(FollowUpLine.FieldNo("Planning Line No."), FollowUpLine.FieldNo("Is Photo")), true);
        AssertFields(Database::"Proj. Field Visit ori", FieldRange(Visit.FieldNo("Started At"), Visit.FieldNo(Status)), true);
        AssertFields(Database::"Proj. Field Visit ori", FieldRange(Visit.FieldNo(Outcome), Visit.FieldNo(Note)), false);
        AssertFields(Database::"Proj. Field Visit ori", FieldRange(Visit.FieldNo("Signer Name"), Visit.FieldNo("Sign Photo Requests")), true);
        AssertFields(Database::"TS Usage Line ori", FieldRange(UsageLine.FieldNo("Time Sheet No."), UsageLine.FieldNo("Unit of Measure Code")), true);
        AssertField(Database::"TS Usage Line ori", UsageLine.FieldNo(Description), false);
        AssertFields(Database::"TS Usage Line ori", FieldRange(UsageLine.FieldNo(Status), UsageLine.FieldNo("Client Request Id")), true);
        AssertField(Database::"Purchase Line", PurchaseLine.FieldNo("Job No."), true);
        AssertField(Database::"Purchase Line", PurchaseLine.FieldNo("Job Task No."), true);
        AssertField(Database::"Purchase Line", PurchaseLine.FieldNo("Job Line Type"), true);
        AssertField(Database::"Purchase Line", PurchaseLine.FieldNo("Job Planning Line No."), true);
        AssertField(Database::"Purchase Line", PurchaseLine.FieldNo(Description), false);
        AssertField(Database::"Time Sheet Line", TimeSheetLine.FieldNo(Status), true);
        AssertField(Database::"Time Sheet Line", TimeSheetLine.FieldNo(Posted), true);
        AssertField(Database::"Time Sheet Line", TimeSheetLine.FieldNo(Description), false);
        AssertField(Database::"Time Sheet Detail", TimeSheetDetail.FieldNo(Status), true);
        AssertField(Database::"Time Sheet Detail", TimeSheetDetail.FieldNo(Posted), true);
        AssertField(Database::"Time Sheet Detail", TimeSheetDetail.FieldNo("Posted Quantity"), true);
        AssertField(Database::"Time Sheet Detail", TimeSheetDetail.FieldNo(Quantity), false);
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    /// <summary>Execute is the only inherent right: the user still cannot read or write this app's tables.</summary>
    [Test]
    procedure Issue312_InherentExecute_GivesNoDataAccess()
    var
        FollowUpRequest: Record "Proj. Follow-up Request ori";
        UsageLine: Record "TS Usage Line ori";
        Visit: Record "Proj. Field Visit ori";
    begin
        // Issue #312, expected 2 | Time: no date dependency | Risk: permissions
        LowerToReader();
        Assert.IsFalse(FollowUpRequest.ReadPermission(), 'The user must not read follow-up requests.');
        Assert.IsFalse(FollowUpRequest.WritePermission(), 'The user must not write follow-up requests.');
        Assert.IsFalse(UsageLine.ReadPermission(), 'The user must not read usage lines.');
        Assert.IsFalse(UsageLine.WritePermission(), 'The user must not write usage lines.');
        Assert.IsFalse(Visit.ReadPermission(), 'The user must not read visits.');
        Assert.IsFalse(Visit.WritePermission(), 'The user must not write visits.');
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    /// <summary>
    /// Fails when a codeunit of this app with an automatic subscriber on Message Argument ori lacks InherentPermissions = X or
    /// InherentEntitlements = X. A new guard codeunit is covered without a change here.
    /// </summary>
    [Test]
    procedure Issue312_MessageArgumentSubscribers_HaveInherentExecute()
    var
        CodeUnitMetadata: Record "CodeUnit Metadata";
        EventSubscription: Record "Event Subscription";
        ProjectsApp: ModuleInfo;
        Checked: List of [Integer];
        KnownGuard: Integer;
        Missing: TextBuilder;
    begin
        // Issue #312, test 3 | Time: no date dependency | Risk: permissions
        LowerPermissions.StopLoggingNAVPermissions();
        NavApp.GetModuleInfo('c847bab7-2525-4ff5-93c4-15512b3be1e5', ProjectsApp);
        EventSubscription.SetRange("Publisher Object Type", EventSubscription."Publisher Object Type"::Table);
        EventSubscription.SetRange("Publisher Object ID", Database::"Message Argument ori");
        EventSubscription.SetRange("Originating App Name", ProjectsApp.Name());
        EventSubscription.SetFilter("Subscriber Instance", '<>%1', 'Manual');
        if EventSubscription.FindSet() then
            repeat
                if not Checked.Contains(EventSubscription."Subscriber Codeunit ID") then begin
                    Checked.Add(EventSubscription."Subscriber Codeunit ID");
                    CodeUnitMetadata.Get(EventSubscription."Subscriber Codeunit ID");
                    if (CodeUnitMetadata.InherentPermissions <> 'X') or (CodeUnitMetadata.InherentEntitlements <> 'X') then
                        Missing.AppendLine(StrSubstNo(MissingPropertyTok, CodeUnitMetadata.ID, CodeUnitMetadata.Name, CodeUnitMetadata.InherentPermissions, CodeUnitMetadata.InherentEntitlements));
                end;
            until EventSubscription.Next() = 0;
        // An empty or partial scan must not pass.
        foreach KnownGuard in KnownGuards() do
            Assert.IsTrue(Checked.Contains(KnownGuard), 'The scan must find guard codeunit ' + Format(KnownGuard, 0, 9));
        Assert.AreEqual('', Missing.ToText(), 'Codeunits with automatic subscribers on Message Argument ori need both properties set to X.');
    end;

    local procedure AssertCustomerIsRead(LanguageId: Integer)
    var
        Customer: Record Customer;
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
    begin
        // [GIVEN] A customer of this test and a user without any permission set of this app.
        LowerPermissions.StopLoggingNAVPermissions();
        Customer.Init();
        Customer."No." := NewCode();
        Customer.Name := 'Guard rights 312';
        Customer.Insert(false);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(CustomerViewTok, Customer."No."));
        LowerToReader();
        // [WHEN] The user reads that customer with the generic data type.
        Response := Send("Message Type ori"::"Data.Records.Get", Request, LanguageId);
        LowerPermissions.StopLoggingNAVPermissions();
        // [THEN] The customer is returned.
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Success', ReadText(Response, 'status'), 'The read must succeed: ' + CopyStr(ResponseText, 1, 1000));
        Assert.IsTrue(ResponseText.Contains(Customer."No."), 'The customer must be returned: ' + CopyStr(ResponseText, 1, 1000));
        Assert.IsTrue(ResponseText.Contains('Guard rights 312'), 'The customer name must be returned.');
    end;

    local procedure AssertFields(TableNo: Integer; FieldNumbers: List of [Integer]; Closed: Boolean)
    var
        FieldNumber: Integer;
    begin
        foreach FieldNumber in FieldNumbers do
            AssertField(TableNo, FieldNumber, Closed);
    end;

    local procedure AssertField(TableNo: Integer; FieldNumber: Integer; Closed: Boolean)
    var
        TempArgument: Record "Message Argument ori" temporary;
        WritePolicy: Codeunit "Write Policy ori";
    begin
        if not Closed then begin
            Assert.IsFalse(WritePolicy.IsFieldWriteRestrictedForDataRecords(TableNo, FieldNumber), StrSubstNo(FieldOpenTok, TableNo, FieldNumber));
            exit;
        end;
        Assert.IsTrue(WritePolicy.IsFieldWriteRestrictedForDataRecords(TableNo, FieldNumber), StrSubstNo(FieldClosedTok, TableNo, FieldNumber));
        Assert.IsTrue(TempArgument.GetDedicatedMessageTypeHintForField(TableNo, FieldNumber).Contains('Projects.'), StrSubstNo(FieldHintTok, TableNo, FieldNumber));
    end;

    local procedure FieldRange(FromField: Integer; ToField: Integer) FieldNumbers: List of [Integer]
    var
        FieldNumber: Integer;
    begin
        for FieldNumber := FromField to ToField do
            FieldNumbers.Add(FieldNumber);
    end;

    local procedure AssertRefusedInBothLanguages(MessageType: Enum "Message Type ori"; Request: JsonObject; ExpectedText: Text)
    var
        English: Text;
        Icelandic: Text;
    begin
        English := AssertRefused(MessageType, Request, 1033, ExpectedText);
        Icelandic := AssertRefused(MessageType, Request, 1039, ExpectedText);
        Assert.AreNotEqual(English, Icelandic, 'The refusal follows the requested language.');
    end;

    local procedure AssertRefused(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer; ExpectedText: Text): Text
    var
        Response: JsonObject;
        GuardId: Integer;
        ResponseText: Text;
    begin
        if MessageType = MessageType::"Data.Records.Set" then
            LowerToWriter()
        else
            LowerToReader();
        Response := Send(MessageType, Request, LanguageId);
        LowerPermissions.StopLoggingNAVPermissions();
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Error', ReadText(Response, 'status'), 'The call must be refused: ' + CopyStr(ResponseText, 1, 1000));
        // The guard refusal names the table or the message type to use; a missing right names the guard codeunit.
        Assert.IsTrue(ResponseText.Contains(ExpectedText), 'The refusal must come from the guard: ' + CopyStr(ResponseText, 1, 1000));
        foreach GuardId in KnownGuards() do
            Assert.IsFalse(ResponseText.Contains(Format(GuardId, 0, 9)), 'The refusal must not come from a missing execute right: ' + CopyStr(ResponseText, 1, 1000));
        exit(ReadText(Response, 'error'));
    end;

    local procedure Send(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseTime: Duration;
        EmptyTaskId: Guid;
        MessageId: Guid;
        RequestText: Text;
        ResponseText: Text;
        ResponseContentType: Text[100];
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', '', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseContent, ResponseContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'Foundation must return a JSON response: ' + CopyStr(ResponseText, 1, 1000));
    end;

    /// <summary>A dashboard viewer. The execute right on the guards can only come from the codeunits themselves.</summary>
    local procedure LowerToReader()
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        AssertRoleHasNoAppGrant(DashboardViewerRoleTok);
        AssertRoleHasNoAppGrant(ReaderRoleTok);
        AssertRoleHasNoCodeunitWildcard(DashboardViewerRoleTok);
        AssertRoleHasNoCodeunitWildcard(ReaderRoleTok);
        LoadFoundationSession();
        LowerTo(DashboardViewerRoleTok);
    end;

    /// <summary>
    /// Foundation's internal codeunit Line Error Context ori is not in BIFROST DashView ori, so a user with that right must
    /// use it first in the session. Send a help type, never a generic data type: Business Central does not check execute
    /// again on a codeunit the session has loaded, so a data read here would load the guards and hide a missing right.
    /// </summary>
    local procedure LoadFoundationSession()
    var
        Request: JsonObject;
    begin
        Send("Message Type ori"::"Help.Namespaces.Get", Request, 1033);
    end;

    /// <summary>An API user without this app's permission sets, for the generic write.</summary>
    local procedure LowerToWriter()
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        AssertRoleHasNoAppGrant(ApiRoleTok);
        AssertRoleHasNoAppGrant(ReaderRoleTok);
        LowerTo(ApiRoleTok);
    end;

    local procedure LowerTo(RoleId: Code[20])
    var
        ProjectsSetup: Record "Projects Setup ori";
    begin
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet(ReaderRoleTok);
        LowerPermissions.AddPermissionSet(RoleId);
        Assert.IsFalse(ProjectsSetup.ReadPermission(), 'Restricted permissions must be active.');
    end;

    local procedure AssertRoleHasNoAppGrant(RoleId: Code[20])
    var
        ExpandedPermission: Record "Expanded Permission";
    begin
        ExpandedPermission.SetRange("Role ID", RoleId);
        Assert.IsFalse(ExpandedPermission.IsEmpty(), RoleId + ' must exist.');
        ExpandedPermission.SetRange("Object ID", 70013400, 70013599);
        Assert.IsTrue(ExpandedPermission.IsEmpty(), RoleId + ' must not grant an object of this app.');
    end;

    local procedure AssertRoleHasNoCodeunitWildcard(RoleId: Code[20])
    var
        ExpandedPermission: Record "Expanded Permission";
    begin
        ExpandedPermission.SetRange("Role ID", RoleId);
        ExpandedPermission.SetRange("Object Type", ExpandedPermission."Object Type"::Codeunit);
        ExpandedPermission.SetRange("Object ID", 0);
        Assert.IsTrue(ExpandedPermission.IsEmpty(), RoleId + ' must not grant all codeunits.');
    end;

    local procedure SetRequest(TableNo: Integer; PrimaryKey: JsonObject; FieldName: Text; FieldValue: Text) Request: JsonObject
    var
        DataArray: JsonArray;
        Fields: JsonObject;
        RecordObject: JsonObject;
    begin
        Fields.Add(FieldName, FieldValue);
        RecordObject.Add('primaryKey', PrimaryKey);
        RecordObject.Add('fields', Fields);
        DataArray.Add(RecordObject);
        Request.Add('tableId', TableNo);
        Request.Add('data', DataArray);
    end;

    local procedure KnownGuards() Guards: List of [Integer]
    begin
        Guards.Add(Codeunit::"Proj. Follow-up Restrict ori");
        Guards.Add(Codeunit::"Proj. Visit Restrict ori");
        Guards.Add(Codeunit::"Projects Purchase Restrict ori");
        Guards.Add(Codeunit::"Projects Setup Restrict ori");
        Guards.Add(Codeunit::"TS Create Restrict ori");
        Guards.Add(Codeunit::"TS Read Restrict ori");
        Guards.Add(Codeunit::"TS Sheet Restrict ori");
        Guards.Add(Codeunit::"TS Usage Restrict ori");
    end;

    local procedure TimeSheetTables() Tables: List of [Integer]
    begin
        Tables.Add(Database::"Time Sheet Header");
        Tables.Add(Database::"Time Sheet Line");
        Tables.Add(Database::"Time Sheet Detail");
        Tables.Add(Database::"Time Sheet Comment Line");
        Tables.Add(Database::"Time Sheet Posting Entry");
        Tables.Add(Database::"Time Sheet Header Archive");
        Tables.Add(Database::"Time Sheet Line Archive");
        Tables.Add(Database::"Time Sheet Detail Archive");
        Tables.Add(Database::"Time Sheet Cmt. Line Archive");
    end;

    local procedure WriteRestrictedTables() Tables: List of [Integer]
    begin
        Tables.Add(Database::"Time Sheet Header");
        Tables.Add(Database::"Time Sheet Line");
        Tables.Add(Database::"Time Sheet Detail");
        Tables.Add(Database::"Time Sheet Posting Entry");
        Tables.Add(Database::"Time Sheet Header Archive");
        Tables.Add(Database::"Time Sheet Line Archive");
        Tables.Add(Database::"Time Sheet Detail Archive");
        Tables.Add(Database::"Time Sheet Cmt. Line Archive");
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('X312' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20));
    end;

    local procedure ReadText(Json: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Json.Get(PropertyName, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsText());
    end;
}
