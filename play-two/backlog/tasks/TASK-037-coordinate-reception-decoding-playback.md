---
id: TASK-037
title: Coordinate reception, decoding, playback
feature: FEAT-006
status: approved
attempts: 0
owner: null
depends_on: [TASK-030, TASK-031, TASK-032, TASK-033, TASK-034, TASK-035, TASK-036]
estimate: small
---

# TASK-037 — Coordinate reception, decoding, playback

## Goal

Wire the RTP receiver, jitter buffer, ALAC decoder, audio output, NTP timing,
retransmit requests and the FairPlay call site into one coordinator that drives
buffered playback for a stream.

## Context for the developer

- Where it lives: `src/Audio/PlaybackCoordinator.swift` (new),
  `test/PlaybackCoordinatorTests.swift` (new).
- Interfaces it may touch: components from TASK-030..TASK-036; `EventLog` for
  milestones if available; `Foundation`.
- Files in scope (2): the two above.
- Explicitly **do not** touch: `project.yml`, `src/Net/ReceiverListener.swift`,
  `src/HAP/`, `src/AirPlay/`, `src/RTSP/FairPlay.swift`, `src/PlayTwoApp.swift`,
  `src/ContentView.swift`, `docs/`, `qa/`, journals other than
  `journal/<role>.md`, `scripts/`, `.opencode/`.
- The 10-minute end-to-end listen is the feature demo, not this task; this task
  wires the pieces and proves the wiring with injected fakes.

## Acceptance criteria

1. [ ] Given a coordinator constructed with its dependencies, when `start()` is
       called, then `state == .running` and no component is left unstarted.
2. [ ] Given a received RTP packet delivered via `handlePacket(_:)`, when the
       coordinator processes it, then the packet is enqueued in the audio buffer
       (buffer depth increases by one).
3. [ ] Given a gap in the sequence numbers within the buffer window, when the
       coordinator detects it, then it emits at least one retransmit request
       (`retransmitCount > 0`).
4. [ ] `PlaybackCoordinatorTests` passes: `Test Suite 'PlaybackCoordinatorTests'
       passed` and `Executed 3 tests, with 0 failures` — covering the three
       cases above.

## Verification commands

```sh
# on this host
ls play-two/src/Audio play-two/test

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-037-test.log
grep -E "Test Suite 'PlaybackCoordinatorTests' (passed|failed)" /tmp/opencode/task-037-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-037-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-037-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only files listed above changed
- [ ] Regression list still passes: `R2` count ≥ 122 (expect ≈ 122 after the
      run; QA/BA update `qa/REGRESSION.md`)
- [ ] One commit `play-two/TASK-037: coordinate reception, decoding, playback`
      exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- Use dependency injection for the components so the coordinator is testable
  with fakes; do not construct concrete sockets in `init`.
- Log the milestones named in FEAT-006 (`RTSP SETUP` ports bound, NTP timing
  established, retransmit issued, decode failure, underrun, output route
  change) through `EventLog` when available; the count-based criteria above are
  the testable contract.
- The human's 10-minute observation (S3) is not this task's criterion; it is
  the feature demo verified on the iPhone 6s.