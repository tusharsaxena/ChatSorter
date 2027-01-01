# Rules from a chat log — Ka0s Chat Sorter

The shipped rules are written from what players say in public channels. This is how to do that again when there is more chat log: a workflow finds the ads the
rules miss or tag wrongly and proposes changes, on a feature branch. A person merges.

## How to run it

1. Keep the client's chat log on (`/chatlog`) for some days, then close the game: the client writes the file in pieces.
2. In Claude Code, in this repo, ask for the workflow `chatlog-rules` with these arguments:

| Argument | What it is |
|---|---|
| `client` | `forever` or `retail` |
| `log` | the full path of `WoWChatLog.txt`, in the client's `Logs` folder |
| `out` | the full path of a folder outside every repo, where the extract stands while it runs |
| `repo` | the full path of the checkout to work in. Give a worktree, not the folder the game loads |
| `branch` | the feature branch to commit on; it is made if need be. Never `master` |
| `channels` | optional: names of custom channels to read as well, such as `["world"]` |

It takes eight agents: one each to extract, propose, draw the sample, fix, commit and clean up, and two judges. When no rule changes it takes four. It ends with a commit and never pushes, merges or bumps a version. Before the push, run the leak check over the
whole range (below), which needs an extract again.

If a run is stopped by hand, nothing cleans up. Delete the extract yourself: `lua tools/chatlog/extract.lua --clear <folder>`.

## What is read, and what never is

`tools/chatlog/extract.lua` is the only thing that opens the log. No agent does, and no other script.

- **Kept:** lines of General, Trade, Services and LookingForGroup, by their English names, with their numbered copies such as LookingForGroup 6, and of the custom channels the caller names.
- **Never kept:** whispers, Battle.net, guild, officer, party, raid, instance, say, yell, the game's own lines, and every line whose form is not known. A line has to be a public channel's
  from the time to the text, so a whisper that quotes a channel line is dropped as well.
- **Other numbered channels are dropped too.** The log writes a custom channel and a community the same way, and either may be a few friends. The script says how many lines and
  players the five busiest have, without their names. Whoever knows that one of them is public names it in `channels`.
- **One thing cannot be told apart.** The game writes a community as its name, or as its name, ` - ` and the name of its channel. So a community whose name or short name is
  exactly `General`, `Trade`, `Trade (Services)`, `Services` or `LookingForGroup` looks like the game's own channel with a zone behind it, and is kept. So does one named like a numbered copy, `Trade 2`. If you are in one, do not run this
  on a log that has it.
- **Players are numbers.** A sender is `p12`, and so is that sender's name in anybody's message, whole or one part of a name of several words. A name that is a word the shipped rules
  hold anyway, such as `summon`, stays a word. A player who is named but never speaks keeps the name, and so does a guild, which is why the extract itself is
  private too.
- **A link stands in the log without its brackets**, so "LF Work[Enchanting]" is there as one word. The client writes it so. In chat the words are apart, and a miss of that kind in the log is none in the game.
- What stands behind a link (it may hold a player's id), a Battle.net tag, a mail address and the code of a Discord invite (`discord.gg/`, `discord.com/invite/`) are taken out.
- **It prints counts only**, and for an error the place in the script, never the text.

The extract goes in the folder `out`. Give a new or an empty folder: one inside a git repo or beside the log is refused, and so is one with files in it
that no extract was made in, since the scripts delete theirs. The names stand there as fingerprints, from which a name cannot be worked out. Somebody who has a name in mind could still
check whether it is there, so they are private too.

## The scripts

All of them run from the repo root on Lua 5.1, with git.

```sh
lua tools/chatlog/extract.lua <chat log> <folder> [--channel=<name>]...
lua tools/chatlog/measure.lua <folder> --client=forever|retail [--before | --sample=<n> | --score]
lua tools/chatlog/leakcheck.lua <folder> <from>..<to>       # or --staged
lua tools/chatlog/extract.lua --clear <folder>
```

**`measure`** runs the addon's own `modules/` and `defaults/` over the extract, without a player's changes. Messages with the same clean text are one wording. It
splits them in a **working** and a **held-out** part: players who said the same thing go together, so neither a player nor a wording is in both, and the split is the same every
time. It prints how much of each part has a tag, and how much per tag. Only the working part's wordings are written out, tagged and untagged, the most frequent first. `--before` keeps
the tags of now, to compare with.

`--sample` writes held-out wordings for the two judges: every one whose tags changed, and others by chance. `--score` holds the rules of before and of now
against them. A tag is **wrong** when both judges say it does not fit. Where only one says so, or each rejects another tag, it is counted apart, and only a rule that
gave a wrong tag is named. The share of wrong tags is worked out for the
whole held-out part, since what did not change is judged only as a sample.

**`leakcheck`** reads what the commits of a range add, line by line and commit by commit, with their messages and notes. A run of four words that
stands in the extract fails, and so does a player's name. It prints the place and never the text. What the repo had before the range is not looked at again, vendored
folders are left out, and `tools/chatlog/allow.txt` holds what a person has read and found to be nobody's own words. Run it before every push of a rules change.

The tests are in `tests/test_chatlog_tools.lua`, over a made-up log with every form of line.

## What a change has to pass

- A rule or a word enters the defaults only with a made-up line it must match and one it must not (`tests/test_defaults.lua`).
- Under 2% wrongly tagged on the held-out part is the aim. A change that raises the share is taken back.
- The leak check finds nothing, and the gate is green.
- A second run on the same log proposes nothing new, or says why.

**Who gets a changed default.** Everybody, with the update. A profile saves only what the player changed ([schema.md](schema.md)), and the rest is read from the shipped files at
every login. A rule's condition or name that the player edited stays theirs, and of a list the words they put in or took out. Nothing here touches those.

**What the figures are worth.** Once a run has put words in the rules, the next run on the same log measures them on messages that the rules were partly written from. Only new
log tells how well they really do.

## Runs

| Date | Client | Lines kept | Tagged before | Tagged after | Wrong, held-out | Added or changed |
|---|---|---|---|---|---|---|
| 2026-12-30 | WoW Forever | 3,260 | 58% of the held-out wordings | 84% of them, 97% of their lines | 8% before, 1.3% after | The first real rules, shared and for WoW Forever. By hand, before these scripts ([data-flow.md](data-flow.md#the-shipped-rules)) |
| 2026-12-30 | WoW Forever | 1,543 | 85.5% of 387 wordings, 96.3% of the lines; held-out 87.2% and 96.4% | the same | not judged | Nothing: only the scripts were tried on the same log. The run above also kept 1,715 lines of LookingForGroup 6, a numbered copy of the game's channel that the scripts did not know yet, and 2 of LocalDefense |
| 2026-12-30 | Retail | 616 | 18 of 38 wordings (47.4%), 381 lines (61.9%); held-out 4 of 19 (21.1%), 4 of 234 lines (1.7%) | 20 of 38 wordings (52.6%), 383 lines (62.2%); held-out 5 of 19 (26.3%), 5 of 234 lines (2.1%) | 25% before (1 of 4), 20% after (1 of 5) | Added: the list `runs`, the rules `runs` and `runs_wts` (Boosts) and `crafting_lfc` (Crafting). Changed: `goods` leaves out sold runs and saved heroics, `raids` takes `{buying}` too, one more word each in `keystone` and `raid`. A small log, so the shares say little: one held-out wording changed its tags. The one wrong tag is from the placeholder `mythic` and was there before |
| 2026-12-30 | Retail | 616, the same log | 20 of 38 wordings, 383 lines (62.2%) | 26 of 38 wordings (68.4%), 604 lines (98.1%); the rest is talk and one ad with its words run together | not judged: both parts were read, as there were so few | By hand. Added: the list `raid sales`, the rules `raid_sales`, `raid_sales_wts` (Raids and Boosts), `mythic_spoken` and `crafting_recraft`; `lfrc`; `seeking raiders` and its kind for guilds. Changed: `mythic` takes plain "selling" only outside `{talk}`; `runs` leaves goods "for mythic plus" alone. One team's ad, 216 of the lines, had no opening word and no rule |
| 2026-12-31 | WoW Forever | 5,249 | 658 of 833 wordings (79.0%), 5,038 lines (96.0%); held-out 325 of 422 (77.0%), 2,317 of 2,427 lines (95.5%) | the same | not judged | Nothing: the rules of before the second review and audit (d73687a) held against those after it. The game was running, so the last lines may be missing |
| 2026-12-31 | Retail | 616, the same log | 26 of 38 wordings (68.4%), 604 lines (98.1%); held-out 10 of 19 (52.6%), 225 of 234 lines (96.2%) | the same | not judged | Nothing: the same comparison |
| 2026-12-31 | WoW Forever | 5,422 | 677 of 882 wordings (76.8%), 5,177 lines (95.5%); held-out 334 of 444 (75.2%), 2,385 of 2,512 lines (94.9%) | 682 of 882 wordings (77.3%), 5,183 lines (95.6%); held-out the same | 3.3% before, 2.7% after, still over the aim of 2% | Added: the lists `bag tour`, `enchant short` and `whose mats`, the rules `summons_tour`, `summons_tour_wts` (Summons), `enchants_mats`, `enchants_mats_wts` (Enchanting) and `crafting_mats_wts` (Crafting). Changed: words in `boost`, `profession` and `group words`, `recruiting` takes `progression focused`, `portals` leaves out `port to you`, `crafting_mats` leaves out `{enchant short}`, the goods rules leave out `{bag tour}` and `goods` also `{whose mats}`. Two held-out wordings changed their tags, both wrong before and neither now; the judges found 10 ads missed, as before. Left alone: requests for an Onyxia layer or buff, which no tag fits. Most of the rest is talk |
| 2026-12-31 | WoW Forever | 5,855 | 717 of 952 wordings (75.3%), 5,559 lines (94.9%) | 720 of 952 wordings (75.6%), 5,553 lines (94.8%) | not judged: the owner went through the messages and said what was missed or wrong | By hand, from that. Added: the rules `summons_open`, `lockboxes_free` and `enchanting_wanted`, the lists `enchanter opens` and `gold swap`. Changed: `portals`, `food` and `food_mage` leave out an ad that begins with enchanting, `goods` a swap of gold between games, `goods_spoken` a kiss. 15 wordings changed their tags: 13 as asked, and two who look for an enchanter and name the recipe. The share of lines goes down because the gold swaps have no tag now |
| 2027-01-01 | Retail | 755, of which 616 were in the earlier runs | 36 of 49 wordings (73.5%), 742 lines (98.3%) | the same | 7 of the 36 before, none after, by reading all of them | By hand, as there were so few. Six ads for Mythic 0 runs were Goods and are Boosts, and a crafted item wanted was Goods and Crafting and is Crafting. Ported from WoW Forever, since the log has no group in it: `group_calls`, `group_lfg`, `group_roles`, `crafting_mats_wts`, and the goods rules leave out crafts and enchants. Added with common words: the lists `battleground` and `retail craft`, the rules `group_pvp`, `crafting_retail`, `crafting_retail_wts` and `crafting_retail_priced`. The ported rules were tried on the chat of WoW Forever (970 wordings), where the Retail rules now find 623 and not 480. The game was running, so the last lines may be missing |
