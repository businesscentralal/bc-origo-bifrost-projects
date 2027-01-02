# Changelog

## Unreleased

### #354

- Tests only, no change in behaviour. The stored project and invoice currency are now checked after `Projects.Project.Create` and `Projects.Project.Update` with the currency omitted, empty and sent, with and without a new bill-to customer: an empty `currencyCode` stores local currency, also when the customer has its own currency.
- Tests extend 97158, in 1033 and 1039. No new object IDs; no docs impact.
### #353

- Help only, no change in behaviour. The `description` parameter of a planning line no longer promises that an omitted description is always kept on an update. It now says that sending `type` or `no` can replace or clear the text, and that `description` in the same call keeps or sets it. On a new line an omitted description comes from the record in `no`. Each message type shows only what applies to it: `Projects.PlanningLine.Create/Update`, and the nested planning lines of `Projects.Project.Create/Update` and `Projects.Task.Create/Update`. The notes of `Projects.PlanningLine.Update` say that `type` clears `no` and `description`.
- Tests extend 97101, in 1033 and 1039. No new object IDs.

### #352

- Help only, no change in behaviour. The `type` parameter of a planning line now says what happens when it is omitted: a new line gets `Resource`, and an existing line keeps its current type. Each message type shows only what applies to it: `Projects.PlanningLine.Create/Update`, and the nested planning lines of `Projects.Project.Create/Update` and `Projects.Task.Create/Update`.
- Tests extend 97101, in 1033 and 1039. No new object IDs.

### #350

- Maintenance: the build now runs CodeCop and UICop on the app and the test app, so their warnings show in the build log. No change in behaviour; no new object IDs; no docs impact.

### #270

- Projects reports three events that a listener such as Orchestrator can start a playbook from: **Field Visit Completed**, **Follow-up Request Status Changed** and **Time Sheet Usage Status Changed**. Each change of status gives one event; posting previews, unchanged statuses and refused requests give none. The events hold project, task and status only, no personal data. Without a listener nothing changes. See `docs/projects.md`, "Events that can start a playbook".
- A temporary item, resource or project ledger entry no longer marks a usage line as posted.
- New app objects: enum extension 70013492 (values 70013492, 70013493 and 70013495) and codeunits 70013492, 70013493, 70013495 and 70013496. New test codeunits 95000-95005; the test app now also uses 95000-95099. Needs Foundation 28.0.26.

### #344

- Help only, no change in behaviour. The 22 message types that had no `examples` chapter now show a request and its answer, in English in both languages: `Projects.Project.Update/Copy/SetStatus`, `Projects.Task.Create/Update`, `Projects.PlanningLine.Create/Update`, `Projects.Statistics.Get`, `Projects.BudgetVsActual.Get`, `Projects.Usage.Get/Link/Register/Submit/Approve/Reject/Transfer/Reverse/List` and `Projects.WIP.Calculate/Get/PreviewPost/Post`. The `Projects.WIP.Post` example sends `expectedCount` 1 and tells the caller to run `Projects.WIP.PreviewPost` first.
- Tests send every new example in English and Icelandic and compare the answer with the help; a test in 97191 fails when a Projects type has no examples. The tests free the numbers in the examples first, so they also pass where a project, time sheet or usage entry has such a number. Tests extend 97101, 97106, 97109, 97153 and 97191, with shared helpers in 97102. No new object IDs; no docs impact.

### #309

- Help only, no change in behaviour. The help of `Projects.TimeSheet.Create` says that `startingDate` must be the first day of a time sheet week in an open accounting period, and the example tells the caller to replace the date and the resource number.
- Tests extend 97144. No new object IDs; no docs impact.

### #305

- Help only, no change in behaviour. The help of `Projects.Project.Update`, `Projects.Task.Create/Update/CopyFrom/Indent`, `Projects.Quote.Send`, `Projects.PurchaseLine.Link`, `Projects.ProjectArchive.Get`, `Projects.Report.Get`, `Projects.Statistics.Get` and `Projects.TimeSheet.Get/Submit/Approve/Reject/Reopen/Archive/PreviewPost/TransferToJournal/Post` lists every code and top-level field these types return, each code once and with the condition that causes it. `Projects.Task.CopyFrom` no longer lists confirmation codes, and `Reopen` and `Archive` no longer list codes they cannot return. The `Projects.TimeSheet.Post` example sends `expectedCount` and says how to read the number first.
- Tests compare real answers with the help in English and Icelandic, among them the Post example with confirmation turned on. New shared test helpers in 97102. No new object IDs.

### #301

- `Projects.PurchaseLine.Link` names the value that is wrong and gives a next step that fits it. An unknown document is refused on `documentNo`, an unknown line on `lineNo`, an unknown project on `projectNo` and an unknown task on `taskNo` (`RecordNotFound`). A total or heading task asks for a posting task. A planning line that does not fit the purchase line (type, No., Usage Link off, or created by the system) is refused with `InvalidParameter` on `planningLineNo` before anything is written; before, the raw Business Central error came back. The refusals for a blocked project and for `lineType` against a planning line have their own texts; their codes and parameters are unchanged. Repeating an existing link still returns `changed: false`.
- The errors help of the type lists each code once and says when it occurs. Tests extend 97124, in 1033 and 1039. No new object IDs; no docs impact.

### #347

- **Usage Lines** (**Notkunarlínur**) on **Time Sheet Card**, **Manager Time Sheet List** and **Time Sheet Archive Card** opens **Time Sheet Usage Lines** with the lines of that time sheet only. It is shown to users with the right to the page.
- New page extensions 70013505, 70013506 and 70013507; tests extend 97191.

### #342

- **Projects Setup**, **Set up Bifrost Projects**, **Technician Setup** and **Time Sheet Usage Lines** are no longer found in search (`UsageCategory = None`). **Project Follow-up Requests** stays searchable.
- The **Bifröst** page has a new action, in English and Icelandic: **Technician Setup** under **Setup**, also under **Related**. It is shown to users with the right to the page. Projects Setup opens from the Bifröst page as before, and the guide from Projects Setup and Assisted Setup.
- Changed objects: pages 70013400, 70013471, 70013482 and 70013500, page extension 70013504; tests extend 97191. No new object IDs.

### #291

- `Projects.Project.Create` with `tasks` or `copyTasksFrom` without `billToCustomerNo` answers `MissingParameter`; the copy example in the help now sends it (#291).

### #306

- `Projects.ResourceCapacity.Get` returned `timeSheetHours` 0 for time sheets made by standard code. The hours are now found through the resource on the open and archived time sheet header, and only the days inside each period count. Every status and line type counts, absence too.
- The call now also needs read access to `Time Sheet Header` and `Time Sheet Header Archive`; a caller without it is refused. Test objects: test permission sets 97102 and 97103.
### #298

- `Projects.TimeSheet.Post` refuses a project journal batch that has a number series and already holds lines waiting to be posted: `PreconditionFailed`, parameter `journalBatch`. Nothing is posted and no number is used; post or delete the waiting lines, or send a `journalBatch` without waiting lines. Before, the call took numbers after the waiting lines, which then could not be posted. A batch without a number series works as before. `PreviewPost` and `TransferToJournal` are unchanged.
- A batch that is already stuck is not repaired: correct the document numbers of the waiting lines once in the project journal.
- The help of `Projects.TimeSheet.Post` says what happens with waiting lines. No new object IDs.

### #302

- `Projects.TimeSheet.Post` checks rights, parameters, journal, identifiers, dates, `documentNoMethod` and the batch before it counts for confirmation. A call that cannot run gets the same refusal with and without `expectedCount`, instead of `ConfirmationRequired` for 0 lines. Valid input that matches no hours is unchanged. No new object IDs.

### #326

- Foundation setup mode opens more tables for a take-over (Gunnar 27.12.2026). While setup mode is active for a source approved in the window, `Data.Records.Set` writes `Projects Setup ori`, the project link of purchase lines (Job No., Job Task No., Job Line Type and Job Planning Line No.) and every field of `Proj. Follow-up Request ori` and `Proj. Follow-up Req. Line ori`. Requests of other people and decided requests can be written too. A line still needs an existing request. A written Status creates no task or planning line.
- Outside setup mode, after the window and for a source that was not approved in it, the same calls are refused with the same code and hint as before. The hint is silent while the guard is lifted. Explicit Field Access rows, permissions and validation in Business Central still apply.
- Field visits and signatures, usage lines, time sheets, their details, archives and posting entries stay closed.
- The restriction events do not name the message type that asks. In setup mode the opened fields are therefore also open to the other Foundation types that read the same events, for example notes and change log restore, and `Help.Fields.Get` shows them as writable.
- The Setup Mode wizard describes this scope in English and Icelandic. Changed codeunits 70013455, 70013503 and 70013545; tests extend 97124. No new object IDs.
### #296

- The help of the planning line, project, follow-up and day plan message types now matches what their calls return. It lists `UnknownParameter` (PlanningLine.Create and Update, Project.Create, Copy and SetStatus), `request` (FollowUp.Request, Convert and Reject), `currency` (BudgetVsActual.Get) and `projectNo` (PlanningLine.CreatePurchaseOrder, Project.Archive). Every response field has a description.
- The errors chapters of the FollowUp types, PendingApproval.Get, MyDay.Get, ItemUsage.Post, PlanningLine.CreatePurchaseOrder, PlanningLine.TransferToJournal and Project.Archive say when each code occurs, once per code and in English. Codes that a type cannot return are gone: `ConfirmationRequired` and `ConfirmationMismatch` (CreatePurchaseOrder), `MissingParameter` (MyDay.Get, FollowUp.List), `InvalidParameter` (Project.Archive), `ConflictingIdentifiers` (FollowUp.Reject) and `BusinessCentralError` (FollowUp.List).
- Each FollowUp type lists only its own fields and shows a full example answer. The help of `Projects.PlanningLine.Update`, and of the nested planning lines in `Projects.Project.Update` and `Projects.Task.Update`, says that a new quantity on an existing line runs the standard price lookup, and advises sending `unitCost` and `unitPrice` in the same call.
- Tests compare the codes and top-level fields that real calls return with the help, in 1033 and 1039. No request, refusal or response behaviour changes.

### #300, #290, #292

- Unknown project, task, customer and currency numbers in project writes and in `Projects.Statistics.Get` / `Projects.BudgetVsActual.Get` answer `RecordNotFound` with `parameter`, `received` and `nextStep`. A task that exists answers `PreconditionFailed` on `taskNo` (`tasks.taskNo` when nested). A wrong date order answers `InvalidParameter` on the date, and both dates can move to a later period in one call.
- `Projects.Project.Create` with `currencyCode` creates the project with that currency (#290).
- `Projects.Project.Copy` refuses a `fromTaskNo` or `toTaskNo` that is not a task of the source project instead of creating an empty project (#292).
- No new objects.
### #303

- `Projects.Report.Get` with report `analysis` and format `json` leaves out every task whose eight amounts are all zero, also heading and total tasks, as the help says. A project with no amounts gives an empty `rows` list. The PDF is unchanged.
### #289, #293

- `Projects.Absence.Register` refuses hours below 0 or above 24 with `InvalidParameter`, on `quantity` for the short form and on `hours` for the list. The limit is for each entry; 0 and 24 are allowed. Before, such hours were written to the time sheet and could be submitted. The help states the range.
- An unknown key in an `hours` entry of `Projects.Absence.Register` is refused with `UnknownParameter`, for example on `hours.y`. Before, the key was ignored.
- `Projects.MyTimeSheetLine.Set` refuses the same date twice on one line with `InvalidParameter` on `lines.days`, as its help already says, for both `hours` and `days`. Before, only the last value was kept. The same date on two different lines is still allowed.
- A refused call writes nothing, and stored lines are not changed. Tests extend 97132 and 97142. No new object IDs.

### #307, #297

- `Projects.Project.Update` with a new `billToCustomerNo` gives the planning lines the same unit price, line discount and line amount as the change on the Project Card. Before, a line with a number got a 100% line discount and a line amount of 0. There is no repair: check the line amounts of projects whose Bill-to customer was changed with this type. The help of the type says that the planning lines are updated and that the Sell-to customer follows only when it is blank.
- A planning line update that sends `no`, `unitOfMeasureCode`, `quantity`, `unitCost` or `unitPrice` in one call gives the same amounts as separate calls, also for lines nested in `Projects.Task.Update` and `Projects.Project.Update`. Before, the line amount could keep the old price and show a discount that nobody had entered.
- New object: codeunit 70013433 "Proj. Bill-to Update ori"; test codeunits 97133 and 97135.

### #288

- `Projects.ItemUsage.Post` posts usage without a matching planning line on a project with Apply Usage Link, instead of being refused with a question that an API call cannot answer. The usage is not linked and no planning line is created; a matching line is still linked, and only its remaining quantity. A Project Journal posting still asks. The help describes this, lists `ConfirmationRequired`, `ConfirmationMismatch` and `BusinessCentralError`, and its example now sends `expectedCount` 1. Tests extend 97109. No new object IDs.

### #299

- `Projects.TimeSheet.TransferToJournal` with a wrong `expectedCount` answers `ConfirmationMismatch` on `expectedCount`, with the count sent and the count of lines, an empty `blockingErrors` and a next step to preview again. It no longer points at the journal batch. The type help lists the code.

### #312

- A user without a permission set of this app can use the generic data types on unrelated tables again. The guards against generic reads and writes run in the caller's session, and a missing execute right stopped the whole call with "the current permissions prevented the action". Codeunits 70013405, 70013442, 70013455, 70013467, 70013545, 70013577 and 70013578 now have `InherentPermissions = X` and `InherentEntitlements = X`. The same tables and fields are refused as before, no data right is given, and no permission set changes. New test codeunit 97197 `Proj. Guard Rights Tests ori` and test-only permission set 97197 `ProjGuardReader ori`. No new app object IDs; no docs impact.
### #294

- The missing-sheet test fixture opens only the accounting period covering the suggested starting date and restores its original state. Both day and brief scenarios check initially closed and open periods. No new object IDs; no product or docs impact.
- `Projects.MyDay.Get` and `Projects.VisitBrief.Get` return executable `Projects.MyTimeSheetLine.Set` suggestions with the line inside `parameters.lines`. Identical suggestions appear once, including one sheet creation for several visits in the same week. Suggestions create lines without hours. Dispatcher regression tests extend codeunit 97184; no new object IDs and no docs impact.
### #304

- Refusals name the real fault in English and Icelandic: Reject names the rejecting approver and derives comment-length guidance and expected from the native field; Create separates missing, blocked and disabled resources and returns the offending number. Archive reads distinguish missing versions, unknown projects and projects with no archives while preserving archives of deleted projects. Archiving an unknown project asks for an existing number. The touched errors help matches the refusals and stays English. Regression tests extend 97122, 97144 and 97145; no new object IDs, permissions or docs impact.
- The `Projects.TimeSheet.Reject` help and the approver check under lock name rejecting, not approving.

### #310

- A Projects refusal for a missing table right now has a `nextStep` that names the right (read or write) and the table, for example "Ask an administrator for read permission to table 167 "Project"." It applies to every type that uses the shared permission check, among them `Projects.Usage.Get/Link` and `Projects.WIP.Get/Calculate/PreviewPost/Post`. Code and message are unchanged. The refusal for a missing posting permission set names that set in `nextStep`.
- `Projects.WIP.Post` checks permissions before it reads the project, with and without `expectedCount`. A caller without rights gets `PermissionDenied`, also for an unknown project, and no longer a raw permission error.
- The next step for a missing required parameter in `Projects.WIP.Reverse` and the types that share the check says to send the parameter, not the filter, named in the refusal; the help of these types says the same. Tests extend 97107. No new object IDs.

### #314

- `Projects.TimeSheetLine.Set`: the `PermissionDenied` next step and the help (error entry, precondition and `effect.permissionSet`) now name both permission sets that the caller needs, `BIFROST Full ori` and `PROJ TS ADMIN ori`. Before, they named `BIFROST Full ori` only, which grants no time sheet rights. The code, the permission check and the permission sets are unchanged. Tests extend 97103 (both texts, and the same request succeeds with exactly the two sets) and 97163. No new objects; no docs impact.

### #295

- `Projects.FollowUp.Convert` preserves the quantity of descriptive parts in the text planning line description, for example `1.5 x Hose 3 m`, in preview and conversion. Quantity is invariant, always included, and retained when the description is cut to 100 characters. Request contents and item planning lines stay unchanged. Help and in-repo documentation updated; regression tests in 97198, including 1033/1039 parity and long descriptions. No new object IDs.

### #285

- `Projects.Visit.SignOff` and `Projects.VisitReport.Get` now resolve an omitted `resourceNo` like the other visit types (#176): the Resource No. of your Bifröst user setup, otherwise your only resource. A setup resource you do not own is refused with `PermissionDenied`. A `visitId` made by another of your resources is refused with `ConflictingIdentifiers` on `resourceNo`, and `nextStep` says to send the resource of the visit. A visit of a resource you do not own stays `PermissionDenied`. Tests in codeunit 97194, 1033 and 1039. No new object IDs; no docs impact.

### #286

- Test coverage: `Scenario_AC01_MissingDimensions_RefusesNativePosting` in codeunit 97106 no longer looks for the English word `dimension`. It compares the refusal of `Projects.WIP.Post` with the text Business Central itself gives for the missing mandatory dimension in the same session, so it passes in 1033 and 1039 on W1 and Icelandic localizations. No product changes, no new object IDs; no docs impact.
### #280

- `Projects.Usage.Get`, `Projects.Usage.Link`, `Projects.WIP.Get` and `Projects.WIP.Calculate` now return `RecordNotFound` for an unknown `projectNo`, `taskNo`, `entryNo` or `lineNo`, with `parameter`, `received` and an `error` and `nextStep` in the session language. Before, they returned `BusinessCentralError` with an English text. `Projects.Usage.Link` without `lineNo` and without `createPlanningLine: true` returns `MissingParameter` for `lineNo`. The first fault is answered in the order project, task, entry, planning line, and a refused call writes nothing. All other refusals are unchanged. The errors chapter of the four types and `docs/projects.md` match. Tests extend 97101, 97102, 97106 and 97109. No new object IDs.

### #281

- `Projects.Usage.List` refuses a `pending` value that is not true or false with `InvalidParameterFormat`, parameter `pending` and a localized `nextStep`. Before, any other value counted as false and the call answered with the caller's own lines. The texts `true`, `True`, `false` and `False` are still accepted.
- `Projects.MyDay.Get` and `Projects.VisitBrief.Get` refuse a `detail` value that is an object or array with `InvalidParameterFormat`, parameter `detail`, instead of a conversion error. The localized `nextStep` for a wrong `detail` names the only allowed value, `full`.
- Help of both types names `full`. Help of `Projects.VisitBrief.Get` says that the answer is always complete and that `detail` has no effect there. Tests extend 97153 and 97184. No new object IDs.

### #283

- The help of the usage, WIP, WIP method, visit, sign-off and van message types now lists the refusal codes and response fields that their calls return: `UnknownParameter`, `PreconditionFailed` (Usage Submit, Reject and Reverse, WIP.Post), `ConfirmationRequired` and `ConfirmationMismatch` (WIP.Post), `BusinessCentralError` (VisitBrief.Get), and `hasMore`, `taskNo`, `replayed`, `status`, `photoCount` and `reversingJournalLineNo`.
- The visit, sign-off, van and WIP method errors chapters list each code once per type, say when it occurs and are English in every language. Codes a type cannot return are gone (for example `MissingParameter` on `Projects.Visit.Stop`, `PreconditionFailed` on `Projects.VisitReport.Get`). No request, refusal or response behaviour changes.
- Tests compare the codes and top-level fields that real calls return with the help, in 1033 and 1039.
### #282

- `Projects.Usage.Approve`, `Reject`, `Transfer` and `Reverse`: the refusal for a caller who is not the approver no longer says that the time sheet owner can never do it. Message: "The caller is not the approver named on the time sheet." Next step: "Only the approver named on the time sheet can do this." (is-IS updated). Who may approve does not change.

### #279

- Tests only: nine named tests send a valid request through the dispatcher as a caller who holds `BIFROST Full ori` only, in 1033 and 1039, for `Projects.WIP.PreviewPost`, `Projects.Usage.List`, `Submit`, `Approve`, `Reject`, `Reverse`, `Projects.Visit.Stop`, `Complete` and `Projects.TimeSheetLine.Set`. Each requires the localized `PermissionDenied` refusal without business data and without writes, then succeeds with full rights. No new objects and no product change.
### #284

- Visit summaries (`Projects.Visit.Stop`, also with `discard`, `Projects.Visit.Complete`, `Projects.Visit.SignOff`, `Projects.VisitReport.Get`): dates are written `YYYY-MM-DD` in both languages, numbers use the decimal separator of the message language (a comma in Icelandic), and the Icelandic completion summary has a space before the mileage sentence. Response fields are unchanged. No new object IDs.

### #271

- Test package: a standalone compile with CodeCop, AppSourceCop and UICop now passes with 0 errors and 0 warnings. `test/app.json` gains `TranslationFile`, `contextSensitiveHelpUrl` and `supportedLocales`; new `test/AppSourceCop.json` (affix `ori`), `test/ruleset.json` (switches off only AS0084 and AS0092, for the test compile) and `test/README.md` (exact local commands). No AL code, object IDs or product package changes.
### #275

- Refusals of missing or malformed Projects input now carry a localized `nextStep` that names the exact JSON path and the value to send (type, maximum length, allowed values, date format or number range), also for nested `tasks[]` and `planningLines[]`. When several errors are collected, each entry in `errors` has its own `nextStep` and the top-level `nextStep` lists the corrections (the first ten, then a pointer to `errors`). Applies to the shared validator behind `Projects.Project.Create/Update/Copy/SetStatus`, `Projects.Task.Create/Update`, `Projects.PlanningLine.Create/Update`, `Projects.Statistics.Get`, `Projects.BudgetVsActual.Get`, `Projects.Usage.Get/Link`, `Projects.WIP.*` and `Projects.TimeSheet.PreviewPost/TransferToJournal/Post`.
- `Projects.Project.SetStatus` without `status` or `blocked`, a `data` value that is not an object, and an unknown `taskNo` in `Projects.BudgetVsActual.Get` also have a `nextStep`. Codes, error order, flattening of a single error, help hint and rollback are unchanged. Tests extend 97101, 97102, 97105, 97108 and 97147. No new object IDs.

### #272

- The errors chapter of 22 message types (`Projects.WIP.Calculate/Get/Post/PreviewPost`, `Projects.Usage.*`, `Projects.Project.Create/Update/Copy`, `Projects.Task.Create/Update`, `Projects.PlanningLine.Create/Update`, `Projects.Statistics.Get`, `Projects.BudgetVsActual.Get`) no longer repeats the `copyTasksFrom` guidance of `Projects.Project.Create`. `RecordNotFound` and `ConflictingIdentifiers` are listed only for the operations that return them and name that operation's own parameters. Where an unknown project, task, entry or line is answered with `BusinessCentralError`, that entry says so. `Projects.WIP.PreviewPost` lists its three `PreconditionFailed` conditions with the next step, and its notes match. Help texts only (English in both languages): no change to behaviour, permissions or the message contract. Tests in codeunits 97101, 97106, 97109 and 97153 compare the help with real refusals in 1033 and 1039; helpers in 97102. No new object IDs; no docs impact.

### #273

- Test coverage: codeunit 97139 sends `Projects.Absence.Register` through the public dispatcher as a caller with `BIFROST Read ori` and every native read but no time-sheet line or detail write, in 1033 and 1039, and asserts `PermissionDenied`, the localized message and `nextStep`, no response data and no writes. New test-only permission set 97101 `TSReadNoWrite ori`. No product changes; no docs impact.

### #274

- Help for `Projects.TimeSheetApproval.Approve` and `Projects.TimeSheetApproval.Reject` no longer says that the caller must not own the time sheet. The configured approver may also be the owner, as the types already allow; a sheet that names another approver is still refused. The three corrected texts are English in both languages, like other help chapters. `docs/projects.md` now says that `Projects.TimeSheetApproval.Get` lists a sheet the caller both owns and approves. Four help tests in codeunit 97160. Texts only: no change to behaviour, permissions or the message contract, and no new object IDs.

### #169

- Show **Projects Setup** under **Setup** in the Bifröst menu bar (**Uppsetning → Uppsetning verkefna** in Icelandic), retaining the existing Related action, destination and permissions. Add `ProjectsSetup_Promoted` to page extension 70013504 `Bifrost Projects Setup ori`; no new object IDs. Raise the product and test Foundation dependency to 28.0.26.0, which provides the Setup group. The PR build takes Foundation from the latest build of core `main` until this app's own release, which goes back to the published Foundation 28.0.26.

### #268

- Test codeunits 97100, 97147, 97148, 97153 and 97154 pass again on a company where an earlier run left rows behind, in en-US and is-IS sessions. 97100 removes leftover TS62 and X38M fixture rows before its snapshot, 97147 removes TS62 rows before its reopen tests and limits its empty Post test to a new resource, 97147 and 97148 read the Foundation licence refusal at run time and no longer copy Foundation's unknown-key sentence, 97153 restores the Change Log Setup (Table) row for `TS Usage Line ori` before it asserts, and 97154 sets the change log state it needs and puts it back. Helpers are in `Projects Test Library ori`. Test app only; no product changes or new object IDs; no docs impact.

### #264

- Projects registers with Foundation using the `AddApp` overload with `HttpRequired = false`: `app/src` has no `HttpClient` (Foundation's licensing calls do not count). The Foundation setup wizard shows the app as Not needed and does not block Next.
- The Projects setup guide shows Not needed (Ekki þörf) when HTTP is off, keeps Enabled when an administrator enabled it, no longer prompts to enable HTTP and no longer says Projects needs HTTP for licensing.
- Foundation dependency floor raised to 28.0.26.0 in both manifests. No new object IDs.
- Until this app is released, the build takes Foundation from the latest build of core `main`. The release work returns it to the published Foundation 28.0.26 (core #1880).

### #265

- Route Help.Fields.Get and Help.Implementation.Get test requests through the licensed dispatcher using Projects Test Library ori. Existing assertions in test codeunits 97145, 97153 and 97163 are unchanged; no Commit or licence mock is added. No product changes or new object IDs; no docs impact.

### #195

- `Projects.FollowUp.Convert` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "Proj. FU Conv Impl ori" (caller guard, audit bifrost-support#86). No `AssertLicense` call was present. Licensed calls through `Message Task ori` / `Dispatcher ori` are unchanged; a direct Impl call is refused with "This operation requires a valid license." and writes nothing. New test `Scenario_195_AC2_DirectConvertImplIsRefused` (97198); the licensed route is covered by `Scenario_AC01_AC02_RequestPreviewConvert`. No new object IDs.
### #217

- `Projects.TimeSheetApproval.Get` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in codeunit 70013586 `TS Approval Get Impl ori` (audit bifrost-support#86). Calls through `Message Task ori` / `Dispatcher ori` are unchanged; a direct Impl call raises the Foundation licence error. No new object IDs.
- Tests (97160 `TS Self Service Tests`): the shared `Execute` helper runs six self-service types through the internal `TS Self Service Mgt ori` entry points (ruling 7870262447); `Projects.TimeSheetApproval.Approve` keeps the Foundation dispatch route from #218 (merge with main); `Projects.TimeSheetApproval.Reject` and `Projects.MyTimeSheet.Get` keep the dispatcher routes from #219 and #215, so their Mgt entries are not used (merge with main); other types keep the interface call. New `Scenario_AC02_217_DirectApprovalGetImplCallIsRefused` and `Scenario_AC03_217_DispatcherApprovalGetSucceeds`.
### #194

- `Projects.FollowUp.List` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "Proj. FU List Impl ori" (bifrost-support#86). Behaviour for licensed callers is unchanged. Tests run List through `Dispatcher ori`; a new test checks the direct Impl call is refused. No new object IDs.
### #219

- `Projects.TimeSheetApproval.Reject`: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "TS Approval Reject Impl ori" (caller guard, audit bifrost-support#86). A direct call without a licensed caller is refused with "This operation requires a valid license." No new object IDs.
### #211

- `Projects.TimeSheet.Archive`: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "TS Sheet Archive Impl ori" (audit bifrost-support#86). A direct call without a licensed caller is refused. No `AssertLicense` call was present. No new object IDs. Tests in 97147 dispatch the archive through Dispatcher ori and add a direct-call refusal test and a dispatched success test.
### #222 — [28.1.4.0], 2026-12-19

- `Projects.TimeSheet.Get` requires a licensed caller before checking the domain, validating input or reading business data. Existing licensed dispatcher calls retain their behavior. Tests extend codeunit 97164 with bilingual direct-call refusal, unchanged response and fixture checks, and dispatcher coverage; disabled-domain tests retain their assertions. No new object IDs or user-facing text; no docs impact.
### #213

- `Projects.TimeSheetLine.CreateFromPlanning`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, so a call that did not come through Message Task is refused with the licence error and writes nothing. No change for licensed callers. No new objects.
### #223

- `Projects.TimeSheetLine.Set`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()` (before the domain gate and version check), so a call that did not come through Message Task is refused with Foundation's licence error and writes nothing. Licensed callers see no change. No new object IDs. Tests (97163): `Scenario_AC02_UnlicensedDirectCall_RefusedWritesNothing`, `Scenario_AC03_ThroughDispatcher_Succeeds`; the type's tests now run through the dispatcher.
### #191

- `Projects.Report.Get` accepts optional `output`: `inline` (default; a missing key or JSON null also means inline; any letter case, no trimming) or `staged`. With `format: pdf` and `output: staged` the response carries `staged: true`, `stagingId` (lowercase GUID), `contentType`, `fileName` (`ProjectActualToBudget-<projectNo>.pdf`, `ProjectAnalysis-...`, `ProjectWipToGL-...`, `ProjectRegister-<registerNo>.pdf`) and `byteSize` (raw PDF bytes) and no `pdfBase64`; chain it as `@N.stagingId`. The row is created through `Blob Staging ori` with Source `Projects.Report.Get`.
- Any other `output` string is InvalidParameter on `output`; a non-string is InvalidParameterFormat; `output: staged` with `format: json` is InvalidParameter (next step: use staged only with pdf). All checks run before any render or write. Inline responses are unchanged.
- Contract (parameters, response fields, errors, notes) and is-IS XLF updated; effect stays `read` but `idempotent` is now false. No new object IDs. Tests extend 97126.
### #207

- `Projects.TimeSheet.Submit` requires a licensed caller before domain, permission, input or native processing. Direct implementation calls raise the Foundation licence error; dispatcher calls retain their behavior. Regression coverage extends existing test codeunits 97148, 97151 and 97103; no new object IDs or user-facing text.
### #216

- `Projects.MyTimeSheet.Submit` refuses an unlicensed direct call: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "TS My Sheet Submit Impl ori" (audit bifrost-support#86). Behaviour for licensed callers is unchanged. No new object IDs; tests extend 97160 (Submit runs through `Dispatcher ori` via a generic `DispatchLicensed` helper; committed fixtures are removed by `CleanupCommittedFixtures`; new `AC02_MySubmit_UnlicensedDirectCall_RefusedWritesNothing`) and 97103 (Submit expects the licence error).
### #200

- `Projects.VisitItem.Register`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()` (before the domain gate), so a call that did not come through Message Task is refused with Foundation's licence error and writes nothing. Licensed callers see no change. No new object IDs. Tests (97188): `Scenario_AC02_Licence_UnlicensedDirectCall_RefusedWritesNothing`; the existing dispatcher-free Register tests now run through the dispatcher (`Scenario_AC01_DescriptionResolves_WritesOpenLine_AndReplays` is the positive test).
### #209

- `Projects.TimeSheet.Reopen`: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "TS Sheet Reopen Impl ori" (audit bifrost-support#86); a direct call without a licensed caller is refused with "This operation requires a valid license." before any work. No new object IDs. Tests extend 97147 "TS Native Bulk Tests" and 97103; existing Reopen tests now run through `Dispatcher ori`.
### #220

- `Projects.MyTimeSheetLine.Set` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "TS My Line Set Impl ori" (70013589), so a direct call that does not come through `Message Task ori` is refused with Foundation's licence error before anything is read or written. Licensed (dispatcher) callers see no change. No new object IDs, no new text.
- Tests: 97132 runs the type through `Dispatcher ori` (Projects Test Library ori) and adds AC02_220_DirectImplCallIsRefused (1033 + 1039) and AC03_220_DispatcherLineSetSucceeds; 97160 dispatches this type; 97103 expects the licence refusal for it.
### #212

- `Projects.TimeSheetLine.CopyFromPrevious`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()` (before the domain gate and version check), so a call that did not come through Message Task is refused with Foundation's licence error and writes nothing. Licensed callers see no change. No new object IDs. Tests (97146): `Scenario_AC02_UnlicensedDirectCall_RefusedWritesNothing`, `Scenario_AC03_ThroughDispatcher_CopiesPreviousLine`; the type's tests now run through the dispatcher.
### #221

- `Projects.MyTimeSheet.Create` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in codeunit 70013591 `TS My Sheet Create Impl ori` (audit bifrost-support#86). Calls through `Message Task ori` / `Dispatcher ori` are unchanged; a direct Impl call raises the Foundation licence error. No new object IDs.
- Tests: the shared `Execute` helper in 97160 `TS Self Service Tests` runs `Projects.MyTimeSheet.Create` through the internal `TS Self Service Mgt ori.ExecuteMyCreate` (ruling 7870022395); other types keep the interface call. New `Scenario_AC02_221_DirectMyCreateImplCallIsRefused` (1033 and 1039) and `Scenario_AC03_221_DispatcherMyCreateSucceeds`. 97103 `Projects Permission Tests ori` expects the licence error for this type.
### #218

- `Projects.TimeSheetApproval.Approve`: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "TS Approval Approve Impl ori" (audit bifrost-support#86). A direct call without a licensed caller is refused with "This operation requires a valid license." before any work. No new object IDs; tests in codeunit 97160 now run Approve through `Dispatcher ori`.
### #197

- `Projects.Visit.Start`: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "Proj. Visit Start Impl ori" (audit bifrost-support#86). A direct call without a licensed caller is refused. No new object IDs. Tests (97186, 97187) dispatch Start through Dispatcher ori and add a direct-call refusal test. The refusal runs in 1033 and in 1039, where the error is compared to Foundation's localized licence text.
### #206

- `Projects.TimeSheet.Reject` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `TS Sheet Reject Impl ori.ExecuteBifrostTask` (codeunit 70013573). Dispatcher calls are unchanged. No new object IDs.
### #215

- `Projects.MyTimeSheet.Get` refuses an unlicensed direct call: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "TS My Sheet Get Impl ori" (audit bifrost-support#86). Behaviour for licensed callers is unchanged. New test codeunit 97136 "TS My Get Licence Tests" (AC02 unlicensed direct call refused, AC03 dispatcher success); existing MyGet tests in 97160 run through the dispatcher and 97103 expects the licence error for this type. No new product object IDs.
### #203

- `Projects.Visit.SignOff` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "Proj. Visit Sign Impl ori" (70013461). No new object IDs. Tests extend 97194: the local `Run` helper sends SignOff through the dispatcher (`Scenario_AC01_SignAndPreview` is the dispatcher positive test); new `Scenario_AC02_DirectCallWithoutLicensedCallerRefused`.
### #208

- `Projects.TimeSheet.Create`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()` (before the domain gate and version check), so a call that did not come through Message Task is refused with Foundation's licence error and writes nothing. Licensed callers see no change. No new object IDs. Tests (97144): `Scenario_208_AC02_UnlicensedDirectCall_RefusedWritesNothing`; `Scenario_AC01_Defaults_CreateNativeHeader` and the other 97144 create tests now run through the dispatcher (AC3/AC4). 97143 AC07 executes through the dispatcher with the BIFROST role and still expects PermissionDenied; 97103 AC01 expects the licence error for this type.
### #214

- `Projects.Absence.Register`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()` (before the domain gate and version check), so a call that did not come through Message Task is refused with Foundation's licence error and writes nothing. Licensed callers see no change. No new object IDs. Tests (97142): `Scenario_AC02_UnlicensedDirectCall_RefusedWritesNothing`; the type's tests now run through the dispatcher (`Absence_Weekday_RegistersLine` is the AC3 success test). Permission tests 97139 and 97103 expect the licence error for the direct call.
### #196

- `Projects.FollowUp.Reject` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "Proj. FU Reject Impl ori" (bifrost-support#86). Behaviour for licensed callers is unchanged. Tests run Reject through `Dispatcher ori`; a new test checks the direct Impl call is refused and writes nothing. No new object IDs.
### #225

- `Projects.TimeSheet.TransferToJournal`: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "TS Transfer Journal Impl ori" (audit bifrost-support#86). A direct call without a licensed caller is refused. No new object IDs. Tests (97147) dispatch the transfer through Dispatcher ori and add a direct-call refusal test and a dispatched success test.

### #199

- `Projects.Visit.Complete`: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "Proj. Visit Complete Impl ori" (audit bifrost-support#86; it is the codeunit's only working public procedure besides the metadata getters, and no `AssertLicense` call existed). A direct call without a licensed caller is refused with "This operation requires a valid license." before any work. No new object IDs; tests in codeunits 97186 and the visit sign suite now run Complete through `Dispatcher ori`.
### #224

- `Projects.TimeSheet.PreviewPost`: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "TS Preview Post Impl ori" (audit bifrost-support#86). A direct call without a licensed caller is refused. No new object IDs. Tests (97147) dispatch the preview through Dispatcher ori and add a direct-call refusal test and a dispatched success test.
### [28.1.4.0] — #210

- `Projects.TimeSheet.Post` requires a licensed caller before domain checks, validation or posting. Licensed dispatcher behavior is unchanged. Tests cover direct-call refusal without ledger, time-sheet-posting or journal writes and preserve existing posting, validation and restricted-role assertions through the dispatcher. No new object IDs or user-facing text; no docs impact.

### #226

- Eleven existing test-only fixture message handlers check the trusted caller before any work. Raw setup/cleanup helpers are internal; unused runnable Pending Seed/Cleanup triggers are removed. Existing fixture variants remain available to component tests. No new objects, message types or user-facing text.

### #205

- `Projects.TimeSheet.Approve` requires a licensed dispatcher caller before checking setup, permissions or input. Direct implementation calls fail before approving any line. Existing approval and rejection tests use the dispatcher; new regression coverage verifies the licence refusal leaves a submitted line unchanged. No new object IDs or public contract changes.
### #204

- `Projects.PendingApproval.Get` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in codeunit 70013568 `TS Pending Approval ori` (audit bifrost-support#86). Calls through `Message Task ori` / `Dispatcher ori` are unchanged; a direct Impl call raises the Foundation licence error. No new object IDs.
- Tests: 97149 `TS Pending Approval Tests` and 97150 `TS Pending Permission Tests` now run through `Dispatcher ori` (same assertions, 1033 and 1039); new `Issue204_AC02_DirectUnlicensed1033` / `1039` check the direct-call refusal and that nothing is written.
### #193

- `Projects.FollowUp.Request` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "Proj. FU Req Impl ori" (audit bifrost-support#86). A direct call that does not come through `Message Task ori` is refused with Foundation's licence error before the domain gate, and nothing is written. Licensed callers see no change. No new object IDs, no new text.
- Tests: `Run` in 97198 now goes through `Dispatcher ori` for every follow-up type, so 97198 and 97189 exercise the licensed route; new `Scenario_193_AC2_DirectRequestImplIsRefused` (97198) calls the Impl directly and checks that no request, request line, project task or planning line is written.
- 97191 `AssertDomainRefusal` and the 97189 no-permission helper also go through the dispatcher; 97189 adds only Foundation's `BIFROST API ori` dispatch set to the empty test set, so PermissionDenied still comes from the handler.
### #198

- `Projects.Visit.Stop` refuses callers that did not come through the licensed message task: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` (audit bifrost-support#86). No new object IDs. Tests: 97186 gains two scenarios; the Stop helper in 97186 and the sign tests now call the native manager.
### #201

- `Projects.VanStock.Get`: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in "Proj. VanStock Get Impl ori" (audit bifrost-support#86); a direct call without a licensed caller is refused with "This operation requires a valid license." before any work. No new object IDs. Tests extend 97188.
### #202

- `Projects.VisitReport.Get` requires a licensed caller: `Argument.AssertIsLicensed()` is the first statement of `ExecuteBifrostTask` in codeunit 70013460 "Proj. Visit Report Impl ori", before the domain gate. A direct call that does not come through `Message Task ori` gets Foundation's "This operation requires a valid license." and writes nothing. Licensed callers see no change. No new object IDs.
- Tests (97194): the shared `Run` helper calls the internal native entry points for `Projects.VisitReport.Get`, `Projects.Visit.SignOff`, `Projects.Visit.Complete` and `Projects.Visit.Stop` (ruling on #217), new `Scenario_AC02_I202_ReportDirectCallUnlicensedRefused` and `Scenario_AC03_I202_ReportThroughDispatcher`.

### #184

- `Projects.Report.Get` with `format: pdf` renders in the caller's language and Format Region for all four reports (actualToBudget, analysis, wipToGL, register): captions follow the message language (Foundation's resolved `lcid`), dates and numbers follow the user's Format Region in User Settings, else the culture of that language (1039 gives is-IS: 15.12.2026, 5.580,00). Language and region are set on the report instance, so the service session is never changed and nothing needs restoring, also when rendering fails. JSON output is unchanged (the dataset renders exactly as before). No new object IDs or public format; the response help text for `pdfBase64` is extended (is-IS in the XLF). Tests extend 97126.
### #182

- UAT round 1 polish. No new object IDs.
- `Projects.Task.Indent` (G1): an End-Total without a Begin-Total, or a Begin-Total without an End-Total, is refused with the app's own PreconditionFailed text (is-IS: Frá-tala / Til-tala the right way round) instead of the native text.
- `Projects.Project.Copy` (G2): an existing `targetProjectNo` is refused before copying (PreconditionFailed, parameter `targetProjectNo`, next step: choose a new number).
- `Projects.PurchaseLine.Link` (G5): `lineType` also accepts `Budget`, `Billable` and `Both Budget and Billable` (case-insensitive); the short forms stay. Help lists both.
- `Projects.Project.SetStatus` (G6): the Errors help names only `projectNo`, `status` and `blocked`. Missing projects remain native `BusinessCentralError` failures; help no longer advertises `RecordNotFound`. Setting `status` to Completed with unposted time sheet lines is refused (PreconditionFailed, parameter `status`, next step lists time sheet no. / line no.) before anything changes (PRJ-20).
- `Projects.WIP.Calculate`: a project without a WIP method is refused (PreconditionFailed, parameter `projectNo`, next step names Projects.WIPMethod.Get) (PRJ-23).
- `Projects.Report.Get` `register` (G8): `entryType` and `type` are English enum names (`Usage`, `Item`) in every language.
- Help chapters stay English only (Gunnar 16.10.2026); runtime refusals and next steps are translated in the is-IS XLF.
### #176

- One caller rule for every `Projects.*` type that resolves the caller's own resource when `resourceNo` is omitted: new internal codeunit 70013494 `Proj. Caller Resource ori` (execute grant in `BIFROST Read ori`, `BIFROST Full ori` and `PROJ VISIT ori`). Order: (a) the Resource No. of the caller's Bifröst user setup when that resource exists, (b) otherwise the single owned resource. A setup resource the caller does not own (or without Use Time Sheet where time sheets are required) is refused with `PermissionDenied`, parameter `resourceNo`, received = the setup Resource No.; a setup Resource No. that names no resource counts as none. Unlike `Help.WhoAmI.Get`, the setup resource must be the caller's own and several owned resources are refused.
- Step (a) reads the caller's own setup Resource No. through the public Foundation getter `"Caller User Setup ori".GetCallerResourceNo()` (core#1914). The `Bifrost Foundation` dependency is raised to 28.0.26.0, the first Foundation version with that getter. Until Foundation 28.0.26 is released, the build resolves Foundation from the latest build of core `main`.
- Changed: several owned resources and no setup resource now answer `ConflictingIdentifiers` with `expected` = the owned numbers, comma-separated in No. order, and the next step "Send resourceNo with one of the listed resources" in every type below:
  - `Projects.MyDay.Get`, `Projects.VisitBrief.Get`: list added (was `ConflictingIdentifiers` without a list). No time sheet requirement.
  - `Projects.Visit.Start`, `Projects.Visit.Stop`, `Projects.Visit.Complete`, `Projects.FollowUp.Request`, `Projects.VisitItem.Register`: same code and list as before, now through the shared rule.
  - `Projects.VanStock.Get`: was a silent first match of the owned time sheet resources; now `ConflictingIdentifiers` with the list. New optional parameter `resourceNo` selects one of the caller's own time sheet resources, with the same checks as `Projects.VisitItem.Register`, so the next step can be followed.
  - `Projects.FollowUp.List` (technician scope): was `PreconditionFailed`; now `ConflictingIdentifiers` with the list. An explicit owned `resourceNo` is accepted when the caller owns several.
  - `Projects.MyTimeSheet.Create`: was `MissingParameter`; now `ConflictingIdentifiers` with the list.
- Help: `Projects.Visit.Start`, `Projects.Visit.Stop`, `Projects.Visit.Complete`, `Projects.VisitItem.Register`, `Projects.VanStock.Get`, `Projects.FollowUp.Request` and `Projects.FollowUp.List` list both refusals (`PermissionDenied` for a setup resource the caller may not use, `ConflictingIdentifiers` for several owned resources). `resourceNo` of `Projects.FollowUp.List` states the setup rule and the difference from `Help.WhoAmI.Get`.
- Unchanged: explicit `resourceNo` handling in the types that already had it, `Projects.PendingApproval.Get`, the approve/reject/post types and visit sign/report.
- Tests extend 97184 (`Caller176_*`) and add a setup-seeded test per resolver path in 97184 (MyDay.Get), 97186 (visit resolver), 97188 (VanStock.Get), 97198 (follow-up resolver) and 97160 (MyTimeSheet.Create): the setup resource wins (AC1), a foreign setup resource is refused (AC3), a stale one counts as none, and an explicit resourceNo wins over a bad setup (AC4). 97188 also follows the next step of `Projects.VanStock.Get` with a listed number and refuses another user's resource; 97184 checks the help of the seven types in en-US and is-IS. The setup is seeded through TestPage "User Setup Editor ori" and restored. No new test object IDs.

### #180

- `Projects.Visit.Stop` takes an optional boolean `discard` (default false; only JSON true or false, anything else is InvalidParameterFormat on `discard`). With `discard: true` the owner ends a running visit, travel or work, without writing hours: the same caller, resource, visitId and `at` checks run, but no travel setup, time sheet, line or 24-hour check, and no time sheet line is written. The visit is stored as Stopped with `Hours Written` 0 and no time sheet reference; the response carries `discarded: true`, `hours: 0` and a summary that no time was recorded. `clientRequestId` replays it like any other Stop. Without `discard` Stop is unchanged.
- A running travel visit that cannot be stopped because the travel work type is missing (Stop, Start `autoStop`, Complete) is refused with a nextStep that names `discard`; a new travel Start without a valid travel work type keeps the setup nextStep and creates no visit (AC1, now covered by tests).
- Start/Stop/Complete Errors list both cases. No new object IDs; is-IS XLF updated. Tests extend 97186.

### #181

- **Behaviour change (Gunnar, 18.12.2026: "G3: Follow BC everywhere"):** every Projects approve/reject type now checks only that the caller is the approver named on the time sheet (Approver User ID), as Business Central does. `Projects.TimeSheetApproval.Approve/Reject` and `Projects.Usage.Approve/Reject` no longer refuse the sheet owner; `Projects.TimeSheetApproval.Get` lists a sheet the caller owns when the caller is also its approver. `Projects.TimeSheet.Approve/Reject` already behaved this way. A caller who is not the named approver is still refused with PermissionDenied.
- Help (en-US source, is-IS translation) on the six types drops "never the owner / never your own sheet" and says that segregation of duties comes from the resource's approver setup in Business Central. The two self-approval refusal texts and their contract entries are removed. No new object IDs. Tests: owner = approver succeeds and non-approver is refused on each type (extends 97145, 97160 TSSelfService and TSUsage tests).
### #183

- `Projects.WIP.Post` (released, version 1) is extended without a breaking change: identity, `expectedCount` (the one project, always 1) and the success fields `status`, `projectNo`, `entries`, `glEntries` stay. New optional `reverseOnly` (default false, as the Post WIP to G/L batch job); true uses the `Projects.WIP.Reverse` eligibility. New answer fields `reverseOnly`, `eligibleCount`, `glEntryCount`, `accounts` (account totals), `registers` (G/L registers and entry ranges of this call) and `registerNo` (only when exactly one register).
- Nothing to post now returns PreconditionFailed with nextStep `Projects.WIP.Calculate` (reverseOnly: nextStep `Projects.WIP.Get`), before confirmation and again under the posting lock; refusals change nothing. `Projects.WIP.Post` implements `Msg Confirm ori` for that order; the count stays 1.
- New read type `Projects.WIP.PreviewPost` (Outbound, effect read, not posting-gated): the same selection and native posting, rolled back; returns `eligibleCount`, `glEntryCount`, `accounts` and `simulatedGLEntries` without entry or register numbers.
- Help notes of `Projects.WIP.Post` are English at 1033 and 1039 (Locked). No assignable role is added; `Projects Full`/`Projects Read` extensions and the test permission set grant the two new codeunits.
- New objects: codeunits 70013490 `Proj. WIP Preview Impl ori` and 70013491 `Proj. WIP Preview Run ori`; enum value 70013490 `Projects.WIP.PreviewPost`. Tests extend 97114 (AC1 native-batch comparison, AC2 refusals, reverseOnly, contract) and 97126 (AC3 wipToGL reconciliation).

### #177

- `Projects.PlanningLine.Create`: `lineNo` is optional. Left out, the line gets the highest existing number in the task + 10000 (10000 when the task has none), read under an update lock in the same transaction as the insert; the response returns the number used. An explicit `lineNo` behaves as before and a duplicate is still refused. `lineNo` stays required for update, delete and nested `planningLines[]`.
- Allocation also locks the parent task, including when it has no lines yet. No new object IDs; no catalogue or refusal text changed, so no XLF change. Tests extend 97158 with both languages, invalid explicit values and nested-number regressions.

### #173

- `Projects.TimeSheet.Post` now builds its lines through the shared selection and standard suggestion of #172 (standard report events run, so extension fields reach the posted entry), takes the same optional filters (`startingDate`, `endingDate`, `resourceNo`, `projectNo`, `taskNo`, `timeSheetNo`) and `documentNoMethod` (default `Standard`), and posts only the new selected lines one at a time. Lines already in the batch stay unposted; a selected day already waiting in any project journal is skipped and reported with its batch. A call without filters posts the same time sheet lines as before. All or nothing.
- **Behaviour change (Gunnar, 17.12.2026):** posted lines get `Line Type` Billable when chargeable and blank otherwise, instead of "Both Budget and Billable" on every line. Posting no longer adds budget planning lines.
- Fix: every posted document number is taken from the number series (the series records the last one), so a second run no longer reuses numbers. Numbers continue after valid series numbers already waiting in the batch; a batch whose existing numbers break the sequence is refused before anything is posted.
- `expectedCount` and the confirmation count use the filters; `PreviewPost` returns `expectedCount`, the number to send to `Post`.
- New optional `archive` (default false): archives the time sheets that had lines posted by the call when every line is posted, nothing is open and the period ended before the work date, with `MoveTimeSheetToArchive`; answers `archivedTimeSheets` and `notArchivedTimeSheets` (reasons `UnpostedLines`, `OpenLines`, `PeriodNotEnded`). Nothing is deleted. Archive rights are checked before anything is posted.
- No new product object IDs. The legacy `PostApprovedTimeSheets`/`CountPostableLines` in `TS Bulk Mgt ori` (internal) are removed. Tests extend 97147; new test-only permission set 97100 `TSPostNoArchive ori` (not assignable).

### #172

- Add approved-time-sheet posting preview and transfer to the project journal. Both use the standard suggestion report, exact shared filters and cross-batch duplicate checks. Preview rolls back suggestions and standard whole-batch posting; transfer appends without posting. Chargeable unlinked lines are Billable; linked planning lines retain the standard line type. Standard, ByDate and Single document numbering follows the batch series without consuming it or renumbering existing lines.
- New codeunits: 70013468–70013469, 70013477–70013479 and 70013486–70013488. New message enum values: 70013487–70013488. Table extension 70013489 adds the cross-batch time-sheet source index. Extend existing test codeunit 97147; no new test IDs. Existing application version and Foundation floor are unchanged.
- Scope the standard suggestion report's temporary buffer before journal validation, including excluded sheets and queued duplicate days. Use the selected day for its preliminary number-series lookup so a series beginning inside the sheet week is accepted. Keep the native report and extension events on BC 28 and BC 29; no persistent sheet dates or series state are changed.

## [28.1.3] — 2026-12-14

Released 14.12.2026 (package 28.1.3.70, tag 28.1.3), submitted to AppSource. Entries by PR:

### #165

- Tests only, no new object IDs: `Scenario_143_AC3_AC5_ReadOverrides1033And1039` (97144) no longer inserts an enabled user on tenants at their licence user cap; it reuses another enabled user of the tenant as the other caller and creates the fixture user only when there is none. Caller selection also accepts blank Full Names through the User Name fallback and rejects collisions across effective picker names. Temporary-user regression fixtures consume no licensed users.

### #163

- Tests only, no new object IDs: `Projects Test Library ori` (97102) gains `LocalizedText(EnglishText, IcelandicText)`, which returns the Icelandic text when `GlobalLanguage()` is 1039. 115 language-sensitive expectations across 22 test codeunits (97101, 97120-97126, 97139-97149, 97151, 97154, 97160, 97163, 97186, 97188, 97194) now use it, so the suite passes at 1033 and under an is-IS client culture. English literals, error codes, parameters and no-write assertions are unchanged. Two helper tests in 97191. No change under `app/`.

### #152

- CI: sync the Runtime Package workflow from core #1832 so matrix BC majors below the released app’s application major are skipped with a step-summary line. The runtime packager helper is unchanged. No AL changes or new object IDs.

### #150

- Report 70013460 `Proj. Visit Report ori` now declares `DataAccessIntent = ReadWrite`, so the visit report printed right after a visit is saved always reads the primary database and never a lagging read-only replica. Adds one test in codeunit 97127 asserting `IsReadOnly()` is false. No layout, dataset, ID or permission change; the app has no API page or API query. Read-replica review options 2-5 are not done (Gunnar 11.12.2026).

### #148

- CI tooling: the Alpaca v2.11 container wait no longer hangs when Test reconnects to the container Default already started (port of iceland#394, Refs iceland#393). A live app-info answer skips the replayed log, which does not contain `Ready for connections!`. Otherwise Test fails after 10 minutes (5 with no new log line) and Default after 20 minutes (10 with no new log line), with a clear message. A full 5,000-line tail that still advances is new log, so a `Ready for connections!` line that arrives after the tail is full is still read; an unchanged replay still fails on the stall. Patched fixture `tools/fixtures/alpaca-v2.11/Wait-AlpacaContainerReady.psm1` registered in `.AL-Go/settings.json`. No AL, no new object IDs.

### #139

- Projects setup status in `Help.Apps.Get` now reads only the setup fields it uses, starts a ready Project Operations company with the read-only `Projects.Usage.Get` instead of `Projects.Project.Create`, and adds localized detail `notes` (areas turned on, rounding, client time tolerance, unplanned tasks; at most five) in en-US and is-IS. Adds Dispatcher tests for not-ready and ready entries, single-domain read starters and another app's entry in both languages. No new message type; Foundation floor 28.0.22.0 unchanged. Release switch (`release_status: release`, `version: 28.0.22`, `branch: main`) is CI-config work after the Foundation release.

### #143

- Require Bifrost Foundation 28.0.23.0 in product and test manifests so generic-read refusals include the dedicated time sheet reader guidance supplied by core #1796.

- Time sheets are no longer readable through the generic Data types by default; use the time sheet message types, or reopen per user with Field Access. New codeunit 70013467 `TS Read Restrict ori` closes Time Sheet Header, Line, Detail, Comment Line, Posting Entry and the four archive tables through Foundation's `OnAfterIsTableDefaultReadRestrictedForDataRecords` (never sets false) and names `Projects.TimeSheet.Get`, `Projects.MyTimeSheet.Get` and `Projects.TimeSheetApproval.Get` as the read hint. A Bifrost Field Access None row on the table (or on all tables) reopens it for that user. The time sheet message types and internal Projects reads are unchanged. Time sheet Get help (en-US and is-IS) states the closure. Tests extend codeunit 97144 (the 97100-97199 test range is full).

### #138

- Make all five Projects setup next steps state what is missing and how to fix it in en-US and is-IS. Preserve status conditions, order, page links and ready starters. Add bilingual Help.Apps.Get Dispatcher regression coverage in existing test codeunit 97191, using the existing 97102 test library for the Dispatcher error boundary; no new object IDs.

### #135

- Report Projects setup readiness, translated setup steps and the first useful message type through Foundation’s `Help.Apps.Get` app status event. Check the setup row, Enabled switch, domain switches, and Field Service travel/mileage defaults with one read and no writes. New codeunits 70013458 `Projects App Status Subs ori` and 70013459 `Projects App Status ori`; Read/Full execute permissions. Foundation dependency raised to 28.0.22.0 in product and tests; regression tests extend 97191.

### #127

- `Projects.Visit.Start/Stop/Complete/SignOff`, `Projects.VisitItem.Register`, `Projects.VisitReport.Get` and `Projects.FollowUp.Request` accept an optional `resourceNo` (a resource whose Time Sheet Owner User ID is the caller). Omitted with one owned resource uses it; omitted with several returns ConflictingIdentifiers on `resourceNo` listing the owned resources; a foreign resource returns PermissionDenied and an unknown one RecordNotFound, all before any write. SignOff and VisitReport.Get resolve the resource before the visit lookup; a visitId on another resource than `resourceNo` is a conflict. FollowUp.Request validates the selection before the clientRequestId replay (another owned resource on replay is a conflict). `FollowUp.Convert` (manager assignment) and `FollowUp.Reject` are unchanged. No new objects. New tests in 97186, 97187, 97188, 97189, 97194 and 97198; Icelandic labels for the new parameter and refusal texts.

### #128

- Reconcile shared self-service Help with the 100-line aliases, zero-total deletion effect and PreconditionFailed refusal for submitted, approved, posted or partially posted lines. Synchronize EN/is-IS contracts and add Help regression coverage.

- `Projects.MyTimeSheetLine.Set`: optional boolean Chargeable on new/existing own lines, returned in results; 100-line limit; additive project/resource, projectTaskNo and hours[].quantity aliases. Submitted, Approved and posted edits return PreconditionFailed. An explicit hours edit leaving an eligible existing line with zero total deletes it and its day details, returning deleted=true. Existing Self permissions suffice.
- Four EN/is-IS Help contracts direct callers to native project comments before writing time. No Project/Project Task fields or new product objects. New test codeunit 97132 `Proj. Own Line 128 Tests ori`; existing 97160 status expectation updated. Icelandic XLF synchronized. Pre-existing analyzer warnings corrected by ordering variables and making test setup field assignments explicit; one test file renamed to match its object.

### #130

- Align is-IS Resource and Project/Job terminology with Business Central: Forði and Verkefni, with matching inflections in time-sheet help, errors, discovery keywords and test fixtures. Preserve general work, WIP and Project Task terminology. English text is unchanged; Icelandic AL comments and XLF stay synchronized. Add the translation glossary and localized regression coverage in existing test codeunit 97199. No new object IDs. Reorder local declarations without behavioral changes to clear nine existing CodeCop AA0021 warnings during validation; use explicit domain fixture assignments and the matching test filename to clear six pre-existing test analyzer warnings without changing test behavior.

### #129

- Help for `Projects.MyTimeSheet.Get/Create/Submit`, `Projects.MyTimeSheetLine.Set` and `Projects.TimeSheetApproval.Get/Approve/Reject`: every error code has its own `when` and `fix`, `required` matches the code (`timeSheetNo` and `lines` on MyTimeSheetLine.Set, `startingDate` on MyTimeSheet.Create), `related` names real alternatives with `useInsteadWhen`, and each type documents `effect.changes`, `permissionSet`, `preconditions` and `target`. The `Data.Records.Set` refusal for Time Sheet Line and Detail now also names `Projects.MyTimeSheetLine.Set` and `Projects.MyTimeSheet.Submit`. All texts in en-US and is-IS.
- New object: codeunit 70013485 `TS Self Help ori`. Test codeunit 97118 `TS Self Help Tests`.

## Unreleased — #119 / #121

- Help and docs only: `Projects.Project.Create` help (description, notes, new example), the shared `billToCustomerNo` parameter text, `docs/projects.md` and the README now say that `billToCustomerNo` is optional at creation (verified on BC 29 W1 and IS: Create succeeds without it) and that the project needs a bill-to customer before it can be invoiced (BC checks this when invoicing). The example sends it. Update keeps the parameter optional. is-IS translations updated. No new objects, no behaviour change.

- `Projects.Project.Create` accepts optional `copyTasksFrom` (with `fromTaskNo`, `toTaskNo`, `copyPlanningLines` default false, `copyPrices`, `copyQuantity`, `copyDimensions`, `planningLineType`) to copy tasks, and optionally planning lines, from an existing project into the new project in the same transaction. Refuses `copyTasksFrom` with `tasks[]` (`ConflictingIdentifiers`), unknown source (`RecordNotFound`), missing permissions (`PermissionDenied`) and bad options (`InvalidParameterFormat`) before inserting anything. Without `copyTasksFrom` Create is unchanged. New object: codeunit 70013457 `Proj. Create Copy ori`. New tests: codeunit 97158 `Proj. Create Copy Tests ori`, 97193 (test-only failure subscriber) and 97159 `Proj Create Copy Perm ori`.
## [28.1.1.0] — Unreleased — #117

- Add page extension 70013504 `Bifrost Projects Setup ori`: **Projects Setup** in the Bifröst Related menu after **Bifrost Setup**, with English/Icelandic captions and ToolTips and the existing setup permissions. Require Foundation 28.0.19.0, which provides the extensible Bifröst page. Document the entry point and add TestPage coverage in codeunit 97193 `Proj. Setup Nav. Tests ori`.

## Unreleased — #115

- Put everyday is-IS search phrases into the is-IS catalogue descriptions (max 250 characters) and keyword labels of 17 Projects message types whose description held none of their keywords, so `list_message_types` finds them by Icelandic phrases (for example `nýtt verkefni`, `loka verkefni`, `sendir inn`). English text unchanged. New test codeunit 97199 `Proj. Is-IS Search Test ori` fails when a type has no is-IS keywords, copies the English list, or has none of them in the is-IS description. No new app objects.

## Unreleased — #113

- Add the **Set up Bifrost Projects** guide (Assisted Setup, Projects Setup action and Foundation's registered applications): Welcome, HTTP (reads and enables Allow HttpClient Requests for Projects), Access, Domains, Field service and Finish.
- Add six per-company domains (Gunnar 27.11.2026): Project operations, Time sheets, Time sheet usage, Field service and van, Follow-up requests, Reports and statistics. A new company starts with all off. A type of a disabled domain is hidden and refused with `PreconditionFailed` and a nextStep. Upgrade from 28.1.1 keeps every domain on for companies that had Projects enabled.
- New objects: enum 70013480 `Projects Domain ori`, codeunit 70013481 `Projects Domain Gate ori`, page 70013482 `Projects Setup Wizard ori`, codeunit 70013483 `Projects Wizard Mgt ori`, upgrade codeunit 70013484 `Projects Upgrade ori`; Projects Setup fields 30–35. Tests: codeunit 97191 `Projects Domain Tests ori`, test install codeunit 97192 `Projects Test Install ori` (turns every domain on in the test company).

## Unreleased — #109

- Set the Microsoft AppSource offer (`deliverToAppSource.productId` 944fc172-4cb2-419a-ba01-6b452b637f83, confirmed by Gunnar 27.11.2026) so later Projects versions can be submitted by the Publish To AppSource workflow. Continuous delivery stays off. No app changes.

## Unreleased — #110

- `Projects.Report.Get` with `report=register` returns every job ledger entry from From to To Entry No., one row per entry of any line type, instead of only the first entry. No new objects.

## Unreleased — #106

- Complete context-sensitive help slugs for pages 70013400, 70013447 and 70013471; translate the eleven remaining English is-IS help/status labels.
- Rename all seven assignable Projects permission sets with the ` ori` affix before the first AppSource release; update included roles, permission hints, tests and current documentation. IDs and grants are unchanged.
- Resolve existing follow-up and visit test analyzer warnings without changing behavior.
- Raise the Foundation dependency to 28.0.15.0 in both apps; retain the Projects version. No new objects.

## Unreleased — #104

- `Projects.VanStock.Get`, `Projects.VisitReport.Get` and `Projects.FollowUp.List` are now registered Outbound (they only read, effect stays `read`), so clients call them as reads without the inbound production confirmation. The `summary` description of `Projects.VanStock.Get` now says what was read (EN and is-IS). New test `ReadTypes_AreOutbound` in codeunit 97111 asserts no Projects read type is Inbound. No new objects.

## Unreleased — #100

- Effect reclassified by Gunnar's rule that only posting is irreversible: `Projects.PlanningLine.CreatePurchaseOrder`, `Projects.Task.CopyFrom`, `Projects.Quote.Send` and `Projects.ItemCost.Update` now declare `write`. They ask for no confirmation, also with Require Confirmation for Irreversible Messages on; `expectedCount` is still accepted but ignored. Help in 1033 and 1039 says "Writes."/"Skrifar." `Projects.ItemUsage.Post`, `Projects.WIP.Post`, `Projects.WIP.Reverse` and `Projects.TimeSheet.Post` stay `irreversible`. Preview for the purchase type is `preview=true`; `Projects.Task.CopyFrom` has no preview any more. No new objects.
## Unreleased — #87 / #86

- Add technician follow-up Request/List and manager Convert/Reject, with owner/project scope, retained decisions, idempotent requests, Foundation-staged photos, atomic native conversion and rollback-only preview. Visit briefs include own follow-ups. Generic writes protect decision fields and freeze closed content.
- Add the Project Follow-up Requests page and Follow-up Task Increment in Projects Setup (field 87). New objects: tables 70013444–70013445, status enum 70013446, page 70013447, codeunits 70013448–70013456; message enum values 70013444–70013447. Tests 97198 (follow-up), 97189 (permissions) and test-only fixture codeunit/enumextension 97190. No new assignable role or delete operation.
- Team Member SaaS AC06 remains NOT_RUN under the 21 November decision; merge waits for the #82 spike.

## Unreleased — #84

- Add `Projects.VisitItem.Register` (parts used from the van, resolved by item no., reference or description, written as Open usage lines at the technician's van location; nothing is written when an input is ambiguous; shortages are warnings) and `Projects.VanStock.Get` (van stock after pending usage, below-minimum flag).
- `Projects.Usage.Register` accepts optional `locationCode`, `binCode`, `lotNo`, `serialNo`; `TS Usage Line ori` gets additive fields 21-25 (location, bin, lot, serial, client request id) and key `Request`; `Transfer` carries location, bin (at bin-mandatory locations) and lot/serial tracking to the journal line. Calls without the new keys answer as before.
- New objects: table 70013470 `Proj. Technician Setup ori`, page 70013471, codeunits 70013472 `Proj. VisitItem Reg Impl ori`, 70013473 `Proj. VanStock Get Impl ori`, 70013474 `Proj. Van Mgt ori`, 70013475 `Proj. Van Runner ori`, 70013476 `Proj. Van Contract ori`; enum values 70013470/70013471. Tests 97188. `PROJ USAGE` gains Reservation Entry RIMD and Item Tracking Code R; `PROJ FIELD TECH` gains Bin, Item Tracking Code, Item Unit of Measure and technician setup read; `PROJ TS ADMIN` gains technician setup RIMD.

## Unreleased — #86

- Add `Projects.VisitReport.Get` and `Projects.Visit.SignOff`: quantity-only previews, customer signatures and photos consumed atomically from Foundation staging, and signed-visit locking. Stop, Complete and shared usage registration refuse a locked visit. The manager-only native unlock entry point checks Projects Setup write capability; technician writes cannot unlock.
- Word report 70013460 renders visit time, usage, outcome and signature in English and Icelandic. Projects references no other feature app. Foundation minimum is 28.0.13.0, the first merged `NormalizeMetadata` version.
- Added codeunits 70013460–70013466, report 70013460, enum values 70013460/70013461; additive fields 23–33 and an index on table 70013433. Tests 97194–97196; test-only ownership probe page 97197 (97196 also a test-only seed enum extension). Existing test analyzer naming/declaration warnings corrected mechanically, without changing assertions.
- Team Member SaaS proof remains NOT_RUN pending #82. The exact `Projects.VisitItem.Register` integration test awaits the sibling #84 implementation.

## Unreleased — #83

- Add `Projects.Visit.Start`, `Projects.Visit.Stop` and `Projects.Visit.Complete` so a technician can record travel and work on a planned task. Hours are rounded and added to an open time sheet line. Mileage becomes an open usage line and is not submitted. The same `clientRequestId` returns the first result. Generic writes of visit status, times, hours and time sheet keys are refused.
- New objects: table 70013433 `Proj. Field Visit ori`; enums 70013434 `Proj. Visit Status ori` and 70013435 `Proj. Visit Kind ori`; codeunits 70013436–70013442; enum values 70013433–70013435; assignable permission set 70013443 `PROJ VISIT` (no journal tabledata; assign with `BIFROST Read ori` and `PROJ TS SELF`). `PROJ FIELD TECH` includes `PROJ VISIT`. Projects Setup gains the field-service fields. Tests 97186 and 97187. AC07 Team Member effective permissions stays NOT_RUN until the Team Member user exists (provisioned 23 November, #82). IDs 70013429–70013432 belong to #82.

## Unreleased — #79

- Add `Projects.Task.CopyFrom` for copying a task range and planning lines into an existing project, including native posted Usage/Sale conversion. Refuse collisions, invalid target states and malformed requests without changes; require confirmation of the task count.
- New codeunits 70013425/70013426 and enum value 70013425; tests 97175/97176 and test-only fixtures 97177/97178. Full-role execution only, caller-owned native rights, English help and Icelandic discovery/refusals. Existing new-target copy help points to the new operation. No UI change.
### Added — #74

- `Projects.PlanningLine.CreatePurchaseOrder`: rollback-only preview and confirmed native purchase creation for uncovered project item demand, vendor overrides and native task/planning-line links. Preserve existing caller order-planning lines; consume only scratch created by this call (Gunnar 20 November approval).
- Codeunits 70013421–70013424, enum value 70013420; tests 97171–97172. English help, translated discovery/refusals, Full-role execution grants only; no UI change.

### Added
- #78: `Projects.Task.Indent` runs Indent Project Tasks without dialogs, returning each task's indentation, totaling and changed flag plus task/changed counts. A native structural error rolls back all changes; retries are idempotent. Requires Full and native task write rights; no posting gate or new Create flags. New codeunit and enum value 70013406; tests 97114/97115 and test-only permission set 97115. English chapters and Icelandic discovery/refusals are synchronized.
## Unreleased — issue #82

- Added owner-scoped `Projects.MyDay.Get` and `Projects.VisitBrief.Get`, with project site snapshots, remaining planned quantities, own time/usage, record systemIds and write-free setup suggestions.
- Added `PROJ FIELD TECH` (permission set 70013403) with the self-service time-sheet bundle, native project/site/stock reads and usage RIM. Existing PROJ USAGE is unchanged. Updated owner usage permission guidance and documentation.
- Added codeunits 70013429–70013432, message enum values 70013427/70013428, tests 97184 and fixture codeunit/enumextension/cleanup page 97185. English help chapters, localized discovery/refusals and is-IS captions. Team Member SaaS receipt AC06 remains NOT_RUN until the dedicated test user is available.

## Unreleased — #76

- Add `Projects.PlanningLine.ShiftDates`: shift planning/currency dates by invariant formula or fixed date, filter tasks/line types/date windows, and return every changed date (including native document-date changes). Refuse transferred/invoiced lines atomically. Plain write without expectedCount per the 20 November ruling.
- Added codeunits 70013417/70013418, enum value 70013533, and test codeunits 97114/97115; Icelandic discovery and refusals, English help.

## [28.1.0.0] - 2026-11-14 (Unreleased)

### Added (2026-11-21, #81)

- #81: Add `Projects.PlanningLine.TransferToJournal` to append linked journal lines from budget planning lines without posting or replacing existing lines. Supports partial quantities, atomic refusal, native caller permissions and Icelandic discovery/refusals. Added codeunits 70013427–70013428, enum value 70013426, tests 97179–97180 and test fixtures/cleanup 97181–97183.

### Added (2026-11-20, #77)

- `Projects.ItemCost.Update` brings the item cost on project usage entries and planning lines up to the adjusted item cost after a cost adjustment, as the Update Project Item Cost batch job does. Request: `projectNos[]` (1..100) or `allOpen: true`, optional `postingDateFrom`/`postingDateTo`, `expectedCount`. Answers `projects[]` (`projectNo`, `entriesUpdated`, `costChangeLCY`), `totalEntriesUpdated` and `summary`; nothing to update is Success with zeros. Irreversible: `expectedCount` counts the projects in scope (Foundation gate, `Msg Confirm ori`), passes the Projects posting gate, runs in one write boundary and posts nothing to the general ledger. A Completed project is refused (`PreconditionFailed`). Help notes that Automatic Update Project Item Cost in Projects Setup already does this at the end of a cost adjustment. Help chapters are English only; discovery text, refusals and `nextStep` are in the is-IS XLF.
- New objects: codeunits 70013420 `Proj. Item Cost Impl ori`, 70013407 `Proj. Item Cost Process ori`, 70013408 `Projects Item Cost ori`, 70013409 `Proj. Item Cost Confirm ori`; enum value 70013552 on `Projects Message Types ori`; X on the four codeunits in `Projects Full ori` and `Projects Read ori`. Tests: codeunits 97156 and 97157, permission set 97133.
- Merge main (#91, then #89): codeunit 70013406 collided with `Proj. WIP Reverse Impl ori`, then 70013417 collided with `Proj. Shift Dates Impl ori`. `Proj. Item Cost Impl ori` is codeunit 70013419. The message name `Projects.ItemCost.Update` is unchanged. The scaffold catalogue assertion counts forty-eight owned types.

### Fixed (2026-11-20, #77)

- Shared WIP fixture cleanup removes owned default dimensions without the native line-update confirmation. Item cost tests that call `Library.Initialize` no longer stop before their assertions when a previous WIP fixture left those dimensions in the company. The confirmation on an actual dimension change is unchanged.

### Added (2026-11-20, #75)

- `Projects.WIP.Reverse` reverses eligible posted WIP with native correcting G/L entries, preserves calculated WIP, and confirms the posted-entry count. Required posting date/document number, typed refusals and the existing posting permission gate protect the atomic operation. English help and Icelandic discovery/refusals are included. New codeunit 70013406 `Proj. WIP Reverse Impl ori`, enum value 70013400; test codeunits 97114/97115 and fixture enum extension/value 97114. No UI changes.

### Added (2026-11-20, #71)

- Time Sheet Date on project-invoiced sales lines, from the original Clockify PTE. New field 70013500 `Time Sheet Date ori` (Date, read-only, CustomerContent) on `Sales Line`, `Sales Invoice Line` and `Sales Cr.Memo Line` (table extensions 70013500, 70013501, 70013502), with the same field number so posting carries it over. Codeunit 70013579 `Proj. TS Date Subscriber ori` fills it on `Job Create-Invoice.OnBeforeInsertSalesLine` from the planning line's Document Date, or its Planning Date when Document Date is blank, before the insert (no extra Modify); invoices and credit memos created from planning lines in the UI or through Foundation's `Project.Ledger.CreateSalesInvoice`/`CreateSalesCreditMemo` get it, manual lines stay blank. The column sits before Description on `Sales Invoice Subform`, `Sales Cr. Memo Subform`, `Posted Sales Invoice Subform` and `Posted Sales Cr. Memo Subform` (page extensions 70013500..70013503), shown when the lines part's document has a line with a Job Contract Entry No.; Business Central evaluates repeater column visibility once when the lines part opens, before its SubPageLink filter is known, so on the document pages the column is shown in companies that have project-invoiced lines and hidden in companies that have none (per-document hiding is not possible on a repeater column) Codeunit 70013581 `Proj. TS Date Mgt ori` holds the lookup (Job Contract Entry No. -> Job Planning Line, as the old app) and the backfill; upgrade codeunit 70013580 `Proj. TS Date Upgrade ori` (upgrade tag `ORI-PROJECTS-71-TIMESHEETDATE-20261120`) and the install codeunit backfill blank dates on open and posted project lines and change nothing on a second run. `Data.Records.Get` returns the field as `TimeSheetDateori` (the mandatory `ori` affix is part of the field name) with no message-type change; no new message type. is-IS units in sync. Tests: new test codeunit 97112 `Proj. TS Date Tests` (8 tests).

### Fixed (2026-11-19, #69)

- `Projects.Report.Get` with `report` analysis or actualToBudget and only `projectNo` now returns one row per task (and per budget line) instead of only the first task: the native dataset nests one Job Task item per task inside the Job item, and the shaper read only the first. No new objects; test `NativeProjectWide_ReturnsEveryTaskWithAmounts` added to codeunit 97126.

### Added (2026-11-18, #50)

- `Projects.TimeSheetLine.Set` adds or changes time sheet lines (`project`, `resource`, `absence`, `service`) and their hours per day in one call, through Business Central validation, like the lines and day columns of the Time Sheet page. Omit `lineNo` to add a line; send it to change an Open or Rejected line. Submitted or approved lines are refused with `PreconditionFailed` and the next step to reopen them with `Projects.TimeSheet.Reopen`; posted lines, a type change on an existing line and new assembly lines are refused too. All lines are committed together or not at all, unknown keys are refused at every level (`lines[0].hours[1].x`), and nothing is deleted: a day set to 0 keeps its row with zero hours. Generic `Data.Records.Set` writes to time sheet lines and details stay blocked, and the dedicated-type hint now names the new type. New objects: codeunits 70013599 `TS Line Set Impl ori`, 70013521 `TS Line Set Contract ori`, 70013593 `TS Line Set Mgt ori`, 70013594 `TS Line Set Runner ori`, 70013595 `TS Line Set Context ori`; enum value 70013551. `Projects TimeSheet Full ori` grants X on the five codeunits; `PROJ TS ADMIN` grants R on `Service Header` and `Work Type`; `Projects TimeSheet Read ori` grants X on the impl, contract and manager for discovery. Help in en-US and is-IS (is-IS units in sync). Tests: new test codeunit 97163 `TS Line Set Tests` (12 tests); the 97100 catalogue census now expects 45 types.
- Merge main for #62: codeunits 70013591/592 collided with the merged #38 self-service codeunits and move to the next free codeunit IDs in the existing upper Projects range, 70013599/521. Enum value 70013548 collided with `Projects.MyTimeSheet.Create` and moves to 70013551 (70013550 is ResourceCapacity.Get). Both features retain their named contracts and execution grants. The two new Base Application read grants follow main’s #65 permission baseline into `PROJ TS ADMIN`, at the same R level.

### Added (2026-11-18, #38 part a, in progress)

- Own-only and approver-only time-sheet message types (Gunnar card d-20261114-projects38-types; Architect conditions 14.11): `Projects.MyTimeSheet.Get` (own sheets with lines, daily hours and comments, so a rejection reason reaches the employee), `Projects.MyTimeSheet.Submit` (own open lines), `Projects.TimeSheetApproval.Get` (the caller's approval queue: sheets whose Approver User ID is the caller, with submitted lines, never the caller's own sheets), `Projects.TimeSheetApproval.Approve` and `Projects.TimeSheetApproval.Reject` (per line or whole sheet, reason on reject), `Projects.MyTimeSheet.Create` (own sheet for one period through the native Create Time Sheets report; the Time Sheet Admin. check is skipped only for the caller's own resource during the call, through report event OnBeforeCheckUserSetup; an existing sheet is a typed no-op with created false), and `Projects.MyTimeSheetLine.Set` (add or edit own lines and daily hours while a line is Open or Rejected; an edited rejected line returns to Open; all entries in one transaction; no delete, zero hours keeps the day). The caller is always the session user; no identity is read from the payload. Every call that names a sheet re-checks owner or approver in `TS Self Service Mgt ori`, and the native writer checks again before it writes. Self-approval is refused. A caller who owns or approves no resource or sheet is refused with no data. Refusals carry a typed code and nextStep and no record data. Writes reuse `TS Native Mgt ori` / `TS Native Runner ori` (`Time Sheet Approval Management`), so a failed call rolls back. New objects: codeunits 70013583 `TS Self Service Mgt ori`, 70013584 `TS My Sheet Get Impl ori`, 70013585 `TS My Sheet Submit Impl ori`, 70013586 `TS Approval Get Impl ori`, 70013587 `TS Approval Approve Impl ori`, 70013588 `TS Approval Reject Impl ori`, 70013589 `TS My Line Set Impl ori`, 70013590 `TS My Line Set Runner ori`, 70013591 `TS My Sheet Create Impl ori`, 70013592 `TS My Create Context ori`; enum values 70013542..70013548 on `Projects TimeSheet Types ori`; X grants in `Projects TimeSheet Full ori` and `Projects TimeSheet Read ori`. Test codeunit 97160 `TS Self Service Tests` (two employees and one approver). Test-app-only MCP fixture types `Test.SelfServiceFixture.Seed/Cleanup` (enum extension 97163, values 95633/95634; codeunits 97161 and 97162), X38M prefix. is-IS units are in sync.
- Role sets for #38 (Architect ruling 18.11.2026, condition 3; recorded under Deviations in `.claude/CLAUDE.md`): assignable permission sets 70013586 `PROJ TS SELF` (the four My* types), 70013587 `PROJ TS APPROVER` (the three Approval types) and 70013588 `PROJ TS POST` (`Projects.TimeSheet.Post` and `.Archive`; #38 part b adds PreviewPost and the one-call Post). They are convenience bundles with direct tabledata (Architect ruling C, PR #57), assigned together with `BIFROST Read ori`; the existing Read/Full extensions stay. Role separation for approval is the sheet's approver identity; posting is separated by journal/posting rights, which only `PROJ TS POST` carries. Because `WritePermission()` needs insert, modify and delete, the tables the existing gates write-check are granted `RIMD` (Self: Time Sheet Header, as in native `D365 TEAM MEMBER`, so `Projects.MyTimeSheet.Create` is discoverable, plus My Time Sheets, which the native header insert writes; a Create user also needs ordinary read access such as `D365 READ` for the native report's caption reads; Approver: Employee Absence, Time Sheet Posting Entry; Post: the project/resource ledger and register tables, Job, Job Planning Line, No. Series Line). Post also reads the General Ledger and Jobs setup and carries the engine's Job Entry No., Job Usage Link and dimension-set rows. Four new tests in 97160 (AC05_*) run Self+Read (own types, and Create discovery, creation and no-op retry), Approver+Read and Post+Read under Permissions Mock (plus `All Objects` for object execution only, and `D365 READ` for the posting engine's master-data reads), each with its positive and refused cases; the metadata test now checks the bundle shape. is-IS captions in sync. The exact-catalogue test in 97100 now lists the seven new types.
- Not in part a (Architect ruling 18.11.2026): the `Data.Records` read guard for other users' sheets waits for a row-level Foundation read event (condition 2 becomes a follow-up), and the item/resource usage lines come with #52.
### Added (2026-11-18, #51)

- Add `Projects.ResourceCapacity.Get`: read capacity, active and archived time-sheet hours, and net posted resource usage by calendar period. Exact resource/group selectors, inclusive dates, clipped periods and the 53-period limit match ResourceAllocation. New codeunits 70013597 (`Projects Capacity ori`) and 70013598 (`Proj. Capacity Impl ori`), enum value 70013550, and test codeunit 97166. Both Foundation role extensions grant execution; native read permissions remain required. English/Icelandic help and refusal translations are in sync.
### Fixed (2026-11-18, #52, PR #64 amendment)

- Protect usage business and sheet-link fields from generic writes, revalidate decision state and sheet authorization under update locks in the write transaction, and check Job Journal Line write permission instead of template write permission. Regression tests cover real generic writes on foreign, approved and posted lines, stale decisions and both reduced-permission Job transfer cases.

### Added (2026-11-18, #52)

- Item and resource usage registration on time sheets. New table 70013400 `TS Usage Line ori`, enums 70013400 `TS Usage Status ori` and 70013401 `TS Usage Type ori`, page 70013400 `TS Usage Lines ori`, enum extension 70013400 `TS Usage Types ori` (values 70013410..70013416), codeunits 70013400 `TS Usage Mgt ori`, 70013401 `TS Usage Context ori`, 70013402 `TS Usage Journal ori`, 70013403 `TS Usage Runner ori`, 70013404 `TS Usage Contract ori`, 70013405 `TS Usage Restrict ori` and 70013410..70013416 for the seven new message types `Projects.Usage.Register/Submit/Approve/Reject/Transfer/Reverse/List`, and permission set extensions 70013400 (Full) and 70013401 (Read). `app.json` idRanges widened to 70013400-70013599 (Architect ruling 18.11.2026, Gunnar 12.11 #34; usage objects stay in 70013400-70013499). Journal mapping: Item Journal, Resource Journal, or Job Journal when the time sheet line has a project; Transfer creates lines only (never posts) in one transaction. Product decisions on the recommended defaults (sheet approver approves, journal by line type, no post flag); Gunnar's card d-20261104 is still open. Tests: codeunits 97153 `TS Usage Tests` and 97154 `TS Usage Perm Tests`, permission set 97153. Help: docs/projects.md. is-IS units in sync.
### Added (2026-11-18, #49)

- `Projects.TimeSheet.Get` reads a sheet by number or resource and date, or lists authorized sheets with resource/date filters and paging. It returns headers, lines, daily hours, stable statuses and line totals. Only the authenticated owner or approver can read a sheet; foreign and blank assignments fail closed with `PermissionDenied` and a localized next step. New codeunit 70013596 `TS Sheet Get Impl ori`, enum value 70013549, and test codeunits 97164–97165 cover selection, paging, authorization, invalid input and bilingual help. Icelandic translations and Foundation Read/Full execution grants are included.
### Changed (2026-11-18, #59)

- Prepare Projects release metadata: use the canonical PROJECTS family logo from documentation PR bifrost#184, describe native time-sheet features in app.json and README, and move help, privacy and EULA URLs to docs.bifrost.origo.is. Pending-approval refusal (codeunit 70013568) names `PROJ TS ADMIN` together with `BIFROST Read ori` or `BIFROST Full ori` in English and Icelandic; test codeunit 97150 verifies both languages and retains the Read + Admin discovery regression. README documents the Architect-confirmed #65 scope: Base Application data grants are in `PROJ TS ADMIN`, while the Foundation role extensions grant only Projects-owned objects. No object IDs added.
### Changed (2026-11-18, #65)

- Permissions (AS0110/AA0050 fix, Architect 18.11.2026): the 27 Base Application tabledata grants and the `Create Time Sheets` report grant move out of permission set extension 70013580 `Projects TimeSheet Full ori` into the new assignable permission set 70013589 `PROJ TS ADMIN` (caption "Projects Time Sheet Admin", is-IS "Stjórnun tímaskýrslna verkefna"), at the same direct levels. The extension keeps only X on this app's 29 time-sheet codeunits, so the app compiles without warnings. The time-sheet message types now need `BIFROST Full ori` together with `PROJ TS ADMIN`; their refusal next step, preconditions, Submit notes and `effect.permissionSet` name both sets in 1033 and 1039. `Projects.PendingApproval.Get` no longer names the Timesheets permission set: it asks for `PROJ TS ADMIN` together with `BIFROST Read ori` or `BIFROST Full ori`. The ID 70013589 is the next free one after the #38 role sets 70013586..70013588; 70013400..70013499 holds the #52 usage objects. Tests: five new #65 scenarios in 97147 and one in 97150 (Read + PROJ TS ADMIN enables Pending Approval); the #54 gate test runs under both sets. No grant level is widened.
- Permissions for the #52 usage types (same AS0110/AA0050 fix, Architect 18.11.2026, PR #66 comment 6980138913): the 16 Base Application tabledata grants move out of permission set extensions 70013400 `Projects Usage Full ori` (Item, Resource, item/resource/project journals and ledger entries) and 70013401 `Projects Usage Read ori` (Time Sheet Header/Line) into the new assignable permission set 70013402 `PROJ USAGE` (caption "Projects Usage Registration", is-IS "Skráning notkunar verkefna"), at the same levels. Both extensions keep only this app's objects, so no Projects permission set extension grants Base App data and the app builds with 0 warnings. The usage refusal next step names `BIFROST Full ori` and `PROJ USAGE` (`BIFROST Read ori` and `PROJ USAGE` for List) in 1033 and 1039; README and docs/projects.md say the same. Tests: four new #65 scenarios in 97154 (set contents and levels, Foundation roles hold none of the moved grants, Full alone refused with the bilingual hint, Full + PROJ USAGE enables all seven types); the Read-role test assigns `PROJ USAGE`. The three test warnings (AA0237/AA0021 in 97153/97154) are fixed. The is-IS XLF now also carries three `TS Usage Mgt ori` labels (BlockedMsg, NotFoundMsg, TooLongMsg) that lacked a unit on main.

### Added (2026-11-17, #53)

- Verify the moved `Projects.TimeSheet.Approve` contract with test codeunit 97152 `TS Approve Contract Tests`: English and Icelandic public help and raw parameters exclude `omitCommit`; requests containing either boolean value are refused without approving lines. Valid approval and empty selection remain covered. The product implementation already satisfies this contract after #33; no product object or translation changes.

### Added (2026-11-17)

- Move the 11 native time-sheet message types from Bifrost Timesheets into Projects (#33), renamed to the Projects namespace: `Projects.TimeSheet.Create/Submit/Approve/Reject/Reopen/Post/Archive`, `Projects.TimeSheetLine.CreateFromPlanning/CopyFromPrevious`, `Projects.Absence.Register` and `Projects.PendingApproval.Get`. Clockify and the Phone Role Center stay in Timesheets. New objects: codeunits 70013551..70013578 (25 `TS ...` codeunits, `TS Bulk Mgt ori` and the two restrict codeunits), enum extension 70013579 (values 70013506/517/524..532), permission set extensions 70013580 (Full) and 70013581 (Read). 49 IDs were free after #34, 18 remain unused (none of 70013500..70013599 is widened). Tests and fixtures moved to the free IDs 97115, 97117..97119, 97133..97139 and 97142..97151 (including the `TS SUBMIT LINE ONLY` permission set). `Projects.TimeSheet.Post` no longer falls back to a journal template or batch from Clockify Setup: `journalTemplate` and `journalBatch` are required. is-IS units are in sync.

### Added (2026-11-17, #47)

- AL regression tests for `Projects.TimeSheet.Reopen` on an approved line (reopenedLines = 1, line Open) and on an already open line (reopenedLines = 0, line stays Open) in test codeunit 97147. The tests first reopen any other pending line on sheets before the cutoff, because Reopen scans every sheet and a CI container holds demo data. No new object ID.

### Changed (2026-11-17)

- Effect audit (#54, core#1365 D2): `Projects.TimeSheet.Post` stays irreversible and now names its count unit. `effect.changes` and the optional `expectedCount` parameter (marker `expectedCount counts `) say the count is the project journal lines the post creates, one per unposted time sheet detail with a quantity left to post on approved project lines, equal to `postedLines`, and how to preview it without a side effect. The type had no confirmation counter, so the Foundation gate never confirmed it: new codeunit 70013582 `TS Post Confirm ori` (`Msg Confirm ori`, bound on enum value 70013528) and `TS Bulk Mgt ori.CountPostableLines` give the gate the real count. The new sentences are Locked English at every LCID (core#1239, as in #42/#44); the one count summary has an is-IS translation. `Projects TimeSheet Full ori` and `Projects TimeSheet Read ori` grant X on `TS Post Confirm ori`, like the other time-sheet helpers. Tests: four in test codeunit 97147, one of them runs the gate under `BIFROST Full ori` alone.

- Guard marker (#44, core#1378): the `expectedCount` parameter of `Projects.ItemUsage.Post`, `Projects.Quote.Send` and `Projects.WIP.Post` now starts with the literal `expectedCount counts `, as `effect.changes` already does. The chapter text is Locked, so the English marker applies at 1033 and 1039. Test 97111 asserts the marker. No new object ID.

### Changed (2026-11-16)

- Merge main into #34 (range move): the objects main added in the old Public 3 range (allocation, archive, purchase link, item usage, report, WIP method) are renumbered with the same +4300 offset into 70013500..70013599. Enum values 70009216/218/219/220/221/223/240/241 became 70013516/518/519/520/521/523/540/541; codeunits 70009211..70009247 became 70013511..70013547. `Proj. Archive Get Impl ori` clashed with `Proj. Posting ori` (table 70013521) and takes the next free ID 70013550. The older entries below keep their historical IDs.
- Effect audit (#42, core#1365 D1/D2): `Projects.Usage.Link` declares `write` instead of the unsupported `reversible`. `Projects.ItemUsage.Post` declares `irreversible` instead of `write`, names `data.projectNo` as its target and accepts an optional `expectedCount`, so Foundation now asks for confirmation before posting. `Projects.ItemUsage.Post`, `Projects.WIP.Post` and `Projects.Quote.Send` state in `effect.changes` and on the `expectedCount` parameter that the count is the one project named by `projectNo` (always 1), and how to preview it without a side effect. Chapter text stays English at every LCID (core#1239). New test codeunit 97111 `Projects Effect Tests ori`; two new tests in 97125. No new app object ID.

- Projects #12: keep all allocation planning filters loaded (codeunit 70009211) and verify positive resource-group filtering (test codeunit 97120).
- Projects #12 verification repair: usage test fixtures choose ledger numbers not already referenced by native usage links, preserving existing rows on reused tenants; regression coverage in test codeunit 97109.

### Added (2026-10-21)

- Add `Projects.ResourceAllocation.Get` for native calendar-period capacity, scheduled open-project allocations and availability, with exact selectors, a 53-period limit and localized refusal/help contracts (#12; codeunits 70009230, 70009211, 70009223; enum value 70009216; tests 97120/97121 and owned nonfinancial fixture actions 97128).

### Changed (2026-11-10)

- Integrate allocation #12 with the approved removal of PlanningLine.Delete and native WIP fixture updates; keep exact coverage of the sixteen remaining registered types (enum 70009200; tests 97100/97103).

### Added (2026-11-14)

- Merge main into the #12 allocation branch: object ID clash on codeunit 70009231 (`Proj. Purchase Impl ori` from main vs `Projects Allocation ori`); the allocation side moved to the next free ID 70009235. Enum value count is now 21 registered types (tests 97100/97103).
- Merge main into the #12 allocation branch again: object ID clash on codeunit 70009235 (`Projects Report ori` from #27 vs `Projects Allocation ori`); the allocation side moved to the next free ID 70009236. The exact-catalogue test (97100) now lists all 22 registered types, adding `Projects.PurchaseLine.Link`, `Projects.ItemUsage.Post` and `Projects.Report.Get`.
- Merge main (#26 project archive) into the #12 allocation branch: codeunit IDs 70009236/70009238 clashed with `Projects Archive ori`/`Proj. Archive Impl ori`; the allocation side moved to the free IDs 70009211 (`Projects Allocation ori`) and 70009223 (`Proj. Allocation Impl ori`). The exact-catalogue test (97100, renamed Scenario_AC02_TwentyFourTypes_HaveLocalizedDiscovery) now lists all 24 registered types (allocation, reports and both archive types).
- Resolve the #11/#16 merge codeunit clashes: move `Proj. Purchase Impl ori` from 70009241 to unused 70009231 and `Proj. Item Usage Impl ori` from 70009242 to unused 70009234; retain main's WIP method IDs. Keep all 20 message registrations and the exact bilingual catalogue assertion.

- Resolve the main merge (62daf31, #27) ID collisions with the archive branch: keep main's `Projects.Report.Get` at enum value 70009221, `Projects Report ori` at codeunit 70009235 and `Proj. Report Impl ori` at codeunit 70009246. Move the archive side to the next free IDs: `Projects.ProjectArchive.Get` from enum value 70009221 to 70009223, `Projects Archive ori` from codeunit 70009235 to 70009238, and `Proj. Archive Get Impl ori` from codeunit 70009246 to 70009221 (the IDs above 70009246 are taken; 70009211 stays unused because it was `Projects.PlanningLine.Delete`). Message names are unchanged. The scaffold catalogue assertion now counts twenty-three types (#13, PR #26).
- Resolve the main merge (3f8e1ac, #28) ID collisions with the archive branch: keep main's `Projects.PurchaseLine.Link` at enum value 70009219, `Proj. Item Usage Impl ori` at codeunit 70009234 and `Proj. Item Usage Process ori` at codeunit 70009244. Move the archive side to the next free IDs: `Projects.ProjectArchive.Get` from enum value 70009219 to 70009221, `Projects Archive ori` from codeunit 70009234 to 70009235, and `Proj. Archive Get Impl ori` from codeunit 70009244 to 70009246. Message names are unchanged. The scaffold catalogue assertion now counts twenty-two types (#13, PR #26).
- Resolve the main merge object-ID collision by moving the archive-read codeunit `Proj. Archive Get Impl ori` from 70009240 to the next free codeunit ID 70009244; keep main's WIP-method codeunits 70009240–70009243. Preserve all message contracts and update the combined catalogue assertion to twenty types (#13, PR #26).
- Add `Projects.WIPMethod.Get` and `Projects.WIPMethod.Set` (#16): list native recognized cost/sales settings and create or partially update custom WIP methods. System-defined methods and methods with calculated or posted WIP history return `PreconditionFailed` with translated recovery guidance. Native validation refusals translate their summary and retain the original diagnostic in `nativeError`.
- Add codeunits 70009240–70009243, enum values 70009240–70009241 and test codeunit 97116. Sync Icelandic discovery and refusal XLF entries; contract chapters stay English in every locale.
- Refuse project archiving before native execution when BC 29 assigned-resource source or archive permissions are missing; retain BC 28 compatibility and archive-read permissions (#13, PR #26).
- Merge main (b7afb96) into the archive branch: keep main's validated writes, statistics, posting gate, WIP fixture (#29) and the Gunnar-decided removal of `Projects.PlanningLine.Delete` (d-20261105-delete-types); retain only the archive additions (enum 70009218/70009219, archive permission entries, 39 is-IS archive translations, test catalogue count 17).
- Remove the duplicate application telemetry property introduced by the main merge; preserve the configured connection and restore test-mode product compilation (#13).
- Resolve the #11/#16 merge codeunit clashes: move `Proj. Purchase Impl ori` from 70009241 to unused 70009231 and `Proj. Item Usage Impl ori` from 70009242 to unused 70009234; retain main's WIP method IDs. Keep all 20 message registrations and the exact bilingual catalogue assertion.
- Remove duplicate telemetry manifest key introduced by merging main; restore product/test compilation for Projects purchase linking and item usage (#11).
- Merge current main and keep `Projects.PlanningLine.Delete` removed (Gunnar decision d-20261105-delete-types). Register `Projects.PurchaseLine.Link` and `Projects.ItemUsage.Post` (enum values 70009219–70009220; codeunits 70009230, 70009232, 70009233, 70009237, 70009241, 70009242, 70009244, 70009245, 70009247; tests 97124, 97125, 97129–97132) on that scaffold (#11).

### Changed (2026-10-21) - Object range moved into a registered range
### Added (2026-11-14)

- `Projects.Quote.Send` (#15): sends the quote of a project in status Quote to its bill-to customer through a Document Sending Profile (request, customer, then Default), as the Send Project Quote action does. Refuses a project not in status Quote, a missing bill-to customer, an unknown profile and profiles that need a client (Disk, e-mail prompt) or have no customer e-mail address, each with a coded error and `nextStep` in en-US and is-IS. New objects: enum value 70009222, codeunits 70009248 "Proj. Quote Send Impl ori" and 70009249 "Proj. Quote Send Process ori" (granted in the Projects Read/Full extensions); test codeunit 97140 "Projects Quote Send Tests ori", and an MCP fixture for the worker-owned tenant (codeunit 97141 / page 97141 "Proj. Quote Send Fixture ori": customers, quote and open projects, a profile without channels and a Disk profile; removed afterwards with Test.Records.Delete). The scaffold catalogue test (97100) now counts sixteen types. These IDs move with the range change of #34.
### Tests (2026-11-10) — Project status validation

- Projects #4: codeunit 97105 now verifies native completion date errors and atomic rollback, plus rejection of invalid blocking values before a status change.
- Object range moved from 70009200..70009249 to 70013500..70013599 (#34, Gunnar 12.11.2026). Projects takes the free upper part of Public 4 while Shopify still uses 70013400..70013481. App objects and message-type enum values that are on main move by a fixed offset of +4300 (70009200+n becomes 70013500+n). Test objects stay in 97100..97199. Name-hashed XLF ids are unchanged. A tenant that already has Projects 28.1.0.0 at the old object IDs cannot upgrade in place: uninstall with deleteExtensionData, unpublish, then install the new-ID packages. Table names stay the same and queued or logged message rows keep the old enum ordinals; this change does not migrate that data. Open pull requests #22, #24, #25, #26, #27, #28 and #32 renumber their additional objects after this merges.

### Fixed (2026-11-10)

- Codeunits 70009201 "Projects Registration ori" and 70009203 "Projects Setup Restrict ori" declare `InherentPermissions = X` and `InherentEntitlements = X`, so Foundation's `OnRegisterApps` and the table-write-restriction event no longer fail for users without a Projects role (#31). Regression test in codeunit 97100.

### Issue #3 copy acceptance (2026-11-04)

- Complete copy option and rollback coverage for native Copy Job (70009214–70009215, tests97104/97113): inclusive task selection, Budget/Billable filtering, prices, quantities, dimensions, reversed ranges, customer validation and restricted-role denial.
- Clarify the README copy contract and use a descriptive response-field variable in the copy adapter; no public contract removed.
### Tests (2026-11-09)

- Make WIP tests (97106) create and remove their own blank-No. Job default dimension, independent of CRONUS demo data (#29).

### Tests (2026-11-10)

- Codeunit 97102 creates its own blank-number Job dimension when the company has none, so codeunit 97106 economic WIP tests do not depend on CRONUS demo data. The mandatory default-dimension row is removed after the scenario.

### Removed (2026-11-10)

- Remove the unreleased message type `Projects.PlanningLine.Delete` (enum value 70009206, codeunit 70009211) per Gunnar decision d-20261105-delete-types. `Projects.PlanningLine.Create` and `Projects.PlanningLine.Update` stay.

### Changed (2026-11-04)

- Use a descriptive response-field variable in the seven issue #2 message adapters (70009205–70009211); the public contracts and behavior are unchanged.

### Tests (2026-11-04)

- Add an isolated issue #2 write-fixture page (97112) for customer/resource/item/G/L queue and bilingual Web Client acceptance; no consent or licence writes.

### Changed (2026-10-21) - Object range moved into a registered range

- Reconcile the WIP posting contract with the resolved Projects Read/Full decision (#18) and distinguish the historical Foundation EULA refusal from current-version queue verification (#17).
- Add idempotent, language-isolated MCP fixture actions to the test app (97110/97111) for unposted economic WIP and unlinked usage; seeding leaves posting to the actual queue calls and writes no consent or licence state.
- Integrate the approved workflow restoration from main and retain one telemetry manifest property. Add a late nested-update failure regression (97101) to prove the existing project header and earlier nested task insert roll back together (#2).

- Every app object, Message Type enum value and range reference moves from 10078485-10078584 (outside every registered Origo range) to 70009200-70009249, Origo Public 3 (Gunnar 21.10.2026). The mapping is a fixed offset: old ID + 59930715, so 10078485 becomes 70009200. The objects use 70009200-70009229. Tests that check the range now use 70009200-70009249. Test object IDs 97100-97199 are unchanged.

- Fix Claude #17 D1-D3: complete public parameter help (70009204), correct Icelandic
  discovery/help and posting-rights caption, and return localized RecordNotFound for
  unknown BudgetVsActual task (70009226). Add recursive help and bilingual/task-isolation
  regressions (97100, 97108).

- Add Projects company enablement, administrative page, Foundation app registration,
  permission-set extensions and generic setup-write protection (#1; objects 70009200–70009203).
- Register project/task/planning-line create and update, plus planning-line delete,
  with localized discovery and typed nested contracts (#2; enum 70009200, codeunits
  70009204–70009214). Use native field/table triggers and atomic rollback on failure.
- Teach the inherited permission coverage guard to resolve feature extensions of known
  Foundation roles, retaining source-table checks and adding negative self-tests.
- Add native Copy Job options and validated status/blocking messages (#3/#4;
  codeunits 70009215–70009216, enum values 70009207–70009208; tests 97104–97105).
- Preserve temporary test argument blobs before public Foundation reads; scope
  catalogue tests to this app's assigned enum range. Support explicit nested
  Update operations and inherit planning-line task keys from their parent.
- Add WIP Get and native Calculate contracts (#5 partial; codeunits 70009217,
  70009218 and 70009220; enum values 70009209–70009210; test codeunit 97106).
  Add WIP Post with a Projects-owned internal permission token/gate mapped to
  Projects Read/Full extensions (#5/#18; objects 70009219, 70009221–70009222;
  tests 97106–97107). Add nonzero native WIP calculation/posting and gate tests.
- Add native Statistics and BudgetVsActual contracts (#6; objects 70009224–70009226;
  enum values 70009212–70009213; tests 97108). Return LCY cost/price totals and
  type splits using the BC statistics engine, with posting-task breakdown.
- Add Usage Get/Link with exact project/task and identity checks, duplicate-link refusal,
  native remaining-quantity updates and planning-from-usage (#8; objects
  70009227–70009229, enum values 70009214–70009215; tests 97109).
- Add owned native Web Client fixture helpers in the test app only (97110–97111);
  keep shipping licensing and MCP evidence separate.
- Add scaffold, permission, input-boundary and native write component tests
  (test codeunits 97100–97106). Runtime/UI/MCP and independent verification remain pending.

- Repository scaffold from the Bifrost feature-app template (AL-Go, Alpaca shared container, Bifrost pipeline guards).
- Object ranges: app 70009200..70009249, tests 97100..97199.

## Unreleased — project archives (verification candidate)

- Regenerate the Icelandic translation file in compiler order so the XLF sync guard passes (#13; archive objects 70009234, 70009239–70009241). Preserve all 110 translation sources and targets.

- Add native project archive creation and version reads (codeunits 70009230, 70009234, 70009236, 70009239, 70009240), with native snapshot and permission regression tests 97122–97123. Register Projects.Project.Archive (enum value 70009218) and Projects.ProjectArchive.Get (70009219), grant the archive codeunits in the Projects extensions of BIFROST Read/Full, and add the 39 missing is-IS archive translations (#13).
### Purchase links and item usage (verification candidate)

- Create compatible owned VAT and general posting setup for localized purchase MCP fixtures (97131), with a native inventory/purchase fixture regression (97124).
- Add native purchase line linking and atomic project item usage posting with strict selectors, tracking-key isolation and exact native ledger capture (codeunits 70009230, 70009232, 70009233, 70009237, 70009241, 70009242, 70009244, 70009245, 70009247). Add native posting, transaction/refusal and permission regressions 97124, 97125 and 97129, with in-memory native rollback observation helper 97130. Register both types as enum values 70009219–70009220 and grant owned executable objects through the existing Read/Full extensions; native write rights remain caller-owned. Verify dedicated-field refusals through the supported Foundation dispatcher rather than an unlicensed direct implementation call. Add a disposable-container test fixture seeder/page (97131–97132) for native tracked stock and purchase data. Shipping full-suite/UI/MCP acceptance remains pending.
- Object ranges: app 10078485..10078584, tests 97100..97199.
- Object ranges: app 70009200..70009249 (Origo Public 3; moved 21.10.2026 from 10078485..10078584, which is outside every registered Origo range), tests 97100..97199.
- Template alignment with the Bifrost feature-app template: the workflow set, .gitattributes, the Icelandic translation file, and docs. PullRequestHandler.yaml skips the pull-request build when app/ and test/ contain no .al files. SourceGuards.yaml records NoClientCallstack, PermissionCoverage, ValidatedTableView, and IcelandicKeywordCounts as not applicable on a tip with no app code, and those checks gate again once app source exists.
- app.json sets applicationInsightsConnectionString the same way as Bifrost Inventory, so AppSourceCop AS0092 is satisfied.

## Unreleased — typed project reports (verification candidate)

- Add a typed native report adapter for Actual to Budget, Analysis, WIP to G/L and Register with JSON/PDF output (codeunits 70009230, 70009235, 70009246), and dataset, nonzero native budget and permission tests 97126–97127. Report registry, feature-role permissions and translations are integrated; shipping queue acceptance remains subject to current-tip verification.

- Register `Projects.Report.Get` (enum value 70009221) and grant its adapter (70009235), implementation (70009246) and input validator (70009230) through Projects Read/Full role extensions (#14).
- Object ranges: app 10078485..10078584, tests 97100..97199.
- Object ranges: app 70009200..70009249 (Origo Public 3; moved 21.10.2026 from 10078485..10078584, which is outside every registered Origo range), tests 97100..97199.
- Template alignment with the Bifrost feature-app template: the workflow set, .gitattributes, the Icelandic translation file, and docs. PullRequestHandler.yaml skips the pull-request build when app/ and test/ contain no .al files. SourceGuards.yaml records NoClientCallstack, PermissionCoverage, ValidatedTableView, and IcelandicKeywordCounts as not applicable on a tip with no app code, and those checks gate again once app source exists.
- app.json sets applicationInsightsConnectionString the same way as Bifrost Inventory, so AppSourceCop AS0092 is satisfied.

- Return a valid blank PDF when a standard report produces no pages and its native dataset is empty (70009235, #14); retain rendering errors for nonempty data.

### Changed (2026-11-14)
- Merged main into the typed project reports branch: object ID clash on codeunit 70009243 (main's "Proj. WIP Method Process ori"); "Proj. Report Impl ori" moved to the next free ID 70009244.
- Merged main again (3f8e1ac): object ID clash on codeunit 70009244 (main's "Proj. Item Usage Process ori"); "Proj. Report Impl ori" moved to the next free ID 70009246. Message-type catalogue count is now twenty-one.

### Changed (2026-11-10)
- Issue #14: integrated merged scaffold #21 without restoring the unreleased PlanningLine.Delete type (70009211); retained report registration 70009221, report permissions and bilingual help. Kept deterministic WIP dimension fixtures and distinct owned applied/recognized accounts for the nonzero report regression (97102, 97126).
