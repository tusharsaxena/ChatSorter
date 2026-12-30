Delta: LibKa0s v1.149.0 -> v1.151.0

Written after the fact, on 2026-12-31, for the re-vendor commit `394f55c`, which had no bundle (audit CS-B04). It is read from
that commit, from the library's two tags (`0332dad9` and `ac03634a`) and from its `CHANGELOG.md`.

## Base

`CLAUDE.md`'s provenance line named v1.149.0 at `394f55c^`, and at every commit before it that touched a payload: the first
copy (`4ffac34`) and three that only added or removed icons (`ce99392`, `8d603ae`, `74af2d9`). This is the first re-vendor and
the store's first bundle. v1.150.0 was never vendored here, so this delta covers what it brought too.

## Payload

`diff -rq` of the v1.151.0 tag against `libs/LibKa0s/` and `tests/_kit/`: only the undeclared icons, the voice packs and the ten
Forever files are missing here. Nothing has forked. The test kit is identical.

## Per-file minors

| File | Old | New | From | Here |
|---|---|---|---|---|
| `Options.lua` | 43 | 44 | v1.151.0 | yes |
| `OptionsWidgets.lua` | 49 | 50 | v1.151.0 | yes |
| `OptionsSaveBox.lua` | new | 1 | v1.151.0 | yes |
| `WidgetsSaveBox.lua` | new | 1 | v1.151.0 | yes |
| `ForeverDBCreatures.lua` | 5 | 6 | v1.150.0 | pruned (`LibKa0s forever: no.`) |

`LibKa0s.xml` loads the two new files. The test kit went from revision 83 to 84: `degradation.lua` knows `RecipeTaught`, a
ForeverDB member this addon does not read.

## Contract changes

- Every `dialogControl = "EditBox"` row is now a save box. This addon has no such row
  (`grep -rn 'dialogControl *= *"EditBox"' settings core modules`).
- `O.RestoreDefaults` and `O.RestoreAllDefaults` forget the unsaved text of the rows they reset.

## What the library says a consumer owes

| Owed | Here |
|---|---|
| `O.DropSaveDrafts()` on a profile switched, copied and reset | `core/ChatSorter.lua`, `reloadProfile`, where all three events end. In `10c187a`, with the first box that keeps text |
| A stand-in held to the surface adds the new members | `settings/OptionsSetup.lua`: `SaveBox`, `SaveBoxState`, `DropSaveDrafts`, in `394f55c` |
| A harness that loads files by name adds the two | Not applicable: `tests/run.lua` reads them out of `LibKa0s.xml` |
| Re-pin `Options` 43 and `OptionsWidgets` 49 | Not applicable: no suite pins them |
| A smoke row for its text rows | PANEL-10, TAGS-7 and TAGS-8 in `docs/smoke-tests.md` |

## Declarations

The icons line and `LibKa0s forever: no.` are kept. The save box draws `confirm`, which the line already names.
