# Fixture caller validation (#226)

The test extension has eleven ordinary fixture message handlers. Each checks
`Argument.AssertIsLicensed()` as its first executable statement. None uses the
mock/probe exemption, and no new message type is introduced. Pending Seed and
Pending Cleanup have no runnable codeunit entry point. Raw component-test variants remain available as internal procedures.

| Acceptance criterion | Implementation | Regression coverage |
| --- | --- | --- |
| AC1: caller guard, no deprecated calls | Eleven existing `ExecuteBifrostTask` implementations; removed unused Pending `OnRun` triggers; internal fixture helpers | First-statement review; repository-wide `AssertLicense` search; direct refusal scenarios |
| AC2: rejected direct call preserves state | Foundation supplies the localized licence error | `Scenario_AC02_226_*_Direct` in 97100, each at 1033 and 1039; committed synthetic pending/self-service rows, resource mappings and staging baseline; relevant table fields and staging bytes compared before/after |
| AC2: each exact type succeeds through Dispatcher | Existing Dispatcher ori entry point and message registrations | `Scenario_AC02_226_*_Dispatcher` in 97100, each at 1033 and 1039; success plus returned project/visit or expected time-sheet presence/absence; owned fixture teardown |
| AC2: restricted caller | Existing nonassignable `ProjCopyNoInsert ori` test permission set grants only seed codeunit execution in addition to its existing native rights | `Scenario_AC02_226_RestrictedFixtureCaller` in 97176, both languages; no project writes, Foundation licence refusal, unchanged project count and retained owned source |
| AC3: existing behavior retained | No fixture parameters, variants or existing assertions removed; no new objects | Existing component suites remain required |

State comparison proves no persisted change. The first-statement and public-path
review establishes that validation precedes attempted work. Fixture teardown
removes new rows and restores changed pre-existing values only in the tables
these fixtures can affect; consent, licensing and usage tables are excluded.

No docs impact outside this repository. No page or action changes; screenshots
are not applicable. Licence-path checks remain NOT_RUN per the standing ruling.
Runtime results and the full candidate SHA belong in the PR Current state and
its attached evidence, and must not be inferred from this coverage map.
