# Redacted security verification receipt

Workstream: B — Security and portability
Status: PARTIAL
Repository: deveshkakkar/standby-desk-dashboard
Engineering branch: release/public-source-engineering
Engineering revision: 62b7237982d39bab069d0ebd89e6c7178625f911
Pull request: https://github.com/deveshkakkar/standby-desk-dashboard/pull/4
Review date: December 7, 2026 (Pacific)

## Scope and findings

Fetched all branches/tags and all three historical PR head refs. Gitleaks 8.30.1
scanned all reachable history, current files, 438 unique historical blobs (including
deleted files), and full commit messages/author and committer metadata. The sole
historical binary source blob is the application icon, visually inspected.

Two test-fixture storage keys matched the generic API-key rule. They are synthetic
identifiers, not credentials. `.gitleaks.toml` narrowly allows only that exact key;
the rule stays active everywhere else. No confirmed source credential was found.
History contains three distinct author email identities, including two ordinary
owner contact addresses. These remain personal metadata visible on publication;
no credential or signing material was found and no history rewrite was performed.

Collected all three PR descriptions, issue comments, review comments and reviews;
all **34 workflow-run log archives and 70 workflow artifacts**, without download
failures. Gitleaks scanned extracted content. Two additional matches were the same
random `exportedFileName` in duplicate screenshot manifests, not Square credentials.
The [machine-readable inventory](security-verification.json) records archive hashes
and IDs so another reviewer can retrieve the same inputs. No raw credential-like
values, private contact addresses or personal screenshot contents are reproduced.

OCR processed **308 unique PNG images**, zero OCR errors and zero secret-signature
matches. Manual review of the app icon and README images found no personal records.
An independent reviewer read all 308 OCR texts and found only synthetic test/UI
content, without personal records. OCR does not establish absence of every kind of personal/proprietary content;
exhaustive historical visual/binary semantic clearance remains explicitly open.
Raw xcresult binary records were included in the artifact inventory, not claimed as
fully understood by a textual signature scanner.

Owner confirmed redistribution rights and approved MIT in this session. See
[asset provenance](ASSET_PROVENANCE.md). This confirmation establishes the owner's
distribution assertion; Git alone cannot establish creation-tool provenance.

## Dependency verification

Updated xcodeproj to 1.28.1 and REXML to 3.4.6, with Bundler 2.5.23 and
bundler-audit 0.9.3. Executed advisory audit: **No vulnerabilities found** against
ruby-advisory-db `682e784be8a513f8c471c9aa86a2594de485ae3a` (1,431 advisories).
Local runtime was Ruby 3.2.2; pinned CI Ruby 3.3.6 still requires hosted execution.
These dependencies are generator tooling, not embedded application libraries.

## Reproduce source checks

Use a reputable installed Gitleaks binary (this audit verified the v8.30.1 release
archive checksum), and keep output outside the repository:

```sh
git fetch --all --tags --prune
git fetch origin '+refs/pull/*/head:refs/remotes/origin/pull/*'
gitleaks git --redact=100 --log-opts='--all --full-history' --report-format=json --report-path=/tmp/standby-history.json
gitleaks dir --redact=100 --report-format=json --report-path=/tmp/standby-current.json
git log --all --format='%B%n%ae%n%ce' | gitleaks stdin --redact=100
bundle exec bundler-audit check --update
```

For hosted evidence use authenticated `gh api` on this repository's
`actions/runs?per_page=100`, `actions/artifacts?per_page=100`,
`actions/runs/RUN_ID/logs` and `actions/artifacts/ARTIFACT_ID/zip` endpoints.
Check pagination, inventory totals and hashes; extract archives before scanning.
PR discussions use `pulls?state=all`, `issues/NUMBER/comments`,
`pulls/NUMBER/comments` and `pulls/NUMBER/reviews`. Do not publish raw matches.

## Independent review and remaining gates

Independent source review found no confirmed high-severity source leak/injection
issue. It identified generator drift and framework-path issues, subsequently fixed;
final clean-checkout revalidation is recorded in the main readiness receipt.
Read-only workflow permissions, pinned actions, no distribution secrets and no
pull_request_target execution keep forks outside privileged signing contexts.

GitHub ruleset access returned HTTP 403: upgrade the account or make the repository
public to enable this feature. Neither account spending nor visibility was changed.
Repository topics were added without modifying visibility. Rulesets, required
checks and private vulnerability reporting must be verified when the account
supports them. Current final-revision CI remains blocked; no blanket publication
security clearance is asserted.

Repository configuration follow-up: Dependabot vulnerability alerts enabled and
verified via HTTP 204. Private vulnerability reporting returned HTTP 404 on this
private repository; the security policy retains an owner-contact fallback.


Newly enabled default-branch alerts report six REXML advisories (one high, five
moderate) against main's older lock. All patched-version thresholds are below the
candidate's 3.4.6. The candidate scanner is clean; main is not remediated until the
owner approves a verified merge. Fresh combined-candidate workflow runs
48007094738 and 48007094656 were refused before all steps due billing/spending limits.
