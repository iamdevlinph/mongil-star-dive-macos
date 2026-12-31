# Launcher appearance and interaction

Before editing, compare the closest shipped window, form, dialog or control in
`Sources/Launcher.swift`. Identify and reuse applicable primitives, color tokens,
spacing, typography, resizing behavior, interactions, states and accessibility
patterns. Follow written standards. Where absent, derive concise guidance from
reliable repeated precedent. Record universal conventions in `AGENTS.md` and
feature decisions or approved exceptions in `PLANS.md` or its owning plan.
Keep changes aligned throughout development.

Before diverging, revising a guideline, settling conflicting precedents or working
without a trustworthy analogue, pause. Show the evidence and affected pattern and
ask whether to keep, update or override the standard.

For new or materially changed features, separate independently changeable forms,
dialogs and sections into descriptive feature-local files. Group multiple
substantial views under `<feature>/components` where the build includes them.
`scripts/build.sh` currently compiles only `Sources/*.swift`. Keep new views in
that flat target unless a layout change is approved. Extract independently
testable or obscuring state logic, schemas, data access, transformations and
domain behavior from views.

Prefer native semantic controls. Provide accessible names, labels, instructions,
errors, state and meaningful text alternatives. Support keyboard operation,
logical order, visible focus and deliberate focus movement. Keep type readable
and contrast sufficient. Never convey meaning by color alone.

Compare rendered changes with the analogue across relevant sizes and states
using available screenshot tools. When practical run available accessibility
checks and exercise keyboard and focus paths manually. Report unavailable
comparisons, skipped checks and limitations.
