# Public source release readiness

Review baseline: `e4b38dc9a65ba84c66d4ecd73c4f02c7057b6837` (December 7, 2026).
Existing release work remains in [PR #3](https://github.com/deveshkakkar/standby-desk-dashboard/pull/3).
This document tracks additive remediation, not acceptance of the existing candidate.

## Contract and authority

Deliver a secure, reproducible iOS 17 source preview without adding product scope.
Preserve the original checkout's uncommitted signing/project changes. Work on a
branch based on PR #3 in an isolated worktree. Do not merge main, rewrite history,
change visibility, publish an App Store build, spend material funds, or delete user
records. License selection remains gated on ownership confirmation and approval.

## Reconciliation and sequence

| Finding | Fresh baseline evidence | Remediation and required proof |
| --- | --- | --- |
| SEC-01 | Only a limited prior scan exists | Scan all fetched refs, commit metadata, hosted discussions/logs/artifacts; inventory binary assets; produce redacted receipt and disclose inaccessible evidence |
| SEC-02 | REXML 3.2.5 / xcodeproj 1.22.0 remain pinned | Upgrade Ruby tooling, run advisory audit, regenerate twice and compare |
| SEC-03/04 | Personal absolute paths and sparse ignore rules remain | Repository-relative documentation and specific sensitive-file exclusions |
| SEC-05 | No license or provenance receipt | Inventory assets/history; owner must confirm rights and approve MIT before publication |
| SEC-06 | Privacy worksheet is accurate about precise location; locked-display data needs review | Public privacy policy; inspect all intents, Live Activity content, retention and deletion |
| ENG-01 | Non-timer stores independently read/modify/write defaults | Locked atomic transactions, preserving corrupt/future data, migration and process-boundary tests |
| ENG-02 | SwiftData uses implicit model-container configuration | Establish actual automatic App Group behavior; preserve installed data; document boundary before any relocation |
| ENG-03 | Latest head contains repairs without successful full UI evidence | Obtain hosted failure reason, run complete current matrix and inspect actual screenshots; no assertion suppression |
| ENG-04 | Large views remain | Defer broad restructuring until correctness gates; extract only cohesive code needed by fixes |
| DX-01 | Owner App Group hardcoded | Consistent build settings/runtime configuration, contributor signing instructions, generator checks |
| DX-02 | Domain verifier calls internal Testing entry point | Replace with supported SwiftPM domain harness where feasible; keep iOS plans mandatory |
| CI | PR workflow checks head only; newest jobs have no steps | Verify merge result separately, push-main validation, security/dependency/generated checks; preserve exact candidate provenance |
| Docs/presentation | No public privacy/security/contribution policies or product imagery | Rewrite landing page, document actual architecture and limitations; use only inspected synthetic real-build imagery |
| Hardware | Current signed-device acceptance incomplete | Keep source-preview limitations distinct from stable/App Store gates |

## Execution lanes

1. Persistence hardening: shared stores and regression tests, owned independently.
2. Security/build portability: dependency lock, configuration, generator and project,
   owned independently. Coordinate shared source additions before regeneration.
3. Primary owner: history and hosted-evidence audit, CI, public documentation,
   SwiftData/privacy reconciliation, integration and independent review.

No lane is PASS from source changes alone. Record commands, exact revisions,
executed versus compile-only tests, independent findings and environment gaps.
Stop only when gates are met or remaining work requires unavailable hardware,
external service access, or explicit owner authority. Publication remains NO-GO
until all mandatory source-preview gates have evidence.

## Environment

Local machine has Apple Swift 6.3.3 command-line tools but no Xcode application.
`xcodebuild -version` fails because the selected directory is CommandLineTools.
Local simulator builds, XCTest UI execution and fresh screenshot generation cannot
be claimed here. Hosted execution is a separate evidence source.

## Verification receipts

### Workstream A — Existing release readiness

Status: BLOCKED
Repository: deveshkakkar/standby-desk-dashboard
Branch: release/first-release-readiness
Commit SHA: e4b38dc9a65ba84c66d4ecd73c4f02c7057b6837
Pull request: https://github.com/deveshkakkar/standby-desk-dashboard/pull/3

Findings addressed: reconciled latest branch and preserved its repairs; no duplicate
integration PR or accessibility assertion suppression.
Implementation decisions: additive stacked remediation, original dirty checkout kept.
Files changed: existing PR left intact; follow-up code is in PR #4.
Verification commands: git fetch --all --tags --prune; GitHub run/job/check annotations.
Tests executed: none at this baseline in the current environment.
Tests passed: none claimed at this SHA.
Tests failed: hosted jobs never started, not test failures.
CI evidence URLs: [latest release matrix](https://github.com/deveshkakkar/standby-desk-dashboard/actions/runs/47730060187),
[latest screenshot run](https://github.com/deveshkakkar/standby-desk-dashboard/actions/runs/47730062790).
Security verification: no signing credentials supplied to workflows.
Independent review findings: prior images are honest previews, not current acceptance.
Remaining risks: full UI/accessibility repairs at this head remain unverified.
Known limitations: no Xcode or signed iPhone; GitHub annotation explicitly cites
failed payments/spending limit. No billing change was attempted.
Next recommended action: restore an authorized execution environment and run the
complete matrix on the integrated final candidate; inspect xcresults and screenshots.

### Workstream B — Security and portability

Status: PARTIAL
Repository: deveshkakkar/standby-desk-dashboard
Branch: release/public-source-engineering
Commit SHA: 62b7237982d39bab069d0ebd89e6c7178625f911
Pull request: https://github.com/deveshkakkar/standby-desk-dashboard/pull/4

Findings addressed: vulnerable Ruby locks, machine-specific docs paths, sensitive
ignore rules, configurable runtime/entitlement App Group, signing/bundle overrides,
MIT approval and provenance, source/history/hosted scans and dependency automation.
Implementation decisions: preserve production identifiers; personal config is ignored;
simulator ad-hoc signing retains entitlements; source rights confirmed by owner.
Files changed: Gemfile/lock, Config, entitlements/Info.plists, generator/project,
AppGroupIdentifiers, .gitignore, policies and security inventory.
Verification commands: bundle exec bundler-audit check --update; repeated project
generation and hashes; plist/YAML/Ruby parsing; Gitleaks source/history/artifact scans.
Tests executed: generator repeat/preservation checks and advisory scanner.
Tests passed: no dependency advisories; deterministic generation.
Tests failed: no Xcode build executed; no claim that parser checks establish builds.
CI evidence URLs: new source-quality workflow requires hosted execution.
Security verification: [redacted receipt](SECURITY_VERIFICATION.md),
[archive inventory](security-verification.json).
Independent review findings: generator and path issues corrected; source review found
no confirmed high-severity leak. Historical binary semantic clearance remains open.
Remaining risks: clean contributor simulator launch and final CI unverified.
Known limitations: local Ruby 3.2.2 differs from pinned CI 3.3.6; private rulesets
API returns 403. Existing owner author-contact metadata remains in history.
Next recommended action: finish historical visual clearance and execute clean-checkout
CI; verify available repository security settings before source publication.

### Workstream C — Architecture hardening

Status: PARTIAL
Repository: deveshkakkar/standby-desk-dashboard
Branch: release/public-source-engineering
Commit SHA: 62b7237982d39bab069d0ebd89e6c7178625f911
Pull request: https://github.com/deveshkakkar/standby-desk-dashboard/pull/4

Findings addressed: non-timer read/modify/write races; direct widget/integrated-water
mutations; corrupt/future preservation; isolated test storage; rollover under lock;
SwiftData location/documentation mismatch; internal Testing runner.
Implementation decisions: flock plus atomic JSON; legacy defaults only before the
canonical file exists; no automatic destruction/recovery reset. SwiftData location
preserved, with app-only process ownership documented in ADR 001. No broad rewrite.
Files changed: shared state stores/helper, water/medication/expense intents, integrated
water logger, SwiftPM manifest, persistence tests and process runner, routing extraction.
Verification commands: python3 scripts/verify-shared-state-processes.py; swift build
--build-tests with the local Testing framework search path; git diff --check.
Tests executed: independent worker executable and assertion checks.
Tests passed: 160 shared increments plus 160 independent record increments; corrupt
and future payload bytes preserved; stale-default migration not replayed; throwing
transaction rolled back; unavailable mutation rejected; day/month rollover verified.
Tests failed: Swift Testing runtime loader failed before tests executed due missing
lib_TestingInterop.dylib. The suite compiled; **zero Swift Testing tests are claimed
executed locally**. No iOS tests executed locally.
CI evidence URLs: final-candidate hosted checks still required.
Security verification: sensitive mutation intents declare authentication; selected
Live Activity views request privacy redaction. Locked-device enforcement unverified.
Independent review findings: injected-store and rollover defects caught and repaired;
no further confirmed lost-update defect in reviewed source.
Remaining risks: real app/widget process entitlements, SIGKILL/power-loss behavior,
SwiftData clean-install/relaunch/migration and permission-revocation runtime evidence.
Known limitations: POSIX/atomic tests run on macOS, not actual iOS app/extension processes.
Next recommended action: execute complete Xcode plans and installed-store/device fixtures.

### Workstream D — Public launch preparation

Status: PARTIAL
Repository: deveshkakkar/standby-desk-dashboard
Branch: release/public-source-readiness
Commit SHA: use the head of the documentation PR; no final acceptance is implied.
Pull request: https://github.com/deveshkakkar/standby-desk-dashboard/pull/5

Findings addressed: public landing page, architecture/ADR, development/testing guides,
contribution/security/privacy policies, MIT license, changelog, PR template,
real prior-build screenshot previews with provenance, topics and layered CI.
Implementation decisions: honest source-preview status; no fabricated hardware or
current-build imagery; no score presented as measured readiness.
Files changed: README and public policies, docs, screenshot assets, workflow checks.
Verification commands: link/path validation, YAML/shell/Python/plist checks,
archive/source scans and independent screenshot inspection.
Tests executed: documentation/static validation; no fabricated application tests.
Tests passed: existing inspected images show synthetic content; relative links resolve.
Tests failed: fresh captures unavailable; a live demo/GIF was not generated.
CI evidence URLs: prior [capture run](https://github.com/deveshkakkar/standby-desk-dashboard/actions/runs/47728227347).
Security verification: all included images inspected; source-preview claims bounded.
Independent review findings: portrait clock cannot prove landscape; catalog top-scroll
capture cannot prove footer reachability; no VoiceOver/contrast pass inferable.
Remaining risks: current Flip Clock, Focus Screen, integrations, configuration,
landscape and demo-video captures remain required.
Known limitations: source-preview documentation is preparatory; no GitHub release,
visibility change, main merge or App Store publication performed.
Next recommended action: verify final integrated revision, replace prior previews
with current real-build captures, then request explicit visibility approval.

## Publication recommendation

**NO-GO for public source publication; NO-GO for stable/App Store release.**

Completed source changes do not satisfy the evidence gates. Blocking gaps are full
final-revision CI/Xcode execution (including minimum iOS), unresolved current UI/
accessibility acceptance, installed-store persistence/migration and clean contributor
launch evidence, exhaustive historical binary/visual privacy clearance, and current
product capture coverage. Signed-device acceptance remains an additional stable-
release gate; unavailable hardware may be transparently disclosed for a source
preview once its other gates pass. Do not change visibility or merge main from
this recommendation. Licensing is approved; that gate is resolved.


## Final candidate evidence update

The application/source candidate is unchanged from engineering revision
`62b7237982d39bab069d0ebd89e6c7178625f911`; the launch layer at
`74f10c120c7e62a11213c88b852e30e7e372b0b7` adds policies, imagery and workflows.
A detached clean checkout of that combined revision passed bundle dependency
availability, project regeneration with zero tracked drift, the independent process/
assertion suite, and whitespace checks. This proves those local checks, not an iOS
build or contributor simulator launch.

Fresh combined-candidate CI attempted:
- [Source quality 48007094738](https://github.com/deveshkakkar/standby-desk-dashboard/actions/runs/48007094738)
- [Release readiness 48007094656](https://github.com/deveshkakkar/standby-desk-dashboard/actions/runs/48007094656)

All six jobs were refused before recorded steps. Check annotations explicitly state
failed account payments/spending limit. No tests, secret scanner, Ruby job or builds
executed in those jobs. Do not classify their failure as a code-test assertion failure
or classify local checks as replacement CI. Restoring billing requires owner action;
no financial setting was changed.

Dependabot alerts are enabled. GitHub now reports six REXML advisories on unchanged
main (one high, five moderate), all below versions fixed by the candidate's 3.4.6.
The candidate advisory audit is clean; default-branch alerts remain until an approved
merge. Neither this receipt nor draft PRs authorize that merge.

Independent product review inspected the three included images and reviewed all
308 OCR outputs: synthetic UI content, no identified personal records. Exhaustive
pixel/binary semantic review is still not claimed. Original checkout remains on
feature/clock-widget-slice at 08306fc with its sole modified Xcode project untouched.
