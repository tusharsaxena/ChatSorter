# Profiles — Ka0s Chat Sorter

AceDB-3.0 profiles are user-visible: the Profiles page (`settings/Profiles.lua`) draws AceDBOptions.

- Every setting lives in the profile but these, which are for the whole account: the Minimap button (`global.minimap`, launcher-§3), Keep ads for
  (`global.keep`) and the learning settings (`global.learn`). The panel says which is which ([settings-panel.md](settings-panel.md#whose-a-setting-is)).
- Each tag's chat setting is in the profile too, and so is the pause: a new profile hides ads until it is told not to. The rules, tags and
  lists, the mute list and whether the first-run message was answered are for the whole account, and the board's rows for a realm and faction, so no profile action touches them.
- A switch, copy or reset re-runs the migrations, moves the `disabled` hold to the new `enabled`,
  applies the profile's skin, refreshes open panels and shows the first-run skin picker if that profile has not closed it yet.
- The General page's Reset all settings is a profile reset (options-ui-§12): it empties the active
  profile and leaves the others alone.
