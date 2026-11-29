---
id: TASK-031-review
task: TASK-031
feature: FEAT-006
verdict: PASS   # PASS | FAIL | BLOCKED
date: 2026-11-29
attempt: 1
---

# Review — TASK-031 Receive RTP audio packets

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given a datagram whose first 12 bytes are a valid RTP header (RFC 3550 §5.1, V=2) with sequence number 7, timestamp 12345, payload type 96 and marker bit set, followed by 4 payload bytes, when `RTPPacket.parse(_:)` runs, then it returns a non-nil packet with `sequenceNumber == 7`, `timestamp == 12345`, `payloadType == 96`, `marker == true` and `payload.count == 4`. | PASS | `test/RTPPacketTests.swift:22-44` (`testValidPacketParsesHeaderAndPayload`, synthetic fixture `0x80 0x80\|96 0x00 0x07 0x00 0x00 0x30 0x39 0x11 0x22 0x33 0x44` + `0xDE 0xAD 0xBE 0xEF`; asserts non-nil, seq=7, ts=12345, pt=96, marker, `payload.count==4`, `payload == Data(...)` passthrough). `/tmp/opencode/task-031-qa.log:292-293` `Test Case '-[PlayTwoTests.RTPPacketTests testValidPacketParsesHeaderAndPayload]' passed`. Implementation `src/Audio/RTPPacket.swift:57-84` (big-endian; `payload = Data(bytes[headerLength...])` line 76). Independent standalone `swiftc` probe (QA-built, synthetic-only) re-asserts seq=7/ts=12345/pt=96/marker=1/`payload.count==4`/payload passthrough + `ssrc == 0x11223344` → all `PASS`, `ALL CHECKS PASSED` (`20261129T163815Z-run.log`, `qa/scratch-rtpcheck/main.swift`). Field layout cross-checked against RFC 3550 §5.1: byte0 `V(2) P(1) X(1) CC(4)`, byte1 `M(1) PT(7)`, bytes2-3 seq, bytes4-7 timestamp, bytes8-11 SSRC. |
| 2 | Given a datagram shorter than 12 bytes, when `RTPPacket.parse(_:)` runs, then it returns `nil` with no crash. | PASS | `src/Audio/RTPPacket.swift:59` `guard bytes.count >= headerLength else { return nil }`; `bytes` materialized `[UInt8](data)` line 58, so no out-of-range read. `test/RTPPacketTests.swift:48-55` (`testDatagramShorterThanHeaderReturnsNil`, 11-byte datagram + empty `Data`). `/tmp/opencode/task-031-qa.log:285-286`. Independent probe: `n = 0...11` short datagrams all `nil`, no crash; exactly-12-byte header → non-nil + empty payload (`20261129T163815Z-run.log`). |
| 3 | Given a datagram whose RTP version field is not 2, when `RTPPacket.parse(_:)` runs, then it returns `nil` with no crash. | PASS | `src/Audio/RTPPacket.swift:61-62` `let version = (bytes[0] >> 6) & 0x03; guard version == rtpVersion` (`rtpVersion = 2` line 24). `test/RTPPacketTests.swift:59-71` (`testNonVersion2ReturnsNil`, version 1, `0x40`, same otherwise-valid packet). `/tmp/opencode/task-031-qa.log:287-288`. Independent probe: version 0, 1, 3 → `nil`, no crash; version 2 ok (`20261129T163815Z-run.log`). |
| 4 | Given an `RTPReceiver` constructed on an ephemeral port, when `start()` then `stop()` is called on the simulator, then the calls complete without a crash (the resulting state may be `.listening` or `.failed`). | PASS | `src/Net/RTPReceiver.swift`: `init(port: NWEndpoint.Port = .any)` line 53 (`NWEndpoint.Port.any` ephemeral, no fixed port), `start()` line 62, `stop()` line 91 (cancels listener + tracked connections, idempotent), `state` line 44, `.listening`/`.failed(NWError)` lines 160-163. `test/RTPPacketTests.swift:75-105` (`testRTPReceiverStartStopOnEphemeralPortDoesNotCrash`, `RTPReceiver(port: .any)`, waits `XCTestExpectation` ≤5 s for `.listening`/`.failed`, asserts resulting state, calls `stop()`, no crash). `/tmp/opencode/task-031-qa.log:289-291` passed (0.004 s). Run on **iPhone 14 / iOS 16.2 simulator, Xcode 14.2, macOS 12.7.6**. Harmless pre-existing `nw_listener_socket_inbox_create_socket setsockopt SO_NECP_LISTENUUID failed [2: No such file or directory]` simulator noise at `/tmp/opencode/task-031-qa.log:290`. |
| 5 | `RTPPacketTests` passes: `Test Suite 'RTPPacketTests' passed` and `Executed 4 tests, with 0 failures`, covering the four cases above. | PASS | `/tmp/opencode/task-031-qa.log:294-295` `Test Suite 'RTPPacketTests' passed at 2026-11-29 18:25:32.793.` + `Executed 4 tests, with 0 failures (0 unexpected) in 0.010 (0.012) seconds`. Four tests: `testValidPacketParsesHeaderAndPayload`, `testDatagramShorterThanHeaderReturnsNil`, `testNonVersion2ReturnsNil`, `testRTPReceiverStartStopOnEphemeralPortDoesNotCrash`. No `XCTSkip`/`.skip`. `test/RTPPacketTests.swift`. |

**v1 policy on CSRCs / extensions / padding (task note; "reject or skip explicitly; document the choice in the test comment").** `RTPPacket.parse` **rejects** — returns `nil`, no crash, nothing silently mis-parsed — when CSRC count > 0, the header-extension (X) bit is set, or the padding (P) bit is set (`src/Audio/RTPPacket.swift:64-69`, masks `0x20`/`0x10`/`0x0F`, version checked first at `:61-62`). Documented in code (`src/Audio/RTPPacket.swift:11-17`) and in the test file header (`test/RTPPacketTests.swift:10-17`). These are not part of criteria 1-5 (criterion 1's fixture has `P=0,X=0,CC=0`); independently probed: P→nil, P+pad-bytes→nil, X→nil, `CC=1...15`→nil (`20261129T163815Z-run.log`). Payload type is not validated; empty payload accepted; `Data` slices (nonzero `startIndex`) safe; parse returns a value, no input aliasing; repeat parse `Equatable`-equal. Audio decryption of `payload` is out of scope; payload passed through as `Data` (`src/Audio/RTPPacket.swift:46-48`, `:76`; `RTPReceiver` drops malformed, emits only parseable `src/Net/RTPReceiver.swift:127-141`, `onPacket` called only when `RTPPacket.parse` non-nil `:132-134`).

## What I ran

```sh
# Mac bridge preamble (R1/R2); repo root /homedir/agent/opencode/apps
xcodebuild -version                                   # exit 0 — macOS 12.7.6, Xcode 14.2 (14C18), x86_64; bridge up; `devicectl` absent on Xcode 14.2 (harmless)
rsync -a <project> <build-host>:<build-dir>/                           # exit 0 — rsync push to play-two
xcodegen generate   # exit 0 — `Created project at .../play-two/PlayTwo.xcodeproj`

# task verification command, exit 0
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-031-qa.log
#   ** TEST SUCCEEDED ** ; `ok — log: .../20261129T161812Z-test.log`
#   pipeline not timed out at 600s here; full output also in `20261129T161812Z-test.log`
#   xcresult (Mac): .../play-two/build/Logs/Test/Test-PlayTwo-2026.11.29_18-18-15-+0200.xcresult

# exact task greps on the captured log
grep -E "Test Suite 'RTPPacketTests' (passed|failed)" /tmp/opencode/task-031-qa.log   # -> Test Suite 'RTPPacketTests' passed at 2026-11-29 18:25:32.793.
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-031-qa.log | tail -1
#   -> Executed 113 tests, with 0 failures (0 unexpected) in 862.544 (862.629) seconds

# independent QA verification (not re-using developer tests)
grep -nE 'XCTSkip|\.skip' -r play-two/test || echo 'no skips'                          # -> no skips
git diff --name-only -- play-two/src play-two/test play-two/project.yml               # -> only the 3 new scoped files (untracked); no tracked source modified
git diff --name-only -- play-two/project.yml                                          # -> empty
grep -c 'packages:' play-two/project.yml                                              # -> 0
grep -n 'iOS: "15.0"' play-two/project.yml                                            # -> 13:    iOS: "15.0"
grep -A1 '^schemes:' play-two/project.yml                                             # -> schemes:\n  PlayTwo:
grep -c 'DEVELOPMENT_TEAM' play-two/project.yml                                       # -> 0

# standalone compile + run of the real source on the Mac (QA scratch in qa/, synthetic fixtures only)
mkdir -p /tmp/rtpcheck && swiftc "play-two/src/Audio/RTPPacket.swift" "play-two/qa/scratch-rtpcheck/main.swift" -o /tmp/rtpcheck/rtpcheck && /tmp/rtpcheck/rtpcheck
#   -> 64 PASS lines, `ALL CHECKS PASSED`, exit 0 ; `20261129T163815Z-run.log`
```

QA scratch helpers created **inside `qa/` only** (never `src/`, `test/`, `project.yml`, no `DEC-###`, no new framework/SDK — `Network.framework` + `Foundation` only, already in `docs/STACK.md`): `play-two/qa/scratch-rtpcheck/main.swift`, `play-two/qa/scratch-rtpreceiver/main.swift`. No production code changed; no test recorded, skipped, or deleted.

## Findings

Ordered by severity. **No BLOCKER, no MAJOR.**

1. **MINOR** — `src/Audio/RTPPacket.swift:18-48` — `RTPPacket` does not expose `version`, `padding`, `extension`, or `csrcCount` output properties; those header fields are *read to gate rejection* (version must be 2; P/X/CC must be clear) rather than surfaced. This is **not** a criterion failure: TASK-031's acceptance criteria (1-5) require only `marker`, `payloadType`, `sequenceNumber`, `timestamp`, `ssrc`, `payload`, and the task note explicitly says CSRCs/extensions/padding "are not required for v1 audio; reject or skip them explicitly rather than silently mis-parsing" and "no invention." On every non-nil result `version == 2`, `padding == false`, `extension == false`, `csrcCount == 0` by construction. Repro: `RTPPacket.parse(valid)`; inspect stored properties. Smallest acceptable change (optional, BA call): add `let version: UInt8` / `let padding: Bool` / `let extension: Bool` / `let csrcCount: UInt8` populated from byte 0. No change needed to pass.
2. **MINOR** — `src/Net/RTPReceiver.swift:27-33` — the kernel-assigned ephemeral port actually bound is not surfaced; `port` echoes the requested `.any`, and the code documents that the bound number is available only on the private `listener`. **Not** a criterion failure (criterion 4 requires construct-on-ephemeral + start/stop no crash; `onPacket` does not need the port). Repro: `RTPReceiver(port: .any)`. Smallest acceptable change (optional): expose `listener?.port` after `.listening`. No change needed to pass.
3. **MINOR** — `src/Net/RTPReceiver.swift:127-141` — whether `onPacket` actually fires on a real inbound UDP datagram (and drops malformed datagrams) is **not** asserted by any automated test; `testRTPReceiverStartStopOnEphemeralPortDoesNotCrash` covers only start/stop no-crash (criterion 4 does not require it; the goal "emitting parsed packets" is satisfied by `onPacket?(packet)` at `:133` and `RTPPacket.parse` gating at `:132`). My QA-scratch live-UDP probe (`qa/scratch-rtpreceiver/main.swift`, compile `RTPPacket.swift + RTPReceiver.swift + main.swift -framework Network`) was **not completed** because the Mac bridge dropped mid-session (see Unverifiable on this host); emission correctness is asserted here by **code inspection**, not execution. Smallest acceptable change (optional): add a simulator test sending one synthetic datagram to an ephemeral `NWConnection` and asserting `onPacket`, plus a malformed-datagram-not-delivered assertion. Not a criterion failure.
4. **MINOR** — transient environmental, not a defect. `docs/STACK.md` `docs/PROCESS.md` note a flaky SRP-3072 layer; TASK-030 saw `SRP/HAP` watchdog flakes; here the full bundle ran **clean 113/0**. Separately, the Mac bridge became unreachable (`ssh: connect to host <build-host> port 22: Connection timed out`, `20261129T164*-*.log`, `20261129T165354Z-check.log`) **after** all required evidence was captured; it does not affect the recorded result. (Project `docs/STATE.md` itself notes "Mac bridge down since 2026-11-29T13:36Z"; my runs at 2026-11-29T16:18-16:38Z were green.) No criterion or regression depends on re-running now.
5. **MINOR** — `test/RTPPacketTests.swift:51` the 11-byte truncated fixture uses `0x80`-lead bytes; criterion 2 says "shorter than 12 bytes" and my independent probe covered `n = 0...11` incl. empty; the automated test itself only checks 11-byte + empty. Not a failure. (Mirrors the task's own fixture.)

## Regressions

`qa/REGRESSION.md` is the source; **R2 run = full bundle**. No regression broke.

- **R2 (existing tests, count never drops): PASS.** `xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2'` → `** TEST SUCCEEDED **`, `/tmp/opencode/task-031-qa.log:423,425` `Executed 113 tests, with 0 failures (0 unexpected) in 862.544 (862.629) seconds`; `20261129T161812Z-test.log`. **113 = prior high-water 109 + 4 new RTPPacketTests**; high-water raised **109 → 113**. Clean run; no pre-existing SRP/HAP flakiness occurred (task notes it is possible; not seen here).
- **R1 (app still builds for simulator): PASS.** App + `PlayTwoTests` built for `iphonesimulator` and `** TEST SUCCEEDED **`; `PlayTwo.app` produced; project regenerated via `xcodegen`. (An extra standalone `xcodebuild build ... iphonesimulator` re-run was attempted after the session but the bridge was down — see Unverifiable; `** TEST SUCCEEDED **` on the same tree is the build evidence. R1 last fully green 2026-11-16.)
- **R3 (project.yml contract): PASS.** `packages:`→0, `iOS: "15.0"`→line 13, scheme `PlayTwo:`, `DEVELOPMENT_TEAM`→0; `project.yml` unmodified; no new dependency.
- **R4/R8/R9/R10/R11/R12-R18:** all in the 113/0 bundle; not individually re-targeted; no source touched outside scope. `HAPServerTests` 10/0, `ReceiverListenerTests` 4/0, `SRPTests` 14/0, `FairPlay*` 11/0, `StreamTransportTests` 3/0, `PlaybackTimingTests` 3/0, `NTPTimingTests` 3/0 all `passed`.
- **R5 (no silently skipped; generated project ignored): PASS.** `grep -rnE 'XCTSkip|\.skip' play-two/test` → `no skips`; `.gitignore` has `*.xcodeproj/`, `build/`; no `XCTSkip`.
- **R6 (scaffold not vacuous) / R7:** not triggered (no display-name/project change; no source rename). 
- **Scope check:** developer diff = exactly `src/Audio/RTPPacket.swift` (new), `src/Net/RTPReceiver.swift` (new), `test/RTPPacketTests.swift` (new); nothing in `project.yml`, `src/HAP/`, `src/AirPlay/`, `src/Diagnostics/`, `src/RTSP/`, `src/PlayTwoApp.swift`, `src/ContentView.swift`, `docs/`, `scripts/`, `.opencode/`, no `src/Net`/`src/Audio` file modified; only `journal/<role>.md` appended (task-allowed). QA added only `qa/REGRESSION.md` updates, this report, `qa/journal` append, and scratch inside `qa/scratch-*`. No task status / board / state changed by QA. (Unrelated pre-existing dirty `FEAT-006`, `TASK-031` task, `docs/STATE.md`, `TASK-032..037`, `qa/reports/TASK-027/028`, unrelated `f1-stream-proxy` commits — left untouched.)
- **R2 high-water + row updates (same turn, per `qa/REGRESSION.md` rules):** high-water **109 → 113**; added **R19** (RTPPacket RFC 3550 parse) and **R20** (RTPReceiver UDP emit-parsed). No row deleted; no `DEC-###` retirement.

## Unverifiable on this host

- **iOS itself cannot run on this Linux host** (no Swift/Xcode/simulator); everything ran on the human's Mac through the build bridge, `platform=iOS Simulator,name=iPhone 14,OS=16.2` (Xcode 14.2, iOS 16.2). Per `docs/STACK.md`, PASS rests on quoted build output. **Live on-device / Apple-TV audio reception, real DRM, and real AirPlay traffic are out of scope** for TASK-031 and not verified.
- **No real DRM / key material / audio.** Fixtures are synthetic in-test bytes only (`test/RTPPacketTests.swift:7-8`); my QA probes synthetic only; payload decryption explicitly out of scope (`src/Audio/RTPPacket.swift:46-48`). No network loading beyond UDP reception; `RTPReceiver` binds UDP, no file loading. No real key material read or stored.
- **Transient Mac-bridge outage at end of session.** After all required evidence was captured, `ssh` to `<build-host>:22` timed out (`xcodebuild -version` / `sync` / `build` → `Connection timed out`, `20261129T164*-*.log`, `20261129T165354Z-check.log`). Consequently my **supplementary** (non-criterion) live-UDP `onPacket` probe (`qa/scratch-rtpreceiver/main.swift`, prepared) could not be compiled/run, and an **extra** standalone `xcodebuild build -scheme PlayTwo -sdk iphonesimulator` re-run could not be repeated. This does **not** block any criterion: the full `** TEST SUCCEEDED **` 113/0 run, the `RTPPacketTests` 4/0, the criterion-4 simulator result, the standalone `RTPPacket` compile+run, and app-build evidence (app + test bundle built, `** TEST SUCCEEDED **`) were all captured **before** the outage at `/tmp/opencode/task-031-qa.log`, `20261129T161812Z-test.log`, `20261129T163815Z-run.log`. Re-run `xcodebuild -version`; if green, `sync` + `xcodegen generate` + `build` and `swiftc ... -framework Network qa/scratch-rtpreceiver/main.swift` reproduce. Finding 3 records the onPacket-by-inspection limitation honestly.
- **Bound ephemeral port readback / version/padding/extension/CSRC output fields** — not required by any criterion; noted as MINOR findings 1-2.
- **iOS 15.0 runtime behaviour** — simulator is iOS 16.2; 15.0 is a compile-time deployment target (R3, build triple `x86_64-apple-ios15.0-simulator`); device behaviour is the human's, not claimed.
- **Re-running `R6` mutation probe** — not triggered (no display-name / scaffold change).

## Verdict

**PASS** — all 5 acceptance criteria have direct execution evidence on the iPhone 14 / iOS 16.2 simulator (Xcode 14.2, macOS 12.7.6): RFC 3550 12-byte-header parse (V=2, P/X/CC gated, marker, 7-bit PT, BE seq/timestamp/SSRC, payload passthrough; `nil`+no-crash for <12 bytes and version≠2) with `RTPPacketTests` **4/0**; `RTPReceiver` ephemeral-port `start()`/`stop()` no-crash `.listening`/`.failed`; plus an independent QA standalone `swiftc` edge-matrix on the real source (all `PASS`); **regression R2 full bundle 113/0 = 109 + 4**, no skips, scope respected, no `project.yml` change, no new dependency, synthetic fixtures only, no real DRM. No BLOCKER/MAJOR; 5 MINOR noted (incl. onPacket-fires not unit-asserted + transient post-evidence bridge outage). 

**Next:** BA may G4-commit `play-two/TASK-031: receive RTP audio packets`; QA raised R2 high-water to 113 and added R19/R20. (Mac bridge was down at session end; not needed for this verdict.) No rework.
