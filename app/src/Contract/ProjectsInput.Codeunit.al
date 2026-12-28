namespace Origo.Bifrost.Projects;

using Origo.Bifrost;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Project.Planning;

/// <summary>Validates the entire request tree before any native project write.</summary>
codeunit 70013512 "Projects Input ori"
{
    Access = Internal;
    /// <summary>Collects malformed and missing parameters, including every nested line.</summary>
    procedure ValidateRequest(var Argument: Record "Message Argument ori"; Request: JsonObject; Schema: JsonArray; Path: Text): Boolean
    var
        SchemaToken: JsonToken;
        Parameter: JsonObject;
        Value: JsonToken;
        Metadata: JsonToken;
        Children: JsonArray;
        Child: JsonToken;
        Name: Text;
        TypeName: Text;
        ParameterPath: Text;
        Required: Boolean;
        Index: Integer;
    begin
        foreach SchemaToken in Schema do begin
            Parameter := SchemaToken.AsObject();
            Parameter.Get('name', Metadata);
            Name := Metadata.AsValue().AsText();
            ParameterPath := Path + Name;
            Parameter.Get('type', Metadata);
            TypeName := Metadata.AsValue().AsText();
            Parameter.Get('required', Metadata);
            Required := Metadata.AsValue().AsBoolean();
            if not Request.Get(Name, Value) then begin
                if Required then
                    AddMissing(Argument, ParameterPath, Parameter);
            end else
                if TypeName = 'array' then begin
                    if not Value.IsArray() then
                        AddBad(Argument, ParameterPath, Parameter)
                    else begin
                        Parameter.Get('children', Metadata);
                        Children := Metadata.AsArray();
                        Index := 0;
                        foreach Child in Value.AsArray() do begin
                            if not Child.IsObject() then
                                AddBadItem(Argument, ParameterPath + '[' + Format(Index, 0, 9) + ']')
                            else
                                ValidateRequest(Argument, Child.AsObject(), Children, ParameterPath + '[' + Format(Index, 0, 9) + '].');
                            Index += 1;
                        end;
                    end;
                end else
                    ValidateScalar(Argument, Value, Parameter, ParameterPath, TypeName, Required);
        end;
        exit(not Argument.HasCollectedErrors());
    end;

    local procedure ValidateScalar(var Argument: Record "Message Argument ori"; Token: JsonToken; Parameter: JsonObject; Path: Text; TypeName: Text; Required: Boolean)
    var
        Metadata: JsonToken;
        Allowed: JsonToken;
        Raw: Text;
        TextValue: Text;
        DateValue: Date;
        NumberValue: Decimal;
        MatchFound: Boolean;
    begin
        if not Token.IsValue() then begin
            AddBad(Argument, Path, Parameter);
            exit;
        end;
        if Token.AsValue().IsNull() then begin
            AddBad(Argument, Path, Parameter);
            exit;
        end;
        Token.WriteTo(Raw);
        case TypeName of
            'string', 'date':
                begin
                    if not Raw.StartsWith('"') then begin
                        AddBad(Argument, Path, Parameter);
                        exit;
                    end;
                    TextValue := Token.AsValue().AsText();
                    if Required and (TextValue.Trim() = '') then begin
                        AddMissing(Argument, Path, Parameter);
                        exit;
                    end;
                    if Parameter.Get('maxLength', Metadata) then
                        if StrLen(TextValue) > Metadata.AsValue().AsInteger() then
                            AddBad(Argument, Path, Parameter);
                    if TypeName = 'date' then
                        if (StrLen(TextValue) <> 10) or not Evaluate(DateValue, TextValue, 9) then
                            AddBad(Argument, Path, Parameter);
                    if Parameter.Get('allowed', Metadata) then begin
                        foreach Allowed in Metadata.AsArray() do
                            if Allowed.AsValue().AsText() = TextValue then
                                MatchFound := true;
                        if not MatchFound then
                            AddBad(Argument, Path, Parameter);
                    end;
                end;
            'boolean':
                if not (Raw in ['true', 'false']) then
                    AddBad(Argument, Path, Parameter);
            'integer', 'number':
                begin
                    if Raw.StartsWith('"') or not Evaluate(NumberValue, Raw, 9) then begin
                        AddBad(Argument, Path, Parameter);
                        exit;
                    end;
                    if TypeName = 'integer' then
                        if (NumberValue <> Round(NumberValue, 1)) or (NumberValue < 0) or (NumberValue > 2147483647) then
                            AddBad(Argument, Path, Parameter);
                    if Path.EndsWith('lineNo') then
                        if NumberValue <= 0 then
                            AddBad(Argument, Path, Parameter);
                end;
        end;
    end;

    /// <summary>Answers with the collected errors. Several errors also get a top-level nextStep that names every correction.</summary>
    /// <param name="Argument">The argument that holds the collected errors and receives the response.</param>
    /// <param name="TopLevelCode">The top-level code when several errors were collected.</param>
    /// <param name="SummaryMessage">The top-level error text when several errors were collected.</param>
    procedure RespondWithErrors(var Argument: Record "Message Argument ori"; TopLevelCode: Enum "Bifrost Error Code ori"; SummaryMessage: Text)
    var
        Response: JsonObject;
        ErrorToken: JsonToken;
        NextStepToken: JsonToken;
        Steps: List of [Text];
        Step: Text;
        NextStep: Text;
        MoreNextLbl: Label 'Then correct the other entries in errors.', Comment = 'is-IS=Leiðréttu síðan aðrar færslur í errors.';
    begin
        Argument.RespondWithCollectedErrors(TopLevelCode, SummaryMessage);
        Response := Argument.GetResponseJson();
        // One collected error is already flattened to the top level, with its own nextStep.
        if Response.Contains('nextStep') or not Response.Contains('errors') then
            exit;
        foreach ErrorToken in Response.GetArray('errors') do
            if ErrorToken.AsObject().Get('nextStep', NextStepToken) then
                if not Steps.Contains(NextStepToken.AsValue().AsText()) then
                    Steps.Add(NextStepToken.AsValue().AsText());
        if Steps.Count() = 0 then
            exit;
        foreach Step in Steps.GetRange(1, MinCount(Steps.Count(), MaxListedSteps())) do
            NextStep += Step + ' ';
        if Steps.Count() > MaxListedSteps() then
            NextStep += MoreNextLbl;
        Response.Add('nextStep', NextStep.TrimEnd());
        Argument.SetResponseJson(Response);
    end;

    /// <summary>Refuses a project number that does not exist, with the parameter, the number sent and the next step (#280).</summary>
    /// <param name="Argument">The message that receives the refusal.</param>
    /// <param name="ReceivedNo">The project number as the caller sent it.</param>
    procedure RespondWithUnknownProject(var Argument: Record "Message Argument ori"; ReceivedNo: Text)
    var
        MissingProjectErr: Label 'The project does not exist.', Comment = 'is-IS=Verkefnið er ekki til.';
        MissingProjectNextLbl: Label 'Send the number of an existing project in projectNo.', Comment = 'is-IS=Sendu í projectNo númer verkefnis sem er til.';
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, MissingProjectErr, 'projectNo', ReceivedNo, '', MissingProjectNextLbl);
    end;

    local procedure MaxListedSteps(): Integer
    begin
        exit(10);
    end;

    local procedure MinCount(First: Integer; Second: Integer): Integer
    begin
        if First < Second then
            exit(First);
        exit(Second);
    end;

    local procedure AddMissing(var Argument: Record "Message Argument ori"; Path: Text; Parameter: JsonObject)
    var
        MissingErr: Label 'A required Projects parameter is missing or empty.', Comment = 'is-IS=Nauðsynlegt viðfang verkefnis vantar eða er tómt.';
        MissingNextLbl: Label 'Add %1 to data. The value must be: %2.', Comment = '%1 = JSON path of the parameter, %2 = expected value. is-IS=Bættu %1 við data. Gildið á að vera: %2.';
    begin
        Argument.AddError("Bifrost Error Code ori"::MissingParameter, MissingErr, Path, '', '', StrSubstNo(MissingNextLbl, Path, DescribeValue(Parameter, Path)));
    end;

    local procedure AddBad(var Argument: Record "Message Argument ori"; Path: Text; Parameter: JsonObject)
    begin
        AddBadValue(Argument, Path, DescribeValue(Parameter, Path));
    end;

    local procedure AddBadItem(var Argument: Record "Message Argument ori"; Path: Text)
    var
        ObjectLbl: Label 'a JSON object', Comment = 'is-IS=JSON-hlutur';
    begin
        AddBadValue(Argument, Path, ObjectLbl);
    end;

    local procedure AddBadValue(var Argument: Record "Message Argument ori"; Path: Text; ExpectedValue: Text)
    var
        BadErr: Label 'A Projects parameter does not match its declared type, length or allowed values.', Comment = 'is-IS=Viðfang verkefnis passar ekki við skilgreinda gerð, lengd eða leyfileg gildi.';
        BadNextLbl: Label 'Correct %1. The value must be: %2.', Comment = '%1 = JSON path of the parameter, %2 = expected value. is-IS=Leiðréttu %1. Gildið á að vera: %2.';
    begin
        Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, BadErr, Path, '', '', StrSubstNo(BadNextLbl, Path, ExpectedValue));
    end;

    /// <summary>Describes the declared type and constraints of one parameter in the session language.</summary>
    local procedure DescribeValue(Parameter: JsonObject; Path: Text): Text
    var
        Allowed: JsonToken;
        MaxLength: JsonToken;
        AllowedValue: JsonToken;
        AllowedText: Text;
        LowestValue: Integer;
        AllowedLbl: Label 'one of these JSON strings: %1', Comment = '%1 = allowed values. is-IS=einn af þessum JSON-strengjum: %1';
        ArrayLbl: Label 'a JSON array of objects', Comment = 'is-IS=JSON-fylki með hlutum';
        BooleanLbl: Label 'true or false, without quotation marks', Comment = 'is-IS=true eða false, án gæsalappa';
        DateLbl: Label 'a valid date as a JSON string in the format YYYY-MM-DD', Comment = 'is-IS=gild dagsetning sem JSON-strengur á sniðinu YYYY-MM-DD';
        IntegerLbl: Label 'a whole JSON number from %1 to 2147483647, without quotation marks', Comment = '%1 = lowest allowed value. is-IS=heil JSON-tala frá %1 til 2147483647, án gæsalappa';
        NumberLbl: Label 'a JSON number, without quotation marks', Comment = 'is-IS=JSON-tala, án gæsalappa';
        RequiredTextLbl: Label 'a JSON string that is not empty', Comment = 'is-IS=JSON-strengur sem er ekki tómur';
        RequiredTextMaxLbl: Label 'a JSON string that is not empty and has at most %1 characters', Comment = '%1 = maximum length. is-IS=JSON-strengur sem er ekki tómur og er að hámarki %1 stafir';
        TextLbl: Label 'a JSON string', Comment = 'is-IS=JSON-strengur';
        TextMaxLbl: Label 'a JSON string with at most %1 characters', Comment = '%1 = maximum length. is-IS=JSON-strengur sem er að hámarki %1 stafir';
    begin
        case Parameter.GetText('type') of
            'array':
                exit(ArrayLbl);
            'boolean':
                exit(BooleanLbl);
            'date':
                exit(DateLbl);
            'integer':
                begin
                    if Path.EndsWith('lineNo') then
                        LowestValue := 1;
                    exit(StrSubstNo(IntegerLbl, LowestValue));
                end;
            'number':
                exit(NumberLbl);
        end;
        if Parameter.Get('allowed', Allowed) then begin
            foreach AllowedValue in Allowed.AsArray() do begin
                if AllowedText <> '' then
                    AllowedText += ', ';
                AllowedText += AllowedValue.AsValue().AsText();
            end;
            exit(StrSubstNo(AllowedLbl, AllowedText));
        end;
        if Parameter.Get('maxLength', MaxLength) then begin
            if Parameter.GetBoolean('required') then
                exit(StrSubstNo(RequiredTextMaxLbl, MaxLength.AsValue().AsInteger()));
            exit(StrSubstNo(TextMaxLbl, MaxLength.AsValue().AsInteger()));
        end;
        if Parameter.GetBoolean('required') then
            exit(RequiredTextLbl);
        exit(TextLbl);
    end;
}
