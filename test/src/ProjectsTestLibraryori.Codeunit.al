namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Origo.Bifrost.Projects;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Setup;
using Microsoft.Sales.Customer;
using System.TestLibraries.Utilities;
using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Foundation.NoSeries;
using Microsoft.Projects.Project.Journal;
using Microsoft.Projects.Resources.Ledger;
using Microsoft.Projects.TimeSheet;
using Microsoft.Finance.GeneralLedger.Setup;
using System.Diagnostics;
using System.Security.User;
using Microsoft.Finance.Dimension;
using Microsoft.Projects.Project.WIP;
using Microsoft.Projects.Project.Ledger;
using System.Utilities;

/// <summary>Owns isolated native unit-test data. These component tests do not assert feature licensing or shipping MCP acceptance.</summary>
codeunit 97102 "Projects Test Library ori"
{
    Access = Internal;
    TableNo = "Message Argument ori";

    var
        RefusalContextTok: Label '%1 in %2: %3', Locked = true, Comment = '%1 = message type, %2 = language ID, %3 = response';
        UnknownKeyErr: Label 'No expected refusal is defined for %1.', Comment = '%1 = request key', Locked = true;
        TableVersionTok: Label '%1:%2:%3', Locked = true, Comment = '%1 = table ID, %2 = row count, %3 = highest row version';

    trigger OnRun()
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        RequestText: Text;
        ResponseText: Text;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        Request: JsonObject;
        Response: JsonObject;
    begin
        // A normal codeunit error boundary permits queue writes and lets callers restore
        // committed fixtures even when dispatch fails. Do not wrap Dispatcher in TryFunction.
        Request := Rec.GetRequestJson();
        if Rec.Type = "Message Type ori"::"Projects.TimeSheet.Post" then begin
            DispatchPost(Rec, Request);
            exit;
        end;
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(Rec.Type, Rec.Version, Rec.Subject, 'XPROJECTS138', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
        Rec.SetResponseJson(Response);
    end;

    /// <summary>Posts through the licensed dispatcher with the actual confirmation count and the session language.</summary>
    /// <param name="Argument">Receives the dispatch response.</param>
    /// <param name="Request">The existing Post request, including any selection filters.</param>
    procedure DispatchPost(var Argument: Record "Message Argument ori" temporary; Request: JsonObject)
    var
        TempCountArgument: Record "Message Argument ori" temporary;
        ConfirmGate: Codeunit "Confirm Gate ori";
        CountRequest: JsonObject;
        CountResponse: JsonObject;
        ExpectedCount: Integer;
    begin
        if not Request.Contains('expectedCount') then begin
            CountRequest := Request.Clone().AsObject();
            CountRequest.Add('expectedCount', 1000000000);
            TempCountArgument.ID := CreateGuid();
            TempCountArgument.Type := "Message Type ori"::"Projects.TimeSheet.Post";
            TempCountArgument.Version := "Message Version ori"::"1.0";
            TempCountArgument.Insert(true);
            TempCountArgument.SetRequestJson(CountRequest);
            if ConfirmGate.Check(TempCountArgument, TempCountArgument.Type) then
                Request.Add('expectedCount', 1000000000) // the gate passed this count, so it is the count the gate itself accepts
            else begin
                // A call that cannot run is refused before it is counted (#302); it is then sent as it is.
                CountResponse := TempCountArgument.GetResponseJson();
                if CountResponse.Contains('expected') then begin
                    Evaluate(ExpectedCount, CountResponse.GetText('expected'));
                    Request.Add('expectedCount', ExpectedCount);
                end;
            end;
        end;
        DispatchPostAsSent(Argument, Request);
    end;

    /// <summary>Sends Projects.TimeSheet.Post through Foundation dispatch with exactly the given request.</summary>
    /// <param name="Argument">Receives the response.</param>
    /// <param name="Request">The request data, sent unchanged.</param>
    procedure DispatchPostAsSent(var Argument: Record "Message Argument ori" temporary; Request: JsonObject)
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        RequestText: Text;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        ResponseStream: InStream;
        Response: JsonObject;
    begin
        Argument.DeleteAll();
        Argument.Init();
        Argument.ID := CreateGuid();
        Argument.Type := "Message Type ori"::"Projects.TimeSheet.Post";
        Argument.Version := "Message Version ori"::"1.0";
        Argument.Insert(true);
        Argument.SetRequestJson(Request);
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Projects.TimeSheet.Post", "Message Version ori"::"1.0", '', 'XPROJECTS210', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseBlob, ContentType, ResponseTime);
        ResponseBlob.CreateInStream(ResponseStream);
        Response.ReadFrom(ResponseStream);
        Argument.SetResponseJson(Response);
    end;

    /// <summary>Remembers the change log choice of one table, so a test can put it back (#268).</summary>
    /// <param name="TableNo">The table whose Change Log Setup (Table) row is remembered.</param>
    /// <param name="TempSavedLogTable">Receives the row; stays empty when the table has no row.</param>
    procedure SaveChangeLogTable(TableNo: Integer; var TempSavedLogTable: Record "Change Log Setup (Table)" temporary)
    var
        LogTable: Record "Change Log Setup (Table)";
    begin
        TempSavedLogTable.Reset();
        TempSavedLogTable.DeleteAll(false);
        if not LogTable.Get(TableNo) then
            exit;
        TempSavedLogTable := LogTable;
        TempSavedLogTable.Insert(false);
    end;

    /// <summary>Removes the change log choice of one table and the copy the session keeps of it (#268).</summary>
    /// <param name="TableNo">The table whose Change Log Setup (Table) row is removed.</param>
    procedure RemoveChangeLogTable(TableNo: Integer)
    var
        LogTable: Record "Change Log Setup (Table)";
        ChangeLogManagement: Codeunit "Change Log Management";
    begin
        if LogTable.Get(TableNo) then
            LogTable.Delete(false);
        // Change Log Management is single-instance and keeps the setup it has read for the session.
        ChangeLogManagement.InitChangeLog();
    end;

    /// <summary>Puts the change log choice of one table back to what SaveChangeLogTable found (#268).</summary>
    /// <param name="TableNo">The table whose Change Log Setup (Table) row is restored.</param>
    /// <param name="TempSavedLogTable">The remembered row; empty when the table had no row.</param>
    procedure RestoreChangeLogTable(TableNo: Integer; var TempSavedLogTable: Record "Change Log Setup (Table)" temporary)
    var
        LogTable: Record "Change Log Setup (Table)";
    begin
        RemoveChangeLogTable(TableNo);
        if not TempSavedLogTable.Get(TableNo) then
            exit;
        LogTable := TempSavedLogTable;
        LogTable.Insert(false);
    end;

    /// <summary>Returns the Icelandic text when the session language is 1039, otherwise the English text (#163).</summary>
    procedure LocalizedText(EnglishText: Text; IcelandicText: Text): Text
    begin
        if GlobalLanguage() = 1039 then
            exit(IcelandicText);
        exit(EnglishText);
    end;

    /// <summary>
    /// Returns Foundation's own refusal of an unlicensed caller in the given language, so tests do not copy its wording (#268).
    /// Read the actual error text first: this call replaces the last error.
    /// </summary>
    procedure LicenceRefusalText(LanguageId: Integer) RefusalText: Text
    var
        Assert: Codeunit "Library Assert";
        IsLicensed: Boolean;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        IsLicensed := TryAssertIsLicensed();
        RefusalText := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
        Assert.IsFalse(IsLicensed, 'Foundation must refuse a new argument without a licensed caller.');
        Assert.AreNotEqual('', RefusalText, 'Foundation must refuse an unlicensed caller with a text.');
    end;

    [TryFunction]
    local procedure TryAssertIsLicensed()
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        TempArgument.AssertIsLicensed();
    end;

    /// <summary>Initializes only the owned test company's missing project setup.</summary>
    procedure Initialize()
    var
        JobsSetup: Record "Jobs Setup";
        Setup: Record "Projects Setup ori";
    begin
        if not JobsSetup.Get() then begin
            JobsSetup.Init();
            JobsSetup.Insert(true);
        end;
        AllowPostingAroundWorkDate();
        DeleteOwnedWIPDimensions();
        Setup.InsertIfNotExists();
        Setup.Enabled := true;
        Setup.SetAllDomains(true);
        Setup.Modify(true);
    end;
    local procedure AllowPostingAroundWorkDate()
    var
        GeneralLedgerSetup: Record "General Ledger Setup";
        UserSetup: Record "User Setup";
        TargetFrom: Date;
        TargetTo: Date;
    begin
        TargetFrom := CalcDate('<-1Y>', WorkDate());
        TargetTo := CalcDate('<1Y>', WorkDate());
        if Today() < TargetFrom then
            TargetFrom := CalcDate('<-1Y>', Today());
        if Today() > TargetTo then
            TargetTo := CalcDate('<1Y>', Today());
        if UserSetup.Get(UserId()) and UserSetupGovernsPostingDates(UserSetup) then begin
            if PostingWindowExcludes(
                UserSetup."Allow Posting From", UserSetup."Allow Posting To",
                UserSetup."Allow Posting From DateFormula", UserSetup."Allow Posting To DateFormula", WorkDate())
            then
                SetUserPostingWindow(UserSetup, TargetFrom, TargetTo);
            exit;
        end;
        GeneralLedgerSetup.Get();
        if PostingWindowExcludes(
            GeneralLedgerSetup."Allow Posting From", GeneralLedgerSetup."Allow Posting To",
            GeneralLedgerSetup."Allow Posting From DateFormula", GeneralLedgerSetup."Allow Posting To DateFormula", WorkDate())
        then
            SetGeneralLedgerPostingWindow(GeneralLedgerSetup, TargetFrom, TargetTo);
    end;

    local procedure UserSetupGovernsPostingDates(UserSetup: Record "User Setup"): Boolean
    begin
        exit((UserSetup."Allow Posting From" <> 0D) or (UserSetup."Allow Posting To" <> 0D) or
            (Format(UserSetup."Allow Posting From DateFormula") <> '') or (Format(UserSetup."Allow Posting To DateFormula") <> ''));
    end;

    local procedure PostingWindowExcludes(AllowFrom: Date; AllowTo: Date; FromFormula: DateFormula; ToFormula: DateFormula; DateToTest: Date): Boolean
    var
        EffectiveFrom: Date;
        EffectiveTo: Date;
    begin
        EffectiveFrom := AllowFrom;
        EffectiveTo := AllowTo;
        if Format(FromFormula) <> '' then
            EffectiveFrom := CalcDate(FromFormula, Today());
        if Format(ToFormula) <> '' then
            EffectiveTo := CalcDate(ToFormula, Today());
        if EffectiveTo = 0D then
            EffectiveTo := DMY2Date(31, 12, 9999);
        exit(not (DateToTest in [EffectiveFrom .. EffectiveTo]));
    end;

    local procedure SetUserPostingWindow(var UserSetup: Record "User Setup"; TargetFrom: Date; TargetTo: Date)
    begin
        Evaluate(UserSetup."Allow Posting From DateFormula", '');
        Evaluate(UserSetup."Allow Posting To DateFormula", '');
        RaisePostingToBeforeLoweringFrom(UserSetup."Allow Posting From", UserSetup."Allow Posting To", TargetFrom, TargetTo);
        if (UserSetup."Allow Posting From" <> 0D) and (UserSetup."Allow Posting From" > TargetFrom) then
            UserSetup.Validate("Allow Posting From", TargetFrom);
        if (UserSetup."Allow Posting To" <> 0D) and (UserSetup."Allow Posting To" < TargetTo) then
            UserSetup.Validate("Allow Posting To", TargetTo);
        UserSetup.Modify(true);
    end;

    local procedure SetGeneralLedgerPostingWindow(var GeneralLedgerSetup: Record "General Ledger Setup"; TargetFrom: Date; TargetTo: Date)
    begin
        Evaluate(GeneralLedgerSetup."Allow Posting From DateFormula", '');
        Evaluate(GeneralLedgerSetup."Allow Posting To DateFormula", '');
        RaisePostingToBeforeLoweringFrom(GeneralLedgerSetup."Allow Posting From", GeneralLedgerSetup."Allow Posting To", TargetFrom, TargetTo);
        if (GeneralLedgerSetup."Allow Posting From" <> 0D) and (GeneralLedgerSetup."Allow Posting From" > TargetFrom) then
            GeneralLedgerSetup.Validate("Allow Posting From", TargetFrom);
        if (GeneralLedgerSetup."Allow Posting To" <> 0D) and (GeneralLedgerSetup."Allow Posting To" < TargetTo) then
            GeneralLedgerSetup.Validate("Allow Posting To", TargetTo);
        GeneralLedgerSetup.Modify(true);
    end;

    local procedure RaisePostingToBeforeLoweringFrom(AllowFrom: Date; var AllowTo: Date; TargetFrom: Date; TargetTo: Date)
    var
        BridgeTo: Date;
    begin
        if (AllowTo = 0D) or (AllowTo >= TargetFrom) then
            exit;
        BridgeTo := TargetTo;
        if (AllowFrom <> 0D) and (AllowFrom > BridgeTo) then
            BridgeTo := AllowFrom;
        AllowTo := BridgeTo;
    end;

    /// <summary>Creates a fresh customer and project number for every test.</summary>
    procedure NewProjectRequest() Request: JsonObject
    var
        Customer: Record Customer;
        ProjectNo: Code[20];
    begin
        Initialize();
        ProjectNo := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(ProjectNo));
        Customer.Init();
        Customer."No." := ProjectNo;
        Customer.Name := 'X Projects unit test';
        Customer.Insert(true);
        Request.Add('projectNo', ProjectNo);
        Request.Add('billToCustomerNo', Customer."No.");
        Request.Add('description', 'X Projects unit test');
    end;
    /// <summary>Runs the native component after validation without initializing licence or backend data.</summary>
    procedure ExecuteNative(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Dispatch: Codeunit "Projects Write ori";
        Kind: Text;
        Operation: Text;
        TypeName: Text;
        Names: List of [Text];
        Ordinals: List of [Integer];
        Parts: List of [Text];
    begin
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Names := MessageType.Names();
        Ordinals := MessageType.Ordinals();
        TypeName := Names.Get(Ordinals.IndexOf(MessageType.AsInteger()));
        Parts := TypeName.Split('.');
        Kind := Parts.Get(2);
        Operation := Parts.Get(3);
        Commit();
        Dispatch.Execute(TempArgument, Kind, Operation);
        Response := TempArgument.GetResponseJson();
    end;
    /// <summary>Executes the native component inside the caller's transaction without a Commit.</summary>
    procedure ExecuteNativeInTransaction(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Dispatch: Codeunit "Projects Write ori";
    begin
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument."Omit Commit" := true;
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Dispatch.Execute(TempArgument, 'Project', 'Create');
        Response := TempArgument.GetResponseJson();
    end;

    /// <summary>Sends a request through Foundation's public dispatcher and returns the serialized answer (#275).</summary>
    /// <param name="MessageType">The message type to call.</param>
    /// <param name="Request">The data object to send.</param>
    procedure DispatchPublic(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Runner: Codeunit "Projects Test Library ori";
    begin
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Commit();
        Runner.Run(TempArgument);
        Response := TempArgument.GetResponseJson();
    end;

    /// <summary>
    /// Leaves out one required field and then sends it with the wrong JSON type, in 1033 and 1039 (#275).
    /// Each answer must name the exact correction, and no project or time sheet data may change.
    /// </summary>
    /// <param name="MessageType">The message type to call.</param>
    /// <param name="ValidRequest">A request with valid values for every required field.</param>
    /// <param name="FieldName">The required field to leave out and to send with the wrong type.</param>
    /// <param name="MaxLength">The declared maximum length, or 0 for the integer lineNo.</param>
    procedure AssertRequiredFieldGuidance(MessageType: Enum "Message Type ori"; ValidRequest: JsonObject; FieldName: Text; MaxLength: Integer)
    var
        Request: JsonObject;
        LanguageId: Integer;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in RefusalLanguages() do begin
            GlobalLanguage(LanguageId);
            Request := ValidRequest.Clone().AsObject();
            Request.Remove(FieldName);
            AssertFieldRefusal(MessageType, Request, 'MissingParameter', FieldName, MissingNextStep(FieldName, MaxLength));
            // Boolean true for a text field, and the JSON string "10000" for the integer lineNo.
            if MaxLength = 0 then
                Request.Add(FieldName, '10000')
            else
                Request.Add(FieldName, true);
            AssertFieldRefusal(MessageType, Request, 'InvalidParameterFormat', FieldName, WrongTypeNextStep(FieldName, MaxLength));
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>Returns the languages every refusal text is checked in.</summary>
    procedure RefusalLanguages() Languages: List of [Integer]
    begin
        Languages.Add(1033);
        Languages.Add(1039);
    end;

    /// <summary>Returns the nextStep a missing required field must give in the session language.</summary>
    procedure MissingNextStep(Path: Text; MaxLength: Integer): Text
    begin
        exit(LocalizedText(
            'Add ' + Path + ' to data. The value must be: ' + RequiredValueText(MaxLength) + '.',
            'Bættu ' + Path + ' við data. Gildið á að vera: ' + RequiredValueText(MaxLength) + '.'));
    end;

    /// <summary>Returns the nextStep a required field with the wrong JSON type must give in the session language.</summary>
    procedure WrongTypeNextStep(Path: Text; MaxLength: Integer): Text
    begin
        exit(LocalizedText(
            'Correct ' + Path + '. The value must be: ' + RequiredValueText(MaxLength) + '.',
            'Leiðréttu ' + Path + '. Gildið á að vera: ' + RequiredValueText(MaxLength) + '.'));
    end;

    local procedure RequiredValueText(MaxLength: Integer): Text
    begin
        if MaxLength = 0 then
            exit(LocalizedText(
                'a whole JSON number from 1 to 2147483647, without quotation marks',
                'heil JSON-tala frá 1 til 2147483647, án gæsalappa'));
        exit(LocalizedText(
            'a JSON string that is not empty and has at most ' + Format(MaxLength) + ' characters',
            'JSON-strengur sem er ekki tómur og er að hámarki ' + Format(MaxLength) + ' stafir'));
    end;

    local procedure AssertFieldRefusal(MessageType: Enum "Message Type ori"; Request: JsonObject; ExpectedCode: Text; FieldName: Text; ExpectedNextStep: Text)
    var
        Assert: Codeunit "Library Assert";
        Response: JsonObject;
        Before: Text;
        Context: Text;
    begin
        Before := BusinessSnapshot();
        Response := DispatchPublic(MessageType, Request);
        Context := ' ' + Format(MessageType) + ' ' + Format(GlobalLanguage()) + ': ' + Format(Response);
        Assert.AreEqual('Error', Response.GetText('status'), 'The request must be refused.' + Context);
        Assert.AreEqual(ExpectedCode, Response.GetText('code'), 'The stable code must stay.' + Context);
        Assert.AreEqual(FieldName, Response.GetText('parameter'), 'The refusal must name the field.' + Context);
        Assert.IsTrue(Response.Contains('nextStep'), 'The refusal must have a nextStep.' + Context);
        Assert.AreEqual(ExpectedNextStep, Response.GetText('nextStep'), 'The nextStep must name the correction.' + Context);
        Assert.IsTrue(Response.Contains('hint'), 'The help hint must stay.' + Context);
        Assert.IsFalse(Response.Contains('errors'), 'One error stays flattened at the top level.' + Context);
        Assert.IsTrue(Before = BusinessSnapshot(), 'A refused request must not change business data.' + Context);
    end;

    /// <summary>Returns the keys and values of project, time sheet and journal data, ledger and register counts, and number series state (#275).</summary>
    procedure BusinessSnapshot(): Text
    var
        Result: TextBuilder;
    begin
        AddTableValues(Result, Database::Job);
        AddTableValues(Result, Database::"Job Task");
        AddTableValues(Result, Database::"Job Planning Line");
        AddTableValues(Result, Database::"Time Sheet Header");
        AddTableValues(Result, Database::"Time Sheet Line");
        AddTableValues(Result, Database::"Time Sheet Detail");
        AddTableValues(Result, Database::"Job Journal Line");
        AddTableValues(Result, Database::"No. Series Line");
        AddTableValues(Result, Database::"Job Usage Link");
        AddTableCount(Result, Database::"Job WIP Entry");
        AddTableCount(Result, Database::"Job WIP G/L Entry");
        AddTableCount(Result, Database::"Job Ledger Entry");
        AddTableCount(Result, Database::"Res. Ledger Entry");
        AddTableCount(Result, Database::"G/L Entry");
        AddTableCount(Result, Database::"Job Register");
        AddTableCount(Result, Database::"Resource Register");
        AddTableCount(Result, Database::"G/L Register");
        exit(Result.ToText());
    end;

    local procedure AddTableCount(var Result: TextBuilder; TableNo: Integer)
    var
        SourceRef: RecordRef;
    begin
        SourceRef.Open(TableNo);
        Result.AppendLine(SourceRef.Name() + ' ' + Format(SourceRef.Count(), 0, 9));
        SourceRef.Close();
    end;

    local procedure AddTableValues(var Result: TextBuilder; TableNo: Integer)
    var
        SourceRef: RecordRef;
        SourceField: FieldRef;
        Index: Integer;
    begin
        AddTableCount(Result, TableNo);
        SourceRef.Open(TableNo);
        if SourceRef.FindSet() then
            repeat
                for Index := 1 to SourceRef.FieldCount() do begin
                    SourceField := SourceRef.FieldIndex(Index);
                    if (SourceField.Class() = FieldClass::Normal) and (SourceField.Type() <> FieldType::Blob) then
                        Result.Append(Format(SourceField.Value(), 0, 9) + '|');
                end;
                Result.AppendLine();
            until SourceRef.Next() = 0;
        SourceRef.Close();
    end;

    /// <summary>Creates a project with task X100 and text planning line 10000, which refused requests must leave unchanged (#275).</summary>
    /// <returns>The project number.</returns>
    procedure NewSentinelProject(): Text
    var
        Request: JsonObject;
        TaskRequest: JsonObject;
        PlanRequest: JsonObject;
        Tasks: JsonArray;
        PlanningLines: JsonArray;
    begin
        Request := NewProjectRequest();
        PlanRequest.Add('lineNo', 10000);
        PlanRequest.Add('type', 'Text');
        PlanRequest.Add('description', 'X Sentinel line');
        PlanningLines.Add(PlanRequest);
        TaskRequest.Add('taskNo', 'X100');
        TaskRequest.Add('description', 'X Sentinel task');
        TaskRequest.Add('planningLines', PlanningLines);
        Tasks.Add(TaskRequest);
        Request.Add('tasks', Tasks);
        AssertStatus(ExecuteNative("Message Type ori"::"Projects.Project.Create", Request), 'Success');
        exit(Request.GetText('projectNo'));
    end;

    /// <summary>Requires the expected status from the actual JSON response.</summary>
    procedure AssertStatus(Response: JsonObject; Expected: Text)
    var
        Assert: Codeunit "Library Assert";
    begin
        Assert.AreEqual(Expected, Response.GetText('status'), 'Unexpected native component response: ' + Format(Response));
    end;

    /// <summary>Sends a request through the licensed dispatcher in one language and puts the session language back (#272).</summary>
    procedure DispatchInLanguage(LanguageId: Integer; MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        OldLanguage: Integer;
    begin
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument.Type := MessageType;
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Commit();
        OldLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Codeunit.Run(Codeunit::"Projects Test Library ori", TempArgument);
        GlobalLanguage(OldLanguage);
        Response := TempArgument.GetResponseJson();
    end;

    /// <summary>Reads the errors help chapter of one message type in one language (#272).</summary>
    procedure ErrorHelp(LanguageId: Integer; MessageType: Enum "Message Type ori") Errors: JsonArray
    var
        Contract: Interface "Msg Contract ori";
        OldLanguage: Integer;
    begin
        OldLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Contract := MessageType;
        Contract.GetErrors(Errors);
        GlobalLanguage(OldLanguage);
    end;

    /// <summary>Counts the help entries of one error code and returns the words of their condition and fix (#272).</summary>
    procedure ErrorHelpWords(Errors: JsonArray; ErrorCode: Enum "Bifrost Error Code ori"; var Words: List of [Text]) Found: Integer
    var
        Entry: JsonToken;
        Word: Text;
    begin
        Clear(Words);
        foreach Entry in Errors do
            if Entry.AsObject().GetText('code') = ErrorCodeName(ErrorCode) then begin
                Found += 1;
                foreach Word in (Entry.AsObject().GetText('when') + ' ' + Entry.AsObject().GetText('fix')).Split(' ', ',', ';', ':', '(', ')') do
                    Words.Add(Word.TrimEnd('.'));
            end;
    end;

    /// <summary>Requires the same refusal in 1033 and 1039, and one help entry for its code that names the returned key (#272).</summary>
    /// <param name="ExpectedKey">The parameter at fault, or for PreconditionFailed the message type in nextStep.</param>
    procedure AssertDocumentedRefusal(MessageType: Enum "Message Type ori"; Request: JsonObject; ErrorCode: Enum "Bifrost Error Code ori"; ExpectedKey: Text)
    var
        Assert: Codeunit "Library Assert";
        Response: JsonObject;
        Words: List of [Text];
        Messages: List of [Text];
        Context: Text;
        LanguageId: Integer;
    begin
        foreach LanguageId in SupportedLanguages() do begin
            Response := DispatchInLanguage(LanguageId, MessageType, Request);
            Context := StrSubstNo(RefusalContextTok, MessageType, LanguageId, Response);
            AssertStatus(Response, 'Error');
            Assert.AreEqual(ErrorCodeName(ErrorCode), Response.GetText('code'), 'Refusal code: ' + Context);
            case ErrorCode of
                ErrorCode::BusinessCentralError:
                    ; // Native refusal: Business Central names the record, not the request key.
                ErrorCode::PreconditionFailed:
                    Assert.AreEqual(ExpectedKey, Response.GetText('nextStep'), 'Recovery step: ' + Context);
                else
                    Assert.AreEqual(ExpectedKey, Response.GetText('parameter'), 'Refused parameter: ' + Context);
            end;
            Assert.AreEqual(1, ErrorHelpWords(ErrorHelp(LanguageId, MessageType), ErrorCode, Words), 'The help lists the code once: ' + Context);
            Assert.IsTrue(Words.Contains(ExpectedKey), 'The help entry names ' + ExpectedKey + ': ' + Context);
            Messages.Add(Response.GetText('error'));
        end;
        if ErrorCode <> ErrorCode::BusinessCentralError then
            Assert.AreNotEqual(Messages.Get(1), Messages.Get(2), 'The refusal text is localized: ' + Context);
    end;

    /// <summary>Requires the exact RecordNotFound refusal for one request key in 1033 and 1039, and unchanged business data (#280).</summary>
    /// <param name="MessageType">The message type to call.</param>
    /// <param name="Request">The request with one or more unknown numbers.</param>
    /// <param name="ParameterName">The first key at fault: projectNo, taskNo, entryNo or lineNo.</param>
    /// <param name="ReceivedNo">The number sent in that key.</param>
    procedure AssertUnknownRecord(MessageType: Enum "Message Type ori"; Request: JsonObject; ParameterName: Text; ReceivedNo: Text)
    begin
        case ParameterName of
            'projectNo':
                AssertExactRefusal(MessageType, Request, "Bifrost Error Code ori"::RecordNotFound, ParameterName, ReceivedNo,
                    'The project does not exist.', 'Verkefnið er ekki til.',
                    'Send the number of an existing project in projectNo.', 'Sendu í projectNo númer verkefnis sem er til.');
            'taskNo':
                AssertExactRefusal(MessageType, Request, "Bifrost Error Code ori"::RecordNotFound, ParameterName, ReceivedNo,
                    'The task does not exist in the project.', 'Verkhlutinn er ekki til í verkefninu.',
                    'Send the number of a task of that project in taskNo.', 'Sendu í taskNo númer verkhluta í verkefninu.');
            'entryNo':
                AssertExactRefusal(MessageType, Request, "Bifrost Error Code ori"::RecordNotFound, ParameterName, ReceivedNo,
                    'The usage entry does not exist.', 'Notkunarfærslan er ekki til.',
                    'Send the number of a usage entry of the project in entryNo.', 'Sendu í entryNo númer notkunarfærslu verkefnisins.');
            'lineNo':
                AssertExactRefusal(MessageType, Request, "Bifrost Error Code ori"::RecordNotFound, ParameterName, ReceivedNo,
                    'The planning line does not exist in the task.', 'Áætlunarlínan er ekki til í verkhlutanum.',
                    'Send the number of a planning line of that task in lineNo.', 'Sendu í lineNo númer áætlunarlínu í verkhlutanum.');
            else
                Error(UnknownKeyErr, ParameterName);
        end;
    end;

    /// <summary>Requires the exact code, parameter, received value and texts of a refusal in 1033 and 1039, and unchanged business data (#280).</summary>
    procedure AssertExactRefusal(MessageType: Enum "Message Type ori"; Request: JsonObject; ErrorCode: Enum "Bifrost Error Code ori"; ParameterName: Text; ReceivedValue: Text; EnglishError: Text; IcelandicError: Text; EnglishNextStep: Text; IcelandicNextStep: Text)
    var
        Assert: Codeunit "Library Assert";
        Response: JsonObject;
        Before: Text;
        Context: Text;
        ReceivedText: Text;
        LanguageId: Integer;
    begin
        foreach LanguageId in SupportedLanguages() do begin
            Before := BusinessSnapshot();
            Response := DispatchInLanguage(LanguageId, MessageType, Request);
            Context := StrSubstNo(RefusalContextTok, MessageType, LanguageId, Response);
            AssertStatus(Response, 'Error');
            Assert.AreEqual(ErrorCodeName(ErrorCode), Response.GetText('code'), 'Refusal code: ' + Context);
            Assert.AreEqual(ParameterName, Response.GetText('parameter'), 'Refused parameter: ' + Context);
            Clear(ReceivedText);
            if Response.Contains('received') then
                ReceivedText := Response.GetText('received');
            Assert.AreEqual(ReceivedValue, ReceivedText, 'Received value: ' + Context);
            if LanguageId = 1039 then begin
                Assert.AreEqual(IcelandicError, Response.GetText('error'), 'Icelandic error: ' + Context);
                Assert.AreEqual(IcelandicNextStep, Response.GetText('nextStep'), 'Icelandic next step: ' + Context);
            end else begin
                Assert.AreEqual(EnglishError, Response.GetText('error'), 'English error: ' + Context);
                Assert.AreEqual(EnglishNextStep, Response.GetText('nextStep'), 'English next step: ' + Context);
            end;
            Assert.IsTrue(Before = BusinessSnapshot(), 'A refused request must not change business data: ' + Context);
        end;
    end;

    /// <summary>The two languages every refusal and help test covers.</summary>
    procedure SupportedLanguages() LanguageIds: List of [Integer]
    begin
        LanguageIds.Add(1033);
        LanguageIds.Add(1039);
    end;

    local procedure ErrorCodeName(ErrorCode: Enum "Bifrost Error Code ori"): Text
    begin
        exit(ErrorCode.Names().Get(ErrorCode.Ordinals().IndexOf(ErrorCode.AsInteger())));
    end;

    /// <summary>Creates every business master used by a planning-line test; no demo item/resource/account is reused.</summary>
    procedure SeedPlanningMaster(CustomerNo: Code[20]; Kind: Text): Code[20]
    var
        Customer: Record Customer;
        GenBusGroup: Record "Gen. Business Posting Group";
        GenProdGroup: Record "Gen. Product Posting Group";
        PostingSetup: Record "General Posting Setup";
        UnitOfMeasure: Record "Unit of Measure";
        Item: Record Item;
        ItemUnit: Record "Item Unit of Measure";
        Resource: Record Resource;
        ResourceUnit: Record "Resource Unit of Measure";
        Account: Record "G/L Account";
        CodeValue: Code[20];
    begin
        CodeValue := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(CodeValue));
        GenBusGroup.Init();
        GenBusGroup.Code := CodeValue;
        GenBusGroup.Description := 'X Projects native test';
        GenBusGroup.Insert(true);
        GenProdGroup.Init();
        GenProdGroup.Code := CodeValue;
        GenProdGroup.Description := 'X Projects native test';
        GenProdGroup.Insert(true);
        PostingSetup.Init();
        PostingSetup."Gen. Bus. Posting Group" := CodeValue;
        PostingSetup."Gen. Prod. Posting Group" := CodeValue;
        PostingSetup.Insert(true);
        Customer.Get(CustomerNo);
        Customer.Validate("Gen. Bus. Posting Group", CodeValue);
        Customer.Modify(true);
        UnitOfMeasure.Init();
        UnitOfMeasure.Code := CopyStr(CodeValue, 1, MaxStrLen(UnitOfMeasure.Code));
        UnitOfMeasure.Description := 'X Projects unit';
        UnitOfMeasure.Insert(true);
        case Kind of
            'Item':
                begin
                    Item.Init();
                    Item."No." := CodeValue;
                    Item.Description := 'X Projects item';
                    Item.Type := Item.Type::"Non-Inventory";
                    Item."Gen. Prod. Posting Group" := CodeValue;
                    Item."Base Unit of Measure" := UnitOfMeasure.Code;
                    Item.Insert(true);
                    ItemUnit.Init();
                    ItemUnit."Item No." := Item."No.";
                    ItemUnit.Code := UnitOfMeasure.Code;
                    ItemUnit."Qty. per Unit of Measure" := 1;
                    ItemUnit.Insert(true);
                end;
            'Resource':
                begin
                    Resource.Init();
                    Resource."No." := CodeValue;
                    Resource.Name := 'X Projects resource';
                    Resource."Gen. Prod. Posting Group" := CodeValue;
                    Resource."Base Unit of Measure" := UnitOfMeasure.Code;
                    Resource.Insert(true);
                    ResourceUnit.Init();
                    ResourceUnit."Resource No." := Resource."No.";
                    ResourceUnit.Code := UnitOfMeasure.Code;
                    ResourceUnit."Qty. per Unit of Measure" := 1;
                    ResourceUnit.Insert(true);
                end;
            'G/L Account':
                begin
                    Account.Init();
                    Account."No." := CodeValue;
                    Account.Name := 'X Projects account';
                    Account."Account Type" := Account."Account Type"::Posting;
                    Account."Direct Posting" := true;
                    Account."Gen. Bus. Posting Group" := CodeValue;
                    Account."Gen. Prod. Posting Group" := CodeValue;
                    Account.Insert(true);
                end;
        end;
        exit(CodeValue);
    end;

    /// <summary>Creates a project and posting task, then returns a complete self-seeded planning-line request.</summary>
    procedure NewPlanningRequest(Kind: Text) PlanningRequest: JsonObject
    var
        ProjectRequest: JsonObject;
        TaskRequest: JsonObject;
        MasterNo: Code[20];
    begin
        ProjectRequest := NewProjectRequest();
        MasterNo := SeedPlanningMaster(CopyStr(ProjectRequest.GetText('billToCustomerNo'), 1, 20), Kind);
        AssertStatus(ExecuteNative("Message Type ori"::"Projects.Project.Create", ProjectRequest), 'Success');
        TaskRequest.Add('projectNo', ProjectRequest.GetText('projectNo'));
        TaskRequest.Add('taskNo', 'X100');
        AssertStatus(ExecuteNative("Message Type ori"::"Projects.Task.Create", TaskRequest), 'Success');
        PlanningRequest.Add('projectNo', ProjectRequest.GetText('projectNo'));
        PlanningRequest.Add('taskNo', 'X100');
        PlanningRequest.Add('lineNo', 10000);
        PlanningRequest.Add('type', Kind);
        PlanningRequest.Add('no', MasterNo);
        PlanningRequest.Add('lineType', 'Both Budget and Billable');
        PlanningRequest.Add('planningDate', '2026-10-16');
        PlanningRequest.Add('quantity', 3);
        PlanningRequest.Add('unitCost', 7);
        PlanningRequest.Add('unitPrice', 11);
    end;

    /// <summary>Creates isolated economic WIP data with owned posting accounts and required dimensions; never changes licence state.</summary>
    procedure NewEconomicWIPRequest() Request: JsonObject
    begin
        Request := NewEconomicWIPRequest(true);
    end;

    /// <summary>Creates isolated economic WIP data. The prompt flag is false for non-test callers that cannot answer the native dimension confirmation.</summary>
    procedure NewEconomicWIPRequest(ExpectDimensionPrompt: Boolean) Request: JsonObject
    var
        Project: Record Job;
        Task: Record "Job Task";
        Method: Record "Job WIP Method";
        Group: Record "Job Posting Group";
        Ledger: Record "Job Ledger Entry";
        Account: Record "G/L Account";
        Account2: Record "G/L Account";
        GLSetup: Record "General Ledger Setup";
        ProjectRequest: JsonObject;
        TaskRequest: JsonObject;
        CodeValue: Code[20];
    begin
        ProjectRequest := NewProjectRequest();
        AssertStatus(ExecuteNative("Message Type ori"::"Projects.Project.Create", ProjectRequest), 'Success');
        CodeValue := CopyStr(ProjectRequest.GetText('projectNo'), 1, 20);
        Method.Code := CodeValue;
        Method.Description := 'X native economic WIP';
        Method.Valid := true;
        Method."Recognized Costs" := Method."Recognized Costs"::"Usage (Total Cost)";
        Method."Recognized Sales" := Method."Recognized Sales"::"Usage (Total Price)";
        Method.Insert(true);
        Account."No." := CodeValue;
        Account.Name := 'X WIP expense';
        Account.Insert(true);
        Account2."No." := CopyStr('Y' + CodeValue, 1, 20);
        Account2.Name := 'X WIP balance';
        Account2.Insert(true);
        Group.Code := CodeValue;
        Group."WIP Costs Account" := Account2."No.";
        Group."WIP Accrued Costs Account" := Account2."No.";
        Group."Job Costs Applied Account" := Account."No.";
        Group."Job Costs Adjustment Account" := Account."No.";
        // Preserve distinct applied/recognized costs for the report nonzero WIP regression.
        Group."Recognized Costs Account" := Account2."No.";
        Group."Recognized Sales Account" := Account."No.";
        Group."Job Sales Applied Account" := Account."No.";
        Group."Job Sales Adjustment Account" := Account."No.";
        Group."WIP Accrued Sales Account" := Account2."No.";
        Group."WIP Invoiced Sales Account" := Account2."No.";
        Group.Insert(true);
        Project.Get(CodeValue);
        Project.Validate("WIP Method", Method.Code);
        Project.Validate("Job Posting Group", Group.Code);
        Project."WIP Posting Method" := Project."WIP Posting Method"::"Per Job";
        Project.Modify(true);
        TaskRequest.Add('projectNo', CodeValue);
        TaskRequest.Add('taskNo', 'X100');
        AssertStatus(ExecuteNative("Message Type ori"::"Projects.Task.Create", TaskRequest), 'Success');
        Task.Get(CodeValue, 'X100');
        Task."WIP-Total" := Task."WIP-Total"::Total;
        Task.Modify(true);
        SeedRequiredDimensions(CodeValue, 'X100', ExpectDimensionPrompt);
        if Ledger.FindLast() then;
        Ledger."Entry No." += 1;
        Ledger.Init();
        Ledger."Job No." := CodeValue;
        Ledger."Job Task No." := 'X100';
        Ledger."Entry Type" := Ledger."Entry Type"::Usage;
        Ledger.Type := Ledger.Type::Resource;
        Ledger."Posting Date" := DMY2Date(16, 10, 2026);
        Ledger.Quantity := 3;
        Ledger."Total Cost (LCY)" := 21;
        Ledger."Total Price (LCY)" := 42;
        Ledger.Insert(true);
        GLSetup.Get();
        GLSetup."Allow Posting From" := DMY2Date(1, 1, 2026);
        GLSetup."Allow Posting To" := DMY2Date(31, 12, 2026);
        GLSetup.Modify(true);
        Request.Add('projectNo', CodeValue);
        Request.Add('postingDate', '2026-10-16');
        Request.Add('documentNo', CodeValue);
    end;

    /// <summary>Removes blank-number Job dimensions created by this library and commits that delete.</summary>
    procedure RemoveOwnedWIPDimensions()
    begin
        if DeleteOwnedWIPDimensions() then
            Commit();
    end;

    local procedure SeedRequiredDimensions(ProjectNo: Code[20]; TaskNo: Code[20]; ExpectDimensionPrompt: Boolean)
    var
        Required: Record "Default Dimension";
        OwnedDefault: Record "Default Dimension";
        Value: Record "Dimension Value";
        TaskDimension: Record "Job Task Dimension";
    begin
        // Respect native mandatory-dimension setup without borrowing demo values or weakening its rules.
        Required.SetRange("Table ID", Database::Job);
        Required.SetRange("No.", '');
        EnsureOwnedJobDimension(ProjectNo, ExpectDimensionPrompt);
        if Required.FindSet() then
            repeat
                if Required."Value Posting" in [Required."Value Posting"::"Code Mandatory", Required."Value Posting"::"Same Code"] then begin
                    if not Value.Get(Required."Dimension Code", ProjectNo) then begin
                        Value.Init();
                        Value.Validate("Dimension Code", Required."Dimension Code");
                        Value.Validate(Code, ProjectNo);
                        Value.Name := 'X owned WIP posting dimension';
                        Value.Insert(true);
                    end;
                    // Configure this owned test company's native constraint with self-created values.
                    // Keep Same Code / Code Mandatory unchanged, and narrow an existing allowed filter to this exact value.
                    if Required."Value Posting" = Required."Value Posting"::"Same Code" then
                        Required.Validate("Dimension Value Code", Value.Code);
                    if Required."Allowed Values Filter" <> '' then
                        Required.Validate("Allowed Values Filter", Value.Code);
                    Required.Modify(true);
                    OwnedDefault.Init();
                    OwnedDefault.Validate("Table ID", Database::Job);
                    OwnedDefault.Validate("No.", ProjectNo);
                    OwnedDefault.Validate("Dimension Code", Required."Dimension Code");
                    OwnedDefault.Validate("Dimension Value Code", Value.Code);
                    OwnedDefault.Validate("Value Posting", Required."Value Posting");
                    OwnedDefault.Insert(true);
                    if TaskDimension.Get(ProjectNo, TaskNo, Required."Dimension Code") then begin
                        TaskDimension.Validate("Dimension Value Code", Value.Code);
                        TaskDimension.Modify(true);
                    end else begin
                        TaskDimension.Init();
                        TaskDimension.Validate("Job No.", ProjectNo);
                        TaskDimension.Validate("Job Task No.", TaskNo);
                        TaskDimension.Validate("Dimension Code", Required."Dimension Code");
                        TaskDimension.Validate("Dimension Value Code", Value.Code);
                        TaskDimension.Insert(true);
                    end;
                end;
            until Required.Next() = 0;
    end;

    local procedure EnsureOwnedJobDimension(ProjectNo: Code[20]; ExpectDimensionPrompt: Boolean)
    var
        Required: Record "Default Dimension";
        Dimension: Record Dimension;
        Value: Record "Dimension Value";
        DimCode: Code[20];
        ValueCode: Code[20];
    begin
        // Companies that already enforce a blank-number Job dimension keep that rule. This only fills the gap.
        Required.SetRange("Table ID", Database::Job);
        Required.SetRange("No.", '');
        Required.SetFilter("Value Posting", '%1|%2', Required."Value Posting"::"Code Mandatory", Required."Value Posting"::"Same Code");
        if not Required.IsEmpty() then
            exit;
        DimCode := CopyStr('XWIP' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(DimCode));
        Dimension.Init();
        Dimension.Validate(Code, DimCode);
        Dimension.Name := 'X owned WIP dimension';
        Dimension.Insert(true);
        ValueCode := ProjectNo;
        if ExpectDimensionPrompt then
            ValueCode := 'XSEED';
        Value.Init();
        Value.Validate("Dimension Code", DimCode);
        Value.Validate(Code, ValueCode);
        Value.Name := 'X owned WIP posting dimension';
        Value.Insert(true);
        Required.Init();
        Required.Validate("Table ID", Database::Job);
        Required.Validate("No.", '');
        Required.Validate("Dimension Code", DimCode);
        Required.Validate("Value Posting", Required."Value Posting"::"Code Mandatory");
        Required.Insert(true);
        Required.Validate("Allowed Values Filter", ValueCode);
        Required.Modify(true);
    end;

    local procedure DeleteOwnedWIPDimensions(): Boolean
    var
        Dimension: Record Dimension;
        DefaultDimension: Record "Default Dimension";
        DimValuePerAccount: Record "Dim. Value per Account";
        TaskDimension: Record "Job Task Dimension";
        Removed: Boolean;
    begin
        Dimension.SetFilter(Code, 'XWIP*');
        if Dimension.FindSet() then
            repeat
                TaskDimension.SetRange("Dimension Code", Dimension.Code);
                if not TaskDimension.IsEmpty() then
                    TaskDimension.DeleteAll(true);
                DimValuePerAccount.SetRange("Dimension Code", Dimension.Code);
                if not DimValuePerAccount.IsEmpty() then
                    DimValuePerAccount.DeleteAll(true);
                DefaultDimension.SetRange("Dimension Code", Dimension.Code);
                if not DefaultDimension.IsEmpty() then begin
                    // OnDelete asks UpdateJobTaskDim to confirm "You have changed a dimension".
                    // Job tasks still exist, so the question is conditional. A handler that is
                    // not invoked fails the test runner, and a caller without one fails when
                    // the question appears. Task dimensions are already removed above.
                    DefaultDimension.DeleteAll(false);
                    Removed := true;
                end;
                // Posted WIP keeps the dimension value in a dimension set, so the value and dimension stay.
            until Dimension.Next() = 0;
        exit(Removed);
    end;

    /// <summary>
    /// Calls the type in 1033 and 1039 and compares each answer with the help (#283): the returned refusal code,
    /// or, with an empty ExpectedCode, every top-level field of the success answer.
    /// </summary>
    procedure AssertCallInHelp(MessageType: Enum "Message Type ori"; Request: JsonObject; ExpectedCode: Text)
    var
        LanguageId: Integer;
    begin
        foreach LanguageId in SupportedLanguages() do
            AssertAnswerInHelp(MessageType, DispatchInLanguage(LanguageId, MessageType, Request.Clone().AsObject()), ExpectedCode);
    end;

    /// <summary>Compares one answer with the help of its type (#283). Fields that Foundation adds to every answer are not compared.</summary>
    procedure AssertAnswerInHelp(MessageType: Enum "Message Type ori"; Response: JsonObject; ExpectedCode: Text)
    var
        Assert: Codeunit "Library Assert";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Served: JsonObject;
        Field: JsonToken;
        Entry: JsonToken;
        Documented: List of [Text];
        FieldName: Text;
        Context: Text;
        Found: Integer;
    begin
        Context := StrSubstNo(RefusalContextTok, MessageType, GlobalLanguage(), Response);
        if ExpectedCode = '' then begin
            if Response.Contains('status') then
                Assert.AreNotEqual('Error', Response.GetText('status'), 'Success answer: ' + Context);
            // The served help: Foundation adds its own descriptors to the chapter the app declares.
            Assert.IsTrue(ContractMgt.GetContract(MessageType, Served), 'Help contract: ' + Context);
            foreach Field in Served.GetObject('response').GetArray('fields') do
                Documented.Add(Field.AsObject().GetText('name'));
            foreach FieldName in Response.Keys() do
                if FieldName <> 'warnings' then
                    Assert.IsTrue(Documented.Contains(FieldName), 'The help lists the field ' + FieldName + ': ' + Context);
            exit;
        end;
        AssertStatus(Response, 'Error');
        Assert.AreEqual(ExpectedCode, Response.GetText('code'), 'Refusal code: ' + Context);
        foreach Entry in ErrorHelp(1033, MessageType) do
            if Entry.AsObject().GetText('code') = ExpectedCode then
                Found += 1;
        Assert.AreEqual(1, Found, 'The help lists the code once: ' + Context);
    end;

    /// <summary>Requires each code once in the errors chapter and the same English entries in 1033 and 1039 (#283).</summary>
    procedure AssertErrorHelpOncePerCode(MessageType: Enum "Message Type ori")
    var
        Assert: Codeunit "Library Assert";
        English: JsonArray;
        Icelandic: JsonArray;
        Entry: JsonToken;
        Codes: List of [Text];
        EnglishText: Text;
        IcelandicText: Text;
    begin
        English := ErrorHelp(1033, MessageType);
        Icelandic := ErrorHelp(1039, MessageType);
        English.WriteTo(EnglishText);
        Icelandic.WriteTo(IcelandicText);
        Assert.AreEqual(EnglishText, IcelandicText, 'The errors chapter is English in every language: ' + Format(MessageType));
        foreach Entry in English do begin
            Assert.IsFalse(Codes.Contains(Entry.AsObject().GetText('code')), 'Code listed twice: ' + Format(MessageType) + ' ' + Entry.AsObject().GetText('code'));
            Codes.Add(Entry.AsObject().GetText('code'));
        end;
    end;

    /// <summary>True when the errors chapter lists the code.</summary>
    procedure HelpListsCode(MessageType: Enum "Message Type ori"; ErrorCode: Text): Boolean
    var
        Entry: JsonToken;
    begin
        foreach Entry in ErrorHelp(1033, MessageType) do
            if Entry.AsObject().GetText('code') = ErrorCode then
                exit(true);
    end;

    /// <summary>Turns on Projects and every domain, so that the domain gate cannot hide a permission refusal (#279).</summary>
    procedure EnableAllDomains()
    var
        Setup: Record "Projects Setup ori";
    begin
        Setup.InsertIfNotExists();
        Setup.Get();
        Setup.Enabled := true;
        Setup.SetAllDomains(true);
        Setup.Modify(true);
    end;

    /// <summary>Sends a request through the public dispatcher in the current session language (#279).</summary>
    procedure SendPublic(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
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
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', 'XPROJECTS279', 'application/json', RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    /// <summary>Sends a request through the public dispatcher in one language and puts the session language back (#279).</summary>
    procedure SendPublicInLanguage(LanguageId: Integer; MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Response := SendPublic(MessageType, Request);
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>
    /// Requires a localized PermissionDenied refusal that holds no business data and changed nothing (#279).
    /// </summary>
    /// <param name="Index">Position of the language in RefusalLanguages.</param>
    /// <param name="Texts">Error text in 1033 and 1039, then next step in 1033 and 1039. An empty next step is not asserted.</param>
    /// <param name="SeededNumbers">Numbers of the seeded records, which the refusal must not show.</param>
    /// <param name="Before">RightsSnapshot taken before the request.</param>
    procedure AssertRightRefusal(Response: JsonObject; Index: Integer; Texts: List of [Text]; SeededNumbers: List of [Text]; Before: Text)
    var
        Assert: Codeunit "Library Assert";
        Token: JsonToken;
        ResponseText: Text;
        FieldName: Text;
        SeededNumber: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.AreEqual('PermissionDenied', Response.GetText('code'), ResponseText);
        Assert.AreEqual(Texts.Get(Index), Response.GetText('error'), ResponseText);
        if Texts.Get(Index + 2) <> '' then
            Assert.AreEqual(Texts.Get(Index + 2), Response.GetText('nextStep'), ResponseText);
        foreach FieldName in Response.Keys() do begin
            Response.Get(FieldName, Token);
            Assert.IsTrue(Token.IsValue(), 'The refusal must hold envelope fields only: ' + ResponseText);
        end;
        foreach SeededNumber in SeededNumbers do
            Assert.IsFalse(ResponseText.Contains(SeededNumber), 'The refusal must not show ' + SeededNumber + ': ' + ResponseText);
        Assert.AreEqual(Before, RightsSnapshot(), 'A refused request must change nothing: ' + ResponseText);
    end;

    /// <summary>Row count and highest row version of every table the refused operations can write (#279).</summary>
    procedure RightsSnapshot(): Text
    var
        Result: TextBuilder;
    begin
        AddTableVersion(Result, Database::"TS Usage Line ori");
        AddTableVersion(Result, Database::"Proj. Field Visit ori");
        AddTableVersion(Result, Database::"Time Sheet Header");
        AddTableVersion(Result, Database::"Time Sheet Line");
        AddTableVersion(Result, Database::"Time Sheet Detail");
        AddTableVersion(Result, Database::Job);
        AddTableVersion(Result, Database::"Job WIP Entry");
        AddTableVersion(Result, Database::"Job WIP G/L Entry");
        AddTableVersion(Result, Database::"Job Ledger Entry");
        AddTableVersion(Result, Database::"G/L Entry");
        exit(Result.ToText());
    end;

    local procedure AddTableVersion(var Result: TextBuilder; TableNo: Integer)
    var
        SourceRef: RecordRef;
        RowVersion: BigInteger;
        Highest: BigInteger;
    begin
        Highest := 0;
        SourceRef.Open(TableNo);
        if SourceRef.FindSet() then
            repeat
                RowVersion := SourceRef.Field(0).Value();
                if RowVersion > Highest then
                    Highest := RowVersion;
            until SourceRef.Next() = 0;
        Result.AppendLine(StrSubstNo(TableVersionTok, TableNo, SourceRef.Count(), Highest));
        SourceRef.Close();
    end;

    /// <summary>#305: a missing key, an unknown key and a wrong JSON type are refused with codes the help lists, in both languages.</summary>
    /// <param name="MessageType">The message type under test; it checks its own keys or writes.</param>
    /// <param name="ValidRequest">A request the type accepts.</param>
    /// <param name="RequiredKey">A required text key of the request; it is sent as an array.</param>
    procedure AssertSharedRefusalsInHelp(MessageType: Enum "Message Type ori"; ValidRequest: JsonObject; RequiredKey: Text)
    var
        Request: JsonObject;
        WrongType: JsonArray;
    begin
        Request := ValidRequest.Clone().AsObject();
        Request.Remove(RequiredKey);
        AssertCallInHelp(MessageType, Request, 'MissingParameter');
        Request := ValidRequest.Clone().AsObject();
        Request.Add('unexpectedKey', 1);
        AssertCallInHelp(MessageType, Request, 'UnknownParameter');
        Request := ValidRequest.Clone().AsObject();
        Request.Replace(RequiredKey, WrongType);
        AssertCallInHelp(MessageType, Request, 'InvalidParameterFormat');
    end;

    /// <summary>#305: the help text of a response field names every key of an entry the call returned.</summary>
    /// <param name="MessageType">The message type under test.</param>
    /// <param name="FieldName">The top-level response field that holds the entry.</param>
    /// <param name="ReturnedEntry">One returned entry.</param>
    procedure AssertKeysInFieldText(MessageType: Enum "Message Type ori"; FieldName: Text; ReturnedEntry: JsonObject)
    var
        Assert: Codeunit "Library Assert";
        Contract: Interface "Msg Contract ori";
        Response: JsonObject;
        Field: JsonToken;
        Description: Text;
        KeyName: Text;
    begin
        Contract := MessageType;
        Contract.GetResponse(Response);
        foreach Field in Response.GetArray('fields') do
            if Field.AsObject().GetText('name') = FieldName then
                Description := Field.AsObject().GetText('description');
        foreach KeyName in ReturnedEntry.Keys() do
            Assert.IsTrue(Description.Contains(KeyName), Format(MessageType) + ' describes ' + KeyName + ' in ' + FieldName + ': ' + Description);
    end;

    /// <summary>Returns a copy of the request with one field set to a JSON literal (#296).</summary>
    procedure RequestWith(Request: JsonObject; FieldName: Text; Literal: Text) Result: JsonObject
    var
        Value: JsonToken;
    begin
        Result := RequestWithout(Request, FieldName);
        Value.ReadFrom(Literal);
        Result.Add(FieldName, Value);
    end;

    /// <summary>Returns a copy of the request without one field (#296).</summary>
    procedure RequestWithout(Request: JsonObject; FieldName: Text) Result: JsonObject
    begin
        Result := Request.Clone().AsObject();
        if Result.Contains(FieldName) then
            Result.Remove(FieldName);
    end;

    /// <summary>Sends one successful write in 1033 and another in 1039 and requires every answer field in the help (#296).</summary>
    procedure AssertWritesInHelp(MessageType: Enum "Message Type ori"; English: JsonObject; Icelandic: JsonObject)
    begin
        AssertAnswerInHelp(MessageType, DispatchInLanguage(1033, MessageType, English), '');
        AssertAnswerInHelp(MessageType, DispatchInLanguage(1039, MessageType, Icelandic), '');
    end;

    /// <summary>Sends the call with the root option strict in 1033 and 1039 and requires the refusal in the help (#296).</summary>
    procedure AssertStrictCallInHelp(MessageType: Enum "Message Type ori"; Request: JsonObject; ExpectedCode: Text)
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        RequestText: Text;
        ResponseText: Text;
        Response: JsonObject;
        LanguageId: Integer;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        Request.WriteTo(RequestText);
        foreach LanguageId in SupportedLanguages() do begin
            GlobalLanguage(LanguageId);
            Clear(RequestContent);
            Clear(ResponseContent);
            Clear(Response);
            RequestContent.AddText(RequestText);
            Commit();
            Dispatcher.ExecuteStrict(MessageType, "Message Version ori"::"1.0", '', 'XPROJECTS296', 'application/json', RequestContent, ResponseContent, ContentType, false);
            ResponseContent.GetSubText(ResponseText, 1);
            Response.ReadFrom(ResponseText);
            AssertAnswerInHelp(MessageType, Response, ExpectedCode);
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>Turns Projects off and then only the domains off, and requires each refusal in the help in 1033 and 1039 (#296).</summary>
    /// <param name="MessageType">The message type to call.</param>
    /// <param name="Request">A valid request. Every call is refused, so nothing is written.</param>
    /// <param name="ProjectsOffCode">The refusal code when Projects is off for the company, or empty when the type checks only its domain and still answers.</param>
    procedure AssertGatesInHelp(MessageType: Enum "Message Type ori"; Request: JsonObject; ProjectsOffCode: Text)
    var
        Setup: Record "Projects Setup ori";
    begin
        EnableAllDomains();
        Setup.Get();
        Setup.Enabled := false;
        Setup.Modify(true);
        AssertCallInHelp(MessageType, Request, ProjectsOffCode);
        Setup.Get();
        Setup.Enabled := true;
        Setup.SetAllDomains(false);
        Setup.Modify(true);
        AssertCallInHelp(MessageType, Request, 'PreconditionFailed');
        EnableAllDomains();
    end;

    /// <summary>
    /// Requires a complete help in 1033 and 1039 (#296): every answer field has a description, no two codes share a
    /// condition, each code is listed once in English, and the removed codes stay out.
    /// </summary>
    /// <param name="MessageType">The message type to read.</param>
    /// <param name="RemovedCodes">Comma-separated codes the type never returns.</param>
    procedure AssertHelpComplete(MessageType: Enum "Message Type ori"; RemovedCodes: Text)
    var
        Assert: Codeunit "Library Assert";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Served: JsonObject;
        Entry: JsonToken;
        Conditions: List of [Text];
        Condition: Text;
        RemovedCode: Text;
        LanguageId: Integer;
        PreviousLanguage: Integer;
    begin
        AssertErrorHelpOncePerCode(MessageType);
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in SupportedLanguages() do begin
            GlobalLanguage(LanguageId);
            Clear(Served);
            Assert.IsTrue(ContractMgt.GetContract(MessageType, Served), 'Help contract: ' + Format(MessageType));
            foreach Entry in Served.GetObject('response').GetArray('fields') do
                Assert.AreNotEqual('', Entry.AsObject().GetText('description', true), 'Description of ' + Entry.AsObject().GetText('name') + ': ' + Format(MessageType));
            Clear(Conditions);
            foreach Entry in ErrorHelp(LanguageId, MessageType) do begin
                Condition := Entry.AsObject().GetText('when');
                Assert.AreNotEqual('', Condition, 'Condition of ' + Entry.AsObject().GetText('code') + ': ' + Format(MessageType));
                Assert.IsFalse(Conditions.Contains(Condition), 'Two codes share a condition: ' + Format(MessageType) + ' ' + Condition);
                Conditions.Add(Condition);
            end;
        end;
        GlobalLanguage(PreviousLanguage);
        if RemovedCodes <> '' then
            foreach RemovedCode in RemovedCodes.Split(',') do
                Assert.IsFalse(HelpListsCode(MessageType, RemovedCode), 'The type never returns ' + RemovedCode + ': ' + Format(MessageType));
    end;

    /// <summary>Returns one chapter of the English help as text (#296).</summary>
    procedure HelpChapter(MessageType: Enum "Message Type ori"; Chapter: Text) Result: Text
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Served: JsonObject;
        Value: JsonToken;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        if ContractMgt.GetContract(MessageType, Served) then
            if Served.Get(Chapter, Value) then
                Value.WriteTo(Result);
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>Returns the request data of the first served example, so that a test can put its own record numbers in it (#344).</summary>
    procedure ExampleData(MessageType: Enum "Message Type ori"): JsonObject
    begin
        exit(ServedExample(1033, MessageType).GetObject('request').GetObject('data').Clone().AsObject());
    end;

    /// <summary>
    /// Sends the served example twice in one language (#344): as written, where the invented number must be refused as missing, and with
    /// the record numbers of the test, which must succeed. Records that hold an invented number are removed first. The answer must have the fields and value types of the example answer.
    /// </summary>
    /// <param name="LanguageId">The language of the help and of both calls.</param>
    /// <param name="MessageType">The message type of the example.</param>
    /// <param name="SeededData">ExampleData with the record numbers replaced.</param>
    procedure AssertExampleRuns(LanguageId: Integer; MessageType: Enum "Message Type ori"; SeededData: JsonObject)
    var
        Assert: Codeunit "Library Assert";
        Example: JsonObject;
        Data: JsonObject;
        Response: JsonObject;
        KeyName: Text;
        Context: Text;
    begin
        Example := ServedExample(LanguageId, MessageType);
        Context := StrSubstNo(RefusalContextTok, MessageType, LanguageId, Example);
        Assert.AreNotEqual('', Example.GetText('title'), 'Title: ' + Context);
        Assert.AreEqual(MessageType.Names().Get(MessageType.Ordinals().IndexOf(MessageType.AsInteger())), Example.GetObject('request').GetText('type'), 'Type of the request: ' + Context);
        Data := Example.GetObject('request').GetObject('data');
        Assert.AreEqual(Data.Keys().Count(), SeededData.Keys().Count(), 'The test sends the keys of the example: ' + Context);
        foreach KeyName in Data.Keys() do
            Assert.IsTrue(SeededData.Contains(KeyName), 'The test sends ' + KeyName + ': ' + Context);
        AssertAnswerInHelp(MessageType, Example.GetObject('response'), '');

        RemoveExampleRecords(MessageType, Data);
        Response := DispatchInLanguage(LanguageId, MessageType, Data.Clone().AsObject());
        // Projects.Usage.List answers an unknown time sheet with an empty list; the other types refuse the invented number.
        if MessageType = "Message Type ori"::"Projects.Usage.List" then begin
            AssertStatus(Response, 'Success');
            Assert.AreEqual(0, Response.GetArray('lines').Count(), 'The invented time sheet has no lines: ' + Format(Response) + Context);
        end else begin
            AssertStatus(Response, 'Error');
            Assert.AreEqual('RecordNotFound', Response.GetText('code'), 'Only the invented number is refused: ' + Format(Response) + Context);
        end;

        Response := DispatchInLanguage(LanguageId, MessageType, SeededData.Clone().AsObject());
        AssertStatus(Response, 'Success');
        AssertSameShape(Example.GetObject('response').AsToken(), Response.AsToken(), '$', StrSubstNo(RefusalContextTok, MessageType, LanguageId, Response));
    end;

    /// <summary>
    /// Gives the numbers in the examples to other records (#344): two projects, and a time sheet with a usage entry that another user
    /// approves. The example tests must pass on a tenant where these numbers are in use. The entry number also moves the automatic
    /// numbering past the example, so a test entry never gets it.
    /// </summary>
    procedure OccupyExampleNumbers()
    var
        Job: Record Job;
        Header: Record "Time Sheet Header";
        Usage: Record "TS Usage Line ori";
        Data: JsonObject;
        KeyName: Text;
        EntryNo: Integer;
    begin
        Data := ExampleData("Message Type ori"::"Projects.Project.Copy");
        foreach KeyName in ExampleProjectKeys() do
            if not Job.Get(CopyStr(Data.GetText(KeyName), 1, MaxStrLen(Job."No."))) then begin
                Job.Init();
                Job."No." := CopyStr(Data.GetText(KeyName), 1, MaxStrLen(Job."No."));
                Job.Insert(false);
            end;

        Data := ExampleData("Message Type ori"::"Projects.Usage.List");
        if not Header.Get(CopyStr(Data.GetText('timeSheetNo'), 1, MaxStrLen(Header."No."))) then begin
            Header.Init();
            Header."No." := CopyStr(Data.GetText('timeSheetNo'), 1, MaxStrLen(Header."No."));
            Header.Insert(false);
        end;
        Header."Owner User ID" := 'XOWNER';
        Header."Approver User ID" := 'XAPPROVER';
        Header.Modify(false);

        EntryNo := ExampleData("Message Type ori"::"Projects.Usage.Reverse").GetInteger('entryNo');
        if not Usage.Get(EntryNo) then begin
            Usage.Init();
            Usage."Entry No." := EntryNo;
            Usage.Insert(false);
        end;
        Usage."Time Sheet No." := Header."No.";
        Usage.Modify(false);
    end;

    // Frees the numbers in the example, so that the answer to the request as written does not depend on the data of the tenant.
    // Only the example of Projects.Usage.Reverse finds its record by a usage entry number alone.
    local procedure RemoveExampleRecords(MessageType: Enum "Message Type ori"; Data: JsonObject)
    var
        Job: Record Job;
        Header: Record "Time Sheet Header";
        Usage: Record "TS Usage Line ori";
        KeyName: Text;
    begin
        foreach KeyName in ExampleProjectKeys() do
            if Data.Contains(KeyName) then
                if Job.Get(CopyStr(Data.GetText(KeyName), 1, MaxStrLen(Job."No."))) then
                    Job.Delete(false);
        if Data.Contains('timeSheetNo') then begin
            if Header.Get(CopyStr(Data.GetText('timeSheetNo'), 1, MaxStrLen(Header."No."))) then
                Header.Delete(false);
            Usage.SetRange("Time Sheet No.", CopyStr(Data.GetText('timeSheetNo'), 1, MaxStrLen(Usage."Time Sheet No.")));
            Usage.DeleteAll(false);
        end;
        if MessageType = "Message Type ori"::"Projects.Usage.Reverse" then
            if Usage.Get(Data.GetInteger('entryNo')) then
                Usage.Delete(false);
    end;

    local procedure ExampleProjectKeys() Keys: List of [Text]
    begin
        Keys.AddRange('projectNo', 'targetProjectNo');
    end;

    local procedure ServedExample(LanguageId: Integer; MessageType: Enum "Message Type ori"): JsonObject
    var
        Assert: Codeunit "Library Assert";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Served: JsonObject;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Assert.IsTrue(ContractMgt.GetContract(MessageType, Served), 'Help contract: ' + Format(MessageType));
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(Served.Contains('examples'), 'Examples chapter: ' + Format(MessageType));
        exit(Served.GetArray('examples').GetObject(0));
    end;

    // Foundation can add warnings to an answer, so that field is not compared.
    local procedure AssertSameShape(Expected: JsonToken; Actual: JsonToken; Path: Text; Context: Text)
    var
        Assert: Codeunit "Library Assert";
        ExpectedChild: JsonToken;
        ActualChild: JsonToken;
        KeyName: Text;
    begin
        Assert.AreEqual(JsonKind(Expected), JsonKind(Actual), 'Value type of ' + Path + ': ' + Context);
        if Expected.IsObject() then begin
            foreach KeyName in Actual.AsObject().Keys() do
                if KeyName <> 'warnings' then
                    Assert.IsTrue(Expected.AsObject().Contains(KeyName), 'The example shows ' + Path + '.' + KeyName + ': ' + Context);
            foreach KeyName in Expected.AsObject().Keys() do begin
                Assert.IsTrue(Actual.AsObject().Get(KeyName, ActualChild), 'The call returns ' + Path + '.' + KeyName + ': ' + Context);
                Expected.AsObject().Get(KeyName, ExpectedChild);
                AssertSameShape(ExpectedChild, ActualChild, Path + '.' + KeyName, Context);
            end;
        end;
        if Expected.IsArray() then begin
            Assert.AreEqual(Expected.AsArray().Count() = 0, Actual.AsArray().Count() = 0, 'Example and answer both have rows, or neither has, in ' + Path + ': ' + Context);
            if Expected.AsArray().Get(0, ExpectedChild) then begin
                Actual.AsArray().Get(0, ActualChild);
                AssertSameShape(ExpectedChild, ActualChild, Path + '[0]', Context);
            end;
        end;
    end;

    local procedure JsonKind(Token: JsonToken): Text
    var
        ValueText: Text;
    begin
        Token.WriteTo(ValueText);
        case ValueText[1] of
            '{':
                exit('object');
            '[':
                exit('array');
            '"':
                exit('string');
            't', 'f':
                exit('boolean');
            'n':
                exit('null');
        end;
        exit('number');
    end;
}
