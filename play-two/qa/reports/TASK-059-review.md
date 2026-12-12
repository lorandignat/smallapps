---
id: TASK-059-review
task: TASK-059
feature: FEAT-012
verdict: PASS
date: 2026-12-12
attempt: 1
---

# Review — TASK-059 Answer NTP timing requests on the session timing port

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given a 48-byte request on the bound port, the datagram that comes back is 48 bytes, byte 0 is `0x24`, and bytes 40..47 equal the request's transmit timestamp. | PASS per `DEC-030` (the literal wording is a task defect, see Findings) | **Implementation:** the pure builder returns a 48-byte reply with byte 0 `0x24`, `reply[24..32] = request[40..48]`, and receive/transmit written from one clock reading at 32..39/40..47 (`src/Net/NTPResponder.swift:126-141`); the timestamp conversion is NTP fixed point over the 1900 epoch (`:145-154`). **Checked-in tests:** `testResponseForA48ByteRequestIsAServerReplyEchoingTheOrigin` (`test/NTPResponderTests.swift:22-37`) asserts length 48, byte 0, origin echo at 24..31, and the exact clock word at both 32..39 and 40..47; the real UDP round trip repeats all of it on the bound port (`:97-106`). My independent run: `NTPResponderTests` 6/0 (`/tmp/opencode/task-059-qa.log:435-436`). The request's origin `0x1122…` differs from the clock word, so an origin/transmit swap would fail the test. |
| 2 | Given a 20-byte datagram, no response is sent and the responder keeps running. | PASS | **Implementation:** `response(for:)` returns `nil` below 48 bytes (`src/Net/NTPResponder.swift:128`), and `receive` re-arms the read regardless of whether a reply was sent (`:198-199`). **Checked-in tests:** the builder rejects 0/1/20/47 bytes and still answers a 48-byte prefix of an extended packet (`test/NTPResponderTests.swift:41-54`); the UDP test sends a 20-byte datagram with an inverted reply expectation and then gets a second valid request answered on the same responder (`:108-116`). In my run that test passed in 0.523 s, which includes the 0.5 s no-reply wait (`/tmp/opencode/task-059-qa.log:423`). |
| 3 | `start()` twice is a no-op and `stop()` twice is safe; no fixed port is used in tests. | PASS | **Implementation:** `start()` guards `listener == nil` (`src/Net/NTPResponder.swift:72-73`); `stop()` nils the listener once and cancels connections asynchronously, so a second call is a no-op (`:101-114`). **Checked-in test:** `testStartTwiceIsANoOpAndStopTwiceIsSafe` (`test/NTPResponderTests.swift:121-157`) calls each twice, waits for one `listening`/`failed` and one `cancelled`, and asserts `listeningCount <= 1`. No fixed port: the socket tests bind `.any` (`:72,122`); the only `7002` occurrences (`:163,166,170`) are data handed to `SpyResponderFactory`, which opens no socket (`:251-268`). |
| 4 | `NTPResponderTests` passes inside the full bundle. | PASS | My independent run: `Test Suite 'NTPResponderTests' passed` (`/tmp/opencode/task-059-qa.log:435`) + `Executed 6 tests, with 0 failures` (`:436`), inside `Executed 230 tests, with 0 failures (0 unexpected)` (`:805,807`) and `** TEST SUCCEEDED **` (`:815`). Archive `20261212T211632Z-test.log`. |

## What I ran

Mac lock checked first (`pgrep -f xcodebuild`) → `FREE`, no wait. One independent verification cycle from the workspace root:

```sh
pgrep -f xcodebuild >/dev/null && echo BUSY || echo FREE   # FREE
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
   2>&1 | tee /tmp/opencode/task-059-qa.log
```

Suite result: `Executed 230 tests, with 0 failures`, `** TEST SUCCEEDED **`, exit 0, no flake, no reset, no retry. Logs: `/tmp/opencode/task-059-qa.log`, `20261212T211626Z-run.log` (lock), `...211629Z-sync.log`, `...211630Z-run.log` (xcodegen), `...211632Z-test.log`.

Full-bundle lines I read rather than trusted:

```text
/tmp/opencode/task-059-qa.log:423: Test Case '-[PlayTwoTests.NTPResponderTests testAnswersAValidRequestAndIgnoresAShortDatagramOnTheBoundPort]' passed (0.523 seconds).
/tmp/opencode/task-059-qa.log:435: Test Suite 'NTPResponderTests' passed at 2026-12-12 23:22:29.728.
/tmp/opencode/task-059-qa.log:436: 	 Executed 6 tests, with 0 failures (0 unexpected) in 0.532 (0.535) seconds
/tmp/opencode/task-059-qa.log:603: Test Suite 'RTSPStreamPipelineTests' passed at 2026-12-12 23:22:30.097.
/tmp/opencode/task-059-qa.log:604: 	 Executed 7 tests, with 0 failures (0 unexpected) in 0.011 (0.014) seconds
/tmp/opencode/task-059-qa.log:805: 	 Executed 230 tests, with 0 failures (0 unexpected) in 777.123 (777.243) seconds
/tmp/opencode/task-059-qa.log:815: ** TEST SUCCEEDED **
```

## Probes against gaming

- **The UDP round trip really binds and exchanges.** It did not take the early-return at `test/NTPResponderTests.swift:90-95`: the test ran 0.523 s (0.5 s of that is the inverted no-reply wait, so a builder-only fallback would be milliseconds), and during it the log shows `nw_listener_inbox_accept_udp` lines (`/tmp/opencode/task-059-qa.log:420-422`), i.e. a bound UDP listener accepted datagrams. The dev's run shows the same 0.524 s.
- **NTP epoch offset is right.** `NTPResponder.epochOffset = 2_208_988_800` (`src/Net/NTPResponder.swift:32`); independently computed 1900-01-01 → 1970-01-01 = 2,208,988,800 s in Python.
- **Fixed-point conversion is sane.** For `1_000_000_000.5` Unix: NTP seconds `3_208_988_800 = 0xBF454880`, fraction `0.5 × 2^32 = 0x80000000`; independent Python gives the same, matching the test's `expectedWord`. The Unix epoch maps to `0x83AA7E80`, asserted by `testTimestampUsesTheNTPEpochAndFixedPoint` (`test/NTPResponderTests.swift:58-67`). The 2036 rollover is exactly 2^32 seconds, so the documented `UInt32` era wrap is correct NTP behaviour.
- **No fixed port.** `NTPResponder(port: .any)` at `test/NTPResponderTests.swift:72,122`; `7002` only reaches the spy factory (`:163`), which never binds.
- **Short-datagram path keeps serving.** The follow-up valid request after the 20-byte datagram is answered (`:112-116`), so a responder that silently stopped reading would fail.
- **Not vacuous by counts.** 230 = 224 (TASK-058 high-water) + 6 `NTPResponderTests`; no existing test removed or weakened; all 38 suites report 0 failures.
- **No skips:** `grep -rnE 'XCTSkip|\.skip' play-two/test` → no skips.

## Scope check

`git status --short` plus `git diff --name-only HEAD -- play-two/src play-two/test`:

```text
play-two/src/RTSP/RTSPStreamPipeline.swift   # scoped (modified)
play-two/src/Net/NTPResponder.swift          # scoped (new)
play-two/test/NTPResponderTests.swift        # scoped (new)
play-two/journal/<role>.md                     # developer journal
play-two/backlog/BOARD.md                   # BA: dispatch bookkeeping
play-two/backlog/tasks/TASK-059-...md       # BA: status in-progress, attempts 1
play-two/docs/DECISIONS.md                  # BA: DEC-030
play-two/docs/STATE.md                     # BA: active-task line
```

The three scoped files plus `journal/<role>.md` are the developer's work; the backlog/docs edits are the dispatcher's own bookkeeping and `DEC-030` (owner: ba, accepted). Protected paths unchanged: `git diff --name-only HEAD -- play-two/src/RTSP/RTSPRouter.swift play-two/src/FairPlayC play-two/project.yml play-two/qa` → empty; the untracked `src/FairPlayC/v2-source-notice.md` and `qa/scratch-*` entries predate this task (TASK-038/R25 and earlier QA scratch).

## Findings

1. **Task defect (wording, not code):** criterion 1 says the response's bytes 40..47 equal the request's transmit timestamp, which contradicts the same task's context sentence and NTP semantics. `DEC-030` settles it: origin at 24..31 echoes request 40..47; receive/transmit at 32..39/40..47 come from the clock. The code and tests implement `DEC-030`. PM should re-cut criterion 1.
2. **Minor observation:** the UDP round-trip test silently returns (passes) if the simulator refuses to bind (`test/NTPResponderTests.swift:90-95`). In this run it did bind, and this is the same accepted policy as R20's `RTPReceiver` test, but a future bind failure would not be visible in the result.
3. **Minor observation:** `NTPResponder.response(for:)` does not inspect the request's mode/version; any ≥48-byte datagram gets a mode-4 reply. The criteria do not require validation, but TASK-060 may want to decide whether that matters for the real sender.

## Regressions

From `qa/REGRESSION.md`, re-run against the same independent 230/0 bundle:

- **R2 high-water 224 → 230** — `Executed 230 tests, with 0 failures`, `/tmp/opencode/task-059-qa.log:805,807`, `** TEST SUCCEEDED **` `:815`; archive `20261212T211632Z-test.log`. TASK-059 added exactly 6 `NTPResponderTests`.
- **R44 added** for the NTP timing responder (details in `qa/REGRESSION.md`).
- **Per-suite spot checks in my run (all 0 failures):** `NTPResponderTests` 6, `RTSPStreamPipelineTests` 7, `RTSPRouteTests` 19, `RTSPTransportSessionTests` 34, `PlaybackCoordinatorTests` 4, `RTPPayloadDecryptorTests` 6, `PayloadKeyTests` 5, `HAPServerTests` 10, `ReceiverListenerTests` 4, `SRPTests` 14, `FairPlayTests` 6, `AirPlayTXTRecordTests` 8, `ReceiverStatusTests` 5, `AppStateTests` 5, `EventLogExportTests` 3, `StreamTransportTests` 3, `PlaybackTimingTests` 3, `NTPTimingTests` 3, `RTPPacketTests` 4, `RetransmitRequestTests` 3, `ALACDecoderTests` 3, `AudioBufferTests` 3, `AudioOutputTests` 3, `StreamKeyTests` 3, `HAPPairVerifyTests` 5, `HAPSecureChannelTests` 10, `ServiceAdvertiserTests` 7, `HAPServicePublisherTests` 4, `HAPTXTRecordTests` 5, `TLV8Tests` 5, `HAPPairingStoreTests` 5.
- **TASK-058 pipeline tests remain socket-free:** `RTSPStreamPipelineTests` 7/0 (`/tmp/opencode/task-059-qa.log:603-604`); `grep -nE 'NWListener|NWConnection|NWParameters|NTPResponder\(' play-two/test/RTSPStreamPipelineTests.swift` → no match; no `nw_listener` log lines occur between that suite's start and end.
- **Static rows:** R3 `project.yml` — 0 `packages:`, `iOS: "15.0"` at line 13, scheme `PlayTwo:`, 0 `DEVELOPMENT_TEAM`; R5 no `XCTSkip`/`.skip`, `.gitignore` still ignores `*.xcodeproj/` (line 2) and `build/` (line 5); R7 no `AirPlayReceiver` in `project.yml`/`src`/`test`, 0 `bundleIdPrefix`, 0 `CFBundleDisplayName`, generated plists ignored.

## Unverifiable here

- Nothing in the criteria is blocked: the full suite ran on the Mac bridge.
- No real AirPlay sender or iPhone is involved; the responder is verified with synthetic NTP datagrams on the simulator. The real sender's clock-offset exchange is TASK-061's on-device observation.
- iOS 15.0 runtime is not available on this host (iPhone 14 / iOS 16.2 only), consistent with the documented regression note.
