namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using Microsoft.Utilities;

/// <summary>Runs one Projects write in a background session, which has no user interface, like a web service call.</summary>
codeunit 97135 "Proj. Write Amount Run ori"
{
    TableNo = "Name/Value Buffer";

    trigger OnRun()
    var
        Library: Codeunit "Projects Test Library ori";
        Request: JsonObject;
        Ordinal: Integer;
    begin
        Evaluate(Ordinal, Rec.Name);
        Request.ReadFrom(Rec.Value);
        Library.AssertStatus(Library.ExecuteNative(Enum::"Message Type ori".FromInteger(Ordinal), Request), 'Success');
    end;
}
