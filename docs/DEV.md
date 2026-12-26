# Development guide

## Prerequisites

Install the .NET 8 SDK selected by `global.json` and PowerShell 7.

## Local validation

From the repository root:

```powershell
pwsh ./scripts/Validate.ps1
```

The gate restores from `NuGet.config`, builds all solution projects in Release, runs unit and real-pipeline integration tests, creates the exact `.nupkg` and `.snupkg` artifacts under ignored `artifacts/packages`, binds both archives to the checked-out candidate SHA, inspects both archives, runs a clean package-reference consumer covering simple and preflight allowed/denied contracts, and audits dependencies. The package inspection reports a missing required `icon.png` while continuing the non-icon evidence; the release workflow adds `-RequireIcon` so publication remains fail-closed until that prerequisite is satisfied.

For an inner loop, run `dotnet test tests/KeelMatrix.CorsSpec.Tests -c Release` or `pwsh ./scripts/Validate.ps1 -Mode Focused -SkipPackage`.

## Validation telemetry

Run `dotnet test`, a filtered test, or an IDE test without setting environment variables. Both test assemblies and the package consumer initialize `KEELMATRIX_NO_TELEMETRY=1` before the first verifier call. They check the effective setting with the shared client and disable its delivery worker for the process. Keep these checks in the test hosts. The library keeps its normal [activation and opt-out behavior](../PRIVACY.md).

`Validate.ps1` and `Invoke-PackageSmoke.ps1` check the caller's settings before supplying the local default. Both scripts restore the caller's environment on exit. To run the consumer alone after packing, use `pwsh ./scripts/Invoke-PackageSmoke.ps1`.

Remove obsolete or misspelled settings such as `KEELMATRIX_TELEMETRY=off` or `KEELMATRIX_NO_TELMETRY=0`, even when the correct setting is present. The guard checks both names for a missing, extra or replaced character or a swap of adjacent characters. Workflow steps and nested runs require the exact opt-out after overrides. An invalid setting stops validation or publication.

## Package discovery metadata

The root `keelmatrix.website.json` classifies `KeelMatrix.CorsSpec` as `public-product` and `primary` under schema version 1. Existing published versions use this repository manifest as the migration fallback; no replacement publication is needed. Future normal releases carry the matching lowercase `keelmatrix-public-product` and `keelmatrix-primary` tags alongside the existing search tags. Both package URLs remain `https://github.com/KeelMatrix/CorsSpec`.

Run `pwsh ./scripts/Validate-WebsiteMetadata.ps1` for evaluated Release MSBuild metadata, or add `-PackageDirectory ./artifacts/packages` to compare both built archives. The source scan includes C#, Visual Basic and F# projects throughout the repository, including hidden files and projects outside the solution; generated `bin`, `obj`, `artifacts` and `.git` directories are excluded. Effective Release properties determine packability, including inherited props, targets overrides and Boolean casing. Only the shipping `KeelMatrix.CorsSpec` project may be packable; test, sample and helper projects must remain non-packable even if they declare valid classification metadata.

`Test-WebsiteMetadata.ps1` exercises malformed manifests, exact package IDs, classification counts/casing, canonical URLs, inherited properties, archive drift and validation-stage failure propagation. It also runs `Test-WebsiteProjectSelection.ps1`, which checks the C#/VB/F# selection and single-package boundaries with real SDK evaluation; run that script alone for a selection-only regression check. The normal `Validate.ps1` entry point runs these checks before the build and after packing; CI and the release workflow use that entry point and fail on metadata errors. `-SkipPackage` omits only archive checks.

The focused suites cover response grammar, effective header representation, handler preparation, supported encodings, 128/1024-byte boundaries, cookies/authorization and aggregate activation. Raw HTTP loopback tests assert bytes without an assertion parser. Real TestHost tests exercise application policies and assert host value arrays; raw/canonical formatter-sensitive fields must be preserved or explicitly unsupported before I/O. First-response tests cover self-redirects, returning chains, same/cross origins, preserving/changing statuses, both constructors and request phases, cancellation and disposal.

`FirstResponseProbes` is shared by the integration suite and the isolated built-package consumer. It checks in-place CORS header additions/removals/replacements, status and request-metadata rewriting, unchanged controls, both expectations and preflight paths, direct TestHost and real loopback transport, plus post-response cancellation/failure cleanup. Unit tests also ensure outer handlers cannot repair missing or incorrect original provenance.

`ClientBoundaryProbes` runs the shared-client workflow over direct TestServer and WebApplicationFactory handlers, both BCL network handlers, and clean/configured delegating pipelines. It checks ordinary test traffic, both constructors, GET/DELETE and allowed/denied expectations, clean preflights, retained actual-request defaults/credentials, caller/factory ownership, and actionable rejection before verification host I/O for already-created ordinary clients and opaque terminals. Factory controls show that redirect/cookie behavior and client settings do not transfer to the direct handler. ASP.NET testing packages are dependencies of tests and the consumer only; no host-observer adapter ships.

Normal validation runs `Test-IgnoreCoverage.ps1` with nested generated-file probes, rule-removal controls and product-file preservation. `Test-ReleaseStructure.ps1` exercises the reusable validator and normal/release failure propagation. Release notes use a bounded flat Markdown format: unindented ATX headings, optional closing hashes, and unindented hyphen bullets. Version headings/dates must be unique and valid; the first release has exactly one `Added` category with an entry. Comments, HTML, indentation, code fences, containers, setext headings and thematic breaks are rejected. Ordinary version/date edits remain mutable. This does not authorize release or require release-state finalization during development.

The gate also checks history, tracked text, package/symbol provenance and literal checkout paths containing spaces, brackets, ampersands and Unicode. The [contract guide](cors-contracts.md) maintains public behavior. No CLI/help ships.

## Platform evidence

The verified Windows Server 2025, Linux, and macOS support boundary and its required evidence are recorded in [docs/platform-support.md](platform-support.md). The Windows workflow is pinned to `windows-2025`; this is CI-environment evidence, not a claim for a specific Windows 10/11 consumer host. Each claimed operating system requires its own package-consumer and ASP.NET Core integration run.
