---
id: TASK-037
title: Coordinate reception, decoding, playback
feature: FEAT-006
status: done
attempts: 1
owner: developer
depends_on: [TASK-030, TASK-031, TASK-032, TASK-033, TASK-034, TASK-035, TASK-036]
estimate: small
---

# TASK-037 — Coordinate reception, decoding, playback

## Goal

Wire the existing RTP receiver, jitter buffer, ALAC decoder and audio output into
one coordinator that turns each received packet into scheduled PCM using the
injected 16-byte `StreamKey`, and requests retransmission when a sequence gap is
detected.

## Context for the developer

- Where it lives: `src/Audio/PlaybackCoordinator.swift` (new),
  `test/PlaybackCoordinatorTests.swift` (new).
- Interfaces it may touch: `RTPReceiver`, `RTPPacket`, `AudioBuffer`,
  `ALACDecoder`, `AudioOutput`, `RetransmitRequest`, `NTPTiming`, `StreamKey`,
  `EventLog`; `Foundation`.
- Files in scope (2): the two above.
- Explicitly **do not** touch: `project.yml`, `src/RTSP/` (including
  `FairPlay.swift`, `PlayFairSession.swift`, `RTSPRouter.swift`,
  `FairPlaySetup.swift`), `src/Net/ReceiverListener.swift`, `src/HAP/`,
  `src/AirPlay/`, `src/PlayTwoApp.swift`, `src/ContentView.swift`, `docs/`,
  `qa/`, journals other than `journal/<role>.md`, `scripts/`, `.opencode/`.
- Dependency injection: the receiver, buffer, decoder, output, retransmit sink
  and payload-decryption seam are supplied at `init`. No socket or CoreAudio
  engine is constructed in `init` or in tests.
- The payload-decryption seam is `(Data, StreamKey) -> Data`. It exists because
  the real RTP payload decryption is not cut yet (see Notes); the tests pass a
  fixture seam that returns the committed ALAC frame. No fake crypto ships in
  production.
- The 10-minute end-to-end listen is the feature demo (`S3`), not this task.

## Acceptance criteria

1. [x] Given a coordinator with injected fakes, when `start()` is called, then
       `state == .running` and both the receiver and the output are started; when
       `stop()` is called, then `state == .idle` and both are stopped.
2. [x] Given an `RTPPacket` whose payload the injected seam maps to the
       committed ALAC fixture, when `handlePacket(_:)` runs, then the packet is
       enqueued in `AudioBuffer`, decoded with `ALACDecoder.decode`, and the
       resulting PCM is scheduled on `AudioOutput` (`scheduledPCM.count == 1`);
       the seam received the coordinator's `StreamKey`.
3. [x] Given a forward sequence gap (one missing sequence number) when the
       coordinator processes the next packet, then exactly one
       `RetransmitRequest.make(missingSequence:)` is emitted for the missing
       sequence (`retransmitRequests.count == 1`), and the received packet is
       still delivered to the buffer.
4. [x] `PlaybackCoordinatorTests` passes: `Test Suite 'PlaybackCoordinatorTests'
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

- [x] All criteria have evidence in `qa/reports/TASK-037-review.md`
- [x] `qa` verdict is `PASS`
- [x] Only files listed above changed
- [x] Regression list still passes: `R2` count ≥ 127 (the high-water mark after
      TASK-035; expect 130 after this task; QA/BA update `qa/REGRESSION.md`)
- [x] One commit `play-two/TASK-037: coordinate reception, decoding, playback`
      exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| 1 | 2026-12-05 | `qa/reports/TASK-037-review.md`: 4/4 PASS, `PlaybackCoordinatorTests` 3/0, full bundle 133/0, 3 MINOR, no blockers | PASS → done |

## Notes

- **Not S3-ready, by design.** The production payload decryptor does not exist
  yet: FEAT-006 has no task that decrypts RTP payloads, the FairPlay-derived
  key is discarded by the hands-off `RTSPRouter` (`DEC-022`), and RTSP `SETUP`
  still answers `501`. This task proves the coordinator contract with an
  injected seam; it does not claim audible playback.
- Keep the coordinator testable: inject `RTPReceiver` as a packet source (set
  `onPacket`), an `AudioBuffer`, a decode closure defaulting to
  `ALACDecoder.decode`, an `AudioOutput`, and a retransmit sink. Do not open a
  socket or construct `AVAudioEngine` in tests.
- Log the milestones named in FEAT-006 (`NTP timing established`, `retransmit
  issued`, `decode failure`, `underrun`, `output route change`) through
  `EventLog` when available; the counts above are the testable contract.
- The human's 10-minute observation (`S3`) is the feature demo, not this task's
  criterion.
