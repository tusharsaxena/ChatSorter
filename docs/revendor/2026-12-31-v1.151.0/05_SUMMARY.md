# Summary: LibKa0s v1.149.0 -> v1.151.0

- **Base:** v1.149.0. `Options.lua` 43 to 44, `OptionsWidgets.lua` 49 to 50, and two new files, `OptionsSaveBox.lua` 1 and
  `WidgetsSaveBox.lua` 1. The test kit went from revision 83 to 84. v1.150.0 brought nothing this addon loads.
- **Adopted:** the save box, a text box that stores on Enter or its button alone and shows whether its text is stored.

| Box | Through | Commit |
|---|---|---|
| A tag's name, on the Tags tab | `W.SaveBox` (`UI.SaveBox`, `modules/TagPane.lua`) | `16e8f82` |
| *Add a channel by name*, on the Chat page | `O.SaveBox` as an add box (`settings/Pages.lua`) | `10c187a` |
| A tag that an import removes loses its unsaved name | the box's drafts (`modules/TagPane.lua`) | `3faee2e` |

- **Not adopted:** the name on the Muted tab. It is a form with a choice of its own (*This session* or *Always*) and one button
  for both, so the box alone stores nothing. The audit of 2026-12-31 looked at it and did not file it.
- **Not reached:** `RecipeTaught` (v1.150.0), a ForeverDB call. This addon reads no ForeverDB data.
- **Owed and done:** the profile handler, the library-absent stand-in and the smoke rows (`01_DELTA.md`).
- **Owed in game:** PANEL-10, TAGS-7 and TAGS-8, the owner's to run.
- **No candidate was asked about,** so there is no `02_CANDIDATES.md`, `03_DECISIONS.md` or `04_EXECUTION_PLAN.md`. The save box was
  approved for the whole collection before this re-vendor.
- **Perf:** the tag's name as a save box costs the Tags tab's first opening more than its ceiling (audit CS-B02, open when this was
  written).
- **Gate:** the test inventory has 667 cases at `394f55c` and 672 at `3faee2e`. The gate's own output was not kept.
