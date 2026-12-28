# Field-service next-step acceptance (issue 294)

Run `MCP_CONNECTION=<own tenant> node test/mcp/field-service-next-steps.cjs <results.json>` with Foundation, Foundation Tests, Projects and Projects Tests installed on your own tenant. Codeunit 97184 seeds and removes synthetic fixtures using its `Mcp294SeedOwnedFixture` and `Mcp294CleanupOwnedFixture` test helpers.

The harness calls MyDay and VisitBrief in 1033 and 1039, dispatches every suggested step unchanged, checks deduplication and zero hours, and reads back translated refusals, nextStep and catalogue text plus English help. Cleanup is checked after every case. The AL tests also cover one sheet-create step for two visits, a non-Monday first weekday, and an empty day. No provider call or new message type is involved.

# Time sheet concurrency acceptance (issue 172, round 4 question 5)

`time-sheet-concurrent.cjs` opens two independent MCP server processes (two Business Central sessions) and calls
`Projects.TimeSheet.TransferToJournal` for the same source day into two different journal batches at the same time
(`Promise.all`). A third process seeds and cleans the fixture through the Projects Tests helpers
`Mcp172SeedConcurrent` and `Mcp172CleanupOwnedFixture` (codeunit 97147, run with isolation disabled) and counts the persisted lines.

Four cases: 1033 and 1039, each with and without `expectedCount`. Each case asserts:

- at most one persisted journal line for the source day across both batches (exactly one after the race);
- exactly one call reports the line created;
- without `expectedCount` the other call creates nothing and names the other batch; with `expectedCount` it is refused and leaves no line in its batch;
- a retry with the corrected count creates nothing and the persisted count stays one.

Run on your own tenant only, with Foundation, Foundation Tests (`Test.Eula.Set {"approved":true}`), Projects and Projects Tests published:

    MCP_CONNECTION=<own tenant> node test/mcp/time-sheet-concurrent.cjs [results.json]

This is an own-tenant acceptance harness, not part of CI: the CI test runner isolates each codeunit and cannot start sessions.

# Refusal guidance acceptance (issue 304)

`refusal-guidance.cjs` checks the time-sheet Reject, Approve and Create refusals and
project Archive/Get refusals through the public MCP dispatcher in 1033 and 1039.
It covers missing, blocked and disabled resources, comment length, missing project
and version, a project without archives, and archived versions of a deleted project.
It also reads back localized catalogue text and checks that errors help stays English.

Run only on your own tenant, with Foundation Tests, Projects and Projects Tests installed:

    MCP_CONNECTION=<own tenant> node test/mcp/refusal-guidance.cjs <results.json>

The harness uses the existing `Test.Records.Set/Delete` helpers to create synthetic
`XW1304-*` fixtures. It refuses an occupied fixture namespace, restores the Projects
setup switches, deletes its fixtures in `finally`, and verifies the cleanup. It changes
neither the write guard nor session approval. No provider calls are made.

# Descriptive follow-up parts (issue 295)

    MCP_CONNECTION=<own tenant> node test/mcp/follow-up-descriptive.cjs [results.json]

Requires Foundation Tests, Projects and Projects Tests. The harness uses the existing
97198 test codeunit's seed and cleanup helpers with isolation disabled. It checks
quantities 2, 1.5 and 1, a 100-character description, preview rollback, persisted text,
unchanged request/item data and retry refusals in 1033 and 1039. It reads the help and
catalogue in both languages. Cleanup restores displaced resource mappings and removes
only its X87 fixture. No provider calls, new message types or delete messages.
