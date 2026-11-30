---
id: TASK-040
title: Echo the request version in the phase-2 reply header
feature: FEAT-011
status: approved
attempts: 0
owner: null
depends_on: [TASK-039]
estimate: small
---

# TASK-040 — Echo the request version in the phase-2 reply header

## Goal

The phase-2 reply header carries the version of the request that produced it:
`0x02` for v2 and the unchanged `0x03` for v3.

## Context for the developer

- Where it lives: `src/FairPlayC/fairplay_playfair.c` (modified),
  `test/FairPlayV2Tests.swift` (appended; the file was created in TASK-039).
- Interfaces it may touch: `fairplay_handshake` only, via its existing
  signature in `fairplay.h`.
- Files in scope (2): the two above.
- Explicitly **do not** touch: `fp_header`'s initializer, `reply_message`,
  `fairplay_setup`, `fairplay_decrypt`, `src/RTSP/PlayFairSession.swift`,
  `src/FairPlayC/v2-source-notice.md`, `src/FairPlayC/source-notice.md`,
  `project.yml`, `docs/`, `qa/`, journals other than `journal/<role>.md`,
  `scripts/`, `.opencode/`. This is the only permitted change to phase 2
  (`DEC-023`, `DEC-024`).

## Acceptance criteria

1. [ ] Given a 164-byte handshake request with `req[4] == 0x02` and arbitrary
       synthetic bytes in `req[144..164)`, when `fairplay_handshake` runs, then
       it returns `0`, the reply is 32 bytes, its first 12 bytes are
       `46 50 4c 59 02 01 04 00 00 00 00 14`, and bytes 12..31 equal
       `req[144..164)`.
2. [ ] Given an otherwise identical request with `req[4] == 0x03`, when
       `fairplay_handshake` runs, then all 32 reply bytes are byte-for-byte
       equal to the pre-change reply: header
       `46 50 4c 59 03 01 04 00 00 00 00 14` followed by `req[144..164)`.
3. [ ] Given a v2 handshake followed by a v3 handshake on the same handle,
       when both replies are inspected, then the second reply's byte 4 is
       `0x03` (the shared header constant was not mutated).
4. [ ] Given `req[4] == 0x04`, when `fairplay_handshake` runs, then it returns
       `-1` and a following `fairplay_decrypt` call returns `-1`.
5. [ ] Given the completed change, when the suite runs on the simulator, then
       `Test Suite 'FairPlayV2Tests' passed` appears, the last line is
       `Executed N tests, with 0 failures` with N ≥ 127, and all pre-existing
       suites still pass.

## Verification commands

```sh
# on this host
git -C /homedir/agent/opencode/apps diff -- play-two/src/FairPlayC/fairplay_playfair.c
grep -n 'fp_header' play-two/src/FairPlayC/fairplay_playfair.c

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-040-test.log
grep -E "Test Suite 'FairPlayV2Tests' (passed|failed)" /tmp/opencode/task-040-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-040-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-040-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only the two files listed above changed; the `fp_header` initializer,
      `fairplay_setup` and `fairplay_decrypt` bodies are untouched
- [ ] Regression list still passes: `R2` ≥ 127 with 0 failures
- [ ] One commit `play-two/TASK-040: echo the request version in the phase-2 reply header` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- Patch the version byte on the response buffer after the existing 12-byte
  header copy. Do not write into `fp_header`: it is shared state and would
  leak a v2 header into a later v3 reply.
- `SPIKE-002` records the unresolved risk that a real v2 sender may reject
  this header. That is a device question for the human, not a reason to change
  the bytes without evidence and a new `DEC-###`.
