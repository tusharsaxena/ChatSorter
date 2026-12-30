# Save boxes, then a review and an audit of the whole addon

**Asked for:** the owner, 2026-12-31: the save-box rule in Chat Sorter, after that a review and a standards audit of the entire addon, and every finding fixed.
**Branch:** `feat/2026-12-31-review-audit`, from `master` d73687a. Pushed at each milestone, merged only on the owner's word.
**Spec of the save boxes:** the workspace's `docs/2026-12-31-SAVE_BOXES/00_SPEC.md`, whose look the owner approved.

## How to resume

Git is the only state: an item is done when a commit on the branch has a subject that starts with its id (`git log --format=%s master..`). Read what a dirty tree holds before going on with it.
The findings live in `docs/reviews/2026-12-31-2/` and `docs/audits/2026-12-31-2/`, and each fix commit names the ones it answers.

## Items

| Id | What | Needs |
|---|---|---|
| CSB-01 | LibKa0s v1.151.0 and its kit, the provenance line, what its new gates ask for | |
| CSB-02 | The tag name is a save box: Enter or Save only, unsaved text kept by tag, nothing stored on leaving | CSB-01 |
| CSB-03 | The channel-name box in the settings is an add box | CSB-01 |
| CSR-01 | Review of the whole addon, recorded | CSB-02, CSB-03 |
| CSR-02 | Standards audit of the whole addon, recorded | CSB-02, CSB-03 |
| CSR-FIX-nn | Fixes, grouped by the files they touch, so that no two groups share one | CSR-01, CSR-02 |
| CSR-VFY | A fresh reviewer reads the fixes; what is found is fixed | all fixes |
| CSR-GATE | Docs, smoke rows with blank Results, the recorded run of the four suites | CSR-VFY |

Milestones, each pushed: the save boxes; the two reports; the fixes; the gate.

## Before the merge

- LibKa0s v1.151.0 is a tag on this computer only. The merge waits until it is on GitHub, and `tests/test_vendor_sync.lua` must pass against the tag as pushed, which may have been cut again.
- The Retail rules, if any fix touches them, are measured again with `tools/chatlog/`, and the leak check runs over the whole branch.

## Rulings that stand

- No tag, version bump, release or roster row. Smoke results are the owner's to write.
- A finding that would undo one of the owner's decisions is not fixed but put to them.
