---
id: TASK-034-review
task: TASK-034
feature: FEAT-006
verdict: PASS
date: 2026-11-30
attempt: 2
---

# Review — TASK-034 Buffer audio packets with underrun detection

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Inter-arrival delay within configured depth → `underrunCount == 0` | PASS | `test/AudioBufferTests.swift:20-32` builds `AudioBuffer(depth: 4)`, enqueues seq 10/14 (distance exactly 4, the boundary), asserts order `[10,14]`, `underrunCount == 0`, `recordedGaps.isEmpty`. `Test Case '-[PlayTwoTests.AudioBufferTests testDelayWithinDepthDoesNotCountAsUnderrun]' passed (0.004 seconds)` (`/tmp/opencode/task-034-qa-rerun.log:168`; dispatcher run `/tmp/opencode/task-034-test.log:164`). Independent probe also passed distance == depth and distance == depth+1 as the exact boundary: `qa/scratch-audiobuffer/main.swift`, `ALL CHECKS PASSED`. |
| 2 | Gap larger than depth → `underrunCount > 0`, gap recorded, packet not skipped | PASS | `test/AudioBufferTests.swift:35-54`: depth 4, seq 10→20 (distance 10), asserts seq 20 still returned, `underrunCount == 1`, exact `SequenceGap(fromSequence: 10, toSequence: 20, missingPacketCount: 9)`, and an `EventLog` underrun line. `Test Case '-[PlayTwoTests.AudioBufferTests testGapBeyondDepthRecordsUnderrunAndDoesNotSkipPacket]' passed (0.002 seconds)` (`/tmp/opencode/task-034-qa-rerun.log:172`; dispatcher `:168`). Implementation `src/Audio/AudioBuffer.swift:113-126` appends to `gaps` and still returns the packet at `:128-130`. Probe covered wrap 65534→8 and out-of-order arrival. |
| 3 | Empty buffer → `dequeue()` nil and increments `underrunCount` | PASS | `test/AudioBufferTests.swift:56-68`: two empty reads → `nil` + counts 1 then 2; a real packet does not add an underrun. `Test Case '-[PlayTwoTests.AudioBufferTests testEmptyDequeueReturnsNilAndIncrementsUnderrun]' passed (0.002 seconds)` (`/tmp/opencode/task-034-qa-rerun.log:170`; dispatcher `:166`). Implementation `src/Audio/AudioBuffer.swift:108-111` takes the empty branch before any packet removal. Probe repeated the empty case with `depth: 1`. |
| 4 | `AudioBufferTests` passes: suite passed + `Executed 3 tests, with 0 failures` | PASS | `Test Suite 'AudioBufferTests' passed at 2026-11-30 09:12:44.761.` + `Executed 3 tests, with 0 failures (0 unexpected) in 0.008 (0.010) seconds` (`/tmp/opencode/task-034-qa-rerun.log:173-174`, archived `20261130T071149Z-test.log:175-176`). Dispatcher run: `/tmp/opencode/task-034-test.log:169-170` (archived `20261130T065533Z-test.log:171-172`). All three named cases passed in both runs. |

Contract checks beyond the four criteria:

- Depth is a constructor parameter with a pinned default, not a constant: `src/Audio/AudioBuffer.swift:55` `init(depth: Int = AudioBuffer.defaultDepth, eventLog: EventLog? = nil)`, `:34` `defaultDepth = 8`; asserted at `test/AudioBufferTests.swift:17-18` and independently by the probe (`depth: 2` override).
- No decoded PCM stored: `src/Audio/AudioBuffer.swift:46` `private var packets: [UInt16: RTPPacket]`; no reference to `ALACDecoder`, `Data`, `PCM` storage or decoding anywhere in the file besides the documentation comment at `:14`.
- No network, sleeps or real DRM: `grep -nE '^import|URLSession|NWListener|sleep|Thread|Dispatch|FileManager|Process' src/Audio/AudioBuffer.swift` → only `1:import Foundation`; test imports only `Foundation`, `XCTest`, `@testable import PlayTwo` and builds synthetic bytes (`test/AudioBufferTests.swift:1-3,70-83`).
- Minimal collision fix: `git diff -- play-two/src/Audio/ALACDecoder.swift` is exactly one line, `mBuffers: AudioBuffer(` → `mBuffers: CoreAudioTypes.AudioBuffer(` at `src/Audio/ALACDecoder.swift:137`; no decoder logic changed. ALACDecoder's suite is still 3/0 in both runs (see Regressions).
- Scope: developer-owned diff is `src/Audio/ALACDecoder.swift` (one allowed line) plus the two new in-scope files `src/Audio/AudioBuffer.swift`, `test/AudioBufferTests.swift`. `git diff --name-status HEAD` shows no other source/test/manifest change; `project.yml`, `src/Net/`, `src/HAP/`, `src/AirPlay/`, `src/Diagnostics/`, `src/RTSP/`, `src/PlayTwoApp.swift`, `src/ContentView.swift`, `scripts/`, `qa/` and `journal/<role>.md` were untouched by the developer. The dirty `backlog/BOARD.md`, task file and `docs/STATE.md` are BA/dispatcher status edits made before this review; no QA edit to any of them. `journal/<role>.md:2361` contains the required attempt-2 entry — no missing-entry finding this time.
- QA wrote only `qa/reports/TASK-034-review.md`, `qa/REGRESSION.md`, `journal/<role>.md` and the QA-only helper `qa/scratch-audiobuffer/`; no source edit, no commit, no task status/board/state change.

## What I ran

```sh
$ xcodebuild -version
== xcode ==
Xcode 14.2
Build version 14C18
CHECK_EXIT=0
# log: 20261130T071133Z-check.log

$ rsync -a <project> <build-host>:<build-dir>/
ok — log: 20261130T071148Z-sync.log
$ xcodegen generate
Created project at .../play-two/PlayTwo.xcodeproj
# log: 20261130T071149Z-run.log

$ xcodebuild test -scheme PlayTwo \
    'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
    > /tmp/opencode/task-034-qa-rerun.log 2>&1; echo "RERUN_EXIT=$?"
# independent full re-run from synced current sources:
/tmp/opencode/task-034-qa-rerun.log:168: Test Case '-[PlayTwoTests.AudioBufferTests testDelayWithinDepthDoesNotCountAsUnderrun]' passed (0.004 seconds).
/tmp/opencode/task-034-qa-rerun.log:170: Test Case '-[PlayTwoTests.AudioBufferTests testEmptyDequeueReturnsNilAndIncrementsUnderrun]' passed (0.002 seconds).
/tmp/opencode/task-034-qa-rerun.log:172: Test Case '-[PlayTwoTests.AudioBufferTests testGapBeyondDepthRecordsUnderrunAndDoesNotSkipPacket]' passed (0.002 seconds).
/tmp/opencode/task-034-qa-rerun.log:173: Test Suite 'AudioBufferTests' passed at 2026-11-30 09:12:44.761.
/tmp/opencode/task-034-qa-rerun.log:174: Executed 3 tests, with 0 failures (0 unexpected) in 0.008 (0.010) seconds
/tmp/opencode/task-034-qa-rerun.log:116-117: Test Suite 'ALACDecoderTests' passed / Executed 3 tests, with 0 failures
/tmp/opencode/task-034-qa-rerun.log:450: Executed 122 tests, with 0 failures (0 unexpected) in 859.187 (859.273) seconds
/tmp/opencode/task-034-qa-rerun.log:460: ** TEST SUCCEEDED **
/tmp/opencode/task-034-qa-rerun.log:464: RERUN_EXIT=0
# grep -c "Test Case '.*' failed" 20261130T071149Z-test.log -> 0

$ grep -nE "Test Suite 'AudioBufferTests' (passed|failed)" /tmp/opencode/task-034-test.log
/tmp/opencode/task-034-test.log:169: Test Suite 'AudioBufferTests' passed at 2026-11-30 08:56:03.788.
/tmp/opencode/task-034-test.log:170: Executed 3 tests, with 0 failures (0 unexpected) in 0.005 (0.006) seconds
/tmp/opencode/task-034-test.log:446: Executed 122 tests, with 0 failures (0 unexpected) in 802.032 (802.107) seconds
/tmp/opencode/task-034-test.log:456: ** TEST SUCCEEDED **
/tmp/opencode/task-034-test.log:460: TEST_EXIT=0
# dispatcher's archived run: 20261130T065533Z-test.log:171-172, 448

$ ./scripts/mac-build.sh run "$(cat play-two/qa/scratch-audiobuffer/mac-command.txt)" \
    | tee /tmp/opencode/task-034-qa-probe.log; echo "PROBE_EXIT=${PIPESTATUS[0]}"
# standalone swiftc compile of the three real sources + QA probe; 35 PASS lines, e.g.:
PASS: distance == depth (4) counts no underrun
PASS: distance == depth+1 (5) counts one underrun
PASS: distance == depth+1 records exact gap (4 missing slots)
PASS: wrap distance 4 == depth: no underrun
PASS: wrap gap recorded from 65534 to 8
PASS: empty: each empty read increments underrunCount
PASS: reorder: gap from last read, not enqueue order
PASS: depth: constructor overrides default; default = 8
ALL CHECKS PASSED
PROBE_EXIT=0
# log: 20261130T071305Z-run.log

$ git status --short; git diff --name-status HEAD
 M play-two/backlog/BOARD.md
 M play-two/backlog/tasks/TASK-034-buffer-audio-packets-underrun.md
 M play-two/docs/STATE.md
 M play-two/journal/<role>.md
 M play-two/src/Audio/ALACDecoder.swift
?? play-two/src/Audio/AudioBuffer.swift
?? play-two/test/AudioBufferTests.swift
# plus pre-existing qa/scratch-*/ and QA's new qa/scratch-audiobuffer/
$ git diff --check    # no output, exit 0
```

## Findings

1. **MINOR** — `play-two/docs/STATE.md:6` — still reads `**Active task:** TASK-034 (FEAT-006, in-progress, attempt 1)` while the task front matter is `status: in-review`, `attempts: 2`. BA-owned file, no effect on the criteria. Repro: read the line. Smallest fix: BA updates it to in-review/attempt 2 at G4.
2. **MINOR** — `play-two/qa/TEST-PLAN.md` — no `## FEAT-006` section exists; this review used the task's four acceptance criteria as the contract (as TASK-032 and TASK-033 did). Carried process gap, not introduced by TASK-034. Repro: `grep -n '^## FEAT-006' play-two/qa/TEST-PLAN.md` → no output. Smallest fix: BA/PM adds the feature section when FEAT-006 closes.
3. **MINOR** — `play-two/test/AudioBufferTests.swift:7-10` — the "inter-arrival delay" is modelled as a deterministic sequence/timestamp gap, not wall-clock time. Documented in the test and consistent with the task note that the buffer is keyed by sequence/timestamp; it makes the suite fast and deterministic. Repro: read the fixture comments and `packet(sequence:timestamp:)` at `:70-83`. Smallest fix: none required for this task; BA may state the packet-interval interpretation in the task text if a wall-clock buffer is intended later.
4. **MINOR** — `play-two/src/Audio/AudioBuffer.swift:115` — forward jumps larger than `UInt16.max / 2` are classified as late retransmissions and produce no underrun (documented at `:11-12`, RTP half-range convention). No criterion or test covers that region. Repro: enqueue seq 0, dequeue, then enqueue/dequeue seq 40000 with depth 8 → `underrunCount == 0`. Smallest fix: only if the BA wants the literal "any jump > depth" rule; otherwise keep the RTP policy and document it in the task.

No BLOCKER or MAJOR finding. No flakiness: two clean full-bundle runs, both 122/0 with zero failed cases.

## Regressions

From `qa/REGRESSION.md`, using the independent re-run log `/tmp/opencode/task-034-qa-rerun.log` and archived `20261130T071149Z-test.log`:

- **R2: pass — high-water raised 119 → 122.** `Executed 122 tests, with 0 failures`, `** TEST SUCCEEDED **`, `RERUN_EXIT=0`, zero `Test Case ... failed` lines. 122 = 119 (TASK-033) + 3 new `AudioBufferTests`. Dispatcher run independently also 122/0 (`/tmp/opencode/task-034-test.log:446,456,460`).
- **R1: pass.** `sync` + `xcodegen generate` + full simulator `test` all exit 0 with `** TEST SUCCEEDED **`; build evidence is implicit in the test bundle.
- **R3: pass (static).** `grep -c 'packages:' play-two/project.yml` → 0; `iOS: "15.0"` at line 13; `schemes: PlayTwo:`; `DEVELOPMENT_TEAM` count 0.
- **R4: pass.** `HAPServerTests` 10 passed (`grep -c` → 10) and `ReceiverListenerTests` 4 passed in the 122/0 bundle; `HAPServer.route` unchanged in this diff.
- **R5: pass.** `grep -rnE 'XCTSkip|\.skip' play-two/test` → `no skips`; `.gitignore` still ignores `*.xcodeproj/` and `build/`.
- **R6: one-off mutation probe, not run** — no display-name or scaffold change in this task.
- **R7: pass (static).** no `AirPlayReceiver`, no `bundleIdPrefix`/`CFBundleDisplayName`, plists ignored by `git check-ignore`.
- **R8: pass.** `AirPlayTXTRecordTests` 8 passed; constant and bit 38 unchanged.
- **R9–R21: pass.** All named suites passed in the same 122/0 bundle (26 suites passed, zero failed cases); no file of those features was touched.
- **R22 (ALACDecoder): pass — 3/0.** `Test Suite 'ALACDecoderTests' passed at 2026-11-30 09:12:44.628` + `Executed 3 tests, with 0 failures` (`/tmp/opencode/task-034-qa-rerun.log:116-117`); the one-line `CoreAudioTypes.AudioBuffer` qualification did not change decoder behaviour.
- **R23 (new): pass.** Bounded jitter buffer behaviour verified by the three unit tests plus the independent boundary probe; added to `qa/REGRESSION.md` this turn.

## Unverifiable on this host

None for the criteria. No iOS/Swift/Xcode exists on this Linux host (`docs/STACK.md`); all execution evidence is real build output quoted above from the Mac over SSH. Device-level AirPlay audio playback, iOS 15.0 runtime behaviour and live DRM keys are out of scope for this buffer task and remain human/feature-level items.

## Verdict

`PASS` — all four criteria have evidence from a clean, independent full-suite re-run (122/0) plus a 35-assertion boundary probe, the collision fix is a single allowed line, no regression moved and no BLOCKER/MAJOR finding exists.

**Verdict:** PASS

**Next:** BA gate G4 — read this report and the one-line decoder diff, update `docs/STATE.md` (finding 1), then commit `play-two/TASK-034: buffer audio packets with underrun detection` and mark the task done.
