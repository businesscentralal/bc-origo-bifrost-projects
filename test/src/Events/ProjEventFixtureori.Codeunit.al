namespace Origo.Bifrost.Projects.Test;

using Microsoft.Foundation.Period;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Location;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Resources.Journal;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Projects.TimeSheet;
using Microsoft.Utilities;
using Origo.Bifrost;
using Origo.Bifrost.Projects;
using System.TestLibraries.Utilities;

/// <summary>Makes the projects, time sheets, usage lines and visits that the event tests need (#270).</summary>
codeunit 95001 "Proj. Event Fixture ori"
{
    Access = Internal;

    var
        Library: Codeunit "Projects Test Library ori";
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryJob: Codeunit "Library - Job";

    /// <summary>A sheet that the caller owns and approves. Line 10000 is for a new project task, line 20000 is not for a project.</summary>
    procedure NewSheet(var ProjectNo: Code[20]; var TaskNo: Code[20]): Code[20]
    var
        Header: Record "Time Sheet Header";
        Job: Record Job;
        JobTask: Record "Job Task";
        Resource: Record Resource;
    begin
        Library.EnableAllDomains();
        CreateCallerResource(Resource);
        LibraryJob.CreateJob(Job);
        LibraryJob.CreateJobTask(Job, JobTask);
        ProjectNo := Job."No.";
        TaskNo := JobTask."Job Task No.";
        Header."No." := CopyStr('X270' + Unique(), 1, MaxStrLen(Header."No."));
        Header."Resource No." := Resource."No.";
        Header."Starting Date" := Today();
        Header."Ending Date" := Today() + 6;
        Header."Owner User ID" := CopyStr(UserId(), 1, MaxStrLen(Header."Owner User ID"));
        Header."Approver User ID" := Header."Owner User ID";
        Header.Insert(false);
        InsertLine(Header, 10000, ProjectNo, TaskNo);
        InsertLine(Header, 20000, '', '');
        exit(Header."No.");
    end;

    /// <summary>Writes a usage line directly, so no event belongs to its creation.</summary>
    procedure NewUsage(SheetNo: Code[20]; LineNo: Integer; UsageType: Enum "TS Usage Type ori"; No: Code[20]; Status: Enum "TS Usage Status ori") Usage: Record "TS Usage Line ori"
    var
        Header: Record "Time Sheet Header";
    begin
        Header.Get(SheetNo);
        Usage."Time Sheet No." := SheetNo;
        Usage."Time Sheet Line No." := LineNo;
        Usage."Resource No." := Header."Resource No.";
        Usage.Type := UsageType;
        Usage."No." := No;
        Usage.Date := Today();
        Usage.Quantity := 2;
        Usage.Status := Status;
        Usage.Insert(false);
    end;

    /// <summary>An item without stock.</summary>
    procedure NewItem(): Code[20]
    var
        Item: Record Item;
    begin
        LibraryInventory.CreateItem(Item);
        exit(Item."No.");
    end;

    /// <summary>A resource without a time sheet owner.</summary>
    procedure NewResource(): Code[20]
    var
        Resource: Record Resource;
        LibraryResource: Codeunit "Library - Resource";
    begin
        LibraryResource.CreateResourceNew(Resource);
        exit(Resource."No.");
    end;

    /// <summary>Posts ten pieces of the item.</summary>
    procedure PostStock(ItemNo: Code[20])
    var
        JournalTemplate: Record "Item Journal Template";
        JournalBatch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
    begin
        LibraryInventory.CreateItemJournalTemplate(JournalTemplate);
        LibraryInventory.CreateItemJournalBatch(JournalBatch, JournalTemplate.Name);
        LibraryInventory.CreateItemJournalLine(Line, JournalTemplate.Name, JournalBatch.Name, Line."Entry Type"::"Positive Adjmt.", ItemNo, 10);
        LibraryInventory.PostItemJournalLine(JournalTemplate.Name, JournalBatch.Name);
    end;

    /// <summary>A request for the given usage entries.</summary>
    procedure EntryRequest(SheetNo: Code[20]; EntryNos: List of [Integer]) Request: JsonObject
    var
        Entries: JsonArray;
        EntryNo: Integer;
    begin
        foreach EntryNo in EntryNos do
            Entries.Add(EntryNo);
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('entryNos', Entries);
    end;

    /// <summary>A register request for one resource on the given sheet line.</summary>
    procedure RegisterRequest(SheetNo: Code[20]; LineNo: Integer; ResourceNo: Code[20]) Request: JsonObject
    begin
        Request.Add('timeSheetNo', SheetNo);
        Request.Add('lineNo', LineNo);
        Request.Add('type', 'Resource');
        Request.Add('no', ResourceNo);
        Request.Add('date', Format(Today(), 0, 9));
        Request.Add('quantity', 2);
    end;

    /// <summary>A transfer request with a new journal batch for each of the three journals.</summary>
    procedure TransferRequest(SheetNo: Code[20]) Request: JsonObject
    begin
        Request.Add('timeSheetNo', SheetNo);
        AddJournals(Request);
    end;

    /// <summary>Adds a new journal batch for each of the three journals.</summary>
    procedure AddJournals(var Request: JsonObject)
    var
        ItemTemplate: Record "Item Journal Template";
        ItemBatch: Record "Item Journal Batch";
        ResTemplate: Record "Res. Journal Template";
        ResBatch: Record "Res. Journal Batch";
        JobTemplate: Record "Job Journal Template";
        JobBatch: Record "Job Journal Batch";
    begin
        LibraryInventory.CreateItemJournalTemplate(ItemTemplate);
        LibraryInventory.CreateItemJournalBatch(ItemBatch, ItemTemplate.Name);
        ResTemplate.Name := CopyStr('TE' + Unique(), 1, MaxStrLen(ResTemplate.Name));
        ResTemplate.Insert(false);
        ResBatch."Journal Template Name" := ResTemplate.Name;
        ResBatch.Name := 'B1';
        ResBatch.Insert(false);
        LibraryJob.CreateJobJournalTemplate(JobTemplate);
        LibraryJob.CreateJobJournalBatch(JobTemplate.Name, JobBatch);
        Request.Add('itemTemplate', ItemTemplate.Name);
        Request.Add('itemBatch', ItemBatch.Name);
        Request.Add('resourceTemplate', ResTemplate.Name);
        Request.Add('resourceBatch', ResBatch.Name);
        Request.Add('jobTemplate', JobTemplate.Name);
        Request.Add('jobBatch', JobBatch.Name);
    end;

    /// <summary>Sends the request through the public dispatcher and requires success.</summary>
    procedure Send(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    begin
        Response := Library.SendPublic(MessageType, Request);
        Assert.AreEqual('Success', Response.GetText('status'), Format(MessageType) + ': ' + Dump(Response));
    end;

    /// <summary>Sends the request through the public dispatcher and requires a refusal or an error.</summary>
    procedure SendRefused(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    begin
        Response := Library.SendPublic(MessageType, Request);
        Assert.AreEqual('Error', Response.GetText('status'), Format(MessageType) + ': ' + Dump(Response));
    end;

    /// <summary>Sets up travel, mileage and unplanned tasks for visits of the caller. The caller owns one resource and one sheet.</summary>
    procedure PrepareVisits(var ProjectNo: Code[20]; var TaskNo: Code[20]): Code[20]
    var
        Setup: Record "Projects Setup ori";
        SheetNo: Code[20];
    begin
        SheetNo := NewSheet(ProjectNo, TaskNo);
        Setup.Get();
        Setup."Mileage Resource No." := NewResource();
        Setup."Rounding Minutes" := 1;
        Setup."Client Time Tolerance Hours" := 24;
        Setup."Allow Unplanned Tasks" := true;
        Setup.Modify(true);
        exit(SheetNo);
    end;

    /// <summary>Gives the owner of the sheet a van location.</summary>
    procedure PrepareVan(SheetNo: Code[20])
    var
        Header: Record "Time Sheet Header";
        Location: Record Location;
        TechnicianSetup: Record "Proj. Technician Setup ori";
        LibraryWarehouse: Codeunit "Library - Warehouse";
    begin
        Header.Get(SheetNo);
        LibraryWarehouse.CreateLocationWithInventoryPostingSetup(Location);
        TechnicianSetup."Resource No." := Header."Resource No.";
        TechnicianSetup."Van Location Code" := Location.Code;
        TechnicianSetup.Insert(false);
    end;

    /// <summary>A visit start request.</summary>
    procedure StartRequest(ProjectNo: Code[20]; TaskNo: Code[20]; At: Time) Request: JsonObject
    begin
        Request.Add('projectNo', ProjectNo);
        Request.Add('taskNo', TaskNo);
        Request.Add('kind', 'work');
        Request.Add('at', Clock(At));
    end;

    /// <summary>Today at the given time in ISO 8601.</summary>
    procedure Clock(At: Time): Text
    begin
        exit(Format(CreateDateTime(Today(), At), 0, 9));
    end;

    /// <summary>Letters and digits that no other test uses.</summary>
    procedure Unique(): Text
    begin
        exit(DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'));
    end;

    /// <summary>The start of a JSON text for a failure message.</summary>
    procedure Dump(Json: JsonObject) Result: Text
    begin
        Json.WriteTo(Result);
        Result := CopyStr(Result, 1, 400);
    end;

    local procedure InsertLine(Header: Record "Time Sheet Header"; LineNo: Integer; ProjectNo: Code[20]; TaskNo: Code[20])
    var
        Line: Record "Time Sheet Line";
    begin
        Line."Time Sheet No." := Header."No.";
        Line."Line No." := LineNo;
        Line."Time Sheet Starting Date" := Header."Starting Date";
        if ProjectNo = '' then
            Line.Type := Line.Type::Resource
        else
            Line.Type := Line.Type::Job;
        Line."Job No." := ProjectNo;
        Line."Job Task No." := TaskNo;
        Line.Insert(false);
    end;

    local procedure CreateCallerResource(var Resource: Record Resource)
    var
        AccountingPeriod: Record "Accounting Period";
        LibraryResource: Codeunit "Library - Resource";
    begin
        // CRONUS keeps some periods closed; hour lines refuse them.
        AccountingPeriod.SetFilter("Starting Date", '..%1', Today());
        if AccountingPeriod.FindLast() then
            if AccountingPeriod.Closed then begin
                AccountingPeriod.Closed := false;
                AccountingPeriod.Modify(false);
            end;
        // The caller may own one resource only.
        Resource.SetRange("Time Sheet Owner User ID", CopyStr(UserId(), 1, MaxStrLen(Resource."Time Sheet Owner User ID")));
        Resource.ModifyAll("Time Sheet Owner User ID", 'X270OTHER', false);
        Resource.Reset();
        LibraryResource.CreateResourceNew(Resource);
        Resource."Use Time Sheet" := true;
        Resource."Time Sheet Owner User ID" := CopyStr(UserId(), 1, MaxStrLen(Resource."Time Sheet Owner User ID"));
        Resource."Time Sheet Approver User ID" := Resource."Time Sheet Owner User ID";
        Resource.Modify(false);
    end;
}
