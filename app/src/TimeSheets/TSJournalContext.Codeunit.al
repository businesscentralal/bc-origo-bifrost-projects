namespace Origo.Bifrost.Projects;

using Microsoft.Projects.Project.Journal;
using Origo.Bifrost;

/// <summary>Session-scoped request and rollback-safe results for time-sheet suggestions.</summary>
codeunit 70013478 "TS Journal Context ori"
{
    Access = Internal;
    SingleInstance = true;

    var
        Request: JsonObject;
        Response: JsonObject;
        Entries: JsonArray;
        Source: JsonObject;
        Preview: Boolean;
        PostMode: Boolean;
        ExistingLastLineNo: Integer;
        CountMismatch: Boolean;
        RequestedCount: Integer;
        ActualCount: Integer;

    /// <summary>Starts an isolated operation, clearing every prior request and result.</summary>
    procedure Initialize(NewRequest: JsonObject; NewPreview: Boolean)
    begin
        ClearAll();
        Request := NewRequest;
        Preview := NewPreview;
    end;

    /// <summary>Keeps both counts of a wrong expectedCount, so the caller can be answered without reading the error text (#299).</summary>
    procedure SetCountMismatch(NewRequestedCount: Integer; NewActualCount: Integer)
    begin
        CountMismatch := true;
        RequestedCount := NewRequestedCount;
        ActualCount := NewActualCount;
    end;

    /// <summary>Returns the counts when the operation stopped on a wrong expectedCount.</summary>
    procedure GetCountMismatch(var Requested: Integer; var Actual: Integer): Boolean
    begin
        Requested := RequestedCount;
        Actual := ActualCount;
        exit(CountMismatch);
    end;

    /// <summary>Returns the validated request.</summary>
    procedure GetRequest(): JsonObject
    begin
        exit(Request);
    end;

    /// <summary>Marks the one-call Post: only the new selected lines are posted, one line at a time (#173).</summary>
    procedure SetPostMode()
    begin
        PostMode := true;
    end;

    /// <summary>Identifies the one-call Post.</summary>
    procedure IsPostMode(): Boolean
    begin
        exit(PostMode);
    end;

    /// <summary>Identifies the rollback-only operation.</summary>
    procedure IsPreview(): Boolean
    begin
        exit(Preview);
    end;

    /// <summary>Stores the suggested lines before posting rolls them back.</summary>
    procedure SetResponse(NewResponse: JsonObject)
    begin
        Response := NewResponse;
    end;

    /// <summary>Returns the suggestion results preserved across rollback.</summary>
    procedure GetResponse(): JsonObject
    begin
        exit(Response);
    end;

    /// <summary>Records an observed posting insert inside the preview transaction.</summary>
    procedure AddEntry(Entry: JsonObject)
    begin
        Entries.Add(Entry);
    end;

    /// <summary>Returns actual inserts captured during preview, never predicted entries.</summary>
    procedure GetEntries(): JsonArray
    begin
        exit(Entries);
    end;

    /// <summary>Records the boundary between existing batch lines and new source suggestions.</summary>
    procedure SetExistingLastLineNo(LineNo: Integer)
    begin
        ExistingLastLineNo := LineNo;
    end;

    /// <summary>Refreshes an observed planning insert after standard posting updates its final amounts.</summary>
    procedure RefreshPlanningEntry(Entry: JsonObject)
    var
        Token: JsonToken;
        Existing: JsonObject;
        Index: Integer;
    begin
        for Index := 0 to Entries.Count() - 1 do begin
            Entries.Get(Index, Token);
            Existing := Token.AsObject();
            if Existing.GetText('table') = 'Job Planning Line' then
                if (Existing.GetText('projectNo') = Entry.GetText('projectNo')) and
                   (Existing.GetText('taskNo') = Entry.GetText('taskNo')) and
                   (Existing.GetInteger('lineNo') = Entry.GetInteger('lineNo')) then begin
                    Entries.Set(Index, Entry);
                    exit;
                end;
        end;
    end;

    /// <summary>Tracks the journal line or source day currently being processed.</summary>
    procedure SetSource(Line: Record "Job Journal Line")
    begin
        Clear(Source);
        Source.Add('journalTemplate', Line."Journal Template Name");
        Source.Add('journalBatch', Line."Journal Batch Name");
        if Line."Line No." <> 0 then
            Source.Add('journalLineNo', Line."Line No.");
        if (Line."Time Sheet No." <> '') and ((Line."Line No." = 0) or (Line."Line No." > ExistingLastLineNo)) then begin
            Source.Add('timeSheetNo', Line."Time Sheet No.");
            Source.Add('timeSheetLineNo', Line."Time Sheet Line No.");
            Source.Add('date', Format(Line."Time Sheet Date", 0, 9));
        end;
    end;

    /// <summary>Returns the latest identifiable source for a blocking error.</summary>
    procedure GetSource(): JsonObject
    begin
        exit(Source);
    end;

    /// <summary>Releases session state after either success or failure.</summary>
    procedure Reset()
    begin
        ClearAll();
    end;
}
