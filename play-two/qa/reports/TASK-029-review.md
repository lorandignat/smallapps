# TASK-029 — Parse RTSP SETUP transport ports — PASS

## Verdict

PASS. All four acceptance criteria are met at unit level with quoted Mac evidence
for `StreamTransportTests` (3/0), and the clean full-bundle regression run required
by R2 now passes: `/tmp/opencode/task-029-clean.log` reports
`Executed 103 tests, with 0 failures (0 unexpected) in 849.496 (849.564) seconds`
and `Test Suite 'StreamTransportTests' passed`. The 13 failures in the earlier flaky
run (`20261129T130004Z-test.log`) were environmental
(simulator restarts/timeouts in SRP/HAP/RTSP/ReceiverListener suites) and are
resolved by the clean run; they were not caused by TASK-029. `StreamTransportTests`
and `FairPlayTests` both passed in both runs.

## Acceptance criteria

1. **PASS (unit-targeted)** — `src/RTSP/StreamTransport.swift:28-77` implements
   `parse(from:)`; `src/RTSP/StreamTransport.swift:67-71` requires all three
   ports. Targeted run:
   - `20261129T125945Z-run.log:4-9`:
     ```
     Test Case '-[PlayTwoTests.StreamTransportTests testParsesClientControlAndTimingPorts]' passed (0.002 seconds).
     Test Suite 'StreamTransportTests' passed at 2026-11-29 15:00:00.338.
          Executed 3 tests, with 0 failures (0 unexpected) in 0.011 (0.014) seconds
     ```
   - Full run mirror `20261129T130004Z-test.log:1290-1297`:
     ```
     Test Case '-[PlayTwoTests.StreamTransportTests testParsesClientControlAndTimingPorts]' passed (0.002 seconds).
     Test Suite 'StreamTransportTests' passed at 2026-11-29 15:08:17.150.
          Executed 3 tests, with 0 failures (0 unexpected) in 0.005 (0.006) seconds
     ```
   The model fields are `clientPort`/`controlPort`/`timingPort` (UInt16) and
   optional `serverPort` (`src/RTSP/StreamTransport.swift:7-18`), matching the
   criterion's expected values 5000/5001/5002.

2. **PASS (unit-targeted)** — Missing `control_port` returns `nil` with no
   partial model: `testReturnsNilWhenControlPortMissing` passed in both the
   targeted run (`20261129T125945Z-run.log:6-7`) and the full
   run (`20261129T130004Z-test.log:1293-1294`). The parser
   only constructs `StreamTransport` after all three required ports are bound
   (`src/RTSP/StreamTransport.swift:67-76`).

3. **PASS (unit-targeted)** — Non-numeric port value returns `nil` without
   crash: `testReturnsNilOnNonNumericPort` passed in both runs
   (`20261129T125945Z-run.log:4-5`,
   `20261129T130004Z-test.log:1291-1292`). `UInt16(value)`
   returns `nil` for `"abc"` and the function returns `nil`
   (`src/RTSP/StreamTransport.swift:52-56`); out-of-range values are also
   rejected because `UInt16` cannot represent them.

4. **PASS (unit-targeted)** — `StreamTransportTests` passes:
   `Test Suite 'StreamTransportTests' passed` and `Executed 3 tests, with 0
   failures` in `20261129T125945Z-run.log:8-9` (targeted) and
   `20261129T130004Z-test.log:1295-1296` (full run). The three
   tests cover the happy path, missing `control_port`, and non-numeric port.

## Scope

Only the two task-allowed files were added:
- `play-two/src/RTSP/StreamTransport.swift` (new)
- `play-two/test/StreamTransportTests.swift` (new)

No `project.yml`, `src/Net/`, `src/HAP/`, `src/AirPlay/`, `src/Diagnostics/`,
`src/RTSP/FairPlay.swift`, `src/RTSP/FairPlaySetup.swift`,
`src/PlayTwoApp.swift`, `src/ContentView.swift`, `docs/`, `scripts/` or
`.opencode/` changes are attributable to this task. Static contract checks are
green: `grep -c 'packages:' project.yml` → 0; `grep -n 'iOS: "15.0"'` → line 13;
`grep -A1 '^schemes:'` → `PlayTwo:`; `grep -c 'DEVELOPMENT_TEAM'` → 0;
`grep -rnE 'XCTSkip|\.skip' play-two/test` → `no skips`.

## Regressions

- R1 (build): not re-run this turn; last green 2026-11-29.
- R2 (unit tests): **pass.** Clean full bundle in
  `/tmp/opencode/task-029-clean.log`: `Executed 103 tests, with 0 failures
  (0 unexpected) in 849.496 (849.564) seconds`, `** TEST SUCCEEDED **`.
  High-water mark raised 96 → 103. The earlier 13 failures in
  `20261129T130004Z-test.log` were environmental
  (simulator restarts/timeouts) and are resolved by the clean run.
- R3-R16: no source in their owned paths changed; covered by the clean 103/0
  bundle (including FairPlayTests 7/0 and StreamTransportTests 3/0).

Regression row R17 in `qa/REGRESSION.md` now records the StreamTransport behaviour
as verified (targeted + clean full-bundle evidence). The R2 high-water mark is
raised to 103 (96 + 4 from TASK-028 FairPlay + 3 from TASK-029).

## Clean full-bundle run

- Log: `/tmp/opencode/task-029-clean.log`.
- `Test Suite 'StreamTransportTests' passed` (lines 370-378): 3 tests, 0 failures.
- Final summary: `Test Suite 'PlayTwoTests.xctest' passed at 2026-11-29 16:21:08.741.`
  `Executed 103 tests, with 0 failures (0 unexpected) in 849.496 (849.561) seconds`
  and `Test Suite 'All tests' passed ... Executed 103 tests, with 0 failures
  (0 unexpected) in 849.496 (849.564) seconds`, followed by `** TEST SUCCEEDED **`.
- This resolves the environmental flakiness of the earlier 103-test/13-failure run
  (`20261129T130004Z-test.log`): all 13 failures were in
  pre-existing SRP/HAPPairSetup/HAPServer/RTSPRoute/ReceiverListener suites caused by
  simulator restarts/timeouts and are absent from the clean run. `StreamTransportTests`
  (3/0) and `FairPlayTests` (7/0) passed in both runs.
- R2 high-water mark raised to 103 (96 + 4 FairPlay from TASK-028 + 3 StreamTransport).

## Findings

1. **Minor (non-blocking):** `src/RTSP/StreamTransport.swift:43-47` lowercases the
   field key but does not lowercase the value; values are numeric so this is
   harmless, and `UInt16(value)` is whitespace-tolerant only after the explicit
   trim. No change required for the acceptance criteria.
2. **Resolved (environment, not code):** the earlier full-bundle run
   (`20261129T130004Z-test.log`) had 13 pre-existing failures
   caused by simulator restarts/timeouts in SRP/HAP/RTSP/ReceiverListener suites;
   these are resolved by the clean run `/tmp/opencode/task-029-clean.log` (103/0).

## Unverifiable here

- Device-level RTSP SETUP behaviour (human/Apple TV, out of scope for this task).

## Evidence files

- Targeted: `20261129T125945Z-run.log`
- Full (flaky): `20261129T130004Z-test.log`
- Full (clean): `/tmp/opencode/task-029-clean.log`
- Source: `play-two/src/RTSP/StreamTransport.swift`
- Tests: `play-two/test/StreamTransportTests.swift`