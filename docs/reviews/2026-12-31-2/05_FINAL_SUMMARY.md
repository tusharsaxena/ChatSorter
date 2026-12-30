# Final summary

**Nothing is applied yet.** This is what the change will say once `03_SMOKE_TESTS.md` has passed. Fill in the rest after the fixes.

- **Headline.** Talk that has a trading phrase in it stays in chat, questions act on the item they were asked about, an addon is found by its name, prices are read as people write them, and
  an import cannot freeze the game.
- **Counts.** Found: Critical 0, High 1, Medium 6, Low 17. Fixed: open. Deferred: none proposed.
- **By theme.** Talk stays in chat: G-001, G-010. What belongs to what: G-002, G-008, G-012, G-013. Names: G-004, G-014, G-015. Strings: G-006, G-007, G-009. Prices: G-005. Small repairs: G-003,
  G-011, G-016 to G-024.
- **Changed behavior.** The shipped list *trade words* is shorter and a new one, *trade phrases*, is added. `/cs float ring|ticker|stack` takes `on` and `off`. `/cs mute` is always for good. An import
  has lower limits.
- **Migration.** None. Players' own changes to shipped rules and lists are kept by id.
- **Dependencies.** None changed.
- **Performance.** To be measured: an import of the allowed number of tags and rules, before and after. Before: 17.9 s for 2,000 tags.
- **Tests.** Before: 672 passed on each client. After: open.
- **Known follow-ups.** The audit's CS-B items, above all CS-B02, the perf ceilings of the Tags tab.
- **Evidence.** The sign-off table in `03_SMOKE_TESTS.md` and the commits: open.

Suggested pull request text:

```
Second review: keep talk in chat, and 23 smaller fixes

High: talk with a trading phrase was hidden (G-001).
Medium: wrong item removed (G-002), /cs mute (G-003), addon search (G-004),
prices (G-005), export of resting rules (G-006), costly imports (G-007).
Low: G-008 to G-024.
```
