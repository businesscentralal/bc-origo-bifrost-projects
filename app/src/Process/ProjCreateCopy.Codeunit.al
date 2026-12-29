namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;

/// <summary>Validates and runs the optional copyTasksFrom step of Projects.Project.Create.</summary>
codeunit 70013457 "Proj. Create Copy ori"
{
    Access = Internal;

    /// <summary>Returns the copy option keys that need copyTasksFrom.</summary>
    procedure OptionKeys(): Text
    begin
        exit('fromTaskNo,toTaskNo,copyPlanningLines,copyPrices,copyQuantity,copyDimensions,planningLineType');
    end;

    /// <summary>Checks the copy options before any record is written.</summary>
    procedure Validate(var Argument: Record "Message Argument ori"; Request: JsonObject): Boolean
    var
        SourceProject: Record Job;
        Input: Codeunit "Projects Followup Input ori";
        Gate: Codeunit "Projects Gate ori";
        Token: JsonToken;
        Raw: Text;
        OptionKey: Text;
        FromNo: Text;
        ToNo: Text;
        WithLines: Boolean;
        FormatLbl: Label 'Send copyTasksFrom with the documented copy options, types and values.', Comment = 'is-IS=Sendu copyTasksFrom með skjalfestum afritunarvalkostum, gagnategundum og gildum.';
        NeedSourceLbl: Label 'Send copyTasksFrom, or remove the copy options.', Comment = 'is-IS=Sendu copyTasksFrom eða fjarlægðu afritunarvalkostina.';
        ExclusiveLbl: Label 'Send either copyTasksFrom or tasks, not both. Create with copyTasksFrom and then call Projects.Task.Create, or create with tasks and then call Projects.Task.CopyFrom.', Comment = 'is-IS=Sendu annaðhvort copyTasksFrom eða tasks, ekki hvort tveggja. Stofnaðu með copyTasksFrom og kallaðu síðan á Projects.Task.Create, eða stofnaðu með tasks og kallaðu síðan á Projects.Task.CopyFrom.';
        RangeLbl: Label 'Use a fromTaskNo that does not exceed toTaskNo.', Comment = 'is-IS=Notaðu fromTaskNo sem er ekki hærra en toTaskNo.';
        FindLbl: Label 'Choose an existing project in copyTasksFrom.', Comment = 'is-IS=Veldu fyrirliggjandi verkefni í copyTasksFrom.';
    begin
        if not Request.Contains('copyTasksFrom') then begin
            foreach OptionKey in OptionKeys().Split(',') do
                if Request.Contains(OptionKey) then
                    exit(Input.Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, OptionKey, NeedSourceLbl));
            if Request.Get('tasks', Token) then
                if Token.AsArray().Count() > 0 then
                    exit(RequireCustomer(Argument, Request));
            exit(true);
        end;
        foreach OptionKey in 'copyPlanningLines,copyPrices,copyQuantity,copyDimensions'.Split(',') do
            if Request.Get(OptionKey, Token) then begin
                Token.WriteTo(Raw);
                if not (Raw in ['true', 'false']) then
                    exit(Input.Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, OptionKey, FormatLbl));
            end;
        if Request.Contains('planningLineType') then
            if not (Request.GetText('planningLineType') in ['Both', 'Budget', 'Billable']) then
                exit(Input.Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, 'planningLineType', FormatLbl));
        if Request.Get('tasks', Token) then
            if Token.AsArray().Count() > 0 then
                exit(Input.Refuse(Argument, "Bifrost Error Code ori"::ConflictingIdentifiers, 'copyTasksFrom', ExclusiveLbl));
        FromNo := Input.TextValue(Request, 'fromTaskNo');
        ToNo := Input.TextValue(Request, 'toTaskNo');
        if (FromNo <> '') and (ToNo <> '') and (FromNo > ToNo) then
            exit(Input.Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, 'fromTaskNo', RangeLbl));
        if Request.Contains('copyPlanningLines') then
            WithLines := Request.GetBoolean('copyPlanningLines');
        if not Gate.AssertEnabled(Argument, Database::"Job", false) then
            exit(false);
        if not Gate.AssertEnabled(Argument, Database::"Job Task", false) then
            exit(false);
        if not Gate.AssertEnabled(Argument, Database::"Job Task", true) then
            exit(false);
        if WithLines then begin
            if not Gate.AssertEnabled(Argument, Database::"Job Planning Line", false) then
                exit(false);
            if not Gate.AssertEnabled(Argument, Database::"Job Planning Line", true) then
                exit(false);
        end;
        if not SourceProject.Get(CopyStr(Request.GetText('copyTasksFrom'), 1, MaxStrLen(SourceProject."No."))) then
            exit(Input.Refuse(Argument, "Bifrost Error Code ori"::RecordNotFound, 'copyTasksFrom', FindLbl));
        exit(RequireCustomer(Argument, Request));
    end;

    // Business Central refuses a project task while the project has no bill-to customer (#291).
    local procedure RequireCustomer(var Argument: Record "Message Argument ori"; Request: JsonObject): Boolean
    var
        NeedCustomerErr: Label 'A project needs a bill-to customer before it can have tasks.', Comment = 'is-IS=Verkefni þarf reikningsviðskiptamann áður en það getur fengið verkhluta.';
        NeedCustomerNextLbl: Label 'Send billToCustomerNo, or create the project without copyTasksFrom and tasks and use Projects.Task.CopyFrom when the customer is set.', Comment = 'is-IS=Sendu billToCustomerNo, eða stofnaðu verkefnið án copyTasksFrom og tasks og notaðu Projects.Task.CopyFrom þegar viðskiptamaðurinn hefur verið settur.';
    begin
        if OptionalText(Request, 'billToCustomerNo') <> '' then
            exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, NeedCustomerErr, 'billToCustomerNo', '', '', NeedCustomerNextLbl);
        exit(false);
    end;

    /// <summary>Copies tasks (and optionally planning lines) into the new project inside the write transaction.</summary>
    procedure CopyTasks(Request: JsonObject; TargetProject: Record Job)
    var
        SourceProject: Record Job;
        CopyJob: Codeunit "Copy Job";
        PlanType: Option " ",Budget,Billable;
        FromNo: Code[20];
        ToNo: Code[20];
        CopyDimensions: Boolean;
    begin
        SourceProject.Get(CopyStr(Request.GetText('copyTasksFrom'), 1, MaxStrLen(SourceProject."No.")));
        FromNo := CopyStr(OptionalText(Request, 'fromTaskNo'), 1, MaxStrLen(FromNo));
        ToNo := CopyStr(OptionalText(Request, 'toTaskNo'), 1, MaxStrLen(ToNo));
        CopyDimensions := OptionalBoolean(Request, 'copyDimensions', true);
        if not OptionalBoolean(Request, 'copyPlanningLines', false) then begin
            CopyTasksOnly(SourceProject, TargetProject, FromNo, ToNo, CopyDimensions);
            exit;
        end;
        case OptionalText(Request, 'planningLineType') of
            'Budget':
                PlanType := PlanType::Budget;
            'Billable':
                PlanType := PlanType::Billable;
        end;
        CopyJob.SetCopyOptions(OptionalBoolean(Request, 'copyPrices', true), OptionalBoolean(Request, 'copyQuantity', true), CopyDimensions, 0, PlanType, 0);
        CopyJob.SetJobTaskRange(FromNo, ToNo);
        CopyJob.CopyJobTasks(SourceProject, TargetProject);
    end;

    local procedure CopyTasksOnly(SourceProject: Record Job; TargetProject: Record Job; FromNo: Code[20]; ToNo: Code[20]; CopyDimensions: Boolean)
    var
        SourceTask: Record "Job Task";
        TargetTask: Record "Job Task";
        SourceDimension: Record "Job Task Dimension";
        TargetDimension: Record "Job Task Dimension";
    begin
        SourceTask.SetRange("Job No.", SourceProject."No.");
        if (FromNo <> '') and (ToNo <> '') then
            SourceTask.SetRange("Job Task No.", FromNo, ToNo)
        else
            if FromNo <> '' then
                SourceTask.SetFilter("Job Task No.", '>=%1', FromNo)
            else
                if ToNo <> '' then
                    SourceTask.SetFilter("Job Task No.", '<=%1', ToNo);
        if SourceTask.FindSet() then
            repeat
                TargetTask.Init();
                TargetTask.TransferFields(SourceTask, false);
                TargetTask.Validate("Job No.", TargetProject."No.");
                TargetTask.Validate("Job Task No.", SourceTask."Job Task No.");
                TargetTask."Recognized Sales Amount" := 0;
                TargetTask."Recognized Costs Amount" := 0;
                TargetTask."Recognized Sales G/L Amount" := 0;
                TargetTask."Recognized Costs G/L Amount" := 0;
                TargetTask."WIP Method" := TargetProject."WIP Method";
                TargetTask.Insert(true);
                if CopyDimensions then begin
                    SourceDimension.SetRange("Job No.", SourceTask."Job No.");
                    SourceDimension.SetRange("Job Task No.", SourceTask."Job Task No.");
                    if SourceDimension.FindSet() then
                        repeat
                            TargetDimension := SourceDimension;
                            TargetDimension."Job No." := TargetTask."Job No.";
                            TargetDimension.Insert(true);
                        until SourceDimension.Next() = 0;
                end;
            until SourceTask.Next() = 0;
    end;

    local procedure OptionalText(Request: JsonObject; Name: Text): Text
    begin
        if Request.Contains(Name) then
            exit(Request.GetText(Name));
        exit('');
    end;

    local procedure OptionalBoolean(Request: JsonObject; Name: Text; DefaultValue: Boolean): Boolean
    begin
        if Request.Contains(Name) then
            exit(Request.GetBoolean(Name));
        exit(DefaultValue);
    end;
}
