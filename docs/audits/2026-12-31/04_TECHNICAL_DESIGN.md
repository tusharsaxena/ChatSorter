# Technical design

- **CS-A01, CS-A04.** In the stand-up step keep the seam and `Listen.Sync()`. Put the first prune and the index build in a
  function run by `Stepper.WhenIdle("ChatSorter:warm", fn)`, which checks that the addon is still up. A message that comes
  sooner builds the index as it does after any rule change. `prune` returns in combat and leaves a mark, and a prune owed
  runs a frame after combat. In `modules/Learn.lua` move `expire` below the combat check in `tick`, and out of the stand-up step.
- **CS-A02.** In `Tip.ShowLink` call `Lib.Own(GameTooltip, frame)`, fill and show the tooltip, then
  `Lib.PlaceOr(GameTooltip, frame, "body")`. Without the library, anchor it above the frame as `onEnter` does. Test that no
  cursor anchor is used.
- **CS-A03.** Replace the three bare calls and the `IsShown` read. The outside-click handler goes through `List.Hide`,
  which also stops listening for `GLOBAL_MOUSE_DOWN` when the fade starts. Test a second press during a fade-out.
- **CS-A05, CS-A06.** One `Stepper:New` each: Learn paused in combat, which is the default, and AddonLines with
  `combat = "run"`, so chat is still cleaned in a fight. Pass the existing lifecycle latch, and cancel both in the
  stand-down. `Perf.Note` stays inside the step. Measure both with `B:stepped`.
- **CS-A07.** Turn the 14 rows into `B:frame` checks with ceilings on bytes and client calls. Print the times without
  failing on them. If the owner's judging limits should keep failing the run, record that under performance-§9.
- **CS-A08.** Add checks for the first draw and a tab switch of Chat and Floating buttons, `NS.ToggleSim`,
  `NS.Window.ToggleFold`, and the Muted tab's first opening, each with a count ceiling.
- **CS-A09.** Build `F_on` from every one of the addon's frames on the screen after `showEverything()`. In step 8 loop over
  every entry, and assert that only *Enabled* is live. Add the `-- red under:` comments.
- **CS-A10.** Either drop the `omit` and let the choice gate the ring, ticker and stack beside their own switches, or
  record the omission under options-ui-§15 with the per-button switches as the reason.
- **CS-A11.** An ad is out of date within hours, so a register row for savedvariables-§6 looks like the better answer.
  90 days would also raise how many rows are read at login.
- **CS-A13.** Say in the sub-section on looks that `/cs skin` opens the skin picker, that the window shows in test mode
  meanwhile, and that Apply saves. Rename the headings: Ad filters, Ad actions, Tags and your chat, Your own rules, The
  mute list, Import and export. End with: "Settings are under Settings, AddOns, Ka0s Chat Sorter, and `/cs help` or
  `/chatsorter help` lists every command." The section has six words to spare under its cap, so trim first.
- **CS-A12, CS-A14 to CS-A18.** Text edits as given in `02_DEVIATIONS.md`. For CS-A18, cite `clients-§2` or the section
  that owns the roster in the first row.
