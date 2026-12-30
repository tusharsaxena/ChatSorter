# Smoke tests

Headless gate first: `ka0s-bounded lua tests/run.lua`, the same with `KA0S_KIT_CLIENT=forever`, and `ka0s-bounded luacheck .`. Everything below is in a client, for the owner.

| ID | Client | Steps | Expected |
|---|---|---|---|
| S-01 (C-01) | Retail | Have a second character say "why is he selling that" and "my work order is stuck" | Both show in chat |
| S-02 (C-01) | Retail | It says "WTS Linen Cloth 5g" | Not in chat; on the board under Goods |
| S-03 (C-02) | Retail | It says "LFM +10 key, need a tank" twice | Shows the first time only |
| S-04 (C-03) | Both | It says "LF1M tank for strat live run then go", then the same with healer | Both show in chat |
| S-05 (C-04) | Both | With the ticker on, an ad from a short name, then one from a long name | The long name is whole, up to the column's limit |
| S-06 (C-05) | Both | Set Keep ads for to one hour, log in on another realm a day later, `/reload`, look at ChatSorterDB | No rows older than an hour on any realm |
| S-07 (C-07) | Both | `/cs test`, let a real ad come in, close the window, end test mode | The ring counts it |
| S-08 (C-09) | Both | Drag the ring while combat starts | It follows the mouse and stays where it is dropped |
| S-09 (C-10) | Both | Type Trade in Add a channel by name | Refused, with where to switch it |
| S-10 (C-11) | Both | Board with offers and wanted ads; switch skins; pick a wide font | Chips readable, not over the message |
| S-11 | Both | Play an hour with addon lines hidden, whispers and an instance included | No Lua error, no "action blocked" |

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
