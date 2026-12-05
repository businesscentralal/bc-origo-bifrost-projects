namespace Origo.Bifrost.Projects.Test;

using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Issue #115: every Projects message type carries is-IS search phrases that reach the catalogue description.</summary>
codeunit 97199 "Proj. Is-IS Search Test ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    [Test]
    procedure Scenario_AC01_EveryProjectsType_HasIcelandicKeywordsInDescription()
    var
        Impl: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        MessageType: Enum "Message Type ori";
        Names: List of [Text];
        Ordinals: List of [Integer];
        Keywords: List of [Text];
        Name: Text;
        Keyword: Text;
        EnglishKeywords: Text;
        Description: Text;
        OriginalLanguage: Integer;
        Found: Boolean;
        Count: Integer;
    begin
        // Issue #115 | Time: no date dependency | Risk: catalogue grows in later issues
        OriginalLanguage := GlobalLanguage();
        Names := MessageType.Names();
        Ordinals := MessageType.Ordinals();
        foreach Name in Names do
            if (Ordinals.Get(Names.IndexOf(Name)) >= 70013400) and (Ordinals.Get(Names.IndexOf(Name)) <= 70013599) then begin
                MessageType := Enum::"Message Type ori".FromInteger(Ordinals.Get(Names.IndexOf(Name)));
                Impl := MessageType;
                Discovery := MessageType;
                GlobalLanguage(1033);
                EnglishKeywords := Discovery.GetKeywords();
                GlobalLanguage(1039);
                Assert.AreNotEqual('', Discovery.GetKeywords(), 'Icelandic keywords missing for ' + Name);
                Assert.AreNotEqual(EnglishKeywords, Discovery.GetKeywords(), 'Icelandic keywords copy the English list for ' + Name);
                Description := LowerCase(Impl.GetDescription());
                Assert.IsTrue(StrLen(Description) <= 250, 'Icelandic description exceeds 250 characters for ' + Name);
                Keywords := LowerCase(Discovery.GetKeywords()).Split(',');
                Found := false;
                foreach Keyword in Keywords do
                    if (DelChr(Keyword, '<>', ' ') <> '') and Description.Contains(DelChr(Keyword, '<>', ' ')) then
                        Found := true;
                Assert.IsTrue(Found, 'Icelandic description contains none of the Icelandic keywords for ' + Name);
                Count += 1;
            end;
        GlobalLanguage(OriginalLanguage);
        Assert.IsTrue(Count > 0, 'No Projects message type was checked');
    end;

    [Test]
    procedure Scenario_Amend_SharedEnglishKeywords_KeepTypeSpecificIcelandicPhrases()
    var
        OriginalLanguage: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        AssertKeywords("Message Type ori"::"Projects.Project.Create", 'verkefni, verkefnis, verkhluti, áætlunarlína, stofna, nýtt verkefni, stofna verkefni');
        AssertKeywords("Message Type ori"::"Projects.PlanningLine.Create", 'verkefni, verkefnis, verkhluti, áætlunarlína, stofna, áætlunarlínur verkefna');
        AssertKeywords("Message Type ori"::"Projects.Task.Create", 'verkefni, verkefnis, verkhluti, áætlunarlína, stofna, nýja verkhluta');
        AssertKeywords("Message Type ori"::"Projects.PlanningLine.Update", 'verkefni, verkefnis, verkhluti, áætlunarlína, uppfæra, áætlunarlínur verkefna');
        AssertKeywords("Message Type ori"::"Projects.Task.Update", 'verkefni, verkefnis, verkhluti, áætlunarlína, uppfæra, verkhluta verkefnis');
        AssertKeywords("Message Type ori"::"Projects.Project.Update", 'verkefni, verkefnis, verkhluti, áætlunarlína, uppfæra, verkefnishaus');
        GlobalLanguage(OriginalLanguage);
    end;

    [Test]
    procedure Scenario_Amend_TimeSheetSelection_MatchesCatalogueInBothLanguages()
    var
        OriginalLanguage: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        AssertTimeSheetSelections();
        GlobalLanguage(1039);
        AssertTimeSheetSelections();
        GlobalLanguage(OriginalLanguage);
    end;

    [Test]
    procedure Scenario_130_AC01_AC02_TimeSheetHelp_UsesBcEntityNames()
    var
        Contract: Interface "Msg Contract ori";
        Overview: Text;
        Notes: Text;
        OriginalLanguage: Integer;
    begin
        // Issue #130 | Time: no date dependency | Risk: localized entity names drift from BC.
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        Contract := "Message Type ori"::"Projects.TimeSheetLine.Set";
        Contract.GetOverview(Overview);
        Contract.GetNotes(Notes);
        GlobalLanguage(OriginalLanguage);
        Assert.IsTrue(Overview.Contains('(verkefni, forði, fjarvist eða þjónusta)'), 'Line types use the BC Icelandic entity names.');
        Assert.IsTrue(Notes.Contains('þegar verkefninu er breytt'), 'Project uses the definite dative form.');
        Assert.IsFalse(LowerCase(Overview + Notes).Contains('auðlind'), 'Legacy Resource terminology must not appear.');
    end;

    [Test]
    procedure Scenario_130_AC01_InvalidInputHelp_UsesResourceInflections()
    var
        Contract: Interface "Msg Contract ori";
        Errors: JsonArray;
        ErrorText: Text;
        OriginalLanguage: Integer;
    begin
        // Issue #130 | Time: no date dependency | Risk: error chapters retain old inflections.
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        Contract := "Message Type ori"::"Projects.Absence.Register";
        Contract.GetErrors(Errors);
        Errors.WriteTo(ErrorText);
        GlobalLanguage(OriginalLanguage);
        Assert.IsTrue(ErrorText.Contains('Forðinn er ekki tengdur við starfsmann.'), 'Invalid employee relationship uses masculine agreement.');
        Assert.IsTrue(ErrorText.Contains('Tengdu forðann við starfsmann í BC.'), 'Recovery uses the definite accusative form.');
        Assert.IsTrue(ErrorText.Contains('forðanúmer'), 'Resource number uses the BC compound.');
        Assert.IsFalse(LowerCase(ErrorText).Contains('auðlind'), 'Error chapters must use Forði.');
    end;

    [Test]
    procedure Scenario_130_AC02_AC03_WipAndEnglish_ArePreserved()
    var
        Impl: Interface "Msg Interface ori";
        Contract: Interface "Msg Contract ori";
        Discovery: Interface "Msg Discovery ori";
        Overview: Text;
        Description: Text;
        Keywords: Text;
        OriginalLanguage: Integer;
    begin
        // Issue #130 | Time: no date dependency | Risk: replacing Project also changes general work/WIP.
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        Impl := "Message Type ori"::"Projects.WIP.Calculate";
        Discovery := "Message Type ori"::"Projects.WIP.Calculate";
        Description := Impl.GetDescription();
        Keywords := Discovery.GetKeywords();
        GlobalLanguage(1033);
        Contract := "Message Type ori"::"Projects.TimeSheetLine.Set";
        Contract.GetOverview(Overview);
        GlobalLanguage(OriginalLanguage);
        Assert.IsTrue(Description.Contains('verk í vinnslu'), 'WIP keeps the general work term.');
        Assert.IsTrue(Keywords.Contains('verkefni, verkefnis, verk í vinnslu'), 'Project keyword changes while WIP remains.');
        Assert.IsFalse(Keywords.Contains('verkefni, verk,'), 'Project must not retain the legacy entity alias.');
        Assert.IsTrue(Overview.Contains('(project, resource, absence or service)'), 'English entity names stay unchanged.');
    end;

    local procedure AssertKeywords(MessageType: Enum "Message Type ori"; Expected: Text)
    var
        Discovery: Interface "Msg Discovery ori";
    begin
        Discovery := MessageType;
        Assert.AreEqual(Expected, Discovery.GetKeywords(), 'Keywords must belong to this message type.');
    end;

    local procedure AssertTimeSheetSelections()
    begin
        AssertSelection("Message Type ori"::"Projects.TimeSheetLine.Set", 'Projects.TimeSheetLine.Set');
        AssertSelection("Message Type ori"::"Projects.TimeSheet.Submit", 'Projects.TimeSheet.Submit');
        AssertSelection("Message Type ori"::"Projects.TimeSheet.Approve", 'Projects.TimeSheet.Approve');
    end;

    local procedure AssertSelection(MessageType: Enum "Message Type ori"; Name: Text)
    var
        Impl: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
    begin
        Impl := MessageType;
        Discovery := MessageType;
        Assert.AreEqual(Name + ': ' + Impl.GetDescription(), Discovery.GetSelectionDescription(), 'Selection and catalogue descriptions must match.');
    end;

}
