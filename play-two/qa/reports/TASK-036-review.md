---
id: TASK-036-review
task: TASK-036
feature: FEAT-006
verdict: PASS   # PASS | FAIL | BLOCKED
date: 2026-12-05
attempt: 1
---

# Review — TASK-036 Expose the real FairPlay stream key to the audio pipeline

Independent verification of attempt 1. I read the two scoped files, the real
`PlayFairSession`/`FairPlay` boundary, the developer's log, and ran the full
clean cycle myself (`check` → `sync` → `xcodegen generate` → exact test command
→ `build iphonesimulator`). The full suite passed **first time** in my run:
`Executed 130 tests, with 0 failures`, `** TEST SUCCEEDED **`, exit 0.

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Real `PlayFairSession` after `setup`/`handshake`; its 16-byte `decrypt` output wrapped in `StreamKey` is exactly 16 bytes equal to that output | PASS | `test/StreamKeyTests.swift:13-32` constructs `try FairPlay.Session()` (`FairPlay.swift:5-6` aliases `Session = PlayFairSession`), sends a 16-byte setup (`:16-19`), 164-byte handshake (`:21-23`), then `session.decrypt(input: Data(count: 72))` (`:25`), asserts `decrypted.count == 16` (`:26`), wraps it (`:28`) and asserts `key.bytes.count == 16` + `key.bytes == decrypted` (`:30-31`). Source stores the wrapped `Data` unchanged: `src/Audio/StreamKey.swift:31-37` (`self.bytes = bytes`). Test passed: `/tmp/opencode/task-036-qa-test.log:524-525` — `testRealSessionDecryptOutputIsWrappedUnchanged ... passed (0.001 seconds)`. No fake crypto: the test drives the compiled C session (`PlayFairSession.swift:33-110` calls `fairplay_setup`/`_handshake`/`_decrypt`). |
| 2 | 0, 15 or 17 bytes throw `StreamKey.Error.invalidLength(expected: 16, actual:)` and store no key bytes | PASS | `test/StreamKeyTests.swift:34-47` loops `[0, 15, 17]`, requires `XCTFail` if construction succeeds (`:38-39`), asserts `key == nil` (`:41`) and the exact error `(expected: 16, actual: length)` (`:42-44`). The guarantee is by construction in `src/Audio/StreamKey.swift:31-37`: the `guard` throws **before** `self.bytes = bytes`, so no instance and no retention on rejection. Test passed: `/tmp/opencode/task-036-qa-test.log:520-521` — `testInvalidLengthsAreRejectedAndRetainNoKey ... passed (0.003 seconds)`. |
| 3 | Neither scoped file references `FairPlay.placeholderAudio` as a key source; placeholder stays only in the demo helper | PASS | `grep -n "placeholderAudio" play-two/src/Audio/StreamKey.swift play-two/test/StreamKeyTests.swift` → no match, printed `no placeholder in StreamKey path`. Whole-tree grep still finds the placeholder only at `src/RTSP/FairPlay.swift:12` (definition) and `test/FairPlayTests.swift:101` (its own DEC-020 test), untouched by this task. `src/Audio/StreamKey.swift` imports only `Foundation` (`:1`) and has no crypto, logger or print call (`grep -nE "print\(|NSLog|os_log|Logger|CryptoKit"` → only the `Foundation` import line). `test/StreamKeyTests.swift` imports only `Foundation`/`XCTest`/`@testable PlayTwo` (`:1-3`) and prints nothing. |
| 4 | `StreamKeyTests` passes: `Test Suite 'StreamKeyTests' passed` + `Executed 3 tests, with 0 failures` | PASS | My run, exact command: `/tmp/opencode/task-036-qa-test.log:526-527` — `Test Suite 'StreamKeyTests' passed at 2026-12-05 18:52:29.221.` / `Executed 3 tests, with 0 failures (0 unexpected) in 0.005 (0.006) seconds`; all three cases at `:520-525`. Full bundle `:551,553` `Executed 130 tests, with 0 failures`, `:561 ** TEST SUCCEEDED **`, `TEST_EXIT=0`; archive `20261205T163842Z-test.log`. |

The three tests cover the three required cases: real-session wrap (1), invalid
lengths (2), and opaque pass-through/no audio-as-key (extra hardening:
`test/StreamKeyTests.swift:49-64` uses WAV-like bytes and expects rejection).

## What I ran

From the workspace root, one clean cycle, independent of the developer's run:

```sh
$ xcodebuild -version
Xcode 14.2 / Build version 14C18 / macOS 12.7.6 / x86_64
CHECK_EXIT=0        # 20261205T163831Z-check.log

$ rsync -a <project> <build-host>:<build-dir>/
SYNC_EXIT=0         # 20261205T163838Z-sync.log

$ xcodegen generate
Created project at .../play-two/PlayTwo.xcodeproj
GEN_EXIT=0          # 20261205T163839Z-run.log

$ xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
    | tee /tmp/opencode/task-036-qa-test.log; echo "TEST_EXIT=${PIPESTATUS[0]}"
TEST_EXIT=0         # archive 20261205T163842Z-test.log
```

Selected lines of `/tmp/opencode/task-036-qa-test.log`:

```text
520:Test Case '-[PlayTwoTests.StreamKeyTests testInvalidLengthsAreRejectedAndRetainNoKey]' started.
521:Test Case '-[PlayTwoTests.StreamKeyTests testInvalidLengthsAreRejectedAndRetainNoKey]' passed (0.003 seconds).
522:Test Case '-[PlayTwoTests.StreamKeyTests testKeyIsAnOpaqueCarrierAndAudioBytesAreNotAccepted]' started.
523:Test Case '-[PlayTwoTests.StreamKeyTests testKeyIsAnOpaqueCarrierAndAudioBytesAreNotAccepted]' passed (0.001 seconds).
524:Test Case '-[PlayTwoTests.StreamKeyTests testRealSessionDecryptOutputIsWrappedUnchanged]' started.
525:Test Case '-[PlayTwoTests.StreamKeyTests testRealSessionDecryptOutputIsWrappedUnchanged]' passed (0.001 seconds).
526:Test Suite 'StreamKeyTests' passed at 2026-12-05 18:52:29.221.
527:	 Executed 3 tests, with 0 failures (0 unexpected) in 0.005 (0.006) seconds
551:	 Executed 130 tests, with 0 failures (0 unexpected) in 793.471 (793.548) seconds
561:** TEST SUCCEEDED **
```

`grep -c "Test Case '.*' failed"` → **0**. `XCTSkip`/`.skip` in `play-two/test`
→ none.

Build/regression preamble:

```sh
$ xcodebuild build -scheme PlayTwo -sdk iphonesimulator
** BUILD SUCCEEDED **   # 20261205T165258Z-build.log:384
app bundle: .../build/Build/Products/Debug-iphonesimulator/PlayTwo.app
R1_EXIT=0

$ xcodebuild -list -project PlayTwo.xcodeproj && grep -o "IPHONEOS_DEPLOYMENT_TARGET = [0-9.]*;" PlayTwo.xcodeproj/project.pbxproj
Schemes: PlayTwo; Targets PlayTwo, PlayTwoTests; IPHONEOS_DEPLOYMENT_TARGET = 15.0; (×2)
R3MAC_EXIT=0            # 20261205T165321Z-run.log
```

## Report honesty / flake check

The developer disclosed one earlier failed invocation. I read the preserved log
rather than trusting the summary:

- `/tmp/opencode/task-036-test-first-attempt.log:587,631,675,720` — four
  `Restarting after unexpected exit, crash, or test timeout in HAPPairSetupTests.*`;
  `:998-1002` lists exactly those four failing tests; `:988` `Executed 130
  tests, with 4 failures`; `:1004 ** TEST FAILED **`.
- No StreamKey failure appears in that log, and `StreamKeyTests` passed 3/3
  there too (`:958-963`).

So the four failures are simulator restart/timeout events in pre-existing SRP
tests, not assertions and not caused by the two new files. My own run of the
identical command was clean on the first attempt, so no retry was needed. The
flake remains a known environmental risk (already recorded in R2/R17 history)
and is not a task defect.

## Scope

`git status -uall` shows the task's developer-owned additions are exactly
`play-two/src/Audio/StreamKey.swift` and `play-two/test/StreamKeyTests.swift`
plus the allowed `journal/<role>.md` entry. `git diff --stat` shows no change to
`src/RTSP/`, `src/Net/`, `src/HAP/`, `src/AirPlay/`, `src/Diagnostics/`,
`project.yml`, `scripts/`, `docs/` or `qa/` by the developer. The
`backlog/BOARD.md`, `backlog/tasks/TASK-036-*.md` and `docs/STATE.md` edits are
BA/PM lifecycle writes (`approved → in-review`, `attempts 1`, owner
`developer`), not developer changes. The untracked
`src/FairPlayC/v2-source-notice.md` and `qa/scratch-*` are pre-existing TASK-038
and QA artifacts respectively. No scope violation.

## Findings

None. No defect, no unmet criterion, no regression. Two non-blocking notes:

1. The "retains no key bytes" half of criterion 2 is asserted through a local
   `key` that cannot be non-nil after a throwing initialiser
   (`test/StreamKeyTests.swift:36-41`); the real guarantee is the source order
   `guard … throw` before `self.bytes = bytes` (`src/Audio/StreamKey.swift:31-37`).
   Source inspection closes it; the test is not weakened, just tautological on
   that one assertion.
2. Criterion 1 pins equality of the wrap, not the entropy/content of the
   decrypt output; the task explicitly scopes this to the synthetic-input
   boundary, and `testKeyIsAnOpaqueCarrierAndAudioBytesAreNotAccepted` prevents a
   constant/ignoring implementation from passing unnoticed.

## Regressions

Run from the workspace root against the same 130/0 bundle and static checks:

- **R1** pass — `** BUILD SUCCEEDED **`, `.app` at
  `build/Build/Products/Debug-iphonesimulator/PlayTwo.app`
  (`20261205T165258Z-build.log:384`, `R1_EXIT=0`).
- **R2** pass — `Executed 130 tests, with 0 failures`
  (`/tmp/opencode/task-036-qa-test.log:551,553`), `** TEST SUCCEEDED **` (`:561`),
  0 failed cases. Count 130 ≥ the 127 high-water and equals the task's expected
  130. High-water raised to **130** in `qa/REGRESSION.md`.
- **R3** pass — static: `packages:` 0, `iOS: "15.0"` at `project.yml:13`, scheme
  `PlayTwo`, `DEVELOPMENT_TEAM` 0; Mac: scheme `PlayTwo`, both targets,
  `IPHONEOS_DEPLOYMENT_TARGET = 15.0` ×2.
- **R4** pass — `HAPServerTests` 10/10, `ReceiverListenerTests` 4/4 in the
  bundle; static routes at `src/HAP/HAPServer.swift:134-145`, no fixed reply in
  `ReceiverListener.swift`.
- **R5** pass — `no skips`; `*.xcodeproj/` and `build/` in `.gitignore`.
- **R7** pass — no `AirPlayReceiver`, `bundleIdPrefix` 0, `CFBundleDisplayName`
  0, both Info.plists gitignored.
- **R8** pass — `AirPlayTXTRecordTests` 8/8; features constant at
  `src/AirPlay/AirPlayTXTRecord.swift:23`; bit 38 `True`.
- **R9** pass — `ReceiverStatusTests` 5/5.
- **R10** pass — `AppStateTests` 5/5.
- **R11** pass — `EventLogExportTests` 3/3.
- **R12/R13/R14** pass — `SRPTests` 14/14, including
  `testVerifyRoundTrip`, `testVerifyTamperedM1ReturnsNil`,
  `testVerifyRejectsDegenerateA`.
- **R15–R24** pass — their suites are green in the same 130/0 bundle
  (`HAPPairVerifyTests` 4, `FairPlayTests` 7, `StreamTransportTests` 3,
  `PlaybackTimingTests`+`NTPTimingTests` 6, `RTPPacketTests` 4,
  `RetransmitRequestTests` 3, `ALACDecoderTests` 3, `AudioBufferTests` 3,
  `AudioOutputTests` 3; `HAPPairSetupTests` 4). No suite failed.
- **R25** pass — all eight v2-notice literals present (10 matching lines);
  `git diff --stat -- src/FairPlayC/source-notice.md` empty.
- **R6** not run — one-off mutation probe; the display-name contract did not
  change in this task.
- **R26** added in `qa/REGRESSION.md` for the newly verified stream-key
  boundary.

## Unverifiable on this host

- Real DRM material, a real AirPlay stream and the RTSP `SETUP` call site are
  out of scope by task/DEC-022: the test uses synthetic request bytes and the
  real C session only. The key's actual decrypt value is not a human-observable
  criterion here.
- Device playback and the Apple TV observations remain human-only. Nothing
  criterion-relevant is unverified.

## Verdict

All four acceptance criteria have direct evidence from my own clean simulator
run and from source inspection; every regression row I can run on this host is
green; only the two scoped files (plus the allowed dev journal) were added; the
disclosed earlier failure is confirmed to be an unrelated simulator
restart/timeout flake. No finding blocks the task.

**Verdict:** PASS

**Next:** BA gate G4 — read this report, confirm scope and the 130/0 log, then
commit as `play-two/TASK-036: expose the real FairPlay stream key`.
