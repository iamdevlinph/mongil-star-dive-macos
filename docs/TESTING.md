# Behavioral verification

Choose by regression value. Cover changed contracts, reported defects and
plausible costly failures. Use one representative case per contract or defect.
Keep boundaries for explicit requirements, past failures or plausible security,
trust-boundary or data-loss risks. Skip speculative cases, redundant permutations,
unreachable states and implementation details.

Exercise the narrowest real boundary. Prefer a public interface, otherwise call
the production function or module directly and assert outputs, transitions,
side effects, persisted state or failures for given inputs. Use focused
integration across components. Never copy decision logic into tests or use
source reads, regexes, literal matches, snapshots, symbol counts, private helper
calls or statement order as proof of functionality. Assert minimal text only
when observable itself (CLI or prompt output, generated artifacts, protocols,
external configuration, migration SQL, templates or required instructions).

Preserve regression assertions unless behavior intentionally changes. Then
update only affected tests and cover the new contract. Never weaken or delete
tests to pass. Add only the smallest justified local seam if no executable
boundary exists. Otherwise retain coverage and explain disproportionate risk,
restructuring or ambiguity. Don't introduce a framework just for coverage.
If automation is impractical explain why and run the strongest targeted check.

## Existing checks

- Before rebuilding the probe, read `Probe/build-probe.sh`. It writes
  `Resources/GraphicsCheck.exe`. Packaging decodes `Probe/GraphicsCheck.b64`.
  Check the decoded bytes against the intended build and the digest pinned in
  `scripts/build.sh`, `scripts/test.sh` and `Resources/Launcher.pl`.
- For probe or settings work, use the corresponding block in `scripts/test.sh`.
  The C harness includes production probe code. `Tests/settings.pl` needs
  PROBE set to the decoded, verified executable.
- For shared behavior, `bash scripts/test.sh` checks probe integrity, simulated
  D3D, shell and Perl syntax and settings. Linux also runs `Tests/integration.py`
  with instrumented launcher copies and fake tools, and `Tests/publish.py`
  with simulated GitHub responses.
- For native build or DMG checks see the matching steps in
  `.github/workflows/ci.yml`. `Tests/mac.sh` requires hosted arm64 macOS and
  the built app. It checks busy files, Trash and window launch. Neither CI nor
  simulation proves live play.
