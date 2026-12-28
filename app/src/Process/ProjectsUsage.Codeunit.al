namespace Origo.Bifrost.Projects;
using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Project.Ledger;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Posting;
/// <summary>Reads usage links and applies owned project usage through native BC link/transfer codeunits.</summary>
codeunit 70013529 "Projects Usage ori"
{
    Access = Internal;
    /// <summary>Processes one exact project/task ledger usage link or reads its native state.</summary>
    procedure Execute(var Argument: Record "Message Argument ori")
    var
        Project: Record Job;
        Task: Record "Job Task";
        Ledger: Record "Job Ledger Entry";
        Planning: Record "Job Planning Line";
        Link: Record "Job Usage Link";
        Journal: Record "Job Journal Line";
        Apply: Codeunit "Job Link Usage";
        Transfer: Codeunit "Job Post-Line";
        Input: Codeunit "Projects Input ori";
        Request: JsonObject;
        Response: JsonObject;
        Links: JsonArray;
        Lines: JsonArray;
        Item: JsonObject;
        Token: JsonToken;
        ProjectNo: Code[20];
        TaskNo: Code[20];
        CreatePlanning: Boolean;
        InvalidErr: Label 'The usage entry and planning line must belong to the requested project/task and match type, number, unit, location, variant and work type.', Comment = 'is-IS=Notkunarfærsla og áætlunarlína verða að tilheyra umbeðnu verkefni og verkhluta og passa í gerð, númeri, einingu, staðsetningu, afbrigði og verkgerð.';
        AlreadyLinkedErr: Label 'This usage entry is already linked. Read its existing links instead of applying it again.', Comment = 'is-IS=Þessi notkunarfærsla er þegar tengd. Lestu tengingarnar í stað þess að tengja hana aftur.';
        MissingTaskErr: Label 'The task does not exist in the project.', Comment = 'is-IS=Verkhlutinn er ekki til í verkefninu.';
        MissingTaskNextLbl: Label 'Send the number of a task of that project in taskNo.', Comment = 'is-IS=Sendu í taskNo númer verkhluta í verkefninu.';
        MissingEntryErr: Label 'The usage entry does not exist.', Comment = 'is-IS=Notkunarfærslan er ekki til.';
        MissingEntryNextLbl: Label 'Send the number of a usage entry of the project in entryNo.', Comment = 'is-IS=Sendu í entryNo númer notkunarfærslu verkefnisins.';
        MissingPlanningErr: Label 'The planning line does not exist in the task.', Comment = 'is-IS=Áætlunarlínan er ekki til í verkhlutanum.';
        MissingPlanningNextLbl: Label 'Send the number of a planning line of that task in lineNo.', Comment = 'is-IS=Sendu í lineNo númer áætlunarlínu í verkhlutanum.';
        MissingLineErr: Label 'lineNo is required unless createPlanningLine is true.', Comment = 'is-IS=lineNo er skylda nema createPlanningLine sé true.';
        MissingLineNextLbl: Label 'Send a positive lineNo or set createPlanningLine to true.', Comment = 'is-IS=Sendu jákvætt lineNo eða stilltu createPlanningLine á true.';
    begin
        Request := Argument.GetRequestJson();
        ProjectNo := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        TaskNo := CopyStr(Request.GetText('taskNo'), 1, MaxStrLen(TaskNo));
        if not Project.Get(ProjectNo) then begin
            Input.RespondWithUnknownProject(Argument, Request.GetText('projectNo'));
            exit;
        end;
        if not Task.Get(ProjectNo, TaskNo) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, MissingTaskErr, 'taskNo', Request.GetText('taskNo'), '', MissingTaskNextLbl);
            exit;
        end;
        if Argument.Type = "Message Type ori"::"Projects.Usage.Link" then begin
            Ledger.LockTable();
            Link.LockTable();
            Planning.LockTable();
            if not Ledger.Get(Request.GetInteger('entryNo')) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, MissingEntryErr, 'entryNo', Format(Request.GetInteger('entryNo'), 0, 9), '', MissingEntryNextLbl);
                exit;
            end;
            if (Ledger."Job No." <> ProjectNo) or (Ledger."Job Task No." <> TaskNo) then
                Error(ErrorInfo.Create(InvalidErr));
            Ledger.TestField("Entry Type", Ledger."Entry Type"::Usage);
            Ledger.TestField("Quantity (Base)");
            Project.TestField("Apply Usage Link", true);
            Project.TestBlocked();
            Link.SetRange("Entry No.", Ledger."Entry No.");
            if not Link.IsEmpty() then
                Error(ErrorInfo.Create(AlreadyLinkedErr));
            if Request.Get('createPlanningLine', Token) then
                CreatePlanning := Token.AsValue().AsBoolean();
            if CreatePlanning then begin
                Ledger."Line Type" := Ledger."Line Type"::Budget;
                if Request.Get('lineType', Token) then
                    case Token.AsValue().AsText() of
                        'Billable':
                            Ledger."Line Type" := Ledger."Line Type"::Billable;
                        'Both Budget and Billable':
                            Ledger."Line Type" := Ledger."Line Type"::"Both Budget and Billable";
                    end;
                Transfer.InsertPlLineFromLedgEntry(Ledger);
            end else begin
                if not Request.Get('lineNo', Token) then begin
                    Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, MissingLineErr, 'lineNo', '', '', MissingLineNextLbl);
                    exit;
                end;
                if not Planning.Get(ProjectNo, TaskNo, Token.AsValue().AsInteger()) then begin
                    Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, MissingPlanningErr, 'lineNo', Format(Token.AsValue().AsInteger(), 0, 9), '', MissingPlanningNextLbl);
                    exit;
                end;
                if (Planning.Type <> Ledger.Type) or (Planning."No." <> Ledger."No.") or
                   (Planning."Unit of Measure Code" <> Ledger."Unit of Measure Code") or
                   (Planning."Location Code" <> Ledger."Location Code") or
                   (Planning."Variant Code" <> Ledger."Variant Code") or
                   (Planning."Work Type Code" <> Ledger."Work Type Code")
                then
                    Error(ErrorInfo.Create(InvalidErr));
                Journal."Job No." := Ledger."Job No.";
                Journal."Job Task No." := Ledger."Job Task No.";
                Journal.Type := Ledger.Type;
                Journal."No." := Ledger."No.";
                Journal.Quantity := Ledger.Quantity;
                Journal."Unit of Measure Code" := Ledger."Unit of Measure Code";
                Journal."Qty. per Unit of Measure" := Ledger."Qty. per Unit of Measure";
                Journal."Posting Date" := Ledger."Posting Date";
                Journal."Job Planning Line No." := Planning."Line No.";
                Journal."Quantity (Base)" := Ledger."Quantity (Base)";
                Journal."Remaining Qty. (Base)" := Planning."Remaining Qty. (Base)" - Ledger."Quantity (Base)";
                Apply.ApplyUsage(Ledger, Journal);
            end;
        end;
        Link.Reset();
        Link.SetRange("Job No.", ProjectNo);
        Link.SetRange("Job Task No.", TaskNo);
        if Link.FindSet() then
            repeat
                Clear(Item);
                Item.Add('entryNo', Link."Entry No.");
                Item.Add('lineNo', Link."Line No.");
                Links.Add(Item);
            until Link.Next() = 0;
        Planning.Reset();
        Planning.SetRange("Job No.", ProjectNo);
        Planning.SetRange("Job Task No.", TaskNo);
        if Planning.FindSet() then
            repeat
                Clear(Item);
                Item.Add('lineNo', Planning."Line No.");
                Item.Add('quantity', Planning.Quantity);
                Item.Add('remainingQuantity', Planning."Remaining Qty.");
                Item.Add('usageLink', Planning."Usage Link");
                Lines.Add(Item);
            until Planning.Next() = 0;
        Response.Add('status', 'Success');
        Response.Add('projectNo', ProjectNo);
        Response.Add('taskNo', TaskNo);
        Response.Add('links', Links);
        Response.Add('planningLines', Lines);
        Argument.SetResponseJson(Response);
    end;
}
