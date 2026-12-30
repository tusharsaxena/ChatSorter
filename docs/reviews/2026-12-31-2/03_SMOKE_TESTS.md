# Smoke tests

Headless gate first: `ka0s-bounded lua tests/run.lua`, the same with `KA0S_KIT_CLIENT=forever`, `ka0s-bounded luacheck .` and `ka0s-bounded lua tests/perf.lua` on both clients. Everything below is
in a client, for the owner. The findings that are not listed (G-006 to G-011, G-014 to G-016, G-020, G-021, G-024) are fully covered headless.

| ID | Client | Steps | Expected |
|---|---|---|---|
| S-01 (C-001) | Both | Have a second character say "is that portal for sale or free" and "i want to buy a house someday", then "WTS Linen Cloth 5g" | The first two show in chat. The third does not and is on the board |
| S-02 (C-002) | Both | Change the rule Enchanting and save. Remove it, and with the question open click *Word lists*, then Yes | The rule is gone. The list Enchanting is as it was |
| S-03 (C-003) | Both | On the Muted tab pick *This session* and mute a name. Type `/cs mute Samplename`, then `/reload` | Samplename is still on the list, under Always |
| S-04 (C-004) | Both | With an addon that has `_` or `-` in its name, wait for its notification and click it | The board lists its lines |
| S-05 (C-005) | Both | The second character says "WTS Sample Ore 20 000g", "WTS Sample Ore 1,5g", "3.5k gs LFG" | Prices 20000g and 1.5g; none for the last |
| S-06 (C-012) | Both | Type a word in *+ word* of one rule, click another rule | The box is empty |
| S-07 (C-013) | Both | Remove a shipped rule and leave its page open. Type `/cs try WTS boost` | The tester shows the answer |
| S-08 (C-017) | Both | With messages on, mute the sender of the ad while its message shows | The message goes |
| S-09 (C-018) | Both | Hold the title bar, move the window, press its key binding, let go, open it again | It stands where it was and does not follow the mouse |
| S-10 (C-019) | Both | `/cs float stack on`, twice, then `/cs float stack off` | On, still on, then off |
| S-11 (C-022) | Both | With the Rules tab open pick a skin with a wide font | No word is cut off |
| S-12 (C-023) | Both | Make a tag with a 28-letter name and give it to an ad | The tag ends in dots inside its place, in the table and beside it |
| S-13 | Both | Play an hour with addon lines hidden, whispers and an instance included | No Lua error, no "action blocked" |

## Sign-off

| ID | Tested? | Pass/Fail | Notes |
|---|---|---|---|
| S-01 | | | |
| S-02 | | | |
| S-03 | | | |
| S-04 | | | |
| S-05 | | | |
| S-06 | | | |
| S-07 | | | |
| S-08 | | | |
| S-09 | | | |
| S-10 | | | |
| S-11 | | | |
| S-12 | | | |
| S-13 | | | |
