namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Implements the follow-up operation and its discovery contract.</summary>
codeunit 70013449 "Proj. FU List Impl ori" implements "Msg Interface ori", "Msg Contract ori", "Msg Discovery ori"
{
    Access = Internal;

    var
        DescriptionLbl: Label 'Lists visible follow-up requests.', Comment = 'is-IS=Sýnir aðgengilegar eftirfylgnibeiðnir.';
        KeywordsLbl: Label 'project, follow-up, request, technician, manager', Comment = 'is-IS=verkefni, eftirfylgni, beiðni, tæknimaður, stjórnandi';
        OverviewLbl: Label 'Technicians record extra work without changing the project. Managers preview and convert requests into tasks and planning lines, or reject them with a reason.', Locked = true;
        NotesLbl: Label 'Requests remain after a decision. Only open requests can be converted or rejected. Conversion preview performs native validation and rolls back all changes. No email is sent. Dates use YYYY-MM-DD. List defaults to your own requests for technicians and your managed projects for managers.', Locked = true;

    /// <summary>Implements the follow-up contract.</summary>
    procedure IsEnabled(): Boolean
    var
        ProjectsDomainGate: Codeunit "Projects Domain Gate ori";
        Mgt: Codeunit "Proj. Follow-up Mgt ori";
    begin
        if not ProjectsDomainGate.IsTypeEnabled("Message Type ori"::"Projects.FollowUp.List") then
            exit(false);
        exit(Mgt.CanRun(2));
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
        exit('Projects.FollowUp.List: ' + DescriptionLbl);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Outbound);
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
        VisitContract.AddParameters(Parameters, 2);
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        VisitContract: Codeunit "Proj. Follow-up Contract ori";
    begin
        VisitContract.AddResponse(Response, 2);
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        VisitContract: Codeunit "Proj. Follow-up Contract ori";
    begin
        VisitContract.AddErrors(Errors, 2);
        exit(true);
    end;

    /// <summary>Implements the follow-up contract.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'read');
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
        Related.Add(Contract.RelatedEntry('Projects.FollowUp.List', KeywordsLbl));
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
        Examples.Add(Contract.Example('Follow-up list', '{"type":"Projects.FollowUp.List","data":{"status":"Open"}}', '{"status":"Success","requests":[{"requestId":1,"projectNo":"P00010","taskNo":"1000","resourceNo":"TECH01","description":"Replace valve","estimatedHours":3,"urgency":"normal","status":"Open","convertedTaskNo":"","resourcePlanningLineNo":0,"reason":"","items":[],"photos":[]}],"summary":"1 follow-up requests returned."}'));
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
        if not ProjectsDomainGate.AssertTypeEnabled(Argument, "Message Type ori"::"Projects.FollowUp.List") then
            exit;
        Mgt.Execute(Argument, 2);
    end;
}
