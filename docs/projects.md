# Projects contracts

Projects owns projects, tasks, planning lines and the project lifecycle. Time sheets
and Clockify stay in Timesheets. The app depends only on Bifrost Foundation.

## Field visits

`Projects.Visit.Start`, `Projects.Visit.Stop` and `Projects.Visit.Complete` record one technician's travel or work. Hours are added to the open job line for that task. Kilometres are an open usage line on the work line and are not submitted. Projects Setup holds the travel work type, the mileage resource, rounding minutes, the client-time tolerance and whether unplanned tasks are allowed. A missing week is not created; the caller uses `Projects.MyTimeSheet.Create`. Help chapters stay English. Discovery, refusals and `nextStep` are translated. The `summary` sentence writes dates as `YYYY-MM-DD` and numbers with the decimal separator of the message language; the number fields of the answer are plain JSON numbers.

## Setup and discovery

Open **Projects Setup** from **Bifröst → Setup** in the menu bar.
The existing **Related → Setup** entry remains available after **Bifrost Setup**.
In Icelandic, choose **Uppsetning → Uppsetning verkefna**.
The page is not in search (#342).

Open **Technician Setup** (**Uppsetning tæknimanna**) from **Bifröst → Setup**. It is
also under **Related** and is shown to users with the right to the page
(`PROJ TS ADMIN ori`). It is not in search.

**Time Sheet Usage Lines** (**Notkunarlínur tímaskýrslna**) opens from the time sheet
with **Usage Lines** (**Notkunarlínur**) on **Time Sheet Card**, **Manager Time Sheet
List** and **Time Sheet Archive Card**, and shows the lines of that time sheet only. The
action is shown to users with the right to the page: `BIFROST Read ori` or
`BIFROST Full ori`. The page is not in search.

Open **Set up Bifrost Projects** from Assisted Setup, from the action on **Projects Setup**
or from Foundation's registered applications (#113). The guide is not in search. It has five steps: Welcome,
HTTP (status only: Projects calls no external service and is registered with Foundation
as not needing outbound HTTP, so the step shows Not needed, or Enabled if an administrator
turned Allow HttpClient Requests on; it never prompts or changes the setting), Access (the Projects role sets), Domains, Field service (only when that domain
is on) and Finish. Finish saves the domains and field service settings; closing the guide
saves nothing.

### Domains

Each company turns on the domains it uses (Gunnar 27.11.2026). A new company starts with
every domain off. A type whose domain is off is not listed and a call to it is refused
with `PreconditionFailed`, `parameter` `domain` and a `nextStep` that names the domain.
Upgrading from 28.1.1 turns every domain on for a company that had Projects enabled (or
had no setup row) and leaves a switched-off company off.

| Domain | Message types |
|---|---|
| Project operations | `Projects.Project.*`, `Projects.Task.*`, `Projects.PlanningLine.*`, `Projects.WIP.*`, `Projects.WIPMethod.*`, `Projects.Usage.Get`, `Projects.Usage.Link`, `Projects.PurchaseLine.Link`, `Projects.ItemUsage.Post`, `Projects.ItemCost.Update`, `Projects.Quote.Send`, `Projects.ProjectArchive.Get` (27) |
| Time sheets | `Projects.TimeSheet.*`, `Projects.TimeSheetLine.*`, `Projects.MyTimeSheet.*`, `Projects.MyTimeSheetLine.Set`, `Projects.TimeSheetApproval.*`, `Projects.PendingApproval.Get`, `Projects.Absence.Register` (20) |
| Time sheet usage | `Projects.Usage.Register`, `.Submit`, `.Approve`, `.Reject`, `.Transfer`, `.Reverse`, `.List` (7) |
| Field service and van | `Projects.MyDay.Get`, `Projects.VisitBrief.Get`, `Projects.Visit.*`, `Projects.VisitItem.Register`, `Projects.VanStock.Get`, `Projects.VisitReport.Get` (9) |
| Follow-up requests | `Projects.FollowUp.*` (4) |
| Reports and statistics | `Projects.Statistics.Get`, `Projects.BudgetVsActual.Get`, `Projects.Report.Get`, `Projects.ResourceAllocation.Get`, `Projects.ResourceCapacity.Get` (5) |

### Company switch

`Enabled` is on by
default. Disabling it hides enabled write operations and returns an explicit error
when a caller invokes one. Setup is company-specific. The Read role can read the
switch; the Full role can administer it. Neither extension grants Foundation Setup
tabledata, a new assignable role, or native project table privileges.

`Help.MessageTypes.Get` discovers the twenty-one registered `Projects.*.*` types, including `Projects.PurchaseLine.Link`, `Projects.ItemUsage.Post`, `Projects.WIPMethod.Get`, `Projects.WIPMethod.Set` and `Projects.Report.Get`.
`Help.Implementation.Get` describes each version 1.0 operation and its nested schema.
Descriptions, selection help and keywords support en-US and is-IS.

### Setup status in `Help.Apps.Get`

`Help.Apps.Get` for **Bifrost Projects** reports the setup status from this app (`statusSource: "app"`), without changing company data: `ready`, the ordered `setupSteps` (SETUP, ENABLED, DOMAINS, plus TRAVELWORKTYPE and MILEAGERESOURCE when Field Service and Van is on), the first open step as `nextStep`, and detail `notes` (areas turned on, and rounding, client time tolerance and unplanned tasks when set), in the language of the request. When setup is complete, `nextMessageType` is a read-only type of a turned-on area (`Projects.Usage.Get`, `Projects.MyTimeSheet.Get`, `Projects.Usage.List`, `Projects.MyDay.Get`, `Projects.FollowUp.List` or `Projects.Statistics.Get`). Projects answers only for its own app id; other apps are not affected. (#139)

## Request fields

All calls require a JSON object in `data`. Project, task and planning-line calls
use `projectNo` (maximum 20 characters). WIP method calls use `code` instead;
Get may omit it to list methods. See the [WIP method setup contract](contracts.md)
for these two types. `subject` is not used. Update operations change only supplied fields,
but Business Central can also change fields that depend on them (see the planning line below).
Create operations fail if the key already exists; they do not silently update it.

- Project: `description` (100), `billToCustomerNo` (20), `personResponsible` (20),
  `startingDate`, `endingDate` (ISO dates), `currencyCode` (10), optional `tasks[]`.
- Task: required `taskNo` (20); optional `description` (100), `taskType`
  (`Posting`, `Heading`, `Total`, `Begin-Total`, `End-Total`), `totaling` (250),
  nonnegative integer `indentation`, optional `planningLines[]`.
- Planning line: required `taskNo` (20), positive integer `lineNo` (optional on a standalone
  `Projects.PlanningLine.Create`: when omitted the next number in the task is used, highest
  existing + 10000 or 10000, and the response returns it; required on update, delete and in
  nested `planningLines[]`); optional `type`
  (`Resource`, `Item`, `G/L Account`, `Text`; omitted on a new line: `Resource`; omitted on
  an existing line: the current type is kept), `lineType` (`Budget`, `Billable`,
  `Both Budget and Billable`), `no` (20), `description` (100; omitted on a new line: the
  name or description of the record in `no`), `planningDate`, `unitOfMeasureCode` (10),
  numeric `quantity`, `unitCost`, `unitPrice`. On an existing line an omitted `description`
  keeps its text only when neither `type` nor `no` is sent. `type` clears `no` and
  `description`, and `no` can replace the text with the name or description of the record.
  To keep or set a text, send `description` in the same call.

Nested tasks inherit their project number; nested planning lines inherit both
parent keys. Nested `operation` defaults to `Create`. Use `operation: "Update"` to
change an existing nested task or planning line atomically with the parent. A missing
update key or duplicate create key produces a native error and rolls back the entire operation.
BC validates task totaling/indentation and resource, item and G/L planning fields.
Normal BC prerequisites still apply.

`billToCustomerNo` is required on `Projects.Project.Create` with a non-empty `tasks[]` or with `copyTasksFrom`
(`MissingParameter` without it), because Business Central refuses a task on a project without a bill-to customer.
Otherwise the project is created without it (verified on BC 29 W1 and IS). The project needs a bill-to customer before it can be invoiced; Business Central checks this when
invoicing, so set it early (see the example). On `Projects.Project.Update` omitted preserves the current value.

## Responses and errors

Success returns `status: "Success"` and `projectNo`; task and planning-line calls
also return `taskNo`, and planning-line calls return `lineNo`. There are no posts
or time sheet operations in these six types.

Malformed or null values, overlong codes, invalid dates/enums and wrong-shaped
nested arrays return `InvalidParameterFormat`; missing/empty identifiers return
`MissingParameter`. Multiple problems return `MultipleErrors` with every parameter
path. An unknown project, task, customer or currency returns `RecordNotFound` with
`parameter` and `received`; a task that already exists returns `PreconditionFailed` on
`taskNo` (`tasks.taskNo` for a nested task); a starting date after the ending date returns
`InvalidParameter` on the date that was sent. Other native validation returns
`BusinessCentralError`. `Projects.Statistics.Get`, `Projects.BudgetVsActual.Get`, `Projects.Usage.Get`, `Projects.Usage.Link`, `Projects.WIP.Get` and
`Projects.WIP.Calculate` also return `RecordNotFound` for an unknown record, with
`parameter`, `received` and a translated `error` and `nextStep`.
Permission checks return `PermissionDenied` before licensing or writes. All native
writes use validation and table triggers in one rollback boundary. Foundation's
`Omit Commit` flag preserves the caller transaction: errors then propagate to the
outer dispatcher rather than forcing a nested commit.

## Example

After creating your own customer `XCUSTOMER` (send it as `billToCustomerNo`), send:

```json
{
  "type": "Projects.Project.Create",
  "version": "1.0",
  "data": {
    "projectNo": "XPROJECT",
    "billToCustomerNo": "XCUSTOMER",
    "description": "Example project",
    "tasks": [{"taskNo": "X100", "description": "First task"}]
  }
}
```

A new `billToCustomerNo` on `Projects.Project.Update` updates the planning lines, as on
the Project Card when the question is answered Yes. The Sell-to customer follows only when
it is blank. A new customer with a currency sets the invoice currency and clears the project
currency.

On update, `quantity`, `unitCost`, `unitPrice`, `no` and `unitOfMeasureCode` sent in one call
give the same amounts as separate calls, and a line discount per cent is kept.

## Create a project with tasks copied from another project

`Projects.Project.Create` accepts an optional `copyTasksFrom` (an existing project number, 20 characters maximum) and copies that project's tasks into the new project, as Business Central's Copy Project Tasks action does. The new header still comes from `projectNo`, `billToCustomerNo`, `description`, the dates and `currencyCode`.

```json
{"type":"Projects.Project.Create","version":"1.0","data":{"projectNo":"XTARGET","billToCustomerNo":"XCUSTOMER","description":"Copy of XSOURCE","copyTasksFrom":"XSOURCE","fromTaskNo":"X100","toTaskNo":"X900","copyPlanningLines":true,"copyPrices":true,"copyQuantity":true,"copyDimensions":true,"planningLineType":"Budget"}}
```

- `fromTaskNo` and `toTaskNo` are an inclusive source task range; either may be omitted.
- Only tasks are copied by default. Send `copyPlanningLines: true` to copy planning lines too; `copyPrices`, `copyQuantity` (default true) and `planningLineType` (`Both` default, `Budget`, `Billable`) then apply. `copyDimensions` (default true) applies to the copied tasks. Flags must be JSON Booleans.
- `copyTasksFrom` cannot be combined with a non-empty `tasks[]` (`ConflictingIdentifiers`); copy first and then call `Projects.Task.Create`, or create with `tasks[]` and then call `Projects.Task.CopyFrom`.
- The copy options without `copyTasksFrom`, a `fromTaskNo` above `toTaskNo`, or an invalid Boolean or `planningLineType` is `InvalidParameterFormat`. An unknown source is `RecordNotFound` on `copyTasksFrom`. Missing task (or planning line) permissions are `PermissionDenied`. Nothing is inserted for these refusals.
- A native failure while copying rolls back the new project and everything copied (`BusinessCentralError`). The response is unchanged: `status` and `projectNo`. Without `copyTasksFrom`, Create behaves as before.

## Copy a project

```json
{"type":"Projects.Project.Copy","version":"1.0","data":{"projectNo":"XSOURCE","targetProjectNo":"XTARGET","fromTaskNo":"X100","toTaskNo":"X900","copyQuantity":true,"copyPrices":true,"copyDimensions":true,"planningLineType":"Both"}}
```

`projectNo` identifies the source. `targetProjectNo` is a new project number (20
characters maximum). Optional `description`, `sellToCustomerNo` and
`billToCustomerNo` override copied header fields. Both task-range endpoints are
inclusive and may be omitted; a number that is sent must be a task of the source project
(`RecordNotFound`), and `fromTaskNo` must not exceed `toTaskNo` (`InvalidParameter`). `planningLineType` is `Both` (default), `Budget` or
`Billable`. Quantity, price and dimension flags default to true and must be JSON
Booleans. Native Copy Job creates the target in Planning status and applies the
selected options. Success returns the new `projectNo` and `sourceProjectNo`.
An existing target or a native copy error rolls back the whole copy.

## Change status or blocking

```json
{"type":"Projects.Project.SetStatus","version":"1.0","data":{"projectNo":"XPROJECT","status":"Open","blocked":"None"}}
```

Send `status`, `blocked`, or both. Status accepts `Planning`, `Quote`, `Open` or
`Completed`. Blocking accepts `None` (unblock), `Posting` or `All`. Omitted state
fields are preserved. A call with neither state field returns `MissingParameter`.
The operation uses BC field validation, including native completion/WIP handling;
it does not assign status directly or bypass WIP requirements. Success returns
`status: "Success"` and `projectNo`. Native validation errors roll back both changes.

## Send a project quote

```json
{"type":"Projects.Quote.Send","version":"1.0","data":{"projectNo":"XPROJECT","documentSendingProfile":"EMAIL"}}
```

Sends the quote of a project in status `Quote` to its bill-to customer, as the
Send Project Quote action on the project card does, without its confirmation
window. The profile is `documentSendingProfile` (at most 20 characters, compared
in upper case, never cut), else the bill-to customer's Document Sending Profile,
else the profile marked Default. Every check runs before anything is sent:

- a project that is not in status `Quote` is `PreconditionFailed` (parameter `projectNo`, `received` is the status);
- a missing or unknown bill-to customer is `PreconditionFailed`;
- an unknown profile is `RecordNotFound`; a profile with a Disk channel, an e-mail settings prompt, or an e-mail channel without a customer address is `PreconditionFailed`.

Business Central then validates the electronic formats, sends through every
channel of the profile and archives the project by the Projects Setup rule
(Archive Projects). Its own errors come back as `BusinessCentralError` and roll
back. Success returns `projectNo`, `projectId`, `customerNo`, `customerName`,
`documentSendingProfileCode`, `documentSendingProfileSource` (`Request`,
`Customer` or `Default`) and `archived`. Not retry-safe: a second call sends the
quote again. Refusals and their `nextStep` follow the session language.

## Read or calculate WIP

```json
{"type":"Projects.WIP.Calculate","version":"1.0","data":{"projectNo":"XPROJECT","postingDate":"2026-10-16","documentNo":"XCALC"}}
```

`Projects.WIP.Get` requires only `projectNo`. Calculate also requires an explicit ISO
posting date and document number. It invokes the native WIP engine and its method,
blocked-project and field validations. Success returns `projectNo`, `entries` and
`glEntries`; each entry includes its number, document/date, accounts, amount, type
and completion state. Posted entries also include reversal state and G/L entry no.
Get reads one project and does not change or post its entries.

Native component coverage includes self-seeded read fixtures, an empty-project
calculation baseline, nonzero economic calculation and native G/L posting fixtures,
required options and native missing-method validation. Component tests are distinct
from shipping queue, bilingual Web Client and independent acceptance.
`Projects.WIP.Post` uses the Projects-owned gate mapped to the Read/Full role
extensions under the #18 decision. Shipping queue acceptance is tracked separately
in #17 and must use the exact deployed Foundation version. The historical EULA
refusal on an older Foundation deployment does not establish a current sandbox or
evaluation-company refusal. No consent, trial or licence state is written to obtain
a verification pass.

## Pending scope

WIP, statistics and usage link are implemented for issues #5, #6 and #8; shipping
acceptance and delivery remain pending. Issue #7 was
closed as not planned, with Gunnar's recorded skip comment; no query implementation
is claimed. Invoice helpers and other medium/low gaps stay in tracking #9 pending
Gunnar's decision. No acceptance or delivery is implied by this contract text.

## WIP posting and statistics

`Projects.WIP.Post` takes the same `projectNo`, ISO `postingDate` and `documentNo`
as Calculate. It invokes native BC WIP posting, retaining native checks and transaction
rollback. New ledger entries retain the calculated WIP document number. The caller
must hold the Projects Full role extension via `BIFROST Full ori` as well as native
business permissions. Projects Read grants no posting token write. The token table stores no data.

`Projects.Statistics.Get` takes `projectNo` and returns `currency: "LCY"` and
`statistics` with `budget`, `actual`, `billable`, `invoiced`. Each contains `resource`,
`item`, `glAccount`, `total`, each with `cost` and `price`. These are native BC
statistics amounts, including the native invoice sign convention.
`Projects.BudgetVsActual.Get` returns the same project totals plus `tasks[]` with
`taskNo` and the same `statistics` shape. Optional exact `taskNo` filters the task
breakdown only. Only posting tasks are included, avoiding total-task double counting.
Both operations are read-only and require native read permissions.

## Usage links

`Projects.Usage.Get` requires `projectNo` and `taskNo`, returning `links[]`
(`entryNo`, `lineNo`) and `planningLines[]` (`lineNo`, `quantity`,
`remainingQuantity`, `usageLink`). It does not change quantities.

`Projects.Usage.Link` additionally requires the exact usage `entryNo`. Supply a
positive existing `lineNo`, or `createPlanningLine: true` to use BC transfer from
usage. Creation accepts `lineType` Budget (default), Billable or Both Budget and
Billable; native BC may split budget and billable lines. The project must have
Apply Usage Link enabled. An entry from another project/task or an already linked
entry is rejected before changes. Existing planning lines must match the entry's
type, number, unit, location, variant and work type. Native validation and
rollback are retained. No journal or financial entry is posted by this message.

An unknown `projectNo`, `taskNo`, `entryNo` or `lineNo` returns `RecordNotFound` and
names the first one at fault, in that order. A missing `lineNo` without
`createPlanningLine: true` returns `MissingParameter` for `lineNo`. With
`createPlanningLine: true`, `lineNo` is not used.

## Standard project reports

`Projects.Report.Get` returns standard project reports as typed JSON detail rows or
as a base64 PDF using the standard report layout. It is read only and never posts
or changes project data. Custom layouts and scheduling are outside its scope.

| Parameter | Meaning |
| --- | --- |
| `report` | Required: `actualToBudget`, `analysis`, `wipToGL` or `register`. |
| `format` | Required: `json` or `pdf`. |
| `projectNo` | Exact project number, required except for `register`. |
| `taskNo` | Optional exact task within `projectNo`; unsupported for `wipToGL`. |
| `registerNo` | Required positive integer for `register`; unsupported otherwise. |
| `output` | Optional: `inline` (default) or `staged`. `staged` is for `format` `pdf` only and returns `stagingId`, `fileName` and `byteSize` instead of `pdfBase64`. |
| `fromDate`, `toDate` | Optional paired ISO dates, inclusive; filter posting and planning dates. |

With `output: staged` the PDF is stored in Blob Staging (owned by the caller, source `Projects.Report.Get`) and the response carries `staged: true`, `stagingId`, `contentType`, `fileName` and `byteSize`. Chain it in an Orchestrator playbook as `@N.stagingId`, for example into `Email.Draft.Set` attachments; the consuming step takes the row and abandoned rows are removed by Blob Staging retention.

JSON responses contain `status`, `report`, `format` and `rows`. Actual-to-budget
rows expose item/resource identifiers and budget, actual and difference values for
quantity, cost and price. Analysis returns task budget, actual, billable and
invoiced costs/prices, omitting rows with no selected amounts. WIP rows expose
account, posting group, WIP amounts, G/L balance and difference. Register rows
expose ledger entry and register numbers, project, posting date, document and
quantity/cost/price amounts. All monetary amounts use local currency.

An empty JSON report returns `rows: []`. PDF responses contain
`contentType: "application/pdf"` and `pdfBase64`, including the empty standard
report. When the native report produces no pages for an empty dataset, the response
contains a valid blank PDF instead of an empty string. Populated reports keep the
standard layout.

PDF reports render with the message language (`lcid`, resolved by Foundation: caller, Bifröst Setup, Company Information, 1033), so captions follow it. Dates and numbers follow the executing user's Format Region in User Settings when set, otherwise the culture of that language (1039: 15.12.2026, 5.580,00; 1033: 12/15/2026, 5,580.00). The session language and Format Region are never changed. JSON rows are not affected by the report language or Format Region. Example request:

```json
{"type":"Projects.Report.Get","data":{"report":"analysis","format":"json","projectNo":"PROJECT-001","taskNo":"TASK-001","fromDate":"2026-01-01","toDate":"2026-01-31"}}
```

An unknown report returns `InvalidParameter` with next step "Use one of the values
listed in the help." A missing required selector/filter returns `MissingParameter`
with "Pass the filter named in the refusal." Wrong JSON types, unknown keys,
missing records and conflicting project/task identifiers return
`InvalidParameterFormat`, `UnknownParameter`, `RecordNotFound` and
`ConflictingIdentifiers`, respectively, with corrective next steps. Missing native
read permissions returns `PermissionDenied`, naming BIFROST Read ori and native
project report permissions. Feature roles grant the report implementation; native
Business Central permissions remain the caller's responsibility.

## Add or change time sheet lines

`Projects.TimeSheetLine.Set` adds or changes the lines of one time sheet and their
hours per day, like the lines and day columns of the Time Sheet page. Every value goes
through Business Central validation, and all lines of the call are written together or
not at all.

```json
{"type":"Projects.TimeSheetLine.Set","data":{"timeSheetNo":"TS0001","lines":[
  {"type":"project","projectNo":"J00010","projectTaskNo":"1010","description":"Design","hours":[{"date":"2026-06-01","quantity":8}]},
  {"lineNo":20000,"hours":[{"date":"2026-06-03","quantity":2}]}]}}
```

- Omit `lineNo` to add a line (`type` is then required: `project`, `resource`,
  `absence` or `service`). Send `lineNo` to change an Open or Rejected line.
- Project lines send `projectNo` and `projectTaskNo` together; absence lines send
  `causeOfAbsenceCode` (the resource must be linked to an employee); service lines send
  `serviceOrderNo`. `workTypeCode`, `description` and `chargeable` are optional.
- `hours` sets the listed dates only. Other dates keep their hours, and `0` keeps the
  day with zero hours: this type never deletes a record.
- Submitted or approved lines are refused with `PreconditionFailed` and the next step
  "Reopen the line with Projects.TimeSheet.Reopen, then send the change again." Posted
  lines, a type change on an existing line and new assembly lines are also refused.
- Other refusals: `MissingParameter`, `InvalidParameterFormat`, `UnknownParameter`
  (with a path such as `lines[0].hours[1].x`), `RecordNotFound`,
  `ConflictingIdentifiers` (same `lineNo` twice), `InvalidParameter`, `InvalidLine`
  (hours dates), `LimitExceeded` (more than 100 lines), `PermissionDenied` and
  `BusinessCentralError` (a validation failed; nothing is written). Each has a next step.
- Generic `Data.Records.Set` writes to time sheet lines and details are refused and
  point to this type.
## Self-service and approval time sheets

Seven types let an employee work on their own time sheets and an approver work on their queue
(projects#38). The caller is always the signed-in session user; the request never names a user.

| Type | Who | Effect |
|---|---|---|
| `Projects.MyTimeSheet.Get` | Owner | Reads own sheets (Owner User ID = caller) with lines, daily hours (`days`), `totalHours` and `comments`. Optional `timeSheetNo`, `from` + `to`, `status` (Open, Submitted, Rejected, Approved), `take` (1..100), `skip`. |
| `Projects.MyTimeSheet.Create` | Owner | Creates the own sheet for one period (`startingDate` on the Time Sheet First Weekday; optional own `resourceNo`; when omitted, the Resource No. of the caller's Bifröst user setup is used first, otherwise the only time sheet resource the caller owns, and it is required when the caller owns several and the setup names none), with the rules of the native Create Time Sheets report. The caller does not need Time Sheet Admin. An existing sheet returns `created` false. |
| `Projects.MyTimeSheetLine.Set` | Owner | Adds or edits own lines (`timeSheetNo`, `lines` 1..100: optional `lineNo`, `type` Job or Resource, `projectNo`, `taskNo`, `workTypeCode`, `description`, `days` [{`date`, `hours`}]). Only Open or Rejected lines can change; an edited rejected line returns to Open. All entries are one transaction. Optional `chargeable` changes billing without changing omitted hours or description. Preferred keys: `type` project/resource, `projectTaskNo`, `hours` [{`date`, `quantity`}]; legacy keys remain accepted. Send each date once on a line, with 0 to 24 hours. An explicit hours edit leaving an unposted line at zero total deletes that line and its day details, returning `deleted: true`; a zero day stays if other days have hours. Submitted, Approved and posted lines return `PreconditionFailed`. |
| `Projects.MyTimeSheet.Submit` | Owner | Submits own open lines (`timeSheetNo`, or `resourceNo` + `date`; optional `lineNos`). |
| `Projects.TimeSheetApproval.Get` | Approver | Reads sheets whose Approver User ID is the caller and that hold submitted lines. A sheet the caller both owns and approves is listed too. Optional `timeSheetNo`, `from` + `to`, `take`, `skip`. |
| `Projects.TimeSheetApproval.Approve` | Approver | Approves submitted lines, per line (`lineNos`) or for the whole sheet. |
| `Projects.TimeSheetApproval.Reject` | Approver | Rejects submitted lines with an optional `comment` (80 characters). The comment is returned on the line by `Projects.MyTimeSheet.Get`. |

Every call that names a sheet checks owner or approver before anything is read or written, and
the native writer checks again. Another user's sheet is refused with `PermissionDenied`, a
`nextStep` and no record data. Segregation of duties comes from the resource's approver setup in Business Central: only the named approver decides, and a user who is both owner and approver may decide on their own sheet, exactly as in the BC client. A caller who
is not the time sheet owner (or approver) of any resource or sheet is refused. Line.Set, Approve and Reject
commit on success and roll back every selected line on failure, as the `Projects.TimeSheet.*`
administrator types do. Item and resource usage lines are not part of these types; they use the `Projects.Usage.*` types
below (#52).

Role sets: assign `PROJ TS SELF ori` (the four My* types), `PROJ TS APPROVER ori` (the three Approval types)
or `PROJ TS POST ori` (`Projects.TimeSheet.Post` and `.Archive`) together with `BIFROST Read ori`. The
sets are convenience bundles with direct tabledata, so a user who has them can also open time sheets in
the client, exactly as with native BC time sheets. Segregation of duties for approval comes from the resource's approver setup in Business Central (Approver User ID), checked in code. Posting is separated by journal and posting rights: only
`PROJ TS POST ori` carries the journal, ledger and register data a post needs. A posting user also needs
read access to the project's master data (customer, posting groups, prices), for example `D365 READ`. A self-service user
who creates sheets with `Projects.MyTimeSheet.Create` likewise needs ordinary read access (the native Create Time Sheets report
reads dimension and setup captions), for example `D365 READ`; every write right still comes from `PROJ TS SELF ori`. The owner and approver
checks in code apply in every role.

## Compare resource capacity with time sheets and usage

```json
{
  "type": "Projects.ResourceCapacity.Get",
  "data": {
    "resourceNo": "RESOURCE-001",
    "periodType": "month",
    "fromDate": "2026-01-01",
    "toDate": "2026-01-31"
  }
}
```

Returns `status`, `periodType` and `rows`. Each row contains `resourceNo`, `fromDate`, `toDate`, `capacity`, `timeSheetHours` and `usage`.

| Input | Meaning |
|---|---|
| `resourceNo` | Optional exact resource number, at most 20 characters. |
| `resourceGroupNo` | Optional exact resource group; combines with `resourceNo`. Omit both selectors for all visible resources. |
| `periodType` | Required: `day`, `week`, `month`, `quarter` or `year`. |
| `fromDate`, `toDate` | Required inclusive ISO dates. Partial periods are clipped; weeks end Sunday. Maximum 53 periods. |

`capacity` sums Res. Capacity Entry quantities. `timeSheetHours` sums the day entries of the resource's open and archived time sheets (found through the time sheet header), on the days inside each period. Every status and line type counts, absence too. `usage` sums Res. Ledger Entry **Usage** quantities in the resource base unit by posting date, including negative corrections; Sale entries are excluded. Capacity and usage use the resource base unit. Time-sheet quantities are native hours. Time-sheet hours can overlap posted usage: do not add them together. Missing entries return zero.

The call changes no business data. It requires Projects to be enabled and the caller to have read access to Resource, Resource Group, Res. Capacity Entry, Res. Ledger Entry, Time Sheet Header, Time Sheet Header Archive, Time Sheet Detail and Time Sheet Detail Archive. Business Central security filters continue to apply.

Invalid period types return `InvalidParameter`; more than 53 periods returns `LimitExceeded`. Missing/invalid/unknown parameters, nonexistent selectors and conflicting resource/group selectors return a Bifröst error code with a localized `nextStep`. Help is available in en-US (1033) and is-IS (1039).

Related: `Projects.ResourceAllocation.Get` uses the same resource/group selectors, calendar boundaries and `rows` identity fields; it reports planned project allocation and availability instead of time-sheet and posted usage quantities.

## Time sheet usage lines

Usage lines record items and resources a user used on a time sheet line (tools, km driven, bolts). A line belongs to a time sheet and one of its lines, carries a state and goes through approval into a journal. Native time sheet lines have no item type, so the usage sits in its own table (`TS Usage Line ori`). Use the dedicated messages; a generic `Data.Records.Set` of `Status`, `Reversed` or the journal fields is refused with a hint naming them.

| Message type | Who | What it does |
|---|---|---|
| `Projects.Usage.Register` | owner of the sheet | Creates an Open line. Keys: `timeSheetNo`, `lineNo`, `type` (Item or Resource), `no`, `date` (inside the sheet week), `quantity` (> 0), optional `unitOfMeasure`, `description`. The item or resource must exist and not be blocked. |
| `Projects.Usage.Submit` | owner | Open or Rejected lines become Submitted. Keys: `timeSheetNo`, optional `entryNos`. |
| `Projects.Usage.Approve` | approver named on the sheet | Submitted lines become Approved. |
| `Projects.Usage.Reject` | approver | Submitted lines become Rejected, optional `comment` (at most 250 characters). The owner can submit them again. |
| `Projects.Usage.Transfer` | approver | Creates journal lines for Approved lines, once, in one transaction; nothing is posted. |
| `Projects.Usage.Reverse` | approver | Flags a Posted line Reversed, once. With `createJournalLine: true` it also creates a journal line with negative quantity. |
| `Projects.Usage.List` | owner, approver | Read-only, paged (`skip`, `take` at most 200). Filters `timeSheetNo`, `status`, `pending` (`true`: Submitted lines addressed to the caller as approver; `false` or omitted: no such filter; any other value is refused with `InvalidParameterFormat`). |

States: Open, Submitted, Approved, Rejected, Transferred, Posted. Transferred means a journal line exists. Posting that journal line sets Posted and stores the ledger entry number; deleting the journal line before posting returns the line to Approved.

Journal mapping: an item line goes to the Item Journal (negative adjustment), a resource line to the Resource Journal (usage). A line whose time sheet line has a project goes to the Job Journal. Send `itemTemplate`/`itemBatch`, `resourceTemplate`/`resourceBatch` or `jobTemplate`/`jobBatch` for each kind present. Transfer and Reverse need write access to those journal tables and are refused with a next step otherwise. Owner `Projects.Usage.Register/Submit/List` calls accept `BIFROST Read ori` + `PROJ FIELD TECH ori` without journal permissions. Approver and back-office actions use `BIFROST Full ori` + `PROJ USAGE ori` (`BIFROST Read ori` + `PROJ USAGE ori` suffices for List); `PROJ USAGE ori` grants the Base Application time sheet, item, resource, journal and ledger data. The journal document number is `TSU` plus the entry number (`TSR` for a reversal).

## Events that can start a playbook

Projects reports three events through Foundation (`Bifrost Event Type ori`). A listener such as Orchestrator can start a playbook from them. Projects depends on Foundation only: without a listener nothing changes in the app.

| Event | Main record | Reported when | Values | Example filter (`tableView`) |
|---|---|---|---|---|
| Field Visit Completed | `Proj. Field Visit ori` | A field visit gets the status Completed. Start, stop, sign and unlock give no event. | `projectNo`, `taskNo` | `WHERE(Project No.=CONST(PR00100))` |
| Follow-up Request Status Changed | `Proj. Follow-up Request ori` | A request is created (empty to Open), converted or rejected. | `oldStatus`, `newStatus`, `projectNo`, `taskNo`, `convertedTaskNo` | `WHERE(Status=CONST(Converted))` |
| Time Sheet Usage Status Changed | `TS Usage Line ori` | A usage line is created (empty to Open, also from a field visit or the van), submitted, approved, rejected, transferred to a journal or posted, or goes back to Approved because its journal line is deleted. | `oldStatus`, `newStatus`, `projectNo`, `taskNo` | `WHERE(Status=CONST(Approved))` |

- **Values:** every value is text and always present. The statuses are the English names whatever the language of the user. `oldStatus` is empty for a new record, and `convertedTaskNo` is empty until the request is converted. No name, resource, quantity, hours, signature, note, comment or approver is sent. A playbook that needs them reads the record with its own rights.
- **Project of a usage line:** it is read from the time sheet line, or from the archived line. It is empty when the line is not for a project, no longer exists, or the user may not read time sheets. The usage table has no project field, so **usage events cannot be filtered by project**.
- **Status in a filter:** the filter sees the record as it was at the event. The record can have changed again when the playbook runs, so use `newStatus` from the request.
- **No event** when the status does not change (a reversal keeps Posted), when a request is refused or answered again for the same `clientRequestId`, for a posting preview, and for `Projects.FollowUp.Convert` with `preview: true`.
- **One event for each line.** Approving or posting many lines gives one event for each. Orchestrator turns an event line off after 1000 events in an hour, so an event line for usage should have a filter.
- **When a listener fails:** the event is reported after the change is written, in the same transaction, and immediate execution is never allowed. A listener must contain its own errors. If it does not, the message call answers with an error and its changes are rolled back, or the journal posting stops.

## Read a time sheet

```json
{"type":"Projects.TimeSheet.Get","data":{"timeSheetNo":"TS00001"}}
```

Returns `timeSheets` with the header, lines, daily hours, line and day statuses,
and line totals. Only the authenticated owner or approver may read a sheet;
blank assignments grant no access. Native read permissions are also required.
Status names remain English enum names in both supported locales.

| Selection | Request data |
|---|---|
| One sheet by number | `{"timeSheetNo":"TS00001"}` |
| One sheet containing a date | `{"resourceNo":"R001","date":"2026-11-18"}` |
| Paged list | `{"resourceNo":"R001","from":"2026-11-01","to":"2026-11-30","take":20,"skip":0}` |

List filters are optional. `from` and `to` must be supplied together and select
sheet periods that overlap the inclusive range. All daily hours on each selected
sheet are returned. `take` is 1–100 (default 20); `skip` is a nonnegative integer
(default 0). Results are ordered by sheet number and include only authorized
sheets. When `hasMore` is true, add the number returned to `skip` for the next page.
Concurrent sheet changes can shift offset-based pages.

Single-sheet selectors cannot be mixed with paging or range filters. An empty
list for a mapped caller succeeds; a caller with no resource or sheet mapping
receives `PermissionDenied`. An unauthorized sheet returns `PermissionDenied`
without record data. Invalid input and missing records return typed Bifröst
errors with a localized `nextStep`. The help catalogue (description, selection
text and keywords) follows en-US or is-IS. Foundation publishes machine-readable
contract chapters in English at every LCID (core #1239).
Related operations: `Projects.PendingApproval.Get`, `Projects.TimeSheet.Submit`.

## Time sheet date on project-invoiced sales lines

Invoices and credit memos created from project planning lines (the Create Sales Invoice action on project planning lines, or Foundation's `Project.Ledger.CreateSalesInvoice` / `Project.Ledger.CreateSalesCreditMemo`) store **Time Sheet Date** on each sales line: the planning line's Document Date, or its Planning Date when Document Date is blank. Posting carries the date to the posted invoice and credit memo lines. Lines that were not created from a project keep a blank date.

The column is read-only and sits before Description on Sales Invoice Subform, Sales Cr. Memo Subform, Posted Sales Invoice Subform and Posted Sales Cr. Memo Subform. It is shown in companies that have project-invoiced sales lines (lines with a Job Contract Entry No.); Business Central decides repeater column visibility once when the lines part opens, so in those companies ordinary documents show the column with a blank date. Users can hide it through personalization.

The field is an ordinary table field, so `Data.Records.Get` on `Sales Line`, `Sales Invoice Line` or `Sales Cr.Memo Line` returns it as `TimeSheetDateori`; no message type changed. On install and upgrade, blank dates on existing open and posted project lines are filled from the planning line with the same Job Contract Entry No.; running it again changes nothing.


## Purchase project demand

Use `Projects.PlanningLine.CreatePurchaseOrder` to preview uncovered item demand on an open project, then confirm the planning-line count to create linked purchase orders by vendor. Finish pending Order Planning work first. Budget and combined budget/billable lines are eligible; covered, text and billable-only lines are reported as skipped. Receiving and invoicing the resulting orders posts native usage on their task. For company-wide supply use the requisition or planning worksheet instead.

## Technician day plan and visit brief (#82)

Assign `BIFROST Read ori` together with `PROJ FIELD TECH ori`. The role includes the time-sheet self-service bundle and read-only project/site/stock data, with RIM (no delete) on usage lines and no project journal or project/task/planning writes. The dedicated Team Member SaaS Effective Permissions check is NOT_RUN until the test user exists on 23 November 2026.

Ask `Projects.MyDay.Get` with optional ISO `date` (today by default), an optional own `resourceNo` (when omitted, the Resource No. of the caller's Bifröst user setup is used first, otherwise the only resource the caller owns; required when the caller owns several and the setup names none), and `include: ["items", "address"]` (default: address). The response contains `technician`, ordered `visits`, `nextVisit` or null, a one-sentence `summary`, and ready-made `nextSteps`. Each visit is a Resource planning line for the selected resource and date; ties sort by task, line and project. Resource quantities are reported as plannedHours; configure resource units as hours. Logged hours come from the caller's own sheet details on the requested date, and openUsage counts unreversed Open usage on that task/date. `detail: "full"` includes the optional sections by default; `full` is the only allowed value.

Ask `Projects.VisitBrief.Get` with required `projectNo` and `taskNo` (and optional owned `resourceNo`). It returns project/task descriptions, the project's ship-to snapshot, remaining planned resources/items, own task time across all dates, own usage, project/task systemIds in `recordIds`, summary and nextSteps. `history` and `followUps` are currently empty, reserved for #83/#87. Projects does not read attachments or depend on another feature app.

A missing current sheet or task line is a successful read: nextSteps offers `Projects.MyTimeSheet.Create` or `Projects.MyTimeSheetLine.Set` with parameters. No read writes anything. Missing identifiers, malformed dates/types/lengths, unknown keys/records, ambiguous ownership, foreign resources and unmapped callers return typed Foundation errors with localized nextStep guidance. Help chapters stay English in both 1033 and 1039; discovery and refusals are localized.

### Read project comments before registering time

```json
{"type":"Data.Records.Get","subject":"Comment Line","data":{"tableView":"WHERE(Table Name=CONST(Job),No.=CONST(<projectNo>))"}}
```

Project managers keep time-registration guidance in these native project comments: for example, all time on an internal project is not chargeable, task 1010 is not chargeable, or use work type DV. Read and follow the comments before using `Projects.MyTimeSheetLine.Set` or `Projects.TimeSheetLine.Set`; the planning Help for `Projects.MyTimeSheet.Get` and `Projects.MyDay.Get` points to the same source. No fields are added to Project or Project Task.

## Descriptive follow-up parts

`Projects.FollowUp.Convert` turns `{ "description": "Hose 3 m", "quantity": 2 }` into a text planning line described as `2 x Hose 3 m`. Preview returns the same description.

The quantity is always written first, including `1`. Numbers use a decimal point without trailing zeros in both languages, for example `1.5 x Hose 3 m`. The combined description is cut at 100 characters at the end so the quantity remains visible. The follow-up request keeps its original description and quantity. Parts with `itemNo` retain their native item planning line and quantity.
