namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Reports Projects setup readiness and the next action without changing company data (#135).</summary>
codeunit 70013459 "Projects App Status ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Answers only for this app, reading its setup once; overview answers omit steps.</summary>
    [InherentPermissions(PermissionObjectType::TableData, Database::"Projects Setup ori", 'R')]
    internal procedure Compute(AppId: Guid; Detail: Boolean; var Status: JsonObject): Boolean
    var
        Setup: Record "Projects Setup ori";
        Info: ModuleInfo;
        Steps: JsonArray;
        NextStep: JsonObject;
        HasSetup: Boolean;
        Ready: Boolean;
        Starter: Text;
        SetupLbl: Label 'Projects Setup exists', Comment = 'is-IS=Uppsetning verkefna er til';
        EnabledLbl: Label 'Projects is turned on', Comment = 'is-IS=Kveikt er á verkefnum';
        DomainsLbl: Label 'At least one area is turned on', Comment = 'is-IS=Kveikt er á a.m.k. einu sviði';
        TravelLbl: Label 'Travel work type is set', Comment = 'is-IS=Vinnutegund ferða er skráð';
        MileageLbl: Label 'Mileage resource is set', Comment = 'is-IS=Forði fyrir akstur er skráður';
        SetupNextLbl: Label 'Projects Setup has not been created. Open the Set up Bifrost Projects guide and finish it.', Comment = 'is-IS=Uppsetning verkefna hefur ekki verið stofnuð. Opnaðu leiðarvísinn Setja upp Bifröst verkefni og ljúktu honum.';
        EnabledNextLbl: Label 'Projects is turned off. Turn on Enabled in Projects Setup.', Comment = 'is-IS=Slökkt er á verkefnum. Kveiktu á Virkt í uppsetningu verkefna.';
        DomainsNextLbl: Label 'No Projects area is turned on. Turn on at least one area in the Set up Bifrost Projects guide.', Comment = 'is-IS=Ekkert svið verkefna er virkt. Kveiktu á a.m.k. einu sviði í leiðarvísinum Setja upp Bifröst verkefni.';
        TravelNextLbl: Label 'The travel work type is missing. Set Travel Work Type Code in Projects Setup.', Comment = 'is-IS=Vinnutegund ferðar vantar. Fylltu út Vinnutegund ferðar í uppsetningu verkefna.';
        MileageNextLbl: Label 'The mileage resource is missing. Set Mileage Resource No. in Projects Setup.', Comment = 'is-IS=Forða fyrir akstur vantar. Fylltu út Akstursforði í uppsetningu verkefna.';
        StartLbl: Label 'Start with %1.', Comment = '%1 = message type, is-IS=Byrjaðu á %1.';
    begin
        Clear(Status);
        NavApp.GetCurrentModuleInfo(Info);
        if AppId <> Info.Id() then
            exit(false);
        HasSetup := Setup.Get();
        if not HasSetup then
            Setup.Init();
        Ready := true;
        CheckStep('SETUP', SetupLbl, SetupNextLbl, HasSetup, Page::"Projects Setup Wizard ori", Detail, Ready, Steps, NextStep);
        CheckStep('ENABLED', EnabledLbl, EnabledNextLbl, Setup.Enabled, Page::"Projects Setup ori", Detail, Ready, Steps, NextStep);
        Starter := FirstMessageType(Setup);
        CheckStep('DOMAINS', DomainsLbl, DomainsNextLbl, Starter <> '', Page::"Projects Setup Wizard ori", Detail, Ready, Steps, NextStep);
        if Setup."Field Service and Van" then begin
            CheckStep('TRAVELWORKTYPE', TravelLbl, TravelNextLbl, Setup."Travel Work Type Code" <> '', Page::"Projects Setup ori", Detail, Ready, Steps, NextStep);
            CheckStep('MILEAGERESOURCE', MileageLbl, MileageNextLbl, Setup."Mileage Resource No." <> '', Page::"Projects Setup ori", Detail, Ready, Steps, NextStep);
        end;
        if Ready then begin
            NextStep.Add('text', StrSubstNo(StartLbl, Starter));
            NextStep.Add('messageType', Starter);
            NextStep.Add('pageId', 0);
        end;
        Status.Add('ready', Ready);
        Status.Add('nextStep', NextStep);
        if Detail then
            Status.Add('steps', Steps);
        exit(true);
    end;

    /// <summary>Copies the computed answer into Foundation's public builder, using setters only.</summary>
    internal procedure Apply(Status: JsonObject; var AppStatus: Codeunit "Help App Status ori")
    var
        StepToken: JsonToken;
        NextStep: JsonObject;
        Step: JsonObject;
    begin
        AppStatus.SetReady(Status.GetBoolean('ready'));
        NextStep := Status.GetObject('nextStep');
        AppStatus.SetNextStep(NextStep.GetText('text'), NextStep.GetText('messageType'), NextStep.GetInteger('pageId'));
        if not Status.Contains('steps') then
            exit;
        foreach StepToken in Status.GetArray('steps') do begin
            Step := StepToken.AsObject();
            AppStatus.AddStep(Step.GetText('code'), Step.GetText('name'), Step.GetBoolean('completed'));
            AppStatus.SetStepAction(Step.GetText('code'), '', Step.GetInteger('pageId'), Step.GetText('text'));
        end;
    end;

    local procedure CheckStep(Code: Text; Name: Text; NextStepText: Text; Completed: Boolean; PageId: Integer; Detail: Boolean; var Ready: Boolean; var Steps: JsonArray; var NextStep: JsonObject)
    var
        Step: JsonObject;
        ActionText: Text;
        OpenWizardLbl: Label 'Open the Set up Bifrost Projects guide.', Comment = 'is-IS=Opnaðu leiðarvísinn Setja upp Bifröst verkefni.';
        OpenSetupLbl: Label 'Open Projects Setup.', Comment = 'is-IS=Opnaðu uppsetningu verkefna.';
    begin
        if not Completed then begin
            if Ready then begin
                NextStep.Add('text', NextStepText);
                NextStep.Add('messageType', '');
                NextStep.Add('pageId', PageId);
            end;
            Ready := false;
        end;
        if not Detail then
            exit;
        if PageId = Page::"Projects Setup Wizard ori" then
            ActionText := OpenWizardLbl
        else
            ActionText := OpenSetupLbl;
        Step.Add('code', Code);
        Step.Add('name', Name);
        Step.Add('completed', Completed);
        Step.Add('pageId', PageId);
        Step.Add('text', ActionText);
        Steps.Add(Step);
    end;

    local procedure FirstMessageType(Setup: Record "Projects Setup ori"): Text
    begin
        if Setup."Project Operations" then
            exit('Projects.Project.Create');
        if Setup."Time Sheets" then
            exit('Projects.MyTimeSheet.Get');
        if Setup."Time Sheet Usage" then
            exit('Projects.Usage.List');
        if Setup."Field Service and Van" then
            exit('Projects.MyDay.Get');
        if Setup."Follow-up Requests" then
            exit('Projects.FollowUp.List');
        if Setup."Reports and Statistics" then
            exit('Projects.Statistics.Get');
        exit('');
    end;
}
