namespace Origo.Bifrost.Projects.Test;

using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Projects #129: Help of the self-service and approval time sheet types.</summary>
codeunit 97118 "TS Self Help Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    /// <summary>Every type has distinct, specific when texts, in both languages.</summary>
    [Test]
    procedure Scenario_AC01_ErrorsHaveSpecificWhen()
    begin
        // Story #129, AC01 | Time: none | Risk: Foundation contract assembly
        AssertErrors(1033);
        AssertErrors(1039);
    end;

    /// <summary>MyTimeSheetLine.Set marks timeSheetNo and lines required; Create marks startingDate.</summary>
    [Test]
    procedure Scenario_AC02_RequiredFlagsMatchCode()
    var
        Contract: JsonObject;
    begin
        // Story #129, AC02 | Time: none | Risk: none
        Contract := GetContract("Message Type ori"::"Projects.MyTimeSheetLine.Set");
        Assert.IsTrue(ParameterRequired(Contract, 'timeSheetNo'), 'timeSheetNo is required.');
        Assert.IsTrue(ParameterRequired(Contract, 'lines'), 'lines is required.');
        Contract := GetContract("Message Type ori"::"Projects.MyTimeSheet.Create");
        Assert.IsTrue(ParameterRequired(Contract, 'startingDate'), 'startingDate is required.');
    end;

    /// <summary>Related entries name real message types with a condition, never the keyword list.</summary>
    [Test]
    procedure Scenario_AC03_RelatedNamesRealTypes()
    var
        Contract: JsonObject;
        Related: JsonToken;
        Names: Text;
        MessageType: Enum "Message Type ori";
        Ordinal: Integer;
    begin
        // Story #129, AC03 | Time: none | Risk: none
        foreach Ordinal in SelfTypes() do begin
            MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
            Contract := GetContract(MessageType);
            foreach Related in Contract.GetArray('related') do begin
                Names := Related.AsObject().GetText('name');
                Assert.IsTrue(Enum::"Message Type ori".Names().Contains(Names), 'Related names a real type: ' + Names);
                Assert.AreNotEqual('Help.MessageTypes.Get', Names, 'No generic discovery entry.');
                Assert.AreNotEqual('', Related.AsObject().GetText('useInsteadWhen'), 'Related has a condition.');
            end;
        end;
        Contract := GetContract("Message Type ori"::"Projects.MyTimeSheetLine.Set");
        Contract.WriteTo(Names);
        Assert.IsTrue(Names.Contains('Projects.TimeSheetLine.Set') and Names.Contains('Projects.MyTimeSheet.Submit') and
            Names.Contains('Projects.TimeSheet.Reopen') and Names.Contains('Projects.Absence.Register'), 'Line.Set names the four alternatives.');
    end;

    /// <summary>Every type documents changes, permission set and preconditions.</summary>
    [Test]
    procedure Scenario_AC04_EffectIsDocumented()
    var
        Contract: JsonObject;
        Effect: JsonObject;
        MessageType: Enum "Message Type ori";
        Ordinal: Integer;
    begin
        // Story #129, AC04 | Time: none | Risk: none
        foreach Ordinal in SelfTypes() do begin
            MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
            Contract := GetContract(MessageType);
            Effect := Contract.GetObject('effect');
            Assert.AreNotEqual('', Effect.GetText('changes'), 'changes');
            Assert.AreNotEqual('', Effect.GetText('permissionSet'), 'permissionSet');
            Assert.IsTrue(Effect.GetArray('preconditions').Count() > 0, 'preconditions');
        end;
    end;

    /// <summary>The Data.Records.Set hint for time sheet lines and details names the self-service types.</summary>
    [Test]
    procedure Scenario_AC05_RecordsSetHintNamesSelfServiceTypes()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Hint: Text;
    begin
        // Story #129, AC05 | Time: none | Risk: none
        Hint := TempArgument.GetDedicatedMessageTypeHintForWrite(Database::"Time Sheet Line");
        Assert.IsTrue(Hint.Contains('Projects.MyTimeSheetLine.Set') and Hint.Contains('Projects.MyTimeSheet.Submit'), Hint);
        Hint := TempArgument.GetDedicatedMessageTypeHintForWrite(Database::"Time Sheet Detail");
        Assert.IsTrue(Hint.Contains('Projects.MyTimeSheetLine.Set'), Hint);
        Assert.IsFalse(Hint.Contains('Projects.MyTimeSheet.Get'), 'Reads are not named.');
    end;

    /// <summary>The public Help matches the own-line refusal, limits and deletion effect at either LCID.</summary>
    [Test]
    procedure Scenario_AC03_AC04_AC06_OwnLineHelpMatchesBehavior()
    var
        Contract: JsonObject;
        PreviousLanguage: Integer;
    begin
        // Story #128, AC03/AC04/AC06 | Time: none | Risk: public contract assembly forces English
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Contract := GetContract("Message Type ori"::"Projects.MyTimeSheetLine.Set");
        AssertOwnLineHelp(Contract.GetArray('errors'), Contract.GetObject('effect'), false);
        GlobalLanguage(1039);
        Contract := GetContract("Message Type ori"::"Projects.MyTimeSheetLine.Set");
        AssertOwnLineHelp(Contract.GetArray('errors'), Contract.GetObject('effect'), false);
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>The localized implementation carries the same posted-line and deletion rules in Icelandic.</summary>
    [Test]
    procedure Scenario_AC03_AC04_AC06_OwnLineHelpIsLocalized()
    var
        Implementation: Interface "Msg Contract ori";
        Effect: JsonObject;
        Errors: JsonArray;
        PreviousLanguage: Integer;
    begin
        // Story #128, AC03/AC04/AC06 | Time: none | Risk: no UI entry; test translated contract labels directly
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        Implementation := "Message Type ori"::"Projects.MyTimeSheetLine.Set";
        Assert.IsTrue(Implementation.GetErrors(Errors), 'Localized errors exist.');
        Assert.IsTrue(Implementation.GetEffect(Effect), 'Localized effect exists.');
        AssertOwnLineHelp(Errors, Effect, true);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertOwnLineHelp(Errors: JsonArray; Effect: JsonObject; Icelandic: Boolean)
    var
        Entry: JsonToken;
        Changes: Text;
        When: Text;
        Fix: Text;
        Preconditions: Text;
        LockedFound: Boolean;
        FormatFound: Boolean;
        IsolatedFound: Boolean;
    begin
        foreach Entry in Errors do begin
            When := Entry.AsObject().GetText('when');
            Fix := Entry.AsObject().GetText('fix');
            Assert.AreNotEqual('InvalidLine', Entry.AsObject().GetText('code'), 'Locked lines return PreconditionFailed.');
            if When.Contains('Submitted') and When.Contains('Approved') then begin
                LockedFound := true;
                Assert.AreEqual('PreconditionFailed', Entry.AsObject().GetText('code'), 'Posted refusal code matches runtime.');
                if Icelandic then begin
                    Assert.IsTrue(When.Contains('bókuð að hluta'), 'Partially posted time is protected.');
                    Assert.IsTrue(Fix.Contains('Bættu við nýrri línu'), 'Posted time requires a new line.');
                end else begin
                    Assert.IsTrue(When.Contains('posted or partially posted'), 'Posted and partially posted time are protected.');
                    Assert.IsTrue(Fix.Contains('Add a new line for posted or partially posted time'), 'Posted time requires a new line.');
                end;
                Assert.IsTrue(Fix.Contains('Projects.TimeSheet.Reopen'), 'Unposted submitted/approved time can be reopened.');
            end;
            if Entry.AsObject().GetText('code') = 'InvalidParameterFormat' then begin
                FormatFound := true;
                Assert.IsTrue(When.Contains('1..100') and When.Contains('project/resource') and When.Contains('Job/Resource'), 'Limit and preferred/legacy types.');
                Assert.IsTrue(When.Contains('chargeable') and When.Contains('hours[].quantity') and When.Contains('days[].hours'), 'Boolean and hours aliases.');
                Assert.IsFalse(When.Contains('1..50'), 'No obsolete 50-line limit.');
            end;
            if (Entry.AsObject().GetText('code') = 'PreconditionFailed') and not When.Contains('Submitted') then begin
                IsolatedFound := true;
                Assert.IsTrue(Fix.Contains('batch') or Fix.Contains('lotu'), 'Independent uncommitted-batch refusal is retained.');
            end;
        end;
        Assert.IsTrue(LockedFound and FormatFound and IsolatedFound, 'Locked, malformed and isolated-call errors are documented.');
        Changes := Effect.GetText('changes');
        Assert.IsTrue(Changes.Contains('deleted=true') and Changes.Contains('chargeable'), 'Deletion response and chargeable-only exception.');
        if Icelandic then begin
            Assert.IsTrue(Changes.Contains('eyðir línunni og allri sundurliðun') and Changes.Contains('núll heildarstundir'), 'Zero-total deletion includes all details.');
            Assert.IsTrue(Changes.Contains('aðrir dagar hafa enn stundir'), 'Zero day is kept while another day has hours.');
            Assert.IsFalse(Changes.Contains('engu er eytt'), 'No obsolete no-delete promise.');
        end else begin
            Assert.IsTrue(Changes.Contains('zero total hours deletes the line and all its details'), 'Zero-total deletion includes all details.');
            Assert.IsTrue(Changes.Contains('A zero-hour day is kept if other days still have hours'), 'Zero day is kept while another day has hours.');
            Assert.IsTrue(Changes.Contains('Creating a zero-hour line or editing chargeable only does not delete it'), 'Creation and chargeable-only exceptions.');
            Assert.IsFalse(Changes.Contains('nothing is deleted'), 'No obsolete no-delete promise.');
        end;
        Effect.GetArray('preconditions').WriteTo(Preconditions);
        Assert.IsTrue(Preconditions.Contains('Open') and Preconditions.Contains('Rejected'), 'Editable states are named.');
    end;

    local procedure AssertErrors(LanguageId: Integer)
    var
        Contract: JsonObject;
        Error: JsonToken;
        Seen: List of [Text];
        When: Text;
        MessageType: Enum "Message Type ori";
        Ordinal: Integer;
        Previous: Integer;
    begin
        Previous := GlobalLanguage();
        GlobalLanguage(LanguageId);
        foreach Ordinal in SelfTypes() do begin
            MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
            Clear(Seen);
            Contract := GetContract(MessageType);
            foreach Error in Contract.GetArray('errors') do begin
                When := Error.AsObject().GetText('when');
                Assert.AreNotEqual('The time sheet request cannot be processed.', When, 'No shared generic when.');
                Assert.AreNotEqual('Ekki er hægt að vinna úr beiðni um tímaskýrslu.', When, 'No shared generic when.');
                Assert.AreNotEqual('', Error.AsObject().GetText('fix'), 'fix');
                Assert.IsFalse(Seen.Contains(When), 'when is unique per type: ' + When);
                Seen.Add(When);
            end;
            Assert.IsTrue(Seen.Count() >= 5, 'Errors listed for ' + Format(MessageType));
        end;
        GlobalLanguage(Previous);
    end;

    local procedure GetContract(MessageType: Enum "Message Type ori") Contract: JsonObject
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), 'Contract exists.');
    end;

    local procedure ParameterRequired(Contract: JsonObject; Name: Text): Boolean
    var
        Parameter: JsonToken;
    begin
        foreach Parameter in Contract.GetArray('parameters') do
            if Parameter.AsObject().GetText('name') = Name then
                exit(Parameter.AsObject().GetBoolean('required'));
        Assert.Fail('Parameter not found: ' + Name);
    end;

    local procedure SelfTypes() Ordinals: List of [Integer]
    begin
        Ordinals.Add("Message Type ori"::"Projects.MyTimeSheet.Get".AsInteger());
        Ordinals.Add("Message Type ori"::"Projects.MyTimeSheet.Create".AsInteger());
        Ordinals.Add("Message Type ori"::"Projects.MyTimeSheet.Submit".AsInteger());
        Ordinals.Add("Message Type ori"::"Projects.MyTimeSheetLine.Set".AsInteger());
        Ordinals.Add("Message Type ori"::"Projects.TimeSheetApproval.Get".AsInteger());
        Ordinals.Add("Message Type ori"::"Projects.TimeSheetApproval.Approve".AsInteger());
        Ordinals.Add("Message Type ori"::"Projects.TimeSheetApproval.Reject".AsInteger());
    end;
}
