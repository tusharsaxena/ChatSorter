# Profiles — Ka0s Chat Sorter

AceDB-3.0 profiles are user-visible: the Profiles page (`settings/Profiles.lua`) draws AceDBOptions.

- Every setting except the Minimap button lives in the profile. The Minimap button is per installation
  (`global.minimap`, launcher-§3), so a profile switch never moves or hides it.
- Each tag's chat setting is in the profile too. The rules, tags and lists, the mute list and how long ads are kept are for the whole
  account, and the board's rows for a realm and faction, so no profile action touches them.
- A switch, copy or reset re-runs the migrations, moves the `disabled` hold to the new `enabled`,
  applies the profile's skin, refreshes open panels and shows the first-run skin picker if that profile has not closed it yet.
- The General page's Reset all settings is a profile reset (options-ui-§12): it empties the active
  profile and leaves the others alone.
