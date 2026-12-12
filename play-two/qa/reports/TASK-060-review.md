---
id: TASK-060-review
task: TASK-060
feature: FEAT-012
verdict: PASS
date: 2026-12-12
attempt: 1
---

# Review — TASK-060 Wire the production RTSP session to the audio pipeline

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given `start()`, then `advertiser.pairingServer` is non-nil and `advertiser.router?.server === advertiser.pairingServer`. | PASS | **Implementation:** `start()` creates exactly one `HAPServer` (`src/Net/ServiceAdvertiser.swift:172`), passes that same instance to `RTSPRouter(server:streamPipelineFactory:)` (`:173-176`) and retains it as `pairingServer` (`:177`); `RTSPRouter.server` is a `let` reference (`src/RTSP/RTSPRouter.swift:25`), so `===` is real object identity, and `HAPServer` is a `final class` (`src/HAP/HAPServer.swift:11`). The task's own command `grep -c 'HAPServer()' play-two/src/Net/ServiceAdvertiser.swift` → **1**. **Checked-in test:** `testStartSharesOnePairingServerBetweenAdvertiserAndRouter` (`test/ServiceAdvertiserTests.swift:244-252`) asserts non-nil plus `===`. My independent run: passed (`/tmp/opencode/task-060-qa.log:778`). |
| 2 | Given `start()`, then `advertiser.router?.streamPipelineFactory` is non-nil (actual property name; accepted) and a spy factory records the session's ports and `PayloadKey` on `RECORD`. | PASS | **Implementation:** the router's default factory is `RTSPStreamPipelineFactoryDefaults.live` (`src/RTSP/RTSPRouter.swift:40`, `src/RTSP/RTSPStreamPipeline.swift:226-233`), and the advertiser injects its own factory into the router (`src/Net/ServiceAdvertiser.swift:173-176`). **Checked-in tests:** `testStartInstallsTheProductionPipelineFactory` (`test/ServiceAdvertiserTests.swift:256-266`) unwraps `streamPipelineFactory`, builds a `ProductionRTSPStreamPipeline` and stops it unstarted (socket-free); `testSpyFactoryRecordsTheSessionPayloadKeyAndPortsOnRecord` (`:272-291`) drives a binary-plist `SETUP` carrying a 32-byte `shk`, then `RECORD`, through `router.responsePayload`, and asserts the spy saw exactly the session key and `(6000, 6001, 6002)` and that `RECORD` started the pipeline once. My run: both passed (`/tmp/opencode/task-060-qa.log:763,766`). Nuance: per the TASK-058/R43 contract the factory is invoked on a successful `SETUP`; `RECORD` starts the pipeline it created. The test exercises `SETUP`+`RECORD` end to end, which is the criterion's substance. |
| 3 | `stop()` clears both the router and the pairing server. | PASS | **Implementation:** `stop()` sets `router = nil` and `pairingServer = nil` (`src/Net/ServiceAdvertiser.swift:204-205`) after withdrawing the advertisements and stopping the listener. **Checked-in test:** `testStopClearsRouterAndPairingServer` (`test/ServiceAdvertiserTests.swift:294-308`) asserts both non-nil before and both nil after `stop()`, and waits for `.stopped`. My run: passed (`/tmp/opencode/task-060-qa.log:781`). |
| 4 | `ServiceAdvertiserTests` passes and the full bundle passes. | PASS | My independent Mac run: `Test Suite 'ServiceAdvertiserTests' passed` + `Executed 12 tests, with 0 failures` (`/tmp/opencode/task-060-qa.log:785-786`) inside `Executed 235 tests, with 0 failures (0 unexpected)` (`:819,821`) and `** TEST SUCCEEDED **` (`:829`), exit 0. Archive `20261212T215150Z-test.log`. Five new tests are the TASK-060 ones (`:758,763,766,778,781`); 235 = 230 (TASK-059 high-water) + 5, no test removed or skipped. |

## What I ran

Mac lock checked first (`pgrep -f xcodebuild`) → `FREE`, no wait. One independent verification cycle from the workspace root:

```sh
pgrep -f xcodebuild >/dev/null && echo BUSY || echo FREE   # FREE
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
    2>&1 | tee /tmp/opencode/task-060-qa.log
```

Suite result: `Executed 235 tests, with 0 failures`, `** TEST SUCCEEDED **`, exit 0, no flake, no reset, no retry. Logs: `/tmp/opencode/task-060-qa.log`, `20261212T215145Z-run.log` (lock), `...215148Z-sync.log`, `...215148Z-run.log` (xcodegen), `...215150Z-test.log`.

Full-bundle lines I read rather than trusted:

```text
/tmp/opencode/task-060-qa.log:785: Test Suite 'ServiceAdvertiserTests' passed at 2026-12-13 00:04:57.154.
/tmp/opencode/task-060-qa.log:786: 	 Executed 12 tests, with 0 failures (0 unexpected) in 0.039 (0.044) seconds
/tmp/opencode/task-060-qa.log:819: 	 Executed 235 tests, with 0 failures (0 unexpected) in 780.492 (780.621) seconds
/tmp/opencode/task-060-qa.log:829: ** TEST SUCCEEDED **
```

## Probes against gaming

- **One server, not two.** `grep -c 'HAPServer()' play-two/src/Net/ServiceAdvertiser.swift` → 1; the router's default `HAPServer()` parameter (`src/RTSP/RTSPRouter.swift:38`) is not used because the advertiser passes its own instance. The test asserts `===`, not equality, so an equal copy would fail it.
- **Sockets only on RECORD.** `ProductionRTSPStreamPipeline.init` only assigns key and ports (`src/RTSP/RTSPStreamPipeline.swift:81-89`); `RTSPStreamPipelineFactoryDefaults.live` only constructs it (`:226-233`); `RTPReceiver.init` stores the port and creates `NWListener` in `start()` (`src/Net/RTPReceiver.swift:53-55,62-79`); `PlaybackCoordinator.init` only wires collaborators and `start()` is where output/receiver start (`src/Audio/PlaybackCoordinator.swift:91-130`); `AudioOutput`'s hardware engine is created in its convenience `init`, and `NTPTimingPipeline.start()` is where the responder is built (`src/RTSP/RTSPStreamPipeline.swift:203-208`). No `NWListener`/`AVAudioEngine` is constructed in the factory or pipeline `init`.
- **No fixed port bound in tests.** Every advertiser in `ServiceAdvertiserTests` uses `.any` (`test/ServiceAdvertiserTests.swift:79,109,127,160-166,202,357-362`); `6000/6001/6002` appear only as arguments to the never-started production pipeline (`:261`) and the spy factory (`:289`). No real RTP/timing socket is opened.
- **Decryptor bridge is honest.** `ProductionRTSPStreamPipeline.datagram(for:)` rebuilds the 12-byte header big-endian from the parsed fields (`src/RTSP/RTSPStreamPipeline.swift:154-166`) and `decrypt` calls the real `RTPPayloadDecryptor` (`:144-146`); no fake crypto. The test seals a payload with `ChaChaPoly` using the real nonce helper (`test/ServiceAdvertiserTests.swift:318-335`), parses the datagram, asserts the rebuilt datagram is **byte-identical** to the received one (`:338-342`) and that it decrypts to the original plaintext through the production path (`:343-346`). `RTPPacket.parse` rejects P/X/CC, so byte-identity holds for every packet the receiver delivers.
- **Not vacuous by counts.** 235 = 230 + 5; `ServiceAdvertiserTests` 7 → 12; no existing test removed or weakened.
- **No skips / no key logging:** `grep -rnE 'XCTSkip|\.skip' play-two/test` → no skips; no `print`/`NSLog`/`os_log`/`Logger`/`debugPrint`/`dump` in the three changed sources.

## Scope check

`git diff --name-only HEAD`:

```text
play-two/backlog/BOARD.md                      # BA: dispatch bookkeeping
play-two/backlog/tasks/TASK-060-...md           # BA: status in-progress, attempts 1
play-two/docs/STATE.md                         # BA: active-task line
play-two/journal/<role>.md                        # developer journal
play-two/src/Net/ServiceAdvertiser.swift       # scoped
play-two/src/RTSP/RTSPRouter.swift             # scoped
play-two/src/RTSP/RTSPStreamPipeline.swift     # scoped
play-two/test/ServiceAdvertiserTests.swift     # scoped
```

The four scoped files plus `journal/<role>.md` are the developer's work; the backlog/docs edits are the dispatcher's own bookkeeping (the BA owns `docs/STATE.md` and PM/BA own the backlog). `git diff --name-only HEAD -- play-two/src/FairPlayC play-two/src/RTSP/PlayFairSession.swift play-two/src/RTSP/FairPlaySetup.swift play-two/project.yml play-two/qa` → empty. The untracked `src/FairPlayC/v2-source-notice.md` and `qa/scratch-*` entries predate this task.

## Findings

1. **Limitation (not a failure):** live `ProductionRTSPStreamPipeline.start()` is not exercised by tests — it would bind the RTP data port and the NTP timing port and start the audio engine. The socket-free halves (init, factory, bridge decrypt) are tested; the live chain needs TASK-061's device observation. Criterion 2 only requires the factory to be installed and the spy recording, which is verified.
2. **Minor observation:** the factory is invoked at `SETUP` (TASK-058 contract), and `RECORD` starts the pipeline; criterion 2's wording "records … on RECORD" describes the end state, which the test verifies after `SETUP`+`RECORD`. Not a defect, but PM may want the wording tightened.
3. **Minor observation:** `controlPort` is stored but unused (no retransmit sender address reaches the pipeline yet), and `RTSPStreamPipeline.start()` has no error channel, so an audio-start failure silently stops the pipeline (`src/RTSP/RTSPStreamPipeline.swift:112-121`). Neither is in this task's criteria.

## Regressions

From `qa/REGRESSION.md`, against the same independent 235/0 bundle:

- **R2 high-water 230 → 235** — `Executed 235 tests, with 0 failures`, `/tmp/opencode/task-060-qa.log:819,821`, `** TEST SUCCEEDED **` `:829`; archive `20261212T215150Z-test.log`. TASK-060 added exactly 5 `ServiceAdvertiserTests`.
- **R45 added** for the TASK-060 production-transport contract.
- **Per-suite spot checks from my run (all 0 failures):** `ServiceAdvertiserTests` 12, `RTSPRouteTests` 19, `RTSPStreamPipelineTests` 7, `RTSPTransportSessionTests` 34, `PlaybackCoordinatorTests` 4, `RTPPayloadDecryptorTests` 6, `PayloadKeyTests` 5, `HAPServerTests` 10, `ReceiverListenerTests` 4, `SRPTests` 14, `FairPlayTests` 6, `HAPPairVerifyTests` 5, `HAPSecureChannelTests` 10, `NTPResponderTests` 6, `AirPlayTXTRecordTests` 8, `AudioOutputTests` 3, `ALACDecoderTests` 3, `StreamKeyTests` 3, `HAPServicePublisherTests` 4, `HAPTXTRecordTests` 5, `TLV8Tests` 5.
- **Static rows:** R3 `project.yml` — 0 `packages:`, `iOS: "15.0"` at line 13, scheme `PlayTwo:`, 0 `DEVELOPMENT_TEAM`; R5 no `XCTSkip`/`.skip`, `.gitignore` still ignores `*.xcodeproj/` (line 2) and `build/` (line 5); R7 no `AirPlayReceiver` in `project.yml`/`src`/`test`, 0 `bundleIdPrefix`, 0 `CFBundleDisplayName`.
- R6 is a one-off mutation probe and is not required for this task (no display-name or scaffold-test change).

## Unverifiable here

- The live pipeline (real RTP UDP socket, timing socket, audio engine) is not started in any test; that is TASK-061's on-device observation.
- No real AirPlay sender or Apple TV is involved; the session fields are synthetic fixtures.
- iOS 15.0 runtime is not available on this host (iPhone 14 / iOS 16.2 only), consistent with the documented regression note.
