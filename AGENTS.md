# Contributor and coding-agent guide

- Preserve iOS 17 and Swift 6 language mode. Read README.md and docs/architecture.md.
- Keep changes focused; preserve unrelated work and signing credentials.
- Never reset unreadable or future-version user state during a mutation.
- Interactive shared records require a locked read-modify-write transaction and
  atomic file replacement; changing individual write calls is insufficient.
- Widgets never open SwiftData. Preserve installed store paths unless a tested
  migration is part of the change. See docs/adr/001-swiftdata-storage-boundary.md.
- Regenerate the checked-in project with the documented pinned Ruby bundle after
  source changes; run it twice and confirm the second run is identical.
- Run production-domain tests, both Xcode test plans, and Release analysis for
  affected application behavior. Compilation is not executed-test evidence.
- Use synthetic data for screenshots. Inspect generated images before publishing.
- Keep Apple-controlled StandBy/refresh limitations and verification gaps explicit.
- Do not merge main, rewrite history, change visibility, or publish a release
  without explicit owner authority.
- Commit messages explain intent; use Lore trailers for constraints, tests and
  known gaps when they add decision context.
