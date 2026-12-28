namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.Resources.Resource;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Customer sign-off and PDF report behavior for issue #86; SaaS Team Member proof remains separate.</summary>
codeunit 97194 "Proj. Visit Sign Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    var
        Library: Codeunit "Projects Test Library ori";
        Assert: Codeunit "Library Assert";
        Fixture: Codeunit "Proj. Visit Sign Fixture ori";

    [Test]
    // AC3 (issue #203, ruling 7871498985): this is the dispatcher-positive test. A licensed caller signs the visit through
    // Projects.Visit.SignOff via Library.Run (Dispatcher.EnqueueAndProcess) and the visit is signed and locked.
    procedure Scenario_AC01_SignAndPreview()
    var
        Visit: Record "Proj. Field Visit ori";
        Staging: Codeunit "Blob Staging ori";
        Response: JsonObject;
        Request: JsonObject;
        Token: JsonToken;
        Photos: JsonArray;
        SignatureId: Guid;
        PhotoId: Guid;
    begin
        // [GIVEN] A synthetic completed visit, two usage lines and customer-captured test image bytes.
        Fixture.Seed(Visit);
        SignatureId := Fixture.StageImage(' IMAGE/PNG; charset=binary ', true);
        PhotoId := Fixture.StageImage('image/png', true);
        Request := SignRequest(Visit, SignatureId);
        Photos.Add(Format(PhotoId, 0, 4));
        Request.Add('photoStagingIds', Photos);
        // [WHEN] The technician signs and then previews the visit.
        Response := Run("Message Type ori"::"Projects.Visit.SignOff", Request);
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
        Visit.Get(Visit."Entry No.");
        Assert.IsTrue(Visit.Signed and Visit.Locked, 'Signed and locked.');
        Assert.AreEqual('Synthetic signer', Visit."Signer Name", 'Signer.');
        Assert.AreEqual(SignatureId, Visit."Signature Id", 'Signature reference.');
        Assert.IsTrue(Visit."Signed At" <> 0DT, 'Signature timestamp.');
        Visit.CalcFields(Signature);
        Assert.IsTrue(Visit.Signature.HasValue(), 'Signature bytes on visit.');
        Assert.AreEqual(1, Visit.Photos.Count(), 'Photo attached to visit.');
        Assert.IsFalse(Staging.Exists(SignatureId), 'Signature consumed once.');
        Assert.IsFalse(Staging.Exists(PhotoId), 'Photo consumed once.');
        Response := Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit));
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
        Assert.AreEqual('visit@example.invalid', TextOf(Response, 'recipient'), 'Synthetic recipient.');
        Response.Get('usageLines', Token);
        Assert.AreEqual(2, Token.AsArray().Count(), 'Two usage lines.');
        Response.Get('visit', Token);
        Assert.AreEqual('2.5', TextOf(Token.AsObject(), 'hours'), 'Visit hours.');
        Response.Get('report', Token);
        Assert.AreEqual('70013460', TextOf(Token.AsObject(), 'id'), 'Report id.');
    end;

    [Test]
    procedure Scenario_AC04_InvalidImageRollsBackTake()
    var
        Visit: Record "Proj. Field Visit ori";
        Staging: Codeunit "Blob Staging ori";
        Id: Guid;
    begin
        Fixture.Seed(Visit);
        Id := Fixture.StageImage('image/png', false);
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Id)), 'InvalidParameterFormat');
        Assert.IsTrue(Staging.Exists(Id), 'Failed signature must not consume staging.');
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed or Visit.Locked, 'No visit mutation.');
    end;

    [Test]
    procedure Scenario_AC04_ContentTypeRollsBackTake()
    var
        Visit: Record "Proj. Field Visit ori";
        Staging: Codeunit "Blob Staging ori";
        Id: Guid;
    begin
        Fixture.Seed(Visit);
        Id := Fixture.StageImage('text/plain', true);
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Id)), 'InvalidParameterFormat');
        Assert.IsTrue(Staging.Exists(Id), 'Refused metadata must not consume staging.');
    end;

    [Test]
    procedure Scenario_AC04_MissingSigner()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := SignRequest(Visit, CreateGuid());
        Request.Remove('signerName');
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'MissingParameter');
    end;

    [Test]
    procedure Scenario_AC04_UnknownAndMalformedKeys()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := ById(Visit);
        Request.Add('unknown', true);
        Refusal(Run("Message Type ori"::"Projects.VisitReport.Get", Request), 'UnknownParameter');
        Clear(Request);
        Request.Add('visitId', 'not-an-integer');
        Refusal(Run("Message Type ori"::"Projects.VisitReport.Get", Request), 'InvalidParameterFormat');
    end;

    [Test]
    procedure Scenario_AC04_UnknownVisitAndStaging()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, CreateGuid())), 'RecordNotFound');
        Request.Add('visitId', 2147483647);
        Refusal(Run("Message Type ori"::"Projects.VisitReport.Get", Request), 'RecordNotFound');
    end;

    [Test]
    procedure Scenario_AC04_ConflictingIdentifiers()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := ById(Visit);
        Request.Add('taskNo', 'DIFFERENT');
        Refusal(Run("Message Type ori"::"Projects.VisitReport.Get", Request), 'ConflictingIdentifiers');
    end;

    [Test]
    procedure Scenario_AC04_OtherTechnicianRefused()
    var
        Visit: Record "Proj. Field Visit ori";
        Resource: Record Resource;
    begin
        Fixture.Seed(Visit);
        Resource.Get(Visit."Resource No.");
        Resource."Time Sheet Owner User ID" := 'X86OTHER';
        Resource.Modify();
        Refusal(Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit)), 'PermissionDenied');
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, CreateGuid())), 'PermissionDenied');
    end;

    [Test]
    procedure Scenario_AC04_RunningRefused()
    var
        Visit: Record "Proj. Field Visit ori";
    begin
        Fixture.Seed(Visit);
        Visit.Status := Visit.Status::Running;
        Visit.Modify();
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, CreateGuid())), 'PreconditionFailed');
    end;

    [Test]
    procedure Scenario_AC04_ReplayAndAlreadySigned()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
        Id: Guid;
    begin
        Fixture.Seed(Visit);
        Id := Fixture.StageImage('image/png', true);
        Request := SignRequest(Visit, Id);
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'status'), 'Initial sign.');
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'status'), 'Same request replays.');
        Request.Replace('clientRequestId', 'another-request');
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'PreconditionFailed');
    end;

    [Test]
    procedure Scenario_AC04_BadPhotoRollsBackSignature()
    var
        Visit: Record "Proj. Field Visit ori";
        Staging: Codeunit "Blob Staging ori";
        Request: JsonObject;
        Photos: JsonArray;
        Id: Guid;
    begin
        Fixture.Seed(Visit);
        Id := Fixture.StageImage('image/png', true);
        Request := SignRequest(Visit, Id);
        Photos.Add(Format(CreateGuid(), 0, 4));
        Request.Add('photoStagingIds', Photos);
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'RecordNotFound');
        Assert.IsTrue(Staging.Exists(Id), 'Signature restored after later photo failure.');
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed, 'Signature state rolled back.');
    end;

    [Test]
    procedure Scenario_AC05_ReadRoleCannotSign()
    var
        Visit: Record "Proj. Field Visit ori";
        Lower: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := SignRequest(Visit, CreateGuid());
        Commit();
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'PermissionDenied');
    end;

    [Test]
    procedure Scenario_AC05_TechnicianSignsAndReads()
    var
        Visit: Record "Proj. Field Visit ori";
        Lower: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := SignRequest(Visit, Fixture.StageImage('image/png', true));
        Commit();
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Lower.AddPermissionSet('PROJ FIELD TECH ori');
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'status'), 'Technician sign.');
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit)), 'status'), 'Technician preview.');
    end;

    [Test]
    procedure Scenario_AC03_StopCompleteAndUnlock()
    var
        Resource: Record Resource;
        Visit: Record "Proj. Field Visit ori";
        Lower: Codeunit "Library - Lower Permissions";
        OtherNos: List of [Code[20]];
        OtherOwners: List of [Text];
        i: Integer;
        Response: JsonObject;
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Fixture.StageImage('image/png', true))), 'status'), 'Sign.');
        Request := ById(Visit);
        Resource.SetFilter("No.", '<>%1', Visit."Resource No.");
        Resource.SetRange("Use Time Sheet", true);
        Resource.SetFilter("Time Sheet Owner User ID", '<>%1', '');
        if Resource.FindSet() then
            repeat
                OtherNos.Add(Resource."No.");
                OtherOwners.Add(Resource."Time Sheet Owner User ID");
            until Resource.Next() = 0;
        for i := 1 to OtherNos.Count() do
            if Resource.Get(OtherNos.Get(i)) then begin
                Resource."Time Sheet Owner User ID" := 'X86OTHER';
                Resource.Modify(false);
            end;
        Response := Run("Message Type ori"::"Projects.Visit.Stop", Request);
        Refusal(Response, 'PreconditionFailed');
        Assert.IsTrue(TextOf(Response, 'nextStep').Contains(Library.LocalizedText('unlock', 'aflæsa')), 'Stop refuses because signed visit is locked: ' + Format(Response));
        Response := Run("Message Type ori"::"Projects.Visit.Complete", Request);
        Refusal(Response, 'PreconditionFailed');
        Assert.IsTrue(TextOf(Response, 'nextStep').Contains(Library.LocalizedText('unlock', 'aflæsa')), 'Complete refuses because signed visit is locked.');
        for i := 1 to OtherNos.Count() do
            if Resource.Get(OtherNos.Get(i)) then begin
                Resource."Time Sheet Owner User ID" := CopyStr(OtherOwners.Get(i), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
                Resource.Modify(false);
            end;
        Visit.Get(Visit."Entry No.");
        Commit();
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Lower.AddPermissionSet('PROJ FIELD TECH ori');
        asserterror Codeunit.Run(Codeunit::"Proj. Visit Unlock ori", Visit);
        Clear(Lower);
        Lower.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        Codeunit.Run(Codeunit::"Proj. Visit Unlock ori", Visit);
        Assert.IsFalse(Visit.Locked, 'Manager unlock.');
    end;

    [Test]
    procedure Scenario_AC02_Pdf1033()
    begin
        CheckPdf(1033);
    end;

    [Test]
    procedure Scenario_AC02_Pdf1039()
    begin
        CheckPdf(1039);
    end;

    [Test]
    procedure Scenario_AC07_GenericSignFieldsRefused()
    var
        Visit: Record "Proj. Field Visit ori";
        Fields: JsonObject;
        Response: JsonObject;
        FieldNames: List of [Text];
        FieldName: Text;
    begin
        Fixture.Seed(Visit);
        Commit();
        FieldNames.AddRange('Signer Name', 'Signed At', 'Locked');
        foreach FieldName in FieldNames do begin
            Clear(Fields);
            case FieldName of
                'Signer Name':
                    Fields.Add(FieldName, 'Not allowed');
                'Signed At':
                    Fields.Add(FieldName, Format(CurrentDateTime(), 0, 9));
                'Locked':
                    Fields.Add(FieldName, true);
            end;
            Response := GenericWrite(Visit."Entry No.", Fields);
            Refusal(Response, 'PermissionDenied');
            Assert.IsTrue(TextOf(Response, 'nextStep').Contains('Projects.Visit.SignOff'), 'Dedicated sign-off hint.');
        end;
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed or Visit.Locked, 'Generic writes changed nothing.');
    end;

    [Test]
    procedure Scenario_AC08_HelpBothLanguages()
    begin
        AssertHelp("Message Type ori"::"Projects.VisitReport.Get");
        AssertHelp("Message Type ori"::"Projects.Visit.SignOff");
    end;

    [Test]
    procedure Scenario_AC04_ConsumedStagingRefused()
    var
        Visit: Record "Proj. Field Visit ori";
        Staging: Codeunit "Blob Staging ori";
        Blob: Codeunit "Temp Blob";
        Id: Guid;
    begin
        Fixture.Seed(Visit);
        Id := Fixture.StageImage('image/png', true);
        Assert.IsTrue(Staging.Take(Id, Blob), 'Consume owned fixture.');
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Id)), 'RecordNotFound');
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed, 'Consumed signature changed nothing.');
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
        Request.Add('tableId', Database::"Proj. Field Visit ori");
        Request.Add('data', Rows);
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.Execute("Message Type ori"::"Data.Records.Set", "Message Version ori"::"1.0", '', 'XVISIT86', 'application/json', RequestContent, ResponseContent, ContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure AssertHelp(MessageType: Enum "Message Type ori")
    var
        Api: Interface "Msg Interface ori";
        Contract: Interface "Msg Contract ori";
        Discovery: Interface "Msg Discovery ori";
        English: Text;
        Icelandic: Text;
        EnglishKeywords: Text;
        IcelandicKeywords: Text;
        Overview: Text;
        IcelandicOverview: Text;
        Notes: Text;
        Previous: Integer;
    begin
        Api := MessageType;
        Contract := MessageType;
        Discovery := MessageType;
        Previous := GlobalLanguage();
        GlobalLanguage(1033);
        English := Api.GetDescription();
        EnglishKeywords := Discovery.GetKeywords();
        Assert.IsTrue(Contract.GetOverview(Overview), 'Overview.');
        Assert.IsTrue(Contract.GetNotes(Notes), 'Notes.');
        Assert.IsFalse(English.Contains('message type'), 'No message type wording.');
        Assert.IsFalse(Overview.Contains('codeunit'), 'No AL object name.');
        GlobalLanguage(1039);
        Icelandic := Api.GetDescription();
        IcelandicKeywords := Discovery.GetKeywords();
        Assert.IsTrue(Contract.GetOverview(IcelandicOverview), 'Icelandic overview.');
        Assert.AreNotEqual(English, Icelandic, 'Discovery is translated.');
        Assert.AreEqual(EnglishKeywords.Split(',').Count(), IcelandicKeywords.Split(',').Count(), 'Keyword counts match.');
        Assert.AreEqual(Overview, IcelandicOverview, 'Chapters stay English.');
        GlobalLanguage(Previous);
    end;

    [Test]
    procedure Scenario_AC01_ResolveByProjectTaskDate()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request.Add('projectNo', Visit."Project No.");
        Request.Add('taskNo', Visit."Task No.");
        Request.Add('date', Format(Visit.Date, 0, 9));
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.VisitReport.Get", Request), 'status'), 'Alternate identifier.');
    end;

    [Test]
    procedure Scenario_AC04_SignerLengthBoundary()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
        Response: JsonObject;
        Id: Guid;
    begin
        Fixture.Seed(Visit);
        Id := Fixture.StageImage('image/png', true);
        Request := SignRequest(Visit, Id);
        Request.Replace('signerName', PadStr('X', 101, 'X'));
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'InvalidParameterFormat');
        Request.Replace('signerName', PadStr('X', 100, 'X'));
        Response := Run("Message Type ori"::"Projects.Visit.SignOff", Request);
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
    end;

    [Test]
    procedure Scenario_AC03_UsageRegisterRefusedAfterSign()
    var
        Visit: Record "Proj. Field Visit ori";
        Usage: Record "TS Usage Line ori";
        Request: JsonObject;
        Response: JsonObject;
        CountBefore: Integer;
    begin
        Fixture.Seed(Visit);
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Fixture.StageImage('image/png', true))), 'status'), 'Sign.');
        Usage.SetRange("Time Sheet No.", Visit."Time Sheet No.");
        CountBefore := Usage.Count();
        Request.Add('timeSheetNo', Visit."Time Sheet No.");
        Request.Add('lineNo', Visit."Time Sheet Line No.");
        Request.Add('type', 'Resource');
        Request.Add('no', Visit."Resource No.");
        Request.Add('date', Format(Visit.Date, 0, 9));
        Request.Add('quantity', 1);
        Response := Run("Message Type ori"::"Projects.Usage.Register", Request);
        Refusal(Response, 'PreconditionFailed');
        Assert.IsTrue(TextOf(Response, 'nextStep').Contains(Library.LocalizedText('unlock', 'aflæsa')), 'Usage names the signed-visit lock.');
        Assert.AreEqual(CountBefore, Usage.Count(), 'No new usage.');
    end;

    [Test]
    procedure Scenario_AC05_NoPermissionsRefused()
    var
        Visit: Record "Proj. Field Visit ori";
        Lower: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := SignRequest(Visit, CreateGuid());
        Commit();
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori'); // dispatcher queue access, no Projects visit rights (#203)
        Refusal(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'PermissionDenied');
        Refusal(Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit)), 'PermissionDenied');
    end;

    [Test]
    procedure Scenario_AC27_ReportVisitIdManyRes()
    var
        Visit: Record "Proj. Field Visit ori";
        Response: JsonObject;
        Second: Code[20];
    begin
        Fixture.Seed(Visit);
        Second := SecondOwned();
        Response := Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit));
        ResourceRefusal(Response, 'ConflictingIdentifiers');
        Assert.IsTrue(TextOf(Response, 'expected').Contains(Visit."Resource No.") and TextOf(Response, 'expected').Contains(Second), 'Both owned resources are listed: ' + Dump(Response));
    end;

    [Test]
    procedure Scenario_AC28_ReportKeysManyRes()
    var
        Visit: Record "Proj. Field Visit ori";
    begin
        Fixture.Seed(Visit);
        SecondOwned();
        ResourceRefusal(Run("Message Type ori"::"Projects.VisitReport.Get", ByKeys(Visit)), 'ConflictingIdentifiers');
    end;

    [Test]
    procedure Scenario_Report_SelectedOwnResource_Succeeds()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        SecondOwned();
        Request := ById(Visit);
        Request.Add('resourceNo', Visit."Resource No.");
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.VisitReport.Get", Request), 'status'), 'Selected own resource.');
        Request := ByKeys(Visit);
        Request.Add('resourceNo', Visit."Resource No.");
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.VisitReport.Get", Request), 'status'), 'Selected own resource by keys.');
    end;

    [Test]
    procedure Scenario_AC30_ReportForeignRes()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := ById(Visit);
        Request.Add('resourceNo', ForeignResource());
        ResourceRefusal(Run("Message Type ori"::"Projects.VisitReport.Get", Request), 'PermissionDenied');
    end;

    [Test]
    procedure Scenario_AC31_ReportUnknownRes()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := ById(Visit);
        Request.Add('resourceNo', 'NOSUCHRES127');
        ResourceRefusal(Run("Message Type ori"::"Projects.VisitReport.Get", Request), 'RecordNotFound');
    end;

    [Test]
    procedure Scenario_AC32_SignVisitIdManyRes()
    var
        Visit: Record "Proj. Field Visit ori";
        Response: JsonObject;
        Second: Code[20];
    begin
        Fixture.Seed(Visit);
        Second := SecondOwned();
        Response := Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Fixture.StageImage('image/png', true)));
        ResourceRefusal(Response, 'ConflictingIdentifiers');
        Assert.IsTrue(TextOf(Response, 'expected').Contains(Visit."Resource No.") and TextOf(Response, 'expected').Contains(Second), 'Both owned resources are listed: ' + Dump(Response));
    end;

    [Test]
    procedure Scenario_AC33_SignManyResNotSigned()
    var
        Visit: Record "Proj. Field Visit ori";
    begin
        Fixture.Seed(Visit);
        SecondOwned();
        Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Fixture.StageImage('image/png', true)));
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed, 'The visit stays unsigned.');
    end;

    [Test]
    procedure Scenario_AC34_SignKeysManyRes()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        SecondOwned();
        Request := SignRequest(Visit, Fixture.StageImage('image/png', true));
        Request.Remove('visitId');
        Request.Add('projectNo', Visit."Project No.");
        Request.Add('taskNo', Visit."Task No.");
        Request.Add('date', Format(Visit.Date, 0, 9));
        ResourceRefusal(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'ConflictingIdentifiers');
    end;

    [Test]
    procedure Scenario_AC35_SignOwnRes()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        SecondOwned();
        Request := SignRequest(Visit, Fixture.StageImage('image/png', true));
        Request.Add('resourceNo', Visit."Resource No.");
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'status'), 'Signed with the selected resource.');
        Visit.Get(Visit."Entry No.");
        Assert.IsTrue(Visit.Signed, 'The visit is signed.');
    end;

    [Test]
    procedure Scenario_AC36_SignMismatchRes()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := SignRequest(Visit, Fixture.StageImage('image/png', true));
        Request.Add('resourceNo', SecondOwned());
        ResourceRefusal(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'ConflictingIdentifiers');
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed, 'The visit stays unsigned.');
    end;

    [Test]
    procedure Scenario_AC37_SignForeignRes()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := SignRequest(Visit, Fixture.StageImage('image/png', true));
        Request.Add('resourceNo', ForeignResource());
        ResourceRefusal(Run("Message Type ori"::"Projects.Visit.SignOff", Request), 'PermissionDenied');
    end;

    [Test]
    procedure Scenario_AC46_SignNoPermDenied()
    var
        Visit: Record "Proj. Field Visit ori";
        Lower: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := SignRequest(Visit, CreateGuid());
        Request.Add('resourceNo', Visit."Resource No.");
        Commit();
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori'); // dispatcher queue access, no Projects visit rights (#203)
        NoPermRefusal(Run("Message Type ori"::"Projects.Visit.SignOff", Request));
    end;

    [Test]
    procedure Scenario_AC47_SignNoPermNotSigned()
    var
        Visit: Record "Proj. Field Visit ori";
        Lower: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := SignRequest(Visit, CreateGuid());
        Commit();
        Lower.PushPermissionSetWithoutDefaults('BIFROST Read ori'); // dispatcher queue access, no Projects visit rights (#203)
        Run("Message Type ori"::"Projects.Visit.SignOff", Request);
        Lower.SetO365Full();
        Lower.AddPermissionSet('PROJ VISIT ori');
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed, 'The visit stays unsigned.');
    end;

    [Test]
    procedure Scenario_AC48_ReportNoPermDenied()
    var
        Visit: Record "Proj. Field Visit ori";
        Lower: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
    begin
        Fixture.Seed(Visit);
        Request := ById(Visit);
        Request.Add('resourceNo', Visit."Resource No.");
        Commit();
        Lower.PushPermissionSetWithoutDefaults('ProjVisit86None ori');
        NoPermRefusal(Run("Message Type ori"::"Projects.VisitReport.Get", Request));
    end;

    [Test]
    procedure Scenario_285_AC1_SetupResourceUsed_1033()
    begin
        Check285AC1_SetupResourceUsed(1033);
    end;

    [Test]
    procedure Scenario_285_AC2_NoSetupManyListed_1033()
    begin
        Check285AC2_NoSetupManyListed(1033);
    end;

    [Test]
    procedure Scenario_285_AC3_ForeignSetupRefused_1033()
    begin
        Check285AC3_ForeignSetupRefused(1033);
    end;

    [Test]
    procedure Scenario_285_VisitOfOtherResource_1033()
    begin
        Check285VisitOfOtherResource(1033);
    end;

    [Test]
    procedure Scenario_285_ForeignVisitStaysDenied_1033()
    begin
        Check285ForeignVisitStaysDenied(1033);
    end;

    [Test]
    procedure Scenario_285_AC1_SetupResourceUsed_1039()
    begin
        Check285AC1_SetupResourceUsed(1039);
    end;

    [Test]
    procedure Scenario_285_AC2_NoSetupManyListed_1039()
    begin
        Check285AC2_NoSetupManyListed(1039);
    end;

    [Test]
    procedure Scenario_285_AC3_ForeignSetupRefused_1039()
    begin
        Check285AC3_ForeignSetupRefused(1039);
    end;

    [Test]
    procedure Scenario_285_VisitOfOtherResource_1039()
    begin
        Check285VisitOfOtherResource(1039);
    end;

    [Test]
    procedure Scenario_285_ForeignVisitStaysDenied_1039()
    begin
        Check285ForeignVisitStaysDenied(1039);
    end;

    local procedure Check285AC1_SetupResourceUsed(LanguageId: Integer)
    var
        Visit: Record "Proj. Field Visit ori";
        Previous: Code[20];
        CreatedRow: Boolean;
        OldLanguage: Integer;
    begin
        Fixture.Seed(Visit);
        SecondOwned();
        SetSetup285(Visit."Resource No.", Previous, CreatedRow);
        OldLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Success285(Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit)));
        Success285(Run("Message Type ori"::"Projects.VisitReport.Get", ByKeys(Visit)));
        Success285(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Fixture.StageImage('image/png', true))));
        GlobalLanguage(OldLanguage);
        Visit.Get(Visit."Entry No.");
        Assert.IsTrue(Visit.Signed, 'Signed with the setup resource.');
        RestoreSetup285(Previous, CreatedRow);
    end;

    local procedure Check285AC2_NoSetupManyListed(LanguageId: Integer)
    var
        Visit: Record "Proj. Field Visit ori";
        Previous: Code[20];
        Second: Code[20];
        CreatedRow: Boolean;
        OldLanguage: Integer;
    begin
        Fixture.Seed(Visit);
        Second := SecondOwned();
        SetSetup285('', Previous, CreatedRow);
        OldLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        List285(Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit)), Visit."Resource No.", Second);
        List285(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Fixture.StageImage('image/png', true))), Visit."Resource No.", Second);
        GlobalLanguage(OldLanguage);
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed, 'The visit stays unsigned.');
        RestoreSetup285(Previous, CreatedRow);
    end;

    // The caller owns only the visit's resource and the setup names somebody else's: refused, never replaced.
    local procedure Check285AC3_ForeignSetupRefused(LanguageId: Integer)
    var
        Visit: Record "Proj. Field Visit ori";
        Previous: Code[20];
        Foreign: Code[20];
        CreatedRow: Boolean;
        OldLanguage: Integer;
    begin
        Fixture.Seed(Visit);
        Foreign := ForeignResource();
        SetSetup285(Foreign, Previous, CreatedRow);
        OldLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        SetupRefusal285(Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit)), Foreign);
        SetupRefusal285(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Fixture.StageImage('image/png', true))), Foreign);
        GlobalLanguage(OldLanguage);
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed, 'The visit stays unsigned.');
        RestoreSetup285(Previous, CreatedRow);
    end;

    // Ruling point 3: visitId of a visit made by another own resource than the setup one, without resourceNo.
    local procedure Check285VisitOfOtherResource(LanguageId: Integer)
    var
        Visit: Record "Proj. Field Visit ori";
        Previous: Code[20];
        CreatedRow: Boolean;
        OldLanguage: Integer;
    begin
        Fixture.Seed(Visit);
        SetSetup285(SecondOwned(), Previous, CreatedRow);
        OldLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Mismatch285(Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit)));
        Mismatch285(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Fixture.StageImage('image/png', true))));
        // By keys the selected resource has no visit that day.
        Refusal(Run("Message Type ori"::"Projects.VisitReport.Get", ByKeys(Visit)), 'RecordNotFound');
        GlobalLanguage(OldLanguage);
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed, 'The visit stays unsigned.');
        RestoreSetup285(Previous, CreatedRow);
    end;

    // Ruling point 4: a visit of a resource the caller does not own stays PermissionDenied.
    local procedure Check285ForeignVisitStaysDenied(LanguageId: Integer)
    var
        Visit: Record "Proj. Field Visit ori";
        Previous: Code[20];
        CreatedRow: Boolean;
        OldLanguage: Integer;
    begin
        Fixture.Seed(Visit);
        SetSetup285(SecondOwned(), Previous, CreatedRow);
        Visit."Resource No." := ForeignResource();
        Visit.Modify();
        OldLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        VisitDenied285(Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit)));
        VisitDenied285(Run("Message Type ori"::"Projects.VisitReport.Get", ByKeys(Visit)));
        VisitDenied285(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Fixture.StageImage('image/png', true))));
        GlobalLanguage(OldLanguage);
        RestoreSetup285(Previous, CreatedRow);
    end;

    local procedure Success285(Response: JsonObject)
    begin
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
    end;

    local procedure List285(Response: JsonObject; First: Code[20]; Second: Code[20])
    begin
        ResourceRefusal(Response, 'ConflictingIdentifiers');
        Assert.IsTrue(TextOf(Response, 'expected').Contains(First) and TextOf(Response, 'expected').Contains(Second), Dump(Response));
    end;

    local procedure SetupRefusal285(Response: JsonObject; SetupNo: Code[20])
    begin
        ResourceRefusal(Response, 'PermissionDenied');
        Assert.AreEqual(SetupNo, TextOf(Response, 'received'), Dump(Response));
        Assert.IsTrue(TextOf(Response, 'nextStep').Contains(Library.LocalizedText('Fix Resource No.', 'Lagaðu forðanúmerið')), Dump(Response));
    end;

    local procedure Mismatch285(Response: JsonObject)
    begin
        ResourceRefusal(Response, 'ConflictingIdentifiers');
        Assert.AreEqual(Library.LocalizedText('Send resourceNo with the resource of the visit.', 'Sendu resourceNo með forða heimsóknarinnar.'), TextOf(Response, 'nextStep'), Dump(Response));
    end;

    local procedure VisitDenied285(Response: JsonObject)
    begin
        Refusal(Response, 'PermissionDenied');
        Assert.AreEqual('visitId', TextOf(Response, 'parameter'), Dump(Response));
    end;

    local procedure SetSetup285(ResourceNo: Code[20]; var Previous: Code[20]; var CreatedRow: Boolean)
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

    local procedure RestoreSetup285(Previous: Code[20]; CreatedRow: Boolean)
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

    local procedure ByKeys(Visit: Record "Proj. Field Visit ori") Request: JsonObject
    begin
        Request.Add('projectNo', Visit."Project No.");
        Request.Add('taskNo', Visit."Task No.");
        Request.Add('date', Format(Visit.Date, 0, 9));
    end;

    local procedure SecondOwned(): Code[20]
    begin
        exit(NewResource(CopyStr(UpperCase(UserId()), 1, 50)));
    end;

    local procedure ForeignResource(): Code[20]
    begin
        exit(NewResource('X127FOREIGN'));
    end;

    local procedure NewResource(Owner: Code[50]): Code[20]
    var
        Resource: Record Resource;
    begin
        Resource."No." := CopyStr('X127' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20);
        Resource.Name := 'Synthetic resource';
        Resource."Use Time Sheet" := true;
        Resource."Time Sheet Owner User ID" := Owner;
        Resource.Insert();
        exit(Resource."No.");
    end;

    local procedure ResourceRefusal(Response: JsonObject; Expected: Text)
    begin
        Refusal(Response, Expected);
        Assert.AreEqual('resourceNo', TextOf(Response, 'parameter'), Dump(Response));
    end;

    local procedure NoPermRefusal(Response: JsonObject)
    begin
        Refusal(Response, 'PermissionDenied');
        Assert.AreEqual('', TextOf(Response, 'parameter'), Dump(Response));
    end;

    local procedure CheckPdf(LanguageId: Integer)
    var
        Visit: Record "Proj. Field Visit ori";
        Staging: Codeunit "Blob Staging ori";
        Blob: Codeunit "Temp Blob";
        Input: InStream;
        Id: Guid;
        Prefix: Text;
        PreviousLanguage: Integer;
        ReportText: Text;
    begin
        Fixture.Seed(Visit);
        Assert.AreEqual('Success', TextOf(Run("Message Type ori"::"Projects.Visit.SignOff", SignRequest(Visit, Fixture.StageImage('image/png', true))), 'status'), 'Signed report fixture.');
        Visit.Get(Visit."Entry No.");
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ReportText := Fixture.RenderedWordText(Visit);
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(ReportText.Contains('Synthetic signer'), 'Merged report contains signer: ' + ReportText);
        Assert.IsTrue(ReportText.Contains('Synthetic equipment repaired'), 'Merged report contains outcome.');
        Assert.IsTrue(ReportText.Contains('Synthetic part 1'), 'Merged report contains first usage line.');
        Assert.IsTrue(ReportText.Contains('Synthetic part 2'), 'Merged report contains second usage line.');
        GlobalLanguage(LanguageId);
        Id := Fixture.Render(Visit);
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(Staging.Take(Id, Blob), 'PDF taken from staging.');
        Assert.IsTrue(Blob.Length() > 1000, 'Nonempty PDF.');
        Blob.CreateInStream(Input);
        Input.ReadText(Prefix, 4);
        Assert.AreEqual('%PDF', Prefix, 'Native PDF signature.');
        Assert.IsFalse(Staging.Exists(Id), 'PDF one-shot staging consumed.');
    end;

    [Test]
    procedure Scenario_AC02_DirectCallWithoutLicensedCallerRefused()
    var
        Visit: Record "Proj. Field Visit ori";
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "Proj. Visit Sign Impl ori";
        Staging: Codeunit "Blob Staging ori";
        Id: Guid;
        NullGuid: Guid;
        Response: JsonObject;
    begin
        // [GIVEN] A visit and a staged signature.
        Fixture.Seed(Visit);
        Id := Fixture.StageImage('image/png', true);
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.Visit.SignOff";
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(SignRequest(Visit, Id));
        Commit();
        // [WHEN] The Impl is called directly (not through the dispatcher), so the argument is not licensed.
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        // [THEN] The licence error is raised (1033 exact text; 1039 text is Foundation's) and nothing changed.
        // Nothing can be "sent": Projects does not send e-mail (NotesLbl of the Impl).
        if GlobalLanguage() = 1033 then
            Assert.ExpectedError('This operation requires a valid license.')
        else
            Assert.IsTrue(GetLastErrorText() <> '', 'A licence error is raised.');
        Visit.Get(Visit."Entry No.");
        Assert.IsFalse(Visit.Signed, 'Not signed.');
        Assert.IsFalse(Visit.Locked, 'Not locked.');
        Assert.AreEqual('', Visit."Signer Name", 'No signer.');
        Assert.AreEqual(NullGuid, Visit."Signature Id", 'No signature id.');
        Assert.AreEqual(0DT, Visit."Signed At", 'No sign time.');
        Assert.IsTrue(Staging.Exists(Id), 'Staged signature not consumed.');
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual(0, Response.Keys().Count(), 'Empty response.');
    end;

    [Test]
    procedure Scenario_AC02_I202_ReportDirectCallUnlicensedRefused()
    var
        Visit: Record "Proj. Field Visit ori";
        Before: Record "Proj. Field Visit ori";
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "Proj. Visit Report Impl ori";
        Response: JsonObject;
        VisitCount: Integer;
        SavedLanguage: Integer;
    begin
        // Issue #202 AC2 | Time: no date dependency | Risk: None
        // [GIVEN] A completed visit owned by the caller and an argument built outside Message Task ori (not licensed).
        Fixture.Seed(Visit);
        Before := Visit;
        VisitCount := Visit.Count();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := "Message Type ori"::"Projects.VisitReport.Get";
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(ById(Visit));
        Commit();
        // [WHEN] The Impl is called directly, not through the dispatcher.
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        GlobalLanguage(SavedLanguage);
        // [THEN] Foundation's licence error is raised and nothing is written or answered (the report path sends nothing).
        Assert.ExpectedError('This operation requires a valid license.');
        Visit.Reset();
        Assert.AreEqual(VisitCount, Visit.Count(), 'No visit inserted or deleted.');
        Visit.Get(Before."Entry No.");
        Assert.AreEqual(Before.Status, Visit.Status, 'Status unchanged.');
        Assert.AreEqual(Before."Signature Id", Visit."Signature Id", 'Signature id unchanged.');
        Assert.AreEqual(Before.Signed, Visit.Signed, 'Signed unchanged.');
        Assert.AreEqual(Before.Locked, Visit.Locked, 'Locked unchanged.');
        Assert.AreEqual(Before."Hours Written", Visit."Hours Written", 'Hours unchanged.');
        Assert.AreEqual(Before.SystemModifiedAt, Visit.SystemModifiedAt, 'Visit not modified.');
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual(0, Response.Keys().Count(), 'No response: ' + Dump(Response));
    end;

    [Test]
    procedure Scenario_AC03_I202_ReportThroughDispatcher()
    var
        Visit: Record "Proj. Field Visit ori";
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        Response: JsonObject;
        Token: JsonToken;
        ContentType: Text[100];
        RequestText: Text;
        ResponseText: Text;
    begin
        // Issue #202 AC3 | Time: no date dependency | Risk: None
        // [GIVEN] A completed visit owned by the caller.
        Fixture.Seed(Visit);
        ById(Visit).WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Commit();
        // [WHEN] Projects.VisitReport.Get runs through Dispatcher ori (licensed caller path).
        Dispatcher.Execute("Message Type ori"::"Projects.VisitReport.Get", "Message Version ori"::"1.0", '', 'XVISIT202', 'application/json', RequestContent, ResponseContent, ContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
        // [THEN] The report answers for that visit.
        Assert.AreEqual('Success', TextOf(Response, 'status'), Dump(Response));
        Assert.IsTrue(Response.SelectToken('visit.visitId', Token), 'Visit object: ' + Dump(Response));
        Assert.AreEqual(Visit."Entry No.", Token.AsValue().AsInteger(), 'Visit id.');
    end;

    [Test]
    procedure Scenario_284_ReportSummaryHours()
    var
        Visit: Record "Proj. Field Visit ori";
        Language: Integer;
        OldLanguage: Integer;
    begin
        // [GIVEN] A synthetic completed visit of 2.5 hours.
        Fixture.Seed(Visit);
        OldLanguage := GlobalLanguage();
        foreach Language in Library.RefusalLanguages() do begin
            GlobalLanguage(Language);
            // [WHEN] The report is read with decimal and with whole hours. [THEN] The separator follows the message language.
            Visit."Hours Written" := 2.5;
            Visit.Modify(false);
            Assert.AreEqual(
                StrSubstNo(Library.LocalizedText('Visit %1: 2.5 hours.', 'Heimsókn %1: 2,5 stundir.'), Visit."Entry No."),
                TextOf(Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit)), 'summary'), 'Decimal hours.');
            Visit."Hours Written" := 3;
            Visit.Modify(false);
            Assert.AreEqual(
                StrSubstNo(Library.LocalizedText('Visit %1: 3 hours.', 'Heimsókn %1: 3 stundir.'), Visit."Entry No."),
                TextOf(Run("Message Type ori"::"Projects.VisitReport.Get", ById(Visit)), 'summary'), 'Whole hours.');
        end;
        GlobalLanguage(OldLanguage);
    end;

    local procedure ById(Visit: Record "Proj. Field Visit ori") Request: JsonObject
    begin
        Request.Add('visitId', Visit."Entry No.");
    end;

    local procedure SignRequest(Visit: Record "Proj. Field Visit ori"; Id: Guid) Request: JsonObject
    begin
        Request := ById(Visit);
        Request.Add('signerName', 'Synthetic signer');
        Request.Add('signatureStagingId', Format(Id, 0, 4));
        Request.Add('clientRequestId', 'synthetic-sign-request');
    end;

    /// <summary>Issue 199: Projects.Visit.Complete needs a licensed caller, so it runs through Dispatcher ori (no forged licence state).</summary>
    local procedure DispatchStop198(Request: JsonObject) Response: JsonObject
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
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.Visit.Stop", "Message Version ori"::"1.0", '', 'XVISITSTOP198', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure DispatchComplete199(Request: JsonObject) Response: JsonObject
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
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.Visit.Complete", "Message Version ori"::"1.0", '', 'XVISITCOMPLETE199', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure Run(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        UsageManager: Codeunit "TS Usage Mgt ori";
        SignManager: Codeunit "Proj. Visit Sign Mgt ori";
        VisitManager: Codeunit "Proj. Visit Mgt ori";
        Handler: Interface "Msg Interface ori";
    begin
        if MessageType = "Message Type ori"::"Projects.Visit.Complete" then
            exit(DispatchComplete199(Request));
        if MessageType = "Message Type ori"::"Projects.Visit.Stop" then
            exit(DispatchStop198(Request));
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := TempArgument.Version::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        Handler := TempArgument.GetMessageTypeInterface();
        Commit();
        // Usage license gating is outside this business-rule test (NOT_RUN per PR).
        // Exercise the same native manager as the existing usage suite; no licensed flag is fabricated.
        // Projects.Visit.SignOff has a licensed-caller guard (#203): it goes through the dispatcher, which marks the argument licensed
        // (ruling 7871498985 on #247, restated by fold ruling 7895759231). Projects.VisitReport.Get (#202) calls the same internal
        // native entry point as production.
        case MessageType of
            MessageType::"Projects.Usage.Register":
                UsageManager.Execute(TempArgument, 1);
            MessageType::"Projects.VisitReport.Get":
                SignManager.Execute(TempArgument, false);
            MessageType::"Projects.Visit.SignOff":
                Assert.IsTrue(Library.Run(TempArgument), 'Projects.Visit.SignOff runs through the dispatcher.');
            MessageType::"Projects.Visit.Complete":
                VisitManager.ExecuteComplete(TempArgument);
            MessageType::"Projects.Visit.Stop":
                VisitManager.ExecuteStop(TempArgument);
            else
                Handler.ExecuteBifrostTask(TempArgument);
        end;
        Response := TempArgument.GetResponseJson();
    end;

    local procedure Refusal(Response: JsonObject; Expected: Text)
    begin
        Assert.AreEqual('Error', TextOf(Response, 'status'), Dump(Response));
        Assert.AreEqual(Expected, TextOf(Response, 'code'), Dump(Response));
        Assert.IsTrue(TextOf(Response, 'nextStep') <> '', 'Refusal has next step.');
    end;

    local procedure TextOf(Value: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Value.Get(Name, Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure Dump(Value: JsonObject) Text: Text
    begin
        Value.WriteTo(Text);
    end;

    [Test]
    procedure Scenario_283_AC3_SignOffAndReportAnswersAreInHelp()
    var
        Visit: Record "Proj. Field Visit ori";
        Request: JsonObject;
        ReportRequest: JsonObject;
        Types: List of [Enum "Message Type ori"];
        MessageType: Enum "Message Type ori";
    begin
        // [SCENARIO] #283: every code and field that SignOff and VisitReport.Get return is in their help, in 1033 and 1039.
        Types.AddRange("Message Type ori"::"Projects.Visit.SignOff", "Message Type ori"::"Projects.VisitReport.Get");
        Fixture.Seed(Visit);
        Request := SignRequest(Visit, Fixture.StageImage('image/png', true));
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.SignOff", Request, '');
        ReportRequest := ById(Visit);
        Library.AssertCallInHelp("Message Type ori"::"Projects.VisitReport.Get", ReportRequest, '');
        Request.Replace('clientRequestId', 'x283-another');
        Library.AssertCallInHelp("Message Type ori"::"Projects.Visit.SignOff", Request, 'PreconditionFailed');
        foreach MessageType in Types do begin
            Library.AssertErrorHelpOncePerCode(MessageType);
            Clear(Request);
            Library.AssertCallInHelp(MessageType, Request, 'MissingParameter');
            Request.Add('date', 'x');
            Library.AssertCallInHelp(MessageType, Request, 'InvalidParameterFormat');
            Clear(Request);
            Request.Add('x283', true);
            Library.AssertCallInHelp(MessageType, Request, 'UnknownParameter');
            Clear(Request);
            Request.Add('visitId', 2147483647);
            Library.AssertCallInHelp(MessageType, Request, 'RecordNotFound');
            Request := ById(Visit);
            Request.Add('projectNo', 'X283OTHER');
            Library.AssertCallInHelp(MessageType, Request, 'ConflictingIdentifiers');
            Request := ById(Visit);
            Request.Add('resourceNo', ForeignResource());
            Library.AssertCallInHelp(MessageType, Request, 'PermissionDenied');
        end;
        Assert.IsFalse(Library.HelpListsCode("Message Type ori"::"Projects.VisitReport.Get", 'PreconditionFailed'), 'The report read has no state refusal.');
    end;
}
