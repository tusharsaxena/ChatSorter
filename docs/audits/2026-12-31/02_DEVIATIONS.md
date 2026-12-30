# Deviations

Prefix `CS-A`. Grades say what can go wrong and for whom, not how strong the rule is.

| Tally | High | Medium | Low | Info | All |
|---|---|---|---|---|---|
| Roots only (the headline) | 0 | 3 | 13 | 1 | 17 |
| With the one dependent | 0 | 3 | 14 | 1 | 18 |
| MUST failures, roots only | 0 | 3 | 12 | 0 | 15 |
| MUST failures, with the dependent | 0 | 3 | 13 | 0 | 16 |

| ID | Grade | Rule | Deviation | Fix |
|---|---|---|---|---|
| CS-A01 | Medium | performance-§13 MUST (#137) | The rules' index is built and the board pruned in the login frame, `modules/Listen.lua:325-327`. No player action asked for it. About 12 to 16 ms offline with 200 rules and 2000 expired rows | Move both to `Stepper.WhenIdle` |
| CS-A02 | Medium | standalone-windows, *Tooltip placement*, MUST (#119) | A chat link's tooltip on the board opens at the pointer, `core/Tip.lua:45` | Own and place it through `LibKa0s-Tooltip-1.0` |
| CS-A03 | Medium | standalone-windows, *Fading in and out*, MUST (#134) | The notification list appears and disappears without the fade, `modules/NotifyList.lua:127`, `:209`, `:216`, and `:33` reads `frame:IsShown()` | Use `NS.FadeShow`, `NS.FadeHide`, `NS.FadeShown` |
| CS-A04 | Low | performance-§14 MUST (#138) | Timers that walk saved data run in combat: `modules/Listen.lua:325-326`, `modules/Learn.lua:1194` and `:1220` | Check combat first and run after it |
| CS-A05 | Low | performance-§13 MUST (#47) | Two hand-written steppers, `modules/Learn.lua:1183-1187` and `modules/AddonLines.lua:193`, `:229`, though the library's fits | Run both through `LibKa0s-Stepper-1.0` |
| CS-A06 | Low, derived from CS-A05 | performance-§13 MUST (#137) | Their perf rows use limits of their own, 8 and 32 ms, `tests/perf.lua:333`, `:367`. The kit's step limit is 5 ms times 2 | Measure them with `B:stepped` |
| CS-A07 | Low | performance-§9 MUST | 14 rows of `tests/perf.lua` fail the run on hand-written time limits, `:237`, `:413`, `:436` | Hold them to counts and print the times, or record the owner's judging limits in the register |
| CS-A08 | Low | performance-§13 MUST (#137) | No budget scenario for the settings pages with host-built lists (`settings/Pages.lua:80`, `:114`), the simulator's start, the window's fold or the Muted tab's first opening | Add them to `tests/perf.lua` and `docs/performance.md` |
| CS-A09 | Low | slash-commands-§7 MUST, steps 5 and 8 | `tests/test_disabled.lua:119` leaves out frames that were already up, so the ring and the ticker are not checked. `:298` checks checkboxes only, so the two extra menu entries are not | Take `F_on` from everything shown, and check every entry |
| CS-A10 | Low, owner decides | options-ui-§15 MUST | General visibility is left out, `settings/General.lua:61`, because only the player opens the window. The ring and the ticker show by themselves | Apply it to the floating buttons, or add a register row |
| CS-A11 | Low, owner decides | savedvariables-§6 MUST | Ads are kept for 1 day by default, `defaults/Profile.lua:75`, and at most 7, `settings/PageRows.lua:103`. The standard says 90 by default and among the choices | Add a register row, or change both |
| CS-A12 | Low | standalone-windows, *Verification*, MUST | `docs/smoke-tests.md` has no check of where tooltips open near a screen edge. Only `:211` mentions a link's tooltip | Add the check |
| CS-A13 | Low | documentation-§1 item 5, MUST | README `## Usage` (`README.md:24-167`) never names `/cs skin`; six of 13 headings are task phrases; it has no closing configuration line | Three edits, listed in `04_TECHNICAL_DESIGN.md` |
| CS-A14 | Low | documentation-§1 item 2, MUST | The Tests badge opens `docs/testing.md`, `README.md:8` | Link `docs/automated-tests/RESULTS.md` once the run exists |
| CS-A15 | Low | packaging MUST | `.pkgmeta` does not ignore `_dev` | Add `- _dev` |
| CS-A16 | Low | documentation-§3 | Four live documents contradict the code, see below | Correct the lines |
| CS-A17 | Info | client-quirks-§1 | The Retail quirks block is v2.152.0, `docs/midnight-quirks.md:5`. v2.153.1 changed one entry | Run `/dev-copilot:wow-revendor-standards` |
| CS-A18 | Low | documentation-§3 MUST | Two register rows are not in the required form: `docs/ARCHITECTURE.md:232` names no rule section, `:235` is a builder's call | Correct the first and ask the owner to confirm the second |

## CS-A16, the lines

- `docs/ARCHITECTURE.md:164`, `docs/scope.md:13` and `docs/module-map.md:33` say the Retail rules are placeholders. The
  raid, Mythic+ run and crafter rules now come from a Retail log (`defaults/Rules_Retail.lua:3`).
- `docs/ARCHITECTURE.md:169` and `:199` say the clients' behavior is not measured yet. `core/Constants.lua:56` says
  `/cs probe` ran on both clients on 2026-12-30, and `docs/data-flow.md:314` agrees.

## Looked at and not filed

- `docs/ARCHITECTURE.md` lists `automated-tests/RESULTS.md`, which does not exist yet. The first test run creates it.
- The ring's hover list (`modules/FloatRing.lua:171`) is shown without a fade. It behaves as a tooltip, not a window.
- Tag icons are stored and not drawn. The document says so.
- The usage section has 1494 words, under the 1500 cap. Its length is being handled separately.
