# Retail probes — Ka0s Chat Sorter

What the Retail client does with chat, asked before the code that hides other addons' lines was switched on (`HIDE_ADDON_LINES` in `core/Constants.lua`). It was run on
2026-12-30; the `Result:` lines are the owner's to fill. `/cs probe` saves everything itself, so there is nothing to write down.

## Steps for the owner

About a minute of typing, then ten minutes of ordinary play.

1. Close the game. Check that a `ChatSorter` folder (or a link to it) is in
   `World of Warcraft/_retail_/Interface/AddOns`. Start **Retail** with your usual addons on, EllesmereUI's chat,
   Pretty Chat and CombatStatus among them.
2. Log in. If a window asks you to choose a skin, pick any and close it.
3. Type `/cs probe`. The debug console opens with a short summary; close it. Chat says "Step 1 of 3 is saved" and
   what to type next. If CombatStatus opens instead, type `/chatsorter probe`, use `/chatsorter` for the rest, and
   say so at the end.
4. Type `/cs probe lines` and watch your chat for eight seconds. Five lines starting with `>>>`, numbered 1, 2, 2, 3 and 4, appear
   and should go away. Then chat asks whether you can still see one.
5. Type `/cs probe seen yes` or `/cs probe seen no`. If you typed the wrong one, type the right one.
6. Type `/cs probe watch` and play as usual for ten minutes, a dungeon if you like. If you can, send a whisper and answer
   one, and talk in guild. Chat tells you when it is over.
7. Type `/reload`. **This is what writes the results to disk.** Then say the Retail probe is done.

Good to know:

- Nothing is lost if you stop early. Each step is saved as it goes, and any `/reload` or normal logout writes it. Only a
  game crash loses what came after the last `/reload`.
- A `/reload` ends the ten minutes. What was counted until then is kept, and `/cs probe watch` starts another ten.
- If a red error or an "action blocked" window appears, copy its text and carry on.
- Run any step again whenever you like. The newest five runs of each are kept.

## What is saved

`ChatSorterDB.global.probe` (`modules/Probe.lua`), read from
`World of Warcraft/_retail_/WTF/Account/<account>/SavedVariables/ChatSorter.lua`:

| List | From | Holds |
|---|---|---|
| `main` | `/cs probe` | client and build, the loaded chat addons, the channels you are in with the client's own record of each, and which of the functions Chat Sorter plans to use exist |
| `lines` | `/cs probe lines` | for each test line its call stack, the addon that stack names and how it was stored; how many were in the game's window and in other addons' windows at six moments; `seen`, your answer |
| `watch` | `/cs probe watch` | counts only: how many lines came with each chat event, whether the game's chat handler was on the stack, which addon would be named, and whether the line was hidden from addons |

**The watch never keeps what a line said or who said it.** A whisper is counted as `private` and nothing else.
A function the client lacks is saved as `absent`, a value hidden from addons as the word `secret`. A `state` of
`running` means a reload cut that step short.

## The probes

Each one says what the code assumes until the answer is in. The `Result:` line is the owner's, with the date and the
client build; an agent never fills one.

**P-REMOVE. Taking an addon's line out of chat.** Step 4, `lines`: `removed`, `counts` and each line's
`stored`. Assumed: the chat window's own `RemoveMessagesByPredicate` takes a line out, on the next frame, and a
line that another addon changed (a time put in front, say) is `changed` and has to be looked for as it is
stored.

Result:

**P-COPY. EllesmereUI's chat.** Steps 4 and 5: `seen`, and `otherWindows` in `counts`. Its chat draws its own copy
of every line. Assumed, from its source: the copy keeps a removed line until the next line of chat arrives and is
then redrawn without it, so `otherWindows` is still 4 at "3 two seconds later" (unless somebody spoke) and 0 at "6 after the question", and
`seen` is `no`. If it is `yes`, addon lines are listed but stay visible in that chat.

Result:

**P-TWICE. Two equal lines.** Step 4, `lines`: `ofTwoEqual`. Assumed: `older left`.

Result:

**P-STACK. Whose line it is.** Step 4, `lines`: `addon` for each of the five, and `stack`. Assumed: `ChatSorter` for all
of them, a line from a timer included. A line whose stack names nobody stays in chat.

Result:

**P-CHAT. The game's lines are never taken for an addon's.** Step 6, `watch`: `rows`. Assumed: every row of a chat
event has `handler = true`; and no row with `event = "none"` and `handler = false` names EllesmereUI's chat or Pretty
Chat. If one does, addon lines are not hidden.

Result:

**P-SECRET. Lines hidden from addons.** Step 6, `watch`: rows with `hidden = true`. Assumed: in an encounter, a Mythic+ run or PvP the text can be secret, and such a line is left alone.

Result:

**P-TAINT. Nothing breaks.** Step 6: `blocked`, and what you saw. A filter that lets everything through and the hook are
both on for the ten minutes. Assumed: `blocked.ours` is empty, no error appears, and whispers and replies work.

Result:

**P-CHANNEL. Channel names.** Step 3, `main`: `channels` and `serverChannels`. Assumed: `info.shortcut` or
`info.name` is the channel's name without its number or its zone, and a custom channel is known by its name.

Result:

**P-SLASH. The /cs command.** Step 3: whether `/cs probe` reached Chat Sorter with CombatStatus loaded. Assumed: it does.

Result:
