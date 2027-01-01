# Scope — Ka0s Chat Sorter

## What it does

Trade and general chat is full of the same few offers. Chat Sorter will take them out of the chat window and
list them in a window of its own, tagged by what they are, so a player looking for a summon finds one and a
player who is not never sees the ad. Which messages match, what their tags are and whether they stay in chat
are rules the player can change.

The Rules tab changes the rules and their word lists, tries them on a message, and puts them in a string to keep or give away. The Tags tab sets what chat does with each tag and
each other addon, and the Muted tab holds the players you want to hear nothing of.

This version reads the public channels, say and yell, hides what its rules match and lists it on a board: searched, filtered by
tag, side, channel and time, and sorted. It does the same with what other addons print, in every chat window, by rules of their own: errors stay in chat, and the rest leaves it. Answers to a typed command stay too. It also looks for messages that keep coming and that no rule matches, and suggests a rule for them on the Rules tab. It never makes one by itself.
A message that is mostly in Cyrillic, Chinese, Korean or Japanese letters gets the tag Other languages without a rule, and starts out of chat. It is told by its
letters, not its language, so Ukrainian counts with Russian and Spanish is never tagged. The script of the client's own language starts off.
What no rule matches stays in chat and is on the board too, under Unfiltered: the latest 1,000 messages of the chat that is read, kept as long as the ads.
The first login shows one message: where the ads went, and a button to keep them in chat.

Up to four dots on the minimap button count warnings, ads you asked to be told about, addon messages and new suggestions. An ad you asked for also shows a message on the screen.
A floating bar, a ring with the latest ad beside it, says what is new while the window is closed, and opens a list to click. There is a tag stack too, off at first. A
data source for bars such as Titan Panel says the same and opens the same list.

`/cs probe` is a check the owner runs once on each client. It writes and removes five lines of its own, and for ten minutes
counts what kind of lines arrive, never what they say or who wrote them.

## What it deliberately does not do

- **It never reads whispers**, from players or Battle.net friends. No option turns that on.
- **It never replaces the chat window's own code.** Hiding goes through the client's chat message filters, or the
  window's own way of removing a line, and no field is written on a Blizzard frame.
- **It never touches a secret value.** A 12.0 secret is not compared, joined, indexed or stored.
- **It tells no languages apart and translates nothing.** The language filter goes by four scripts, so a language in Latin letters is never tagged.
- **It never sends chat.** Nothing goes out unless the player types it. The Whisper button only opens the chat box with the name.

## Clients

Retail and WoW Forever, from one codebase and one TOC (`## Interface: 120107, 16001`). Every client
difference goes through the compat family (clients-§3).
