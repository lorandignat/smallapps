---
id: TASK-041
title: Accept v2 setup requests in PlayFairSession
feature: FEAT-011
status: approved
attempts: 0
owner: null
depends_on: [TASK-039]
estimate: small
---

# TASK-041 — Accept v2 setup requests in PlayFairSession

## Goal

The Swift wrapper accepts a `FPLY 02` setup request and still rejects bad
versions, bad lengths and bad modes.

## Context for the developer

- Where it lives: `src/RTSP/PlayFairSession.swift` (modified),
  `test/FairPlayV2Tests.swift` (appended; created in TASK-039).
- Interfaces it may touch: `PlayFairSession.setup(request:)` and its existing
  `PlayFairSession.Error` cases.
- Files in scope (2): the two above.
- Explicitly **do not** touch: the `handshake` or `decrypt` guards and bodies,
  `src/FairPlayC/fairplay_playfair.c`, either source notice, `project.yml`,
  `docs/`, `qa/`, journals other than `journal/<role>.md`, `scripts/`,
  `.opencode/`. No state-transition change (`DEC-024`).

## Acceptance criteria

1. [ ] Given a 16-byte v2 setup request with `request[4] == 0x02` and
       `request[14] == 2`, when `PlayFairSession.setup(request:)` runs, then it
       returns the 142 bytes proved in TASK-039, with byte 13 equal to `2`, and
       throws nothing.
2. [ ] Given the same request with `request[14] == 4`, when setup runs, then
       it throws `PlayFairSession.Error.invalidSetupMode` and returns no bytes.
3. [ ] Given `request[4] == 0x04`, when setup runs, then it throws
       `.unsupportedVersion`; given a 15-byte request, then it throws
       `.invalidRequestLength(expected: 16, actual: 15)`.
4. [ ] Given a valid v3 setup request (`request[4] == 0x03`), when setup runs,
       then its 142 reply bytes are identical to the pre-change `reply_message`
       fixture for that mode, all four modes `0..3` passing.
5. [ ] Given the completed change, when the suite runs on the simulator, then
       `Test Suite 'FairPlayV2Tests' passed` appears, the last line is
       `Executed N tests, with 0 failures` with N ≥ 127, and all pre-existing
       suites still pass.

## Verification commands

```sh
# on this host
git -C /homedir/agent/opencode/apps diff -- play-two/src/RTSP/PlayFairSession.swift
grep -n 'request\[4\]' play-two/src/RTSP/PlayFairSession.swift

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-041-test.log
grep -E "Test Suite 'FairPlayV2Tests' (passed|failed)" /tmp/opencode/task-041-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-041-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-041-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only the two files listed above changed; the diff in
      `PlayFairSession.swift` is the setup version guard only
- [ ] Regression list still passes: `R2` ≥ 127 with 0 failures
- [ ] One commit `play-two/TASK-041: accept v2 setup requests in PlayFairSession` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- Relax the setup version guard to accept `0x02` and `0x03`; keep the
  16-byte length check, the `request[14] < 4` mode check and the C call exactly
  as they are. The mode check therefore applies to v2 as well as v3.
- The C v2 branch from TASK-039 must be present first or this criterion cannot
  pass; that is the only dependency.
