---
id: TASK-046-review
task: TASK-046
feature: FEAT-012
verdict: PASS
date: 2026-12-07
attempt: 1
---

# Review — TASK-046 Maintain the HAP secure channel counters and buffering

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given two sealed frames concatenated and fed one byte at a time, `openFrames` returns exactly two plaintexts and retains no bytes. | PASS | **Implementation:** `play-two/src/HAP/HAPSecureChannel.swift:128-152`. `receiveBuffer` accumulates bytes; complete frames are removed in order; incomplete suffixes remain; `openFrames` returns `[Data]`. **Checked-in test:** `play-two/test/HAPSecureChannelTests.swift:122-141`, `testOpenFramesReturnsConcatenatedFramesFedOneByteAtATimeAndDrainsBuffer`. Two synthetic sealed frames are concatenated, one byte per call; returned plaintexts equal the two originals in order; `receiveBuffer` count is zero. The test's plaintext values are not reproduced here. **Independent scratch:** `qa/scratch-task-046-verify.swift`; `/tmp/opencode/task-046-qa-scratch.log:2-4`, `criterion1_returnsExactlyTwo=true`, `criterion1_bothPlaintextsInOrder=true`, `criterion1_receiveBufferEmptyAtEnd=true`. **Full log:** `/tmp/opencode/task-046-qa-clean-test.log:1061`, test passed; `/tmp/opencode/task-046-qa-flake-retry.log:281`, test passed. |
| 2 | Given `validateDeclaredBodyLength` receives a declared body length whose total frame would exceed `maxFrameLength` (1 MiB), it throws `HAPSecureChannelError.invalidFrameLength` before any frame is allocated; the largest permitted declaration passes. Boundary `maximumFrameLength - lengthByteCount` accepted and `+1` rejected. Checked-in test `testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating`. | PASS | **Re-cut verification:** acceptance criterion 2 in `play-two/backlog/tasks/TASK-046-buffer-hap-secure-frames.md:33-41`. **Checked-in test:** `play-two/test/HAPSecureChannelTests.swift:143-154`. `maximumFrameLength == 1 << 20`; `lengthByteCount == 2`. `XCTAssertNoThrow(try HAPSecureChannel.validateDeclaredBodyLength(maximumFrameLength - lengthByteCount))` accepts `declaredBodyLength + lengthByteCount == maximumFrameLength`. `XCTAssertThrowsError(try HAPSecureChannel.validateDeclaredBodyLength(maximumFrameLength - lengthByteCount + 1))` rejects `declaredBodyLength + lengthByteCount == maximumFrameLength + 1`. The rejected case checks `XCTAssertEqual(error as? HAPSecureChannelError, .invalidFrameLength)`. **Implementation:** `play-two/src/HAP/HAPSecureChannel.swift:47`, `maxFrameLength == 1 << 20`; `:133-145`, `openFrames` reads `declaredBodyLength`, calls `try Self.validateDeclaredBodyLength(declaredBodyLength)` at `:139`, and constructs `let frame = Data(receiveBuffer[startIndex..<endIndex])` only at `:145`; `:156-159`, condition `declaredBodyLength + Self.lengthByteCount > Self.maxFrameLength`, throws `HAPSecureChannelError.invalidFrameLength`. Source-order check confirms validation precedes frame construction. No frame slice/copy is allocated on rejection. **Matching test output:** `/tmp/opencode/task-046-qa-clean-test.log:1049`, `testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating` passed; `/tmp/opencode/task-046-qa-flake-retry.log:281`, passed. **Independent scratch:** `/tmp/opencode/task-046-qa-scratch.log:5-6`, `criterion2_helperAtMaximumDoesNotThrow=true`, `criterion2_helperAboveMaximumThrowsInvalidFrameLength=true`. |
| 3 | Given a tampered frame, `openFrames` throws, the read counter does not advance, and the next valid frame opens successfully. | PASS | **Implementation:** `play-two/src/HAP/HAPSecureChannel.swift:96-121`. `open` increments `readCounter` only after `ChaChaPoly.open` returns successfully. `openFrames` reaches `open` at `:148`, so authentication/validation failure leaves `readCounter` unchanged. `play-two/src/HAP/HAPSecureChannel.swift:124-150` documents complete rejected frames removed and no counter advance on authentication failure. **Checked-in test:** `play-two/test/HAPSecureChannelTests.swift:156-174`, `testOpenFramesTamperedFrameThrowsWithoutAdvancingReadCounterAndNextValidFrameOpens`. One tag byte is flipped in a complete valid frame; `openFrames` throws; read counter remains at its prior value; receive buffer has no complete rejected frame; the original valid frame then opens. **Independent scratch:** `/tmp/opencode/task-046-qa-scratch.log:10-14`, `criterion3_tamperedFrameThrows=true`, `criterion3_readCounterSnapshotNonEmpty=true`, `criterion3_readCounterUnchanged=true`, `criterion3_nextValidFrameOpens=true`, `criterion3_readCounterAdvancesOnlyAfterValidFrame=true`. **Full logs:** `/tmp/opencode/task-046-qa-clean-test.log:1063`, test passed; `/tmp/opencode/task-046-qa-flake-retry.log:295`, test passed. |
| 4 | `HAPSecureChannelTests` passes inside the full bundle. | PASS | **Clean Mac cycle:** `xcodebuild -version`, `sync play-two`, `xcodegen generate`, generated `xcodebuild clean`; all exit 0. **Attempt 1:** full `PlayTwoTests`, `HAPSecureChannelTests` 10/0; full bundle 143/0; `** TEST SUCCEEDED **`; `ATTEMPT1_TEST_EXIT=0`. **Attempt 2:** iPhone 14 shutdown/boot/bootstatus reset + one retry; `HAPSecureChannelTests` 10/0; full bundle 143/0; `** TEST SUCCEEDED **`; `ATTEMPT2_TEST_EXIT=0`. Baseline 139 + four TASK-046 tests = 143. No existing test removed or skipped. No test re-run was performed for this QA-only re-cut; `grep`, source-order, no-logging, no-skipped-test, `git diff HEAD --check`, R2/R31 checks were run on the already tested production/test code. **Criterion test also inside full bundle:** `testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating`. |

### Criterion-2 original wording and PM re-cut

- The original wording found during attempt 1 required an invalid length through a `[2-byte LE length]` `openFrames` frame. That conflicts with `play-two/src/HAP/HAPSecureChannel.swift:41`, `lengthByteCount = 2`, and `:133-145`, which reads only two little-endian bytes. Two bytes cannot encode a declared value above 1 MiB; no honest test can construct the original premise. The original contradiction is not hidden or worked around.
- PM re-cut **criterion 2 only**. The current contract targets `HAPSecureChannel.validateDeclaredBodyLength`, explicitly says such a length cannot occur from a `[2-byte LE length]` frame in `openFrames`, and pins the checked-in test name, accepted `maximumFrameLength - lengthByteCount`, rejected `+1`, `.invalidFrameLength`, rejection before allocation, and accepted largest permitted declaration. Verification above is against that re-cut wording.
- No invented wire value, wire-format change, production change, test weakening, or synthetic claim is made. No key or plaintext byte values are reproduced. The actual format remains `[2-byte little-endian body length][ciphertext][16-byte tag]`; `maxFrameLength` is a checked bound on the complete frame, `validateDeclaredBodyLength` receives body length and adds `lengthByteCount`, and source inspection checks ordering.

## What I ran

### Full verification cycle and full bundle

```sh
cd /homedir/agent/opencode/apps

xcodebuild -version
# exit 0; Mac reachable; Xcode 14.2 (14C18); iPhone 14 / iOS 16.2 available
# known check diagnostic: `xcrun devicectl` unavailable on Xcode 14.2; `check` exits 0
# log: 20261207T212250Z-check.log

rsync -a <project> <build-host>:<build-dir>/
# exit 0; log: 20261207T212257Z-sync.log

xcodegen generate
# exit 0; log: 20261207T212303Z-run.log

xcodebuild clean -project PlayTwo.xcodeproj -scheme PlayTwo -derivedDataPath "play-two/build"
# exit 0; `** CLEAN SUCCEEDED **`; log: 20261207T212308Z-run.log
```

**Attempt 1 — clean full bundle**

```sh
LOG=/tmp/opencode/task-046-qa-clean-test.log
set -o pipefail
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' 2>&1 | tee "$LOG"
test_exit=${PIPESTATUS[0]}
echo "ATTEMPT1_TEST_EXIT=$test_exit"   # printed ATTEMPT1_TEST_EXIT=0
```

Matching output lines, verbatim; no whole log reproduced:

```text
Test Suite 'HAPSecureChannelTests' passed at 2026-12-07 23:28:29.868.
	 Executed 10 tests, with 0 failures (0 unexpected) in 0.015 (0.019) seconds
```
Source `/tmp/opencode/task-046-qa-clean-test.log:1066-1067`.

```text
Test Case '-[PlayTwoTests.HAPSecureChannelTests testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating]' passed (0.002 seconds).
```
Source `/tmp/opencode/task-046-qa-clean-test.log:1049`.

```text
Test Suite 'All tests' passed at 2026-12-07 23:36:26.442.
	 Executed 143 tests, with 0 failures (0 unexpected) in 778.120 (778.205) seconds
```
Source `/tmp/opencode/task-046-qa-clean-test.log:1282-1283`.

```text
** TEST SUCCEEDED **
```
Source `/tmp/opencode/task-046-qa-clean-test.log:1291`. Archive `20261207T212317Z-test.log`. `ATTEMPT1_TEST_EXIT=0`. No `Test Case '.*' failed` lines.

**Attempt 2 — flake reset + one retry** (requested; attempt 1 had no flake; recorded separately, not used to conceal anything)

```sh
xcrun simctl shutdown "iPhone 14" 2>/dev/null || true; xcrun simctl boot "iPhone 14" 2>/dev/null || true; xcrun simctl bootstatus "iPhone 14" -b
# exit 0; log: 20261207T213824Z-run.log

LOG=/tmp/opencode/task-046-qa-flake-retry.log
set -o pipefail
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' 2>&1 | tee "$LOG"
test_exit=${PIPESTATUS[0]}
echo "ATTEMPT2_TEST_EXIT=$test_exit"   # printed ATTEMPT2_TEST_EXIT=0
```

```text
Test Suite 'HAPSecureChannelTests' passed at 2026-12-07 23:44:00.608.
	 Executed 10 tests, with 0 failures (0 unexpected) in 0.015 (0.019) seconds
```
Source `/tmp/opencode/task-046-qa-flake-retry.log:298-299`.

```text
Test Case '-[PlayTwoTests.HAPSecureChannelTests testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating]' passed (0.002 seconds).
```
Source `/tmp/opencode/task-046-qa-flake-retry.log:281`.

```text
Test Suite 'All tests' passed at 2026-12-07 23:51:58.360.
	 Executed 143 tests, with 0 failures (0 unexpected) in 782.702 (782.790) seconds
```
Source `/tmp/opencode/task-046-qa-flake-retry.log:514-515`.

```text
** TEST SUCCEEDED **
```
Source `/tmp/opencode/task-046-qa-flake-retry.log:523`. Archive `20261207T213841Z-test.log`. `ATTEMPT2_TEST_EXIT=0`. No `Test Case '.*' failed` lines. Retry log line 17 contains `resultString = "Your session has expired. Please log in."` from `DVTPortal` during `-allowProvisioningUpdates`; it did not fail a test or block simulator testing, and `** TEST SUCCEEDED **` followed. No credentials or secrets are reproduced.

### Independent scratch verification (QA-only helper; no production/test edit)

Source `play-two/qa/scratch-task-046-verify.swift`. It compiles `play-two/src/HAP/HAPSecureChannel.swift` plus scratch `main.swift` on the disposable Mac. It prints check names + booleans only; no key, plaintext, ciphertext, frame, counter, or error payload bytes are printed. Synthetic in-memory test data is used. It was already run; not re-run for PM re-cut.

```sh
# Mac scratch outside repo source/test; scratch top-level renamed main.swift
swiftc -framework CryptoKit \
  "play-two/src/HAP/HAPSecureChannel.swift" \
  "<build-dir>/.tooling/task-046-qa-scratch-main/main.swift" \
  -o "<build-dir>/.tooling/task-046-qa-scratch"
"<build-dir>/.tooling/task-046-qa-scratch"
```

Matching output lines, verbatim, from `/tmp/opencode/task-046-qa-scratch.log`; use `grep -nE '^check |^FAILED_CHECK_COUNT=|^ALL_CHECKS_PASSED'` to extract only these lines and omit shell command echo:

```text
check criterion1_returnsExactlyTwo=true
check criterion1_bothPlaintextsInOrder=true
check criterion1_receiveBufferEmptyAtEnd=true
check criterion2_helperAtMaximumDoesNotThrow=true
check criterion2_helperAboveMaximumThrowsInvalidFrameLength=true
check criterion2_wireMaximumBelowOneMiB=true
check criterion2_largestRealWireFrameDoesNotThrowInvalidFrameLength=true
check criterion2_externalFrameAboveMaximumCannotBeConstructed=true
check criterion3_tamperedFrameThrows=true
check criterion3_readCounterSnapshotNonEmpty=true
check criterion3_readCounterUnchanged=true
check criterion3_nextValidFrameOpens=true
check criterion3_readCounterAdvancesOnlyAfterValidFrame=true
FAILED_CHECK_COUNT=0
ALL_CHECKS_PASSED
```
Source `/tmp/opencode/task-046-qa-scratch.log:2-16`. The additional checks about actual two-byte wire representability are honest observations; criterion-2 verdict rests on the PM re-cut test + production source order, not on inventing an unrepresentable frame. build may echo scratch *source* in shell command output; no key or plaintext byte values are emitted.

### Checks run after PM re-cut (no test re-run)

```sh
# Each command exited 0.
grep -nF 'func testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating()' play-two/test/HAPSecureChannelTests.swift
grep -nF 'XCTAssertNoThrow(try HAPSecureChannel.validateDeclaredBodyLength(maximumFrameLength - lengthByteCount))' play-two/test/HAPSecureChannelTests.swift
grep -nF 'try HAPSecureChannel.validateDeclaredBodyLength(maximumFrameLength - lengthByteCount + 1)' play-two/test/HAPSecureChannelTests.swift
grep -nF 'XCTAssertEqual(error as? HAPSecureChannelError, .invalidFrameLength)' play-two/test/HAPSecureChannelTests.swift
grep -nF 'try Self.validateDeclaredBodyLength(declaredBodyLength)' play-two/src/HAP/HAPSecureChannel.swift
grep -nF 'let frame = Data(receiveBuffer[startIndex..<endIndex])' play-two/src/HAP/HAPSecureChannel.swift
grep -nF 'if declaredBodyLength + Self.lengthByteCount > Self.maxFrameLength' play-two/src/HAP/HAPSecureChannel.swift
grep -nF 'throw HAPSecureChannelError.invalidFrameLength' play-two/src/HAP/HAPSecureChannel.swift
grep -nF 'private static let maxFrameLength = 1 << 20' play-two/src/HAP/HAPSecureChannel.swift
grep -nE 'testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating.*passed' /tmp/opencode/task-046-qa-clean-test.log
grep -nE 'testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating.*passed' /tmp/opencode/task-046-qa-flake-retry.log
# Python source-order check: validateDeclaredBodyLength index < frame construction index inside openFrames; OK
# ! grep -nE 'print\(|NSLog|os_log|Logger|debugPrint|dump\(|EventLog' <changed source/test>; no match
# ! grep -rnE 'XCTSkip|\.skip' play-two/test; no skips
git diff HEAD --check   # clean
# Checked-in test inventory: no test removed; exactly four tests added by TASK-046; none skipped.
# R2 high-water check + R31 presence + stale FAIL wording checks; clean.
```

Matching checked-in test lines, verbatim:

```text
143:    func testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating() throws {
147:        XCTAssertNoThrow(try HAPSecureChannel.validateDeclaredBodyLength(maximumFrameLength - lengthByteCount))
150:            try HAPSecureChannel.validateDeclaredBodyLength(maximumFrameLength - lengthByteCount + 1)
152:            XCTAssertEqual(error as? HAPSecureChannelError, .invalidFrameLength)
```
Source `play-two/test/HAPSecureChannelTests.swift:143-154`. Boundary `maximumFrameLength` is `1 << 20`; `lengthByteCount` is `2`. `maximumFrameLength - lengthByteCount + 1` means one byte over the permitted total once `lengthByteCount` is added back.

Matching production lines, verbatim:

```text
47:    private static let maxFrameLength = 1 << 20
139:            try Self.validateDeclaredBodyLength(declaredBodyLength)
145:            let frame = Data(receiveBuffer[startIndex..<endIndex])
157:        if declaredBodyLength + Self.lengthByteCount > Self.maxFrameLength {
158:            throw HAPSecureChannelError.invalidFrameLength
```
Source `play-two/src/HAP/HAPSecureChannel.swift:47,139,145,156-159`. Line 145 follows successful validation. No key or plaintext byte values are shown.

## Findings

Ordered by severity. No BLOCKER, no MAJOR, no current criterion finding. One MINOR contract-history finding; no rework remains.

1. **MINOR (original wording corrected by PM re-cut; verdict PASS applies to re-cut contract)** — `play-two/backlog/tasks/TASK-046-buffer-hap-secure-frames.md:33-41`, `play-two/src/HAP/HAPSecureChannel.swift:41`, `play-two/test/HAPSecureChannelTests.swift:143-154`. **What was wrong originally:** original criterion-2 wording required a `[2-byte LE length]` `openFrames` frame declaring a value above 1 MiB, but two bytes cannot encode that value; checked-in test construction called `HAPSecureChannel.validateDeclaredBodyLength`, not an invalid `openFrames` wire frame. **Reproduce:** inspect `lengthByteCount == 2`, read only two length bytes in `openFrames`, try to construct a two-byte declaration above 1 MiB; no valid construction exists. **Smallest acceptable fix:** PM re-cut criterion 2 to test `validateDeclaredBodyLength` at accepted boundary `maximumFrameLength - lengthByteCount`, rejected `+1`, `.invalidFrameLength`, before allocation, while explicitly recording that this case cannot arise from `openFrames`. No production change; no invented test; current PASS relies on that correction.

## Regressions

From `qa/REGRESSION.md`, full clean bundle **attempt 1 143 tests, 0 failures** + **reset retry 143 tests, 0 failures**; `** TEST SUCCEEDED **`; `HAPSecureChannelTests` **10/0** both; baseline **139** + four TASK-046 tests = **143**. No test removed or skipped; no existing regression broken; no key or plaintext bytes printed. Full suite itself passed on exact production/test code; QA edits in this turn are documentation + permitted QA scratch only and were checked with `git diff HEAD --check` + source/test scans, not re-tested. Harmless diagnostics in passing tests / run output (`nw_listener`, `SO_NECP_LISTENUUID`, scene configuration, listener `Address already in use`, `xcodebuild` destination list, `devicectl`, `DVTPortal` session-expired warning) are not test failures; no test case failed.

- **R2** high-water mark raised **139 → 143**; actual two full **143/0** runs + `HAPSecureChannelTests` 10/0; current verdict `PASS`; report `qa/reports/TASK-046-review.md`; evidence preserved; no existing row deleted/retired.
- **R31 added** for `openFrames` streaming frames + invalid-length policy + receive buffering + failure atomicity + counter preservation + no key/plaintext logging; checked-in `testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating`, `testOpenFramesReturnsConcatenatedFramesFedOneByteAtATimeAndDrainsBuffer`, `testOpenFramesTamperedFrameThrowsWithoutAdvancingReadCounterAndNextValidFrameOpens`, `testOpenFramesReadAndWriteCountersRemainIndependentPerDirection`; boundary `maximumFrameLength - lengthByteCount` accepted, `+1` rejected, `.invalidFrameLength`, before allocation; `maxFrameLength` 1 MiB; PM re-cut criterion-2 note recorded; no test weakened.
- **R1, R3, R4, R5, R6, R7, R8, R9-R30 retained**; R6 one-off not run (no display-name/scaffold change); full bundle evidence covers in-bundle regressions. No `XCTSkip`. No `print`, `NSLog`, `os_log`, `Logger`, `debugPrint`, `dump`, or `EventLog` in changed `HAPSecureChannel` / `HAPSecureChannelTests`. No key bytes, plaintext bytes, ciphertext, frames, secrets, or credentials reproduced.

## Scope

- **Production/test changes:** `play-two/src/HAP/HAPSecureChannel.swift`, `play-two/test/HAPSecureChannelTests.swift`, `play-two/journal/<role>.md`, and allowed TASK-046 lifecycle edits are present. No QA edit to `src/`, `app/`, `test/`, `lib/`, manifests, lockfiles, `project.yml`, `docs/`, `backlog/`, other journals, `src/RTSP/`, `src/FairPlayC/`, other projects, or shared process. No test deleted or weakened. No dependency added.
- **QA-owned edits by this verification:** `play-two/qa/reports/TASK-046-review.md`, `play-two/qa/REGRESSION.md`, `play-two/journal/<role>.md`, `play-two/qa/scratch-task-046-verify.swift`. Scratch prints check names + booleans only. No production/test source changed by QA. Nothing was deleted.
- **Pre-existing unrelated worktree changes:** `backlog/BOARD.md`, `backlog/tasks/TASK-045-frame-hap-secure-payloads.md`, `backlog/tasks/TASK-046-buffer-hap-secure-frames.md`, untracked `src/FairPlayC/v2-source-notice.md`, other `qa/scratch-*`, and other pre-existing content were not attributed to this QA verification and were not touched. Currently `git diff HEAD` inspection finds no tracked prohibited-path edit; because changes are uncommitted, per-actor attribution cannot be proven by `git diff` alone.
- **Scope check against PM re-cut:** only acceptance criterion 2 changed in contract; production/test implementation needed no change; QA did not alter `maxFrameLength`, `lengthByteCount`, `seal`, `open`, `openFrames`, `readCounter`, `writeCounter`, key direction, logging, `src/RTSP`, `src/FairPlayC`, `project.yml`, or docs.

## Unverifiable on this host

- This Linux host cannot run Swift / XCTest / Xcode / iOS Simulator; verification ran through the build bridge on the approved Mac bridge, disposable Mac copy, macOS 12.7.6, Xcode 14.2 (14C18), `PlayTwo` scheme, generated `PlayTwo.xcodeproj`, destination `platform=iOS Simulator,name=iPhone 14,OS=16.2`, iOS Simulator iPhone 14 / OS 16.2, iOS 15.0 deployment target. Nothing criterion-relevant was left unrun.
- No physical iPhone 6s, Apple TV, Home app, real sender, human observation, Apple account login, FairPlay material, `_hap._tcp`, RTSP secure transport, or external HAP known-answer session is required. Real RTSP / HAP transport integration is outside TASK-046.
- No physical-device test claimed. No human observation claimed. No test skipped. No test re-run in this QA-only re-cut; prior two full **143/0** runs on identical production/test code are the test evidence, supplemented here by `grep` / source-order / regression checks per PM instruction.
- `xcodebuild -version` `devicectl` diagnostic on Xcode 14.2 is non-blocking; simulator verification did not use `devicectl`. `DVTPortal` session-expired warnings in retry did not prevent `** TEST SUCCEEDED **`; no login or credential handling was attempted. Mac disk ~99% full with ~7 GiB free; no disk-space blocker occurred. No secrets were read or printed.
- The original contradiction is not a verification environment failure; it is a superseded acceptance-wording issue corrected by PM re-cut. Criterion 2 verification follows current checked-in test `testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating`, and no unrepresentable `[2-byte LE length]` value was invented.

## Verdict

**Verdict:** PASS

**Reasoning:** All 4 acceptance criteria have evidence; PM re-cut criterion 2 is verified against `testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating` and production source order: accepted `maximumFrameLength - lengthByteCount`, rejected `+1`, `.invalidFrameLength`, checked before frame allocation; original `[2-byte LE length]` contradiction is recorded; `openFrames` ordered streaming, buffering, invalid-length policy, read-counter preservation and tampered-frame recovery, per-direction counters, no key/plaintext logging, and `HAPSecureChannelTests` inside full bundle are verified; `HAPSecureChannelTests` **10/0**; full `PlayTwoTests` **143/0** on clean attempt + iPhone 14 reset + one retry; baseline 139 + 4 = 143; no tests removed/skipped; scope respected; **R2** high-water 139 → 143; **R31** added; original wording conflict corrected by re-cut; no key bytes. **Findings:** 1 MINOR contract-history finding, no current rework; no BLOCKER/MAJOR.

**Next:** BA G4 may read this report + diff; verify PM re-cut criterion 2 is recorded; commit only after BA confirms scope; suggested commit `play-two/TASK-046: buffer HAP-secure frames`. No developer rework instruction; no blocker.
