---
id: TASK-034
title: Buffer audio packets with underrun detection
feature: FEAT-006
status: done
attempts: 2
owner: null
depends_on: [TASK-031]
estimate: small
---

# TASK-034 — Buffer audio packets with underrun detection

## Goal

A bounded jitter buffer enqueues RTP packets, releases them in timestamp order,
and records an underrun when a gap exceeds the configured depth.

## Context for the developer

- Where it lives: `src/Audio/AudioBuffer.swift` (new),
  `test/AudioBufferTests.swift` (new).
- Interfaces it may touch: `RTPPacket` from TASK-031; `Foundation`.
- Files in scope (2): the two above.
- RE-CUT 2026-11-30 (BA): attempt 1's `AudioBuffer` type name collides with
  CoreAudio's `AudioBuffer` used in `src/Audio/ALACDecoder.swift:137`, breaking
  the whole build. In addition to the two files above, the developer may make
  the minimal qualification fix in `src/Audio/ALACDecoder.swift` (e.g.
  `CoreAudioTypes.AudioBuffer(...)`) OR rename the new buffer type so it does
  not shadow CoreAudio. Keep the change minimal and note it in `journal/<role>.md`.
- Explicitly **do not** touch: `project.yml`, `src/Net/`, `src/HAP/`,
  `src/AirPlay/`, `src/Diagnostics/`, `src/RTSP/`, `src/PlayTwoApp.swift`,
  `src/ContentView.swift`, `docs/`, `qa/`, journals other than
  `journal/<role>.md`, `scripts/`, `.opencode/`.

## Acceptance criteria

1. [ ] Given packets enqueued with an inter-arrival delay within the configured
       buffer depth, when the consumer reads them, then `underrunCount == 0`.
2. [ ] Given a gap larger than the configured buffer depth between two packets,
       when the consumer reads, then `underrunCount > 0` and the gap is recorded
       (not silently skipped).
3. [ ] Given an empty buffer, when the consumer calls `dequeue()`, then it
       returns `nil` and increments `underrunCount`.
4. [ ] `AudioBufferTests` passes: `Test Suite 'AudioBufferTests' passed` and
       `Executed 3 tests, with 0 failures` — covering the three cases above.

## Verification commands

```sh
# on this host
ls play-two/src/Audio play-two/test

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-034-test.log
grep -E "Test Suite 'AudioBufferTests' (passed|failed)" /tmp/opencode/task-034-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-034-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-034-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only files listed above changed
- [ ] Regression list still passes: `R2` count ≥ 114 (expect ≈ 114 after the
      run; QA/BA update `qa/REGRESSION.md`)
- [ ] One commit `play-two/TASK-034: buffer audio packets with underrun
      detection` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- The buffer depth is a constructor parameter with a sensible default, pinned
  by the test. It is not a hardcoded constant.
- The buffer holds RTP packets keyed by sequence/timestamp; do not store decoded
  PCM here (decoding is TASK-033's job).
- Log underruns via the existing `EventLog` if available, but the count is the
  testable contract; do not depend on a UI/log side effect for the criterion.