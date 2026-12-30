# Scope — Ka0s Chat Sorter

## What it does

Trade and general chat is full of the same few offers. Chat Sorter will take them out of the chat window and
list them in a window of its own, tagged by what they are, so a player looking for a summon finds one and a
player who is not never sees the ad. Which messages match, what their tags are and whether they stay in chat
are rules the player can change.

The scaffold (CS-SCAF) ships the shell only: an empty window, the settings, the slash commands, the launcher,
the key binding, test mode, the simulator and the diagnostics report. It hides nothing.

`/cs probe` is a check the owner runs once on each client. It writes and removes five lines of its own, and for ten minutes
counts what kind of lines arrive, never what they say or who wrote them.

## What it deliberately does not do

- **It never reads whispers**, from players or Battle.net friends. No option turns that on.
- **It never replaces the chat window's own code.** Hiding will go through the client's chat message filters,
  and no field is written on a Blizzard frame.
- **It never touches a secret value.** A 12.0 secret is not compared, joined, indexed or stored.
- **It never sends chat.** Nothing goes out unless the player types it.

## Clients

Retail and WoW Forever, from one codebase and one TOC (`## Interface: 120107, 16001`). Every client
difference goes through the compat family (clients-§3).
