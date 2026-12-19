# Time sheet approval caller guard (#205)

`TS Sheet Approve Impl ori.ExecuteBifrostTask` checks `Argument.AssertIsLicensed()` before setup, version, permission or input processing. Licensed requests retain the existing approval behavior. No message parameters, public procedures or object IDs change.

| Acceptance criterion | Automated proof |
| --- | --- |
| AC1: first-statement guard, no deprecated AssertLicense call | Source inspection of codeunit 70013569 |
| AC2: direct unlicensed call refuses without approval | `TS Decision Tests.Scenario_205_AC02_UnlicensedDirectCall_LeavesSubmitted` commits a submitted line with the caller as approver, calls the implementation directly, expects Foundation's licence error, re-reads Submitted and checks an empty response. It restores the language and deletes the fixture. Approve has no outbound call. |
| AC3: dispatched positive approval | `TS Decision Tests.Scenario_AC06_Approve_Submitted_ThenUnchanged` asserts Success, Approved and an unchanged repeat call through the dispatcher. |
| AC4: existing behavioral tests use the licensed boundary | Both `TSDecisionTests.Execute` and `TSApproveContractTests.Execute` call `Projects Test Library ori`, which calls `Dispatcher.EnqueueAndProcess`. This includes Reject tests sharing the helper. No licensed state is fabricated. |

Run codeunits **97103, 97145, 97152 and 97160** in English (1033) and Icelandic (1039) on the assigned own tenant. The new direct-call assertion pins 1033 only around the error, then restores the previous language. Other localized expectations follow the session language.

The restrictive Read-role tests retain the exact PermissionDenied response and guidance. Unknown-key tests now expect the exact Foundation dispatcher guidance, since its contract check refuses the request before the implementation does; status, code and parameter assertions remain intact.

MCP verification can use the existing `Test.SelfServiceFixture.Seed` on an otherwise empty CRONUS test fixture: approve line 10000 of `X38M-Q1` in 1033 and line 20000 in 1039, expect Approved, and refuse a call for `X38M-FOR`. Always run `Test.SelfServiceFixture.Cleanup` afterward. Read the Approve help and contract in both languages. No pages or actions change; screenshots are not applicable.

Zero-warning compilation also removes an existing redundant begin/end pair in `TS Self Service Mgt ori` and an unused variable in its test codeunit. Neither changes behavior. No warning suppression is added.
