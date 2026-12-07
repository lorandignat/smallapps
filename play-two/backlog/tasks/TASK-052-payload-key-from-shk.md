---
id: TASK-052
title: Add the 32-byte payload key from SETUP shk
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-051]
estimate: small
---

# TASK-052 — Add the 32-byte payload key from SETUP `shk`

## Goal

Read `shk` from `SETUP` into a typed 32-byte `PayloadKey` held by the transport
session, strictly separate from the 16-byte FairPlay `StreamKey`.

## Context for the developer

- Where it lives: `src/Audio/PayloadKey.swift` (new),
  `src/RTSP/RTSPTransportSession.swift`,
  `test/PayloadKeyTests.swift` (new), `test/RTSPTransportSessionTests.swift`.
- Look for `shk` at the top level, then in the type-96 stream dictionary. A
  missing or wrong-length `shk` makes `SETUP` a 400 with no session.
- Do not touch: `src/Audio/StreamKey.swift`, `src/FairPlayC/`,
  `src/RTSP/PlayFairSession.swift`, `project.yml`, `docs/`, `qa/`.

## Acceptance criteria

1. [ ] Given 32 bytes, `PayloadKey` stores them unchanged; 31 or 33 bytes throw
       `PayloadKey.Error.invalidLength(expected: 32, actual:)`.
2. [ ] Given a `SETUP` whose stream carries a 32-byte `shk`, then the session
       exposes that key and the response is 200.
3. [ ] Given a `SETUP` with no `shk` or a 16-byte `shk`, then the response is
       400 and no key is stored.
4. [ ] `grep -n 'StreamKey' play-two/src/Audio/PayloadKey.swift` prints nothing,
       and `PayloadKeyTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-052-test.log
grep -E "Test Suite 'PayloadKeyTests' (passed|failed)" /tmp/opencode/task-052-test.log
grep -n 'StreamKey' play-two/src/Audio/PayloadKey.swift || echo 'no StreamKey'
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-052-review.md`; verdict `PASS`
- [ ] Only the four files above changed; commit
      `play-two/TASK-052: add the 32-byte payload key`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

`StreamKey` is the FairPlay artifact and must not be widened or reused. Never
log `shk`.
