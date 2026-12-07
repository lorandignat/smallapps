---
id: TASK-058
title: Start and stop the stream pipeline from SETUP/RECORD/TEARDOWN
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-055, TASK-057]
estimate: small
---

# TASK-058 — Start and stop the stream pipeline from `SETUP`/`RECORD`/`TEARDOWN`

## Goal

A successful `SETUP` creates a stream pipeline for that session's ports and
payload key; `RECORD` starts it and `TEARDOWN` stops it exactly once.

## Context for the developer

- Where it lives: `src/RTSP/RTSPStreamPipeline.swift` (new),
  `src/RTSP/RTSPRouter.swift`, `src/RTSP/RTSPTransportSession.swift`,
  `test/RTSPStreamPipelineTests.swift` (new), `test/RTSPRouteTests.swift`.
- Inject a `StreamPipelineFactory` into the router; the default constructs the
  real pipeline in TASK-060. Tests use a spy and no socket.
- `SETUP` passes the server data/control/timing ports and `PayloadKey`;
  `RECORD` starts; `TEARDOWN` stops. Repeated `RECORD` is a no-op.
- Do not touch: `src/Audio/PlaybackCoordinator.swift`, `src/FairPlayC/`,
  `project.yml`, `docs/`, `qa/`, journals other than `journal/<role>.md`.

## Acceptance criteria

1. [ ] Given `SETUP` then `RECORD`, then the spy pipeline's `start` is called
       once with the session's `PayloadKey` and ports.
2. [ ] Given `TEARDOWN` after `RECORD`, then `stop` is called once; a second
       `TEARDOWN` answers 454 and does not call `stop` again.
3. [ ] Given `RECORD` without `SETUP`, then it answers 454 and no pipeline is
       created.
4. [ ] `RTSPStreamPipelineTests` and `RTSPRouteTests` pass inside the full
       bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-058-test.log
grep -E "Test Suite '(RTSPStreamPipelineTests|RTSPRouteTests)' (passed|failed)" /tmp/opencode/task-058-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-058-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-058-review.md`; verdict `PASS`
- [ ] Only the five files above changed; commit
      `play-two/TASK-058: start and stop the stream pipeline`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

The pipeline owns the `RTPReceiver`, `AudioBuffer`, `AudioOutput` and
`PlaybackCoordinator` in production. Tests must not open sockets or construct
`AVAudioEngine`.
