---
id: TASK-037-review
task: TASK-037
feature: FEAT-006
verdict: PASS   # PASS | FAIL | BLOCKED
date: 2026-12-05
attempt: 1
---

# Review — TASK-037 Coordinate reception, decoding, playback

## Criteria

Contract: `play-two/backlog/tasks/TASK-037-coordinate-reception-decoding-playback.md` (4 criteria).
Implementation read independently at `play-two/src/Audio/PlaybackCoordinator.swift`; tests at
`play-two/test/PlaybackCoordinatorTests.swift`. Developer report treated as a hint, not evidence.

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given a coordinator with injected fakes, `start()` → `state == .running` + receiver & output started; `stop()` → `state == .idle` + both stopped | PASS | `PlaybackCoordinator.swift:114-127` (`start` calls `output.start()` then `receiver.start()`, sets `.running`), `:131-140` (`stop` clears `.idle`, `receiver.stop()`, `output.stop()`); committed `testStartAndStopDriveReceiverAndOutput` `PlaybackCoordinatorTests.swift:28-53` asserts `state`, `source.isStarted`, `output.isPlaying`, session events. My clean run `/tmp/opencode/task-037-qa-test.log`: `Test Case '-[PlayTwoTests.PlaybackCoordinatorTests testStartAndStopDriveReceiverAndOutput]' passed`. |
| 2 | `RTPPacket` whose payload the seam maps to the committed ALAC fixture → `handlePacket(_:)` enqueues in `AudioBuffer`, decodes with `ALACDecoder.decode`, schedules PCM on `AudioOutput` (`scheduledPCM.count == 1`); seam receives coordinator's `StreamKey` | PASS | `PlaybackCoordinator.swift:149-157` (`noteSequence`, `buffer.enqueue(packet)`, `drainBuffer()`), `:195-211` drains via `buffer.dequeue()`, calls `decryptPayload(packet.payload, streamKey)` `:197`, `try decode(frame)` `:200`, `output.schedule(pcm)` `:206`; `decode: @escaping Decoder = ALACDecoder.decode` `:93`; `ALACDecoder.decode` `ALACDecoder.swift:64`. Committed `testPacketIsBufferedDecodedAndScheduledWithTheStreamKey` `PlaybackCoordinatorTests.swift:57-85`: `seam.keys == [key]`, `seam.payloads == [packet.payload]`, `scheduledPCMCount == 1`, `frameLength == 16`, `scheduledSamples == [0,1,-1,2,-2,100,-100,1000,-1000,32767,-32768,12345,-12345,8192,-8192,256]`, `buffer.count == 0`. Fixture = committed `alacFrameB64` identical to `ALACDecoderTests.swift:43`, 40 bytes. Passed in my run. `scheduledPCM.count == 1` ↔ `scheduledPCMCount == 1` (count of one scheduled buffer; see MINOR-1). |
| 2b | Buffer is on the decode path | PASS (independently proven) | Static: only packets returned by `AudioBuffer.dequeue()` reach `decode`. Mutation probe on **Mac copy only** (repo untouched): `sed -i.bak "/buffer.enqueue(packet)/d" src/Audio/PlaybackCoordinator.swift`, `xcodebuild test -only-testing:PlayTwoTests/PlaybackCoordinatorTests` → `XCTAssertEqual failed: ("0") is not equal to ("1") - one decoded buffer is scheduled`, `Executed 3 tests, with 6 failures`, `** TEST FAILED **`, exit 65. Restored by `sync` + `xcodegen` + removal of `.bak`; targeted re-run `Executed 3 tests, with 0 failures`, `** TEST SUCCEEDED **`. Logs `20261205T195412Z-run.log`, `...195415Z-run.log`, `...195518Z-run.log`. |
| 2c | Seam has no default | PASS | `PlaybackCoordinator.swift:92` `decryptPayload: @escaping PayloadDecryptor,` with **no** `= default`; typealias `(Data, StreamKey) -> Data` `:46`. (Only `decode`, `sendRetransmit`, `eventLog` have defaults, `:93-95`; `decode` default `ALACDecoder.decode`, task-sanctioned; `sendRetransmit` default no-op `{ _ in }`.) Omitting `decryptPayload` at a call site cannot compile. |
| 2d | No socket / `AVAudioEngine` constructed in `init` or in tests | PASS | `PlaybackCoordinator.init` `:88-108` only stores injected collaborators + sets `receiver.onPacket`; `grep -nE "NWListener|NWConnection|NWParameters|AVAudioEngine|AVAudioSession|URLSession"` → no match; `import Foundation` only `:1`. Tests inject `FakePacketSource` (`:154-163`), real `AudioOutput` driven by `RecordingEngine` (`AudioOutputEngine`) + `FakeAudioSession` (`AudioSessionConfiguring`) (`:195-247`); `grep` finds no `RTPReceiver(`, no `NWListener`, no `AVAudioEngine(`, no `AVAudioSession.shared`. `AudioOutput` used in tests is constructed with injected fakes (`AudioOutput(engine:session:)`, `AudioOutput.swift:140-148`); no hardware-backed `CoreAudioOutputEngine`/`SystemAudioSession` (`convenience init()` `:131-135` not used). Real RTP payload decryption stays a seam; no fake crypto ships (`DEC-022`, task Notes; `FEAT-006` RTSP `SETUP`/`501` + key-discard gaps unchanged, not claimed S3). |
| 3 | One forward sequence gap (one missing seq) → exactly one `RetransmitRequest.make(missingSequence:)` for the missing seq (`retransmitRequests.count == 1`); received packet still delivered to buffer | PASS | `PlaybackCoordinator.swift:149-157` + `noteSequence` `:164-183`: forward `distance > 1` and `distance <= buffer.depth + 1` → `(1..<distance).map { previous &+ UInt16($0) }`, one `sendRetransmit(RetransmitRequest.make(missingSequence: missing))` per missing seq `:151`; then `buffer.enqueue(packet)` `:155`; drained `:156`. `RetransmitRequest.make` `RetransmitRequest.swift:19-31` (8-byte `0x80 0xD5 0x00 0x01 <seq BE> 0x00 0x01`, pure Foundation, no socket; pinned TASK-032 `R21`). Committed `testForwardGapEmitsOneRetransmitAndStillDeliversThePacket` `PlaybackCoordinatorTests.swift:89-119`: emit seq100 then seq102 → `retransmit.requests == [RetransmitRequest.make(missingSequence: 101)]`, `scheduledPCMCount == 2`, `buffer.underrunCount == 0`, `buffer.count == 0`. Passed. |
| 4 | `PlaybackCoordinatorTests` passed: `Test Suite 'PlaybackCoordinatorTests' passed` + `Executed 3 tests, with 0 failures`, 3 cases covering criteria 1-3 | PASS | My clean run `/tmp/opencode/task-037-qa-test.log`, archive `20261205T193954Z-test.log`: `Test Suite 'PlaybackCoordinatorTests' passed at 2026-12-05 21:46:30.313.` `Executed 3 tests, with 0 failures (0 unexpected) in 0.007 (0.008) seconds`; three cases `testStartAndStopDriveReceiverAndOutput`, `testPacketIsBufferedDecodedAndScheduledWithTheStreamKey`, `testForwardGapEmitsOneRetransmitAndStillDeliversThePacket`. Full bundle `Executed 133 tests, with 0 failures (0 unexpected)`, `** TEST SUCCEEDED **`, `TEST_EXIT=0`. Task's own greps re-run verbatim → match. |

### Requirements cross-check (task text, not numbered criteria)

- **DI at `init`** — receiver (`RTPPacketSource`, `RTPReceiver` conforms by `extension RTPReceiver: RTPPacketSource {}` `:14`, `onPacket` set `:105-107`, `RTPReceiver.swift:37,62,91`), `AudioBuffer`, `AudioOutput`, `StreamKey` (16-byte, `StreamKey.swift`, TASK-036), payload-decryption seam, decode closure defaulting to `ALACDecoder.decode`, retransmit sink, optional `EventLog`. No socket / `AVAudioEngine` / crypto in `init`. (`PlaybackCoordinator.swift:88-108`.)
- **Retransmit scope** — in-window forward gaps (`distance <= buffer.depth + 1`, `depth` default 8 `AudioBuffer.swift:34`); contiguous, duplicate (distance 0), late/wrapped (distance > half space `:174-175`), and jumps beyond the window emit nothing from the coordinator (wider jumps are left to `AudioBuffer` underrun `AudioBuffer.swift:113-126`); received packet always still buffered. Dev-disclosed; not a numbered criterion. (MINOR-2.)
- **EventLog milestones** (task Notes; FEAT-006): `retransmit issued` `:152`, `decode failure` `:202`, `output failure` `:208`, `Playback started/stopped` `:126,139`; `underrun` is emitted by injected `AudioBuffer` when given an `EventLog` (`AudioBuffer.swift:149-152`, `:95`, `:123-124`); no key bytes logged. `NTP timing established` / `output route change` are not emitted (no NTP/route handling in scope; `NTPTiming` "may touch", TASK-030 separate). Counts (criteria 1-3) are the testable contract per task. (MINOR-3.)
- **Not S3** — real payload decryption absent by `DEC-022`; `RTSPRouter` answers `501`, key discarded; task says not S3-ready; no claim of audible output. Preserved; no `src/RTSP/`, `src/FairPlayC/`, `src/HAP/`, `src/AirPlay/` edits.

## What I ran

Exact clean cycle requested (bridge `xcodebuild -version` exit 0 first; macOS 12.7.6, Xcode 14.2 (14C18), x86_64; destination `platform=iOS Simulator,name=iPhone 14,OS=16.2`; no HAPPairSetupTests flake this attempt, no rerun needed):

```sh
xcodebuild -version                                   # exit 0; `Xcode 14.2`, `Build version 14C18`; `20261205T193933Z-check.log`
rsync -a <project> <build-host>:<build-dir>/                           # exit 0; `20261205T193941Z-sync.log`
xcodegen generate   # exit 0; `Created project at .../play-two/PlayTwo.xcodeproj`; `20261205T193947Z-run.log`
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-037-qa-test.log   # exit 0 (TEST_EXIT=0)
#   `Test Suite 'PlaybackCoordinatorTests' passed ... Executed 3 tests, with 0 failures` (log lines ~ `...21:46:30.305-313`)
#   `Executed 133 tests, with 0 failures (0 unexpected) in 788.914 (788.995) seconds`, `** TEST SUCCEEDED **`
# archive `20261205T193954Z-test.log`
```

Task verification commands re-run verbatim against my log:

```sh
ls play-two/src/Audio play-two/test                            # PlaybackCoordinator.swift + PlaybackCoordinatorTests.swift present
grep -E "Test Suite 'PlaybackCoordinatorTests' (passed|failed)" /tmp/opencode/task-037-qa-test.log   # passed
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-037-qa-test.log | tail -1        # Executed 133 tests, with 0 failures
```

Static scope + contract checks (host, repo read-only):

```sh
git diff HEAD -- play-two/src play-two/test play-two/project.yml        # empty
git diff HEAD --name-only | grep -E 'src/RTSP|src/HAP|src/AirPlay|src/Net|PlayTwoApp|ContentView|project.yml|src/FairPlayC'  # none
git ls-files --others --exclude-standard play-two/src play-two/test    # only PlaybackCoordinator.swift + PlaybackCoordinatorTests.swift (+ pre-existing TASK-038 v2-source-notice.md)
grep -c 'packages:' play-two/project.yml                               # 0
grep -n 'iOS: "15.0"' play-two/project.yml                             # line 13
grep -A1 '^schemes:' play-two/project.yml                              # PlayTwo:
grep -c 'DEVELOPMENT_TEAM' play-two/project.yml                        # 0
grep -rnE 'XCTSkip|\.skip' play-two/test || echo 'no skips'           # no skips
grep -nE 'xcodeproj|build/' play-two/.gitignore                        # *.xcodeproj/ + build/
```

Mutation + edge probes (Mac copy only; repo untouched; restored by `sync` + `xcodegen`, re-verified green):

```sh
# A. buffer-on-path: remove `buffer.enqueue(packet)` on Mac copy -> targeted run `Executed 3 tests, with 6 failures`, TEST FAILED exit 65
# B. QA scratch test on Mac copy (added test/QAScratchTests.swift on Mac only, not repo):
#    QA_OBS decode-failure scheduled = 1 log = ["Playback started","decode failure: sequence 100: invalidFrame"]  (invalid ALAC skipped, no partial PCM, next valid packet scheduled; no crash)
#    QA_OBS duplicate scheduledPCMCount = 2  (a duplicate sequence is still scheduled; no retransmit, no underrun)  -> MINOR-2
```

Regression R1/R3/R4/R5/R7/R8 re-checked (see `## Regressions`); R12/R14 no-skips; `git check-ignore`. R6 not due (no display-name change). Logs under `` and `/tmp/opencode/task-037-qa-test.log`.

## Findings

Ordered BLOCKER → MAJOR → MINOR. None block.

1. **MINOR-1 — criterion names `scheduledPCM.count`, test exposes `scheduledPCMCount`.** `PlaybackCoordinatorTests.swift:77` asserts `engine.scheduledPCMCount == 1`; fake records one scheduled buffer per `scheduleBuffer` (`:216-228`). Semantics = count of one scheduled PCM; no `scheduledPCM` array property on any shipped type. Not a defect; note for clarity. Smallest change if literal naming is wanted: rename fake property (test-only). No production change.
2. **MINOR-2 — duplicate / late packets are still scheduled; retransmit-only forward handling.** `noteSequence` returns `[]` for distance 0 and late/wrapped arrivals (`PlaybackCoordinator.swift:173-176`) but the packet is still `enqueue`d and drained (`:155-156`); since the buffer is drained each call, a repeated sequence is scheduled again. Empirical on Mac copy: duplicate seq → `scheduledPCMCount == 2`. Late retransmitted packets drain after newer packets; retransmit is requested only for forward gaps within `buffer.depth` (`:179`); wider jumps produce no retransmit and are left to `AudioBuffer` underrun. Dev discloses late-packet ordering (`journal/<role>.md` TASK-037 "For the tester"). Not a TASK-037 criterion; real S3 concern FEAT-006 already gates. Smallest future change: drop duplicates by `lastSequenceNumber`/buffer `enqueue` result, or hold for reorder. No action for this task.
3. **MINOR-3 — EventLog milestone set is partial vs FEAT-006 list.** `retransmit issued`, `decode failure`, `output failure`, start/stop logged; `underrun` only if `EventLog` is given to the injected `AudioBuffer`; `NTP timing established` and `output route change` not emitted (no such events occur in this coordinator; `NTPTiming` is TASK-030, route observation not in scope). Task says log milestones *when available*; testable contract is the 3 counts. Not a criterion. No action.
4. **Note (process, not code) — regression expectation is stale; corrected.** TASK-037 DoD says `R2` ≥ 127 "expect 130 after this task"; FEAT-006 says `R2` ≥ 127 after TASK-035; actual observed is **133** (130 after TASK-036 + 3 new `PlaybackCoordinatorTests`; `StreamKeyTests` was already inside 130). QA has raised `qa/REGRESSION.md` R2 high-water **130 → 133** and added **R27**. Task file's stale "130" left untouched (PM-owned; only BA may change task `status`). Dev's `journal/<role>.md` independently flags the same 133.
5. **Note (scope) — working tree beyond the task.** `git diff HEAD` also shows BA/PM-owned `docs/STATE.md`, `play-two/docs/STATE.md`, `play-two/backlog/BOARD.md`, `play-two/backlog/TASK-037` (`status: in-review`, `attempts: 1`) edits, plus `journal/<role>.md` (allowed), my QA outputs, and pre-existing untracked `play-two/src/FairPlayC/v2-source-notice.md` (TASK-038, parked) + `play-two/qa/scratch-*`. **No tracked source/test change outside the two task files; nothing forbidden touched.** These are not TASK-037 developer scope violations; listed for G4.
6. **Note (process) — commit not yet made.** DoD "one commit `play-two/TASK-037: coordinate reception, decoding, playback` exists" cannot be verified pre-G4 (`git log` has no TASK-037 commit; changes uncommitted). Per PROCESS §13, BA commits after `PASS`. No QA action.
7. **Note (environment, pre-existing) — `docs/STACK.md` destination vs reality.** `STACK.md:17` names `iPhone 16e`/`OS=26.5`; real host has only `iPhone 14`, iOS 16.2 (`qa/REGRESSION.md` header, `qa/TEST-PLAN.md`, task's own verification command, `DEC-005` stale note). QA used the task-exact `iPhone 14,OS=16.2`. Not a TASK-037 defect; already tracked. No action.
8. **Flake honesty.** Known `HAPPairSetupTests` simulator-restart flake (SRP async timeouts / unpaired record; seen in TASK-036/038 and dev's TASK-037 first attempt `/tmp/opencode/task-037-test-first-attempt.log`, dev `20261205T182558Z-test.log`). **My single identical command was clean first attempt (133/0); no flake; no rerun required.** No `XCTSkip`; no suite excluded. `nw_listener_socket_inbox_create_socket ... SO_NECP_LISTENUUID` lines are known-harmless (R20); `xcrun devicectl` absent on Xcode 14.2/macOS 12 noted by `check`; unrelated to TASK-037.
9. **Not S3 / no real crypto.** Real RTP payload decryption not cut (`DEC-022`); `RTSP SETUP` `501`, key discarded; `FairPlay.placeholderAudio` not used; seam `decryptPayload` required, no default, no fake crypto shipped; production would inject a real decryptor. Matches task Notes + `FEAT-006`.

## Regressions

Full list re-run (`qa/REGRESSION.md`), not only the feature. The task's own full bundle is the regression vehicle; static rows re-checked on host.

- **R2 (high-water, updated):** full bundle **`Executed 133 tests, with 0 failures`, `** TEST SUCCEEDED **`, exit 0** `/tmp/opencode/task-037-qa-test.log`, `20261205T193954Z-test.log`. Count **133 ≥ 127** (task DoD) and ≥ previous **130** (TASK-036). Per-suite in my run: `PlaybackCoordinatorTests` 3, `StreamKeyTests` 3, `ALACDecoderTests` 3, `AudioBufferTests` 3, `AudioOutputTests` 3, `RetransmitRequestTests` 3, `RTPPacketTests` 4, `NTPTimingTests` 3, `PlaybackTimingTests` 3, `StreamTransportTests` 3, `FairPlayTests` 7, `FairPlayFieldTests` 4, `SRPTests` 14, `HAPServerTests` 10, `HAPPairSetupTests` 4, `HAPPairVerifyTests` 4, `HAPPairingStoreTests` 5, `AccessoryIdentityTests` 4, `ReceiverListenerTests` 4, … all `with 0 failures`. `grep -cE "Test Case '.*' failed"` → **0**. No test deleted/skipped. QA updated R2 + added R27.
- **R1** build `iphonesimulator`: `** BUILD SUCCEEDED **`, app at `build/Build/Products/Debug-iphonesimulator/PlayTwo.app`, exit 0 `20261205T195617Z-build.log`. (Test target also compiled in R2 run.)
- **R3** project contract: `packages:` 0 · `iOS: "15.0"` line 13 · scheme `PlayTwo:` · `DEVELOPMENT_TEAM` 0 · (unchanged `project.yml`; generated `PlayTwo.xcodeproj` re-created on Mac, gitignored). xcodegen `Created project` exit 0.
- **R4** port-7000: `HAPServer.route` `GET /info`/`POST /pair-setup`/`POST /pair-verify`/404 `src/HAP/HAPServer.swift:134-145`; `static let response` gone; `HAPServerTests` 10 + `ReceiverListenerTests` 4 in 133/0; static `sed` match.
- **R5** no skips: `no skips`; `*.xcodeproj/` + `build/` in `.gitignore`; no generated file tracked.
- **R7** rename complete: `AirPlayReceiver` none; `bundleIdPrefix` 0; `CFBundleDisplayName` 0; both plists gitignored.
- **R8** identity/TXT: `static let features: UInt64 = 0x3C356BD04A7FCA00` `src/AirPlay/AirPlayTXTRecord.swift:23`; `AirPlayTXTRecordTests` 8 in 133/0.
- **R9-R26** green inside 133/0 (`AppStateTests`5, `ReceiverStatusTests`5, `EventLog*`, `R4`, `SRP`14, `R14`, `R15`, `R16` `FairPlayTests`7 `**` + `v2` notice `R25` static empty-diff + `grep -F` not re-run-but-source-untouched, `R26` `StreamKey` `Foundation`-only / no `placeholderAudio` / `StreamKeyTests`3). R25 notice + `source-notice.md` untouched by TASK-037. **R6** not due.
- No row deleted or retired. No regression `FAIL`. **No silently skipped test.**

`qa/REGRESSION.md` updated this turn: R2 high-water **130 → 133** + **R27** (`PlaybackCoordinator`, TASK-037).

## Unverifiable on this host

- **iOS execution happens on the Mac**, not this Linux host (`docs/STACK.md`, `qa/TEST-PLAN.md`). Every PASS claim here is from **quoted build output** in my clean run; nothing is claimed from host-only reasoning.
- **Not S3 / not audible.** Real RTP-payload decryption, RTSP `SETUP`, live Apple TV streaming, FairPlay key handoff, 10-minute S3 listen, `NTP timing established`, `output route change`, production `CoreAudioOutputEngine` render, device audio — **out of scope** (task Notes; `DEC-022`; `FEAT-006` "not S3-dispatch-ready"). Human iPhone-6s observation (feature `S3`) remains. Production `CoreAudioOutputEngine` render path not exercised (fakes injected; simulator deadlocks on real engine; pre-existing `R24`).
- **Late-retransmit reordering / duplicate re-scheduling** observed and recorded (MINOR-2); not a TASK-037 criterion.
- No `XCTSkip`; no flaky test observed in my run; known `HAPPairSetupTests` flake reported honestly above; my identical command wasn't needed twice.

## Verdict

`PASS` only if every criterion has evidence, no regressions and no blockers.

**Verdict:** PASS

**Next:** all 4 criteria verified independently with quoted build output on a clean check→sync→xcodegen→exact-command cycle (133/0); buffer-on-decode-path independently mutation-proven; seam-has-no-default and no-socket/no-`AVAudioEngine` independently confirmed; scope limited to the two task files + allowed `journal/<role>.md`; no forbidden path touched. Regression `R2` updated to observed **133**; `R27` added. 4 MINOR/notes recorded, none blocking. BA G4 may commit `play-two/TASK-037: coordinate reception, decoding, playback`. Not claimed S3.
