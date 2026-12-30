namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>The three Projects events as a listener sees them: definitions, texts, request content and samples (#270). Nothing is committed here.</summary>
codeunit 95004 "Proj. Event Contract Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        ForbiddenTok: Label 'XSECRETRES|XSECRETNAME|XSECRETNOTE|XSECRETOUTCOME|XSECRETCOMMENT|XSECRETAPPROVER|XSECRETDESC|987.65|987,65', Locked = true;

    [Test]
    procedure Issue270_AC1_EventsAreInTheEnum()
    begin
        CheckEvent("Bifrost Event Type ori"::"Field Visit Completed ori", Database::"Proj. Field Visit ori", 'projectNo,taskNo', 'Field Visit Completed', 'Vettvangsheimsókn lokið');
        CheckEvent("Bifrost Event Type ori"::"Follow-up Status Changed ori", Database::"Proj. Follow-up Request ori", 'oldStatus,newStatus,projectNo,taskNo,convertedTaskNo', 'Follow-up Request Status Changed', 'Stöðu eftirfylgnibeiðni breytt');
        CheckEvent("Bifrost Event Type ori"::"TS Usage Status Changed ori", Database::"TS Usage Line ori", 'oldStatus,newStatus,projectNo,taskNo', 'Time Sheet Usage Status Changed', 'Stöðu notkunarlínu tímaskýrslu breytt');
    end;

    [Test]
    procedure Issue270_AC5_RequestHoldsNoPersonalData()
    var
        Visit: Record "Proj. Field Visit ori";
        FollowUp: Record "Proj. Follow-up Request ori";
        Usage: Record "TS Usage Line ori";
        ProjectsEvents: Codeunit "Projects Events ori";
        Listener: Codeunit "Proj. Event Listener ori";
    begin
        // [GIVEN] Records where every field that the story names holds a recognisable text.
        InsertVisit(Visit);
        InsertFollowUp(FollowUp, FollowUp.Status::Rejected);
        InsertUsage(Usage, Usage.Status::Rejected);
        BindSubscription(Listener);
        ProjectsEvents.ReportVisitCompleted(Visit, Visit.Status::Stopped);
        ProjectsEvents.ReportFollowUpChange(FollowUp, FollowUp.Status::Open);
        ProjectsEvents.ReportUsageChange(Usage, Usage.Status::Submitted);
        Assert.AreEqual(3, Listener.Total(), 'Three events.');
        CheckContent("Bifrost Event Type ori"::"Field Visit Completed ori", Listener.Snapshot(1), Listener.ValuesOf(1), 'projectNo,taskNo');
        CheckContent("Bifrost Event Type ori"::"Follow-up Status Changed ori", Listener.Snapshot(2), Listener.ValuesOf(2), 'oldStatus,newStatus,projectNo,taskNo,convertedTaskNo');
        CheckContent("Bifrost Event Type ori"::"TS Usage Status Changed ori", Listener.Snapshot(3), Listener.ValuesOf(3), 'oldStatus,newStatus,projectNo,taskNo');
        CheckSampleContent("Bifrost Event Type ori"::"Field Visit Completed ori", 'projectNo,taskNo');
        CheckSampleContent("Bifrost Event Type ori"::"Follow-up Status Changed ori", 'oldStatus,newStatus,projectNo,taskNo,convertedTaskNo');
        CheckSampleContent("Bifrost Event Type ori"::"TS Usage Status Changed ori", 'oldStatus,newStatus,projectNo,taskNo');
        Assert.AreEqual(3, Listener.Total(), 'A sample reports nothing.');
    end;

    [Test]
    procedure Issue270_AC6_VisitSampleIsNewestCompleted()
    var
        Visit: Record "Proj. Field Visit ori";
        Running: Record "Proj. Field Visit ori";
        MainRecord: RecordRef;
        Values: JsonObject;
        Count: Integer;
    begin
        InsertVisit(Visit);
        Running := Visit;
        Running."Entry No." := 0;
        Running.Status := Running.Status::Running;
        Running.Insert(false);
        Count := Visit.Count();
        Assert.IsTrue(Sample("Bifrost Event Type ori"::"Field Visit Completed ori", MainRecord, Values), 'A completed visit exists.');
        AssertSameRecord(Visit.RecordId(), MainRecord);
        Assert.AreEqual(Visit."Project No.", Values.GetText('projectNo'), 'Project.');
        Assert.AreEqual(Visit."Task No.", Values.GetText('taskNo'), 'Task.');
        Assert.AreEqual(Count, Visit.Count(), 'The sample writes nothing.');
        Assert.IsFalse(MainRecord.HasFilter(), 'The record carries no filter.');
    end;

    [Test]
    procedure Issue270_AC6_StatusSamplesHaveTheUsualOldStatus()
    var
        FollowUp: Record "Proj. Follow-up Request ori";
        Usage: Record "TS Usage Line ori";
    begin
        CheckFollowUpSample(FollowUp.Status::Open, '', 'Open');
        CheckFollowUpSample(FollowUp.Status::Converted, 'Open', 'Converted');
        CheckFollowUpSample(FollowUp.Status::Rejected, 'Open', 'Rejected');
        CheckUsageSample(Usage.Status::Open, '', 'Open');
        CheckUsageSample(Usage.Status::Submitted, 'Open', 'Submitted');
        CheckUsageSample(Usage.Status::Approved, 'Submitted', 'Approved');
        CheckUsageSample(Usage.Status::Rejected, 'Submitted', 'Rejected');
        CheckUsageSample(Usage.Status::Transferred, 'Approved', 'Transferred');
        CheckUsageSample(Usage.Status::Posted, 'Transferred', 'Posted');
    end;

    [Test]
    procedure Issue270_AC6_NoRecordGivesNoSample()
    var
        Visit: Record "Proj. Field Visit ori";
        FollowUp: Record "Proj. Follow-up Request ori";
        Usage: Record "TS Usage Line ori";
        RollbackTok: Label 'X270 put the records back', Locked = true;
        VisitSample: Boolean;
        FollowUpSample: Boolean;
        UsageSample: Boolean;
    begin
        // The deletion is rolled back at once by the error below.
        Visit.DeleteAll(false);
        FollowUp.DeleteAll(false);
        Usage.DeleteAll(false);
        VisitSample := HasSample("Bifrost Event Type ori"::"Field Visit Completed ori");
        FollowUpSample := HasSample("Bifrost Event Type ori"::"Follow-up Status Changed ori");
        UsageSample := HasSample("Bifrost Event Type ori"::"TS Usage Status Changed ori");
        asserterror Error(RollbackTok);
        Assert.ExpectedError(RollbackTok);
        Assert.IsFalse(VisitSample, 'No completed visit.');
        Assert.IsFalse(FollowUpSample, 'No request.');
        Assert.IsFalse(UsageSample, 'No usage line.');
    end;

    local procedure CheckEvent(EventType: Enum "Bifrost Event Type ori"; TableNo: Integer; ExpectedNames: Text; EnglishCaption: Text; IcelandicCaption: Text)
    var
        Contract: Interface "Bifrost Event ori";
        Setup: Interface "Bifrost Event Setup ori";
        English: JsonArray;
        Icelandic: JsonArray;
        EnglishEntry: JsonToken;
        IcelandicEntry: JsonToken;
        Names: Text;
        PreviousLanguage: Integer;
        Index: Integer;
    begin
        Contract := EventType;
        Setup := EventType;
        Assert.IsTrue(EventType.Ordinals().Contains(EventType.AsInteger()) and (EventType.AsInteger() <> 0), 'The event is installed.');
        Assert.AreEqual(TableNo, Contract.GetMainTableId(''), 'Main table.');
        Assert.AreEqual(TableNo, Contract.GetMainTableId('X270'), 'Main table for a setup line.');
        Assert.IsFalse(Contract.IsSyncAllowed(''), 'Always reported inside a transaction.');
        Assert.IsFalse(Contract.IsSyncAllowed('X270'), 'Always reported inside a transaction.');
        Assert.IsFalse(Setup.HasSetupPage(''), 'No setup page.');
        PreviousLanguage := GlobalLanguage();
        // The array of the caller keeps what it already holds.
        English.Add('kept');
        GlobalLanguage(1033);
        Assert.AreEqual(EnglishCaption, Format(EventType), 'English name.');
        Contract.GetValueDefinitions('', English);
        GlobalLanguage(1039);
        Assert.AreEqual(IcelandicCaption, Format(EventType), 'Icelandic name.');
        Contract.GetValueDefinitions('', Icelandic);
        GlobalLanguage(PreviousLanguage);
        English.Get(0, EnglishEntry);
        Assert.AreEqual('kept', EnglishEntry.AsValue().AsText(), 'Definitions are appended.');
        for Index := 1 to Icelandic.Count() do begin
            English.Get(Index, EnglishEntry);
            Icelandic.Get(Index - 1, IcelandicEntry);
            Assert.AreEqual('name,type,description', Joined(EnglishEntry.AsObject().Keys()), 'A definition has exactly these keys.');
            Assert.AreEqual('text', EnglishEntry.AsObject().GetText('type'), 'Type.');
            Assert.AreNotEqual('', EnglishEntry.AsObject().GetText('description'), 'English description.');
            Assert.AreNotEqual('', IcelandicEntry.AsObject().GetText('description'), 'Icelandic description.');
            Assert.AreNotEqual(EnglishEntry.AsObject().GetText('description'), IcelandicEntry.AsObject().GetText('description'), 'The description is translated.');
            if Names <> '' then
                Names += ',';
            Names += EnglishEntry.AsObject().GetText('name');
        end;
        Assert.AreEqual(ExpectedNames, Names, 'Names of the values.');
    end;

    local procedure CheckContent(EventType: Enum "Bifrost Event Type ori"; MainRecord: RecordRef; Values: JsonObject; ExpectedNames: Text)
    var
        Contract: Interface "Bifrost Event ori";
        Data: JsonObject;
        Extended: JsonObject;
    begin
        Contract := EventType;
        Assert.AreEqual(ExpectedNames, Joined(Values.Keys()), 'The listener gets exactly these values.');
        AssertNoSecret(Values);
        // A value that is not defined does not reach the request, and the keys of the caller stay.
        Extended := Values.Clone().AsObject();
        Extended.Add('resourceNo', 'XSECRETRES');
        Data.Add('event', 'kept');
        Contract.BuildRequest('', MainRecord, Extended, Data);
        Assert.AreEqual('event,' + ExpectedNames, Joined(Data.Keys()), 'The request holds exactly these values.');
        Assert.AreEqual('kept', Data.GetText('event'), 'The key of the caller is kept.');
        AssertNoSecret(Data);
    end;

    local procedure CheckSampleContent(EventType: Enum "Bifrost Event Type ori"; ExpectedNames: Text)
    var
        MainRecord: RecordRef;
        Values: JsonObject;
    begin
        Assert.IsTrue(Sample(EventType, MainRecord, Values), 'A sample exists.');
        CheckContent(EventType, MainRecord, Values, ExpectedNames);
    end;

    local procedure CheckFollowUpSample(Status: Enum "Proj. Follow-up Status ori"; OldStatus: Text; NewStatus: Text)
    var
        FollowUp: Record "Proj. Follow-up Request ori";
        MainRecord: RecordRef;
        Values: JsonObject;
        Count: Integer;
    begin
        InsertFollowUp(FollowUp, Status);
        Count := FollowUp.Count();
        Assert.IsTrue(Sample("Bifrost Event Type ori"::"Follow-up Status Changed ori", MainRecord, Values), 'A request exists.');
        AssertSameRecord(FollowUp.RecordId(), MainRecord);
        Assert.AreEqual(OldStatus, Values.GetText('oldStatus'), 'Old status before ' + NewStatus);
        Assert.AreEqual(NewStatus, Values.GetText('newStatus'), 'New status.');
        Assert.AreEqual(Count, FollowUp.Count(), 'The sample writes nothing.');
    end;

    local procedure CheckUsageSample(Status: Enum "TS Usage Status ori"; OldStatus: Text; NewStatus: Text)
    var
        Usage: Record "TS Usage Line ori";
        MainRecord: RecordRef;
        Values: JsonObject;
        Count: Integer;
    begin
        InsertUsage(Usage, Status);
        Count := Usage.Count();
        Assert.IsTrue(Sample("Bifrost Event Type ori"::"TS Usage Status Changed ori", MainRecord, Values), 'A usage line exists.');
        AssertSameRecord(Usage.RecordId(), MainRecord);
        Assert.AreEqual(OldStatus, Values.GetText('oldStatus'), 'Old status before ' + NewStatus);
        Assert.AreEqual(NewStatus, Values.GetText('newStatus'), 'New status.');
        Assert.AreEqual(Count, Usage.Count(), 'The sample writes nothing.');
    end;

    local procedure Sample(EventType: Enum "Bifrost Event Type ori"; var MainRecord: RecordRef; var Values: JsonObject): Boolean
    var
        Contract: Interface "Bifrost Event ori";
    begin
        Contract := EventType;
        exit(Contract.GetSample('', MainRecord, Values));
    end;

    local procedure HasSample(EventType: Enum "Bifrost Event Type ori"): Boolean
    var
        MainRecord: RecordRef;
        Values: JsonObject;
    begin
        exit(Sample(EventType, MainRecord, Values));
    end;

    local procedure AssertSameRecord(Expected: RecordId; MainRecord: RecordRef)
    begin
        Assert.AreEqual(Format(Expected), Format(MainRecord.RecordId()), 'The newest record that fits.');
    end;

    local procedure AssertNoSecret(Json: JsonObject)
    var
        Content: Text;
        Secret: Text;
    begin
        Json.WriteTo(Content);
        foreach Secret in ForbiddenTok.Split('|') do
            Assert.IsFalse(Content.Contains(Secret), Secret + ' must not be in ' + Content);
    end;

    local procedure Joined(Names: List of [Text]) Result: Text
    var
        Name: Text;
    begin
        foreach Name in Names do begin
            if Result <> '' then
                Result += ',';
            Result += Name;
        end;
    end;

    local procedure InsertVisit(var Visit: Record "Proj. Field Visit ori")
    begin
        Clear(Visit);
        Visit."Resource No." := 'XSECRETRES';
        Visit."Project No." := 'X270P';
        Visit."Task No." := 'X270T';
        Visit."Hours Written" := 987.65;
        Visit.Note := 'XSECRETNOTE';
        Visit.Outcome := 'XSECRETOUTCOME';
        Visit."Signer Name" := 'XSECRETNAME';
        Visit.Status := Visit.Status::Completed;
        Visit.Insert(false);
    end;

    local procedure InsertFollowUp(var FollowUp: Record "Proj. Follow-up Request ori"; Status: Enum "Proj. Follow-up Status ori")
    begin
        Clear(FollowUp);
        FollowUp."Resource No." := 'XSECRETRES';
        FollowUp."Project No." := 'X270P';
        FollowUp."Task No." := 'X270T';
        FollowUp.Description := 'XSECRETDESC';
        FollowUp."Estimated Hours" := 987.65;
        FollowUp."Rejection Reason" := 'XSECRETCOMMENT';
        FollowUp.Status := Status;
        FollowUp.Insert(false);
    end;

    local procedure InsertUsage(var Usage: Record "TS Usage Line ori"; Status: Enum "TS Usage Status ori")
    begin
        Clear(Usage);
        Usage."Time Sheet No." := 'X270NOSHEET';
        Usage."Time Sheet Line No." := 10000;
        Usage."Resource No." := 'XSECRETRES';
        Usage."No." := 'XSECRETRES';
        Usage.Quantity := 987.65;
        Usage.Description := 'XSECRETDESC';
        Usage."Approved By" := 'XSECRETAPPROVER';
        Usage."Reject Comment" := 'XSECRETCOMMENT';
        Usage.Status := Status;
        Usage.Insert(false);
    end;
}
