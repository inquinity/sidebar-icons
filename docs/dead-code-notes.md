# Dead-code notes

Why findings are accepted in `docs/dead-code-baseline.txt` (written by `scripts/outskirts.sh --write-baseline`, never
edited by hand). Dated, newest first. A new finding fails `just dead-code`.

## 2026-11-30: first outskirts scan

The first scan reported 105 findings, all baselined as known so the gate can start strict. They have **not** been
reviewed one by one; this is the list to work down, removing an entry from the baseline (`--prune-baseline`) as each
is fixed:

- **Redundant public accessibility** in `SidebarIconCore`: most of the package's API is `public` for historical
  reasons and used only inside it or by the app through `@testable`-free imports; check each before narrowing it.
- **Assign-only and unused properties** (for example `mechanism`, `folderPath`, `note`, `change`): some are
  read by the ledger or by tests, so confirm before deleting.
- **The `SidebarIconProvider` protocol** reports unused members because the single implementation is
  `LaunchServicesOverrideProvider`; the protocol is the seam Constitution Principle II requires, so these stay.
