# Module map — Ka0s Chat Sorter

Every non-vendored file, in TOC load order (`ChatSorter.toc`). The folder order is `libs` → `locales` →
`core` → `defaults` → `modules` → `settings` (layout-§1).

| File | Responsibility |
|---|---|
| `locales/enUS.lua` | `NS.L` and its key-on-miss fallback; every routed string |
| `core/Namespace.lua` | Version, chat prefix, `NS.Print`'s early form, the LibKa0s-missing line |
| `core/Compat.lua` | The client questions, the secret guard, the combat, instance and group reads |
| `core/CompatChat.lua` | The chat half of the compat family: the slash command import, the chat windows and their lines, the call stack, the channels, who a sender is, the filters, and what a click on the board reaches |
| `core/SimSetup.lua` | LibKa0s-Sim-1.0's seam over `NS.Compat`, the Sim mode pair, the sample people |
| `core/MediaSetup.lua` | `NS.Icon` and `NS.MediaFont` over LibKa0s-Media-1.0 |
| `core/Constants.lua` | Brand, fonts, logo paths, the minimap row's path, the layers table, the window's size, `HIDE_ADDON_LINES`, the script of each client language |
| `core/State.lua` | Session-only state: the debug flag and test mode |
| `core/EnvSetup.lua` | LibKa0s-Env-1.0: the client's metadata reads |
| `core/CoreSetup.lua` | LibKa0s-Core-1.0: the printer, the SafeRegister family, the window edge, the close button |
| `core/SkinSetup.lua` | The skin owner: the stored choice, the picker, the `skin` verb |
| `core/Bus.lua` | `NS.MSG` (strict) and the bus targets |
| `core/WidgetsSetup.lua` | LibKa0s-Widgets-1.0: the fade, the footer, the list, the search box, the save box (`MakeSaveBox`, `BindSaveBox`), the menu |
| `core/Tip.lua` | `NS.Tip`: a tooltip on a control of the window, and a chat link's own |
| `core/UI.lua` | `NS.UI`: the buttons, labels, list rows and tags the window is built from |
| `core/UIEdit.lua` | More of `NS.UI`: the edit boxes, the save box, the word strips, one of several buttons, and the pane that scrolls |
| `core/LifecycleSetup.lua` | LibKa0s-Lifecycle-1.0: the holds (`disabled`, `perf`) |
| `core/StepperSetup.lua` | LibKa0s-Stepper-1.0: `NS.NewStepper` (long work, one step a frame) and `NS.WhenIdle` (once, some seconds after the login) |
| `core/ToastSetup.lua` | LibKa0s-Toast-1.0: `NS.NewToast` and its stub |
| `core/PerfSetup.lua` | LibKa0s-Perf-1.0: `/cs perf`; the buckets `chatLine`, `addonLine`, `addonBatch`, `learnStep`, `boardDraw`, `floatDraw`, `floatMotion` and `brokerDraw` |
| `core/DebugLogSetup.lua` | LibKa0s-DebugLog-1.0: the console and `/cs diagnostics` |
| `core/ChatSorter.lua` | The AceAddon: `OnInitialize`, `OnEnable`, the stand-down and stand-up, test mode |
| `core/Database.lua` | AceDB and the migration runner (`SCHEMA_VERSION` 1) |
| `core/World.lua` | `NS.World`: the player's own board, rules and learning, and the made-up ones of test mode and the simulator beside them |
| `core/LauncherSetup.lua` | LibKa0s-Launcher-1.0: the broker object and the minimap button |
| `defaults/Profile.lua` | The defaults tree, the only place a default is written |
| `defaults/Rules_Shared.lua`, `Rules_Forever.lua`, `Rules_Retail.lua` | `NS.SHIPPED`: the shipped tags, lists and rules, for both clients and for each one; where their words come from ([data-flow.md](data-flow.md#the-shipped-rules)) |
| `modules/Clean.lua` | `NS.Clean.Text`: a chat line as lower-case text, words and a price; pure |
| `modules/Script.lua` | `NS.Script.Of`: whether enough of a message is in Cyrillic, Chinese, Korean or Japanese, and in which; pure |
| `modules/Regex.lua` | `NS.Regex.Compile` and `NS.Regex.Find`: the pattern engine of advanced rules, with its step limit; pure |
| `modules/RuleText.lua` | `NS.RuleText.Parse` and `Format`: a rule as one line of text, and back; pure |
| `modules/Rules.lua` | `NS.Rules`: the shipped tags, lists and rules with the player's changes, and which rules a cleaned message matches, or a line an addon printed |
| `modules/RuleRegex.lua` | `NS.Rules.ToRegex`: a rule of words written as a pattern; pure |
| `modules/Side.lua` | `NS.Side.Of`: whether an ad offers something or wants it; pure |
| `modules/Store.lua` | `NS.Store`: the board's rows (filing, merging, pruning, asking) and the mute list |
| `modules/Judge.lua` | `NS.Judge`: one message, or one line of an addon's, in, a verdict out; each tag's chat setting, and which tags and rules alert |
| `modules/Learn.lua` | `NS.Learn`: what no rule matched, counted; the search for suggestions, their answers and the limits |
| `modules/Listen.lua` | `NS.Listen`: the chat events and filters, which chat is watched, the channels by name, the pause, and pruning on a timer |
| `modules/AddonLines.lua` | `NS.AddonLines`: what other addons print, heard through a post-hook, filed and taken out of chat; every chat window the player has open, also one opened later |
| `modules/Tabs.lua` | `NS.Tabs`: the window's tabs, the footer's words, and the timer of a tab that shows live numbers |
| `modules/Board.lua` | `NS.Board`: what the Board tab lists and in which order, when it draws, and what can be done with an ad |
| `modules/BoardView.lua` | how the board looks: the search, the side and the filters, All and the tags, the table and the ad that is looked at |
| `modules/Tester.lua` | `NS.Tester`: which rules match a message or an addon's line, why, and what chat does with it |
| `modules/Share.lua` | `NS.Share`: rules, tags and lists as one string, reading one, and what it would change |
| `modules/RuleDraft.lua` | `NS.Draft`: the rules and lists being edited, before they are saved |
| `modules/RulesTab.lua` | `NS.RulesTab`: the Rules tab's list, what is open, and what its buttons do |
| `modules/RuleMenu.lua` | `NS.RuleMenu`: what is under *More* on the Rules tab, and the menus of a rule's tags, channels and addons |
| `modules/RuleEditor.lua` | the open rule as a sentence, as text or as a pattern, or the open list, and the tester under a rule |
| `modules/Suggest.lua` | `NS.Suggest`: the suggestions page, its answers and the never list |
| `modules/ShareView.lua` | the export and import pages |
| `modules/TagsTab.lua` | `NS.TagsTab`: the Tags tab's table, its list of other addons, and which of its three views is open |
| `modules/TagPane.lua` | the tag that is open: name (a save box, its unsaved text kept by tag), color, place, removing and putting back |
| `modules/LanguagePane.lua` | the Tags tab's Languages view: the scripts the language filter looks for, and the share of the letters it asks for |
| `modules/MutedTab.lua` | `NS.MutedTab`: the Muted tab |
| `modules/RuleFrom.lua` | `NS.RuleFrom`: a rule made from one chat message, or from one line an addon printed |
| `modules/ChatMenu.lua` | `NS.ChatMenu`: *Filter* and *Mute* in the menu of a player's name in chat |
| `modules/Notify.lua` | `NS.Notify`: what the player is told about, how much of it is new, and where each line leads |
| `modules/NotifyDots.lua` | `NS.NotifyDots`: the dots on the minimap button |
| `modules/NotifyList.lua` | `NS.NotifyList`: the notification list |
| `modules/NotifyToast.lua` | `NS.NotifyToast`: the message on the screen and its sound, and when they wait |
| `modules/Fresh.lua` | `NS.Fresh`: what is new since the board was last open: the count, each tag's, the latest ads and their plain words |
| `modules/FreshList.lua` | `NS.FreshList`: the list that opens on the ring and the broker: the tags with new ads and the latest ads, to click |
| `modules/AdCard.lua` | `NS.AdCard`: the whole ad beside the ticker while the mouse is on it |
| `modules/Motion.lua` | `NS.Motion`: the animations of the floating buttons, and the one frame that drives them while one plays |
| `modules/Float.lua` | `NS.Float`: what the floating buttons share: the frame, place, lock, clicks, menu, dots, fading, colors, when each shows, and the bar the ring and the ticker make |
| `modules/FloatRing.lua` | the floating ring |
| `modules/FloatTicker.lua` | the floating ticker, by itself or as the line that comes out of the ring |
| `modules/FloatStack.lua` | the floating tag stack |
| `modules/Broker.lua` | `NS.Broker`: the broker for bars such as Titan Panel: what its title says, its clicks and its menu |
| `modules/FirstRun.lua` | `NS.FirstRun`: the message at the first login |
| `modules/Window.lua` | `NS.Window`: the window's shell, its size and place, the key binding |
| `modules/Demo.lua` | `NS.Demo`: test mode's made-up ads, and the lines the simulator says |
| `modules/SimScenario.lua` | the simulator's two scenarios and what their steps do |
| `modules/Sim.lua` | `NS.Sim`: the simulator's host |
| `modules/Probe.lua` | `/cs probe`, `probe lines`, `probe seen`, `probe watch`: the in-game check and its records |
| `modules/Diagnostics.lua` | This addon's sections of the diagnostics report |
| `settings/Schema.lua` | The schema instance and the one write seam |
| `settings/Slash.lua` | `NS.COMMANDS` and the dispatcher |
| `settings/OptionsSetup.lua` | LibKa0s-Options-1.0's instance and the landing page |
| `settings/PageRows.lua` | `NS.PageRows`: the rows of the Ads tab and of the Chat and Notifications pages, and the channels by name |
| `settings/FloatRows.lua` | the rows of the Floating buttons page, the broker's included, and which tags count |
| `settings/General.lua` | The General page: Master controls, Ads, Window, Skin, Keybindings |
| `settings/Pages.lua` | The Chat, Notifications and Floating buttons pages |
| `settings/Profiles.lua` | The Profiles page (AceDBOptions) |

`Bindings.xml`, at the root, is the key binding's declaration; the client reads it on its own, so the TOC does
not name it.

Beside the addon and never in the package: `tools/chatlog/` holds the scripts that read a chat log, `extract.lua`, `measure.lua` and `leakcheck.lua` with what they
share in `lib.lua` and the leak check's `allow.txt`, and `.claude/workflows/chatlog-rules.js` is the workflow that runs them ([chatlog-rules.md](chatlog-rules.md)).

## Per-client features

| Feature | Retail | WoW Forever | Declared in |
|---|---|---|---|
| Every module, page, verb and binding | yes | yes | nowhere: nothing differs yet |
| Better Who's card | when Ka0s Better Who is loaded | the same | `NS.Compat.HasPlayerCard`, asked at each draw |
| Shipped tags, lists and rules | its own set | its own set | seed data, not a feature: `defaults/Rules_*.lua`, picked once by `modules/Rules.lua` (clients-§5) |
