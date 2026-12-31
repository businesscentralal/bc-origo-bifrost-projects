# Bifrost Projects - Tests: local analyzer check

Both packages must compile with CodeCop, AppSourceCop and UICop with 0 errors and 0 warnings.
The test package uses `test/ruleset.json`, which switches off exactly two rules that cannot apply to it:
AS0084 (the test object ID range 97100..97199 and 95000..95099) and AS0092 (no telemetry). The product package uses no ruleset.

Replace `<checkout>` with the full path of your clone and `<compiler>` with the full path of the AL
extension's `bin` folder. Use full paths for every option.

## Symbols

Put the Microsoft symbols, Bifrost Foundation and (for the test compile) the Microsoft test libraries named
in the `app.json` files (with their own dependencies: Permissions Mock, Application Test Library and System
Application Test Library) into `<checkout>/app/.alpackages` and `<checkout>/test/.alpackages`.

`<checkout>/test/.alpackages` must hold only one Bifrost Projects package: the one just built from the same
checkout. Remove any copy downloaded from a tenant. `.alpackages/` and `*.g.xlf` are ignored by git; commit neither.

## Product package

```
dotnet <compiler>/alc.dll /project:<checkout>/app /packagecachepath:<checkout>/app/.alpackages /analyzer:<compiler>/Microsoft.Dynamics.Nav.CodeCop.dll,<compiler>/Microsoft.Dynamics.Nav.AppSourceCop.dll,<compiler>/Microsoft.Dynamics.Nav.UICop.dll /out:<checkout>/test/.alpackages/BifrostProjects.app
```

## Test package

```
dotnet <compiler>/alc.dll /project:<checkout>/test /packagecachepath:<checkout>/test/.alpackages /analyzer:<compiler>/Microsoft.Dynamics.Nav.CodeCop.dll,<compiler>/Microsoft.Dynamics.Nav.AppSourceCop.dll,<compiler>/Microsoft.Dynamics.Nav.UICop.dll /ruleset:<checkout>/test/ruleset.json /out:<checkout>/test/.alpackages/BifrostProjectsTests.app
```

The compiler reads `test/AppSourceCop.json` from the project folder by itself. The ruleset applies only when
`/ruleset` is passed. CI runs CodeCop and UICop on the test app, but not AppSourceCop.
