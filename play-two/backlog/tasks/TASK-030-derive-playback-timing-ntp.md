---
id: TASK-030
title: Derive playback timing from NTP packets
feature: FEAT-006
status: done
attempts: 1
owner: null
depends_on: []
estimate: small
---

# TASK-030 — Derive playback timing from NTP packets

## Goal

Parse an NTP timing packet and map a sender RTP timestamp to a playback
instant, so playback follows the sender's own timeline instead of a local clock.

## Context for the developer

- Where it lives: `src/Timing/NTPTiming.swift` (new),
  `test/NTPTimingTests.swift` (new).
- Interfaces it may touch: `Foundation` only. No external NTP library
  (`DEC-021`).
- Files in scope (2): the two above.
- Explicitly **do not** touch: `project.yml`, `src/Net/`, `src/HAP/`,
  `src/AirPlay/`, `src/Diagnostics/`, `src/RTSP/`, `src/PlayTwoApp.swift`,
  `src/ContentView.swift`, `docs/`, `qa/`, journals other than
  `journal/<role>.md`, `scripts/`, `.opencode/`.
- In-project implementation only; NTP is handled over UDP by the caller.

## Acceptance criteria

1. [ ] Given a 48-byte NTP packet fixture with a known transmit timestamp, when
       `NTPPacket.parse(_:)` runs, then it returns a non-nil packet whose
       `transmitTimestamp` equals the fixture's expected value.
2. [ ] Given a reference mapping of RTP timestamp `X` to NTP time `T` and a
       clock rate of 44100 Hz, when `NTPTiming.playbackInstant(for:)` is called
       with `X + 44100`, then the result is `T + 1 s` within 1 ms.
3. [ ] Given a malformed packet shorter than 48 bytes, when `NTPPacket.parse(_:)`
       runs, then it returns `nil` with no crash.
4. [ ] `NTPTimingTests` passes: `Test Suite 'NTPTimingTests' passed` and
       `Executed 3 tests, with 0 failures` — covering the three cases above.

## Verification commands

```sh
# on this host
ls play-two/src/Timing play-two/test

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-030-test.log
grep -E "Test Suite 'NTPTimingTests' (passed|failed)" /tmp/opencode/task-030-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-030-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-030-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only files listed above changed
- [ ] Regression list still passes: `R2` count ≥ 102 (expect ≈ 102 after the run;
      QA/BA update `qa/REGRESSION.md`)
- [ ] One commit `play-two/TASK-030: derive playback timing from NTP packets`
      exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- NTP timestamps are 64-bit (seconds + fraction); keep the conversion to
  `TimeInterval` explicit and tested.
- The clock rate is a parameter, not a constant baked into the mapper, so the
  same code serves a different sample rate without a change.
- Do not perform network I/O in this task; the UDP send/receive of NTP packets
  is the caller's responsibility.