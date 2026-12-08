---
id: TASK-050-review
task: TASK-050
feature: FEAT-012
verdict: PASS
date: 2026-12-08
attempt: 2
---

# Review — TASK-050 Answer binary-plist SETUP with Transport/Session

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given `streams: [{type: 96, dataPort: 5000, controlPort: 5001}]` and provider `(6000, 6001, 6002)`, `SETUP` returns status 200, `Session: 1`, and `Transport` containing `server_port=6000`, `control_port=6001`, `timing_port=6002`. | PASS | `test/RTSPTransportSessionTests.swift:13-31` (`testType96SetupAnswers200WithSessionAndTransportFromProvider`); `test/RTSPTransportSessionTests.swift:33-56` renders `Session`, `Transport`, `CSeq`, `Content-Length`. In `/tmp/opencode/task-050-qa-clean-test.log`, `Test Suite 'RTSPTransportSessionTests' passed`, `Executed 10 tests, with 0 failures`. Independent checks `CHECK transport-is-exact true`, `CHECK result-status-is-200 true`, `CHECK session-is-1 true` in `/tmp/opencode/task-050-qa-scratch.log`. Transport is exactly `RTP/AVP/UDP;unicast;server_port=6000;control_port=6001;timing_port=6002`. `src/RTSP/RTSPTransportSession.swift:56-88`. **Rework attempt 2 re-verification:** `/tmp/opencode/task-050-rework2-full-clean.log`, `RTSPTransportSessionTests` **14/0**, full **174/0**; `/tmp/opencode/task-050-rework2-scratch.log` `transport-is-exact true`, `result-status-is-200 true`, `session-is-1 true`, `all-required-checks-passed true`. |
| 2 | Reply body is a binary plist whose type-96 stream carries the server's data and control ports. | PASS | `test/RTSPTransportSessionTests.swift:58-104`. `CHECK reply-is-binary-plist true`, `CHECK reply-type-is-96 true`, `CHECK reply-server-data-port true`, `CHECK reply-server-control-port true`, `CHECK reply-does-not-echo-client-data-port true`, `CHECK reply-does-not-echo-client-control-port true`. Original `dataPort`/`controlPort`, when present, are replaced by server `dataPort=6000`, `controlPort=6001`; absent client ports are inserted. **Content-Type situation:** body format is `PropertyListSerialization.PropertyListFormat.binary` (`src/RTSP/RTSPTransportSession.swift:78-85`); no `Content-Type` response header is added by this session. Request `Content-Type` is not inspected; independent checks passed with it absent, empty, `text/plain`, and `application/x-apple-binary-plist`. No `Content-Type` requirement is in acceptance, and no extra field was invented. **No extra fields:** `Result` has only `status`, `headers`, `body`; successful headers are only `Session` + `Transport`; rendered response always renders `CSeq` + `Content-Length`, renders caller-supplied extra headers, and adds no other fields; this session supplies only `Session` + `Transport`; plist original root/stream fields are preserved except server `dataPort`/`controlPort`, with no added fields. Checks `result-has-only-status-headers-body`, `result-has-no-extra-fields`, `reply-root-has-no-extra-fields`, `reply-stream-has-no-extra-fields`, `transport-has-no-extra-fields`, `content-type-not-added`, `existing-callers-byte-identical` are `true`. **Rework attempt 2 re-verification:** `/tmp/opencode/task-050-rework2-scratch.log`, `/tmp/opencode/task-050-rework2-full-clean.log`, full **174/0**. **Content-Length:** `src/RTSP/RTSPResponse.swift:21-30`; independent checks `content-length-rendered-once`, `content-length-is-body-byte-count`, `content-length-is-not-total-rendered-count`, `content-length-is-not-header-inclusive-count`, `content-length-value-correct-after-extra-headers`, `body-appended-unchanged`, `rendered-length-matches-content-length`, `empty-body-content-length-zero-with-extra-headers`, `existing-body-callers-keep-content-length` are `true`. `Content-Length` is `body.count`, not header length; extra `Session`/`Transport`/other headers do not change it; arbitrary binary body, embedded CRLFCRLF, empty body, and existing callers checked. **Status field:** `RTSPTransportSession.Result.status: Int`, `.headers`, `.body`; invalid uses `.invalid` status 400; successful status is 200; no `statusCode` field; `RTSPResponse.response(status:...)` renders response-line status. `Result` `Equatable`. `Session` value `1`; `sessionID == 1`. **No key printing:** no `print`, `NSLog`, `os_log`, `Logger`, `debugPrint`, `dump`, key/secret output in `src/RTSP/RTSPTransportSession.swift`, `src/RTSP/RTSPResponse.swift`, or `test/RTSPTransportSessionTests.swift`; QA scratch prints check name + boolean only; invalid FairPlay probe uses `Data(count: 72)`, not key material. |
| 3 | Empty body, non-plist body, or no type-96 stream → status 400 and no `Session`. | PASS | Invalid cases `testEmptyBodyIsInvalid`, `testNonPlistBodyIsInvalid`, `testNoType96StreamIsInvalid`, `testMalformedDataPortOrControlPortWhenPresentIsInvalid`; strict integer regressions `testStrictIntegerAcceptsIntegerZeroOne5000MaxMinusOneAnd96`, `testStrictIntegerRejectsIntegerValuedRealsForTypeDataPortControlPort`, `testStrictIntegerRejectsBoolAndStringForTypeDataPortControlPort`, `testIntegerZeroAndOneClientPortsAreReplacedByServerPorts` (`test/RTSPTransportSessionTests.swift:183-254`); independent checks `invalid-body-shape-*`, `invalid-dataPort-shape-*`, `invalid-controlPort-shape-*`, `provider-not-called-for-invalid`, `all-required-checks-passed true`. `Result.invalid` has status 400, empty headers/body; no `Session`. **Original finding 1 rework attempt 2:** `src/RTSP/RTSPTransportSession.swift:116-128` requires `NSNumber`, requires `CFGetTypeID(...) == CFNumberGetTypeID()` (rejects `CFBoolean`), rejects `CFNumberIsFloatType`, then returns `value as? Int`; applied shared `integer(_:)` for `type`, `dataPort`, `controlPort`. Actual `.binary` `type=96.0`, `dataPort=5000.0`, `controlPort=5000.0`, `0.0`, `1.0`, `5000.5`, bool/string rejected; integer `0`, `1`, `96`, `5000`, `-1`, `Int.max` accepted; integer `dataPort=0`, `controlPort=1` accepted and replaced. No numeric range restriction is added. Focused `RTSPTransportSessionTests` **14/0**; full `PlayTwoTests` **174/0**; synthetic reproductions contain no key material. |
| 4 | `RTSPTransportSessionTests` passes inside the full bundle. | PASS | **Rework attempt 2 clean full bundle** `/tmp/opencode/task-050-rework2-full-clean.log`, `FULL_CLEAN_EXIT=0`: `Test Suite 'RTSPTransportSessionTests' passed`, `Executed 14 tests, with 0 failures`, `Executed 174 tests, with 0 failures (0 unexpected)`, `** TEST SUCCEEDED **`. Baseline for rework attempt 2 **170 + 4 strict type tests = 174**; overall TASK-050 baseline **160 + 14 = 174**; `RTSPTransportSessionTests` contributes 14. Focused run `/tmp/opencode/task-050-rework2-focused.log`, `FOCUSED_EXIT=0`, `RTSPTransportSessionTests` **14/0**. No flake reset + retry needed because clean run passed; no test removed/skipped. **Rework attempt 1 history:** `/tmp/opencode/task-050-qa-clean-test.log` + `/tmp/opencode/task-050-qa-flake-retry.log`, `RESET_RETRY_TEST_EXIT=0`, checked-in 10/0 + full **170/0**; verdict FAIL on R35. **Router unchanged / scope:** `git diff -- src/RTSP/RTSPRouter.swift` empty; `RTSPRouter` not in changed files. `src/RTSP/RTSPRouter.swift:220-223` still dispatches `SETUP` to `handleFairPlaySetup`, not `RTSPTransportSession`; `src/RTSP/RTSPRouter.swift:279-291` returns `RTSPResponse.response(for: request, status: 501, reason: "Not Implemented")` for existing FairPlay `ekey` SETUP after key decrypt. `test/RTSPRouteTests.swift:87-91` pins `RTSP/1.0 501 Not Implemented`; checked-in test output `Test Case '-[PlayTwoTests.RTSPRouteTests testFairPlaySessionRunsSetupHandshakeAndKeyDecryptOnConnection]' passed`; `Test Suite 'RTSPRouteTests' passed`. `RTSPResponse.response` at `src/RTSP/RTSPRouter.swift:223` remains `501 Not Implemented` for other unimplemented methods; relevant `SETUP` `501 Not Implemented` remains at `:291`. The existing `501` verified here is FairPlay `ekey` SETUP, not type-96 no-`ekey`; type-96 no-`ekey` source inspection shows current `handleFairPlaySetup` would return 400 because `FairPlaySetup.encryptedKeyMaterial(from:)` is nil; no router claim is made beyond unchanged scope. Existing `ekey` FairPlay path unchanged; router wiring for type-96 SETUP is not demanded here and remains **TASK-051**. Criterion 4 itself passes; overall verdict is PASS; criterion 3 / finding 1 is resolved in rework attempt 2. **Protected scope diffs empty:** `src/FairPlayC`, `src/RTSP/PlayFairSession.swift`, `src/RTSP/FairPlaySetup.swift`, `project.yml`, `docs/`, `test/RTSPRouteTests.swift`. FairPlay not changed. No QA production edit. Pre-existing unrelated untracked files untouched. `git diff --check` clean; no `XCTSkip` / `.skip`. |

## What I ran

### Rework attempt 1 history

Approved Mac bridge, macOS 12.7.6, Xcode 14.2 (14C18), iPhone 14 / iOS 16.2 simulator. All repository verification commands run from `/homedir/agent/opencode/apps`. No command printed key material. Disk space checked; harmless `nw_listener_socket_inbox_create_socket`, scene-configuration, and Apple `DVTPortal` session-expiry diagnostics did not cause test failures. `xcodebuild -version` printed harmless `devicectl` unavailability on Xcode 14.2; test runs themselves succeeded.

```sh
# Mac reachability + generated project
xcodebuild -version                                                   # exit 0 for check; harmless devicectl diagnostic
rsync -a <project> <build-host>:<build-dir>/                                           # exit 0
xcodegen generate       # exit 0

# Clean full run, remote play-two; freshly created empty DerivedData
xcodebuild test -project PlayTwo.xcodeproj -scheme PlayTwo -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
  -derivedDataPath "/tmp/opencode/$DERIVED_TAG" -allowProvisioningUpdates
# Full run output `/tmp/opencode/task-050-qa-clean-test.log`; 170/0; exit output `** TEST SUCCEEDED **`
# (No `xcodebuild clean`; a new empty derived-data directory was used instead of deleting existing outputs.)

# One reset + one retry, iPhone 14 D61CEEE7-CFB3-4F99-9735-5600B3A31E6D
xcrun simctl shutdown D61CEEE7-CFB3-4F99-9735-5600B3A31E6D 2>/dev/null || true
xcrun simctl boot D61CEEE7-CFB3-4F99-9735-5600B3A31E6D
xcrun simctl bootstatus D61CEEE7-CFB3-4F99-9735-5600B3A31E6D -b
xcodebuild test -project PlayTwo.xcodeproj -scheme PlayTwo -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
  -derivedDataPath "/tmp/opencode/$DERIVED_TAG" -allowProvisioningUpdates
# Retry output `/tmp/opencode/task-050-qa-flake-retry.log`; `RESET_RETRY_TEST_EXIT=0`; 170/0
# Simulator shutdown/restart reset, not content erasure; only verification-started remnants stopped.

# Checked-in filters for `/tmp/opencode/task-050-qa-clean-test.log`
grep -E "Test Suite 'RTSPTransportSessionTests' (passed|failed)" /tmp/opencode/task-050-qa-clean-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-050-qa-clean-test.log | tail -1

# Independent QA-only Swift probes (check name + boolean only; prints no key/secret material)
# `play-two/qa/scratch-task-050-verify.swift`, compiled on Mac as `main.swift` with
# production `RTSPTransportSession.swift`, `RTSPResponse.swift`, `RTSPRequest.swift`.
# Output `/tmp/opencode/task-050-qa-scratch.log`.
# Concise binary-plist numeric matrix output `/tmp/opencode/task-050-qa-type-matrix.log`.
# Strict-integer fix shape probe output `/tmp/opencode/task-050-strict-integer-probe.log`.
# Root cause probes output `/tmp/opencode/task-050-qa-scratch-clean-raw.log`; scratch-only corrections made, no product edit.

# Source / scope checks
cd play-two
git diff --check
git diff -- src/RTSP/RTSPRouter.swift src/FairPlayC src/RTSP/PlayFairSession.swift src/RTSP/FairPlaySetup.swift project.yml docs
grep -nE 'print\(|NSLog|os_log|Logger|debugPrint|dump\(' src/RTSP/RTSPTransportSession.swift src/RTSP/RTSPResponse.swift test/RTSPTransportSessionTests.swift || echo 'no match'
grep -rnE 'XCTSkip|\.skip' test || echo 'no skips'
```

Captured matching lines, clean run `/tmp/opencode/task-050-qa-clean-test.log`:

```text
Test Suite 'RTSPTransportSessionTests' passed at 2026-12-08 06:25:23.364.
	 Executed 10 tests, with 0 failures (0 unexpected) in 0.015 (0.019) seconds
	 Executed 170 tests, with 0 failures (0 unexpected) in 782.747 (782.847) seconds
** TEST SUCCEEDED **
Test Case '-[PlayTwoTests.RTSPRouteTests testFairPlaySessionRunsSetupHandshakeAndKeyDecryptOnConnection]' passed (0.010 seconds).
Test Suite 'RTSPRouteTests' passed at 2026-12-08 06:25:23.344.
```

Captured matching lines, reset retry `/tmp/opencode/task-050-qa-flake-retry.log`, `RESET_RETRY_TEST_EXIT=0`:

```text
Test Suite 'RTSPTransportSessionTests' passed at 2026-12-08 06:40:56.720.
	 Executed 10 tests, with 0 failures (0 unexpected) in 0.013 (0.018) seconds
	 Executed 170 tests, with 0 failures (0 unexpected) in 786.928 (787.028) seconds
** TEST SUCCEEDED **
Test Case '-[PlayTwoTests.RTSPRouteTests testFairPlaySessionRunsSetupHandshakeAndKeyDecryptOnConnection]' passed (0.010 seconds).
Test Suite 'RTSPRouteTests' passed at 2026-12-08 06:40:56.702.
```

Captured independent checks, `/tmp/opencode/task-050-qa-scratch.log`:

```text
CHECK result-has-only-status-headers-body true
CHECK result-status-is-200 true
CHECK result-has-no-content-type true
CHECK result-has-no-extra-fields true
CHECK transport-is-exact true
CHECK transport-has-no-extra-fields true
CHECK reply-is-binary-plist true
CHECK reply-root-has-no-extra-fields true
CHECK reply-stream-has-no-extra-fields true
CHECK reply-server-data-port true
CHECK reply-server-control-port true
CHECK content-length-rendered-once true
CHECK content-length-is-body-byte-count true
CHECK content-length-is-not-total-rendered-count true
CHECK content-length-is-not-header-inclusive-count true
CHECK content-length-value-correct-after-extra-headers true
CHECK body-appended-unchanged true
CHECK content-type-not-added true
CHECK existing-callers-byte-identical true
CHECK invalid-body-shape-11 false
CHECK invalid-dataPort-shape-2 false
CHECK invalid-controlPort-shape-2 false
CHECK integer-dataPort-zero-accepted false
CHECK integer-controlPort-zero-accepted false
CHECK all-required-checks-passed false
```

For the false lines above, `invalid-* false` means the expected invalid probe was **not** rejected; `integer-*-accepted false` means the required integer was **not** accepted. Other false output `all-required-checks-passed` reflects those findings; corrected scratch-only naming/check mistakes were removed. Concise finding evidence:

```text
CHECK type-int-0-accepted false
CHECK type-int-1-accepted false
CHECK type-int-96-accepted true
CHECK type-double-96-accepted true
CHECK dataPort-int-0-accepted false
CHECK dataPort-int-1-accepted false
CHECK dataPort-int-5000-accepted true
CHECK dataPort-double-5000-accepted true
CHECK dataPort-double-half-accepted false
CHECK controlPort-int-0-accepted false
CHECK controlPort-int-1-accepted false
CHECK controlPort-int-5000-accepted true
CHECK controlPort-double-5000-accepted true
CHECK controlPort-double-half-accepted false
```

## Rework attempt 2

Dispatch for rework attempt 2 says the developer changed only `integer(_:)` in `src/RTSP/RTSPTransportSession.swift`; no other production change is claimed. Current source inspection confirms `integer(_:)` now performs strict numeric type validation and all three call sites (`type`, `dataPort`, `controlPort`) use that shared helper. Current checkout scope checks found no changed protected `src/FairPlayC`, `src/RTSP/PlayFairSession.swift`, `src/RTSP/FairPlaySetup.swift`, `src/RTSP/RTSPRouter.swift`, `project.yml`, `docs/`, or tracked `test/` files outside this task; the only checked-in test file for this task is `test/RTSPTransportSessionTests.swift`. The dispatch says the four checked-in additions versus rework attempt 1 are strict type regressions; QA did not edit `src/`, `app/`, `test/`, manifests, or protected files.

**Focused run:** `scripts/mac-build.sh run` on approved Mac, remote `play-two`, `xcodebuild test -project PlayTwo.xcodeproj -scheme PlayTwo -configuration Debug -destination "platform=iOS Simulator,name=iPhone 14,OS=16.2" -derivedDataPath /tmp/opencode-task-050-rework2-2jkGmr -allowProvisioningUpdates -only-testing:PlayTwoTests/RTSPTransportSessionTests`. Focused output `/tmp/opencode/task-050-rework2-focused.log`; exit **0**. Matching lines:

```text
Test Suite 'RTSPTransportSessionTests' passed at 2026-12-08 08:12:41.494.
	 Executed 14 tests, with 0 failures (0 unexpected) in 0.031 (0.037) seconds
** TEST SUCCEEDED **
```

**Clean full run:** `xcodebuild -version` exit **0** (harmless `devicectl` diagnostic); `rsync -a <project> <build-host>:<build-dir>/` exit **0**; `xcodegen generate` exit **0**; freshly created empty DerivedData directory `/tmp/opencode-task-050-rework2-2jkGmr`; no `xcodebuild clean`, no outputs deleted. Same `xcodebuild test ... -derivedDataPath /tmp/opencode-task-050-rework2-2jkGmr -allowProvisioningUpdates` without `-only-testing`. Full output `/tmp/opencode/task-050-rework2-full-clean.log`; `FULL_CLEAN_EXIT=0`. Matching lines:

```text
Test Suite 'RTSPTransportSessionTests' passed at 2026-12-08 08:18:46.405.
	 Executed 14 tests, with 0 failures (0 unexpected) in 0.020 (0.025) seconds
Test Suite 'PlayTwoTests.xctest' passed at 2026-12-08 08:26:00.271.
	 Executed 174 tests, with 0 failures (0 unexpected) in 788.285 (788.387) seconds
Test Suite 'All tests' passed at 2026-12-08 08:26:00.272.
	 Executed 174 tests, with 0 failures (0 unexpected) in 788.285 (788.390) seconds
** TEST SUCCEEDED **
```

The full run's other failures count is zero; harmless `nw_listener_socket_inbox_create_socket`, scene-configuration, `DVTPortal` session-expiry diagnostics, and existing listener `Address already in use` test diagnostics did not cause test failures. Flake reset + one retry was **not needed** because the clean full bundle passed. No test was removed, skipped, weakened, or left failing; `grep` for `XCTSkip` / `.skip` found no skips; `git diff HEAD --check` clean. Relevant checked-in `RTSPRouteTests`, `RTSPResponseTests`, `RTSPRequestTests`, `FairPlayTests`, `FairPlayFieldTests`, Content-Length / rendering checks, invalid bodies, provider checks, router-still-501 scope all passed inside the full bundle. Content-Length remains `body.count`; no `Content-Type` is invented; no extra fields are added; router unchanged; no key printing. **Content-Length etc unaffected.**

**Independent QA-only scratch:** remote `swiftc` compile + run of `qa/scratch-task-050-verify.swift` with production `RTSPTransportSession.swift`, `RTSPResponse.swift`, `RTSPRequest.swift`; output `/tmp/opencode/task-050-rework2-scratch.log`; `SCRATCH_EXIT=0`; `CHECK all-required-checks-passed true`; no `CHECK ... false`. Scratch checks original finding reproductions `invalid-body-shape-11` (`type=96.0` rejected), `invalid-dataPort-shape-2` / `invalid-controlPort-shape-2` (integer-valued real `5000.0` rejected; enumerated order checked against `invalidPortValues`), integer `0` / `1`, Content-Length byte counts, embedded-CRLF body passthrough, empty body, extra `Session` / `Transport` / other headers, existing callers, no Content-Type, no extra fields. No key/secret material; check name + boolean printing only.

```sh
cd play-two
git diff HEAD --check
git diff HEAD -- src/FairPlayC src/RTSP/PlayFairSession.swift src/RTSP/FairPlaySetup.swift src/RTSP/RTSPRouter.swift project.yml docs
grep -nE 'print\(|NSLog|os_log|Logger|debugPrint|dump\(' src/RTSP/RTSPTransportSession.swift src/RTSP/RTSPResponse.swift test/RTSPTransportSessionTests.swift || echo 'no match'
grep -rnE 'XCTSkip|\.skip' test || echo 'no skips'
```
```text
no match
no skips
```
Protected diffs empty. Output for `git diff HEAD --check`: empty. QA changes are inside `qa/` + `journal/<role>.md` only; no QA production/source/test edit. No retry log was created because no retry was needed.

**R1 simulator build:** `xcodebuild build -scheme PlayTwo -sdk iphonesimulator`; output `/tmp/opencode/task-050-rework2-r1-build.log`; exit **0**; matching lines `** BUILD SUCCEEDED **`, `ok — log:`, app bundle `PlayTwo.app`; provisioning diagnostics harmless.

## Findings

No open findings.

### Attempt 1 finding 1 — verbatim; resolved in rework attempt 2

1. **MAJOR** — `src/RTSP/RTSPTransportSession.swift:106-120` — `integer(_:)` does not enforce the required integer plist type. `if value is Bool` is insufficient on Darwin Swift/`NSNumber`: numeric `0` / `1` can report `is Bool`, incorrectly rejecting integer `0` / `1`; `value as? Int` can accept integer-valued floating-point `NSNumber`s. Verified on the approved Mac with actual `.binary` property lists: real `type=96.0` returns 200 instead of no-integer-type-96 status 400; real `dataPort=5000.0` and `controlPort=5000.0` return 200 instead of status 400; integer `dataPort=0`, `dataPort=1`, `controlPort=0`, `controlPort=1` return 400 instead of status 200. Checked-in tests only exercise `5000.5` floats, not integer-valued reals or `0` / `1`. Reproduction (synthetic, no key material):
   ```swift
   let object: [String: Any] = ["streams": [["type": 96, "dataPort": 5000.0]]]
   let body = try PropertyListSerialization.data(fromPropertyList: object, format: .binary, options: 0)
   let request = RTSPRequest(method: "SETUP", target: "x", headers: [:], body: body)
   let result = RTSPTransportSession { (6000, 6001, 6002) }.handleSetup(request)
   // observed result.status == 200; required strict integer type should be status 400 for 5000.0
   ```
   And replace `dataPort` with integer `1`; observed `result.status == 400`, required status 200 if integer type, not numeric range, is the only constraint. Likewise `["type": 96.0]` returns 200 instead of no type-96 integer stream. **Smallest acceptable fix:** replace `value is Bool` + `as? Int` in `integer(_:)` with explicit numeric-type validation. On Darwin, require `NSNumber`, reject `CFBoolean`, reject `CFNumberIsFloatType`, then return `value as? Int`; do not use `as? Int` alone or `is Bool` alone. Apply uniformly at `type`, `dataPort`, `controlPort`. A standalone probe of this `CFGetTypeID(...) == CFNumberGetTypeID()` + `CFNumberIsFloatType` + `as? Int` shape rejected real `0.0`, `1.0`, `96.0`, `5000.0`, `5000.5`, bools, strings, and accepted integer `0`, `1`, `96`, `-1`, `Int.max`, output `/tmp/opencode/task-050-strict-integer-probe.log`. Add regressions: integer `0`, integer `1`, integer `5000`, `Int.max`, `-1`, integer `96`; reject real `0.0`, `1.0`, `96.0`, `5000.0`, `5000.5`; reject bool/string; keep integer-valued `dataPort` / `controlPort` output replacement tests. No router, FairPlay, Content-Type, Content-Length, extra-field, key-printing, or scope change is needed. Regression `R35` records current failure.

**Rework attempt 2 disposition:** RESOLVED. `integer(_:)` now implements the recommended `NSNumber` / CoreFoundation integer-type validation, rejects `CFBoolean`, rejects `CFNumberIsFloatType`, rejects non-`CFNumber`, then returns `value as? Int`; `type`, `dataPort`, `controlPort` share it. The listed integer and integer-valued-real, bool/string regressions are checked in; integer `0`, `1`, `5000`, `Int.max`, `-1`, `96`, `dataPort=0`, `controlPort=1`, output replacement, real `0.0`, `1.0`, `96.0`, `5000.0`, `5000.5`, bool/string rejection verified. Original finding is no longer open. Evidence: `/tmp/opencode/task-050-rework2-focused.log`, `/tmp/opencode/task-050-rework2-full-clean.log`, `/tmp/opencode/task-050-rework2-scratch.log`.

## Regressions

From `qa/REGRESSION.md`: **checked-in regression list passes** — full `PlayTwoTests` **174/0**; `RTSPTransportSessionTests` **14/0**; `R1` simulator build **BUILD SUCCEEDED**; no test removed/skipped; no existing regression broken. **R2 high-water 170 → 174; overall TASK-050 baseline 160 → 174.** Rework attempt 1 evidence was **170/0** with 10 `RTSPTransportSessionTests`; rework attempt 2 adds four strict integer type regressions and raises checked-in suite to **14/0**. `R34` rendered + type-96 transport checks; **R35 strict integer type checks PASS; original finding 1 resolved**. `git diff HEAD --check` clean.

**Regression list extras checked:** `RTSPRouteTests` ekey `SETUP` 501 + router diff; `RTSPResponseTests`, `RTSPRequestTests`, `FairPlayTests`, `FairPlayFieldTests` inside full bundle; Content-Length / rendered extra headers / empty body / existing callers inside full bundle + independent QA scratch; `R5` no skips. No extra regression rows are invented; all currently checked-in regressions through `R35` inside full bundle are covered, with `R1`, `R2`, `R3`, `R4`, `R5` list commands and `R2` full bundle run. Full bundle satisfies `R2`. `R1` command `xcodebuild build -scheme PlayTwo -sdk iphonesimulator` exit0 `** BUILD SUCCEEDED **`, `ok`, app bundle, log `/tmp/opencode/task-050-rework2-r1-build.log`. No printing. Pre-existing `docs`, `project.yml`, `src/FairPlayC`, `PlayFairSession`, `FairPlaySetup`, router, HAP, FairPlay, scripts, manifests, lockfiles, other projects untouched. No commit.

**Scope checks:** current task adds `src/RTSP/RTSPTransportSession.swift`, `test/RTSPTransportSessionTests.swift`; modifies `src/RTSP/RTSPResponse.swift` only; protected diffs listed above are empty. `RTSPResponse.response` optional `headers` defaults `[:]`, existing callers preserved; rendered extra headers sorted + CRLF; `Content-Length` remains body byte count. Backlog lifecycle `TASK-050` attempts `2`, in-progress in current checkout; QA did not edit backlog. Developer `journal/<role>.md` pre-existing; QA in rework attempt 2 edits only this report, `qa/REGRESSION.md`, `journal/<role>.md`; QA reads/runs existing `qa/scratch-task-050-verify.swift`; QA did not edit `src/`, `app/`, `test/`, manifests, lockfiles, `project.yml`, `docs/`, scripts, or another project. Pre-existing unrelated untracked `qa/scratch-*`, `src/FairPlayC/v2-source-notice.md`, other workspace files untouched. Nothing deleted.

## Unverifiable on this host

Nothing in TASK-050 scope remains unverified: verification used the approved Mac Xcode bridge + iPhone 14 iOS 16.2 simulator; this Linux host itself has no Swift/XCTest. Real Apple TV / real sender / real-device acceptance, Content-Type protocol negotiation, numeric port range policy, and router wiring are not claimed; router wiring remains **TASK-051**. Real-device tests are outside this task, not silently passed. No key printing or key material inspection.

## Verdict

**Verdict:** PASS

All 4 criteria have evidence; no open findings. Original attempt-1 MAJOR finding 1 is **resolved** in rework attempt 2. `integer(_:)` enforces strict integer plist type for `type`, `dataPort`, `controlPort`, rejecting `CFBoolean`, non-`CFNumber`, floating `CFNumber`, integer-valued reals, bools, strings, arrays/dicts; integers including `0`, `1`, `96`, `5000`, `-1`, `Int.max` are accepted where integer type permits; `Int` conversion remains required. `RTSPTransportSessionTests` **14/0**; full `PlayTwoTests` **174/0**; independent QA checks pass; no regressions. Content-Length, Content-Type, rendered response, binary-plist echo, invalid body, provider, no-extra-fields, no-key-printing, Content-Length correctness, Content-Type honesty, router-still-501 scope verified. Content-Type is absent and not invented; it is not required. Router unchanged; no wiring requested. Regression `R2` high-water **174**; `R34` + `R35` PASS.

**Next:** return verdict `PASS`; no rework. BA/G4 reads this report and diff.
