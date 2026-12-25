# Issue 207: licensed caller for time-sheet submission

`TS Sheet Submit Impl ori.ExecuteBifrostTask` now calls `Argument.AssertIsLicensed()` before the domain gate. There was no obsolete `AssertLicense` call to remove. Metadata getters are unchanged; ExecuteBifrostTask is the only public work entry in this implementation.

| Criterion | Implementation and verification |
| --- | --- |
| AC1 | Guard is the first statement in codeunit 70013575. |
| AC2 | `Issue207_AC02_DirectCall_English` and `Issue207_AC02_DirectCall_Icelandic` in 97148 call the implementation directly with a temporary argument and a valid owned sheet. They assert refusal, unchanged header status FlowFields, line status, detail quantity, header/line/detail/comment counts, and no response. Exact licence text is checked in 1033; 1039 requires a raised error. There is no outbound queue for this message type. |
| AC3 | `Issue207_AC03_Dispatcher_Submits` in 97148 creates TS Submit Fixtures through its page action, invokes Dispatcher through Projects Test Library, checks Success without an error code and native Submitted status, and cleans the fixture. Existing submit and retry tests also use Dispatcher. |
| AC4 | Existing submit cases in 97148 use Dispatcher. The omit-commit component check calls the native manager because Dispatcher establishes its own transaction. Restricted 97151 and 97103 checks assert the new direct-call licence refusal and retain their existing native permission refusal assertions through the manager; no test is skipped and no permission assertion is removed. |

The three clarify-gate answers in issue 207 are applied. No post-clarification ruling existed at pickup. No new objects, public parameters, user-facing text, translations or permission grants are introduced. A redundant block in the existing self-service manager was removed to resolve baseline CodeCop AA0005 without changing behavior.

Docs: no docs impact (licensed callers retain the existing contract).
Screenshots: n/a (no page or action changed).
Licence-path checks: NOT_RUN per the standing per-PR ruling; caller-guard regression tests do not change shared licensing state.

Runtime results and the full published candidate SHA belong in the PR Current state comment and task evidence; compilation and runtime verification are separate checks.
