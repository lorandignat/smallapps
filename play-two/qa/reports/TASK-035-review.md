---
id: TASK-035-review
task: TASK-035
feature: FEAT-006
verdict: PASS   # PASS | FAIL | BLOCKED
date: 2026-11-30
attempt: 2
---

# Review — TASK-035 Play PCM buffers through the phone speaker

This is the attempt-2 (rework) verification. No attempt-1 review file exists;
the attempt-1 developer record is at `journal/<role>.md:2532-2606`. The three
criteria were re-verified from the current files on disk, independently of that
record, with a targeted `xcodebuild` run through build.

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Fresh `AudioOutput`: `isPlaying == false`, `queuedCount == 0` | PASS | `src/Audio/AudioOutput.swift:122-123` initialises `playing = false`, `queued = 0`; `init` at `:131-148` prepares neither session nor engine. `testFreshOutputIsIdleWithEmptyQueue` (`test/AudioOutputTests.swift:14-24`) passed — `/tmp/opencode/task-035-qa-targeted.log:108`: `Test Case '-[PlayTwoTests.AudioOutputTests testFreshOutputIsIdleWithEmptyQueue]' passed (0.004 seconds).` The test also asserts `engine.preparedFormat == nil` and `session.events.isEmpty` (`:22-23`), so "idle" is not met by accident. |
| 2 | After `start()`, non-empty PCM `schedule(_:)` gives `queuedCount > 0`, no throw | PASS | `AudioOutput.swift:156-178` sets `.playback`/`.default`, `setActive(true)`, prepares/starts/plays; `:184-221` rejects empty/misaligned data, converts Int16 LE → float32 (`/32768`, `:201`) and increments `queued` (`:211`). `XCTAssertNoThrow` at `test/AudioOutputTests.swift:31,38`, `XCTAssertGreaterThan` at `:39`. `/tmp/opencode/task-035-qa-targeted.log:110`: `Test Case '-[PlayTwoTests.AudioOutputTests testStartSchedulesNonEmptyPCMWithoutError]' passed (0.034 seconds).` Session events pinned at `:33-36`; format 44.1 kHz at `:41`. |
| 3 | `stop()` after scheduling gives `isPlaying == false`, `queuedCount == 0` | PASS | `AudioOutput.swift:224-237` stops node/engine, deactivates the session when it was active, and zeroes `playing`/`queued` with a generation bump. Assertions at `test/AudioOutputTests.swift:56-60`. `/tmp/opencode/task-035-qa-targeted.log:112`: `Test Case '-[PlayTwoTests.AudioOutputTests testStopAfterSchedulingClearsPlayingAndQueue]' passed (0.037 seconds).` |
| 4 | `AudioOutputTests` passes: `Test Suite 'AudioOutputTests' passed` + `Executed 3 tests, with 0 failures` | PASS | My run: `/tmp/opencode/task-035-qa-targeted.log:113-114` — `Test Suite 'AudioOutputTests' passed at 2026-11-30 13:11:01.092.` / `Executed 3 tests, with 0 failures (0 unexpected) in 0.075 (0.078) seconds`; `:126` `** TEST SUCCEEDED **`, `QA_TARGETED_RC=0`. Full-suite log `/tmp/opencode/task-035-test.log:100-101` — `Test Suite 'AudioOutputTests' passed at 2026-11-30 12:48:25.325.` / `Executed 3 tests, with 0 failures (0 unexpected) in 0.086 (0.088) seconds`. |

## What I ran

Preamble — bridge and tree, from the workspace root:

```sh
$ xcodebuild -version          # rc=0; log 20261130T110958Z-check.log
== xcode ==
Xcode 14.2
Build version 14C18
$ rsync -a <project> <build-host>:<build-dir>/  # SYNC_RC=0; 20261130T111026Z-sync.log
$ xcodegen generate
Created project at <workspace>play-two/PlayTwo.xcodeproj
XCODEGEN_RC=0
```

Independent targeted re-run (my own, not the developer's):

```sh
$ xcodebuild -project PlayTwo.xcodeproj -scheme PlayTwo -destination "platform=iOS Simulator,name=iPhone 14,OS=16.2" -derivedDataPath "play-two/build" -only-testing:PlayTwoTests/AudioOutputTests test > /tmp/opencode/task-035-qa-targeted.log 2>&1; echo "QA_TARGETED_RC=$?"
QA_TARGETED_RC=0
```

Selected lines of `/tmp/opencode/task-035-qa-targeted.log`:

```text
113:Test Suite 'AudioOutputTests' passed at 2026-11-30 13:11:01.092.
114:	 Executed 3 tests, with 0 failures (0 unexpected) in 0.075 (0.078) seconds
126:** TEST SUCCEEDED **
```

Full-suite evidence already on disk (developer's clean run, not re-executed here —
14-minute suite; my targeted run covers this task's criteria independently):

```text
/tmp/opencode/task-035-test.log:100:Test Suite 'AudioOutputTests' passed at 2026-11-30 12:48:25.325.
/tmp/opencode/task-035-test.log:101:	 Executed 3 tests, with 0 failures (0 unexpected) in 0.086 (0.088) seconds
/tmp/opencode/task-035-test.log:150:Test Suite 'FairPlayTests' passed at 2026-11-30 12:48:25.418.
/tmp/opencode/task-035-test.log:151:	 Executed 7 tests, with 0 failures (0 unexpected) in 0.019 (0.022) seconds
/tmp/opencode/task-035-test.log:382:	 Executed 127 tests, with 0 failures (0 unexpected) in 832.961 (833.055) seconds
/tmp/opencode/task-035-test.log:392:** TEST SUCCEEDED **
/tmp/opencode/task-035-test.log:396:TEST_EXIT=0
```

Build and scope checks on this host:

```sh
$ xcodebuild build -scheme PlayTwo -sdk iphonesimulator   # BUILD_RC=0
20261130T111159Z-build.log:331:** BUILD SUCCEEDED **
$ git status --short
 M play-two/backlog/BOARD.md
 M play-two/backlog/tasks/TASK-035-play-pcm-phone-speaker.md
 M play-two/journal/<role>.md
?? play-two/src/Audio/AudioOutput.swift
?? play-two/test/AudioOutputTests.swift
```

The two modified backlog files are BA/PM lifecycle writes (`status: in-progress →
in-review`, `attempts: 1 → 2`, matching BOARD rows); `journal/<role>.md` is
developer-owned. No FairPlay, RTSP, `project.yml`, `src/HAP/`, `src/Net/`,
`src/Diagnostics/`, `PlayTwoApp.swift` or `ContentView.swift` file appears in
`git status`; the two scoped files are the only source/test additions.

## Findings

1. **MINOR** — `src/Audio/AudioOutput.swift:41-51` — the production
   `CoreAudioOutputEngine.prepare` connect path is not exercised by any test:
   the headless simulator deadlocks merely constructing a real engine, so
   `AudioOutputTests` injects `FakeEngine` and only pins `preparedFormat.sampleRate
   == 44100` (`test/AudioOutputTests.swift:41`). Repro: call `AudioOutput()` and
   `start()` on the simulator host; the developer recorded
   `~AURemoteIO: Mach message timeout. Apparently deadlocked. Aborting now.`
   Smallest acceptable fix: the human's audible-output observation on the
   iPhone 6s. This does not fail a criterion — the task notes explicitly scope
   simulator proof to construction and scheduling.
2. **MINOR** — `src/Audio/AudioOutput.swift:185-189,206-209` — `schedule(_:)`
   throws `.emptyPCM`, `.misalignedPCM` and `.notStarted`, but no test asserts
   those error paths; only the non-empty happy path is pinned. Repro: call
   `schedule(Data())`, an odd-byte-count `Data`, or `schedule` before `start()`.
   Smallest acceptable fix: add tests if the BA wants that error contract pinned.
   Criterion 2 is explicitly limited to a non-empty buffer after `start()`, so
   this is not a criterion failure.
3. **MINOR** — the developer reports 12 simulator host restarts in two earlier
   full-suite runs (HAP/RTSP/SRP/network) plus a CoreAudio deadlock, cleared by
   `xcrun simctl shutdown all`. The archived clean run and my targeted run both
   have zero restarts and zero failed cases. Environmental, not a code defect;
   recorded so a future flaky run is not mistaken for a regression.

## Regressions

- **R2** (full bundle): `/tmp/opencode/task-035-test.log:382,384` `Executed 127
  tests, with 0 failures` for both `PlayTwoTests.xctest` and `All tests`;
  `:392 ** TEST SUCCEEDED **`, `:396 TEST_EXIT=0`. 127 ≥ the 122 high-water mark
  and ≥ the task's ≥125 threshold; `grep -c "Test Suite '.*' failed|Test Case
  '.*' failed"` → 0. R2 high-water raised to 127 in `qa/REGRESSION.md`.
- **R16 / FairPlay boundary (DEC-022)**: `:150-151` `Test Suite 'FairPlayTests'
  passed`, `Executed 7 tests, with 0 failures`. No FairPlay-related error appears
  in the clean log, and no FairPlay file or path is modified in the working
  tree. Nothing was repaired or worked around.
- **R17 / RTSP**: `:250 RTSPRequestTests passed`, `:259 RTSPResponseTests
  passed`, `:271 RTSPRouteTests passed`; no RTSP file modified.
- **All other regression suites** each passed once in the same bundle:
  `HAPServerTests`, `ReceiverListenerTests`, `ALACDecoderTests`,
  `AudioBufferTests`, `AudioOutputTests`, `RTPPacketTests`,
  `RetransmitRequestTests`, `AppStateTests`, `ReceiverStatusTests`,
  `EventLogExportTests`, `SRPTests`, `HAPPairVerifyTests`,
  `StreamTransportTests`, `PlaybackTimingTests`, `NTPTimingTests`.
- **R1**: `** BUILD SUCCEEDED **`, app at
  `build/Build/Products/Debug-iphonesimulator/PlayTwo.app`.
- **R3 / R5 / R7 / R8** (static, this host): `packages:` 0; `iOS: "15.0"` at
  `project.yml:13`; scheme `PlayTwo`; `DEVELOPMENT_TEAM` 0; `grep -rnE
  'XCTSkip|\.skip' play-two/test` → `no skips`; `*.xcodeproj/` and `build/` in
  `.gitignore`; no `AirPlayReceiver`, `bundleIdPrefix` 0,
  `CFBundleDisplayName` 0, both Info.plists ignored; `0x3C356BD04A7FCA00` at
  `src/AirPlay/AirPlayTXTRecord.swift:23` with bit 38 `True`.
- **R4 / R6 / R9–R15 / R18–R23**: covered by the suite's zero-failure result;
  no per-task mutation probe was due (R6 runs only when the display-name
  contract changes).

## Unverifiable on this host

- Audible output from the phone speaker — human observation on the iPhone 6s;
  the simulator proves object construction, session calls and scheduling only.
- The real `AVAudioEngine`/`AVAudioSession` render path: the simulator host
  deadlocks constructing an engine, so tests use fakes; no Mac device test was
  run. The `CoreAudioOutputEngine` implementation at
  `src/Audio/AudioOutput.swift:35-70` was read but not executed.
- The two earlier failed full-suite runs described in `journal/<role>.md:2571-2573`
  were not reproduced here; only the archived clean run and my targeted run were
  available.

## Verdict

Every criterion has direct evidence from an independent targeted run and the
archived full-suite run; the regression list is green, the FairPlay owner
boundary was not crossed, and only the two in-scope files were added. The three
MINOR notes are accepted limitations, not criterion or regression failures.

**Verdict:** PASS

**Next:** BA gate G4 — read this report, confirm scope and the 127/0 log, then
commit as `play-two/TASK-035: play PCM buffers through the phone speaker`.
Human to observe audible output on the iPhone 6s at feature close.
