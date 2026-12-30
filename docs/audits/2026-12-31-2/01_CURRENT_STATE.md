# Current state: Ka0s Chat Sorter

Second standards audit. Audited 2026-12-31 at commit `3faee2e` on `feat/2026-12-31-review-audit`, working tree clean at the
start. The first audit of the same day, `docs/audits/2026-12-31/`, is frozen and was not changed.

- **Standard:** Ka0s WoW Addon Standard v2.153.1 (2026-12-30).
- **Source of the rules:** network fetch from `master` of WowAddonStandards (`2a41941`): the playbook, the index and all 33 section files.
- **Also checked:** the save-box rules of v2.154.0, which is **not released**, from the branch checkout at `8e5eef6`: standalone-windows
  (*Typed text is saved on Enter or Save, and the box shows whether it is*), options-ui-§36 and anti-pattern #151. A deviation from
  them is marked *v2.154.0, not released*.
- **Kind:** addon. **Clients:** Retail and WoW Forever, from `## Interface: 120107, 16001`. There is no roster row, by the owner's ruling.
- **Code changed by this audit:** none.

## By section

| Section | State |
|---|---|
| toc-file, layout, packaging | One TOC with both Interface numbers. 134 authored Lua files, none over 1500 lines (largest `modules/Learn.lua`, 1221). `.pkgmeta` has every required line |
| library-stack | LibKa0s v1.151.0. `libs/LibKa0s/` matches the tag apart from the files the icon and Forever lines and the sounds leave out; `tests/_kit/` is identical. The tag is on this computer only, which the plan already holds the merge for |
| architecture, savedvariables | One write seam, a named owner for every other key, one migration runner at version 1, six bus messages |
| slash-commands | 28 verbs over the library's dispatcher. `/cs mute` does not always do what it says (CS-B01) |
| slash-commands-§7, the disabled state | Compliant. One latch with two holds; events, timers, bus, chat filters and steppers go. Hooks and the menu addition cannot be undone and ask one flag |
| launcher | The library's, with two extra entries. The dots are in the register |
| options-ui | Five pages. One tooltip lacks its unit (CS-B05) |
| standalone-windows, preview-mode, frame-layering, skinning | The window, the notification list and the floating buttons use the library's title marks, fader, grip, footer and strips, and one layers table. No finding |
| Save boxes, v2.154.0 | Both boxes that store text are the library's. Their smoke checks miss some steps (CS-B09) |
| performance | Six buckets. `tests/perf.lua` fails at this commit (CS-B02). CS-B03, CS-B08, CS-B12 |
| documentation | Tier 1 complete, every Tier 2 trigger answered, the map covers each file under `docs/` once. CS-B06, CS-B07, CS-B11 |
| client quirks | Both vendored blocks are v2.153.1 and equal to the standard's text |
| audit-review-history, automated-tests | No re-vendor bundle (CS-B04). One recorded run, eight commits behind. CS-B10 |
| localization, line-endings, lint, testing, public-api | No finding |

## Every text box, against the save-box rule

| Box | What it is |
|---|---|
| The tag's name, `modules/TagPane.lua:150` | Save box, through `W.SaveBox`, bound to a key for each tag and world. Unsaved text is session memory |
| A channel's name, `settings/Pages.lua:48` | Add box, through `O.SaveBox`, with a `draftKey`. `core/ChatSorter.lua` calls `H.DropSaveDrafts()` on a profile change, copy and reset |
| A rule's or list's name and its words, `modules/RuleEditor.lua:276`, `core/UIEdit.lua` (`UI.Words`) | Exempt: part of a draft with its own Save |
| The message to try, `modules/RuleEditor.lua:312` | Exempt: nothing is stored |
| The player's name on the Muted tab, `modules/MutedTab.lua:119` | Exempt: a form of a name and *This session* or *Always*, with its own Mute button |
| The board's search | Exempt: a search box, the library's |
| Rule text, regex, export and import | Outside the rule: boxes of many lines |

## The register of accepted deviations

`docs/ARCHITECTURE.md`, *Documented deviations*, has seven rows. All are accepted here and none is counted, except where a trigger came.

| Row | Has its re-check trigger come? |
|---|---|
| clients-§2, no roster row | No. The owner has not asked for it |
| slash-commands-§2, `/cs` taken | No. SLASH-2 has no result yet |
| launcher-§2 and §1, dots and broker text | No. The library's launcher has no badge at v1.151.0 |
| standalone-windows, dragging the floating buttons | No |
| options-ui-§15, General visibility | No new display that shows by itself |
| savedvariables-§6, one day | No |
| performance-§9, fourteen judged rows | **Yes**, see CS-B08 |

Three rows (dragging, visibility, judged times) are marked as the builder's call. They wait for the owner's word, and are not filed.

The repository has no GitHub issues (`gh issue list --state all`, empty).

## What became of the first audit

| First audit | Now |
|---|---|
| CS-A01, A02, A03, A04, A05, A06, A08, A09, A12, A13, A14, A15, A17 | Fixed |
| CS-A07, A10, A11, A18 | Answered by register rows. The row for A07 is back as CS-B08 |
| CS-A16 | The lines it named are fixed. Other lines went stale since, CS-B07 |
