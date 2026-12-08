---
id: TASK-048-review
task: TASK-048
feature: FEAT-012
verdict: PASS   # PASS | FAIL | BLOCKED
date: 2026-12-08
attempt: 1
---

# Review — TASK-048 Publish `_hap._tcp` alongside `_airplay._tcp`

Independent verification of attempt 1. I read `backlog/tasks/TASK-048-publish-hap-service.md`,
`qa/TEST-PLAN.md`, `qa/REGRESSION.md`, `docs/STACK.md`, `docs/PROCESS.md`, the
developer report/log in `journal/<role>.md`, the implementation, and the tests. I
did not trust the developer's claims; I inspected `git diff`, `git status`,
`git diff HEAD --check`, `git diff --check`, source, generated `Info.plist`, and
matching test output. I ran the full bundle on the approved Mac in a clean
check → sync → XcodeGen → clean → test cycle, then iPhone 14 reset + one retry.

Full retry: **160 tests, 0 failures**; `** TEST SUCCEEDED **`;
`ATTEMPT2_TEST_EXIT=0`. Baseline **153** + **7** newly added tests = **160**:
`HAPServicePublisherTests` +4, `ServiceAdvertiserTests` +3. No test was removed
or skipped. `ServiceAdvertiserTests` **7/0**; `HAPServicePublisherTests` **4/0**.
R1 also rebuilt `PlayTwo` for `iphonesimulator`. No key, secret, TXT payload
secret, pairing material, or printed key output was recorded; no test prints key
material. The only observed diagnostics in successful output were harmless
`nw_listener_socket_inbox_create_socket setsockopt SO_NECP_LISTENUUID failed`,
scene-configuration notices, tested address-in-use checks, and `DVTPortal`
session-expired provisioning diagnostics; `** TEST SUCCEEDED **` and exit 0
control the verdict.

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given a spy publisher, when `start()` runs, then exactly one `_hap._tcp` registration is recorded with the listener's port, the advertised name and the HAP TXT dictionary. | PASS | `src/Net/ServiceAdvertiser.swift:22-25` `hapServiceType = "_hap._tcp"`; `:113-165` `start()`. `_airplay._tcp` (`serviceType = "_airplay._tcp"`, `:22`) and `_hap._tcp` share `name`, `port`, and one `ReceiverListener`. `_airplay._tcp` listener `:140-156`; `_hap._tcp` `hapPublisher.publish(type:name:port:txtRecord:)` `:158-165`. `port.rawValue` `:163`; `name` `:162`; `txtRecord: hapRecord.dictionary` `:164`; `HAPTXTRecord(deviceID:paired:)` `:132-138`. `HAPTXTRecord.dictionary` `src/AirPlay/HAPTXTRecord.swift:58-71` has exactly `id`, `md`, `pv`, `c#`, `s#`, `ff`, `ci`, `sf`, `sh`; `ci == "34"`; `sf == paired ? "0" : "1"` (`sf` `"0"` paired, `"1"` unpaired); `_airplay` `sf` unchanged `src/AirPlay/AirPlayTXTRecord.swift`. `paired` read once `src/Net/ServiceAdvertiser.swift:124`. `FoundationHAPServicePublisher` type/name/port/TXT `src/Net/HAPServicePublisher.swift:57-70`; UTF-8 `[String: Data]` `NetService.data(fromTXTRecord:)` + `setTXTRecord` `:69-76`; `service.publish()` `:43-47`. No second `NWListener`: only `ReceiverListener.swift:75-87` constructs `NWListener`, attaches `service`, starts it; `HAPServicePublisher` uses `NetService`, not `.listenForConnections`, no socket. Checked-in `test/ServiceAdvertiserTests.swift:156-194` `testStartPublishesOneHAPServiceWithListenerPortNameAndHAPTXTDictionary`: exactly one `_hap._tcp`; `type == "_hap._tcp"`; `name == advertisedName`; `port == listenerPort.rawValue`; `txtRecord == HAPTXTRecord(...).dictionary`; no duplicate; `_airplay._tcp` + `name` + port + advertiser `port`; `_hap._tcp`. `test/HAPServicePublisherTests.swift:13-61` Foundation `NetService` type/name/port/TXT; UTF-8 round-trip of every key + value; dictionary flows through unchanged. `test/HAPTXTRecordTests.swift` `testSFTracksPaired`. Matching output `/tmp/opencode/task-048-qa-flake-retry.log:314`, `:316`, `:318`, `:320`, `:321`, `:322`, `:503`, `:506`, `:509`, `:512`, `:516`. `ServiceAdvertiserTests testStartPublishesOneHAPServiceWithListenerPortNameAndHAPTXTDictionary passed`. Log excerpt `/tmp/opencode/task-048-qa-flake-retry.log`: `Test Case '-[PlayTwoTests.ServiceAdvertiserTests testStartPublishesOneHAPServiceWithListenerPortNameAndHAPTXTDictionary]' passed (0.004 seconds).` `Test Suite 'ServiceAdvertiserTests' passed ... Executed 7 tests, with 0 failures`. `Test Suite 'HAPServicePublisherTests' passed ... Executed 4 tests, with 0 failures`. |
| 2 | When `stop()` runs, then the HAP registration is withdrawn and the existing `_airplay._tcp` lifecycle still reports `.stopped`. | PASS | `src/Net/ServiceAdvertiser.swift:173-176` `stop()` calls `hapPublisher.withdraw()` then `listener?.stop()`. `FoundationHAPServicePublisher.withdraw()` `src/Net/HAPServicePublisher.swift:50-53` calls `service?.stop()` + `service = nil`; safe repeated idle calls checked `test/HAPServicePublisherTests.swift:63-67`. `ReceiverListener.stop()` `src/Net/ReceiverListener.swift:99-103` cancels listener; `.cancelled` → `.stopped` `src/Net/ServiceAdvertiser.swift:205-207`; listener cleared; `.stopped` still reported. `_airplay._tcp` registration on existing listener stopped; `_airplay._tcp` lifecycle unchanged. Checked-in `test/ServiceAdvertiserTests.swift:197-226` `testStopWithdrawsHAPServiceAndAirPlayStillReportsStopped`: `_hap._tcp` registered; `stop()`; `withdrawnCount == 1`; `.stopped`; `_airplay._tcp`. Matching output `/tmp/opencode/task-048-qa-flake-retry.log:515`, `:516`. Log excerpt `/tmp/opencode/task-048-qa-flake-retry.log`: `Test Case '-[PlayTwoTests.ServiceAdvertiserTests testStopWithdrawsHAPServiceAndAirPlayStillReportsStopped]' passed (0.004 seconds).` `Test Suite 'ServiceAdvertiserTests' passed ... Executed 7 tests, with 0 failures`. |
| 3 | `grep -c '_hap._tcp' play-two/project.yml` returns at least `1`, and `grep -c 'packages:' play-two/project.yml` returns `0`. | PASS | `project.yml:39-41` `NSBonjourServices` lists `_airplay._tcp` + `_hap._tcp`. `_hap._tcp` project type listed. No `packages:`. `hap_count=1`, `packages_count=0`, `airplay_present=1`. Checked-in `test/ServiceAdvertiserTests.swift:228-240` `testProjectDeclaresHAPBonjourServiceAndNoPackages`. Matching output `/tmp/opencode/task-048-qa-flake-retry.log:503`. Log excerpt `/tmp/opencode/task-048-qa-flake-retry.log`: `Test Case '-[PlayTwoTests.ServiceAdvertiserTests testProjectDeclaresHAPBonjourServiceAndNoPackages]' passed (0.002 seconds).` Mac generated `src/Info.plist` `NSBonjourServices` `[0 => _airplay._tcp, 1 => _hap._tcp]`; generated project/plists remain ignored + uncommitted. Commands + outputs in **What I ran**. |
| 4 | `ServiceAdvertiserTests` and `HAPServicePublisherTests` pass inside the full bundle. | PASS | Full `PlayTwoTests` run, not targeted-only. `/tmp/opencode/task-048-qa-flake-retry.log:321-322`, `:516-517`, `:550-560`. `20261208T031359Z-test.log:552`, `:562`. Log excerpt `/tmp/opencode/task-048-qa-flake-retry.log`: `Test Suite 'ServiceAdvertiserTests' passed at 2026-12-08 05:27:22.558. Executed 7 tests, with 0 failures ...` `Test Suite 'HAPServicePublisherTests' passed at 2026-12-08 05:20:07.480. Executed 4 tests, with 0 failures ...` `Test Suite 'All tests' passed ... Executed 160 tests, with 0 failures (0 unexpected) in 789.243 (789.344) seconds` `** TEST SUCCEEDED **`. `ATTEMPT2_TEST_EXIT=0`. Failed-case grep count `0`. |

## What I ran

From workspace root. Full test destination is the only simulator available on
the approved Mac: `platform=iOS Simulator,name=iPhone 14,OS=16.2` (not
`iPhone 16e` / iOS 26.5).

```sh
xcodebuild -version                                      # exit 0; Xcode 14.2; harmless devicectl warning
rsync -a <project> <build-host>:<build-dir>/                              # exit 0
xcodegen generate  # exit 0
xcodebuild clean -project PlayTwo.xcodeproj -scheme PlayTwo  # exit 0; CLEAN SUCCEEDED
plutil -p src/Info.plist | sed -n "/NSBonjourServices/,/]/p"  # _airplay._tcp + _hap._tcp

# Attempt 1 output streaming was cut client-side before completion; no verdict.
# Kill only the xcodebuild process this verification started; reset iPhone 14; one retry.
xcrun simctl shutdown "iPhone 14" 2>/dev/null; xcrun simctl boot "iPhone 14" 2>/dev/null || true; xcrun simctl bootstatus "iPhone 14" -b  # exit 0
xcrun simctl bootstatus "iPhone 14" -b       # Finished

set -o pipefail
xcodebuild test -scheme PlayTwo \
  'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
  | tee /tmp/opencode/task-048-qa-flake-retry.log                 # ATTEMPT2_TEST_EXIT=0
# Matching output in /tmp/opencode/task-048-qa-flake-retry.log:
#   Test Suite 'ServiceAdvertiserTests' passed ... Executed 7 tests, with 0 failures
#   Test Suite 'HAPServicePublisherTests' passed ... Executed 4 tests, with 0 failures
#   Executed 160 tests, with 0 failures (0 unexpected) in 789.243 (789.344) seconds
#   ** TEST SUCCEEDED **
grep -E "Test Suite '(ServiceAdvertiserTests|HAPServicePublisherTests)' (passed|failed)" /tmp/opencode/task-048-qa-flake-retry.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-048-qa-flake-retry.log | tail -n 1
grep -cE "Test Case '.*' failed" /tmp/opencode/task-048-qa-flake-retry.log    # 0

# Criterion 3 / contract + scope
grep -c '_hap._tcp' play-two/project.yml                          # 1
grep -c 'packages:' play-two/project.yml                          # 0 (grep exit 1 means no match; output count 0)
grep -c '_airplay._tcp' play-two/project.yml                      # 1
grep -nE 'XCTSkip|\.skip' play-two/test || echo 'no skips'       # no skips
grep -n 'iOS: "15.0"' play-two/project.yml                        # found
grep -A1 '^schemes:' play-two/project.yml                         # PlayTwo:
grep -c 'DEVELOPMENT_TEAM' play-two/project.yml                   # 0
git check-ignore -v play-two/src/Info.plist play-two/test/Info.plist  # both ignored

# Regression spot checks from full log + static scans
grep -c 'HAPServerTests .* passed (' /tmp/opencode/task-048-qa-flake-retry.log      # 10
grep -c 'ReceiverListenerTests .* passed (' /tmp/opencode/task-048-qa-flake-retry.log  # 4
grep -c 'AirPlayTXTRecordTests .* passed (' /tmp/opencode/task-048-qa-flake-retry.log  # 8
grep -rn 'AirPlayReceiver' play-two/project.yml play-two/src play-two/test || echo no-AirPlayReceiver  # no-AirPlayReceiver

xcodebuild build -scheme PlayTwo -sdk iphonesimulator      # R1 exit 0; BUILD SUCCEEDED

# Source + scope checks
git diff HEAD --name-only
git diff HEAD --check                                             # DIFF_CHECK exit 0
git diff --check                                                  # DIFF_CHECK exit 0
git status -uall
```

Matching output, `/tmp/opencode/task-048-qa-flake-retry.log`:

```text
Test Suite 'HAPServicePublisherTests' passed at 2026-12-08 05:20:07.480.
     Executed 4 tests, with 0 failures (0 unexpected) in 0.005 (0.007) seconds
...
Test Case '-[PlayTwoTests.ServiceAdvertiserTests testProjectDeclaresHAPBonjourServiceAndNoPackages]' passed (0.002 seconds).
Test Case '-[PlayTwoTests.ServiceAdvertiserTests testStartPublishesOneHAPServiceWithListenerPortNameAndHAPTXTDictionary]' passed (0.004 seconds).
Test Case '-[PlayTwoTests.ServiceAdvertiserTests testStopWithdrawsHAPServiceAndAirPlayStillReportsStopped]' passed (0.004 seconds).
Test Suite 'ServiceAdvertiserTests' passed at 2026-12-08 05:27:22.558.
     Executed 7 tests, with 0 failures (0 unexpected) in 0.023 (0.026) seconds
...
Test Suite 'All tests' passed at 2026-12-08 05:27:22.582.
     Executed 160 tests, with 0 failures (0 unexpected) in 789.243 (789.344) seconds
** TEST SUCCEEDED **
```

Archive log: `20261208T031359Z-test.log`. Build log:
`20261208T033026Z-build.log`. Check log:
`20261208T030217Z-check.log`. Sync log:
`20261208T030229Z-sync.log`. XcodeGen log:
`20261208T030233Z-run.log`. Clean log:
`20261208T030239Z-run.log`. No credentials or protected key
material printed; no secret values in output excerpts.

## Findings

No BLOCKER / MAJOR / MINOR findings. No criterion is unmet; no regression
failed; scope respected. Observed successful-run diagnostics (`SO_NECP_LISTENUUID`,
scene configuration, tested address-in-use, harmless `DVTPortal` session-expired
provisioning messages) did not affect `** TEST SUCCEEDED **` + exit 0. The first
stream-cut incomplete run is not counted as a test failure or a passing attempt;
the reset + single retry passed.

## Regressions

From `qa/REGRESSION.md`, full list run where covered by `PlayTwoTests`; spot-run
R1 build + cheap static checks + R4/R8 counts. **R2 high-water 153 → 160**;
**R33 added** for `_hap._tcp`. `ServiceAdvertiserTests` 7/0;
`HAPServicePublisherTests` 4/0; `HAPTXTRecordTests` 5/0; `AirPlayTXTRecordTests`
8/0; `HAPServerTests` 10/0; `ReceiverListenerTests` 4/0; `_airplay` checks
unchanged. **R2 pass**, **R1 pass**, **R3 pass**, **R4 pass**, **R5 pass**,
**R7 pass**, **R8 pass**; R33 pass. Full **160/0**; `** TEST SUCCEEDED **`.
No test removed/skipped/weakened; no printing added. No regression is `BLOCKED`
or `FAIL`; no new flake observed in the successful reset + retry. No key
printing checks added or triggered; source scans + diff scans clean.

## Scope checks

Allowed task files:
- `src/Net/ServiceAdvertiser.swift`
- `src/Net/HAPServicePublisher.swift` (new)
- `test/ServiceAdvertiserTests.swift`
- `test/HAPServicePublisherTests.swift` (new)
- `project.yml`
- `journal/<role>.md` (developer log, permitted)

QA-owned changes in this verification:
- `qa/reports/TASK-048-review.md`
- `qa/REGRESSION.md`
- `journal/<role>.md`
- QA scratch, if any, inside `qa/` (none added for TASK-048)

Backlog `backlog/tasks/TASK-048-publish-hap-service.md` status/attempt changes
were already present (`in-review`, attempt 1); QA did not edit backlog. No
formatting sprees. No commits. Nothing deleted. No `docs/`, `src/RTSP/`,
`src/HAP/`, `src/FairPlayC/`, `app/`, `lib/`, `test/` outside the two test
additions, manifest, lockfile, other-project, or other-journal QA edits. No
forbidden production change; no `_hap._tcp` change in `src/RTSP`, `src/HAP`, or
`src/FairPlayC`. No generated `.xcodeproj`, `src/Info.plist`, `test/Info.plist`,
build output, or Mac scratch artifacts committed. No key material, secrets, or
printed key output.

Pre-existing unrelated untracked workspace items observed and left untouched,
including `play-two/qa/scratch-*`, `play-two/src/FairPlayC/v2-source-notice.md`,
and pre-existing journal history; this verification did not create or remove
them. Developer journal reports pre-existing local modifications at its start;
forbidden-path checks show no tracked `src/RTSP`, `src/HAP`, `src/FairPlayC`,
`docs`, or other production/test changes outside TASK-048 allowed files. We
cannot attribute untracked pre-existing files by `git diff`; none was edited.

## Unverifiable on this host

- Real Apple TV / iPhone 6s `_hap._tcp` discovery, name collision auto-rename,
  real mDNS observation, actual bound-port discovery for `.any`, Home pairing,
  real-device `sf`, S2, S3, Apple TV session, real sender, audio, or human
  observation. Simulator does not prove local-network permission. Per task,
  real-device `_hap._tcp` + pairing checks are human-only, not claimed.
- Concrete `NetService` registration on the app's run loop was implemented but
  no real-device registration or live `dns-sd` check by this verification;
  checked-in no-run-loop `NetService` data/type checks + full unit suite passed.
  No claim of actual Apple TV acceptance.
- Linux itself has no Swift/XCTest/Xcode; verification used the approved Mac
  bridge the build bridge, Xcode 14.2, iPhone 14 iOS 16.2 simulator,
  macOS 12.7.6. No new Mac installation, credential, Apple login, `docs`, or
  toolchain step was performed. Harmless `devicectl`, `DVTPortal`, `SO_NECP_LISTENUUID`
  diagnostics in a `TEST SUCCEEDED` run are not acceptance-criteria failures.

## Verdict

**Verdict:** PASS

PASS because all four acceptance criteria have independent checked-in test
evidence + source evidence + matching full-suite output; actual `_hap._tcp`
string/type; no second `NWListener`; Foundation `NetService` TXT uses UTF-8
`Data` + `NetService.data(fromTXTRecord:)`; `setTXTRecord`; `publish()`;
`stop()` withdrawal; port/name/TXT; `_hap._tcp` `sf` `"0"` paired / `"1"`
unpaired; `_airplay` `sf` + lifecycle unchanged; `NSBonjourServices`; no
`packages:`; no forbidden developer changes; no key printing; no test removed
or skipped; full clean + reset retry **160/0**; regression list green; R2
153 → 160; R33 added; `git diff HEAD --check` + `git diff --check` clean.

**Next:** BA can read this report and dispatch any G4 review; no developer
rework. Real-device `_hap._tcp` + Apple TV / Home pairing checks remain
human-only observations, not unmet agent-verifiable TASK-048 criteria.
