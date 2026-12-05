---
id: TASK-038
title: Add the v2 reply provenance notice
feature: FEAT-011
status: blocked
attempts: 2
owner: developer
blocked_reason: "QQ-013 — Mac SSH dropped; one dev run 127/0 but QA could not independently reproduce; v2 parked by DEC-026"
depends_on: []
estimate: small
---

# TASK-038 — Add the v2 reply provenance notice

## Goal

The repository records where the v2 reply bytes will come from and under which
licence, before any of those bytes are copied into the tree.

## Context for the developer

- Where it lives: `src/FairPlayC/v2-source-notice.md` (new).
- Interfaces it may touch: none; this task changes no code.
- Files in scope (1): the new notice only.
- Explicitly **do not** touch: `src/FairPlayC/fairplay_playfair.c`,
  `src/FairPlayC/source-notice.md`, `src/FairPlayC/fairplay.h`,
  `src/RTSP/PlayFairSession.swift`, any other source or test file,
  `project.yml`, `docs/`, `qa/`, journals other than `journal/<role>.md`,
  `scripts/`, `.opencode/` (`DEC-022`, `DEC-024`).

## Acceptance criteria

1. [ ] Given the new notice file, when its contents are read, then it contains
       all of these literal strings: `joerg-krause/shairplay`, `fairplay_v2`,
       `d5f0953d2380502366592e30a0a59fe3879f3c59`,
       `006fd934b01d4d4e34adba9ac4693187bae43ac9`, `PhairPlay`,
       `EstebanKubata/playfair`, `RPiPlay` and `GPL-3.0`.
2. [ ] Given the working tree after this task, when the diff is listed, then
       the notice is the only new or changed file, and
       `src/FairPlayC/source-notice.md` is unchanged (empty diff).
3. [ ] Given the pinned stack, when the dependency check runs, then
       `grep -c 'packages:' play-two/project.yml` prints `0`; the notice names
       no SDK, package or tool to install.
4. [ ] Given no code changed, when the full suite runs on the simulator, then
       the last line is `Executed N tests, with 0 failures` with N ≥ 127 (the
       high-water mark after TASK-035).

## Verification commands

```sh
# on this host
grep -F -e 'joerg-krause/shairplay' -e 'fairplay_v2' -e 'd5f0953d2380502366592e30a0a59fe3879f3c59' -e '006fd934b01d4d4e34adba9ac4693187bae43ac9' -e 'PhairPlay' -e 'EstebanKubata/playfair' -e 'RPiPlay' -e 'GPL-3.0' play-two/src/FairPlayC/v2-source-notice.md
git -C /homedir/agent/opencode/apps status --short
git -C /homedir/agent/opencode/apps diff -- play-two/src/FairPlayC/source-notice.md
grep -c 'packages:' play-two/project.yml

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-038-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-038-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-038-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only `src/FairPlayC/v2-source-notice.md` changed
- [ ] Regression list still passes: `R2` ≥ 127 with 0 failures
- [ ] One commit `play-two/TASK-038: add the v2 reply provenance notice` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- `SPIKE-002` §"Evidence" and `DEC-024` fix the source, tree, blob and licence.
  The fork root reports `NOASSERTION`, so the notice must name the branch and
  the original library rather than relying on the API label.
- This notice is not a licence rewrite: the existing GPL-3.0
  `source-notice.md` stays byte-for-byte as it is.
