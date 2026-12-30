namespace Origo.Bifrost.Projects;

using Origo.Bifrost;

/// <summary>Events that Projects reports through Foundation, so that a listener such as Orchestrator can start work from them (#270).</summary>
enumextension 70013492 "Projects Event Types ori" extends "Bifrost Event Type ori"
{
    /// <summary>A field visit got the status Completed.</summary>
    value(70013492; "Field Visit Completed ori")
    {
        Caption = 'Field Visit Completed', Comment = 'is-IS=Vettvangsheimsókn lokið';
        Implementation = "Bifrost Event ori" = "Proj. Visit Completed Evt ori";
    }
    /// <summary>A follow-up request was created, converted or rejected.</summary>
    value(70013493; "Follow-up Status Changed ori")
    {
        Caption = 'Follow-up Request Status Changed', Comment = 'is-IS=Stöðu eftirfylgnibeiðni breytt';
        Implementation = "Bifrost Event ori" = "Proj. Follow-up Status Evt ori";
    }
    /// <summary>A time sheet usage line was created or got another status.</summary>
    value(70013495; "TS Usage Status Changed ori")
    {
        Caption = 'Time Sheet Usage Status Changed', Comment = 'is-IS=Stöðu notkunarlínu tímaskýrslu breytt';
        Implementation = "Bifrost Event ori" = "TS Usage Status Evt ori";
    }
}
