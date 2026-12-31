# Project-Specific Instructions

Mongil Launcher (unofficial, Apple silicon macOS 15+) uses SwiftUI/AppKit.
`Sources/Controller.swift` runs `Resources/Launcher.pl` and decodes its `--status`
JSON as Installation. Check both sides for protocol changes. Storage guards
live in `Resources/MongilStorage.pm`, Direct3D checks in `Probe/`.

## Before planning

Apply the full root-to-workdir chain. Classify work and checks first.
Read only matching skills and guides before work. Combine matches and
reassess on scope changes.

- Product: read `PLANS.md`, then only affected plans, decisions and dependencies.
  Implement only the request. Update conflicting plans to match. For setup,
  runtime or storage read the matching `README.md` section (Install and play,
  Runtime and downloads, Storage and uninstall).
- Appearance or interaction: `docs/UI.md`. Tests, probe changes or required coverage:
  `docs/TESTING.md`. Visual regression uses both. Styling alone skips test detail.
  Data or tests alone skip UI. Unrelated tooling skips both.
- Local builds: README.md § Build a local copy. Only for requested or required
  signing, notarization or release: `docs/RELEASE.md` route and boundaries.
- Instructions, plan architecture, skills or reusable preferences:
  `docs/GUIDANCE.md`. For init, template refresh, reconciliation required,
  sync or mark-applied requests use that guide and `codex-kit-reconcile-agents`.
  `TEMPLATE_AGENTS.md` is staged only.

## Safeguards

- Use approved search and editing tools. Preserve user edits and unrelated dirty
  state unless explicitly asked to revert. Destructive Git operations require
  explicit approval. Stage, commit, tag or push only on explicit request.
- Keep the repo private and releases immutable. Never expose credentials,
  private keys or account material. Never print private keys or pass them as arguments.
  No embedded tokens, shared accounts, report uploads or collection of credentials
  or game output. Sign, submit to Apple, rotate secrets or publish only as authorized.
  GitHub releases require the private project on main and verified draft assets.
- Keep protections on. Stop on security or publisher warnings. Preserve
  download, hash and installer checks. Never modify game executables or bypass
  authentication or security. Keep third-party downloads separate.
- Protect saves and unrelated profiles. Require confirmation before uninstall
  (Cancel by default). Check ownership, marker, entries, session lock and open
  files before moving the managed root intact to Trash. Never follow Wine links
  for deletion. Use disposable test data.
- Leave dependencies, global tools and environment alone by default. Pin new or
  updated dependencies exactly. No local or remote database
  inspection, generation, migration or SQL unless required by the task.

## Changes

Inspect manifests, configuration, scripts and nearby code before edits.
Match local style, naming, architecture and stronger instructions. Keep changes
local and minimal. Major refactors, new frameworks, architecture or paradigm
changes and reorganizing features, shared modules, routes, server boundaries,
schemas or state require explicit request and approval. If blocked, stop,
explain, propose the smallest safe change and await approval. Never bypass blockers.

- Reuse configuration, behavior, constants, types, schemas, enums and components
  at the narrowest shared owner. Separate only for distinct scope, lifecycle or
  behavior. Name numeric domain constants (limits, durations, units, protocol
  values). Obvious indexes and empty values may stay inline. Put repeated closed-set
  control values in immutable feature constants and derive types where possible.
  Leave incidental display, browser, protocol, route, environment and test strings inline.
- Name values and guarantees clearly at call sites. Use consistent casing per
  representation except where required externally. Preserve external names and
  map once at the boundary. Simplify or extract complex logic before commenting.
  Explain only non-obvious intent, constraints, invariants, tradeoffs or workarounds.
- Validate form and server inputs explicitly. Refresh affected caches after
  successful mutations. Change schemas before generating migrations or derived
  types. Never hand-edit generated migration snapshots unless requested.
- For new or materially changed features, stabilize, map responsibilities to
  files, separate independent concerns and validate the split. Limit controllers,
  commands and entrypoints to composition and orchestration. Use descriptive
  feature-local files. Avoid catchalls. Promote only cross-feature code or
  explicitly global primitives to established shared locations.
  Inline only tiny inseparable helpers or markup. Don't expand unrelated fixes.

## Completion

Run the smallest existing check for changed behavior and concrete risks.
Run focused tests for tested behavior changes. Broaden only for shared impact,
failure or explicit release requirements. Report gaps.

Review every completed feature for structure, correctness, maintainability and
project conventions. Require independent review for high-risk changes under the
active delegation policy. Checks and efficiency reviews cannot substitute.

After substantial work quietly review excess research, repeated checks,
delegation, context and fragmented commits. Reuse unchanged evidence unless risk,
changes or validation warrant repeating. Lower model cost or effort only within
policy and user settings without reducing quality, reviews, safety or verification.
Apply proven lessons, consolidate durable improvements in scope at their owner,
otherwise propose them. No routine edits or task logs. Surface only actionable
findings or requested details. Report time, tokens or cost only from reliable
task-level data. Label estimates with basis. Never guess or rerun to measure.

Briefly report changed files and behavior, explicitly approved commands and
results or suggested checks, plan updates, completions and deferrals. State if
template-level and give the target section and exact edit if so.
