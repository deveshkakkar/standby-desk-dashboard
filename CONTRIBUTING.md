# Contributing

Start with the [simulator quick start](README.md#installation),
[development setup](docs/development.md) and [test guide](docs/testing.md).
Use a branch and keep a pull request focused on a reproducible problem.

Include the trigger, intended behavior, affected iOS versions and actual test
commands/results. Label compile-only checks and unavailable hardware honestly.
For UI changes include real screenshots with synthetic data, Dynamic Type and
compact/landscape checks. For persistence changes test migration, corrupt/future
schemas and concurrent app/widget operations. Never include personal records.

Preserve iOS 17, Swift 6 and native accessibility. Prefer existing patterns and
standard APIs; discuss new application dependencies and product features first.
Regenerate the Xcode project after adding sources and verify deterministic output.
Do not commit local signing configuration or generated build results.

[Report security concerns privately](SECURITY.md). Ordinary bugs can use GitHub
issues with revision, device/runtime, steps, expected/actual result and redacted
logs. By contributing, you agree that your contribution is offered under this
repository's MIT license and that you have the rights to submit it.
