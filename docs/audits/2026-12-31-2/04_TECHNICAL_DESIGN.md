# Technical design

Smallest change that answers each deviation.

## CS-B01, how long a mute lasts

`Tab.Mute(name, session)` in `modules/MutedTab.lua` takes the choice and stops reading `newLong`. `buildBar`'s `mute` passes `newLong == "session"`;
`runMute` in `settings/Slash.lua` passes `false`. Test: pick *This session* on the tab, then `/cs mute`, and assert `session` is false; the tab's own button still
mutes for the session.

## CS-B02 and CS-B08, `tests/perf.lua`

- `tagsTabOpen`: ceilings from the larger client plus about 2%, near 556200 bytes and 172 calls. `tagsTabDraw2000`: near 13900 bytes. The save box's
  edge, button and mark are the cause, so there is nothing to win back in the addon.
- `learn_busy_longest`: its own page says 0.13 ms against 0.1. Either count what it does (bytes and calls are steady: 5706.5 and 1) and print the
  time, or set 0.15 and say so in the register row and in `docs/performance.md`. The first ends the noise for good. Do this after any fix to `modules/Learn.lua`.

## CS-B03, the floating buttons at login

One `syncSoon()` in `modules/Float.lua`: when no timer is pending, `NS.addon:ScheduleTimer(Float.Sync, 0)`. The stand-up step, `PLAYER_ENTERING_WORLD` and
`PLAYER_REGEN_ENABLED` use it. `PLAYER_REGEN_DISABLED` and `ZONE_CHANGED_NEW_AREA` stay direct, so hiding in combat is not late. Settings and test mode stay direct too. The
stand-down cancels the timer, as it does every other; `stop()` forgets it. A test asserts that nothing is built when `OnEnable` returns and that the ring is there after the timers.
`tests/perf.lua` gets a row for the first build of all three, and `docs/performance.md` its line.
Risk: a button is seen a frame later after a loading screen. The disabled suite reads its baseline after `bringUp`, which must then fire the timers.

## CS-B05

`PR.Tip(..., L["%d px"]:format(P.ticker.width), needs)`, with the key in `locales/enUS.lua`.

## CS-B12

`fontPreload = "idle"` and `skinPickerWarm = "idle"` in the descriptor in `settings/OptionsSetup.lua`; `{ "timing", NS.DebugLog.TimingSection }` among the sections;
`NS.DebugLog:OpenTimer("window", "open")` around `W.Show` and `"transition"` around a tab switch. The perf rows of both may move. Leaving it, with one
sentence in `docs/performance.md`, is also an answer.

## Documents only

- **CS-B04:** `01_DELTA.md` opens with the delta line the store's rule fixes and says what came from v1.149.0 to v1.151.0; `05_SUMMARY.md` what was adopted (the two save boxes).
- **CS-B06, CS-B07:** the lines as listed. One word in `tests/test_disabled.lua:308`.
- **CS-B09:** TAGS-7 saves once with the button and once with Enter; PANEL-10 closes and opens the settings with a name in the box, and adds a second name with Enter.
- **CS-B10:** one sentence in the Disposition cell. The runner carries it forward.
- **CS-B11:** a README edit goes through the writing pass (documentation-§1).
