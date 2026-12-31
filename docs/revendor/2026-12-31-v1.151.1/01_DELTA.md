# Delta: LibKa0s v1.151.0 -> v1.151.1

Base: `CLAUDE.md`'s provenance line and the last commit on the payload, `394f55c`, both name v1.151.0 (`ac03634a`).
Taken from the tag v1.151.1 at `9c695040`, which was on the owner's computer only on that day.

## Payload

`diff -rq --strip-trailing-cr` of the tag against `libs/LibKa0s/` and `tests/_kit/` before the copy: four files differ, and the test kit is
identical (revision 84). After it, only the undeclared icons, the voice packs and the Forever files are missing here. Nothing has forked.

| File | Old minor | New |
|---|---|---|
| `Options.lua` | 44 | 45 |
| `OptionsWidgets.lua` | 50 | 51 |
| `OptionsSaveBox.lua` | 1 | 2 |
| `WidgetsSaveBox.lua` | 1 | 2 |

No new file, public member or load-list change.

## Contract changes

| Change | Here |
|---|---|
| The green look after a save lasts its two seconds when the window is drawn again | Reaches the tag's name and *Add a channel by name* by itself |
| `applyDefault` answers exactly `false` for a row it left alone, whose unsaved text is then kept | `NS.ApplyDefault` answers so already, and no row here is an EditBox |
| `row.saveBox = false`, a plain box in a draft editor | No such row |
| A suite that pins the four minors pins them again | No suite does |
| A profile handler near CCN 15 may go over with `DropSaveDrafts` | It has been in `reloadProfile` since `10c187a`; highest CCN here is 15, no warning |
