# Execution plan

| Milestone | Tasks | Files | Done when |
|---|---|---|---|
| M1, before the release | C-01, C-02 (owner decides) | `defaults/Rules_Retail.lua`, `defaults/Rules_Shared.lua`, `tests/test_defaults.lua` | TALK runs on Retail with Goods counted, and the gate is green |
| M2, before the release | C-03, C-04, C-05 | `modules/Store.lua`, `modules/FloatTicker.lua`, their tests | Each has a test that is red without it |
| M3 | C-06 to C-12 | `settings/PageRows.lua`, `modules/Fresh.lua`, `modules/Store.lua`, `modules/Float.lua`, `core/UI.lua`, docs | Gate green, inventory and badge regenerated |

- **Must be serial:** C-03, C-05 and C-08 (all in `modules/Store.lua`); C-06 and C-10 (`settings/PageRows.lua`). The rest can run side by side.
- **Checkpoints:** the owner's answer on C-02 and C-03 before M1 and M2; the smoke tests before the release.
- **Commits:** one per change, for example `C-01: Keep plain talk out of the Retail rules`.
