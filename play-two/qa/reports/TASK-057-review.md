---
id: TASK-057-review
task: TASK-057
feature: FEAT-012
verdict: PASS
date: 2026-12-12
attempt: 1
---

# Review — TASK-057 Use the payload key in `PlaybackCoordinator`

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given a coordinator with a `PayloadKey`, when a packet is handled, then the injected decryptor receives that exact packet and key and the decoded PCM is scheduled once. | PASS | **Implementation:** seam type `(RTPPacket, PayloadKey) throws -> Data` (`src/Audio/PlaybackCoordinator.swift:49`), stored `payloadKey: PayloadKey` (`:62`, `:94`, `:102`), drain calls `try decryptPayload(packet, payloadKey)` with the **whole packet**, never `packet.payload` (`:203`). **Checked-in test:** `testPacketIsBufferedDecodedAndScheduledWithThePayloadKey` (`test/PlaybackCoordinatorTests.swift:57-84`): emits a real `RTPPacket` through the coordinator-installed `onPacket` (`:72`), then asserts `seam.packets == [packet]` (`:75`), `seam.keys == [key]` (`:74`), `engine.scheduledPCMCount == 1` (`:76`), and the scheduled samples equal the ALAC fixture's independent 16-sample ground truth (`:77-79`). `RTPPacket` is a synthesized `Equatable` over marker/PT/sequence/timestamp/SSRC/payload (`src/Audio/RTPPacket.swift:18,29-48`, no custom `==`), so the assertion covers the whole packet content, not a subset. `RecordingSeam` records every call (`test/PlaybackCoordinatorTests.swift:197-211`), so a second decrypt call would fail the equality; PCM can only be scheduled from the seam's returned frame. |
| 2 | Given a forward sequence gap, then exactly one retransmit request is still emitted for the missing sequence. | PASS | **Implementation unchanged:** `noteSequence` returns missing sequences for `1 < distance <= buffer.depth + 1` (`src/Audio/PlaybackCoordinator.swift:168-187`), `handlePacket` emits one `RetransmitRequest.make(missingSequence:)` per missing seq (`:153-157`). **Checked-in test:** `testForwardGapEmitsOneRetransmitAndStillDeliversThePacket` (`test/PlaybackCoordinatorTests.swift:88-118`) emits sequence 100 then 102 and asserts `retransmit.requests == [RetransmitRequest.make(missingSequence: 101)]` (`:107-109`) — array equality, so zero or two requests fail; still asserts the gapped packet reaches the output (`:110-111`), no underrun (`:112-113`) and an empty buffer (`:114`). |
| 3 | Given a decryptor that throws, then the packet is skipped, the failure is logged, and no PCM is scheduled. | PASS | **Implementation:** `drainBuffer` wraps only the decrypt call in `do/catch`, records `"decrypt failure: sequence \(packet.sequenceNumber): \(error)"` and `continue`s (`src/Audio/PlaybackCoordinator.swift:199-221`, catch at `:204-207`); no `try?`, no fallback frame, no schedule on that path. **Checked-in test:** `testThrowingDecryptorSkipsPacketLogsAndSchedulesNothing` (`test/PlaybackCoordinatorTests.swift:122-149`): injects `{ _, _ in throw DecryptFailure.rejected }` (`:133`), asserts `engine.scheduledPCMCount == 0` (`:139`), the packet left the buffer with no underrun (`:141-142`), and the log contains an entry whose message contains both `"decrypt failure"` and `"sequence 100"` (`:143-145`). The log assertion is not vacuous: the only producer of that text is the catch block, and a skipped decrypt path cannot schedule PCM. |
| 4 | `PlaybackCoordinatorTests` passes inside the full bundle. | PASS | My independent run: `Test Suite 'PlaybackCoordinatorTests' passed` (`/tmp/opencode/task-057-qa.log:370`), `Executed 4 tests, with 0 failures` (`:371`), with all four cases named in the log — `testForwardGapEmitsOneRetransmitAndStillDeliversThePacket` (`:363`), `testPacketIsBufferedDecodedAndScheduledWithThePayloadKey` (`:365`), `testStartAndStopDriveReceiverAndOutput` (`:367`), `testThrowingDecryptorSkipsPacketLogsAndSchedulesNothing` (`:369`) — inside `Executed 214 tests, with 0 failures (0 unexpected)` (`:681,683`), `** TEST SUCCEEDED **` (`:691`), `QA_TEST_EXIT=0`; archive `20261212T194553Z-test.log:372,683,685,693`. `grep -c "failed"` over the log → `0`. |

## What I ran

Mac lock checked first (`pgrep -f xcodebuild`) → `FREE`, no wait. One independent verification cycle from the workspace root:

```sh
pgrep -f xcodebuild >/dev/null && echo BUSY || echo FREE   # FREE
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
  2>&1 | tee /tmp/opencode/task-057-qa.log
```

Suite result: `Executed 214 tests, with 0 failures`, `** TEST SUCCEEDED **`, exit 0, no flake, no reset, no retry. Logs: `/tmp/opencode/task-057-qa.log`, `20261212T194548Z-sync.log`, `...194550Z-run.log` (xcodegen), `...194553Z-test.log`.

Full-bundle lines I read rather than trusted:

```text
/tmp/opencode/task-057-qa.log:370: Test Suite 'PlaybackCoordinatorTests' passed at 2026-12-12 21:51:55.461.
/tmp/opencode/task-057-qa.log:371: 	 Executed 4 tests, with 0 failures (0 unexpected) in 0.008 (0.010) seconds
/tmp/opencode/task-057-qa.log:681: 	 Executed 214 tests, with 0 failures (0 unexpected) in 788.617 (788.735) seconds
/tmp/opencode/task-057-qa.log:691: ** TEST SUCCEEDED **
```

## Probes against gaming

- **Typealias shape:** `PayloadDecryptor = (RTPPacket, PayloadKey) throws -> Data` (`src/Audio/PlaybackCoordinator.swift:49`). The task allows the `throws` variant when criterion 3 is satisfied; it is, and the throw is caught at `:204-207` and covered by `testThrowingDecryptorSkipsPacketLogsAndSchedulesNothing`. Note the deviation explicitly: the contract is possible only because TASK-056 defined `PayloadKey`; the non-throwing form could not express criterion 3.
- **Whole packet, not payload:** `grep -n 'packet.payload' src/Audio/PlaybackCoordinator.swift` → no match; the only decrypt call is `decryptPayload(packet, payloadKey)` (`:203`). If the payload alone were passed, the code would not compile against the seam type.
- **Stores `PayloadKey`, not `StreamKey`:** `grep -n 'StreamKey' src/Audio/PlaybackCoordinator.swift` → no match; property and init param are `payloadKey: PayloadKey` (`:62`, `:94`).
- **No default decryptor / no fake crypto:** `decryptPayload:` has no default value (`:91-98`), so production wiring cannot silently ship a stub; header is `import Foundation` only (`:1`), no crypto/socket/AVFoundation in the coordinator.
- **No key material printed:** `grep -nE 'print\(|NSLog|os_log|Logger|debugPrint|dump\(' src/Audio/PlaybackCoordinator.swift` → no match; tests use synthetic `Data(repeating:)` keys and no prints (`test/PlaybackCoordinatorTests.swift`).
- **Not vacuous through the buffer:** the criterion-1 test asserts `buffer.count == 0` and `underrunCount == 0` (`test/PlaybackCoordinatorTests.swift:80-81`), and the criterion-2 test asserts the post-gap packet still schedules (`:110-111`), so the packet path really traverses `enqueue` → `dequeue` → decrypt → decode → schedule.
- **No test weakened:** the old payload equality was replaced by a strictly stronger whole-packet equality; the only removed assertion was `seam.payloads == [packet.payload]`, superseded by `seam.packets == [packet]` (`git diff test/PlaybackCoordinatorTests.swift`). Suite count 213 → 214.

## Scope check

`git diff --name-only HEAD`:

```text
play-two/backlog/BOARD.md                     # BA: active task/row bookkeeping
play-two/backlog/tasks/TASK-057-....md        # BA: status in-progress, attempts 1
play-two/docs/STATE.md                        # BA: "Active task" line
play-two/journal/<role>.md                       # developer journal
play-two/src/Audio/PlaybackCoordinator.swift  # task file
play-two/test/PlaybackCoordinatorTests.swift  # task file
```

Only the two allowed source/test files changed. The status/bookkeeping edits are the dispatcher's and are expected. Protected paths unchanged: `git diff --quiet HEAD -- src/Audio/StreamKey.swift src/Audio/RTPPayloadDecryptor.swift project.yml src/RTSP src/FairPlayC` → all unchanged (exit 0). `src/FairPlayC/v2-source-notice.md` is untracked but predates this task (mtime 2026-11-30, TASK-038/R25), as do the `qa/scratch-*` dirs; no unit test was added or removed besides the new criterion-3 test. `git diff --check` → clean.

## Findings

None. One observation for the next task, not a defect and not blocking:

- `RTPPayloadDecryptor.decrypt(_ datagram: Data)` (`src/Audio/RTPPayloadDecryptor.swift:73`) still takes a serialized datagram, while the coordinator seam now hands it an `RTPPacket`. This task explicitly forbids touching that file, so the coordinator cannot yet be wired to the production decryptor without either re-serializing the packet or widening that API. That wiring belongs to TASK-060 ("Wire the production RTSP session to the audio pipeline"); it is not a TASK-057 criterion and the seam's own contract is met.

## Regressions

From `qa/REGRESSION.md`, all re-run/spot-checked against the same 214/0 bundle:

- **R2 high-water 213 → 214** — `Executed 214 tests, with 0 failures`, `/tmp/opencode/task-057-qa.log:681,683,691`; archive `20261212T194553Z-test.log:683,685,693`. TASK-057 added exactly one test (`PlaybackCoordinatorTests` 3 → 4).
- **R42 added** for the TASK-057 coordinator seam (details in `qa/REGRESSION.md`).
- **Per-suite counts in my run** (each read from `/tmp/opencode/task-057-qa.log`, started+passed pairs halved): `PlaybackCoordinatorTests` 4/0, `FairPlayTests` 6/0, `HAPServerTests` 10/0, `ReceiverListenerTests` 4/0, `AirPlayTXTRecordTests` 8/0, `ReceiverStatusTests` 5/0, `AppStateTests` 5/0, `EventLogExportTests` 3/0, `SRPTests` 14/0, `HAPSecureChannelTests` 10/0, `ServiceAdvertiserTests` 7/0, `HAPServicePublisherTests` 4/0, `RTPPacketTests` 4/0, `RetransmitRequestTests` 3/0, `ALACDecoderTests` 3/0, `AudioBufferTests` 3/0, `AudioOutputTests` 3/0, `StreamKeyTests` 3/0, `RTPPayloadDecryptorTests` 6/0, `RTSPRouteTests` 16/0, `RTSPTransportSessionTests` 34/0, `StreamTransportTests` 3/0, `PayloadKeyTests` 5/0; all suites report `passed`.
- **Static rows:** R3 `project.yml` — 0 `packages:`, `iOS: "15.0"` line 13, scheme `PlayTwo:`, 0 `DEVELOPMENT_TEAM`; R5 `grep -rnE 'XCTSkip|\.skip' play-two/test` → `no skips`; R7 no `AirPlayReceiver`, 0 `bundleIdPrefix`, 0 `CFBundleDisplayName`; R8 features constant at `src/AirPlay/AirPlayTXTRecord.swift:23`, bit 38 `True`; R16 no `generateAppleResponse`/`decryptStreamKey`/`placeholderAudio`/`notImplemented` in `src/` or `test/`.

## Unverifiable here

- Nothing in the criteria is Mac-only-blocked; the full suite ran on the Mac bridge.
- No real AirPlay sender, Apple TV or device is exercised — criterion 4 only claims the simulator bundle. The production payload-key wiring to `RTPPayloadDecryptor` (above) is TASK-060's, not this task's.
- iOS 15.0 runtime is not available on this host (iPhone 14 / iOS 16.2 only), consistent with the documented regression note; R3's static deployment-target check stands.
