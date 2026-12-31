Delta: LibKa0s v1.151.1 -> v1.152.0

Base: `CLAUDE.md`'s provenance line and the last commit on the payload, `a1cc38a`, both name v1.151.1. Taken from the tag v1.152.0 at
`dab58d1d`, which is on GitHub. Neither v1.151.0 nor v1.151.1 was published.

## Payload

`diff -rq --strip-trailing-cr` of the tag against `libs/LibKa0s/` after the copy: no file differs. Only the undeclared icons, the voice
packs and the Forever files are missing here. The test kit did not move (revision 84).

| File | Old minor | New |
|---|---|---|
| `LibKa0s.xml` | | loads one file less |
| `Options.lua` | 45 | 46 |
| `OptionsWidgets.lua` | 51 | 52 |
| `OptionsSaveBox.lua` | 2 | gone |
| `WidgetsSaveBox.lua` | 2 | 3 |

## Contract changes

| Change | Here |
|---|---|
| `O.SaveBox`, `O.SaveBoxState`, `O.DropSaveDrafts`, `row.saveBox` and `row.draftKey` are gone: a settings page has no save box (the owner, 2026-12-31; options-ui-§36) | An adoption blocker. *Add a channel by name* was one (`settings/Pages.lua`) and is AceGUI's own box again, as before `10c187a`. The call in `reloadProfile` and the three stand-ins of `settings/OptionsSetup.lua` are out |
| `W.SaveBox` is a quarter of a pixel taller than whole pixels, so its bottom line stays at every UI scale | Reaches the tag's name on the Tags tab by itself |
| A suite that pins the minors pins them again | No suite does |
