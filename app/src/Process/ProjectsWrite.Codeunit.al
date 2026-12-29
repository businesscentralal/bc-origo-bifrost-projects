namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.TimeSheet;
using Microsoft.Sales.Customer;
using Microsoft.Finance.Currency;

/// <summary>Validates complete write requests and dispatches isolated native transactions.</summary>
codeunit 70013514 "Projects Write ori"
{
    Access = Internal;
    /// <summary>Validates a request before running its transactional native operation.</summary>
    procedure Execute(var Argument: Record "Message Argument ori"; Kind: Text; Operation: Text)
    var
        Indent: Codeunit "Proj. Task Indent Impl ori";
        CopyTasks: Codeunit "Proj. Task Copy Impl ori";
        Contract: Codeunit "Projects Contract ori";
        Input: Codeunit "Projects Input ori";
        Gate: Codeunit "Projects Gate ori";
        CreateCopy: Codeunit "Proj. Create Copy ori";
        WIP: Codeunit "Projects WIP ori";
        Request: JsonObject;
        EligibleCount: Integer;
        InvalidErr: Label 'Projects data must be a JSON object.', Comment = 'is-IS=Verkefnisgögn verða að vera JSON-hlutur.';
        InvalidNextLbl: Label 'Send data as one JSON object with the documented parameters.', Comment = 'is-IS=Sendu data sem einn JSON-hlut með skráðum viðföngum.';
        MissingChangeNextLbl: Label 'Add status (Planning, Quote, Open or Completed), blocked (None, Posting or All) or both to data.', Comment = 'is-IS=Bættu status (Planning, Quote, Open eða Completed), blocked (None, Posting eða All) eða hvoru tveggja við data.';
        MissingChangeErr: Label 'Send status or blocked to change the project state.', Comment = 'is-IS=Sendu status eða blocked til að breyta stöðu verkefnis.';
        SummaryErr: Label 'Correct the invalid Projects parameters.', Comment = 'is-IS=Leiðréttu ógild viðföng verkefnis.';
    begin
        if Argument.Type = "Message Type ori"::"Projects.Task.CopyFrom" then begin
            CopyTasks.Execute(Argument);
            exit;
        end;
        if Argument.Type = "Message Type ori"::"Projects.Task.Indent" then begin
            Indent.Execute(Argument);
            exit;
        end;
        if (Kind = 'WIP') and (Operation = 'Reverse') then begin
            ExecuteReverse(Argument);
            exit;
        end;
        if not TryReadRequest(Argument, Request) then begin
            ClearLastError();
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, InvalidErr, 'data', '', 'object', InvalidNextLbl);
            exit;
        end;
        if not Input.ValidateRequest(Argument, Request, Contract.Parameters(Kind, Operation, false), '') then begin
            Input.RespondWithErrors(Argument, "Bifrost Error Code ori"::MultipleErrors, SummaryErr);
            exit;
        end;
        if (Operation = 'SetStatus') and not Request.Contains('status') and not Request.Contains('blocked') then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, MissingChangeErr, 'status', '', '', MissingChangeNextLbl);
            exit;
        end;
        if Operation = 'Copy' then begin
            if not Gate.AssertEnabled(Argument, Database::"Job Task", true) then
                exit;
            if not Gate.AssertEnabled(Argument, Database::"Job Planning Line", true) then
                exit;
        end;
        if (Kind = 'Project') and (Operation = 'Create') then
            if not CreateCopy.Validate(Argument, Request) then
                exit;
        if not CheckNestedPermissions(Argument, Request) then
            exit;
        if not CheckKeys(Argument, Request, Kind, Operation) then
            exit;
        if not CheckPreconditions(Argument, Request, Kind, Operation) then
            exit;
        if (Kind = 'WIP') and (Operation in ['Post', 'PreviewPost']) then begin
            // #183: an empty eligible set is refused before any posting transaction starts.
            if not WIP.ValidatePost(Argument, EligibleCount) then
                exit;
            if Operation = 'PreviewPost' then begin
                ExecutePreview(Argument);
                exit;
            end;
        end;
        if Argument."Omit Commit" then begin
            Codeunit.Run(Codeunit::"Projects Write Process ori", Argument);
            exit;
        end;
        if not Codeunit.Run(Codeunit::"Projects Write Process ori", Argument) then
            Argument.RespondWithLastError();
    end;

    /// <summary>Refuses unknown or already used keys, a wrong date order and a wrong copy range before anything is written (#300, #292).</summary>
    local procedure CheckKeys(var Argument: Record "Message Argument ori"; Request: JsonObject; Kind: Text; Operation: Text): Boolean
    var
        Project: Record Job;
        Input: Codeunit "Projects Input ori";
        ProjectNo: Code[20];
        TaskNo: Code[20];
    begin
        if not (Kind in ['Project', 'Task', 'PlanningLine']) then
            exit(true);
        ProjectNo := CopyStr(GetOptionalText(Request, 'projectNo'), 1, MaxStrLen(ProjectNo));
        TaskNo := CopyStr(GetOptionalText(Request, 'taskNo'), 1, MaxStrLen(TaskNo));
        if not ((Kind = 'Project') and (Operation = 'Create')) then
            if not Project.Get(ProjectNo) then begin
                Input.RespondWithUnknownProject(Argument, GetOptionalText(Request, 'projectNo'));
                exit(false);
            end;
        if Kind = 'Task' then
            exit(CheckTask(Argument, ProjectNo, TaskNo, Operation = 'Create', 'taskNo'));
        if Kind = 'PlanningLine' then
            exit(CheckTask(Argument, ProjectNo, TaskNo, false, 'taskNo'));
        if Operation = 'Copy' then
            if not CheckCopyRange(Argument, Request, ProjectNo) then
                exit(false);
        if not CheckCustomer(Argument, Request, 'billToCustomerNo') then
            exit(false);
        if not CheckCustomer(Argument, Request, 'sellToCustomerNo') then
            exit(false);
        if not (Operation in ['Create', 'Update']) then
            exit(true);
        if not CheckCurrency(Argument, Request) then
            exit(false);
        if not CheckDates(Argument, Request, Project) then
            exit(false);
        // A project number that is already used is refused by the insert; its tasks are not what is wrong.
        if Operation = 'Create' then
            if Project.Get(ProjectNo) then
                exit(true);
        exit(CheckNestedTasks(Argument, Request, ProjectNo));
    end;

    local procedure CheckTask(var Argument: Record "Message Argument ori"; ProjectNo: Code[20]; TaskNo: Code[20]; MustBeNew: Boolean; ParameterName: Text): Boolean
    var
        Task: Record "Job Task";
        Exists: Boolean;
    begin
        Exists := Task.Get(ProjectNo, TaskNo);
        if Exists and MustBeNew then
            exit(RefuseExistingTask(Argument, TaskNo, ParameterName));
        if not Exists and not MustBeNew then
            exit(RefuseUnknownTask(Argument, TaskNo, ParameterName));
        exit(true);
    end;

    local procedure RefuseExistingTask(var Argument: Record "Message Argument ori"; TaskNo: Code[20]; ParameterName: Text): Boolean
    var
        ExistsErr: Label 'Task %1 already exists in the project.', Comment = '%1 = task number. is-IS=Verkhluti %1 er þegar til í verkefninu.';
        ExistsNextLbl: Label 'Change the task with Projects.Task.Update, or send a taskNo that does not exist in the project.', Comment = 'is-IS=Breyttu verkhlutanum með Projects.Task.Update eða sendu taskNo sem er ekki til í verkefninu.';
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(ExistsErr, TaskNo), ParameterName, TaskNo, '', ExistsNextLbl);
        exit(false);
    end;

    local procedure RefuseUnknownTask(var Argument: Record "Message Argument ori"; TaskNo: Code[20]; ParameterName: Text): Boolean
    var
        MissingErr: Label 'The task does not exist in the project.', Comment = 'is-IS=Verkhlutinn er ekki til í verkefninu.';
        MissingNextLbl: Label 'Send the number of an existing task in the project, or create it first with Projects.Task.Create.', Comment = 'is-IS=Sendu númer verkhluta sem er til í verkefninu eða stofnaðu hann fyrst með Projects.Task.Create.';
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, MissingErr, ParameterName, TaskNo, '', MissingNextLbl);
        exit(false);
    end;

    local procedure CheckNestedTasks(var Argument: Record "Message Argument ori"; Request: JsonObject; ProjectNo: Code[20]): Boolean
    var
        Task: Record "Job Task";
        Created: List of [Code[20]];
        Tasks: JsonToken;
        Child: JsonToken;
        TaskNo: Code[20];
        Exists: Boolean;
    begin
        if not Request.Get('tasks', Tasks) then
            exit(true);
        foreach Child in Tasks.AsArray() do begin
            TaskNo := CopyStr(Child.AsObject().GetText('taskNo'), 1, MaxStrLen(TaskNo));
            Exists := Created.Contains(TaskNo) or Task.Get(ProjectNo, TaskNo);
            if IsNestedCreate(Child.AsObject()) then begin
                if Exists then
                    exit(RefuseExistingTask(Argument, TaskNo, 'tasks.taskNo'));
                Created.Add(TaskNo);
            end else
                if not Exists then
                    exit(RefuseUnknownTask(Argument, TaskNo, 'tasks.taskNo'));
        end;
        exit(true);
    end;

    local procedure CheckCopyRange(var Argument: Record "Message Argument ori"; Request: JsonObject; SourceProjectNo: Code[20]): Boolean
    var
        Task: Record "Job Task";
        FromNo: Code[20];
        ToNo: Code[20];
        ParameterName: Text;
        MissingErr: Label 'The task in %1 does not exist in the source project, so nothing was copied.', Comment = '%1 = parameter name. is-IS=Verkhlutinn í %1 er ekki til í upprunaverkefninu og því var ekkert afritað.';
        MissingNextLbl: Label 'Send the number of an existing task of the source project in %1, or leave %1 out.', Comment = '%1 = parameter name. is-IS=Sendu í %1 númer verkhluta sem er til í upprunaverkefninu eða slepptu %1.';
        RangeErr: Label 'The first task number must not exceed the last task number.', Comment = 'is-IS=Fyrsta verkhlutanúmerið má ekki vera hærra en það síðasta.';
        RangeNextLbl: Label 'Send a fromTaskNo that does not exceed toTaskNo.', Comment = 'is-IS=Sendu fromTaskNo sem er ekki hærra en toTaskNo.';
    begin
        FromNo := CopyStr(GetOptionalText(Request, 'fromTaskNo'), 1, MaxStrLen(FromNo));
        ToNo := CopyStr(GetOptionalText(Request, 'toTaskNo'), 1, MaxStrLen(ToNo));
        foreach ParameterName in 'fromTaskNo,toTaskNo'.Split(',') do
            if GetOptionalText(Request, ParameterName) <> '' then
                if not Task.Get(SourceProjectNo, CopyStr(GetOptionalText(Request, ParameterName), 1, MaxStrLen(FromNo))) then begin
                    Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingErr, ParameterName), ParameterName, GetOptionalText(Request, ParameterName), '', StrSubstNo(MissingNextLbl, ParameterName));
                    exit(false);
                end;
        if (FromNo <> '') and (ToNo <> '') and (FromNo > ToNo) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, RangeErr, 'fromTaskNo', FromNo, '', RangeNextLbl);
            exit(false);
        end;
        exit(true);
    end;

    local procedure CheckCustomer(var Argument: Record "Message Argument ori"; Request: JsonObject; ParameterName: Text): Boolean
    var
        Customer: Record Customer;
        No: Text;
        MissingErr: Label 'The customer in %1 does not exist.', Comment = '%1 = parameter name. is-IS=Viðskiptamaðurinn í %1 er ekki til.';
        MissingNextLbl: Label 'Send the number of an existing customer in %1.', Comment = '%1 = parameter name. is-IS=Sendu í %1 númer viðskiptamanns sem er til.';
    begin
        No := GetOptionalText(Request, ParameterName);
        if No = '' then
            exit(true);
        if Customer.Get(CopyStr(No, 1, MaxStrLen(Customer."No."))) then
            exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingErr, ParameterName), ParameterName, No, '', StrSubstNo(MissingNextLbl, ParameterName));
        exit(false);
    end;

    local procedure CheckCurrency(var Argument: Record "Message Argument ori"; Request: JsonObject): Boolean
    var
        Currency: Record Currency;
        CurrencyCode: Text;
        MissingErr: Label 'The currency in currencyCode does not exist.', Comment = 'is-IS=Gjaldmiðillinn í currencyCode er ekki til.';
        MissingNextLbl: Label 'Send an existing currency code in currencyCode, or an empty value for local currency.', Comment = 'is-IS=Sendu í currencyCode gjaldmiðilskóta sem er til eða tómt gildi fyrir heimamynt.';
    begin
        CurrencyCode := GetOptionalText(Request, 'currencyCode');
        if CurrencyCode = '' then
            exit(true);
        if Currency.Get(CopyStr(CurrencyCode, 1, MaxStrLen(Currency.Code))) then
            exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, MissingErr, 'currencyCode', CurrencyCode, '', MissingNextLbl);
        exit(false);
    end;

    // The dates the project will have after the call: a date that is not sent keeps its value.
    local procedure CheckDates(var Argument: Record "Message Argument ori"; Request: JsonObject; Project: Record Job): Boolean
    var
        StartingDate: Date;
        EndingDate: Date;
        ParameterName: Text;
        OrderErr: Label 'The starting date of the project would be after its ending date.', Comment = 'is-IS=Upphafsdagsetning verkefnisins yrði á eftir lokadagsetningu þess.';
        OrderNextLbl: Label 'Send startingDate and endingDate so that startingDate is not after endingDate.', Comment = 'is-IS=Sendu startingDate og endingDate þannig að startingDate sé ekki á eftir endingDate.';
    begin
        if not Request.Contains('startingDate') and not Request.Contains('endingDate') then
            exit(true);
        StartingDate := Project."Starting Date";
        EndingDate := Project."Ending Date";
        if Request.Contains('startingDate') then
            Evaluate(StartingDate, Request.GetText('startingDate'), 9);
        if Request.Contains('endingDate') then
            Evaluate(EndingDate, Request.GetText('endingDate'), 9);
        if (StartingDate = 0D) or (EndingDate = 0D) or (StartingDate <= EndingDate) then
            exit(true);
        ParameterName := 'startingDate';
        if Request.Contains('endingDate') then
            ParameterName := 'endingDate';
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, OrderErr, ParameterName, Request.GetText(ParameterName), '', OrderNextLbl);
        exit(false);
    end;

    /// <summary>Refuses known native failures before any data is written.</summary>
    local procedure CheckPreconditions(var Argument: Record "Message Argument ori"; Request: JsonObject; Kind: Text; Operation: Text): Boolean
    var
        Project: Record Job;
        TimeSheetLine: Record "Time Sheet Line";
        Open: Text;
        OpenCount: Integer;
        TargetNo: Code[20];
        TargetExistsErr: Label 'Project %1 already exists, so the copy was not made.', Comment = '%1 = target project number. is-IS=Verkefni %1 er þegar til og því var afritið ekki gert.';
        TargetExistsNextLbl: Label 'Choose a new targetProjectNo that does not exist and retry.', Comment = 'is-IS=Veldu nýtt targetProjectNo sem er ekki til og reyndu aftur.';
        TimeSheetErr: Label 'Project %1 has time sheet lines that are not posted, so its status was not changed.', Comment = '%1 = project number. is-IS=Verkefni %1 hefur tímaskýrslulínur sem eru ekki bókaðar og því var staðan ekki breytt.';
        TimeSheetNextLbl: Label 'Post or delete these time sheet lines (time sheet no. / line no.): %1. Then set status to Completed again.', Comment = '%1 = list of time sheet no. / line no. is-IS=Bókaðu eða eyddu þessum tímaskýrslulínum (tímaskýrslunr. / línunr.): %1. Settu síðan stöðuna aftur á Completed.';
        MoreLbl: Label ' and more', Comment = 'is-IS= og fleiri';
        WIPMethodErr: Label 'Project %1 has no WIP method, so WIP was not calculated.', Comment = '%1 = project number. is-IS=Verkefni %1 hefur enga WIP-aðferð og því var verk í vinnslu ekki reiknað.';
        WIPMethodNextLbl: Label 'Set the WIP Method on the project (Projects.WIPMethod.Get lists them) and retry.', Comment = 'is-IS=Settu WIP-aðferð á verkefnið (Projects.WIPMethod.Get listar þær) og reyndu aftur.';
    begin
        if (Kind = 'Project') and (Operation = 'Copy') then begin
            if Request.Contains('targetProjectNo') then
                TargetNo := CopyStr(Request.GetText('targetProjectNo'), 1, MaxStrLen(TargetNo));
            if (TargetNo <> '') and Project.Get(TargetNo) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(TargetExistsErr, TargetNo), 'targetProjectNo', TargetNo, '', TargetExistsNextLbl);
                exit(false);
            end;
        end;
        if (Kind = 'Project') and (Operation = 'SetStatus') and Request.Contains('status') and Request.Contains('projectNo') then
            if UpperCase(Request.GetText('status')) = 'COMPLETED' then
                if Project.Get(CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(Project."No."))) then
                    if Project.Status <> Project.Status::Completed then begin
                        TimeSheetLine.SetRange(Type, TimeSheetLine.Type::Job);
                        TimeSheetLine.SetRange("Job No.", Project."No.");
                        TimeSheetLine.SetRange(Posted, false);
                        if TimeSheetLine.FindSet() then begin
                            repeat
                                OpenCount += 1;
                                if OpenCount <= 10 then begin
                                    if Open <> '' then
                                        Open += ', ';
                                    Open += TimeSheetLine."Time Sheet No." + ' / ' + Format(TimeSheetLine."Line No.");
                                end;
                            until TimeSheetLine.Next() = 0;
                            if OpenCount > 10 then
                                Open += MoreLbl;
                            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(TimeSheetErr, Project."No."), 'status', Request.GetText('status'), '', StrSubstNo(TimeSheetNextLbl, Open));
                            exit(false);
                        end;
                    end;
        if (Kind = 'WIP') and (Operation = 'Calculate') then
            if Request.Contains('projectNo') then
                if Project.Get(CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(Project."No."))) then
                    if Project."WIP Method" = '' then begin
                        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(WIPMethodErr, Project."No."), 'projectNo', Project."No.", '', WIPMethodNextLbl);
                        exit(false);
                    end;
        exit(true);
    end;

    local procedure ExecuteReverse(var Argument: Record "Message Argument ori")
    var
        WIP: Codeunit "Projects WIP ori";
        Count: Integer;
        NativeErr: Label 'Business Central could not reverse the posted WIP: %1', Comment = '%1 = native posting reason, is-IS=Business Central gat ekki bakfært bókuð verk í vinnslu: %1';
    begin
        if not WIP.ValidateReverse(Argument, Count) then
            exit;
        if Argument."Omit Commit" then begin
            Codeunit.Run(Codeunit::"Projects Write Process ori", Argument);
            exit;
        end;
        if not Codeunit.Run(Codeunit::"Projects Write Process ori", Argument) then
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NativeErr, GetLastErrorText()), '', '', '', 'Projects.WIP.Get');
    end;

    local procedure ExecutePreview(var Argument: Record "Message Argument ori")
    var
        Preview: Codeunit "Proj. WIP Preview Run ori";
        Response: JsonObject;
        ErrorText: Text;
    begin
        // The runner always ends in an error, so the platform rolls back every simulated write.
        Preview.Reset();
        ClearLastError();
        if Codeunit.Run(Codeunit::"Proj. WIP Preview Run ori", Argument) then;
        ErrorText := GetLastErrorText();
        if Preview.TakeResponse(Response) then begin
            Argument.SetResponseJson(Response);
            exit;
        end;
        Argument.RespondWithError("Bifrost Error Code ori"::BusinessCentralError, ErrorText, 'projectNo', '', '', 'Projects.WIP.Get');
    end;

    [TryFunction]
    local procedure TryReadRequest(var Argument: Record "Message Argument ori"; var Request: JsonObject)
    begin
        Request := Argument.GetRequestJson();
    end;

    local procedure CheckNestedPermissions(var Argument: Record "Message Argument ori"; Request: JsonObject): Boolean
    var
        Gate: Codeunit "Projects Gate ori";
        Token: JsonToken;
        TaskToken: JsonToken;
    begin
        if Request.Get('tasks', Token) then begin
            if not Gate.AssertEnabled(Argument, Database::"Job Task", true) then
                exit(false);
            foreach TaskToken in Token.AsArray() do
                if not CheckNestedPermissions(Argument, TaskToken.AsObject()) then
                    exit(false);
        end;
        if Request.Get('planningLines', Token) then
            if not Gate.AssertEnabled(Argument, Database::"Job Planning Line", true) then
                exit(false);
        exit(true);
    end;

    /// <summary>Executes validated input inside the process codeunit's rollback boundary.</summary>
    procedure RunNative(var Argument: Record "Message Argument ori")
    var
        Indent: Codeunit "Proj. Task Indent Impl ori";
        WIP: Codeunit "Projects WIP ori";
        Statistics: Codeunit "Projects Statistics ori";
        Usage: Codeunit "Projects Usage ori";
        Request: JsonObject;
        Response: JsonObject;
        ProjectNo: Code[20];
        TaskNo: Code[20];
        LineNo: Integer;
    begin
        if Argument.Type = "Message Type ori"::"Projects.Task.Indent" then begin
            Indent.RunNative(Argument);
            exit;
        end;
        Request := Argument.GetRequestJson();
        ProjectNo := CopyStr(Request.GetText('projectNo'), 1, MaxStrLen(ProjectNo));
        if Argument.Type in ["Message Type ori"::"Projects.Usage.Get", "Message Type ori"::"Projects.Usage.Link"] then begin
            Usage.Execute(Argument);
            exit;
        end;
        if Argument.Type in ["Message Type ori"::"Projects.Statistics.Get", "Message Type ori"::"Projects.BudgetVsActual.Get"] then begin
            Statistics.Execute(Argument);
            exit;
        end;
        if Argument.Type in ["Message Type ori"::"Projects.WIP.Get", "Message Type ori"::"Projects.WIP.Calculate", "Message Type ori"::"Projects.WIP.Post", "Message Type ori"::"Projects.WIP.Reverse"] then begin
            WIP.Execute(Argument);
            exit;
        end;
        case Argument.Type of
            "Message Type ori"::"Projects.Project.SetStatus":
                ChangeStatus(Request, ProjectNo);
            "Message Type ori"::"Projects.Project.Copy":
                begin
                    CopyProject(Request, ProjectNo);
                    Response.Add('sourceProjectNo', ProjectNo);
                    ProjectNo := CopyStr(Request.GetText('targetProjectNo'), 1, MaxStrLen(ProjectNo));
                end;
            "Message Type ori"::"Projects.Project.Create":
                WriteProject(Request, ProjectNo, true);
            "Message Type ori"::"Projects.Project.Update":
                WriteProject(Request, ProjectNo, false);
            "Message Type ori"::"Projects.Task.Create", "Message Type ori"::"Projects.Task.Update":
                begin
                    TaskNo := CopyStr(Request.GetText('taskNo'), 1, MaxStrLen(TaskNo));
                    WriteTask(Request, ProjectNo, TaskNo, Argument.Type = "Message Type ori"::"Projects.Task.Create");
                end;
            "Message Type ori"::"Projects.PlanningLine.Create", "Message Type ori"::"Projects.PlanningLine.Update":
                begin
                    TaskNo := CopyStr(Request.GetText('taskNo'), 1, MaxStrLen(TaskNo));
                    if Request.Contains('lineNo') then
                        LineNo := Request.GetInteger('lineNo');
                    if (LineNo = 0) and (Argument.Type = "Message Type ori"::"Projects.PlanningLine.Create") then
                        LineNo := NextPlanningLineNo(ProjectNo, TaskNo);
                    WritePlanningLine(Request, ProjectNo, TaskNo, LineNo, Argument.Type);
                end;
        end;
        Response.Add('status', 'Success');
        Response.Add('projectNo', ProjectNo);
        if TaskNo <> '' then
            Response.Add('taskNo', TaskNo);
        if LineNo <> 0 then
            Response.Add('lineNo', LineNo);
        Argument.SetResponseJson(Response);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure ChangeStatus(Request: JsonObject; ProjectNo: Code[20])
    var
        Project: Record Job;
        ProjectRef: RecordRef;
        StateField: FieldRef;
        Token: JsonToken;
    begin
        Project.Get(ProjectNo);
        Project.SetHideValidationDialog(true);
        if Request.Get('status', Token) then begin
            ProjectRef.GetTable(Project);
            StateField := ProjectRef.Field(Project.FieldNo(Status));
            ValidateEnum(StateField, Token.AsValue().AsText());
            ProjectRef.SetTable(Project);
        end;
        if Request.Get('blocked', Token) then
            case Token.AsValue().AsText() of
                'None':
                    Project.Validate(Blocked, Project.Blocked::" ");
                'Posting':
                    Project.Validate(Blocked, Project.Blocked::Posting);
                'All':
                    Project.Validate(Blocked, Project.Blocked::All);
            end;
        Project.Modify(true);
    end;

    local procedure CopyProject(Request: JsonObject; SourceProjectNo: Code[20])
    var
        SourceProject: Record Job;
        CopyJob: Codeunit "Copy Job";
        PlanType: Option " ",Budget,Billable;
        Token: JsonToken;
    begin
        SourceProject.Get(SourceProjectNo);
        if Request.Get('planningLineType', Token) then
            case Token.AsValue().AsText() of
                'Budget':
                    PlanType := PlanType::Budget;
                'Billable':
                    PlanType := PlanType::Billable;
            end;
        CopyJob.SetCopyOptions(GetOptionalBoolean(Request, 'copyPrices', true), GetOptionalBoolean(Request, 'copyQuantity', true), GetOptionalBoolean(Request, 'copyDimensions', true), 0, PlanType, 0);
        CopyJob.SetJobTaskRange(CopyStr(GetOptionalText(Request, 'fromTaskNo'), 1, 20), CopyStr(GetOptionalText(Request, 'toTaskNo'), 1, 20));
        CopyJob.CopyJob(SourceProject, CopyStr(Request.GetText('targetProjectNo'), 1, 20), CopyStr(GetOptionalText(Request, 'description'), 1, 100), CopyStr(GetOptionalText(Request, 'sellToCustomerNo'), 1, 20), CopyStr(GetOptionalText(Request, 'billToCustomerNo'), 1, 20));
    end;

    local procedure GetOptionalText(Request: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Request.Get(Name, Token) then
            exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure GetOptionalBoolean(Request: JsonObject; Name: Text; DefaultValue: Boolean): Boolean
    var
        Token: JsonToken;
    begin
        if Request.Get(Name, Token) then
            exit(Token.AsValue().AsBoolean());
        exit(DefaultValue);
    end;

    local procedure IsNestedCreate(Request: JsonObject): Boolean
    var
        Token: JsonToken;
    begin
        if not Request.Get('operation', Token) then
            exit(true);
        exit(Token.AsValue().AsText() = 'Create');
    end;

    /// <summary>Creates one task using the same native validation as Projects.Task.Create.</summary>
    internal procedure CreateTask(ProjectNo: Code[20]; TaskNo: Code[20]; Description: Text; Indentation: Integer)
    var
        NativeFields: JsonObject;
    begin
        NativeFields.Add('taskType', 'Posting');
        NativeFields.Add('description', Description);
        NativeFields.Add('indentation', Indentation);
        WriteTask(NativeFields, ProjectNo, TaskNo, true);
    end;

    /// <summary>Creates one planning line using the native Projects.PlanningLine.Create field validation.</summary>
    internal procedure CreatePlanningLine(ProjectNo: Code[20]; TaskNo: Code[20]; LineNo: Integer; Kind: Text; No: Code[20]; Description: Text; Quantity: Decimal; PlanningDate: Date)
    var
        NativeFields: JsonObject;
    begin
        NativeFields.Add('type', Kind);
        NativeFields.Add('lineType', 'Budget');
        if No <> '' then
            NativeFields.Add('no', No);
        NativeFields.Add('description', Description);
        NativeFields.Add('planningDate', Format(PlanningDate, 0, 9));
        if Kind <> 'Text' then
            NativeFields.Add('quantity', Quantity);
        WritePlanningLine(NativeFields, ProjectNo, TaskNo, LineNo, "Message Type ori"::"Projects.PlanningLine.Create");
    end;

    local procedure WriteProject(Request: JsonObject; ProjectNo: Code[20]; CreateNew: Boolean)
    var
        Project: Record Job;
        CreateCopy: Codeunit "Proj. Create Copy ori";
        Child: JsonToken;
        Token: JsonToken;
        TaskRequest: JsonObject;
        TaskNo: Code[20];
    begin
        if CreateNew then begin
            Project.Init();
            Project.Validate("No.", ProjectNo);
        end else
            Project.Get(ProjectNo);
        ApplyProjectFields(Project, Request);
        if CreateNew then begin
            // The currency validation reads the saved project, so a new project is inserted first (#290).
            Project.Insert(true);
            if Request.Contains('currencyCode') then begin
                ApplyCurrency(Project, Request);
                Project.Modify(true);
            end;
        end else begin
            ApplyCurrency(Project, Request);
            Project.Modify(true);
        end;
        if CreateNew and Request.Contains('copyTasksFrom') then
            CreateCopy.CopyTasks(Request, Project);
        if Request.Get('tasks', Token) then
            foreach Child in Token.AsArray() do begin
                TaskRequest := Child.AsObject();
                TaskNo := CopyStr(TaskRequest.GetText('taskNo'), 1, MaxStrLen(TaskNo));
                WriteTask(TaskRequest, ProjectNo, TaskNo, IsNestedCreate(TaskRequest));
            end;
    end;

    local procedure WriteTask(Request: JsonObject; ProjectNo: Code[20]; TaskNo: Code[20]; CreateNew: Boolean)
    var
        Project: Record Job;
        Task: Record "Job Task";
        Child: JsonToken;
        Token: JsonToken;
        PlanningRequest: JsonObject;
    begin
        Project.Get(ProjectNo);
        if CreateNew then begin
            Task.Init();
            Task.Validate("Job No.", ProjectNo);
            Task.Validate("Job Task No.", TaskNo);
        end else
            Task.Get(ProjectNo, TaskNo);
        ApplyTaskFields(Task, Request);
        if CreateNew then
            Task.Insert(true)
        else
            Task.Modify(true);
        if Request.Get('planningLines', Token) then
            foreach Child in Token.AsArray() do begin
                PlanningRequest := Child.AsObject();
                if IsNestedCreate(PlanningRequest) then
                    WritePlanningLine(PlanningRequest, ProjectNo, TaskNo, PlanningRequest.GetInteger('lineNo'), "Message Type ori"::"Projects.PlanningLine.Create")
                else
                    WritePlanningLine(PlanningRequest, ProjectNo, TaskNo, PlanningRequest.GetInteger('lineNo'), "Message Type ori"::"Projects.PlanningLine.Update");
            end;
    end;

    local procedure NextPlanningLineNo(ProjectNo: Code[20]; TaskNo: Code[20]): Integer
    var
        PlanningLine: Record "Job Planning Line";
        Task: Record "Job Task";
    begin
        // Serialize allocation even when there is no planning line to lock yet.
        Task.ReadIsolation := IsolationLevel::UpdLock;
        Task.Get(ProjectNo, TaskNo);
        PlanningLine.ReadIsolation := IsolationLevel::UpdLock;
        PlanningLine.SetRange("Job No.", ProjectNo);
        PlanningLine.SetRange("Job Task No.", TaskNo);
        if PlanningLine.FindLast() then
            exit(PlanningLine."Line No." + 10000);
        exit(10000);
    end;

    local procedure WritePlanningLine(Request: JsonObject; ProjectNo: Code[20]; TaskNo: Code[20]; LineNo: Integer; MessageType: Enum "Message Type ori")
    var
        PlanningLine: Record "Job Planning Line";
        Task: Record "Job Task";
    begin
        Task.Get(ProjectNo, TaskNo);
        if MessageType = "Message Type ori"::"Projects.PlanningLine.Create" then begin
            PlanningLine.Init();
            PlanningLine.Validate("Job No.", ProjectNo);
            PlanningLine.Validate("Job Task No.", TaskNo);
            PlanningLine.Validate("Line No.", LineNo);
        end else
            PlanningLine.Get(ProjectNo, TaskNo, LineNo);
        ApplyPlanningLineFields(PlanningLine, Request, MessageType = "Message Type ori"::"Projects.PlanningLine.Update");
        if MessageType = "Message Type ori"::"Projects.PlanningLine.Create" then
            PlanningLine.Insert(true)
        else
            PlanningLine.Modify(true);
    end;

    local procedure ApplyProjectFields(var Target: Record "Job"; Request: JsonObject)
    var
        BillToUpdate: Codeunit "Proj. Bill-to Update ori";
        Token: JsonToken;
        DateValue: Date;
    begin
        if Request.Get('description', Token) then
            Target.Validate("Description", CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Target."Description")));
        if Request.Get('billToCustomerNo', Token) then begin
            // A message has nobody to ask: the answer is Yes, and the planning lines follow the new customer.
            Target.SetHideValidationDialog(true);
            BindSubscription(BillToUpdate);
            Target.Validate("Bill-to Customer No.", CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Target."Bill-to Customer No.")));
            UnbindSubscription(BillToUpdate);
            Target.SetHideValidationDialog(false);
        end;
        if Request.Get('personResponsible', Token) then
            Target.Validate("Person Responsible", CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Target."Person Responsible")));
        // A new period after the old one needs the ending date first: each date is validated against the other.
        if Request.Get('startingDate', Token) then begin
            Evaluate(DateValue, Token.AsValue().AsText(), 9);
            if (Target."Ending Date" <> 0D) and (DateValue > Target."Ending Date") and Request.Contains('endingDate') then
                ApplyEndingDate(Target, Request);
            Target.Validate("Starting Date", DateValue);
        end;
        ApplyEndingDate(Target, Request);
    end;

    local procedure ApplyEndingDate(var Target: Record Job; Request: JsonObject)
    var
        Token: JsonToken;
        DateValue: Date;
    begin
        if Request.Get('endingDate', Token) then begin
            Evaluate(DateValue, Token.AsValue().AsText(), 9);
            Target.Validate("Ending Date", DateValue);
        end;
    end;

    local procedure ApplyCurrency(var Target: Record Job; Request: JsonObject)
    var
        Token: JsonToken;
    begin
        if Request.Get('currencyCode', Token) then
            Target.Validate("Currency Code", CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Target."Currency Code")));
    end;

    local procedure ApplyTaskFields(var Target: Record "Job Task"; Request: JsonObject)
    var
        TargetRef: RecordRef;
        EnumField: FieldRef;
        Token: JsonToken;
    begin
        if Request.Get('taskType', Token) then begin
            TargetRef.GetTable(Target);
            EnumField := TargetRef.Field(Target.FieldNo("Job Task Type"));
            ValidateEnum(EnumField, Token.AsValue().AsText());
            TargetRef.SetTable(Target);
        end;
        if Request.Get('description', Token) then
            Target.Validate("Description", CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Target."Description")));
        if Request.Get('totaling', Token) then
            Target.Validate("Totaling", CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Target."Totaling")));
        if Request.Get('indentation', Token) then
            Target.Validate("Indentation", Token.AsValue().AsInteger());
    end;

    local procedure ApplyPlanningLineFields(var Target: Record "Job Planning Line"; Request: JsonObject; SaveEachAmountField: Boolean)
    var
        TargetRef: RecordRef;
        EnumField: FieldRef;
        Token: JsonToken;
        DateValue: Date;
    begin
        if Request.Get('lineType', Token) then begin
            TargetRef.GetTable(Target);
            EnumField := TargetRef.Field(Target.FieldNo("Line Type"));
            ValidateEnum(EnumField, Token.AsValue().AsText());
            TargetRef.SetTable(Target);
        end;
        if Request.Get('type', Token) then begin
            TargetRef.GetTable(Target);
            EnumField := TargetRef.Field(Target.FieldNo("Type"));
            ValidateEnum(EnumField, Token.AsValue().AsText());
            TargetRef.SetTable(Target);
        end;
        if Request.Get('no', Token) then begin
            Target.Validate("No.", CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Target."No.")));
            SaveBeforeNextAmountField(Target, SaveEachAmountField);
        end;
        if Request.Get('description', Token) then
            Target.Validate("Description", CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Target."Description")));
        if Request.Get('planningDate', Token) then begin
            Evaluate(DateValue, Token.AsValue().AsText(), 9);
            Target.Validate("Planning Date", DateValue);
        end;
        if Request.Get('unitOfMeasureCode', Token) then begin
            Target.Validate("Unit of Measure Code", CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Target."Unit of Measure Code")));
            SaveBeforeNextAmountField(Target, SaveEachAmountField);
        end;
        if Request.Get('quantity', Token) then begin
            Target.Validate("Quantity", Token.AsValue().AsDecimal());
            SaveBeforeNextAmountField(Target, SaveEachAmountField);
        end;
        if Request.Get('unitCost', Token) then begin
            Target.Validate("Unit Cost", Token.AsValue().AsDecimal());
            SaveBeforeNextAmountField(Target, SaveEachAmountField);
        end;
        if Request.Get('unitPrice', Token) then begin
            Target.Validate("Unit Price", Token.AsValue().AsDecimal());
            SaveBeforeNextAmountField(Target, SaveEachAmountField);
        end;
    end;

    // Without a user interface the amount calculation compares with the saved row, so each change is saved before the next one (#297).
    local procedure SaveBeforeNextAmountField(var Target: Record "Job Planning Line"; SaveEachAmountField: Boolean)
    begin
        if SaveEachAmountField then
            Target.Modify(true);
    end;

    local procedure ValidateEnum(var Target: FieldRef; Name: Text)
    var
        Index: Integer;
        EnumErr: Label 'The native field does not support the enum value %1.', Comment = '%1 = enum name, is-IS=Innbyggði reiturinn styður ekki upptalningargildið %1.';
    begin
        for Index := 1 to Target.EnumValueCount() do
            if Target.GetEnumValueName(Index) = Name then begin
                Target.Validate(Target.GetEnumValueOrdinal(Index));
                exit;
            end;
        Error(ErrorInfo.Create(StrSubstNo(EnumErr, Name)));
    end;
}
