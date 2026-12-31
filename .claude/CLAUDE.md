# Bifrost Projects

- Namespace: `Origo.Bifrost.Projects`
- Test namespace: `Origo.Bifrost.Projects.Test`
- Object range: 70013400–70013599 (app; whole Public 4 block, Gunnar 12.11.2026 #34, widened for #52 after Shopify left; usage objects take 70013400–70013499). Tests use 97100–97199 (full) and 95000–95099 (#270, Architect 30.12.2026). The previous Public 3 range was 70009200–70009249.
- Foundation dependency: Bifrost Foundation 28.0.15.0 (#106)
- Permissions: PermissionSetExtension only onto `BIFROST Read ori` / `BIFROST Full ori`
- No own assignable permission set; no `Setup ori` tabledata grants (exception below)
- #83 field visits use assignable `PROJ VISIT ori` (70013443) together with `BIFROST Read ori` and `PROJ TS SELF ori`. It holds the visit table and the Base App read grants the visit needs (job, task, planning line, work type, resource) plus usage-line RIM. No journal tabledata. `PROJ FIELD TECH ori` (owned by #82) includes `PROJ VISIT ori`. Do not recreate `PROJ FIELD TECH ori` here. Object ids 70013429–70013432 and tests 97184–97185 belong to #82.

## Deviations

- #38: three role sets for time-sheet self-service, Architect 18.11.2026. `PROJ TS SELF ori` (70013586), `PROJ TS APPROVER ori` (70013587) and `PROJ TS POST ori` (70013588) are assignable and assigned together with `BIFROST Read ori`. Ruling C (Architect, 18.11.2026, PR #57) replaced "indirect only": the sets are convenience bundles with direct tabledata. Role separation for approval is the sheet's approver identity; posting is separated by journal/posting rights; the sets are bundles. The Read/Full extensions and the owner/approver checks in code stay.
- #33 admin time-sheet types need PROJ TS ADMIN ori for Base App tabledata (AS0110 fix, Architect 18.11.2026). `PROJ TS ADMIN ori` (permission set 70013589) is assignable and is assigned together with `BIFROST Full ori`. It holds the 27 Base Application tabledata grants and the `Create Time Sheets` report grant that `Projects TimeSheet Full ori` had, at the same levels; the extension keeps only this app's codeunits (#65).
- #52 usage types need PROJ USAGE ori for Base App tabledata (same AS0110 fix, Architect 18.11.2026, PR #66 comment 6980138913). `PROJ USAGE ori` (permission set 70013402) is assignable and is assigned together with `BIFROST Full ori` (or `BIFROST Read ori` for `Projects.Usage.List`). It holds the 16 Base Application tabledata grants that `Projects Usage Full ori` and `Projects Usage Read ori` had, at the same levels; both extensions keep only this app's objects. No Base App grant lives in a permission set extension anywhere in Projects.

## Issue 78 object ledger

- Codeunit 70013419 `Proj. Task Indent Impl ori` (renumbered from 70013406 after #75 took it; 70013406-70013409 are claimed by PR #88, 70013417-70013418 belong to #76): native task indentation, shared write transaction.
- Enum value 70013406 `Projects.Task.Indent` in `Projects Message Types ori`.
- Test codeunits 97169 `Proj. Task Indent Tests ori` and 97170 `Proj. Indent Perm Tests ori`; test-only permission set 97170 `ProjIndentNative ori` (all renumbered from 97114/97115 after #75 took them). No assignable role added.

## #76 object ledger

- Codeunit 70013417 `Proj. Shift Dates Impl ori`: contract and validation.
- Codeunit 70013418 `Proj. Shift Dates Process ori`: atomic native date batch.
- Enum value 70013533 `Projects.PlanningLine.ShiftDates`.
- Test codeunits 97167 `Proj. Shift Dates Tests ori`, 97168 `Proj Shift Date Perm Tests ori`.
- Architect ruling 20.11.2026: plain write, no expectedCount; refuse transferred/invoiced lines.
## Object ledger — issue #77

- Codeunit 70013420: `Proj. Item Cost Impl ori` (renumbered from 70013419 after Projects.Task.Indent took it on main). 70013417 stays `Proj. Shift Dates Impl ori` (Architect ruling 20.11.2026). Also 70013407 `Proj. Item Cost Process ori`, 70013408 `Projects Item Cost ori`, 70013409 `Proj. Item Cost Confirm ori`.
- Enum value 70013552: `Projects.ItemCost.Update`.
- Tests: codeunits 97156 `Projects Item Cost Tests ori`, 97157 `Proj. Item Cost Perm Tests ori`.

## Object ledger — issue #75

- Codeunit 70013406: `Proj. WIP Reverse Impl ori`; enum value 70013400: `Projects.WIP.Reverse`.
- Tests: codeunit 97114 `Projects WIP Reverse Tests ori`, codeunit 97115 `Proj. WIP Reverse Fixture ori`, enumextension/value 97114 `Proj. WIP Fixture Types ori` / `Test.WIP75.Seed` (test app only; no new delete operation).

## Object ledger — issue #183

- Codeunits 70013490 `Proj. WIP Preview Impl ori`, 70013491 `Proj. WIP Preview Run ori` (SingleInstance rollback runner); enum value 70013490 `Projects.WIP.PreviewPost`. `Projects.WIP.Post` also implements `Msg Confirm ori` (count stays 1 project). Tests in 97114 and 97126 (test range is full).

## Issue #79 object ledger

- Codeunits 70013425 `Proj. Task Copy Impl ori`, 70013426 `Proj. Task Copy Process ori`; enum value 70013425 `Projects.Task.CopyFrom`.
- Tests: 97175 `Proj. Task Copy Tests ori`, 97176 `Proj. Task Copy Perm Tests ori`. Test-only nonassignable permission set 97176 `ProjCopyNoInsert ori`. Fixtures: 97177 codeunit, enumextension/value and cleanup page, 97178 seed codeunit (test app only). No new assignable permission set and no delete operation.
- Append-only existing-target copy; task conflicts refuse atomically. Foundation floor remains 28.0.5.0.

## Issue #74 object ledger

- Codeunits 70013424 `Proj. Plan Purchase Impl ori`, 70013421 `Proj. Plan Purchase Proc ori`, 70013422 `Proj. Plan Purchase Result ori`, 70013423 `Proj. Plan Purchase Scope ori` (scoped native subscribers).
- Enum value 70013420 `Projects.PlanningLine.CreatePurchaseOrder`.
- Tests 97171 `Proj. Plan Purchase Tests ori`, 97172 `Proj Plan Purch Perm Tests ori`. Test-only nonassignable permission set 97172 `ProjNoPurch ori` isolates purchase-right refusals. Test fixtures: codeunits 97173/97174, enumextension/value 97173 (seed only) and cleanup page 97173. No new assignable role.
- Gunnar 20.11.2026, comment 7052438484: consume only scratch lines created by this call; refuse before calculation if caller has existing order-planning lines. Architect: one operation with rollback-only preview.

## Issue #82 — technician reads and role

- Gunnar 20.11.2026: assignable PROJ FIELD TECH ori (70013403), assigned with BIFROST Read ori. Includes the PROJ TS SELF ori bundle, native project/planning/site/stock reads and TS Usage Line ori RIM; no journal data or Job/Job Task/Job Planning Line writes. PROJ USAGE ori unchanged.
- Codeunits 70013429–70013432: MyDay/VisitBrief implementations, shared manager and contract. Message enum values 70013427/70013428. Test 97184; test fixture codeunit, enumextension/value and cleanup page 97185.
- Architect 21.11.2026: implement and open the PR now; AC06 SaaS Team Member Effective Permissions receipt is NOT_RUN until the user is provisioned on 23 November.
## Issue #81 object ledger

- Codeunits 70013427 `Proj. Plan Journal Impl ori` and 70013428 `Proj. Plan Journal Proc ori`; enum value 70013426 `Projects.PlanningLine.TransferToJournal`.
- Tests 97179 `Proj. Plan Journal Tests ori`, 97180 `Proj. Plan Jnl Perm Tests ori`; nonassignable test permission set 97180 `ProjJnlNoInsert ori`. Fixture codeunits 97181/97182, cleanup test codeunit 97183, test enumextension/value 97181 `Test.PlanJournal81.Seed`.
- Append-only native journal creation, write effect, no confirmation or posting gate. Enables Usage Link and preserves existing journal lines. Foundation minimum stays 28.0.5.0.

## Issue #83 object ledger

- Table 70013433 `Proj. Field Visit ori`. Enums 70013434 `Proj. Visit Status ori`, 70013435 `Proj. Visit Kind ori`.
- Codeunits 70013436 `Proj. Visit Start Impl ori`, 70013437 `Proj. Visit Stop Impl ori`, 70013438 `Proj. Visit Complete Impl ori`, 70013439 `Proj. Visit Mgt ori`, 70013440 `Proj. Visit Runner ori`, 70013441 `Proj. Visit Contract ori`, 70013442 `Proj. Visit Restrict ori`.
- Enum values 70013433 `Projects.Visit.Start`, 70013434 `Projects.Visit.Stop`, 70013435 `Projects.Visit.Complete`.
- Permission set 70013443 `PROJ VISIT ori`. Tests 97186 `Proj. Visit Tests ori`, 97187 `Proj. Visit Perm Tests ori`.
- Projects Setup fields: Travel Work Type Code, Mileage Resource No., Rounding Minutes, Client Time Tolerance Hours, Allow Unplanned Tasks. Zero rounding means one minute and zero tolerance means 24 hours, so existing rows keep working. The message path does not insert the setup row.

## Issue #87 object ledger

- Tables 70013444–70013445; status enum 70013446; page 70013447; codeunits 70013448–70013456; message enum values 70013444–70013447. Tests 97198 (follow-up), 97189 (permissions), fixture codeunit and enumextension 97190. Setup field 87 is Follow-up Task Increment.
- Technician follow-up grants extend the existing PROJ FIELD TECH ori with RIM on the two app tables, without native task/planning writes. Read/Full extensions grant feature objects; no new assignable role. GetEffectivePermission checks insert/modify without demanding delete.
- Request/List retain technician ownership; managers use native project rights plus the Project Manager / Person Responsible association. Convert uses the typed Projects Write ori creation helpers inside a single rollback boundary; preview stores only session-local output before intentional rollback.
- AC06 remains NOT_RUN; the stacked PR targets feat/83-visit-start-stop-complete and receives pr:on-hold for the #82 Team Member spike after hand-over work is complete.
## Issue #84 object ledger

- Table 70013470 `Proj. Technician Setup ori`, page 70013471, codeunits 70013472-70013476 (`VisitItem Reg Impl`, `VanStock Get Impl`, `Van Mgt`, `Van Runner`, `Van Contract`), enum values 70013470 `Projects.VisitItem.Register` and 70013471 `Projects.VanStock.Get`. Test 97188 `Proj. Van Tests ori`. Stacked on #83 (reuses `Proj. Visit Runner ori` FindOpenLine/CreateJobLine, now internal).
- `TS Usage Line ori` fields 21-25 are additive. Ambiguous input answers status `Ambiguous` and writes nothing.

## Issue #86 object ledger

- Codeunits 70013460–70013466: visit report/sign-off implementations, signature manager/transaction, lock guard, contract and native manager unlock. Report 70013460; enum values 70013460/70013461. Fields 23–33 on visit table 70013433. Tests 97194–97196; test-only ownership probe page 97197; test seed enumextension/value 97196.
- Foundation floor 28.0.13.0: first merged NormalizeMetadata source (core da140213). No feature-app dependency. PROJ FIELD TECH ori gains Contact read; native manager unlock checks Projects Setup write capability as well as its Full-only execute grant.

## Issue #117 object ledger

- Page extension 70013504 `Bifrost Projects Setup ori`: Related menu setup link; no permission grants. #342 adds Technician Setup (Setup), because that page, Time Sheet Usage Lines, Projects Setup and the setup guide have `UsageCategory = None`.
- #347: page extensions 70013505 `Time Sheet Card Usage ori` (973), 70013506 `Mgr. Time Sheet List Usage ori` (953) and 70013507 `Time Sheet Arc. Card Usage ori` (975) add **Usage Lines**, which opens page 70013400 for that time sheet. Tests extend 97191.
- Tests in codeunit 97191 `Projects Domain Tests ori` (the 97100–97199 test range is full): Related-menu TestPage invocation in both languages, including missing setup.

## Issue #128 object ledger

- Test codeunit 97132 `Proj. Own Line 128 Tests ori`; no new product objects or permission grants.

## Translations — is-IS glossary (#130)

- BC **Resource = Forði**: forði (nominative), forða (accusative/dative/genitive), forðar (nominative plural), forðann/forðinn/forðanum/forðans (definite forms); compounds use forða-, e.g. forðanúmer, forðaflokkur, forðauppsetning. Match adjective gender and case.
- BC **Project / Job = Verkefni**: verkefni, verkefnið, verkefninu, verkefnis, verkefna; compounds use verkefna-, e.g. verkefnalína and verkefnaáætlun. Keep verkhluti for Project Task.
- Keep verk only for work in general, including verk í vinnslu (WIP); do not use it as a Project alias in captions, help, errors or search keywords.
- The AL `Comment = 'is-IS=…'` text is authoritative. Compile, run `tools/Update-IcelandicXlf.ps1`, then `tools/Test-IcelandicXlfInSync.ps1`; keep English source text unchanged for terminology-only corrections.

## Issue #135 object ledger

- Codeunits 70013458 `Projects App Status Subs ori` (event subscriber only) and 70013459 `Projects App Status ori` (read-only setup status computation). Execute grants extend Foundation Read/Full.
- Tests extend existing codeunit 97191. Foundation floor 28.0.22.0 introduces the public Help Apps event and builder (#1748).
- Foundation floor 28.0.26.0 (#264): the `App Registry ori`.AddApp overload with `HttpRequired`. Projects registers false; add the flag deliberately if an outbound HttpClient call is ever added.

## Issue #143 object ledger

- Codeunit 70013467 `TS Read Restrict ori`: closes the nine time sheet tables to generic readers by default and supplies localized dedicated-reader guidance. Tests extend 97144, 97142 and 97145; setup-help coverage extends 97191.

## Issue #176 object ledger

- Codeunit 70013494 `Proj. Caller Resource ori` (internal): shared caller-resource rule (Bifröst user setup Resource No., else the single owned resource). Execute grants in Read/Full extensions and `PROJ VISIT ori`. Tests extend 97184, 97186, 97188, 97198 and 97160. The setup step reads the public Foundation getter `"Caller User Setup ori".GetCallerResourceNo()` (Foundation 28.0.26.0).

## Issue #326 object ledger

- No new app objects. Guards 70013455, 70013503 and 70013545 lift in Foundation setup mode (Gunnar 27.12.2026: everything a take-over needs opens). 70013405, 70013442, 70013577 and 70013578 stay closed. Tests extend codeunit 97124 (the 97100–97199 range is full, open PRs included).

## Issue #270 object ledger

- Enum extension 70013492 `Projects Event Types ori` on Foundation's `Bifrost Event Type ori`: values 70013492, 70013493, 70013495.
- Codeunits 70013492 `Projects Events ori` (the only place that reports; every write of a usage, visit or follow-up status must call it after the write), 70013493 `Proj. Visit Completed Evt ori`, 70013495 `Proj. Follow-up Status Evt ori`, 70013496 `TS Usage Status Evt ori`.
- No catch around the listener, no extra Commit, `IsSyncAllowed` false (ruling 8226167292). Never add names, resources, quantities, notes, comments or approvers to the values.
- Tests: 95000 `Proj. Event Listener ori` (manual listener), 95001 `Proj. Event Fixture ori`, 95002 to 95005 (usage, visit and follow-up, contract, rights).
