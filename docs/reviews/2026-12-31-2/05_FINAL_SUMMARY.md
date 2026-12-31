# Final summary

**All 24 findings are fixed** on `feat/2026-12-31-review-audit`. The smoke tests in `03_SMOKE_TESTS.md` are the owner's and still open.

- **Headline.** Talk that has a trading phrase in it stays in chat, questions act on the item they were asked about, an addon is found by its name, prices are read as people write them, and
  an import cannot freeze the game.
- **Counts.** Found: Critical 0, High 1, Medium 6, Low 17. Fixed: 24. Deferred: none.
- **By theme.** Talk stays in chat: G-001, G-010. What belongs to what: G-002, G-008, G-012, G-013. Names: G-004, G-014, G-015. Strings: G-006, G-007, G-009. Prices: G-005. Small repairs: G-003,
  G-011, G-016 to G-024.
- **Checked again.** Fresh readers went through the fixes three times and found 8, 5 and 2 more problems, all fixed (the commits that start with `CSR-VFY`). The gravest came from a fix: shipped
  rules had become patterns, and long ads could switch them off. No shipped rule is a pattern now.
- **Changed behavior.** The shipped list *trade words* is shorter; *trade phrases*, *price talk*, *opens with* and *talk opens* are new, and so are rules for ads with a price. `{price}` in a rule is
  any price, and no list may have that name. `/cs float ring|ticker|stack` takes `on` and `off`. `/cs mute` is always for good. An import has lower limits.
- **Migration.** None. Players' own changes to shipped rules and lists are kept by id.
- **Dependencies.** None changed by the fixes.
- **Performance.** A string with 2,000 tags took 15 s to apply on the day of the fix and is refused in 36 ms now; 500 tags take 5 ms.
- **Tests.** Before: 672 passed on each client. After: 722.
- **Known limits.** An ad in plain words without a price ("looking to buy a sample blade") stays in chat, as it reads like talk. A few odd lines of talk with a price are still taken for ads.
- **Evidence.** The commits, and the recorded run `docs/automated-tests/20261231-082027/`.
