---
id: TASK-029
title: Parse RTSP SETUP transport ports
feature: FEAT-006
status: done
attempts: 1
owner: null
depends_on: [TASK-022]
estimate: small
---

# TASK-029 — Parse RTSP SETUP transport ports

## Goal

A parser extracts the control, timing and audio (client) ports from an RTSP
`SETUP` request's `Transport` header into a typed model, so the UDP receivers
can bind the ports the Apple TV expects.

## Context for the developer

- Where it lives: `src/RTSP/StreamTransport.swift` (new),
  `test/StreamTransportTests.swift` (new).
- Interfaces it may touch: `RTSPRequest` from TASK-022; `Foundation`.
- Files in scope (2): the two above.
- Explicitly **do not** touch: `project.yml`, `src/Net/`, `src/HAP/`,
  `src/AirPlay/`, `src/Diagnostics/`, `src/RTSP/FairPlay.swift`,
  `src/RTSP/FairPlaySetup.swift`, `src/PlayTwoApp.swift`,
  `src/ContentView.swift`, `docs/`, `qa/`, journals other than
  `journal/<role>.md`, `scripts/`, `.opencode/`.
- The `Transport` header form follows the AirPlay 2/RAOP SETUP exchange: a
  semicolon-separated list containing `client_port`, `control_port` and
  `timing_port` (and optionally `server_port`). Field names and encoding come
  from a recorded fixture or the reference behaviour, not invented.

## Acceptance criteria

1. [ ] Given an `RTSPRequest` parsed from a SETUP whose `Transport` header is
       `RTP/AVP/UDP;unicast;client_port=5000;control_port=5001;timing_port=5002`,
       when `StreamTransport.parse(from:)` runs, then it returns a non-nil
       model with `clientPort == 5000`, `controlPort == 5001` and
       `timingPort == 5002`.
2. [ ] Given a SETUP whose `Transport` header omits `control_port`, when
       parsed, then it returns `nil` and produces no partial model.
3. [ ] Given a `Transport` header with a non-numeric port value, when parsed,
       then it returns `nil` with no crash.
4. [ ] `StreamTransportTests` passes: `Test Suite 'StreamTransportTests' passed`
       and `Executed 3 tests, with 0 failures` — covering the three cases above.

## Verification commands

```sh
# on this host
ls play-two/src/RTSP play-two/test

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-029-test.log
grep -E "Test Suite 'StreamTransportTests' (passed|failed)" /tmp/opencode/task-029-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-029-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-029-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only files listed above changed
- [ ] Regression list still passes: `R2` count ≥ 99 (expect ≈ 99 after the run;
      QA/BA update `qa/REGRESSION.md`)
- [ ] One commit `play-two/TASK-029: parse RTSP SETUP transport ports` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- Keep the model narrow: only the ports the receivers need (`clientPort`,
  `controlPort`, `timingPort`, and `serverPort` if the fixture provides it).
  Do not build a general RTSP transport parser.
- Port values are `UInt16`-compatible integers; reject out-of-range values.
- If the Apple TV transports the ports in the SETUP body rather than the
  `Transport` header, record the source in the test comment and adjust the
  parser; do not silently accept both shapes without a fixture.