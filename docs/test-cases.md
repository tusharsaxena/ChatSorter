# Test Cases

The full inventory of every headless test case in this repo, grouped by the suite file it
lives in. The `## Totals` table below counts the cases that run: its **Total** is the
authoritative pass count, and the README test badge and any count quoted in the docs must equal
it. A declared skip is listed by name in its group and counted on the `Skipped` row, never in
Total.

**Generated — do not hand-edit.** Regenerate with `lua tests/run.lua --list > docs/test-cases.md`.

### test_loadorder.lua (7)

- loadorder: the runner loads exactly the TOC's files and the library XML's files
- loadorder: docs/testing.md lists every suite of the addon's own
- loadorder: FONT_MONO resolved from the Media seam, not the fallback (MediaSetup before Constants)
- loadorder: NS.Print is reclaimed from AceConsole and is the same object as NS.Util.print
- toc: the dual-client shape (toc-file-§3): one Interface line with both numbers, no load gating
- clients: the client is read in core/Compat.lua alone (clients-§3)
- loadorder: the one MakeCloseButton wrapper is the only caller of the library factory

### test_schema.lua (8)

- schema: every row resolves against the defaults tree
- schema: a row may name every page the panel has, and no other
- schema: every row carries a group, a label and a desc (options-ui-§13)
- schema: the Master controls come first, with no General visibility row (options-ui-§15)
- schema: a write through the seam lands in the profile
- schema: the minimap row says SHOWN while LibDBIcon's stored key says hidden (launcher-§3)
- schema: the reset-all veto keeps the minimap row and every profile row out of the walk
- schema: Reset all settings refuses in combat on the press and on the accept, through the library

### test_pages.lua (4)

- pages: the panel lists its pages in the design's order
- pages: each feature page draws its tabs, in order
- pages: General draws Master controls, Ads, Window, Skin and, last, Keybindings
- pages: the fonts of the pickers and of the skin picker wait for a quiet moment after the login

### test_testmode.lua (3)

- testmode: every turn is announced once, with the new state
- testmode: it refuses to start in combat, on one line, and stays off
- testmode: the Master-controls row reads and writes the same mode, and stores nothing

### test_locale.lua (5)

- locale: the TOC loads one enUS file, locales/enUS.lua
- locale: every enUS key is written once
- locale: the scan finds routed literals in the addon's files
- locale: enUS carries every string routed through NS.L
- locale: every enUS key is still read by the addon's files

### test_database.lua (4)

- database: the defaults stamp 0 and the runner raises it to the code's target
- database: the runner is idempotent
- database: the store is the addon's own; nothing names another addon's SavedVariables
- database: a fresh profile wears the library's per-client default skin (skinning-§2)

### test_bus.lua (3)

- bus: each message is declared once, PascalCase on the wire
- bus: the catalog is strict, so a misspelled constant raises instead of going silent
- bus: a subscriber on its own target receives a published message

### test_slash.lua (10)

- slash: every entry is a positional triple
- slash: the reserved verbs and the window's are all present, `skin` directly after `config`
- slash: the stub's one library string is pinned to the live major
- slash: on a library-absent load, /cs enable still lands through writeThrough
- slash: /cs test flips test mode
- slash: show, hide and toggle drive the window, lock and unlock the setting
- slash_both_registered: /cs and /chatsorter both reach the dispatcher
- slash_claim_wins_over_earlier: a pending /cs and an imported one both lose to ours at login
- slash_claim: it is made while the addon is off too, so /cs enable reaches it
- slash_claim: a client without the import still registers both commands

### test_compat.lua (5)

- compat: the client key matches the kit profile this run loads
- compat: ForClient reads a declaration for this client, and refuses an unknown one
- compat: the combat read answers a plain boolean, and the API's absence answers no
- compat: the guard tells a secret from a plain value
- compat: the client's language, nil when it cannot be asked

### test_compat_chat.lua (17)

- compat chat: only the newest line with a text goes, a hidden one is never touched, in one pass
- compat chat: a window that cannot remove lines answers nil
- compat chat: open windows only; not the combat log, a closed window or a whisper's
- compat chat: the owner is the first addon that is not Blizzard's and not a library
- compat chat: a stack through the game's chat handler says so, whoever else is on it
- compat chat: an addon that only passes a line on is not its owner
- compat chat: a line with a chat event never goes, and one that got a time in front does
- compat chat: a typed command is announced, talk is not, and a hidden text raises nothing
- compat chat: no stack, or a secret one, has no owner and raises nothing
- compat chat: a hook costs nothing while it is not armed, and hands on the event
- compat chat: a window that opens is told, by its docking, and a client without it says so
- compat chat: another addon's message window is found, the game's are not, a forbidden frame is passed over
- compat chat: the channels with the client's record of each, and no question about a hidden name
- compat chat: the filter calls answer whether the client has them
- compat chat: a whisper, an invite and a player's card need a name and the client's call, and say no otherwise
- compat chat: icon signs become pictures through the client, and group signs stay as typed
- compat_class_of: the class of a guid, nil for one the client does not know, hides or refuses

### test_launcher.lua (5)

- launcher: the object is the brand, the 128 px logo, registered once OnEnable runs
- launcher: the logo files are the ones the paths name (layout-§4)
- launcher: left-click opens the settings panel through the same opener as /cs config
- launcher: the menu is Enabled, Locked, Test mode, Sim mode and Show window (launcher-§2)
- launcher: each entry runs the verb's own handler and reads its state

### test_window.lua (20)

- window: Show builds a toplevel, clamped window in the layers table's strata, Escape-closable
- window: the layers table has the standard's keys, each with its one strata (frame-layering-§1)
- window: every strata and level is read from the layers table (frame-layering-§5)
- window: the title-bar marks are lock, minimize, settings, close, left to right (standalone-windows)
- window: the lock mark writes `locked` through the seam, and the lock holds the drag
- window: the lock mark shows the padlock of the lock's state, through the mark's SetArt
- window: a title-bar drag's end stores the drop point, and Reset position clears it
- window: hidden in the middle of a drag or a resize, it lets go and keeps its place
- window: a locked window does not start a drag
- window: test mode opens the window with the strip, and off takes both down
- window: combat ends test mode (preview-mode)
- window: test mode refuses to start in combat
- window: Master scale and opacity reach the window
- window: the sim strip docks under the title bar while a simulation is active, and hides after
- window: the fold collapses the body and a second toggle restores it
- window: the fold pins through NS.Compat.IsSecret, so a coordinate it rejects is never set
- window: it opens at 1160 x 600, cut to the screen at the window's scale, and the cut is never stored
- window: a resize keeps the larger stored size of the axis it did not move
- window: it never gets smaller than 900 x 460, and a smaller screen lowers the grip's bounds, never the stored size
- window: Reset position and a profile reset open at the new default size

### test_keybinds.lua (4)

- keybinds: Bindings.xml is one CLICK line in this addon's category, no header, no default
- keybinds: the bound button is plain and runs the window's one toggle handler
- keybinds: a press while stood down refuses on the toggle verb's line
- keybinds: the General page ends with the Keybindings tab over NS.BINDINGS (options-ui-§20)

### test_sim.lua (9)

- sim: the instance is the library's, its verb /cs sim
- sim: Sim mode reads the panel and ToggleSim opens and closes it
- sim: each refusal answers its own line, and none answers nil
- sim: the sample people are the library's, per client
- sim: the stand-down stops a session and closes the panel
- sim: every listed scenario has a labeled timeline
- sim: a session shows the window under the sim strip, refuses test mode, and stores nothing
- sim: combat ends a running session, and the window it opened goes with it
- sim: the seam wraps every member that is not a fact of the install

### test_skinsetup.lua (5)

- skin: this addon is a registered owner wearing its stored choice
- skin: writing the skin row applies it through the owner
- skin: the picker's preview is the test mode (skinning-§10)
- skin: /cs skin opens the library's picker
- skin: Ignore settings panel defaults to on, Ignore fonts to off (skinning-§3)

### test_perf.lua (11)

- perf: the perf window's title is the short brand
- perf: no bucket is declared without a case that reaches it
- perf: chatLine is noted for each line while a capture is on, and never while it is off
- perf: addonLine and addonBatch are noted while a capture is on, and never while it is off
- perf: boardDraw is noted for each draw while a capture is on, and never while it is off
- perf: learnStep is noted for each step while a capture is on, and never while it is off
- perf: every offline scenario is on the performance page, and every one there exists
- perf: the times a run is judged by are those on the performance page and in the register
- perf: floatDraw is noted for a draw while a capture is on, and never while it is off
- perf: brokerDraw is noted for each look at the title while a capture is on, and never while it is off
- perf: floatMotion is noted for each frame of an animation while a capture is on, and never while it is off

### test_probe.lua (17)

- probe: step 1 saves the client, the chat addons, the channels and what exists, and says what is next
- probe_missing_api_is_absent: a client with none of it still saves a whole record
- probe: a part that raises is saved as its error, and the rest still run
- probe_secret_never_stored: a secret becomes the word, wherever it sits
- probe_lines_removed_newest_only: the five lines go, the older of two equal ones last, and nothing else
- probe lines: lines another addon has put a time in front of are still found and taken out
- probe lines: a copy in another addon's window is counted at each stage
- probe seen: the answer lands on the newest run, before and after a reload
- probe lines: a stage that raises is noted and the question still comes
- probe lines: the body of a macro is not kept in a stack
- probe_no_text_or_names: a watch keeps counts, never a text or a sender, and a whisper is only private
- probe_watch_stops: ten minutes end it, and nothing is heard, filtered or registered after
- probe watch: what is counted is in the store from the first line, so a reload keeps it
- probe: turning the addon off ends every step, keeps the record and leaves nothing on
- probe: an unknown word answers the usage line, and only the newest five runs are kept
- probe: without LibKa0s it still saves
- probe: a profile reset leaves the records alone

### test_clean.lua (11)

- clean_strips_icons_colors
- clean_link_name_kept
- clean_punctuation_to_spaces
- clean_glued_opening
- clean_prices
- clean: a price with spaces, dots or a comma in it
- clean: 50s is silver where something is sold or bought
- clean_utf8_kept
- clean: a message is shown without the signs that would be empty boxes
- clean_empty
- clean_reuses_a_table

### test_script.lua (12)

- script: plain English, accents, emoji and numbers are none
- script: each of the four is told, in text alone and among English
- script: at the share it counts, just under it does not
- script: a link's name counts only with a letter of the four
- script: Han, kana and Hangul weigh double
- script: under three letters is none, a look-alike letter too
- script: a face drawn with letters of the four is no word
- script: with kana the Han is Japanese, without it Chinese
- script: one that is off counts as other letters
- script: broken bytes raise nothing
- script: a game client's own script
- script: a message with none of it leaves nothing behind

### test_regex.lua (9)

- regex_table
- regex_whole_characters
- regex_ignores_case
- regex_bad_patterns_explained
- regex_step_limit
- regex_ordinary_rules_stay_under_the_limit
- regex_knows_what_it_needs
- regex_one_pattern_many_texts
- regex_no_garbage

### test_rules.lua (33)

- text_reads
- text_round_trip
- text_errors_explained
- rules_any_and_none
- rules_regex
- rules_lists_expand
- rules_price_is_a_term
- rules_price_is_no_name_for_a_list
- rules_price_in_a_pattern
- rules_list_for_the_beginning
- rules_empty_never_matches
- rules_index_skips
- rules_no_match_no_garbage
- rules_step_limit_switches_off_after_three
- rules_regex_skips
- rules_regex_steps_per_message
- rules_edit_survives_shipped_update
- rules_reset_to_default
- rules_save_refuses
- rules_keep_nothing_they_are_handed
- rules_removed_tag_leaves_its_rules
- rules_saved_without_a_tag_get_it_back
- rules_not_in_the_profile
- rules_client_content
- rules_shipped_rules_work
- rules_shipped_ids_and_tags
- rules: an addon rule is not asked about players, nor a player rule about addons
- rules: without words it takes every line, from the addons it names or from all
- rules: a phrase that an addon rule leaves out stands within one part of the line
- rules: a phrase with punctuation of its own is left out of an addon rule as it was typed
- rules: an addon rule keeps its addons, and neither a side nor channels
- rules: a line an addon printed is taken apart once, however many phrases are left out
- rules: a pattern that is too slow for addon lines is switched off as well

### test_side.lua (15)

- side_table: items and services
- side_table: groups
- side_table: guilds
- side: a class somebody looks for is wanted for a group when the ad names where it goes
- side: who asks who sells wants something, and an ad with no opening word goes by what else it says
- side_both_is_none
- side: the opening words are two lists the player can change
- side: the row has it, and a repeat takes the newest one
- side_old_row_loads
- side_rule_condition
- side_text_round_trip
- side: export and import keep a rule's side
- side_old_string_imports
- goods_replaces_selling_and_buying
- side: the shipped rules file both sides of a kind under its tag

### test_defaults.lua (7)

- defaults_forever_table
- defaults_talk_with_and_without_an_apostrophe
- defaults_no_rule_is_a_pattern
- defaults_opening_word_is_never_lost
- defaults_retail_table
- defaults_no_cross_client_content
- defaults: the rules for addon lines know the errors NS.Notify.LooksLikeError knows, and say what chat does

### test_chatlog_tools.lua (26)

- chatlog: no line but a public channel's comes out
- chatlog: every player is a number, where they speak and where they are named
- chatlog: a custom channel is read only when it is named
- chatlog: a numbered copy of a game's channel is that channel, and a name that only looks like one is not
- chatlog: a raid icon stays one, though somebody has its name
- chatlog: a channel that is dropped is told by its players too, in every form of line
- chatlog: a name is found beside any mark, and when it opens like an ad
- chatlog: an invite to somebody's server is taken out, however it is written
- chatlog: a short name cannot be read back from its fingerprint
- chatlog: no extract goes in a repo or beside the log, and nothing is left behind there
- chatlog: a folder that git cannot tell about is refused
- chatlog: a folder with somebody's own files is refused, and nothing in it is touched
- chatlog: a second run takes the place of the first in the same folder
- chatlog: an error says where, never what was read
- chatlog: clearing takes a run's files and leaves a stranger's
- chatlog: neither a player nor a wording is in both parts, and the parts stay the same
- chatlog: the shares are those of the shipped rules
- chatlog: the addon the command loads has the rules of the client asked for
- chatlog: the judges' word counts when both say a tag is wrong
- chatlog: judges who reject different tags do not agree, and only the rule behind a wrong tag is named
- chatlog: the judges get every wording that changed, and not what the rules said
- chatlog: before, the judges' sample and the score, one after the other
- chatlog: the leak check passes made-up lines and what the repo had already
- chatlog: the leak check finds a sentence, a broken one, a name, a message, a note, and what a later commit took out
- chatlog: the leak check lets through what stands in the allow list, and no comment of it
- chatlog: the leak check reads what is staged, and is never clean when it cannot look

### test_store.lua (32)

- store_merges_80_percent
- store: a long ad worded anew is a repeat, a short one with another word is not
- store_new_offer_new_row
- store_compares_the_latest_of_a_sender
- store: an addon's line repeats only what is written the same, however far back
- store: an addon that never says the same twice pushes out its own oldest lines, not the players' ads
- store_lines_without_a_word
- store_prunes_one_hour
- store_this_session_only
- store_cap_2000_oldest_first
- store_per_realm_and_faction
- store_change_tags_stays_with_the_row
- store_query_filters
- store: an addon is found by its name, whatever signs are in it
- store: a query counts what each tag would show beside what it answers
- store_mutes
- store_drops_a_tag_on_every_realm
- store: every change of what the board shows is announced, with the row it is about
- store: a group call that asks for somebody else is a new row
- store: an ad that is too old to be kept is no repeat, though nothing has taken it out yet
- store: a row that goes for a new one is told of as well
- store: at most 500 rows of the tag alone, and no ad goes for them
- store: with the tag Other languages removed, no ad goes for the rows it had
- store: when more than one row goes for a new one, each is told of
- store: a row that goes for one in another script is told of
- store: how many ads there are of each script
- store: a message without a tag is under Unfiltered alone, and takes no tag from an ad it is like
- store: a message that gets its tag when it is said again moves from Unfiltered to the tag
- store: of the messages without a tag one that was said again is not the oldest any more
- store: an ad that lost its tag takes its place by age among the messages without one
- store: a player's talk does not come between an ad and its repeat
- store: messages without a tag have room of their own, and the oldest of them goes

### test_judge.lua (24)

- judge_block_always_wins
- judge_most_visible_wins
- judge_no_tags_not_filed
- judge_passes_before_it_is_wired
- judge_secret_untouched
- judge_friends_guild_group_self_never_hidden
- judge_muted_not_filed_counted
- judge_show_once_after_30_min
- judge_show_once_needs_to_have_been_shown
- judge_remembered_by_line
- judge_uses_the_players_tags_for_a_row
- judge_no_match_no_garbage
- judge: a message in another script gets the tag and is blocked
- judge: with a rule's tag as well it has both, and block wins
- judge: a friend's, a guild member's and the player's own stay in chat
- judge: a muted player is muted first
- judge: with the tag removed or every script off nothing is read
- judge: a hidden value is never read
- judge: what another addon prints is not looked at
- judge: an error stays in chat and has both tags
- judge: a line no rule matches is left alone and not filed
- judge: a tag on block wins over an addon set to show, and show wins over hide
- judge: a hidden value of an addon's line is never read
- judge: a player's message is asked of no addon rule

### test_listen.lua (24)

- listen_one_line_many_frames
- listen_channel_only_in_second_window
- listen_no_frame_still_filed
- listen: a line only a chat window hears of, with no event before it, is judged too
- listen: a line the client gives no id is counted once for each time it is said
- listen_hidden_value_untouched
- listen_no_whisper_events
- listen_custom_channel_by_name
- listen: the game's own channels go by their id, else by their English name; others are left alone
- listen_defaults_match_D5
- listen: switching a kind of chat on or off registers or drops it
- listen: another profile's choice of chat takes hold at once
- listen: yourself, friends, guild and group are filed and never hidden
- listen: an answer hidden from addons counts as a friend's
- listen_disabled_removes_filter
- listen: an addon that starts out disabled reads nothing
- listen_pause_files_but_shows
- listen: what chat showed during a pause counts as shown
- listen: a mute holds during a pause
- listen_error_shows_message
- listen: old rows go at a quiet moment after the login and on a slow timer, and never in combat
- listen: what waits for a quiet moment is done though the addon was off when it came
- listen: a client without chat filters is still read, and the report says nothing can be hidden
- listen: a message no rule matches makes little garbage

### test_learn.lua (48)

- learn_same_ad_four_times
- learn: the same ad counts only within its hour, and only from one sender
- learn_phrase_needs_three_senders
- learn: four messages of a kind are not enough, the fifth is, and a day later they are forgotten
- learn: a phrase of several words is found, and the longest of equals is offered once
- learn_ignores_matched
- learn: what a new rule matches is dropped, with the suggestion about it
- learn_ignores_private_chat
- learn: a hidden line is not counted
- learn: a line shown in several windows counts once, with or without an id
- learn_ignores_friends_guild_group_self
- learn_plain_talk_not_suggested
- learn: talk repeated a few times by the same people is still talk, and is warned about
- learn_single_word_needs_opening
- learn_joins_spellings
- learn: a letter changed in one word of a phrase is another spelling of the phrase
- learn_warns_ordinary_chat
- learn_side_of_a_suggestion
- learn: asking for a side makes no ad of ordinary talk
- learn: the ad of one player still goes for the phrase many use when the side took its opening word
- learn_tag_guess
- learn_not_now_returns_when_grown
- learn_never_stays_away
- learn_accept_makes_player_rule
- learn: accepting an edited rule saves the edit, and a bad one keeps the suggestion
- learn_caps_hold
- learn_saves_no_names
- learn: each word of a two-word name is a name
- learn: a name inside a longer word takes the whole word out, and a rule for that word still ends the suggestion
- learn: phrase counts and suggestions outlast the session, the people do not
- learn: old suggestions go with the ads, at login and once a minute
- learn: what is too old to be kept is not suggested anew, until it is said again
- learn: with ads kept for this session only, suggestions are not saved
- learn: a changed time to keep ads holds for the open suggestions at once
- learn: during a demo the time to keep ads is about the player's own suggestions
- learn_off_clears
- learn_limits_from_settings
- learn_limit_change_applies_to_counts
- learn: a changed limit, or one taken off the never list, starts a search although nothing new was said
- learn: a limit changed while a search waits is used by the next one
- learn_players_never_above_messages
- learn: the search stops when its time is up and finds the same in small steps
- learn: the search runs from a timer once a minute, never in combat, and stops with the addon
- learn: a slow pattern is not blamed again when held messages are looked at again
- learn: what the filter takes is not learned, and what was held or suggested goes
- learn: a change of the filter's settings, or its tag put back, is looked at within the minute
- learn: after a login a suggestion the filter covers goes by its examples
- learn: an addon rule covers no player's message

### test_addon_lines.lua (41)

- addons_hidden_as_shipped
- addons: with hiding switched off a line is traced and filed, and stays in chat
- addons: the line goes on the next frame, never inside the hook
- addons_player_lines_never_claimed
- addons_game_handler_on_stack_kept
- addons_blames_first_addon_folder
- addons_skips_shared_libraries
- addons_command_reply_kept_two_seconds
- addons: a macro's slash command counts as one
- addons_own_lines_kept
- addons_newest_identical_only
- addons_secret_kept
- addons_burst_one_pass
- addons: a burst that takes too long is filed over several frames and still goes in one pass
- addons: of a burst longer than an addon's room on the board, what has no row any more stays in chat
- addons: past the most that may wait, a line stays in chat and is counted
- addons_per_addon_show
- addons: the Addons tag's own setting counts too, and without the tag nothing is filed
- addons: a pause shows the lines and still files them
- addons: a line printed into two windows goes from both and counts once; one printed twice counts twice
- addons: a line another addon stamped before or after our hook is found as it is stored
- addons: a closed window or a whisper's is never hooked, nor heard once it becomes one
- addons_window_opened_later
- addons: a window the client brings back from its own settings is heard as well
- addons_window_reopened_hooked_once
- addons: a window opened while the addon is off is hooked when it is on again
- addons: lines that differ in one word or number each have a row, so nothing leaves chat unread
- addons: a line too long to be filed whole stays in chat, and is filed cut short, never inside a link, a letter or a color
- addons: an error leaves the line in chat and is reported once
- addons: while the addon is off a line costs one question, and what waited stays
- addons: a client that lacks the calls is left alone
- addons: looking for errors is part of a frame's time as well
- addons: a row looks like an error when what it shows does
- judge: an answer to a command is asked of no rule
- addons: an error stays in chat, is filed and still warns
- addons: a rule that blocks takes a line out although its addon is set to show, and one that finds nothing files nothing
- addons: a thousand lines at once stay within a step's time a frame
- addons: a line between this addon's load and the login is filed at the login, and goes
- addons: what chat held before this addon loaded goes when it begins with a loaded addon's name
- addons: what chat held before stays when it is chat, the game's, or nobody's by name
- addons: nothing is heard early while the addon is disabled

### test_board.lua (25)

- board_all_first_and_default
- board_one_tag_at_a_time
- board: what no rule took is under Unfiltered, below All, and not in All
- board: with only talk on it, All says that there are no ads yet
- board_side_filter_and_counts
- board: a tag's chip is never wider than its place
- board_count_column_plain
- board_search
- board_sort
- board_old_rows_dimmed
- board_blocked_only_when_tag_selected
- board_old_compact_setting
- board: a narrow table gives up its tags, then the side, before the message
- board_mouse_over_holds_list
- board_addon_rows_no_whisper
- board_better_who_only_if_api
- board_change_tags_sticks_to_repeats
- board: a new tag from Change tags is made and put on the row
- board: the message box is as high as its text from the first look on
- board: a link in the message shows its tooltip and does what it does in chat
- board: a muted player's ads go, and a line says so
- board: a closed or folded window draws nothing, and catches up when it opens
- board: many messages in a moment are one draw, and scrolling makes nothing new
- board: in a simulation nothing is sent and nobody is invited
- board: a player's name is in the color of their class, here, on the Muted tab, in a notification and in what is printed

### test_rules_tab.lua (46)

- edit_builder_text_same_rule
- edit_side
- edit_bad_text_keeps_last_good
- edit: what was changed beside a pattern stays, and stays unsaved, when the words come back
- edit_words_into_a_pattern
- edit_numbers_into_a_pattern
- edit_when_words_make_no_pattern
- edit_new_rule
- edit_keeps_a_lost_tag
- edit_shipped_rule_and_back
- rules_question_keeps_what_it_was_asked_about
- rules_a_word_that_was_not_added_stays_behind
- rules_try_leaves_the_page_of_a_removed_rule
- rules_a_list_is_known_however_it_is_typed
- rules_price_stands_among_the_lists
- rules_a_list_cannot_be_called_price
- rules_import_says_what_it_leaves_out
- rules_a_list_for_the_beginning_says_so
- rules_throw_away_says_what_it_does
- rules_words_are_measured_again_after_a_change_of_looks
- edit_word_lists
- edit_suggestion_is_saved_by_its_owner
- tester_from_board_row
- rules tab: look at says whose lines, and changes the sentence
- rules tab: changed to addons the side and channels go, and undo brings them back
- rules tab: addons are picked, taken off, and one not installed stays
- rules tab: the mark in the list gives way to a state
- rules tab: changed to players without words it says why it cannot be saved
- rules tab: the tester answers for an addon's line
- rules tab: text that cannot be read outlasts a change of whose lines, in another view as well
- rules tab: an addon's line is never answered from the players' rules
- board: make a rule from an addon's line
- rules tab: text and regex for an addon rule
- rules_tab_says_a_rule_was_stopped
- rules_tab_shares
- rules_line_square_switches
- rules_square_of_a_draft_whose_tag_was_removed
- rules_square_of_a_draft_whose_tag_came_back
- rules_more_reaches_everything
- rules_save_only_when_changed
- rules_try_answers_for_this_rule
- rules_try_a_slow_pattern
- rules_sentence_takes_the_height_it_needs
- rules_tab_without_the_library
- rules: a new tag from the rule's menu is made at once and ticked
- rules: a tag named after another rule was opened is made and given to neither

### test_tester.lua (8)

- tester_explains
- tester_uses_the_edited_rule
- tester_draft_whose_tag_was_removed
- tester_says_where_a_rule_counts
- tester_says_when_a_pattern_took_too_long
- tester: it says when the filter catches a message
- tester: an addon rule is tried with the addon rules, as the first addon it names
- tester: an addon set to show counts as one more tag set to show

### test_share.lua (28)

- share_round_trip
- share_keeps_what_is_there
- share_two_of_one_name
- share_drops_the_drafts_it_changes
- share_own_rule_named_like_a_shipped_one
- share_only_what_was_changed
- share_shows_changes_first
- share_puts_back_what_was_removed
- share_rule_whose_tag_was_removed
- share_chat_setting_of_a_tag_put_back
- share_whatever_can_be_saved_can_be_read
- share_more_than_a_string_holds
- share_is_taken_over_as_one_change
- share_all_or_nothing
- rules_together
- share_too_costly_for_one_string
- share_price_needs_no_list
- share_a_list_called_price_is_left_out
- share_counts_every_word_of_a_list
- share_counts_what_is_here_already
- share_a_great_many_rules
- share_leaves_out_rules_of_the_other_client
- share_bad_string_changes_nothing
- share_checks_everything
- share_chat_settings_optional
- share: source and addons go out and come back
- share: a rule for addons and one for players may have the same name
- share: a source or addons that are none are refused

### test_tags_tab.lua (25)

- tags_setting_per_profile
- tags_delete_cleans_up
- tags_switching_a_held_rule
- tags_reorder
- tags_new_and_changed
- tags_name_is_stored_on_enter_or_save_alone
- tags_unsaved_name_stays_with_its_tag
- tags_name_with_a_bar
- addons_list_toggle
- tags: the Addons tag names the rules that give it, like any other
- tags: a tag that only rules for other addons give has a gray alert, which says why
- tags: a tag of an addon rule that a player's ad has as well keeps its alert switch
- tags: the filter gives its tag to players, whatever rules there are for it
- tags: the third view lists four scripts with a switch and a number
- tags: a switch and the share are saved for the profile and work on the next message
- tags: with the tag removed the view says the check is off
- tags: the tag's pane says what gives it
- tags: removing the filter's tag says that the filter goes with it, before and after
- tags: in test mode the languages view shows and changes the made-up world's settings only
- tags_tab_draws_by_itself
- mute_session_and_always
- mute_note_goes_when_it_no_longer_fits
- mute_undo
- mute_from_another_realm
- tags_and_muted_without_the_library

### test_suggest.lua (13)

- rules_suggestion_line_only_when_any
- suggest_card
- suggest_add_rule
- suggest_edit_first_not_saved
- suggest_edit_first_without_the_new_tag
- suggest_edit_first_outlives_the_suggestion
- suggest_never_list_undo
- suggest_not_now
- suggest_empty_state
- suggest_warns_ordinary_chat
- suggest_holds_still_under_the_mouse
- suggest_draws_nothing_while_closed
- suggest_without_the_library

### test_notify.lua (29)

- notify_counts_by_kind
- notify: while hiding is off, an addon's error is a warning and its other lines are nothing
- notify: what looks like an error
- notify: a rule can have an alert, on this profile, and a blocked ad alerts only through what blocks it
- notify: my own ads and muted players never alert
- notify: a player who is muted is off the list
- notify_seen_clears_dot
- notify_four_dots
- notify_kind_off
- notify: a kind switched off while something else is on is empty when the player's own is back
- notify_wanted_once_per_30_min
- notify_toast_waits_for_combat
- notify: the toast goes when its player is muted, and the next one comes
- notify: the toast's words, buttons and sound
- notify_dots_follow_hidden_button
- notify: the button itself is not touched
- notify_menu_and_slash_open_list
- notify: the list, group by group, and where its lines lead
- notify: a line that said how many more there are takes a click again when it is an entry's
- notify: a blocked ad and one under other filters are found from the list
- notify: the list goes at a press outside it, not at one on it
- notify: a new suggestion raises, any other change does not, and its line opens the page
- notify: the broker shows the total, and its tooltip the kinds
- notify: off, nothing is raised or shown, and on again what there was is back
- notify: another profile has its own switches
- notify: without the library nothing shows and nothing raises
- notify: addon messages are seen on the board, as new ads are
- notify: a board opened on one tag leaves the addon messages new, and listing them is seeing them
- notify: test mode's addon messages stay new with its board open

### test_float.lua (59)

- float: the ring and the ticker are on as it comes, and each goes by its own switch
- float: nothing is built or drawn in the frame of the login, of a loading screen or of the end of combat
- float: the first login's skin picker, which shows made-up ads, does not build them in that frame either
- float: turned off before the next frame, nothing waits and nothing comes
- float: hidden in an instance and, when asked, in combat, and shown there otherwise
- float: none is protected, and none is made from a template that is
- float: off, and with the addon off, nothing is on the screen and nothing waits
- float: each new ad counts once, under each of its tags, and what is no ad does not
- float: a muted player's ads, a tag that is taken off and a tag that does not count go out of it
- float: what is new is seen once the board opens, by any way, and not with another tab
- float: a burst is one draw, and with none of them on the screen there is none
- float: an ad that is said again and is blocked now goes out of all three
- float: an ad that is said again with other tags counts under those
- float: a tag's new chat setting, color or name is on all three soon after
- float: what the player picks on the open board is seen, and no more than that
- float: another profile's tags that count and chat settings hold for what is there already
- float: the ring has a part for each new ad up to sixteen, a tag's side by side, and a number
- float: the rim is what is new
- float: past sixteen each tag has its share and at least one
- float: with more tags than parts the busiest have them
- float: the rim is empty once the board was open, and the ticker keeps the ad
- float: a wave goes out for a new ad, not for one said again, not in combat, not when switched off
- float: each plays what is picked for it, also once when it is picked, and nothing in combat
- float: an animation takes the time, the times and the strength that are set, and leaves its texture as it was
- float: a message the client hides is never read, and breaks nothing
- float: the ticker shows the latest ad, for as long as is set, and never a whisper
- float: a click on the ticker opens the board on that ad, and closes the board when it is open
- float: alone, a long name gives way to the ad down to 50
- float: joined there is one funnel, one number and one place
- float: joined the ad has the first line, the name and tag the second
- float: with no ad, or past the hold time, only the ring is there
- float: off and on again, the first ad brings the line out
- float: test mode's ad stays on the line past the hold time
- float: joined the ring's settings hold, and apart the ticker's own return, place included
- float: with one of them off the other stands alone
- float: at the right edge the line grows to the left
- float: the line goes to the side that is picked, and to the other where there is no room
- float: the stack grows up from its head, which stays where it is
- float: the ticker's ad opens beside it, whole, and goes with the mouse, a click and a drag
- float: drag, right click and fade work on the line
- float: joined while the ticker is dragged, it is let go where it is
- float: a click on the line opens its ad
- float: joined in combat nothing moves by itself
- float: the stack lists the tags with something new, in the order that is set, as many as are set
- float: a click on a tag opens the board on it, and only its ads are seen; on the head, all of them
- float: the alert dots are the notifications', and open the list
- float: a click on an alert dot leaves the notification list open alone
- float: a right click opens the minimap button's menu, from which each can be turned off
- float: a drag is saved for the profile, from the nearest corner, and a locked one does not move
- float: they stay on the screen, and another profile has its own
- float: quiet for a while they fade, and an ad or the mouse brings them back
- float: the funnel is the library's, in whole pixels and never more than it has
- float: in every skin the funnel stands out from its ground, and follows a change of skin at once
- float: an accent too close to the ground gives way to the text color
- float: test mode fills them with made-up ads that count as new, says so, and leaves no trace
- float: a demo shows them in an instance too, but not one that is off
- float: a real ad during test mode counts on the player's own board, and moves nothing
- float: /cs float turns one on or off, and says how they are
- float: a real ad that is blocked now, said during test mode, is gone from the player's own count after it

### test_fresh_list.lua (21)

- list: chips busiest first, then the latest ads with who and when
- list: the name and the tag share the line, and only a name too long for it is cut
- list: the title, the tags and the hint stand on the skin's own bands, and on a line where it has none
- list: plain talk is not on it and does not count as new
- list: a chip opens the board on its tag and clears that number only
- list: an ad opens the board at that ad
- list: it stays while the mouse crosses, and closes 0.3 s after
- list: under the mouse the lines and the chips keep their places, and what went leaves its own empty
- list: it does not go over from one board to another
- list: it stays while the mouse is on an alert dot of the ring
- list: the ring stays lit while it is open
- list: an ad that went while it is open is dropped, and a click on it raises nothing
- list: ten ads to start, and as many as are set
- list: nothing new, no chips
- list: the line under it names only what can be clicked
- list: closed by the stand-down, and no timer is left
- list: with peek at none the ring opens none
- list: a click on the ring or a drag of it closes the list
- list: one frame for all, and only the one it is open on can close it
- list: it opens where there is room, toward the middle for a bar
- list: who said it is in the color of their class, on the list, the ticker, its card and in the broker's title

### test_broker.lua (18)

- broker: one data source beside the launcher, not given to LibDBIcon
- broker: the count is what is new, with every floating button off
- broker: the latest ad, with who said it and how many are new
- broker: addon messages stand for a tag, and go once the board was open
- broker: the tags, busiest first, as many as are set
- broker: letters are cut whole, Cyrillic too, and codes do not leak
- broker: alerts in their colors, only those with something new
- broker: written only when it changes, and a burst is one draw
- broker: left, shift and right click
- broker: the list by what is set
- broker: its list opens beside the notification list too
- broker: off with the addon and back
- broker: ads that left the board while the addon was off are not counted once it is back
- broker: off at the login it says so
- broker: no library, no error
- broker: test mode's ads and none of them after
- broker: another profile has a title of its own, and a change of skin colors it
- broker: a menu at the pointer goes at a press outside it, not at one on it

### test_settings.lua (31)

- settings_every_row_applies
- settings: every row's default is the defaults tree's, also where the row reads for itself
- settings: a tooltip says its default, and first of all when a setting is shared by every profile
- settings: a tooltip's default has its unit, as the label has
- settings: each page says which of its settings go with the profile and which are for the whole account
- settings: the limits of learning stay in their ranges, on /cs set too
- settings: there are never more players than messages, whichever is changed
- settings: with learning off its limits are gray
- settings: joined, what the ring decides is gray on the ticker's tab, which says so
- settings: joined from elsewhere, the open Ticker tab trades its button for the sentence, and back
- settings: a shorter time takes out the old ads at once, and this session only saves none, of any realm
- settings: a channel added by name does the opposite of the others, until it is switched or removed
- settings: the box for a channel's name is a plain one, says why it refuses, and waits for the end of a fight
- settings: the channels you are in are listed, read from the start, and one can be left out
- settings: a name that is none is not added, and a name twice changes nothing
- settings: Defaults on the Chat page asks first, and then puts all of it back
- settings: Tags that count leaves out a tag that only rules for other addons give, and says so
- settings: someone known in two ways stays in chat while either is ticked, and you always do
- settings: what is said in guild chat follows the guild's tick
- profile_switch_keeps_rules
- profile_reset_keeps_rules
- settings: /cs pause stops hiding and starts it again, and says so
- settings: the board's footer says so while hiding is paused
- settings: /cs learn turns learning off and clears it, and on again
- settings: /cs mute mutes a player for good, and without a name says how
- settings: /cs mute mutes for good whatever is picked on the Muted tab, which mutes as it is picked
- settings: /cs try opens the tester on a message, and without one says how
- settings: the Ads tab's buttons lead to the window's tabs
- settings: the suggestions' footer names a channel that is read by itself
- settings: the script of the client's own language starts off, the others on
- settings: the filter's five are no controls of the Chat page, and an open window follows them

### test_chat_menu.lua (22)

- context_menu_order
- context: a client without the menu call goes without the entries
- context_filter_opens_draft
- context: a message no rule knows opens a rule without a tag, which says that it needs one
- context_rule_matches_its_message
- context: the words are the telling ones
- context_no_names
- context_no_names: all of the name after whisper and the like
- context_no_names: all of the name in a line an addon printed
- context_no_names: a first name or a surname alone
- context: a link after whisper is no name
- context: part of a speaker's name keeps its meaning in the lists and in an item's name
- context: a name that is not in the message is read once and no more
- context_whisper_never_read
- context_mute_prefills
- context_unmute
- context_only_in_chat
- context_keeps_open_draft
- context_hidden_line
- context: a rule kept to some channels catches it only when it was said there
- context_off
- context: test mode ends first, as the message is from the player's own chat

### test_first_run.lua (9)

- first_run_once
- first_run_keep_in_chat
- first_run: closing it is an answer too
- first_run: hidden with the whole interface it has not been answered
- first_run: it waits for the skin picker
- first_run: combat and an instance take it down, and it comes back
- first_run: turning the addon off takes it down, and on again brings it back
- first_run: a player who paused hiding before knows already
- first_run: without the library it is a line in chat, once

### test_demo.lua (25)

- demo: test_mode_never_saved: what is changed in test mode is gone with it, and the player's own board is back
- demo: combat, the stand-down and Reset all settings end it the same way
- demo: real chat goes on during test mode: hidden, filed and learned from for real, and not on the made-up board
- demo: what another addon prints during test mode is filed for real too
- demo: an unsaved rule and the search stay the player's, and those of test mode go with it
- demo: a question that is still open when test mode ends is taken back
- demo: learning switched off in test mode is switched off for real, as every setting is
- demo: nobody made up is whispered, invited or looked up, and one line says so
- demo: a toast of test mode says so, and a real one that comes during it does not
- demo: a toast of test mode does not outlive it
- demo: /cs mute in test mode says that it does not last
- demo: the diagnostics report is about the player's own board
- demo: test mode shows every kind of row there is
- demo: test mode shows what the Rules tab can say
- demo: test mode shows offers, wanted ads and some with neither
- demo: the made-up ads have the tags the shipped rules give them, so Test on the board agrees
- demo: the people are the library's, and without it nobody has a name
- demo: the tab that was open is back, and a tag's name that is half typed stays in its own world
- demo: an error in the player's own world comes through, and the demo is on again after it
- demo: sim_uses_real_path: made-up lines go through the listener, the rules and the board
- demo: the simulator produces a suggestion, from messages no rule matches
- demo: sim_leaves_no_rows: however it ends, everything is as it was
- demo: a real friend's or stranger's line during the simulation is judged as ever
- demo: the simulator can be started again, and test mode after it
- demo: test mode has an ad in another script, which the filter catches

### test_surface_parity.lua (11)

- parity: the Core stub publishes every NS member core/CoreSetup.lua publishes live
- parity: the DebugLog stub carries the whole live surface
- parity: the Options stub carries every helper the degraded build can reach
- parity: the Slash stub carries every dispatcher member the addon calls
- parity: the Launcher stub carries the whole live surface
- parity: the Lifecycle stub carries the whole live surface
- parity: the Bus stub carries the library's whole surface
- parity: the Schema stub carries the library's lib-level surface, and its instance a live one's
- parity: the Perf, Widgets and Sim stubs carry every member the addon reaches
- parity: the degraded load completes: options, slash, launcher, window and test mode answer
- parity: the Toast stub carries a live toast's surface

### test_vendor_sync.lua (3)

- libs/LibKa0s is the LibKa0s release CLAUDE.md says this addon bundles
- tests/_kit is the test kit that shipped with that release
- the automated-test runner is recorded executable (100755)

### test_disabled.lua (11)

- disabled 1: the enabled addon registers something to stand down from
- disabled 2-3: writing `enabled` through the seam leaves NOTHING registered
- disabled 4: no timer is left armed
- disabled 4b: a raising stand-down step still leaves nothing registered or armed
- disabled 5: every frame that was on screen is hidden, and Show refuses
- disabled 6: firing every baseline event writes nothing, says nothing, shows nothing
- disabled 7: every live verb answers, and each feature verb refuses on one line
- disabled 7b: under the perf hold alone every feature verb refuses on the capture line and writes nothing
- disabled 8: the launcher's clicks and the key binding while disabled
- disabled 9: re-enabling restores the registration set from current state
- disabled 10: releasing ONE hold does not resurrect an addon the other holds down

### test_diagnostics.lua (6)

- diagnostics: the console's title is the short brand, the report's markers the full one
- diagnostics: the report carries this addon's sections and raises in none
- diagnostics: docs/debug.md lists every section, in the report's order
- diagnostics: the window's opening, a tab and the fold are timed, and the report says how long they took
- diagnostics: stood down, the state section says so and reads nothing else
- diagnostics: the integrations section names the client and the launcher

### test_diagnostics_contract.lua (9)

- diagnostics contract: both forms run the report
- diagnostics contract: the debug word is matched in any case
- diagnostics contract: both markers carry the brand and the end counts the report
- diagnostics contract: the report appends after what the console already holds
- diagnostics contract: the report lands with logging off and turns it on for the session
- diagnostics contract: an addon that opts out lands the report and leaves logging off (skipped: this addon keeps the default (Kit.diagnostics.enablesLogging is not false), so its report turns logging on; the case above holds it)
- diagnostics contract: with logging already on, the report writes no second enable line
- diagnostics contract: both forms run while the addon is disabled
- diagnostics contract: no other name runs the report

### test_eol.lua (2)

- eol: every tracked file carries the terminator .gitattributes declares for it
- eol: .gitattributes is line-endings-§5's canonical body for this repo kind

### test_prose.lua (16)

- prose: no authored file carries a British spelling from localization-§5's published list
- prose: the gate carries localization-§5's two lists whole, and nothing of its own
- prose self-test: the carve-out suppresses the named generated folder, and only it
- prose self-test: a path the carve-out does not name is not covered by one that looks like it
- prose self-test: a carve-out that is not a set of path strings is a failure, not a silence
- prose self-test: a TOC's file lines are read as paths, and its directives and comments are not
- prose self-test: a .pkgmeta's ignore block is read, and the keys around it are not
- prose self-test: an ignore entry covers a path exactly, by folder, and by wildcard
- prose self-test: the carve-out admits a generated dump and refuses a file the TOC loads
- prose self-test: a waiver-file exclusion meets the same two refusals as the carve-out
- prose self-test: each list is refused on the matching rule its own scan uses
- prose self-test: the scan and the refusals read the added exclusions through one reader
- prose self-test: a narrowing is refused by what it suppresses, not by how it is written
- prose self-test: the disclosure names what each entry suppressed, and says when it is bounded
- prose self-test: the seed-research, test-sim and settings-rework bundles are skipped, docs/testing.md is not
- prose self-test: a malformed waived is a failure, not a silence

### test_layout_cap.lua (13)

- layoutcap: every authored file over the 1500-line cap is named in the census
- layoutcap: no census row outlives the breach it records
- layoutcap: every over-cap census row carries one of layout-§1's three terminal states
- layoutcap: the census and the exempt set agree about which paths were exempted
- layoutcap: an empty census is written as a result rather than left standing empty
- layoutcap self-test: the parser reads the census nested under the register, and stops there
- layoutcap self-test: a census outside its register, or at the wrong level, is not read
- layoutcap self-test: an over-cap file missing from the census is reported, and an exempt one is not
- layoutcap self-test: a census row that outlives its breach is reported
- layoutcap self-test: an over-cap row that names no terminal state is reported
- layoutcap self-test: the census and the exempt set are held to naming the same paths
- layoutcap self-test: a census that states nothing is told apart from one that states none
- layoutcap self-test: the exempt set takes folders as well as paths

### test_lizard_sighted.lua (9)

- lizard sighted: every hazard lizard loses a function over is neutralized
- lizard sighted: fields, strings, comments and look-alike names come through unchanged
- lizard sighted: a method definition is rewritten to its dot form with self
- lizard sighted: no line is added or removed, CRLF included
- lizard sighted: a multi-line loop header keeps its line count
- lizard sighted: countFunctions counts the keyword, not strings, comments or longer names
- lizard sighted: listedCounts reads the per-file table, once per file
- lizard sighted: parity names every file whose counts differ, and only those
- lizard sighted: lizard lists every function of a hazard fixture once it is sanitized

### test_skin_values.lua (3)

- skin values: every host row carries its file, substring, why and a cause id or kit row category
- skin values: no typed value outside the kit's categories and the host's rows
- skin values: the check is falsifiable, a planted value of each shape is reported

### test_skin_switch.lua (20)

- skin switch: the check is falsifiable, a surface that redraws a literal is reported
- skin switch: the check is falsifiable, a bar whose texture never moves is reported
- skin switch: the Chat Sorter window changes
- skin switch: the Chat Sorter window changes with the Scope ignored
- skin switch: the Chat Sorter window in test mode changes
- skin switch: the Chat Sorter window in test mode changes with the Scope ignored
- skin switch: the notification list changes
- skin switch: the notification list changes with the Scope ignored
- skin switch: the floating ring changes
- skin switch: the floating ring changes with the Scope ignored
- skin switch: the ring's list changes
- skin switch: the ring's list changes with the Scope ignored
- skin switch: the ticker's ad changes
- skin switch: the ticker's ad changes with the Scope ignored
- skin switch: the floating ticker changes
- skin switch: the floating ticker changes with the Scope ignored
- skin switch: the floating tag stack changes
- skin switch: the floating tag stack changes with the Scope ignored
- skin switch: the debug console changes
- skin switch: the debug console changes with the Scope ignored

### test_client_globals.lua (3)

- client globals: no call of a global a client lacks
- client globals: every allowlist row has a reason and a finding to excuse
- client globals: the check is falsifiable, a planted bare call is flagged for both clients

### test_toc_paths.lua (2)

- toc paths: every core/modules/settings path a TOC comment names exists
- toc paths: the check is falsifiable, a planted stale path fails and a live one passes

### test_foreverdb_loads.lua (3)

- foreverdb loads: no addon code loads ForeverDB, ForeverDB_Full or ForeverDB_Locales itself
- foreverdb loads: every allowlist row has a path, a reason and a load to excuse
- foreverdb loads: the check is falsifiable, a planted load is flagged and a comment is not

## Totals

| Suite | Cases |
|-------|------:|
| test_loadorder.lua | 7 |
| test_schema.lua | 8 |
| test_pages.lua | 4 |
| test_testmode.lua | 3 |
| test_locale.lua | 5 |
| test_database.lua | 4 |
| test_bus.lua | 3 |
| test_slash.lua | 10 |
| test_compat.lua | 5 |
| test_compat_chat.lua | 17 |
| test_launcher.lua | 5 |
| test_window.lua | 20 |
| test_keybinds.lua | 4 |
| test_sim.lua | 9 |
| test_skinsetup.lua | 5 |
| test_perf.lua | 11 |
| test_probe.lua | 17 |
| test_clean.lua | 11 |
| test_script.lua | 12 |
| test_regex.lua | 9 |
| test_rules.lua | 33 |
| test_side.lua | 15 |
| test_defaults.lua | 7 |
| test_chatlog_tools.lua | 26 |
| test_store.lua | 32 |
| test_judge.lua | 24 |
| test_listen.lua | 24 |
| test_learn.lua | 48 |
| test_addon_lines.lua | 41 |
| test_board.lua | 25 |
| test_rules_tab.lua | 46 |
| test_tester.lua | 8 |
| test_share.lua | 28 |
| test_tags_tab.lua | 25 |
| test_suggest.lua | 13 |
| test_notify.lua | 29 |
| test_float.lua | 59 |
| test_fresh_list.lua | 21 |
| test_broker.lua | 18 |
| test_settings.lua | 31 |
| test_chat_menu.lua | 22 |
| test_first_run.lua | 9 |
| test_demo.lua | 25 |
| test_surface_parity.lua | 11 |
| test_vendor_sync.lua | 3 |
| test_disabled.lua | 11 |
| test_diagnostics.lua | 6 |
| test_diagnostics_contract.lua | 8 |
| test_eol.lua | 2 |
| test_prose.lua | 16 |
| test_layout_cap.lua | 13 |
| test_lizard_sighted.lua | 9 |
| test_skin_values.lua | 3 |
| test_skin_switch.lua | 20 |
| test_client_globals.lua | 3 |
| test_toc_paths.lua | 2 |
| test_foreverdb_loads.lua | 3 |
| Skipped | 1 |
| **Total** | **888** |
