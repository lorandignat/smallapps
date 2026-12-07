---
id: TASK-051
title: Route plist SETUP to the transport handler
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-050]
estimate: small
---

# TASK-051 — Route plist `SETUP` to the transport handler

## Goal

The router sends a binary-plist `SETUP` without `ekey` to the transport
handler and keeps the existing `ekey` FairPlay path answering `501`.

## Context for the developer

- Where it lives: `src/RTSP/RTSPRouter.swift`, `test/RTSPRouteTests.swift`.
- Dispatch rule: `SETUP` whose plist has `ekey` (top level or in a stream) goes
  to `handleFairPlaySetup`; every other `SETUP` goes to the
  `RTSPTransportSession`.
- Do not change the FairPlay call site or `FairPlaySetup` (`DEC-022`). Keep the
  existing `RTSPRouteTests` assertion for the 72-byte `ekey` `SETUP`.
- Do not touch: `src/FairPlayC/`, `src/RTSP/PlayFairSession.swift`,
  `src/RTSP/FairPlaySetup.swift`, `src/HAP/`, `project.yml`, `docs/`, `qa/`.

## Acceptance criteria

1. [ ] Given a plist `SETUP` with a type-96 stream and no `ekey`, when routed,
       then the response starts `RTSP/1.0 200 OK` and contains `Session: 1`.
2. [ ] Given a plist `SETUP` with a 72-byte `ekey`, then the response starts
       `RTSP/1.0 501 Not Implemented` (unchanged).
3. [ ] Given a `SETUP` with a body that is neither plist nor `ekey`, then the
       response is 400, not a crash.
4. [ ] `RTSPRouteTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-051-test.log
grep -E "Test Suite 'RTSPRouteTests' (passed|failed)" /tmp/opencode/task-051-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-051-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-051-review.md`; verdict `PASS`
- [ ] Only the two files above changed; commit
      `play-two/TASK-051: route plist SETUP`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

`FairPlaySetup.encryptedKeyMaterial` is reused only to classify `ekey`; do not
edit it. The transport session is created lazily per connection.
