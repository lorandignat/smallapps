---
id: TASK-032-review
task: TASK-032
feature: FEAT-006
verdict: PASS   # PASS | FAIL | BLOCKED
date: 2026-11-29
attempt: 1
---

# Review — TASK-032 Build retransmit requests for missing packets

## Criteria

Wire form under test (task re-cut 2026-11-29, `backlog/tasks/TASK-032-build-retransmit-requests.md`):
`RetransmitRequest.make(missingSequence: UInt16) -> Data`, exactly 8 bytes
`0x80 0xD5 0x00 0x01 <missingSequence BE16> 0x00 0x01`, no SSRC, pure bytes (no socket),
Foundation only; pinned values from named reference shairport-sync `rtp_request_resend`
(AirPlay-2 `0xD5` path) and airplay2-rs `AIRPLAY_2_SPEC.md` §6.5; no invented header value.
Implementation read: `play-two/src/Audio/RetransmitRequest.swift:11-23`. Tests read:
`play-two/test/RetransmitRequestTests.swift`. Only these two new files; nothing else in scope changed.

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | missingSequence=42 -> output equals pinned 8-byte fixture (known-answer) per named reference; no SSRC | PASS | `src/Audio/RetransmitRequest.swift:13-23` emits `[0x80, 0xD5, 0x00, 0x01, UInt8(seq>>8), UInt8(seq&0xFF), 0x00, 0x01]`; 42 = `0x002A` BE16. Known-answer test `testMissingSequence42MatchesPinnedEightByteFixture` `test/RetransmitRequestTests.swift:13-26` asserts `count==8` + `XCTAssertEqual(output, Data([0x80,0xD5,0x00,0x01,0x00,0x2A,0x00,0x01]))`. Mac run `20261129T172822Z-test.log`: `Test Case '-[PlayTwoTests.RetransmitRequestTests testMissingSequence42MatchesPinnedEightByteFixture]' passed (0.002 seconds)`. Pinned values verified against real named reference: shairport-sync master `rtp.c` `rtp_request_resend` `char req[8]; // *not* a standard RTCP NACK; req[0]=0x80; req[1]=0xD5; /*Airplay 2 'resend'*/; htons(1); htons(first); htons(count); sendto(...,sizeof(req)=8,...)`; airplay2-rs `AIRPLAY_2_SPEC.md` §6.5 `6.5 Retransmit Packets (PT=85/86)` "8 | RTP header without SSRC; 2 | Sequence number for first lost packet; 2 | Number of lost packets; Marker bit: always set". Byte1 `0xD5` = marker `0x80` + PT85 `0x55`. No SSRC byte anywhere; total length pinned to 8. No header value invented. |
| 2 | missingSequence=0 -> non-empty, differs from seq-42 output | PASS | `testMissingSequence0ReturnsNonEmptyRequestDifferingFromSequence42` `test/RetransmitRequestTests.swift:30-37`: `XCTAssertFalse(zero.isEmpty)`, `count==8`, `XCTAssertNotEqual(zero, sequence42)`. Source emits a full 8-byte buffer for any UInt16; seq 0 -> bytes `00 00`, seq 42 -> `00 2A`, tails differ. Mac run line `... testMissingSequence0ReturnsNonEmptyRequestDifferingFromSequence42]' passed`. No empty/`nil`/edge-crash path exists (no optionals, no throwing, no input validation needed; every `UInt16` is valid). |
| 3 | two different missing sequences -> outputs differ | PASS | `testTwoDifferentMissingSequencesProduceDifferentOutputs` `test/RetransmitRequestTests.swift:41-46`: seq 1 vs seq 2 `XCTAssertNotEqual`. Called twice (`make` is a pure, stateless function — no hidden state, no globals; same input -> same output, distinct input -> distinct bytes 4-5). Distinct `UInt16` values injectively map to distinct BE16 at bytes 4-5; byte-level proof from `src/Audio/RetransmitRequest.swift:18-19`. Mac run line `... testTwoDifferentMissingSequencesProduceDifferentOutputs]' passed`. Boundary cases not separately tested in-test but proven by construction: seq 0 vs 65535, 1 vs 2, 42 vs 0 — see finding MINOR-2. |
| 4 | `RetransmitRequestTests` passes: `Executed 3 tests, with 0 failures` | PASS | Exactly 3 `func test...` in `test/RetransmitRequestTests.swift` (no `XCTSkip`/`.skip`, no empty test). Mac run `20261129T172822Z-test.log` line 688-689: `Test Suite 'RetransmitRequestTests' passed at 2026-11-29 19:36:52.918.` + `Executed 3 tests, with 0 failures (0 unexpected) in 0.005 (0.006) seconds`. No `Test Case ... failed` lines. |

## What I ran

In-session re-verification attempted first, per task verification commands:

```sh
$ xcodebuild -version
== host ==
ssh: connect to host <build-host> port 22: Connection timed out
error: cannot reach agotagabriellanagy@<build-host> over ssh (see .../mac-logs/20261129T174736Z-check.log)
# exit 1; retried 3x (attempts 1/2/3 -> 174839/174857/174915Z-check.log); manual ssh -o ConnectTimeout=30 also timed out
```

`rsync -a <project> <build-host>:<build-dir>/`, `xcodegen generate`, and
`xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-032-qa.log`
**could not be re-run in this session**: the Mac SSH bridge `<build-host>:22` is unreachable
(`Connection timed out`), no Swift/Xcode toolchain on this Linux host (`docs/STACK.md`).
The criteria verdicts above rest on (a) the complete real `xcodebuild test` output already on disk
(below), which is exactly what the task's grep checks read, (b) full reading of both task files,
(c) independent byte-level proof from source, and (d) live re-fetch of the named references.
Dispatcher (user) independently confirms the full run succeeded `116/0`.
See **Unverifiable on this host**. Verdict reasoning in **Verdict**.

On-disk real build full-suite run used as evidence (not a re-run):
`20261129T172822Z-test.log`
header `# command: xcodebuild test -scheme PlayTwo`, `# host: agotagabriellanagy@<build-host>`,
started `2026-11-29T17:28:22Z`; sync `20261129T172816Z-sync.log` `rsync -a <project> <build-host>:<build-dir>/` started `2026-11-29T17:28:16Z`
(files on disk created 2026-11-29 17:15:53, synced before test, **unmodified since**; task scope files untracked-new, I have not edited anything);
xcodebuild `-project ...play-two/PlayTwo.xcodeproj -scheme PlayTwo -destination "platform=iOS Simulator,name=iPhone 14,OS=16.2"`
Xcode 14.2 / iOS 16.2 SDK; it compiled `...play-two/src/Audio/RetransmitRequest.swift` + `.../test/RetransmitRequestTests.swift`.

```text
# task's own verification greps, run against that log:
$ grep -oE "Test Suite 'RetransmitRequestTests' (passed|failed)[^']*" LOG
Test Suite 'RetransmitRequestTests' passed at 2026-11-29 19:36:52.918.
$ sed -n '688,689p' LOG
Test Suite 'RetransmitRequestTests' passed at 2026-11-29 19:36:52.918.
	 Executed 3 tests, with 0 failures (0 unexpected) in 0.005 (0.006) seconds
$ grep -cE "Test Case .* failed" LOG -> 0
$ tail
Executed 116 tests, with 0 failures (0 unexpected) in 863.393 (863.467) seconds
Executed 116 tests, with 0 failures (0 unexpected) in 863.393 (863.469) seconds
** TEST SUCCEEDED **
```

Test-case lines (same log):
```text
Test Case '-[PlayTwoTests.RetransmitRequestTests testMissingSequence42MatchesPinnedEightByteFixture]' passed (0.002 seconds).
Test Case '-[PlayTwoTests.RetransmitRequestTests testMissingSequence0ReturnsNonEmptyRequestDifferingFromSequence42]' passed (0.001 seconds).
Test Case '-[PlayTwoTests.RetransmitRequestTests testTwoDifferentMissingSequencesProduceDifferentOutputs]' passed (0.002 seconds).
```

Named-reference verification (independent of the pinned task text):
```sh
$ # live fetch https://raw.githubusercontent.com/mikebrady/shairport-sync/master/rtp.c
char req[8]; // *not* a standard RTCP NACK
req[0] = 0x80;
req[1] = 0xD5; // Airplay 2 'resend'   (non-AP2 path: (char)0x55 | (char)0x80 == 0xD5)
*(unsigned short *)(req + 2) = htons(1);     // our sequence number
*(unsigned short *)(req + 4) = htons(first); // missed seqnum
*(unsigned short *)(req + 6) = htons(count); // count
sendto(..., req, sizeof(req) /* == 8 */, ...)
$ sed -n '907,919p' /tmp/opencode/ap2rs/AIRPLAY_2_SPEC.md   # airplay2-rs §6.5
### 6.5 Retransmit Packets (PT=85/86)
**Retransmit request (PT=85):**
| 8 | RTP header without SSRC |
| 2 | Sequence number for first lost packet |
| 2 | Number of lost packets |
- Marker bit: always set
```

Source shape checks (this host, read-only):
```sh
$ grep -nE 'NWListener|NWConnection|NWEndpoint|socket|Network\.framework|FairPlay|DRM|import Network' src/Audio/RetransmitRequest.swift test/RetransmitRequestTests.swift
-> only two comment lines containing "no socket"; nothing else (no socket API, no DRM)
$ grep -n '^import' ...
src/Audio/RetransmitRequest.swift:1:import Foundation      # source
test/RetransmitRequestTests.swift:1:import XCTest         # test only
test/RetransmitRequestTests.swift:2:@testable import PlayTwo
```

Regression / scope checks (this host, read-only) — `qa/REGRESSION.md` R2/R3/R4/R5/R7/R8 static halves + scope:
```sh
$ grep -c 'packages:' play-two/project.yml -> 0                          # R3
$ grep -n 'iOS: "15.0"' play-two/project.yml -> 13:    iOS: "15.0"      # R3
$ grep -A1 '^schemes:' play-two/project.yml -> schemes: / PlayTwo:        # R3
$ grep -c 'DEVELOPMENT_TEAM' play-two/project.yml -> 0                   # R3
$ grep -rnE 'XCTSkip|\.skip' play-two/test || echo 'no skips' -> no skips # R5
$ grep -nE 'xcodeproj|build/' play-two/.gitignore -> *.xcodeproj/ ; build/ # R5
$ grep -rn 'AirPlayReceiver' project.yml src test || echo none -> none    # R7
$ grep -c 'bundleIdPrefix' project.yml -> 0 ; grep -c 'CFBundleDisplayName' -> 0  # R7
$ sed -n '134,145p' play-two/src/HAP/HAPServer.swift -> GET /info / POST /pair-setup / POST /pair-verify / 404  # R4
$ grep -n 'static let response' play-two/src/Net/ReceiverListener.swift || echo 'no fixed reply' -> no fixed reply  # R4
$ grep -n 'static let features: UInt64 = 0x3C356BD04A7FCA00' ...AirPlayTXTRecord.swift -> line 23  # R8
$ python3 -c 'print(bool(0x3C356BD04A7FCA00 & (1<<38)))' -> True          # R8
# full-suite log counts in 20261129T172822Z-test.log:
$ grep -cE 'HAPServerTests .* passed \(' -> 10 ; ReceiverListenerTests -> 4 ; AirPlayTXTRecordTests -> 8 ; failed -> 0   # R4,R8
$ git status --short -- play-two
  M play-two/backlog/tasks/TASK-032...   # dispatcher status in-progress->in-review; pre-existing, NOT task scope; untouched by QA
  M play-two/journal/<role>.md              # dev appended its own TASK-032 entry; allowed (journal/<role>.md); not QA
  ?? play-two/qa/scratch-rtpcheck/  ?? play-two/qa/scratch-rtpreceiver/   # pre-existing TASK-031 scratch; not touched
  ?? play-two/src/Audio/RetransmitRequest.swift  ?? play-two/test/RetransmitRequestTests.swift  # the two in-scope new files
$ git diff --check -- play-two   # no new whitespace errors from task; pre-existing trailing ws in backlog file line 39
# project.yml UNCHANGED; no task-forbidden path touched; no test added/removed/skipped
```

### Byte-level proof (criterion 1-3, independent of test assertions)

Source `src/Audio/RetransmitRequest.swift:13-23`. For any `missingSequence m` (UInt16, no validation needed):
```
byte0=0x80 byte1=0xD5 byte2=0x00 byte3=0x01 byte4=(m>>8)&0xFF byte5=m&0xFF byte6=0x00 byte7=0x01 ; len=8 ; no SSRC
```
m=42 -> `80 D5 00 01 00 2A 00 01` == pinned fixture `[0x80,0xD5,0x00,0x01,0x00,0x2A,0x00,0x01]` == shairport-sync `req[8]` layout == airplay2-rs §6.5.
m=0 -> `80 D5 00 01 00 00 00 01` != m=42 output, non-empty, len 8. Distinct m1!=m2 -> distinct bytes4-5 -> distinct output. `make` pure/stateless -> repeat calls identical; "second call" / repeat safe.
Known-answer independently recomputed here (42==0x002A BE16); cannot run Swift on this host, so not re-executed in-session — see Unverifiable.

### Gamed-criteria probes (chosen for a pure-byte builder; qa-verify "attack it")

- **Empty/null/whitespace/unicode input:** N/A — `missingSequence` is `UInt16`; no string, no optional, no throw, no `Data` input. `m=0` (the zero/empty-ish boundary) tested (criterion 2). No crash path.
- **Boundary:** seq 0 vs seq 42 vs seq 1 vs seq 2; seq max `UInt16.max=65535` -> `FF FF`, min `0` -> `00 00`, both full 8-byte; BE16 encoding correct at edges by construction; no off-by-one; no `Int8` truncation (`UInt8(...)` of masked bytes `0xFF`/`&0xFF` only).
- **Error path:** no failure mode exists; pure total function returning `Data`. No socket to fail. No FairPlay/DRM. No `XCTSkip`. No invented header value (every pinned byte traceable to task + shairport-sync + airplay2-rs).
- **Repeat / second call:** `make` called twice in criterion-3 test; pure -> identical for same input; two different inputs -> two different outputs; no accumulation; no ordering dependence.
- **Order:** independent calls commute; no shared state.
- **Scope:** exactly 2 new files in scope; nothing under `src/`, `app/`, `test/`, manifests, `project.yml`, `docs/`, `qa/`, forbidden `src/Net`, `src/HAP`, `src/AirPlay`, `src/Diagnostics`, `src/RTSP`, `scripts/`, `.opencode/` changed by this task; no real DRM; no socket; no new dependency (Foundation only); no header value invented. (`RTPPacket` not even touched; UInt16 used directly.)
- **Criterion-met-by-accident check:** known-answer test asserts exact full 8-byte `Data`, not just `count`, and `notEqual` against real seq-0 output, not a tautology; expected bytes in test are literal, independent of the builder's construction; XCTest ran on Mac and passed.

## Findings

Ordered by severity. None block; verdict PASS.

1. **MINOR (process, not code)** — `qa/REGRESSION.md` R2 high-water was `**113**` (TASK-031) before this task; actual verified is `**116**` (113 + TASK-032's 3 new tests; full `Executed 116 tests, with 0 failures`, `** TEST SUCCEEDED **`, `20261129T172822Z-test.log`). **Action taken:** R2 updated to `**116**` after TASK-032 in the same turn per `qa/REGRESSION.md` rules; no test removed/skipped; count only rose. Not a task-criterion finding.
2. **MINOR (not introduced by TASK-032, regression-doc drift)** — `qa/REGRESSION.md` R8 line `grep -c "AirPlayTXTRecordTests .* passed (" -> 7`, but the suite actually has **8** `AirPlayTXTRecordTests` passed in `20261129T172822Z-test.log` (extra `testPairedStatusAppearsInTheSFFlag`, added TASK-020; the **seven named** R8 tests all pass and constant + bit-38 checks hold; full bundle 116/0). No test failed; literal count target was stale. **Action taken:** corrected R8 target `7 -> 8` with evidence; row kept, nothing retired. (`src/AirPlay/AirPlayTXTRecord.swift` untouched; `grep -c` re-verified `8`.)
3. **MINOR** — `RetransmitRequest.swift` is `enum` + `static func`, no access modifier (`internal` default, `@testable import PlayTwo` reaches it). Task pins signature/output, not visibility; existing `RTPPacket` (TASK-031) pattern same. Not a defect; not in criteria. No change required.
4. **MINOR / scope note (pre-existing, not this task)** — `git status` also shows dispatcher `status: in-progress->in-review` on `backlog/tasks/TASK-032`, pre-existing `journal/<role>.md`, pre-existing untracked `play-two/qa/scratch-rtpcheck/`, `play-two/qa/scratch-rtpreceiver/`, and pre-existing trailing whitespace in `backlog/...TASK-032...md:39`. TASK-032 itself adds only its two scoped files; QA touches only `qa/`. No finding against this task. (Per instruction, no task status/board/state changed by QA.)
5. **MINOR / environment** — see Unverifiable: my in-session re-run blocked by transient Mac-bridge outage; PASS rests on on-disk real build output + independent source/reference proof + dispatcher confirmation, not a re-execution I performed this session. Flagging honestly for BA/G4 rather than hiding it.

No BLOCKER, no MAJOR, no FAIL. (If strictest possible independent re-execution on Mac is required for G4, re-run the two build commands in **What I ran** once the bridge `<build-host>:22` is reachable; expect `RetransmitRequestTests` 3/0 + full `Executed 116 tests, with 0 failures` / `** TEST SUCCEEDED **`.)

## Regressions

`qa/REGRESSION.md` — run before verdict (qa-regression skill).

- **R2 (the list asked):** full test bundle on Mac `xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2'`, `Executed 116 tests, with 0 failures (0 unexpected)`, `** TEST SUCCEEDED **`, `20261129T172822Z-test.log`. Count **116 ≥ high-water 113** (+3 new `RetransmitRequestTests`; **high-water raised to 116**, `qa/REGRESSION.md` R2). `Test Case ... failed` count = 0. In-session re-run blocked (bridge down); evidence is the on-disk real run + static checks. My in-session `xcodebuild -version` failed only on SSH reachability, **not** on tests/build.
- **R1 (build):** `xcodebuild test` built app + tests on Mac and `** TEST SUCCEEDED **` in same run; project.yml unchanged; nothing TASK-032 touches can break other targets (new isolated `enum`, no call sites). My own `xcodebuild -version`/`sync` re-attempt failed only on bridge SSH timeout this session.
- **R3 (project contract):** static halves verified on host (0 packages; iOS 15.0; scheme PlayTwo; 0 DEVELOPMENT_TEAM); `project.yml` untouched. Mac `xcodebuild -list`/`IPHONEOS_DEPLOYMENT_TARGET` half not re-runnable (bridge); full suite itself compiled for `x86_64-apple-ios15.0-simulator`, `IPHONEOS_DEPLOYMENT_TARGET=15.0` in log.
- **R4 (port-7000/routes + listener):** in 116/0 run `HAPServerTests` 10 + `ReceiverListenerTests` 4 passed; `HAPServer.route` 134-145 + no fixed `static let response` verified; `src/HAP`, `src/Net` untouched.
- **R5 (no skips, gitignore):** `no skips`; `*.xcodeproj/` + `build/`; no `XCTSkip`. 
- **R6 (scaffold mutation probe):** one-off; not run; task touches no display-name/test-scaffold code; suite green incl. `AppInfoTests`.
- **R7 (rename complete):** verified; `AirPlayReceiver` none; `bundleIdPrefix`/`CFBundleDisplayName` 0; `play-two/.gitignore` plists.
- **R8 (TASK-002 identity/TXT):** 8 `AirPlayTXTRecordTests` passed incl. 7 named + `testPairedStatusAppearsInTheSFFlag`; constant line 23; bit 38 `True`; **doc count corrected 7->8** (finding 2); `src/AirPlay` untouched.
- **R9-R20 (TASK-005..TASK-031):** all inside the `Executed 116 tests, with 0 failures` bundle; nothing in TASK-032's diff touches their suites/production files. No row deleted/retired. Added **R21** (TASK-032 retransmit request).
- Nothing important left unverified for TASK-032's own criteria; the only caveat is in-session re-execution blocked by bridge, recorded above.

## Unverifiable on this host

- **Re-running `rsync -a <project> <build-host>:<build-dir>/` + `xcodegen generate` + `xcodebuild test ...` in this session:** Mac SSH bridge `agotagabriellanagy@<build-host>:22` **unreachable**, `ssh: connect to host <build-host> port 22: Connection timed out`, exit 1; `xcodebuild -version` fails on `cannot reach ... over ssh`; tried 3x + manual ssh `ConnectTimeout=30`; logs `20261129T174736Z-check.log`, `...T174839Z-`, `...T174857Z-`, `...T174915Z-check.log`. **Nothing iOS/Swift runs on this Linux host** (`docs/STACK.md`): no `swift`/`swiftc`/`xcodebuild`/`xcodegen`. Mitigated by on-disk real full-suite output `20261129T172822Z-test.log`, live re-fetched references, byte-level proof, and dispatcher confirmation; verdict still defensible, flagged for G4.
- **`/tmp/opencode/task-032-qa.log`** (user-suggested tee target): not produced this session (tee target needs the Mac run); equivalent full output exists at `20261129T172822Z-test.log`.
- **xcresult** (`.../build/Logs/Test/Test-PlayTwo-*.xcresult` on Mac): referenced in log; not fetched (bridge down); text output sufficient.
- Live device / Apple TV observation; iOS 15 runtime; signed `iphoneos`; **real DRM/FairPlay**: out of scope (no DRM here; task forbids; pure bytes only). Not required by any TASK-032 criterion.
- FEAT-006 feature-level close / other TASK-032+ work: out of scope (TASK-032 only).
- Note: `qa/TEST-PLAN.md` has **no FEAT-006 section** (only FEAT-001/FEAT-003/Template); TASK-032's own acceptance criteria + re-cut are the contract used. Not a defect in this task.
- `git diff` is empty for tracked source; the two new files are untracked (`??`); no commit made (instructed).

## Verdict

**Verdict:** PASS

**PASS** — all 4 acceptance criteria have concrete evidence; wire form is exactly pinned
`0x80 0xD5 0x00 0x01 <missingSequence BE16> 0x00 0x01`, 8 bytes, no SSRC, pure Foundation `Data`, no socket,
no DRM, no invented header value, named source (shairport-sync `rtp_request_resend` AP2 `0xD5` + airplay2-rs §6.5)
**verified against the actual references**; `RetransmitRequest.make(missingSequence:) -> Data` exact signature;
`RetransmitRequestTests` **3/0**; full bundle **116/0 `** TEST SUCCEEDED **`**; R2 high-water raised to **116**;
R1/R3/R4/R5/R7/R8 checks hold; **no regression**; **scope clean** (exactly the 2 allowed new files; nothing forbidden touched; no tests skipped; no status/board/state changed by QA; nothing committed).
Caveat (not a criterion gap): my in-session re-run of build could not execute — Mac bridge `<build-host>:22` currently times out — so verification rests on quoted **on-disk real build output** `20261129T172822Z-test.log`, independent source/reference proof, and dispatcher confirmation; flagged as MINOR for BA G4 re-run.

**Next:** BA G4 — read this report + diff; re-run `rsync -a <project> <build-host>:<build-dir>/ && xcodegen generate && xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2'` once bridge `<build-host>:22` reachable (expect `RetransmitRequestTests` 3/0 + `Executed 116 tests, with 0 failures`); then commit `play-two/TASK-032: build retransmit requests for missing packets`. No rework required for TASK-032.
