namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Implements the follow-up operation and its discovery contract.</summary>
codeunit 70013450 "Proj. FU Conv Impl ori" implements "Msg Interface ori", "Msg Contract ori", "Msg Discovery ori"
{
    Access = Internal;

    var
        DescriptionLbl: Label 'Converts a request to project work, with a preview.', Comment = 'is-IS=Breytir beiðni í verkefnavinnu með forskoðun.';
        KeywordsLbl: Label 'project, follow-up, request, technician, manager', Comment = 'is-IS=verkefni, eftirfylgni, beiðni, tæknimaður, stjórnandi';
        OverviewLbl: Label 'Technicians record extra work without changing the project. Managers preview and convert requests into tasks and planning lines, or reject them with a reason.', Locked = true;
        NotesLbl: Label 'Requests remain after a decision. Only open requests can be converted or rejected. Conversion preview performs native validation and rolls back all changes. Parts without itemNo become text planning lines with the quantity first, for example 2 x Hose 3 m. The quantity is always shown, including 1, with a decimal point and no trailing zeros. The description is cut at 100 characters at the end; the request keeps its original description and quantity. Preview shows the same description as conversion. Parts with itemNo keep their item number and quantity. No email is sent. Dates use YYYY-MM-DD. List defaults to your own requests for technicians and your managed projects for managers.', Locked = true;

    /// <summary>Implements the follow-up contract.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Mgt: Codeunit "Proj. Follow-up Mgt ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.FollowUp.Convert") then
            exit(false);
        exit(Mgt.CanRun(3));
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(0);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetDescription(): Text[250]
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetKeywords(): Text
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit('Projects.FollowUp.Convert: ' + DescriptionLbl);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Inbound);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Subject: JsonObject;
    begin
        Subject.Add('use', 'notUsed');
        Envelope.Add('subject', Subject);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        Envelope.Add('dataRequired', true);
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        exit(false);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        VisitContract: Codeunit "Proj. Follow-up Contract ori";
    begin
        VisitContract.AddParameters(Parameters, 3);
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        VisitContract: Codeunit "Proj. Follow-up Contract ori";
    begin
        VisitContract.AddResponse(Response, 3);
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        VisitContract: Codeunit "Proj. Follow-up Contract ori";
    begin
        VisitContract.AddErrors(Errors, 3);
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'write');
        Effect.Add('idempotent', false);
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Related.Add(Contract.RelatedEntry('Projects.Quote.Send', KeywordsLbl));
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Examples.Add(Contract.Example('Follow-up convert', '{"type":"Projects.FollowUp.Convert","data":{"requestId":1,"target":"newTask","taskNo":"1100","preview":true}}', '{"status":"Success","requestId":1,"requestStatus":"Open","request":{"requestId":1,"projectNo":"P00010","taskNo":"1000","resourceNo":"XTECH","description":"Replace valve","estimatedHours":3,"urgency":"normal","status":"Open","convertedTaskNo":"","resourcePlanningLineNo":0,"reason":"","items":[],"photos":[]},"summary":"Preview completed; no changes were saved.","created":{"task":{"projectNo":"P00010","taskNo":"1100","new":true},"planningLines":[{"projectNo":"P00010","taskNo":"1100","lineNo":10000,"type":"Resource","lineType":"Budget","no":"XTECH","description":"Replace valve","planningDate":"2026-11-20","quantity":3}]},"preview":true,"nextSteps":["Projects.Quote.Send"]}'));
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := OverviewLbl;
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Mgt: Codeunit "Proj. Follow-up Mgt ori";
    begin
        Argument.AssertIsLicensed();
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.FollowUp.Convert") then
            exit;
        Mgt.Execute(Argument, 3);
    end;
}
