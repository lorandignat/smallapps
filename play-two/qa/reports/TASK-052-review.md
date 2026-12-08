---
id: TASK-052-review
task: TASK-052
feature: FEAT-012
verdict: PASS
date: 2026-12-08
attempt: 2
---

# Review — TASK-052 Add the 32-byte payload key from SETUP `shk`

> Recorded late: the implementation shipped earlier, but no review report existed on disk. This
> report is written from the current tree and the current logs; the task's rework-log table is
> empty (see finding 1).

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | `PayloadKey` stores 32 bytes unchanged; 31 or 33 bytes throw `PayloadKey.Error.invalidLength(expected: 32, actual:)`. | PASS | **Implementation:** `play-two/src/Audio/PayloadKey.swift:26-32` — `guard bytes.count == PayloadKey.keyLength` (32, `:10`) else `throw Error.invalidLength(expected: PayloadKey.keyLength, actual: bytes.count)`; otherwise `self.bytes = bytes` unchanged (`let bytes: Data` `:19`). The error carries only lengths, never key material. **Checked-in tests:** `testStoresExactly32BytesUnchanged` (`play-two/test/PayloadKeyTests.swift:8-15`, bytes equal + count 32); `testRejects31ByteInputWithInvalidLength` `:30-32`; `testRejects33ByteInputWithInvalidLength` `:34-36`; `testRejectsOtherInvalidLengthsWithActualCount` `:38-42` (0/1/16/64); `testAcceptsArbitraryByteValuesWithoutTransformation` `:17-28`. The shared helper `:44-58` asserts the exact error value `PayloadKey.Error.invalidLength(expected: 32, actual: actual)` by equality, so both fields are checked. **Logs:** independent focused run `/tmp/opencode/task-052-055-qa-focused.log:838,840,844`; full bundle `/tmp/opencode/task-055-test.log:402-414` (`PayloadKeyTests` 5/0). |
| 2 | `SETUP` whose stream carries a 32-byte `shk` → session exposes the key and the response is 200. | PASS | **Implementation:** `RTSPTransportSession.handleSetup` parses the key `play-two/src/RTSP/RTSPTransportSession.swift:81-83` and stores it only on success `:107`; `private(set) var payloadKey: PayloadKey?` `:56`; extraction from top-level or type-96 stream `:306-318`. **Checked-in tests:** `testType96SetupExposes32BytePayloadKeyFromType96Stream` (`test/RTSPTransportSessionTests.swift:61-71`) asserts status 200 and `session.payloadKey.bytes == keyData` for a 32-byte stream `shk`; `testType96SetupAccepts32BytePayloadKeyAtTopLevel` `:73-85`; `testTopLevelPayloadKeyIsUsedBeforeType96StreamPayloadKey` `:87-101`. Router-level path is covered by `testType96PlistSetupWithoutEkeyAnswers200WithSession` (`test/RTSPRouteTests.swift:101-121`, 200 + `Session`). **Logs:** full `:591-592` (`RTSPTransportSessionTests` 34/0), focused `:972-973`. |
| 3 | `SETUP` with no `shk` or a 16-byte `shk` → 400 and no key stored. | PASS | **Checked-in tests:** `testMissingShkIsInvalidAndStoresNoPayloadKey` `:103-111`; `testWrongLengthShkIsInvalidAndStoresNoPayloadKey` `:113-130` (16/31/33; first stores a valid key, then asserts each wrong length is invalid **and** clears the prior key); `testInvalidShkClearsPreviouslyStoredPayloadKey` `:152-173` (empty body, type 95, missing, 16, 33, non-Data); `testNonDataShkIsInvalidAndStoresNoPayloadKey` `:132-150`. `assertInvalid` `:590-599` asserts status 400, no `Session`, empty headers and empty body. **Implementation:** `handleSetup` clears `payloadKey` at entry `:75` and returns `.invalid` when the key is absent/wrong-length `:81-83`; `PayloadKey` rejects everything but 32 bytes `src/Audio/PayloadKey.swift:26-30`. |
| 4 | `grep -n 'StreamKey' play-two/src/Audio/PayloadKey.swift` prints nothing; `PayloadKeyTests` passes in the full bundle. | PASS | `grep -n 'StreamKey' play-two/src/Audio/PayloadKey.swift` → no output, exit 1 (run 2026-12-08). `PayloadKeyTests` passed in the full bundle `/tmp/opencode/task-055-test.log:413-414` (`Executed 5 tests, with 0 failures`) and in my focused re-run `:845-846`. |

**Separation from the FairPlay key (task notes):** `PayloadKey` is its own `struct` with a 32-byte invariant (`src/Audio/PayloadKey.swift:7-33`); it does not reference, wrap or widen `StreamKey`, and `src/Audio/StreamKey.swift` is untouched (`git status`/`git diff` both empty for it). **No key logging:** `grep -nE 'print\(|NSLog|os_log|Logger|debugPrint|dump\('` over `src/Audio/PayloadKey.swift` and `src/RTSP/RTSPTransportSession.swift` → no match; the tests never print the synthetic `shk`.

## What I ran

Mac lock checked first (`pgrep -f xcodebuild`) → `FREE`. One independent focused run from the workspace root after sync + `xcodegen generate`, `-only-testing:PlayTwoTests/RTSPRouteTests -only-testing:PlayTwoTests/RTSPTransportSessionTests -only-testing:PlayTwoTests/PayloadKeyTests` → `Executed 55 tests, with 0 failures`, `** TEST SUCCEEDED **`, exit 0 (`/tmp/opencode/task-052-055-qa-focused.log:975,977,985`; `20261208T195952Z-run.log`). `PayloadKeyTests` 5/0 (`:845-846`), `RTSPTransportSessionTests` 34/0 (`:972-973`). No flake, no retry.

Full-suite log verified line by line rather than trusted as a summary:

```text
/tmp/opencode/task-055-test.log:413:Test Suite 'PayloadKeyTests' passed at 2026-12-08 21:49:03.250.
/tmp/opencode/task-055-test.log:414:	 Executed 5 tests, with 0 failures (0 unexpected) in 0.007 (0.009) seconds
/tmp/opencode/task-055-test.log:718:	 Executed 207 tests, with 0 failures (0 unexpected) in 791.709 (791.821) seconds
/tmp/opencode/task-055-test.log:728:** TEST SUCCEEDED **
```

Host-only checks: `grep -rnE 'XCTSkip|\.skip' play-two/test` → `no skips`; `grep -n 'StreamKey' play-two/src/Audio/PayloadKey.swift` → nothing (exit 1); no printing in the payload-key path; `git diff HEAD -- play-two/src/Audio/StreamKey.swift` → empty.

## Findings

1. **MINOR (bookkeeping, not code).** `play-two/backlog/tasks/TASK-052-payload-key-from-shk.md:7` records `attempts: 2` and the task is `done`, but the rework-log table `:57-61` is still empty and this review report was missing from disk until now. Nothing in the acceptance criteria is affected. Smallest fix: record the two attempts in the rework log (or correct `attempts` to the real number) when the BA next touches the task.

No code finding.

## Regressions

From `qa/REGRESSION.md`: **R2** high-water confirmed at **207** (`Executed 207 tests, with 0 failures`, `/tmp/opencode/task-055-test.log:718,720,728`); this task's `PayloadKeyTests` and `shk` session tests are included in the count that rose 179 → 204 → 207. **R39 added** for the TASK-052 payload-key contract. **Spot checks:** `PayloadKeyTests` 5/0 and `RTSPTransportSessionTests` 34/0 in the same full bundle and in my focused run; `StreamKey` untouched; no test removed/skipped; no key printing. No regression failed.

## Unverifiable on this host

None for the four criteria. This Linux host has no Swift/XCTest/iOS Simulator; every claim above rests on the quoted Mac logs. Real Apple TV `shk` payloads are not claimed.

## Verdict

**Verdict:** PASS

All 4 criteria have evidence: `PayloadKey` enforces exactly 32 bytes with `invalidLength(expected:actual:)`, the transport session stores the key only on a valid 32-byte `SETUP` (`shk` top-level or in the type-96 stream) and clears it on every invalid or replacement `SETUP`, missing/16-byte `shk` is 400 with no key, and `PayloadKeyTests` 5/0 runs inside the **207/0** full bundle. `PayloadKey` is a separate type from the 16-byte FairPlay `StreamKey`; no key is logged; no regression failed. One MINOR bookkeeping finding, no code finding.

**Next:** BA G4; no rework required.
