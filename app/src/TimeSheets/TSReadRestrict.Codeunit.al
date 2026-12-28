namespace Origo.Bifrost.Projects;

using Microsoft.Projects.TimeSheet;
using Origo.Bifrost;

/// <summary>Closes time sheet tables to the generic Data readers by default (projects#143). Owners and approvers read through the time sheet message types; an administrator reopens a table for a user with a Bifrost Field Access None row.</summary>
codeunit 70013467 "TS Read Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        ReadHintLbl: Label 'Projects.TimeSheet.Get, Projects.MyTimeSheet.Get or Projects.TimeSheetApproval.Get', Comment = 'is-IS=Projects.TimeSheet.Get, Projects.MyTimeSheet.Get eða Projects.TimeSheetApproval.Get';

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsTableDefaultReadRestrictedForDataRecords, '', false, false)]
    local procedure OnAfterIsTableDefaultReadRestricted(TableNo: Integer; var IsRestricted: Boolean)
    begin
        if IsTimeSheetTable(TableNo) then
            IsRestricted := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnGetDedicatedMessageTypeHintForRead, '', false, false)]
    local procedure OnGetDedicatedMessageTypeHintForRead(TableNo: Integer; var Hint: Text)
    begin
        if IsTimeSheetTable(TableNo) then
            Hint := ReadHintLbl;
    end;

    local procedure IsTimeSheetTable(TableNo: Integer): Boolean
    begin
        exit(TableNo in [Database::"Time Sheet Header", Database::"Time Sheet Line", Database::"Time Sheet Detail",
                         Database::"Time Sheet Comment Line", Database::"Time Sheet Posting Entry",
                         Database::"Time Sheet Header Archive", Database::"Time Sheet Line Archive",
                         Database::"Time Sheet Detail Archive", Database::"Time Sheet Cmt. Line Archive"]);
    end;
}
