# Data flow — Ka0s Chat Sorter

## Lifecycle

- **File load.** Each setup file builds its module or its degradation stub.
- **`OnInitialize` (ADDON_LOADED).** The store, the migrations, the skin, the slash commands
  (`/cs`, `/chatsorter`) and the settings category.
- **`OnEnable` (PLAYER_LOGIN).** The `/cs` claim ([slash-dispatch.md](slash-dispatch.md)), whether the addon is
  on or off; the launcher; then the latch: the `disabled` hold follows the stored
  `enabled`. A profile that has not closed the first-run skin picker gets it here.

## Event subscriptions

| Event | Handler | Why |
|---|---|---|
| `PLAYER_REGEN_DISABLED` | `addon:OnEnterCombat` | Combat ends test mode and a running simulation |
| `ADDON_ACTION_BLOCKED`, `ADDON_ACTION_FORBIDDEN` | the probe's own target | Only while `/cs probe watch` runs |

Every event but the probe's is registered from `NS.FEATURE_EVENTS` by the stand-up and dropped by the stand-down.

## The stand-down

Writing `enabled = false`, or a perf capture's hold, runs `NS.StandDown`: test mode and any simulation
ended, a running probe step stopped with its record kept, the window, the sim panel and the skin picker closed, every event, timer and bus registration dropped. The stand-up replays the bus record and
re-registers from current state (slash-commands-§7).

## Cleaning a line

`NS.Clean.Text(raw, into)` turns a chat line into `{ text, words, set, price }`. The rules
clean their own words with it, and the judge cleans the messages. The steps, in order:

1. The client's codes go: colors, textures, link codes and the raid icon tags. A link keeps its name, and any
   other `{word}` keeps its word.
2. `LFTank` becomes `lf tank`. This one reads the capitals: `LFGuild` is `lf guild`, and `lfguild` stays whole.
3. Lower case, for accented Latin and Cyrillic letters too. Typographic marks, symbols and emoji become
   spaces, and characters of no width vanish. Any other letter is kept as written.
4. Numbers lose their thousands commas, and `1,5k` becomes `1.5k`.
5. The price is the first amount in `g`, `gold`, `k`, `kg`, `silver` or `2g50s`. A `k` before a rating word such
   as `rio` or `score` is not money.
6. All other punctuation becomes a space, except a dot between two digits. So `m+` is `m` and `don't` is `don t`,
   for a rule as much as for a message.
7. `wts`, `wtb` or `wtt` glued to the next word is split off, but `wtsell`, `wtbuy`, `wttrade` and their
   `-s` and `-ing` forms stay whole.

`into` is an earlier answer to fill again, so a busy channel builds no new tables.

## Regex conditions

`NS.Regex.Compile(pattern)` answers a compiled pattern, or nil and a sentence saying what is wrong and where.
`NS.Regex.Find(prog, text, maxSteps)` answers the first and last byte of the first match, as `string.find` does.
The rules call them, on the cleaned text.

What a pattern may hold: plain characters, `.`, classes (`[a-z]`, `[^0-9]`), `\b \d \w \s` and their opposites
`\B \D \W \S`, groups, `|`, `? * + {m,n}`, `^` and `$`. A `\` before any mark makes it a plain character. A match
is the one Python's `re` finds: the leftmost, repeats taking as much as they can, choices tried in the order written.

Choices, and where they differ from Python:

- Case is ignored, for the letters the cleaner lowers: ASCII, accented Latin and Cyrillic.
- `.` and a class take a whole character, never half of one. Every character outside ASCII counts as `\w`,
  because the cleaner leaves only letters there. `\d` is `0` to `9` alone.
- `$` holds only at the very end, and `\B` holds in an empty text (as in Python 3.14).
- `(?:...)` is read as a plain group. Everything else that starts with `(?` is refused, and so are back-references,
  `*?`, `*+` and unknown letters after a `\`: each is an error with a message, never a different meaning.
- A `{` that holds no numbers is a plain character. A pattern is at most 500 characters.
- A pattern that can take nothing, such as `a*`, finds an empty match in every text: the last byte is then one
  before the first. `modules/Rules.lua` turns that away.

**Steps.** Each part tried is one step, and so is each character a repeat takes. After 5,000 (`NS.Regex.MAX_STEPS`)
`Find` answers `nil, nil, "steps"`. Places where a match cannot start are skipped and cost nothing, and a pattern
that starts with `.*` is tried once a line, so ordinary patterns stay well below the limit on the longest message.
`NS.Regex.Spent()` answers what the last `Find` cost: its steps, and one for each place it looked at.

**What a match needs.** Compiling also notes the plain text a pattern cannot match without: `\b(wts|selling)\b.*\bport` needs
`port`, and `wts` or `selling`. `NS.Regex.MayMatch(prog, text)` answers false when some of it is missing, at a small part of the
cost of `Find`. It never turns away a text that has a match. The text has to be in lower case, as the cleaner leaves it.

The cleaned text holds no punctuation but the dot in a number, so a pattern that asks for a comma or a `+` never matches.

## Rules

`NS.Rules.Match(cleaned, channel)` answers every rule a message matches, in the rules' order, as `{ { rule, why } }`; `why`
holds the words that did it, one for each group. The judge calls it. A message no rule matches gets one
shared empty table, so it costs no memory.

**What matches.** At least one term of every *any of* group, and none of the *none of* terms. A term is cleaned as a
message is, then has to stand in the text as whole words; a phrase is its words in order, next to each other. A rule with
channels counts only there, but without a channel to go by, as in the tester, it counts everywhere.

**What never matches.** A rule with no words, only words to leave out, or a group whose terms all come to nothing (an
empty or missing list, only punctuation). A regex that can match nothing at all is refused, since it would match every
message. A missing list beside other terms only drops out. `NS.Rules.Problem(id)` says which it is.

**The text form** (`modules/RuleText.lua`), as in `{selling} / cheap + {summon} -lf`:

- `/` is or, `+` is and, `-` in front of a term leaves it out. Spaces around the signs do not matter, and a `-` inside a word is
  part of the word.
- Two terms need a sign between them, so `dire maul` without quotes is an error, never a guess.
- A phrase, and anything holding a sign, goes in quotes; `""` inside quotes is one quote. `{name}` is a list.
- Words to leave out may stand anywhere, and `+ -lf` means the same as `-lf`. `a / -b` is an error.
- `Parse` answers an error with the character it is at. It checks the writing only; an unknown list is `Problem`'s to report.
- `Format` leaves out the builder's empty rows. A regex condition has no text form.

**The index.** Each rule that is on is filed under the words of one of its groups, the group whose words the fewest rules
share. So fifty rules that all begin with `{selling}` are not tried on every `wts`. Regex rules have no words to file, so each is
asked about every message, but only run when the text it needs is there. The index is built again on the first message after a change.

**The step limit.** A regex that runs into it three times in a session switches its rule off until the next login:
`RULE_STOPPED` is sent and `NS.Rules.IsStopped(id)` holds. Nothing is saved, and changing the pattern starts afresh. Only
`Match` counts; `NS.Rules.Compile` and `NS.Rules.Test`, which try a condition without saving it, do not.

**Steps for one message.** All patterns together may cost 8,000 steps on one message (`NS.Rules.PATTERN_STEPS`), so that many of
them cannot slow a busy channel. They are tried in the rules' order, and past that the rest count as no match for this message. A
pattern cut short by this is not at fault and is not counted against its rule. The diagnostics report says how many messages it
happened to. Word rules are never affected.

## Judging a message

`NS.Judge.Message(msg)` answers a verdict: `{ tags, show, hidden, filed, row, muted, known }`. `show` is the chat setting that
won, and `hidden` says whether chat hides the message this time. Nothing calls it yet; the listener will (CS-LISTEN). The steps:

1. A message with any secret field passes, unread and unremembered.
2. A line judged before gets the same verdict, so three chat windows count it once. The latest 512 line ids are remembered. Id 0
   is the client's "no line" and is never remembered.
3. Chat that is not watched passes.
4. A muted sender's message is hidden, counted on the mute and not filed.
5. The text is cleaned and matched against the rules. With no match it passes and is not filed.
6. It is filed (*Filing a row* below).
7. The row's tags decide: any *block* hides, else *show*, *show once*, *hide*, in that order. *Show once* shows a row that
   chat has not shown yet, and again after 30 minutes without it (`NS.Judge.QUIET`), counted from the last time it was said. A
   row that was hidden so far, because its tag was on *hide*, is shown the next time it is said.
8. A message of yours, a friend's, the guild's or the group's is filed and never hidden, whatever the tags say.

**The seam.** The judge asks the client nothing. `NS.Judge.SetSeam{ watched, known, now }` hands it three functions: whether a
message's chat is watched, whether its sender is `"self"`, `"friend"`, `"guild"` or `"group"`, and the time. `now` has to go on
counting between sessions, because rows are saved with it. Without a seam every message passes. `known` is asked only for a
message that matched a rule or came from a muted player.

**The clean text** is a second answer, there only when the message was read now and good until the next one. A message no rule
matched comes with it, which is what the learning mode will need.

Choices the spec left open:

- A mute holds for a friend, a guild member or someone in the group too, since the player chose it. It never hides the player's
  own messages.
- A row whose tags the player changed is judged by those tags.

## Filing a row

`NS.Store.File(msg, cleaned, tags, now)` adds a message to the board. It is a repeat when the same sender has a row with at least
80% of the same words: the different words both hold, over the different words of the longer one. So a changed price in a line
of five words is a repeat, and another city in a line of four is a new offer. The closest row wins. Only the sender's 50 latest rows
are compared, so an addon that prints hundreds of different lines stays cheap.

A repeat raises the count, adds the channel and moves the time. The row then holds the newer text and price, and the tags the rules
give now, unless the player changed them (`NS.Store.SetTags`).

At most 2,000 rows are held; the one not seen for longest makes room. `NS.Store.Prune(now)` takes out what is older than
`global.keep`; the listener will call it. `NS.Store.Query` answers the rows for the board, newest first. It leaves out muted players'
rows, which return when the mute is lifted, and blocked rows unless a tag that blocks them is asked for.

## Test mode

`NS.ToggleTestMode` is the one handler behind `/cs test`, the launcher entry and the settings checkbox. It opens
the window under the test strip, and closes it again at the end if it was the one that opened it. Combat, the
stand-down or a second toggle ends it. Each change is sent as `TEST_MODE_CHANGED`. It cannot start in combat or
while a simulation runs. There are no sample messages yet.

## The simulator

`modules/Sim.lua` hosts LibKa0s-Sim-1.0 (`/cs sim`, the launcher's Sim mode, the settings checkbox). It has one
scenario, `empty`: the window opens under the sim strip. A start is refused while the addon is off, in test
mode, in combat, in an instance and in a group. Nothing is saved, and nothing can be sent: this version sends
nothing at all, and the first member that does joins the guarded set in `core/SimSetup.lua`.
