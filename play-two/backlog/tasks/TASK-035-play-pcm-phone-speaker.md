---
id: TASK-035
title: Play PCM buffers through the phone speaker
feature: FEAT-006
status: done
attempts: 2
owner: developer
depends_on: [TASK-033, TASK-034]
estimate: small
---

# TASK-035 — Play PCM buffers through the phone speaker

## Goal

Configure `AVAudioSession` for playback and use `AVAudioEngine` to schedule
decoded PCM buffers to the phone's own speaker.

## Context for the developer

- Where it lives: `src/Audio/AudioOutput.swift` (new),
  `test/AudioOutputTests.swift` (new).
- Interfaces it may touch: `AVFoundation`, `AudioToolbox` for format
  conversion if needed; `Foundation`.
- Files in scope (2): the two above.
- Explicitly **do not** touch: `project.yml`, `src/Net/`, `src/HAP/`,
  `src/AirPlay/`, `src/Diagnostics/`, `src/RTSP/`, `src/PlayTwoApp.swift`,
  `src/ContentView.swift`, `docs/`, `qa/`, journals other than
  `journal/<role>.md`, `scripts/`, `.opencode/`.
- No Bluetooth route is selected in this task; the phone's own speaker is the
  target (`SPEC` §4 increment 3).

## Acceptance criteria

1. [x] Given a freshly created `AudioOutput`, when inspected before `start()`,
       then `isPlaying == false` and `queuedCount == 0`.
2. [x] Given `start()` has been called and a non-empty PCM `Data` buffer is
       passed to `schedule(_:)`, then `queuedCount > 0` and no error is thrown.
3. [x] Given `stop()` is called after scheduling, then `isPlaying == false` and
       `queuedCount == 0`.
4. [x] `AudioOutputTests` passes: `Test Suite 'AudioOutputTests' passed` and
       `Executed 3 tests, with 0 failures` — covering the three cases above.

## Verification commands

```sh
# on this host
ls play-two/src/Audio play-two/test

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-035-test.log
grep -E "Test Suite 'AudioOutputTests' (passed|failed)" /tmp/opencode/task-035-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-035-test.log | tail -1
```

## Definition of done

- [x] All criteria have evidence in `qa/reports/TASK-035-review.md`
- [x] `qa` verdict is `PASS`
- [x] Only files listed above changed
- [x] Regression list still passes: `R2` count ≥ 116 (expect ≈ 116 after the
      run; QA/BA update `qa/REGRESSION.md`)
- [x] One commit `play-two/TASK-035: play PCM buffers through the phone
      speaker` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| 1 | 2026-11-30 | Developer verification: `AudioOutputTests` failed 3/3 with AVAE `SetFormat` `Code=-10868` during construction; no QA verdict issued | FAIL → rework |
| 2 | 2026-11-30 | `qa/reports/TASK-035-review.md`: 4/4 criteria PASS, `AudioOutputTests` 3/0, full bundle 127/0, no regressions | PASS → done |

## Notes

- Actual audible output is a human observation on the iPhone 6s; the simulator
  proves construction and scheduling only.
- `AVAudioSession` category is `.playback` with `.default` mode; do not enable
  Bluetooth routing here (increment 4, `S4`).
- Keep the engine lifecycle explicit (`start`/`stop`); no implicit start in
  `init`.