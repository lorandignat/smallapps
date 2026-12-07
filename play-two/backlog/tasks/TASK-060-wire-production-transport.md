---
id: TASK-060
title: Wire the production RTSP session to the audio pipeline
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-058, TASK-059]
estimate: small
---

# TASK-060 — Wire the production RTSP session to the audio pipeline

## Goal

`ServiceAdvertiser` constructs one shared `HAPServer` and one `RTSPRouter`, and
the router's default pipeline factory connects the session's `PayloadKey`,
ports and NTP responder to the real `RTPReceiver` → `PlaybackCoordinator` →
`ALACDecoder` → `AudioOutput` path.

## Context for the developer

- Where it lives: `src/Net/ServiceAdvertiser.swift`, `src/RTSP/RTSPRouter.swift`,
  `src/RTSP/RTSPStreamPipeline.swift`, `test/ServiceAdvertiserTests.swift`.
- The pairing server that arms `controlKeys` must be the same instance the
  router consults. Expose `pairingServer` and `router` internally for tests.
- The real factory constructs the socket-backed collaborators only when
  `RECORD` starts; `init` and tests must not open sockets.
- Do not touch: `src/FairPlayC/`, `src/RTSP/PlayFairSession.swift`,
  `src/RTSP/FairPlaySetup.swift`, `project.yml`, `docs/`, `qa/`.

## Acceptance criteria

1. [ ] Given `start()`, then `advertiser.pairingServer` is non-nil and
       `advertiser.router?.server === advertiser.pairingServer`.
2. [ ] Given `start()`, then `advertiser.router?.pipelineFactory` is non-nil and
       a spy factory records the session's ports and `PayloadKey` on `RECORD`.
3. [ ] `stop()` clears both the router and the pairing server.
4. [ ] `ServiceAdvertiserTests` passes and the full bundle passes.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-060-test.log
grep -E "Test Suite 'ServiceAdvertiserTests' (passed|failed)" /tmp/opencode/task-060-test.log
grep -c 'HAPServer()' play-two/src/Net/ServiceAdvertiser.swift
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-060-review.md`; verdict `PASS`
- [ ] Only the four files above changed; commit
      `play-two/TASK-060: wire the production transport`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

This is the last code task. It does not claim `S3`; only TASK-061's human
observation can. If the real Apple TV sends fields the session does not accept,
record the capture and re-cut with a `DEC-###` rather than widening silently.
