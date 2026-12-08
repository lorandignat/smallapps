---
id: TASK-051-review
task: TASK-051
feature: FEAT-012
verdict: PASS
date: 2026-12-08
attempt: 1
---

# Review — TASK-051 Route plist `SETUP` to the transport handler

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Binary-plist `SETUP`, type-96 stream, no `ekey` → `RTSP/1.0 200 OK`, `Session: 1`. | PASS | **Checked-in test:** `testType96PlistSetupWithoutEkeyAnswers200WithSession`, `play-two/test/RTSPRouteTests.swift:101-119`: `.binary` plist `["streams": [["type": 96]]]`; assertions `RTSP/1.0 200 OK`, `Session: 1`, `Content-Length`. **Implementation:** `RTSPRouter.respondRTSP` `play-two/src/RTSP/RTSPRouter.swift:229-234`; `Self.hasEkey(in:)` `:318-336` returns `false`; `handleTransportSetup` `:292-311`; per-connection `ConnectionState.transportSession` `:14-17`; `RTSPTransportSession.sessionID = 1` `play-two/src/RTSP/RTSPTransportSession.swift:31`. **Log:** `20261208T065818Z-test.log:520` test passed; `RTSPRouteTests` 13/0 `:521-522`. |
| 2 | Plist `SETUP` with 72-byte `ekey`, top level or in a stream → existing FairPlay path, response starts `RTSP/1.0 501 Not Implemented`, unchanged. | PASS | **Existing FairPlay 501 test:** `testFairPlaySessionRunsSetupHandshakeAndKeyDecryptOnConnection`, `play-two/test/RTSPRouteTests.swift:59-97`; FairPlay setup + handshake; top-level `.binary` plist `ekey` `Data(count: 72)`; asserts `RTSP/1.0 501 Not Implemented`; `RTSPRouter.handleFairPlaySetup` `play-two/src/RTSP/RTSPRouter.swift:338-355` `session.decrypt` then `501`. **Added stream rework test:** `testStreamEkey72BytePlistSetupAnswers501FairPlayUnchanged` `:121-153`; stream `.binary` plist `streams[0].ekey` `Data(count: 72)`. **Added top-level/stream key-presence tests:** `testEkeyKeyWithInvalidShapeStillRoutesFairPlayNotTransport` `:175-195`, `testEkeyKeyWithInvalidShapeInStreamStillRoutesFairPlayNotTransport` `:197-211`. **Dispatch:** `hasEkey` checks `dict["ekey"] != nil` or `streamDict["ekey"] != nil` in `streams`, key presence not value shape `RTSPRouter.swift:318-336`; `ekey` branch calls unchanged `handleFairPlaySetup` `:230-231`. **Log:** `20261208T065818Z-test.log:488`, `:482`, `:485`, `:517`. |
| 3 | `SETUP` body neither plist nor `ekey` → `400`, not crash. | PASS | **Checked-in test:** `testSetupWithBodyThatIsNeitherPlistNorEkeyAnswers400NotCrash`, `play-two/test/RTSPRouteTests.swift:155-173`; non-plist UTF-8 text body `"definitely not a plist"`; `RTSP/1.0 400 Bad Request`; no `Session`. **Implementation:** empty / non-plist / non-dictionary bodies return `false` from `hasEkey` `RTSPRouter.swift:318-325`; transport `RTSPTransportSession.Result.invalid` `play-two/src/RTSP/RTSPTransportSession.swift:21-27`, invalid listed bodies `.invalid`, rendered `400 Bad Request` `RTSPRouter.swift:292-310`. **Log:** `20261208T065818Z-test.log:514`. |
| 4 | `RTSPRouteTests` passes inside the full bundle. | PASS | **Focused:** `20261208T065818Z-test.log:521-522`: `Test Suite 'RTSPRouteTests' passed`; `Executed 13 tests, with 0 failures (0 unexpected)`; QA partial `20261208T071533Z-test.log:521-522`. **Full:** `20261208T065818Z-test.log:679-690`: `Test Suite 'PlayTwoTests.xctest' passed`; `Executed 179 tests, with 0 failures (0 unexpected)`; `** TEST SUCCEEDED **`. `RTSPRouteTests` 13/0; full `PlayTwoTests` 179/0; baseline **174 + 5 added = 179**; no test removed/skipped/weakened. |

**Added tests (5), exact checked-in names:** `testType96PlistSetupWithoutEkeyAnswers200WithSession`; `testStreamEkey72BytePlistSetupAnswers501FairPlayUnchanged`; `testSetupWithBodyThatIsNeitherPlistNorEkeyAnswers400NotCrash`; `testEkeyKeyWithInvalidShapeStillRoutesFairPlayNotTransport`; `testEkeyKeyWithInvalidShapeInStreamStillRoutesFairPlayNotTransport`. Existing `testFairPlaySessionRunsSetupHandshakeAndKeyDecryptOnConnection` remains intact and passes.

**Router / FairPlay evidence:** `hasEkey`; `handleTransportSetup`; `transportSession`; `transportServerPortProvider`. `transportServerPortProvider` `RTSPRouter.swift:23-35` is passed as `serverPortProvider` when a per-connection `RTSPTransportSession` is created `:292-300`; existing per-connection session is reused `:294-295`; `ConnectionState` is created per connection `:119`, `:174`. No shared transport session. **Protected FairPlay unchanged:** `handleFairPlaySetup` call site `:231` + body `:338-355`, `FairPlaySetup`, `PlayFairSession`, `src/FairPlayC/`, `src/HAP/`, project manifests unchanged. `git diff HEAD -- play-two/src/FairPlayC/ play-two/src/RTSP/PlayFairSession.swift play-two/src/RTSP/FairPlaySetup.swift play-two/src/HAP/ play-two/project.yml play-two/docs/` output empty.

## What I ran

**Artifacts-only QA; no tests re-run.** Full clean independent run already proven on exact code by BA; no flake reset + retry because full run passed. Source/test verification read `git diff`, `git diff HEAD`, checked-in tests, `RTSPRouter`, `RTSPTransportSession`, test plan/regression, protected paths.

**Existing clean Mac run (BA, verified from log):**

```sh
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-051-test.log
# verified PASS evidence log instead: 20261208T065818Z-test.log
```

Matching output lines, verbatim; no whole log reproduced:

```text
20261208T065818Z-test.log:520:Test Case '-[PlayTwoTests.RTSPRouteTests testType96PlistSetupWithoutEkeyAnswers200WithSession]' passed (0.009 seconds).
20261208T065818Z-test.log:521:Test Suite 'RTSPRouteTests' passed at 2026-12-08 09:04:24.977.
20261208T065818Z-test.log:522:	 Executed 13 tests, with 0 failures (0 unexpected) in 0.229 (0.235) seconds
20261208T065818Z-test.log:680:	 Executed 179 tests, with 0 failures (0 unexpected) in 794.354 (794.456) seconds
20261208T065818Z-test.log:690:** TEST SUCCEEDED **
```

```text
20261208T071533Z-test.log:521:Test Suite 'RTSPRouteTests' passed at 2026-12-08 09:21:31.400.
20261208T071533Z-test.log:522:	 Executed 13 tests, with 0 failures (0 unexpected) in 0.227 (0.233) seconds
```

**Checks run on this host:**

```sh
git diff HEAD                                            # inspected; protected FairPlay unchanged; no key printing
git diff HEAD --name-only                                 # scope inspected; no protected-path output in task diff
git diff HEAD --check                                     # exit 0
git diff HEAD --check && echo diff-check-ok               # exit 0; output diff-check-ok

git diff HEAD -- play-two/src/FairPlayC/ play-two/src/RTSP/PlayFairSession.swift \
  play-two/src/RTSP/FairPlaySetup.swift play-two/src/HAP/ play-two/project.yml play-two/docs/
# exit 0; output empty

grep -RnE 'XCTSkip|XCTSkipIf|XCTSkipUnless|\.skip\(|\.skipped|testSkipped|XCTestSkipping' play-two/test \
  || echo NO_SKIPS                                        # NO_SKIPS
# separate no-test-skipped log scan: no XCTSkip / test-skipped output; unrelated `Metadata extraction skipped` AppIntents notes are not test skips

if git diff HEAD -U0 -- play-two/src/RTSP/RTSPRouter.swift play-two/test/RTSPRouteTests.swift \
  | grep -E '^\+.*(print\(|debugPrint\(|dump\(|NSLog\(|os_log\(|Logger)'; then
  echo PRINTING_FOUND
else
  echo NO_PRINTING_ADDED                                  # NO_PRINTING_ADDED
fi
grep -nE 'print\(|debugPrint\(|dump\(|NSLog\(|os_log\(|Logger' \
  play-two/src/RTSP/RTSPRouter.swift play-two/test/RTSPRouteTests.swift \
  || echo NO_PRINTING                                     # NO_PRINTING
if git diff HEAD -- play-two/test/RTSPRouteTests.swift | grep -E '^-.*func test'; then
  echo TEST_REMOVED
else
  echo NO_TEST_REMOVED                                    # NO_TEST_REMOVED
fi

grep -nE 'Executed 179 tests, with 0 failures|TEST SUCCEEDED' 20261208T065818Z-test.log
grep -nE 'Executed 13 tests, with 0 failures' 20261208T065818Z-test.log \
  20261208T071533Z-test.log
git diff HEAD -U0 -- play-two/test/RTSPRouteTests.swift | grep -E '^\+.*func test'
# exactly the 5 added TASK-051 test names listed above
```

No key printing: added source/test lines contain no `print`, `debugPrint`, `dump`, `NSLog`, `os_log`, `Logger`, key/secret output, or key material printing; `ekey` tests use synthetic `Data(count: 72)`, `ekey` invalid-shape values `"not key material"` / `42`, no key bytes printed. `git diff HEAD --check`; protected diffs empty; scope checked. No test removed or skipped; no test weakened; no FairPlay / `src/FairPlayC` / `src/HAP` / `PlayFairSession` / `FairPlaySetup` / `project.yml` / `docs/` edit. No QA edit to `src/`, `app/`, `test/`, manifests, or developer-owned files. Pre-existing unrelated workspace changes untouched. No commit.

## Findings

Ordered by severity.

1. **MINOR** — `play-two/journal/<role>.md:4186` — pre-existing TASK-051 developer-journal line cites `/tmp/opencode/task-051-test.log`, but that log in this checkout does **not** contain the claimed full `Executed 179 tests, with 0 failures` / `TEST SUCCEEDED`; verified PASS evidence is `20261208T065818Z-test.log`. **Repro:** `grep -nE 'Executed 179 tests, with 0 failures|TEST SUCCEEDED' /tmp/opencode/task-051-test.log` → no match; `grep -nE 'Executed 179 tests, with 0 failures|TEST SUCCEEDED' 20261208T065818Z-test.log` → match. **Smallest acceptable fix:** change `journal/<role>.md:4186` log reference `/tmp/opencode/task-051-test.log` → `20261208T065818Z-test.log`. QA did not edit `journal/<role>.md`; no TASK-051 criterion or regression is affected.

## Regressions

From `qa/REGRESSION.md`: **R2** high-water **174 → 179**; current full list **179/0**; actual `Executed 179 tests, with 0 failures`, `** TEST SUCCEEDED **`. **R36 added** for TASK-051 `SETUP` routing + `ekey` classification + unchanged FairPlay + no key printing + protected-diff checks. **Spot checks:** `RTSPRouteTests` **13/0** full + QA partial; `testFairPlaySessionRunsSetupHandshakeAndKeyDecryptOnConnection`; `testStreamEkey72BytePlistSetupAnswers501FairPlayUnchanged`; `testEkeyKeyWithInvalidShapeStillRoutesFairPlayNotTransport`; `testEkeyKeyWithInvalidShapeInStreamStillRoutesFairPlayNotTransport`; `testType96PlistSetupWithoutEkeyAnswers200WithSession`; `testSetupWithBodyThatIsNeitherPlistNorEkeyAnswers400NotCrash`; `git diff HEAD --check`; protected diffs empty; no `XCTSkip` / test skipped; no key printing; no test removal. No regression failed. **No flake reset + retry:** full clean run passed. Artifacts-only; no test re-run.

## Unverifiable on this host

None for TASK-051. This Linux host itself has no Swift / XCTest / iOS Simulator; per instruction, verification relies on the named clean Mac `20261208T065818Z-test.log` + QA partial `20261208T071533Z-test.log`, both checked in this checkout. No real Apple TV, real sender, real-device acceptance, audio output, or streaming criteria are claimed.

## Verdict

**Verdict:** PASS

All 4 criteria have evidence; full `PlayTwoTests` **179/0** + `RTSPRouteTests` **13/0**; regression **R2 174→179** + **R36**; **1 MINOR** honest finding `play-two/journal/<role>.md:4186` stale log reference; no key printing; no skipped tests; protected FairPlay + protected diffs unchanged; `git diff HEAD --check` clean; scope respected. **Next:** BA G4; no production/test rework required; optional correction of `journal/<role>.md:4186`.
