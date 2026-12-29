# Contract errors

Projects message types follow the Foundation contract-error rules (core#711): `InvalidParameterFormat` for wrong-shaped `data` or identifier keys, `MissingParameter` for missing/empty keys, `MultipleErrors` when several values are wrong.

## Resource allocation

`Projects.ResourceAllocation.Get` is read-only. Required data keys: `periodType` (`day`, `week`, `month`, `quarter`, `year`), `fromDate`, `toDate` (inclusive ISO dates). Optional exact `projectNo`, `resourceNo`, `resourceGroupNo` combine; conflicting resource/group selectors are refused. At most 53 calendar periods are accepted. Rows contain resourceNo, fromDate, toDate, capacity, allocated, availability and per-project allocated quantities in resource base units. Only scheduled lines on open projects count; capacity remains the resource total when projectNo filters allocation. Zero capacity is a valid result.

The test extension includes an explicit owned allocation fixture page (97128). It creates unique native resource/project/capacity data and reports the exact keys and expected 8 capacity / 3 allocation / 5 availability. Its cleanup action removes only records that its current instance created and reports the actual remaining count. The fixture performs no financial posting or licence/EULA/trial writes. Fixture creation is setup only; shipping acceptance requires invoking `Projects.ResourceAllocation.Get` through the real queue against the published deployed candidate.

## Purchase links and item usage

`Projects.PurchaseLine.Link` links an unreceived, uninvoiced purchase line to an open, unblocked project task. Select the line by `systemId` or `documentType`, `documentNo` and `lineNo`; supply `projectNo` and `taskNo`. Optional `lineType` accepts `budget`, `billable` or `both`; `planningLineNo` links an existing planning line or clears it with zero. The planning line must have the type and No. of the purchase line and Usage Link turned on, and must not be created by the system; otherwise the call returns `InvalidParameter` with `planningLineNo`. `RecordNotFound` names the one value that does not exist: `systemId`, `documentNo`, `lineNo`, `projectNo`, `taskNo` or `planningLineNo`. Matching identifiers must refer to the same line. Repeating an unchanged link returns `changed: false`. Nothing is received, invoiced or posted.

`Projects.ItemUsage.Post` posts a nonempty array of positive item quantities to an open, unblocked project task. Each line takes `itemNo`, `quantity` and optional `variantCode`, `locationCode`, `binCode`, `unitOfMeasureCode`, `lotNo` and `serialNo`. Optional `postingDate` defaults to the work date; `documentNo` defaults to a task-specific value. Success returns `firstEntryNo`, `lastEntryNo` and the exact `entryNos`. Posting commits the whole successful task; retries can post again. Native tracking, stock and warehouse rules still apply. On a project with Apply Usage Link, usage is linked to a matching planning line. Usage without a matching line, or the part above its remaining quantity, is posted without a link and no planning line is created; link it later with `Projects.Usage.Link`.

Both types require BIFROST Full and the corresponding native purchase/project/inventory permissions. Generic writes to the purchase line project-link fields are blocked and direct callers to these dedicated messages; they open only in Foundation setup mode (see [Setup mode](#setup-mode-326)). Request types and keys are strict; refusals include an actionable `nextStep`.

## Setup mode (#326)

While Foundation setup mode is active and the calling session source was approved in that window, `Data.Records.Set` can write:

- Projects Setup
- on purchase lines: Job No., Job Task No., Job Line Type and Job Planning Line No. Send them in this order.
- all fields of project follow-up requests and their lines, also for requests of other people and decided requests. Send key values in `primaryKey`, and write the request before its lines. A written status creates no task or planning line.

The restrictions on field visits and their signatures, usage lines, time sheets, their details, archives and posting entries stay in force. Explicit Field Access rows, permissions and validation in Business Central still apply. Outside setup mode nothing changes.

## Projects.WIPMethod.Get / Projects.WIPMethod.Set (#16)

Version `1.0`, JSON data object; subject is unused. Get is outbound/read-only. Set is inbound and never posts or deletes records.

Get accepts an optional exact `code` (maximum 20 characters). An empty object lists all native WIP methods; an unknown supplied code returns `RecordNotFound`. Set requires a nonempty `code`, creates a missing custom method and updates an existing custom method. Omitted fields preserve their native defaults or existing values.

Optional Set fields: `description` (maximum 100 characters), `recognizedCosts`, `recognizedSales`, `wipCost`, `wipSales`, `valid` (the last three are JSON booleans). Unknown fields, nulls, wrong JSON types, overlong strings and unknown enum names are refused before writes. `systemDefined` is read-only and cannot be supplied.

`recognizedCosts` accepts exact English native enum names: `At Completion`, `Cost of Sales`, `Cost Value`, `Contract (Invoiced Cost)`, `Usage (Total Cost)`. `recognizedSales` accepts `At Completion`, `Contract (Invoiced Price)`, `Usage (Total Cost)`, `Usage (Total Price)`, `Percentage of Completion`, `Sales Value`. Installed native enum extensions are also accepted. These names are independent of session language. Native field validation applies; for example, clearing `wipCost` requires `Usage (Total Cost)` and clearing `wipSales` requires `Contract (Invoiced Price)`.

Success: `{ "status": "Success", "methods": [{ "code": "CUSTOM", "description": "Custom method", "recognizedCosts": "At Completion", "recognizedSales": "At Completion", "wipCost": true, "wipSales": true, "valid": true, "systemDefined": false }] }`. Set returns the single saved method; Get returns the matching method or the list.

System-defined methods and methods referenced by any calculated or posted WIP entry (including reversed posted history) return `PreconditionFailed`. Create a new custom code instead. Native validation failures return `BusinessCentralError` with a localized refusal summary and `nextStep`, preserve the original platform diagnostic separately in `nativeError`, and roll back the entire change. Invalid or missing input returns `InvalidParameterFormat` or `MissingParameter`; Foundation rejects undeclared fields with `UnknownParameter` before the handler executes. Every refusal includes `nextStep`. Discovery, refusal messages and recovery guidance are localized at LCID 1033/1039; help chapters stay English.

Example Set: `{ "code": "CUSTOM", "description": "Custom WIP", "recognizedCosts": "Usage (Total Cost)", "recognizedSales": "Contract (Invoiced Price)", "wipCost": false, "wipSales": false }`. Then Get with `{ "code": "CUSTOM" }`.

Requires enabled Projects setup, Foundation licence/version checks and native WIP Method table permissions; Set additionally requires read permission on WIP Entry and WIP G/L Entry. The Foundation role extensions grant execution of the new codeunits without elevating native table rights. No page or action is changed.


## Projects.PlanningLine.CreatePurchaseOrder

Version 1 takes `projectNo`, optional `taskNo` or `planningLineNos` (exclusive), `preview` (false by default), optional `vendorOverrides` (`planningLineNo`, `vendorNo`) and `expectedCount`. Preview has read effect and rolls back its calculation; create is irreversible and uses the Foundation confirmation gate. `expectedCount` counts proposed planning lines, not orders.

Returns `proposals` (planning line, task, item, variant, location, quantity, vendor and receipt date), `skipped` with reasons, `purchaseOrders` with native task/planning links, and summary counts. Caller-owned pending Order Planning lines cause `PreconditionFailed` before calculation. Unknown selectors/vendors, conflicting task/line selectors, malformed or unknown parameters, missing/stale confirmation and native permissions produce structured refusals with `nextStep`. No posting or new deletion operation. Only this call's scratch lines are consumed.

## Projects.MyDay.Get / Projects.VisitBrief.Get (#82)

Version 1, outbound/read-only, subject unused. Both require BIFROST Read ori + PROJ FIELD TECH ori and resolve resource ownership from the authenticated BC user. Optional resourceNo disambiguates multiple owned resources; it cannot select another technician. MyDay accepts optional ISO date (today), include array (items/address; default address) and detail; its only allowed value is the text `full`, which adds the items and address sections when include is omitted. VisitBrief requires projectNo and taskNo; it also accepts detail `full`, which has no effect because the brief is always complete. Any other detail value (another text, number, boolean, null, object or array) is refused with InvalidParameterFormat, parameter detail (#281).

MyDay returns technician{resourceNo,name}, visits[] with project/task/line/date, description, customerName, phone, plannedHours, own date-scoped loggedHours, nullable timeSheetNo/timeSheetLineNo, openUsage and optional address/items; nextVisit is the first ordered visit or null. Brief returns project{}, task{}, site{}, planned{resources[],items[]} with positive remaining quantities, myTime{} (own all-date task total), myUsage[], recordIds{project,task}, empty history[]/followUps[], summary and nextSteps[]. Site is the project's native ship-to snapshot. No feature-app calls, attachment reads, writes or confirmation are involved.

Refusals: MissingParameter, InvalidParameterFormat, UnknownParameter, RecordNotFound, ConflictingIdentifiers, PermissionDenied, PreconditionFailed; each has nextStep. Missing current-week sheets/task lines are Success and offer ready-made Projects.MyTimeSheet.Create / Projects.MyTimeSheetLine.Set parameters, without writing. Native resource units should be hours. Team Member SaaS receipt AC06 is NOT_RUN pending the dedicated user (23 November 2026).
## Approved time sheet preview and transfer (#172)

`Projects.TimeSheet.PreviewPost` is outbound/read. `Projects.TimeSheet.TransferToJournal` is inbound/write. Both require `journalTemplate` and `journalBatch`; optional exact filters are `startingDate`, `endingDate`, `resourceNo`, `projectNo`, `taskNo` and `timeSheetNo`. Transfer also accepts `expectedCount`, the number of new journal lines after duplicates are skipped. A wrong `expectedCount` answers `ConfirmationMismatch` with `parameter` `expectedCount`, the count sent in `received`, the count of lines in `expected` and an empty `blockingErrors`; nothing is transferred. Preview again with `Projects.TimeSheet.PreviewPost` and send the count it returns. Unknown identifiers are refused before selection. A known selection with no eligible hours succeeds with zero lines.

Both types call standard **Suggest Lines from Time Sheets**. A day already waiting in any project journal batch is skipped and identifies that batch. Partial days suggest only their remaining quantity. Unlinked chargeable lines validate Line Type as Billable. A retained planning link keeps its standard Line Type and returns an exception; an unlinked Billable line warns when billable planning already exists for that project, task and resource.

`documentNoMethod` is `Standard` (one number per line, default), `ByDate` (one per posting date) or `Single` (one for all new lines, starting on the earliest date). The last two require a batch number series. Existing document groups must be the prefix standard posting expects; an invalid group refuses atomically with the actual and expected number. The series is never saved by preview or transfer. A batch without a series retains the standard document number and warns when blank.

Responses separate new `lines` and `totals` from actual preview `entries`. The preview posts the **whole resulting batch**, including `existingLineCount` existing lines. It leaves no journal, ledger, register, planning-line or number-series changes. Blocking errors include source time sheet, line and date only when identified; existing-line/setup errors carry batch and known journal line instead. Both types require `PROJ TS POST ori` together with `BIFROST Read ori`.

Workflow: preview; transfer the same filters; review and post the batch in the Business Central project journal. `Projects.TimeSheet.Post` remains the separate immediate-posting operation. It refuses, with `PreconditionFailed` on `journalBatch`, a batch that has a number series and lines waiting to be posted (post or delete them, or name another batch); a batch without a number series keeps its waiting lines. Post also runs all its checks before it asks for confirmation. Approved item/resource usage uses `Projects.Usage.Transfer`.

Dates are inclusive; either omitted bound is unbounded. An inverted range identifies `endingDate`. `Standard` preserves standard report order (sheet, line, day); `ByDate` and `Single` stably order by posting date. Transfer locks source owners/days before checking queued lines across batches, so concurrent transfers of the same source cannot both append it.

Suggestion `totals.cost` and `totals.price` sum the journal’s rounded Total Cost (LCY) and Total Price (LCY), with `currencyBasis: LCY` and the company LCY code. `quantityByUnitOfMeasure` separates units; `quantity` is supplied only for one common unit, or zero for an empty selection. Each line retains its unit, project currency, amounts and LCY amounts. These totals exclude existing batch lines; preview entries cover the entire resulting batch.

Dimensions are returned as code/value pairs rather than rollback-only dimension-set IDs. Preview and transfer therefore expose the same dimension values even when standard posting allocates different internal IDs.
