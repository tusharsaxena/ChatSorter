# Current state: Ka0s Chat Sorter

First standards audit of this repository. Audited 2026-12-31 at commit `31c9dfa`, working tree clean at the start.

- **Standard:** Ka0s WoW Addon Standard v2.153.1 (2026-12-30).
- **Source of the rules:** the sibling checkout of `WowAddonStandards` at `2a41941`. It was clean, and its HEAD equaled
  `ls-remote origin refs/heads/master`. No network copy was fetched, so there was none to compare with it.
- **Kind:** addon (it has a TOC). **Clients:** Retail and WoW Forever. The addon has no roster row, which the owner
  asked for, so the value comes from the TOC's two Interface numbers.
- **Code changed by this audit:** none.

## By section

| Section | State |
|---|---|
| toc-file, layout, packaging | One TOC with both Interface numbers. 133 authored Lua files, none over the 1500-line cap (largest `modules/Learn.lua`, 1227). `.pkgmeta` lacks one required line (CS-A15) |
| library-stack | LibKa0s v1.149.0. The ship folder matches the tag apart from the ten Forever files that `LibKa0s forever: no.` declares out. The test kit is identical |
| architecture, savedvariables | AceDB, one migration runner at version 1, one write seam, six bus messages. The board's age limit defaults to 1 day (CS-A11) |
| slash-commands | 28 verbs over the library's dispatcher. The stand-down removes events, timers, bus registrations and chat filters; hooks ask one flag and return. The conformance suite has two gaps (CS-A09) |
| launcher | The library's launcher with two extra entries. The count dots are in the deviation register |
| options-ui | Five pages. Master controls are composed by the library, without General visibility (CS-A10) |
| standalone-windows | The main window and the floating buttons use the library's title bar, fader, grip, footer and tooltip placers. Two surfaces do not (CS-A02, CS-A03) |
| performance | Six buckets, 27 kit budget checks, none over. Findings: CS-A01, CS-A04 to CS-A08 |
| documentation | All Tier 1 files are present, every Tier 2 trigger is answered, and the map covers each file under `docs/`. Findings: CS-A12 to CS-A14, CS-A16 to CS-A18 |
| localization, line-endings, skinning | No finding |

## Setup files read for library wiring

`core/LifecycleSetup.lua`, `core/PerfSetup.lua`, `core/DebugLogSetup.lua`, `core/LauncherSetup.lua`,
`core/SkinSetup.lua`, `core/WidgetsSetup.lua`, `settings/OptionsSetup.lua`, `settings/Slash.lua`. Each looks its
library module up with the silent form and has a branch for a missing library.

## Decisions already recorded

`docs/ARCHITECTURE.md`, *Documented deviations*, has four rows. Three are the owner's and are accepted here: no roster
row, `/cs` taken over CombatStatus, and the clickable count dots with the broker's number. The fourth, on dragging the
floating buttons, is marked "builder's call" (CS-A18). The repository has no GitHub issues.

The missing roster row is an owner decision and is not counted as a deviation.
