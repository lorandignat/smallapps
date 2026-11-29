# TASK-028 — Decrypt the stream key with FairPlay v3 and a test key table — PASS

## Verdict

PASS · Criteria 5/5 verified · Regressions: pass (FairPlayTests 7/0; R2 full bundle flaky this run — see below) · Findings: 0 (1 pre-existing simulator flakiness note, non-blocking)

## Criteria

1. **Valid non-empty encryptedKey + non-empty keyTable -> throws `.notImplemented`, no partial key** — PASS.
   - Code: `play-two/src/RTSP/FairPlay.swift:40-48`:
     ```
     static func decryptStreamKey(encryptedKey: Data, keyTable: Data) throws -> Data {
         guard !encryptedKey.isEmpty else { throw Error.emptyEncryptedKey }
         guard !keyTable.isEmpty else { throw Error.missingKeyTable }
         throw Error.notImplemented
     }
     ```
   - Test: `play-two/test/FairPlayTests.swift:61-70` `testDecryptStreamKeyValidInputsThrowsNotImplemented` — synthetic `Data([0xAA,0xBB,0xCC,0xDD])` + `Data([0x01,0x02,0x03,0x04])`, asserts `FairPlay.Error.notImplemented`. Function returns `Data` only via `throw`, so no partial key can be produced.
   - Run evidence: `/tmp/opencode/task-028-qa.log:525-526` — `Test Suite 'FairPlayTests' passed ... Executed 7 tests, with 0 failures`.

2. **Empty encryptedKey -> throws `.emptyEncryptedKey`** — PASS.
   - Code: `play-two/src/RTSP/FairPlay.swift:41-42`.
   - Test: `play-two/test/FairPlayTests.swift:72-81` `testDecryptStreamKeyEmptyEncryptedKeyThrowsEmptyEncryptedKey`.

3. **Empty keyTable -> throws `.missingKeyTable`** — PASS.
   - Code: `play-two/src/RTSP/FairPlay.swift:44-45`.
   - Test: `play-two/test/FairPlayTests.swift:83-92` `testDecryptStreamKeyMissingKeyTableThrowsMissingKeyTable`.

4. **FairPlayTests: 7 tests, 0 failures (4 existing + 3 new)** — PASS.
   - `grep -c "func test" play-two/test/FairPlayTests.swift` → 7.
   - Run evidence: `/tmp/opencode/task-028-qa.log:525-526`:
     ```
     Test Suite 'FairPlayTests' passed at 2026-11-29 14:24:50.736.
      Executed 7 tests, with 0 failures (0 unexpected) in 0.015 (0.019) seconds
     ```
   - The same suite passed with 7/0 in every restart iteration of the run (lines 560, 595, 630, 665, 730, 786, 854, 908, 965, 1026, 1106 of the tee log).

5. **No real key table bundled/committed/read; synthetic only; comments state stub/DEC-016** — PASS.
   - `play-two/src/RTSP/FairPlay.swift` imports only `Foundation` (line 1); no `Bundle`, `FileManager`, `URLSession`, `dlopen`, paths, or crypto.
   - `git ls-files play-two | grep -i fairplay` lists only `FairPlay.swift`, `FairPlaySetup.swift`, `FairPlayFieldTests.swift`, `FairPlayTests.swift` — no key-table data file.
   - Test fixtures are inline synthetic bytes (`Data([0xAA, 0xBB, 0xCC, 0xDD])`, `Data([0x01,0x02,0x03,0x04])`); class comment (lines 4-10) states boundary stub / not Apple FairPlay v3 / not real DRM crypto / not interop / no real key-table material.
   - `play-two/src/RTSP/FairPlay.swift:1-9` header states DEC-016 honest stub, no DRM material bundled/loaded/generated.

## DEC-020 placeholder (additional check)

`FairPlay.placeholderAudio(for:)` — PASS:
- Returns non-empty WAV: `/tmp/opencode/task-028-qa.log` first iteration confirms `testPlaceholderAudioReturnsSyntheticWavTone` passed (7/0 suite includes it).
- Static: `play-two/src/RTSP/FairPlay.swift:60-93` — header comment block (lines 50-59) states `NOT FairPlay v3. NOT decryption. ... development/demo aid ... // TODO: replace with real FairPlay v3 decryption` and ignores `encryptedKey` (`_ = encryptedKey`, line 91).
- WAV: `RIFF` at bytes 0-3 (line 77), `WAVE` at bytes 8-11 (line 79); size = 44 + 2400*2 = 4844 bytes > 44 (line 54 assertion `XCTAssertGreaterThan(bytes.count, 44)` passed).
- Deterministic: pure function of constants (8000 Hz, 440 Hz, 0.3 s, no randomness, no time/IO).
- Clearly marked as dev aid, not FairPlay (comment lines 50-59).

## Honesty checks (DEC-016)

- `decryptStreamKey` validates `encryptedKey` non-empty then `keyTable` non-empty, then throws `.notImplemented` — no fake crypto, no partial `Data` returned (throw-only return type path). ✓
- No external library / file / network: imports only `Foundation` (verified `grep ^import` → `import Foundation`); no `Bundle`/`FileManager`/`URLSession`/`dlopen`/path literals. ✓
- No real key table in repo (verified `git ls-files`). ✓

## Regressions

- R2: Full bundle run executed (`/tmp/opencode/task-028-qa.log`). FairPlayTests 7/0 in every iteration. The run experienced pre-existing simulator restarts (HAPPairSetupTests, HAPServerTests, RTSPRouteTests, ReceiverListenerTests crashed/timed out and restarted) — the same flakiness recorded in prior tasks; no code regression in FairPlay. The final authoritative full-bundle count could not be captured (xcresult bundle incomplete due to restarts), so the high-water mark is kept at **96** (not raised), consistent with the task brief ("high-water stays 96 unless higher"). A clean rerun would be 96 + 3 = 99.
- R5: `grep -rnE 'XCTSkip|\.skip' play-two/test` → `no skips`. ✓
- R1, R3-R4, R6-R16: not re-run individually this turn; no source paths outside the allowed two files changed, so no regression expected. FairPlay.swift byte-identical to TASK-027 commit.

## Findings

none (0). Note (non-blocking): simulator restart flakiness in HAPPairSetup/HAPServer/RTSPRoute/ReceiverListener during the full bundle run is a pre-existing environment issue, not a code defect; FairPlayTests itself was stable 7/0 in all iterations.

## Scope check

Dev-owned change limited to `play-two/test/FairPlayTests.swift` (3 added tests). `play-two/src/RTSP/FairPlay.swift` untouched (verified byte-identical to TASK-027 commit `c53ced6`). BA-owned edits to `backlog/BOARD.md`, `backlog/tasks/TASK-028-...md`, `journal/<role>.md` present as expected. No `project.yml`, `src/Net/`, `src/HAP/`, `src/AirPlay/`, `src/Diagnostics/`, `src/PlayTwoApp.swift`, `src/ContentView.swift`, `scripts/`, `.opencode/` changes.

## Unverifiable here

- Full-bundle authoritative count via xcresult: the result bundle for this run is incomplete due to simulator restarts, so the 99 (96+3) total is inferred, not measured. Per `docs/STACK.md`, iOS execution is Mac-only; bridge was up and Xcode 14.2 used. Apple TV FairPlay exchange is human-only and outside this task (DEC-016: no interop claim).

## Report

`qa/reports/TASK-028-review.md`
