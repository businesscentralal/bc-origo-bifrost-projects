namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;

/// <summary>Declares the native Projects write contract and its nested parameter schemas.</summary>
codeunit 70013504 "Projects Contract ori"
{
    Access = Internal;
    /// <summary>Declares the supported data keys for a Projects write operation.</summary>
    procedure Parameters(Kind: Text; Operation: Text; Nested: Boolean) Result: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Entry: JsonObject;
    begin
        if Nested then
            Result.Add(DecorateParameter(ContractMgt.Parameter('operation', 'string', false, 'Create by default; Update explicitly targets an existing nested record.'), 'string', 0, 'Create,Update'));
        if not Nested then
            Result.Add(DecorateParameter(ContractMgt.Parameter('projectNo', 'string', true, 'Exact native project number.'), 'string', 20, ''));
        if Kind = 'Usage' then begin
            Result.Add(DecorateParameter(ContractMgt.Parameter('taskNo', 'string', true, 'Exact posting task number.'), 'string', 20, ''));
            if Operation = 'Link' then begin
                Result.Add(ContractMgt.Parameter('entryNo', 'integer', true, 'Exact posted usage entry; already linked entries are rejected.'));
                Result.Add(ContractMgt.Parameter('lineNo', 'integer', false, 'Existing positive planning line number unless creating from usage.'));
                Result.Add(ContractMgt.Parameter('createPlanningLine', 'boolean', false, 'Create through native transfer instead of linking an existing line. Default false.'));
                Result.Add(DecorateParameter(ContractMgt.Parameter('lineType', 'string', false, 'Used only when creating from usage; Budget by default.'), 'string', 0, 'Budget,Billable,Both Budget and Billable'));
            end;
            exit;
        end;
        if Kind in ['Statistics', 'BudgetVsActual'] then begin
            if Kind = 'BudgetVsActual' then
                Result.Add(DecorateParameter(ContractMgt.Parameter('taskNo', 'string', false, 'Optional exact posting task number for the task breakdown.'), 'string', 20, ''));
            exit;
        end;
        if Kind = 'WIP' then begin
            if Operation <> 'Get' then begin
                Result.Add(ContractMgt.Parameter('postingDate', 'date', true, 'Explicit ISO posting date YYYY-MM-DD.'));
                Result.Add(DecorateParameter(ContractMgt.Parameter('documentNo', 'string', true, 'Document number passed to the native WIP engine. New WIP G/L entries retain the calculated WIP document number.'), 'string', 20, ''));
                if Operation in ['Post', 'PreviewPost'] then
                    Result.Add(ContractMgt.Parameter('reverseOnly', 'boolean', false, 'Reverse Only, as in the Post WIP to G/L batch job. Default false posts the calculated WIP. True only reverses posted WIP marked for reversal, with the same rules as Projects.WIP.Reverse.'));
            end;
            exit;
        end;
        if Operation = 'Copy' then begin
            Result.Add(DecorateParameter(ContractMgt.Parameter('targetProjectNo', 'string', true, 'New project number; must not exist.'), 'string', 20, ''));
            Result.Add(DecorateParameter(ContractMgt.Parameter('description', 'string', false, 'New description; omitted keeps the source description.'), 'string', 100, ''));
            Result.Add(DecorateParameter(ContractMgt.Parameter('billToCustomerNo', 'string', false, 'Optional replacement bill-to customer.'), 'string', 20, ''));
            Result.Add(DecorateParameter(ContractMgt.Parameter('sellToCustomerNo', 'string', false, 'Optional replacement sell-to customer.'), 'string', 20, ''));
            Result.Add(DecorateParameter(ContractMgt.Parameter('fromTaskNo', 'string', false, 'First included task number; must exist in the source project.'), 'string', 20, ''));
            Result.Add(DecorateParameter(ContractMgt.Parameter('toTaskNo', 'string', false, 'Last included task number; must exist in the source project.'), 'string', 20, ''));
            Result.Add(ContractMgt.Parameter('copyQuantity', 'boolean', false, 'Copy quantities; default true.'));
            Result.Add(ContractMgt.Parameter('copyPrices', 'boolean', false, 'Copy prices; default true.'));
            Result.Add(ContractMgt.Parameter('copyDimensions', 'boolean', false, 'Copy dimensions; default true.'));
            Result.Add(DecorateParameter(ContractMgt.Parameter('planningLineType', 'string', false, 'Both by default, or only Budget or Billable planning lines.'), 'string', 0, 'Both,Budget,Billable'));
            exit;
        end;
        if Operation = 'SetStatus' then begin
            Result.Add(DecorateParameter(ContractMgt.Parameter('status', 'string', false, 'Native project status; send status or blocked.'), 'string', 0, 'Planning,Quote,Open,Completed'));
            Result.Add(DecorateParameter(ContractMgt.Parameter('blocked', 'string', false, 'None unblocks; Posting or All applies the native block.'), 'string', 0, 'None,Posting,All'));
            exit;
        end;
        case Kind of
            'Project':
                    if Operation <> 'Delete' then begin
                        Result.Add(DecorateParameter(ContractMgt.Parameter('description', 'string', false, 'Native description; omitted on update preserves the current value.'), 'string', 100, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('billToCustomerNo', 'string', false, 'Native bill-to customer number. Required on Create with tasks or copyTasksFrom; otherwise optional on Create, but the project needs one before it can be invoiced (Business Central checks this when invoicing); optional on Update, where omitted preserves the current value.'), 'string', 20, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('personResponsible', 'string', false, 'Native person responsible code.'), 'string', 20, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('startingDate', 'date', false, 'Native starting date in ISO format YYYY-MM-DD.'), 'date', 0, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('endingDate', 'date', false, 'Native ending date in ISO format YYYY-MM-DD.'), 'date', 0, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('currencyCode', 'string', false, 'Native currency code; empty uses local currency.'), 'string', 10, ''));
                        Entry := ContractMgt.Parameter('tasks', 'array', false, 'New nested records inheriting the parent keys. On Create a non-empty list needs billToCustomerNo.');
                        Entry.Add('children', Parameters('Task', Operation, true));
                        Result.Add(Entry);
                        if (Operation = 'Create') and not Nested then begin
                            Result.Add(DecorateParameter(ContractMgt.Parameter('copyTasksFrom', 'string', false, 'Existing project number to copy tasks from into the new project; cannot be combined with tasks. Needs billToCustomerNo.'), 'string', 20, ''));
                            Result.Add(DecorateParameter(ContractMgt.Parameter('fromTaskNo', 'string', false, 'First source task number to copy; only with copyTasksFrom.'), 'string', 20, ''));
                            Result.Add(DecorateParameter(ContractMgt.Parameter('toTaskNo', 'string', false, 'Last source task number to copy; only with copyTasksFrom.'), 'string', 20, ''));
                            Result.Add(ContractMgt.Parameter('copyPlanningLines', 'boolean', false, 'Also copy planning lines; default false copies tasks only. Only with copyTasksFrom.'));
                            Result.Add(ContractMgt.Parameter('copyPrices', 'boolean', false, 'Copy prices with planning lines; default true.'));
                            Result.Add(ContractMgt.Parameter('copyQuantity', 'boolean', false, 'Copy quantities with planning lines; default true.'));
                            Result.Add(ContractMgt.Parameter('copyDimensions', 'boolean', false, 'Copy task dimensions; default true.'));
                            Result.Add(DecorateParameter(ContractMgt.Parameter('planningLineType', 'string', false, 'Both by default, or only Budget or Billable planning lines; used with copyPlanningLines.'), 'string', 0, 'Both,Budget,Billable'));
                        end;
                    end;
            'Task':
                begin
                    Result.Add(DecorateParameter(ContractMgt.Parameter('taskNo', 'string', true, 'Exact native task number within the project.'), 'string', 20, ''));
                    if Operation <> 'Delete' then begin
                        Result.Add(DecorateParameter(ContractMgt.Parameter('taskType', 'string', false, 'Native task type; Posting by default when creating a task.'), 'string', 0, 'Posting,Heading,Total,Begin-Total,End-Total'));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('description', 'string', false, 'Native description; omitted on update preserves the current value.'), 'string', 100, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('totaling', 'string', false, 'Native task-number totaling filter for a total task.'), 'string', 250, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('indentation', 'integer', false, 'Native task indentation level as a nonnegative integer.'), 'integer', 0, ''));
                        Entry := ContractMgt.Parameter('planningLines', 'array', false, 'New nested records inheriting the parent keys.');
                        Entry.Add('children', Parameters('PlanningLine', Operation, true));
                        Result.Add(Entry);
                    end;
                end;
            'PlanningLine':
                begin
                    if not Nested then
                        Result.Add(DecorateParameter(ContractMgt.Parameter('taskNo', 'string', true, 'Exact native task number within the project.'), 'string', 20, ''));
                    if (Operation = 'Create') and not Nested then
                        Result.Add(DecorateParameter(ContractMgt.Parameter('lineNo', 'integer', false, 'Optional on create; when omitted, the next number in the task is used: highest existing + 10000, or 10000. The response returns the number used.'), 'integer', 0, ''))
                    else
                        Result.Add(DecorateParameter(ContractMgt.Parameter('lineNo', 'integer', true, 'Positive planning line number within the project and task.'), 'integer', 0, ''));
                    if Operation <> 'Delete' then begin
                        Result.Add(DecorateParameter(ContractMgt.Parameter('lineType', 'string', false, 'Budget, Billable or Both Budget and Billable; native default on create.'), 'string', 0, 'Budget,Billable,Both Budget and Billable'));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('type', 'string', false, PlanningLineTypeText(Operation, Nested)), 'string', 0, 'Resource,Item,G/L Account,Text'));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('no', 'string', false, 'Native resource, item or G/L account number for the selected type.'), 'string', 20, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('description', 'string', false, PlanningLineDescriptionText(Operation, Nested)), 'string', 100, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('planningDate', 'date', false, 'Native planning date in ISO format YYYY-MM-DD.'), 'date', 0, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('unitOfMeasureCode', 'string', false, 'Native unit of measure code for the selected resource or item.'), 'string', 10, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('quantity', 'number', false, QuantityText(Operation = 'Update')), 'number', 0, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('unitCost', 'number', false, 'Native unit cost; field validation recalculates dependent amounts.'), 'number', 0, ''));
                        Result.Add(DecorateParameter(ContractMgt.Parameter('unitPrice', 'number', false, 'Native unit price; field validation recalculates dependent amounts.'), 'number', 0, ''));
                    end;
                end;
        end;
    end;

    local procedure PlanningLineTypeText(Operation: Text; Nested: Boolean) Result: Text
    var
        TypeTxt: Label 'Native planning line type: Resource, Item, G/L Account or Text.', Locked = true;
        NewLineTxt: Label ' Omitted on a new line: Resource.', Locked = true;
        ExistingLineTxt: Label ' Omitted on an existing line (operation Update): the current type is kept.', Locked = true;
    begin
        Result := TypeTxt;
        // Nested lines of an Update can be new or existing; Projects.PlanningLine.Update never creates a line (#352).
        if (Operation = 'Create') or Nested then
            Result += NewLineTxt;
        if Operation = 'Update' then
            Result += ExistingLineTxt;
    end;

    local procedure PlanningLineDescriptionText(Operation: Text; Nested: Boolean) Result: Text
    var
        DescriptionTxt: Label 'Native planning line description.', Locked = true;
        NewLineTxt: Label ' Omitted on a new line: the name or description of the record in no.', Locked = true;
        ExistingLineTxt: Label ' Omitted on an existing line (operation Update): the current text is kept when neither type nor no is sent. Sending type or no can replace or clear it. To keep or set a text, send description in the same call.', Locked = true;
    begin
        Result := DescriptionTxt;
        // Native validation of type and no writes the description, also when the value is the same as before (#353).
        if (Operation = 'Create') or Nested then
            Result += NewLineTxt;
        if Operation = 'Update' then
            Result += ExistingLineTxt;
    end;

    local procedure QuantityText(CanUpdate: Boolean): Text
    var
        QuantityTxt: Label 'Native planning quantity; field validation recalculates dependent amounts.', Locked = true;
        PriceLookupTxt: Label ' On an existing line a new quantity also runs the standard price lookup, which can replace a unit cost and unit price set by hand. Send unitCost and unitPrice in the same call to set them.', Locked = true;
    begin
        if CanUpdate then
            exit(QuantityTxt + PriceLookupTxt);
        exit(QuantityTxt);
    end;

    local procedure DecorateParameter(Entry: JsonObject; TypeName: Text; MaxLength: Integer; AllowedText: Text): JsonObject
    var
        Allowed: JsonArray;
        AllowedValue: Text;
    begin
        if MaxLength > 0 then
            Entry.Add('maxLength', MaxLength);
        if TypeName = 'date' then
            Entry.Add('format', 'YYYY-MM-DD');
        if AllowedText <> '' then begin
            foreach AllowedValue in AllowedText.Split(',') do
                Allowed.Add(AllowedValue);
            Entry.Add('allowed', Allowed);
        end;
        exit(Entry);
    end;

    /// <summary>Documents the errors that mean the same for every operation. Each operation adds the codes only it returns (#272).</summary>
    procedure Errors(): JsonArray
    begin
        exit(CommonErrors('Business Central refuses validation or the record operation.', 'Correct the reported native validation error; the operation is rolled back.'));
    end;

    /// <summary>Documents the common errors for an operation that also requires a key under a condition of its own (#280).</summary>
    /// <param name="MissingCondition">English help text that says when MissingParameter is returned.</param>
    /// <param name="MissingFix">English help text that says how to correct it.</param>
    procedure ErrorsWithMissing(MissingCondition: Text; MissingFix: Text) Result: JsonArray
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Result := Errors();
        // MissingParameter is the first entry of the common list.
        Result.Set(0, Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, MissingCondition, MissingFix));
    end;

    /// <summary>Documents the common errors for an operation that answers BusinessCentralError for an unknown record.</summary>
    /// <param name="UnknownRecords">English help text that names each record and its parameter, for example: the project in projectNo.</param>
    procedure Errors(UnknownRecords: Text): JsonArray
    begin
        exit(CommonErrors('Business Central refuses validation or the record operation. This code is also returned when ' + UnknownRecords + ' does not exist.', 'Correct the reported native validation error, or send an existing identifier; the operation is rolled back.'));
    end;

    /// <summary>Documents UnknownParameter (#283).</summary>
    /// <param name="ErrorList">The errors chapter to add to.</param>
    /// <param name="ReadOnly">True for a read type, where Foundation refuses an unknown key only with strict true.</param>
    procedure AddUnknownKey(var ErrorList: JsonArray; ReadOnly: Boolean)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        AlwaysTxt: Label 'data has a key this type does not declare. Always refused; nothing is written.', Locked = true;
        StrictTxt: Label 'data has a key this type does not declare and the call sends strict true. Without strict the key is ignored with a warning.', Locked = true;
        FixTxt: Label 'Remove the key named by parameter.', Locked = true;
    begin
        if ReadOnly then
            ErrorList.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, StrictTxt, FixTxt))
        else
            ErrorList.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, AlwaysTxt, FixTxt));
    end;

    /// <summary>Documents the refusal when Projects is turned off for the company (#296).</summary>
    /// <param name="ErrorList">The errors chapter to add to.</param>
    procedure AddProjectsOff(var ErrorList: JsonArray)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        ProjectsOffTxt: Label 'Projects is turned off for this company.', Locked = true;
        EnableTxt: Label 'Enable Projects in Projects Setup.', Locked = true;
    begin
        ErrorList.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, ProjectsOffTxt, EnableTxt));
    end;

    /// <summary>Documents the refusal when the domain of the type is off, for a type with no other PreconditionFailed cause (#296).</summary>
    /// <param name="ErrorList">The errors chapter to add to.</param>
    procedure AddDomainOff(var ErrorList: JsonArray)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        DomainOffTxt: Label 'The Projects domain of this type is turned off for this company.', Locked = true;
        TurnOnTxt: Label 'Ask an administrator to turn the domain on in Projects Setup.', Locked = true;
    begin
        ErrorList.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, DomainOffTxt, TurnOnTxt));
    end;

    /// <summary>Replaces the common entry of one code with the causes of one operation, so that the code stays listed once (#296).</summary>
    /// <param name="ErrorList">The errors chapter that holds the entry.</param>
    /// <param name="CodeName">The error code to replace.</param>
    /// <param name="NewEntry">The entry that names every cause of the operation.</param>
    procedure ReplaceEntry(var ErrorList: JsonArray; CodeName: Text; NewEntry: JsonObject)
    var
        Entry: JsonToken;
        Index: Integer;
    begin
        for Index := 0 to ErrorList.Count() - 1 do begin
            ErrorList.Get(Index, Entry);
            if Entry.AsObject().GetText('code') = CodeName then begin
                ErrorList.Set(Index, NewEntry);
                exit;
            end;
        end;
    end;

    /// <summary>Documents one refusal with the standard correction: the named key is sent, or sent with its documented type (#305).</summary>
    /// <param name="ErrorList">The errors chapter to add to.</param>
    /// <param name="ErrorCode">MissingParameter, InvalidParameterFormat or RecordNotFound.</param>
    /// <param name="WhenText">Every cause of the code, with the key it concerns.</param>
    procedure DocumentError(var ErrorList: JsonArray; ErrorCode: Enum "Bifrost Error Code ori"; WhenText: Text)
    var
        MissingFixTxt: Label 'Send the key named by parameter.', Locked = true;
        FormatFixTxt: Label 'Send the key named by parameter with the documented type, length and value.', Locked = true;
        NotFoundFixTxt: Label 'Send an existing value in the key named by parameter.', Locked = true;
    begin
        case ErrorCode of
            ErrorCode::MissingParameter:
                DocumentError(ErrorList, ErrorCode, WhenText, MissingFixTxt);
            ErrorCode::InvalidParameterFormat:
                DocumentError(ErrorList, ErrorCode, WhenText, FormatFixTxt);
            ErrorCode::RecordNotFound:
                DocumentError(ErrorList, ErrorCode, WhenText, NotFoundFixTxt);
        end;
    end;

    /// <summary>Documents one refusal: a code is listed once per type and names each of its causes (#305).</summary>
    /// <param name="ErrorList">The errors chapter to add to.</param>
    /// <param name="ErrorCode">The returned code.</param>
    /// <param name="WhenText">Every cause of the code, with the key it concerns.</param>
    /// <param name="FixText">The correction for each cause.</param>
    procedure DocumentError(var ErrorList: JsonArray; ErrorCode: Enum "Bifrost Error Code ori"; WhenText: Text; FixText: Text)
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        ErrorList.Add(Contract.ErrorEntry(ErrorCode, WhenText, FixText));
    end;

    /// <summary>Documents the refusals of a type whose domain, or Projects itself, is turned off (#305).</summary>
    /// <param name="ErrorList">The errors chapter to add to.</param>
    /// <param name="ProjectsSwitch">True when the type answers InvalidParameter while Projects is turned off.</param>
    procedure AddSwitchedOff(var ErrorList: JsonArray; ProjectsSwitch: Boolean)
    var
        DomainWhenTxt: Label 'The Projects domain of this type is turned off for this company. received names the domain.', Locked = true;
        DomainFixTxt: Label 'Ask an administrator to turn on the domain in Projects Setup.', Locked = true;
        ProjectsWhenTxt: Label 'Projects is turned off for this company.', Locked = true;
        ProjectsFixTxt: Label 'Ask an administrator to turn on Enabled in Projects Setup.', Locked = true;
    begin
        DocumentError(ErrorList, "Bifrost Error Code ori"::PreconditionFailed, DomainWhenTxt, DomainFixTxt);
        if ProjectsSwitch then
            DocumentError(ErrorList, "Bifrost Error Code ori"::InvalidParameter, ProjectsWhenTxt, ProjectsFixTxt);
    end;

    /// <summary>Adds one help example: a title, the request envelope and the answer (#344).</summary>
    /// <param name="Examples">The examples chapter the example is added to.</param>
    /// <param name="TypeName">The message type name of the request.</param>
    /// <param name="Title">The English title of the example.</param>
    /// <param name="RequestText">The request data as JSON.</param>
    /// <param name="ResponseText">The answer as JSON.</param>
    /// <returns>Always true: the chapter has an example.</returns>
    procedure AddExample(var Examples: JsonArray; TypeName: Text; Title: Text; RequestText: Text; ResponseText: Text): Boolean
    var
        Example: JsonObject;
        Envelope: JsonObject;
        Data: JsonObject;
        Response: JsonObject;
    begin
        Data.ReadFrom(RequestText);
        Response.ReadFrom(ResponseText);
        Envelope.Add('type', TypeName);
        Envelope.Add('data', Data);
        Example.Add('title', Title);
        Example.Add('request', Envelope);
        Example.Add('response', Response);
        Examples.Add(Example);
        exit(true);
    end;

    local procedure CommonErrors(NativeCondition: Text; NativeFix: Text) Result: JsonArray
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Result.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'A required key is missing or empty.', 'Supply the key named by parameter.'));
        Result.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'A key has the wrong JSON type, length, date or enum value.', 'Use the declared parameter schema.'));
        Result.Add(Contract.ErrorEntry("Bifrost Error Code ori"::MultipleErrors, 'Several input values are invalid.', 'Correct every entry in errors and retry.'));
        Result.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller lacks the native table permission.', 'Ask an administrator for the required Business Central role.'));
        Result.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, NativeCondition, NativeFix));
    end;
}
