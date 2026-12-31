# Mongil Launcher

Help Apple silicon users set up a dedicated Wine profile, check graphics and open
the official Netmarble client. Support scope is macOS 15+ with Rosetta.
See [requirements](README.md#requirements) when changing compatibility.

## Decisions and current scope

- Setup and recovery share one managed profile. Preserve it across app updates.
  Keep Wine, Microsoft packages, Netmarble and game files outside the DMG.
  Before changing setup or retries, check [setup](README.md#install-and-play)
  and the affected [recovery cases](README.md#troubleshooting).
- Graphics uses DXMT and Direct3D 11. Setup and Tools rely on the same packaged
  probe. Before changing it, read [probe verification](docs/TESTING.md#existing-checks).
- Netmarble owns sign-in, downloads and patches. Mac updates open private releases
  in the browser. `scripts/setup-sparkle.sh` provides key setup only. No automatic
  feed is established.
- Tools offers retries, graphics checks, local reports and uninstall. Keep data
  removal separate from optional app removal. See [storage](README.md#storage-and-uninstall)
  before changing either.

## Milestones

- [0.2.0](docs/v0.2.0.md) includes isolated setup, graphics checks and Tools.
- [0.2.1](docs/v0.2.1.md) brings download, verification and installation into
  one guided setup screen.

## Keeping this index current

After product work record requirements, business rules, workflow, permissions,
scope, priorities, sequencing, deferrals and durable design decisions in the
owning plan or concise feature entry. Update state (pending, implemented,
verified or deferred). Check off only after implementation and verification.
Reopen if manual testing contradicts it.

Keep purpose, shared rules, priorities, roadmap, feature status and major
milestones here. Record technical scope and value accurately, without invented
metrics. Update only changed index facts. Keep enough to resume, excluding
per-change history, handoffs, logs, debugging and scratch notes. Move substantial
feature detail and state into an existing or justified feature plan, link its
exact path here with dependencies and update detail only there.
