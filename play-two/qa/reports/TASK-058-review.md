---
id: TASK-058-review
task: TASK-058
feature: FEAT-012
verdict: PASS
date: 2026-12-12
attempt: 1
---

# Review — TASK-058 Start and stop the stream pipeline from SETUP/RECORD/TEARDOWN

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given SETUP then RECORD, the spy pipeline's `start` is called once with the session's `PayloadKey` and ports. | PASS | **Implementation:** a successful `SETUP` stores the pipeline from `streamPipelineFactory(payloadKey, ports.0, ports.1, ports.2)` (`src/RTSP/RTSPRouter.swift:316-330`), taking `session.payloadKey` and `session.serverPorts` (`src/RTSP/RTSPTransportSession.swift:60,113`); `RECORD` starts it once, guarded by `streamPipelineStarted` (`src/RTSP/RTSPRouter.swift:380-385`). **Checked-in tests:** `testSetupThenRecordStartsPipelineOnceWithKeyAndPorts` (`test/RTSPStreamPipelineTests.swift:15-34`) asserts `startCount == 0` after `SETUP` (so it is not started early), the factory key equals the exact 32-byte `PayloadKey`, the ports are `(7000, 7001, 7002)`, and `startCount == 1` after `RECORD`. `testRepeatedRecordStartsPipelineOnlyOnce` (`:36-46`) sends `RECORD` twice and asserts `startCount == 1`. The live-connection integration test `testSetupThenRecordStartsInjectedPipelineOnceWithKeyAndPorts` (`test/RTSPRouteTests.swift:311-333`) repeats key+ports `(6000, 6001, 6002)` over a real TCP connection with a spy factory. |
| 2 | Given TEARDOWN after RECORD, `stop` is called once; a second TEARDOWN answers 454 and does not call `stop` again. | PASS | **Implementation:** a 200 `TEARDOWN` stops a started pipeline once and drops it (`src/RTSP/RTSPRouter.swift:386-396`); the transport session's second `TEARDOWN` returns `.sessionNotFound` 454 (`src/RTSP/RTSPTransportSession.swift:147-153`), and with the pipeline already `nil` no stop can run again. **Checked-in tests:** `testTeardownAfterRecordStopsPipelineOnceAndSecondTeardownAnswers454` (`test/RTSPStreamPipelineTests.swift:50-63`) asserts `stopCount == 1`, then a 454 second `TEARDOWN`, then `stopCount` still 1; `testSecondTeardownAnswers454AndDoesNotStopPipelineAgain` (`test/RTSPRouteTests.swift:335-366`) asserts `RTSP/1.0 454 Session Not Found` and `stopCount == 1` over the live connection. |
| 3 | Given RECORD without SETUP, it answers 454 and no pipeline is created. | PASS | **Implementation:** `RECORD` dispatches to the transport session, which returns 454 on no active session (`src/RTSP/RTSPTransportSession.swift:126-130`); the pipeline is only created in `handleTransportSetup`, so none exists. **Checked-in tests:** `testRecordWithoutSetupAnswers454AndCreatesNoPipeline` (`test/RTSPStreamPipelineTests.swift:78-86`) asserts status 454, `createCount == 0` and `startCount == 0`; `testRecordWithoutSetupAnswers454AndCreatesNoPipeline` (`test/RTSPRouteTests.swift:368-390`) asserts the 454 prefix and `createCount == 0` over the live connection. `testInvalidSetupCreatesNoPipeline` (`test/RTSPStreamPipelineTests.swift:88-98`) covers the 400 `SETUP` path. |
| 4 | `RTSPStreamPipelineTests` and `RTSPRouteTests` pass inside the full bundle. | PASS | My independent run: `Test Suite 'RTSPRouteTests' passed` (`/tmp/opencode/task-058-qa.log:566`) + `Executed 19 tests, with 0 failures` (`:567`); `Test Suite 'RTSPStreamPipelineTests' passed` (`:583`) + `Executed 7 tests, with 0 failures` (`:584`); inside `Executed 224 tests, with 0 failures (0 unexpected)` (`:785,787`) and `** TEST SUCCEEDED **` (`:795`). Archive `20261212T204109Z-test.log`. |

## What I ran

Mac lock checked first (`pgrep -f xcodebuild`) → `FREE`, no wait. One independent verification cycle from the workspace root:

```sh
pgrep -f xcodebuild >/dev/null && echo BUSY || echo FREE   # FREE
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
   2>&1 | tee /tmp/opencode/task-058-qa.log
```

Suite result: `Executed 224 tests, with 0 failures`, `** TEST SUCCEEDED **`, exit 0, no flake, no reset, no retry. Logs: `/tmp/opencode/task-058-qa.log`, `20261212T204105Z-sync.log`, `...204105Z-run.log` (xcodegen), `...204109Z-test.log`.

Full-bundle lines I read rather than trusted:

```text
/tmp/opencode/task-058-qa.log:566: Test Suite 'RTSPRouteTests' passed at 2026-12-12 22:47:05.836.
/tmp/opencode/task-058-qa.log:567: 	 Executed 19 tests, with 0 failures (0 unexpected) in 0.282 (0.291) seconds
/tmp/opencode/task-058-qa.log:583: Test Suite 'RTSPStreamPipelineTests' passed at 2026-12-12 22:47:05.852.
/tmp/opencode/task-058-qa.log:584: 	 Executed 7 tests, with 0 failures (0 unexpected) in 0.013 (0.016) seconds
/tmp/opencode/task-058-qa.log:785: 	 Executed 224 tests, with 0 failures (0 unexpected) in 780.212 (780.336) seconds
/tmp/opencode/task-058-qa.log:795: ** TEST SUCCEEDED **
```

## Probes against gaming

- **Factory is injectable; the default is inert.** `RTSPRouter.init` takes `streamPipelineFactory:` with default `RTSPStreamPipelineFactoryDefaults.noOp` (`src/RTSP/RTSPRouter.swift:37-45`); the default returns `NoOpRTSPStreamPipeline`, whose `start`/`stop` are empty (`src/RTSP/RTSPStreamPipeline.swift:28-31,35-39`). `grep -n 'AVAudioEngine\|NWListener\|NWConnection\|socket' src/RTSP/RTSPStreamPipeline.swift` matches only doc comments — no socket, no audio engine, `import Foundation` only.
- **Start on RECORD, not SETUP.** The test asserts `startCount == 0` immediately after `SETUP` (`test/RTSPStreamPipelineTests.swift:30`), so a start moved into `handleTransportSetup` would fail criterion 1.
- **Only once on repeated RECORD.** `streamPipelineStarted` is checked before `start()` (`src/RTSP/RTSPRouter.swift:382-384`); `testRepeatedRecordStartsPipelineOnlyOnce` asserts `startCount == 1` after two `RECORD`s.
- **Stop exactly once.** `TEARDOWN` clears the pipeline and the flag after stopping (`src/RTSP/RTSPRouter.swift:390-396`); the second `TEARDOWN` is 454 at the session and cannot reach a pipeline. Both tests assert `stopCount == 1` after the second `TEARDOWN`.
- **Replacement / invalid SETUP.** A second successful `SETUP` disposes the old pipeline first (stopping it if started), and a rejected `SETUP` also disposes it (`src/RTSP/RTSPRouter.swift:320-330,344-350`) — no leak of a started pipeline on that path.
- **No key material printed.** `grep -nE 'print\(|NSLog|os_log|Logger|debugPrint|dump\(' src/RTSP/RTSPRouter.swift src/RTSP/RTSPTransportSession.swift src/RTSP/RTSPStreamPipeline.swift` → no match. Tests use a synthetic 32-byte key (`Data(repeating: 0x5A, count: 32)`) only.
- **No skips:** `grep -rnE 'XCTSkip|\.skip' play-two/test` → `no skips`.
- **Not vacuous by counts:** 224 = 214 (TASK-057 high-water) + 7 `RTSPStreamPipelineTests` + 3 `RTSPRouteTests`; no existing test removed or weakened (`RTSPRouteTests` 16 → 19, all previous 16 still pass).

## Scope check

`git diff --name-only` plus untracked files:

```text
play-two/backlog/BOARD.md                          # BA: dispatch bookkeeping
play-two/backlog/tasks/TASK-058-...md               # BA: status in-progress, attempts 1
play-two/docs/STATE.md                             # BA: active-task line
play-two/journal/<role>.md                            # developer journal
play-two/src/RTSP/RTSPRouter.swift                  # scoped
play-two/src/RTSP/RTSPTransportSession.swift        # scoped
play-two/test/RTSPRouteTests.swift                  # scoped
play-two/src/RTSP/RTSPStreamPipeline.swift          # scoped (new)
play-two/test/RTSPStreamPipelineTests.swift         # scoped (new)
```

The five scoped files plus `journal/<role>.md` are the developer's work; the backlog/docs edits are the dispatcher's own status bookkeeping (approved → in-progress, attempts 0 → 1), matching the pattern of every prior task. Protected paths unchanged: `git diff --name-only -- play-two/src/Audio/PlaybackCoordinator.swift play-two/src/FairPlayC/ play-two/project.yml play-two/qa/` → 0 lines. The untracked `src/FairPlayC/v2-source-notice.md` and `qa/scratch-*` entries predate this task (TASK-038/R25 and earlier QA scratch), not TASK-058.

## Findings

None blocking. Two minor observations, neither a criterion failure:

- `git diff --check` → `play-two/test/RTSPRouteTests.swift:920: new blank line at EOF.` Cosmetic; the file ends `}\n\n`.
- `TEARDOWN` without a preceding `RECORD` drops the created pipeline without calling `stop` (`src/RTSP/RTSPRouter.swift:390-396`), pinned by `testTeardownWithoutRecordDoesNotStopUnstartedPipeline` (`test/RTSPStreamPipelineTests.swift:65-74`). Criterion 2 only requires the stop after `RECORD`, so this is acceptable now, but TASK-060's real pipeline should not acquire resources in `init` that only `stop()` releases.

## Regressions

From `qa/REGRESSION.md`, re-run against the same independent 224/0 bundle:

- **R2 high-water 214 → 224** — `Executed 224 tests, with 0 failures`, `/tmp/opencode/task-058-qa.log:785,787`, `** TEST SUCCEEDED **` `:795`; archive `20261212T204109Z-test.log`. TASK-058 added exactly 10 tests (7 `RTSPStreamPipelineTests` + 3 `RTSPRouteTests`).
- **R43 added** for the TASK-058 pipeline lifecycle (details in `qa/REGRESSION.md`).
- **Per-suite spot checks in my run:** `RTSPStreamPipelineTests` 7/0, `RTSPRouteTests` 19/0, `RTSPTransportSessionTests` 34/0, `PlaybackCoordinatorTests` 4/0, `RTPPayloadDecryptorTests` 6/0, `PayloadKeyTests` 5/0, `HAPServerTests` 10/0, `ReceiverListenerTests` 4/0, `SRPTests` 14/0, `FairPlayTests` and every other suite report `passed` with 0 failures.
- **Static rows:** R3 `project.yml` — 0 `packages:`, `iOS: "15.0"` at line 13, scheme `PlayTwo:`, 0 `DEVELOPMENT_TEAM`; R5 no `XCTSkip`/`.skip`, `.gitignore` still ignores `*.xcodeproj/` and `build/`; R7 no `AirPlayReceiver` in `project.yml`/`src`/`test`, generated plists ignored.

## Unverifiable here

- Nothing in the criteria is blocked: the full suite ran on the Mac bridge.
- No real AirPlay sender, Apple TV or iPhone is exercised; criterion 4 only claims the simulator bundle. The real pipeline behind the factory is TASK-060's.
- iOS 15.0 runtime is not available on this host (iPhone 14 / iOS 16.2 only), consistent with the documented regression note.
