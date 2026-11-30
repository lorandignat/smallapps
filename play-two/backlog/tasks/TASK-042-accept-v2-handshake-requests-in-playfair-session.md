---
id: TASK-042
title: Accept v2 handshake requests in PlayFairSession
feature: FEAT-011
status: approved
attempts: 0
owner: null
depends_on: [TASK-040, TASK-041]
estimate: small
---

# TASK-042 — Accept v2 handshake requests in PlayFairSession

## Goal

The Swift wrapper accepts a `FPLY 02` handshake and reaches the unchanged C
decrypt path with the same state as the v3 flow.

## Context for the developer

- Where it lives: `src/RTSP/PlayFairSession.swift` (modified),
  `test/FairPlayV2Tests.swift` (appended; created in TASK-039).
- Interfaces it may touch: `PlayFairSession.handshake(request:)`,
  `PlayFairSession.decrypt(input:)` as a caller only, and the C functions
  already exposed by `src/PlayTwo-Bridging-Header.h`.
- Files in scope (2): the two above.
- Explicitly **do not** touch: `fairplay_decrypt`, `fairplay_setup`,
  `fairplay_handshake`, either source notice, `project.yml`, `docs/`, `qa/`,
  journals other than `journal/<role>.md`, `scripts/`, `.opencode/`. The decrypt
  implementation and state transitions are hands-off (`DEC-022`, `DEC-024`).

## Acceptance criteria

1. [ ] Given a completed v2 setup and a 164-byte handshake request with
       `request[4] == 0x02`, when `PlayFairSession.handshake(request:)` runs,
       then it returns 32 bytes whose first 12 are
       `46 50 4c 59 02 01 04 00 00 00 00 14` and whose bytes 12..31 equal
       `request[144..164)`, and throws nothing.
2. [ ] Given a completed v2 setup, when the handshake request has
       `request[4] == 0x04`, then it throws `.unsupportedVersion`; when it is
       163 bytes long, then it throws
       `.invalidRequestLength(expected: 164, actual: 163)`; when no setup has
       run, then it throws `.setupRequired`.
3. [ ] Given the completed v2 handshake above and a synthetic 72-byte input,
       when `PlayFairSession.decrypt(input:)` runs, then it returns exactly 16
       bytes equal to those from calling `fairplay_decrypt` directly on the
       same 164-byte key message and input, and the `fairplay_decrypt` body is
       unchanged in the diff.
4. [ ] Given a 164-byte handshake request identical except for
       `request[4] == 0x03`, when handshake runs after a v3 setup, then all 32
       reply bytes are byte-for-byte equal to the pre-change reply, and a
       following decrypt produces the same 16 bytes as before this feature.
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
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-042-test.log
grep -E "Test Suite 'FairPlayV2Tests' (passed|failed)" /tmp/opencode/task-042-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-042-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-042-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only the two files listed above changed; the diff in
      `PlayFairSession.swift` is the handshake version guard only
- [ ] Regression list still passes: `R2` ≥ 127 with 0 failures
- [ ] One commit `play-two/TASK-042: accept v2 handshake requests in PlayFairSession` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- The decrypt fixture is synthetic bytes; no real DRM key table, protected
  media or key material is read, logged or bundled (`DEC-015`, `DEC-016`).
  The direct C call is the known-answer source for this test; do not weaken it
  to "returns some bytes".
- Only the handshake guard changes here. TASK-041 already relaxed the setup
  guard and TASK-040 already added the phase-2 echo.
- Simulator evidence proves the byte flow only. Real Apple Music / iTunes
  sender interop remains the human's observation and the open risk in
  `SPIKE-002`.
