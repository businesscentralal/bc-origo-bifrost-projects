namespace Origo.Bifrost.Projects.Test;

/// <summary>
/// Opens and closes the Foundation setup mode window for the setup mode tests (#326). Foundation has no public way to start
/// setup mode, so the rows are written with RecordRef. This helper is part of the test app only.
/// </summary>
codeunit 97135 "Proj. Setup Mode Fixture ori"
{
    Access = Internal;

    var
        AccessKeys: Dictionary of [Integer, Integer];
        SavedStartedAt: DateTime;
        SavedStartedBy: Guid;
        SavedUntil: DateTime;
        SavedActive: Boolean;
        IsSaved: Boolean;
        SourceTok: Label 'XSETUP326', Locked = true;

    /// <summary>The session source that the tests send.</summary>
    procedure Source(): Text[250]
    begin
        exit(SourceTok);
    end;

    /// <summary>Setup mode is on and the source was approved in the window.</summary>
    procedure Activate()
    var
        StartedAt: DateTime;
    begin
        StartedAt := CurrentDateTime() - 60000;
        ApproveSource(true, OpenWindow(StartedAt, CurrentDateTime() + 1800000));
    end;

    /// <summary>The source was approved in a window that has ended.</summary>
    procedure Expire()
    var
        StartedAt: DateTime;
    begin
        StartedAt := CurrentDateTime() - 7200000;
        ApproveSource(true, OpenWindow(StartedAt, CurrentDateTime() - 60000));
    end;

    /// <summary>Setup mode is on, but the source was approved before the window.</summary>
    procedure ActivateForOthers()
    var
        StartedAt: DateTime;
    begin
        StartedAt := CurrentDateTime() - 60000;
        OpenWindow(StartedAt, CurrentDateTime() + 1800000);
        ApproveSource(false, 0DT);
    end;

    /// <summary>Setup mode is off and the source is approved.</summary>
    procedure Deactivate()
    begin
        Save();
        WriteWindow(false, 0DT, 0DT, SavedStartedBy);
        ApproveSource(false, 0DT);
    end;

    /// <summary>Closes a field for the current user with a Field Access row.</summary>
    /// <param name="RestrictionType">0 = Both, 2 = Write.</param>
    procedure RestrictField(TableNo: Integer; FieldNo: Integer; RestrictionType: Integer)
    var
        AccessRef: RecordRef;
    begin
        RemoveFieldAccess(TableNo, FieldNo);
        AccessRef.Open(FieldAccessTableNo());
        AccessRef.Init();
        AccessRef.Field(1).Value := UserSecurityId();
        AccessRef.Field(2).Value := TableNo;
        AccessRef.Field(3).Value := FieldNo;
        AccessRef.Field(10).Value := RestrictionType;
        AccessRef.Insert(false);
        AccessRef.Close();
        AccessKeys.Set(TableNo, FieldNo);
        Commit();
    end;

    /// <summary>Puts the window back and removes the approved source and the Field Access rows of the tests.</summary>
    procedure Restore()
    var
        SourceRef: RecordRef;
        TableNo: Integer;
    begin
        foreach TableNo in AccessKeys.Keys() do
            RemoveFieldAccess(TableNo, AccessKeys.Get(TableNo));
        Clear(AccessKeys);
        if IsSaved then
            WriteWindow(SavedActive, SavedStartedAt, SavedUntil, SavedStartedBy);
        IsSaved := false;
        SourceRef.Open(ApprovedSourceTableNo());
        if FindSource(SourceRef) then
            SourceRef.Delete(false);
        SourceRef.Close();
        Commit();
    end;

    local procedure Save()
    var
        SetupRef: RecordRef;
    begin
        if IsSaved then
            exit;
        SetupRef.Open(SetupTableNo());
        SetupRef.FindFirst();
        SavedActive := SetupRef.Field(39).Value();
        SavedStartedAt := SetupRef.Field(40).Value();
        SavedUntil := SetupRef.Field(41).Value();
        SavedStartedBy := SetupRef.Field(42).Value();
        SetupRef.Close();
        IsSaved := true;
    end;

    local procedure OpenWindow(StartedAt: DateTime; EndsAt: DateTime): DateTime
    begin
        Save();
        exit(WriteWindow(true, StartedAt, EndsAt, UserSecurityId()));
    end;

    /// <summary>Returns the end time as it is stored. The approval must carry exactly that value.</summary>
    local procedure WriteWindow(Active: Boolean; StartedAt: DateTime; EndsAt: DateTime; StartedBy: Guid) StoredEnd: DateTime
    var
        SetupRef: RecordRef;
    begin
        SetupRef.Open(SetupTableNo());
        SetupRef.FindFirst();
        SetupRef.Field(39).Value := Active;
        SetupRef.Field(40).Value := StartedAt;
        SetupRef.Field(41).Value := EndsAt;
        SetupRef.Field(42).Value := StartedBy;
        SetupRef.Modify(false);
        SetupRef.FindFirst();
        StoredEnd := SetupRef.Field(41).Value();
        SetupRef.Close();
    end;

    local procedure ApproveSource(InWindow: Boolean; EndsAt: DateTime)
    var
        SourceRef: RecordRef;
    begin
        SourceRef.Open(ApprovedSourceTableNo());
        if FindSource(SourceRef) then
            SourceRef.Delete(false);
        SourceRef.Init();
        SourceRef.Field(1).Value := UserSecurityId();
        SourceRef.Field(2).Value := Source();
        SourceRef.Field(3).Value := CurrentDateTime();
        SourceRef.Field(4).Value := UserSecurityId();
        SourceRef.Field(8).Value := InWindow;
        SourceRef.Field(9).Value := EndsAt;
        SourceRef.Insert(false);
        SourceRef.Close();
        Commit();
    end;

    local procedure FindSource(var SourceRef: RecordRef): Boolean
    begin
        SourceRef.Field(1).SetRange(UserSecurityId());
        SourceRef.Field(2).SetRange(Source());
        exit(SourceRef.FindFirst());
    end;

    local procedure RemoveFieldAccess(TableNo: Integer; FieldNo: Integer)
    var
        AccessRef: RecordRef;
    begin
        AccessRef.Open(FieldAccessTableNo());
        AccessRef.Field(1).SetRange(UserSecurityId());
        AccessRef.Field(2).SetRange(TableNo);
        AccessRef.Field(3).SetRange(FieldNo);
        if AccessRef.FindFirst() then
            AccessRef.Delete(false);
        AccessRef.Close();
    end;

    // The three Foundation tables are internal, so their numbers stand here instead of Database:: references.
    local procedure SetupTableNo(): Integer
    begin
        exit(10077901);
    end;

    local procedure ApprovedSourceTableNo(): Integer
    begin
        exit(10078327);
    end;

    local procedure FieldAccessTableNo(): Integer
    begin
        exit(10077889);
    end;
}
