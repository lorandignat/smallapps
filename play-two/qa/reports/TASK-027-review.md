---
id: TASK-027-review
task: TASK-027
feature: FEAT-005
verdict: PASS
date: 2026-11-29
attempt: 1
---

# Review — TASK-027 Generate Apple-Response from a challenge and test key table

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Valid 16-byte challenge + non-empty injected key table → throws `FairPlay.Error.notImplemented`, no partial output | PASS | `play-two/src/RTSP/FairPlay.swift:26-34`: validates `challenge.count == 16`, then `!keyTable.isEmpty`, then `throw Error.notImplemented`; no `return`/partial `Data` constructed. Test `play-two/test/FairPlayTests.swift:16-22` (`testValidChallengeAndNonEmptyKeyTableThrowsNotImplemented`) with synthetic `validChallenge = Data((0..<16).map { UInt8($0) })` and `syntheticKeyTable = Data([0x01,0x02,0x03,0x04])`; asserts `XCTAssertEqual(error as? FairPlay.Error, .notImplemented)`. Mac log `/tmp/opencode/task-027-qa.log:435-436`: `Test Case '-[PlayTwoTests.FairPlayTests testValidChallengeAndNonEmptyKeyTableThrowsNotImplemented]' passed (0.002 seconds)`. |
| 2 | Wrong challenge length → throws `FairPlay.Error.invalidChallengeLength` | PASS | `FairPlay.swift:27-29`: `guard challenge.count == challengeLength else { throw Error.invalidChallengeLength(expected: challengeLength, actual: challenge.count) }`. Test `FairPlayTests.swift:24-35` (`testWrongChallengeLengthThrowsInvalidChallengeLength`) uses 4-byte challenge and asserts `.invalidChallengeLength(expected: FairPlay.challengeLength, actual: shortChallenge.count)`. Mac log `/tmp/opencode/task-027-qa.log:437-438`: `... testWrongChallengeLengthThrowsInvalidChallengeLength] passed (0.003 seconds)`. |
| 3 | Empty/missing key table → throws `FairPlay.Error.missingKeyTable` | PASS | `FairPlay.swift:30-32`: `guard !keyTable.isEmpty else { throw Error.missingKeyTable }`. Test `FairPlayTests.swift:37-45` (`testMissingKeyTableThrowsMissingKeyTable`) uses `Data()` and asserts `.missingKeyTable`. Mac log `/tmp/opencode/task-027-qa.log:433-434`: `... testMissingKeyTableThrowsMissingKeyTable] passed (0.004 seconds)`. |
| 4 | `FairPlayTests` passes: `Executed 3 tests, with 0 failures` | PASS | `/tmp/opencode/task-027-qa.log:439-440`: `Test Suite 'FairPlayTests' passed at 2026-11-29 13:45:56.860.` / `Executed 3 tests, with 0 failures (0 unexpected) in 0.009 (0.011) seconds`. xcresult authoritative full bundle: `build/Logs/Test/Test-PlayTwo-2026.11.29_13-45-02-+0200.xcresult`, `metrics.testsCount = 96`, all 96 `ActionTestMetadata` entries `testStatus = Success`, including the three FairPlay test methods above (verified via `xcrun xcresulttool`). |
| 5 | No real key table bundled/committed/read from a file path; fixtures synthetic; comments state stub/DEC-016/not Apple DRM/not interop | PASS | `FairPlay.swift:1-9` states DEC-016 boundary stub, no FairPlay v3, no real DRM crypto, no key tables bundled/loaded/generated. `FairPlayTests.swift:4-10` states tests are not Apple FairPlay v3 / not real DRM crypto / not interop, synthetic bytes only, throws `.notImplemented` until human supplies real impl. `git ls-files play-two | grep -i fairplay` shows no FairPlay implementation/data files committed (only task/feature docs and `FairPlaySetup.swift`/`FairPlayFieldTests.swift`). `FairPlay.swift` imports only `Foundation`; no `Bundle`, `FileManager`, `URLSession`, `dlopen`, or file paths. Fixtures are `Data((0..<16).map { UInt8($0) })` and `Data([0x01,0x02,0x03,0x04])`. |

## What I ran

```sh
# Reads
cat play-two/AGENTS.md
cat play-two/docs/STACK.md
cat play-two/backlog/tasks/TASK-027-generate-apple-response.md
cat play-two/docs/DECISIONS.md   # DEC-015, DEC-016
cat play-two/qa/REGRESSION.md
cat play-two/qa/TEST-PLAN.md
cat play-two/journal/<role>.md       # TASK-027 section
cat play-two/src/RTSP/FairPlay.swift
cat play-two/test/FairPlayTests.swift

# Scope
git -C /homedir/agent/opencode/apps status --short
git -C /homedir/agent/opencode/apps diff --stat HEAD

# Mac bridge + build + test
xcodebuild -version                                    # Xcode 14.2 (14C18), exit 0
rsync -a <project> <build-host>:<build-dir>/                             # ok, log 20261129T114455Z-sync.log
xcodegen generate   # Created project, log ...114457Z-run.log
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-027-qa.log
# local tee pipeline timed out at 600s while SRPTests ran; remote xcodebuild completed.
# Polled until no xcodebuild process; latest xcresult: build/Logs/Test/Test-PlayTwo-2026.11.29_13-45-02-+0200.xcresult
```

Exit/observed results (quoted):

```text
# /tmp/opencode/task-027-qa.log
Test Suite 'FairPlayTests' started at 2026-11-29 13:45:56.848.
Test Case '-[PlayTwoTests.FairPlayTests testMissingKeyTableThrowsMissingKeyTable]' passed (0.004 seconds).
Test Case '-[PlayTwoTests.FairPlayTests testValidChallengeAndNonEmptyKeyTableThrowsNotImplemented]' passed (0.002 seconds).
Test Case '-[PlayTwoTests.FairPlayTests testWrongChallengeLengthThrowsInvalidChallengeLength]' passed (0.003 seconds).
Test Suite 'FairPlayTests' passed at 2026-11-29 13:45:56.860.
Executed 3 tests, with 0 failures (0 unexpected) in 0.009 (0.011) seconds
```

```text
# xcresult (xcrun xcresulttool get --format json)
metrics.testsCount = 96
ActionTestMetadata testStatus counts: Success = 96
FairPlay methods -> Success:
  testMissingKeyTableThrowsMissingKeyTable() -> Success
  testValidChallengeAndNonEmptyKeyTableThrowsNotImplemented() -> Success
  testWrongChallengeLengthThrowsInvalidChallengeLength() -> Success
```

Safety/constraint checks:

```sh
grep -nE "import |XOR|xor|Crypto|fileURL|Bundle|FileManager|dlopen|URLSession" play-two/src/RTSP/FairPlay.swift
# only "import Foundation" (plus comment words) — no crypto/file/network/dynamic loading
git -C /homedir/agent/opencode/apps ls-files play-two | grep -i fairplay
# no FairPlay implementation/data files tracked
```

## Findings

1. **MINOR** — `play-two/src/RTSP/FairPlay.swift:13,15` and `play-two/test/FairPlayTests.swift` — `decryptStreamKey(encryptedKey:keyTable:)` is implemented and exercised as a typed-error boundary stub ahead of TASK-028. This is not one of the three TASK-027 acceptance criteria and the task notes say key decryption is TASK-028 ("keep it to one behaviour"). The function is an honest DEC-016 stub (validates `emptyEncryptedKey` and `missingKeyTable`, then throws `.notImplemented`) with no crypto/partial output, and it does not violate the file-scope list, so it does not fail this task; but it is premature surface area. Smallest acceptable fix: either keep it as the shared DEC-016 boundary (documented in DEC-016) or defer the function to TASK-028; no change required for PASS. No test covers it, which is consistent with the task's "3 tests" scope.

No BLOCKER or MAJOR findings.

## Regressions

R2 full bundle: **96/0** (high-water raised 93 → 96). `Executed 96 tests, with 0 failures (0 unexpected)` per xcresult `metrics.testsCount = 96` with all 96 `ActionTestMetadata` entries `Success`; `FairPlayTests` 3/0. I updated `play-two/qa/REGRESSION.md` R2 high-water to 96 and added R16 for the FairPlay boundary stub. R1/R3-R15 were not re-run individually; no source paths outside the two task-allowed files changed, and the 96/0 bundle covers all existing suites with 0 failures, so no regression signal. R4 static contract unchanged (no edits to `src/HAP/` or `src/Net/`).

## Unverifiable on this host

No Swift/Xcode/simulator on this Linux host; I relied on the Mac run via the build bridge and the xcresult, per `play-two/docs/STACK.md`. Device/Apple TV FairPlay exchange is human-only and outside this task (DEC-016: no interop claim). The local `tee` pipeline timed out at 600s during SRPTests, so the full textual log is truncated; the xcresult is the authoritative evidence for the full bundle count (96/0), and the FairPlayTests pass lines are present in the partial log.

## Verdict

**Verdict:** PASS

All five acceptance criteria are met with evidence: valid inputs throw `.notImplemented` with no partial output; wrong challenge length throws `.invalidChallengeLength`; empty key table throws `.missingKeyTable`; `FairPlayTests` is 3/0; no real key table is bundled/committed/read and the comments state the DEC-016 stub boundary (not Apple FairPlay v3, not interop, no DRM material). Full bundle is 96/0 with no regressions. One MINOR note on premature `decryptStreamKey` surface (TASK-028 scope) that does not affect the criteria.

**Next:** BA may record G4 PASS and proceed with FEAT-005 sequencing (TASK-028). No rework required. Keep the FairPlay material boundary absolute: do not obtain/generate/embed real FairPlay key material.