namespace Origo.Bifrost.Projects.Test;

using Microsoft.Foundation.AuditCodes;
using Origo.Bifrost;
using Origo.Bifrost.Projects;

/// <summary>Manually bound listener that keeps a copy of every reported event, its record and its values (#270).</summary>
codeunit 95000 "Proj. Event Listener ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        Snapshots: array[60] of RecordRef;
        ReportedValues: array[60] of JsonObject;
        ReportedTypes: array[60] of Integer;
        WrittenBefore: array[60] of Boolean;
        LinesBefore: array[60] of Integer;
        InTransaction: array[60] of Boolean;
        EventCount: Integer;
        PostedWrites: Integer;
        ReasonCodeToWrite: Code[10];
        FailText: Text;

    /// <summary>The listener writes this reason code at every event, in the transaction of the caller.</summary>
    procedure WriteReasonCode(NewCode: Code[10])
    begin
        ReasonCodeToWrite := NewCode;
    end;

    /// <summary>The listener raises this error at every event and does not contain it.</summary>
    procedure FailWith(NewFailText: Text)
    begin
        FailText := NewFailText;
    end;

    /// <summary>Number of all events received.</summary>
    procedure Total(): Integer
    begin
        exit(EventCount);
    end;

    /// <summary>Number of times a usage line was written with the status Posted, rolled back or not.</summary>
    procedure PostedStatusWrites(): Integer
    begin
        exit(PostedWrites);
    end;

    /// <summary>Positions of the events of one record, oldest first.</summary>
    procedure Positions(EventType: Enum "Bifrost Event Type ori"; EntryNo: Integer) Found: List of [Integer]
    var
        Index: Integer;
        SnapshotEntryNo: Integer;
    begin
        for Index := 1 to EventCount do
            if ReportedTypes[Index] = EventType.AsInteger() then begin
                SnapshotEntryNo := Snapshots[Index].Field(1).Value();
                if SnapshotEntryNo = EntryNo then
                    Found.Add(Index);
            end;
    end;

    /// <summary>The status changes of one record as old>new, separated by a comma.</summary>
    procedure Trace(EventType: Enum "Bifrost Event Type ori"; EntryNo: Integer) Result: Text
    var
        Index: Integer;
    begin
        foreach Index in Positions(EventType, EntryNo) do begin
            if Result <> '' then
                Result += ',';
            Result += ReportedValues[Index].GetText('oldStatus') + '>' + ReportedValues[Index].GetText('newStatus');
        end;
    end;

    /// <summary>The values of one event.</summary>
    procedure ValuesOf(Index: Integer): JsonObject
    begin
        exit(ReportedValues[Index]);
    end;

    /// <summary>The record of one event as it was when the event was reported.</summary>
    procedure Snapshot(Index: Integer): RecordRef
    begin
        exit(Snapshots[Index]);
    end;

    /// <summary>True when the filter fits the record as it was when the event was reported.</summary>
    procedure Matches(Index: Integer; View: Text) Result: Boolean
    begin
        Snapshots[Index].SetView(View);
        Result := not Snapshots[Index].IsEmpty();
        Snapshots[Index].Reset();
        Snapshots[Index].FindFirst();
    end;

    /// <summary>True when the database already held the reported status when the listener ran, inside the transaction of the change.</summary>
    procedure WasWritten(Index: Integer): Boolean
    begin
        exit(WrittenBefore[Index] and InTransaction[Index]);
    end;

    /// <summary>Lines and photos the follow-up request had when the event was reported.</summary>
    procedure FollowUpLines(Index: Integer): Integer
    begin
        exit(LinesBefore[Index]);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Bifrost Events ori", OnBifrostEvent, '', false, false)]
    local procedure Observe(EventType: Enum "Bifrost Event Type ori"; MainRecord: RecordRef; Values: JsonObject; var Handled: Boolean)
    var
        ReasonCode: Record "Reason Code";
        FollowUpLine: Record "Proj. Follow-up Req. Line ori";
        EntryNo: Integer;
    begin
        EventCount += 1;
        ReportedTypes[EventCount] := EventType.AsInteger();
        ReportedValues[EventCount] := Values.Clone().AsObject();
        InTransaction[EventCount] := Database.IsInWriteTransaction();
        CopyRecord(MainRecord, Snapshots[EventCount]);
        WrittenBefore[EventCount] := IsWritten(MainRecord);
        if MainRecord.Number() = Database::"Proj. Follow-up Request ori" then begin
            EntryNo := MainRecord.Field(1).Value();
            FollowUpLine.SetRange("Request No.", EntryNo);
            LinesBefore[EventCount] := FollowUpLine.Count();
        end;
        if ReasonCodeToWrite <> '' then
            if not ReasonCode.Get(ReasonCodeToWrite) then begin
                ReasonCode.Code := ReasonCodeToWrite;
                ReasonCode.Insert(false);
            end;
        if FailText <> '' then
            Error(FailText);
    end;

    [EventSubscriber(ObjectType::Table, Database::"TS Usage Line ori", OnAfterModifyEvent, '', false, false)]
    local procedure CountPostedWrites(var Rec: Record "TS Usage Line ori"; var xRec: Record "TS Usage Line ori"; RunTrigger: Boolean)
    begin
        if Rec.Status = Rec.Status::Posted then
            PostedWrites += 1;
    end;

    local procedure CopyRecord(Source: RecordRef; var Target: RecordRef)
    var
        SourceField: FieldRef;
        Index: Integer;
    begin
        Target.Open(Source.Number(), true);
        for Index := 1 to Source.FieldCount() do begin
            SourceField := Source.FieldIndex(Index);
            if (SourceField.Class() = FieldClass::Normal) and not (SourceField.Type() in [FieldType::Blob, FieldType::Media, FieldType::MediaSet]) then
                Target.Field(SourceField.Number()).Value(SourceField.Value());
        end;
        Target.Insert(false);
    end;

    local procedure IsWritten(MainRecord: RecordRef): Boolean
    var
        Stored: RecordRef;
        StatusNo: Integer;
    begin
        if MainRecord.IsTemporary() then
            exit(false);
        Stored.Open(MainRecord.Number());
        if not Stored.ReadPermission() then
            exit(false);
        if not Stored.Get(MainRecord.RecordId()) then
            exit(false);
        case MainRecord.Number() of
            Database::"Proj. Field Visit ori":
                StatusNo := 12;
            Database::"Proj. Follow-up Request ori":
                StatusNo := 9;
            else
                StatusNo := 11;
        end;
        exit(Format(Stored.Field(StatusNo).Value(), 0, 9) = Format(MainRecord.Field(StatusNo).Value(), 0, 9));
    end;
}
