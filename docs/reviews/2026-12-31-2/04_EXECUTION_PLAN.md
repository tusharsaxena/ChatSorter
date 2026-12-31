# Execution plan

| Milestone | Tasks | Role | Done when |
|---|---|---|---|
| M1, before the release | C-001, C-010 | rules author | The new lines are in TALK, both clients keep them in chat, and every shipped list still gives its ad a tag |
| M2, before the release | C-002 to C-007 | fixer, one per file set | Each has a test that is red without it |
| M3 | C-008, C-009, C-011 to C-024 | fixer | The same; inventory, badge and docs moved with them |
| M4 | The audit's CS-B items, `tests/perf.lua` last | fixer | Gate and perf green on both clients |

**Must be serial:**

- `defaults/Rules_*.lua`: C-001, C-010
- `modules/RulesTab.lua`: C-002, C-013
- `settings/Slash.lua`: C-003, C-019. `modules/MutedTab.lua`: C-003, C-021. C-003 is CS-B01 too, so it is done once
- `modules/Share.lua`: C-006, C-007, C-008, C-009
- `modules/Rules.lua`: C-007, C-014
- `modules/RuleEditor.lua`: C-012, C-015, C-020
- `core/UIEdit.lua`: C-012, C-022
- `locales/enUS.lua` and `tests/perf.lua`: whoever touches them, one at a time

The rest can run side by side.

- **Checkpoints:** after M1, the owner reads the list of what now stays in chat; after M4, the smoke tests.
- **Commits:** one per change, for example `C-001: Keep talk with a trading phrase in chat`.
