---
id: TASK-047-review
task: TASK-047
feature: FEAT-012
verdict: PASS
date: 2026-12-08
attempt: 3
---

# Review — TASK-047 Build the `_hap._tcp` TXT record with setup hash

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given `AA:BB:CC:DD:EE:FF`, `setupID == "PLAY"`, `sh` is base64 of SHA-512(`setupID + deviceID`) UTF-8 first four bytes and equals `ntbrEA==`. | PASS | `src/AirPlay/HAPTXTRecord.swift:14`, `:50-55`; `test/HAPTXTRecordTests.swift:12-19` `testSetupHashKnownAnswer`. `/tmp/opencode/task-047-qa-test.log:398`, `:405-406` matching `Test Suite 'HAPTXTRecordTests' passed` + `Executed 5 tests, with 0 failures`. Independent `/tmp/opencode/task-047-real-hap-check.log` `PASS KAT sh ntbrEA==`. |
| 2 | Valid id → dictionary has exactly nine non-empty keys `id`, `md`, `pv`, `c#`, `s#`, `ff`, `ci`, `sf`, `sh`; `ci == "34"`; `sf == "0"` paired / `"1"` unpaired. | PASS | `src/AirPlay/HAPTXTRecord.swift:16-33`, `:60-70`. Pinned `md=AudioAccessory1,1`, `pv=1.1`, `c#=1`, `s#=1`, `ff=0`, `id=deviceID`, `sh`; corrected `sf`. `test/HAPTXTRecordTests.swift:25-51`, `:53-64`. Independent Swift scratch `20261208T015912Z-run.log` `PASS exactly nine keys`, `PASS all values non-empty`, `PASS ci`, `PASS sf paired 0`, `PASS sf unpaired 1`, `PASS sf default unpaired 1`, `PASS other values paired unpaired match`. |
| 3 | Invalid device id → `init?` returns `nil`; no record/dictionary is produced. | PASS | `src/AirPlay/HAPTXTRecord.swift:42-48` `guard DeviceIdentity.isValidDeviceID(deviceID) else { return nil }`. Canonical validation `src/AirPlay/DeviceIdentity.swift:56-81`: six `AA:BB`-style groups, two ASCII `0-9`/`A-F`, canonical uppercase only. `test/HAPTXTRecordTests.swift:67-99`. Checked-in invalid cases plus independent checks: empty, whitespace, short/long groups/octets, non-hex, lowercase, wrong separators, empty middle, leading/trailing space, Unicode fullwidth; `paired` true/false. Log `20261208T015912Z-run.log`. |
| 4 | `HAPTXTRecordTests` passes inside the full `PlayTwoTests` bundle; test count stays 153; no regression. | PASS | Command below, exit 0. `/tmp/opencode/task-047-qa-test.log:405-406`, `:613`, `:623`; `20261208T014423Z-test.log:407-408`, `:615`, `:623` matching `Executed 153 tests, with 0 failures`, `** TEST SUCCEEDED **`. `HAPTXTRecordTests` 5/0. Full bundle 153/0. |

## What I ran

```sh
xcodebuild -version                                      # exit 0; harmless `devicectl` warning on Xcode 14.2
rsync -a <project> <build-host>:<build-dir>/                              # exit 0
xcodegen generate  # exit 0

set -o pipefail
xcodebuild test -scheme PlayTwo \
  'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
  | tee /tmp/opencode/task-047-qa-test.log                        # exit 0

grep -E "Test Suite 'HAPTXTRecordTests' (passed|failed)" /tmp/opencode/task-047-qa-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-047-qa-test.log | tail -n 1
grep -cE "Test Case '.*' failed" /tmp/opencode/task-047-qa-test.log    # 0
git diff --check                                                        # exit 0
grep -rnE 'XCTSkip|\.skip' play-two/test || echo 'no skips'             # no skips
```

Matching output, `/tmp/opencode/task-047-qa-test.log`:

```text
Test Suite 'HAPTXTRecordTests' passed at 2026-12-08 03:50:46.785.
    Executed 5 tests, with 0 failures (0 unexpected) in 0.007 (0.009) seconds
Test Suite 'All tests' passed at 2026-12-08 03:57:58.421.
    Executed 153 tests, with 0 failures (0 unexpected) in 788.843 (788.936) seconds
** TEST SUCCEEDED **
```

Independent checks, no secret/key output:

```sh
python3 - <<'PY'
import base64, hashlib

def setup_hash(setup_id, device_id):
    digest = hashlib.sha512((setup_id + device_id).encode('utf-8')).digest()
    return base64.b64encode(digest[:4]).decode('ascii')

checks = [
    ('KAT sh ntbrEA==', setup_hash('PLAY', 'AA:BB:CC:DD:EE:FF') == 'ntbrEA=='),
    ('Real-HAP HAP-python vector', setup_hash('abc', '00:00:00:00:00:00') == '+KjpzQ=='),
]
for name, passed in checks:
    print(('PASS' if passed else 'FAIL') + ' ' + name)
raise SystemExit(0 if all(passed for _, passed in checks) else 1)
PY
# exit 0
# PASS KAT sh ntbrEA==
# PASS Real-HAP HAP-python vector
```

Evidence `/tmp/opencode/task-047-real-hap-check.log`, `/tmp/opencode/task-047-qa-test.log`. **Real-HAP source checks:** Apple HomeKitADK `HAPAccessorySetupGetSetupHash` concatenates `setupID` then `deviceID`, SHA-512, truncates first four bytes, base64; `HAPIPServiceDiscovery.c` lists the same nine `_hap._tcp` keys; independently verified HAP-python `_setup_hash`, `_get_advert_data`, `sf` paired `"0"` / unpaired `"1"`, known vector `+KjpzQ==`, and HAP-python `sh == "+KjpzQ=="` test expectation. Known-answer + real-HAP checks log `/tmp/opencode/task-047-real-hap-check.log`; web sources inspected: Apple HomeKitADK `HAP/HAPAccessorySetup.c`, `HAP/HAPIPServiceDiscovery.c`, HAP-python `pyhap/accessory_driver.py`, `tests/test_accessory_driver.py`. `ci == "34"` checked against task contract; no out-of-scope `ci` re-open.

**Independent Swift check** (QA-owned `qa/scratch-task-047-verify.swift`, scratch copy `main.swift`, actual `HAPTXTRecord`, `DeviceIdentity`, `AirPlayTXTRecord`; check names + booleans only). It checks `PLAY`, `ntbrEA==`, determinism, nine keys/non-empty, pinned values, `sf`, `ci`, `id`, invalid ids, default `paired`, `_airplay` `sf` unchanged; output `INDEPENDENT_CHECK_FAILURE_COUNT=0`, `ALL_INDEPENDENT_CHECKS_PASSED`. Log `20261208T015912Z-run.log`. Initial scratch attempts had harness-only path/top-level-name issues; corrected scratch passed; no product check failed.

Re-run scratch (after `sync`, generated `.xcodeproj` not needed):

```sh
# local QA helper: play-two/qa/scratch-task-047-verify.swift
rsync -a <project> <build-host>:<build-dir>/
mkdir -p /tmp/task-047-verify-src && cp qa/scratch-task-047-verify.swift /tmp/task-047-verify-src/main.swift && swiftc -o /tmp/task-047-verify -framework Network src/AirPlay/HAPTXTRecord.swift src/AirPlay/DeviceIdentity.swift src/AirPlay/AirPlayTXTRecord.swift /tmp/task-047-verify-src/main.swift && /tmp/task-047-verify
```

Environment: approved Mac bridge, macOS 12.7.6, Xcode 14.2 (14C18), iPhone 14 / iOS 16.2 Simulator, iOS 15.0 deployment target; not arm64 device. Linux itself cannot run Swift/XCTest/Xcode; approved Mac verification used.

## Findings

No BLOCKER / MAJOR / MINOR findings. Corrected attempt addresses `sf` polarity only: production `sf = paired ? "0" : "1"` (`src/AirPlay/HAPTXTRecord.swift:69`); checked-in test `testSFTracksPaired` and pinned `sf` assertion corrected; paired `"0"`, unpaired/default `"1"`. Other `sf` verified unaffected `_airplay._tcp`. No test removed/skipped/weakened; no test-count reduction. No key, private material, pairing secret, or TXT payload printing in production/test; QA scratch prints check names + booleans + failure count only.

Scope: corrected rework recorded in `journal/<role>.md` TASK-047 attempt 3 says only `sf` + test expectation(s) + comment changed; no other production logic. Final production `src/AirPlay/HAPTXTRecord.swift`, checked-in `test/HAPTXTRecordTests.swift`, `journal/<role>.md`, plus QA `qa/reports/TASK-047-review.md`, `qa/REGRESSION.md`, `journal/<role>.md`, `qa/scratch-task-047-verify.swift`. No `src/`, `app/`, `test/`, manifest, `project.yml`, `docs/`, `backlog/`, or other-project edits by QA. Task forbids `src/Net/`, `src/RTSP/`, `docs/`, `project.yml`, other journals; none touched. Pre-existing unrelated worktree changes untouched; nothing deleted; no commit.

## Regressions

Full `PlayTwoTests` bundle: **153/0**. Regression list run per `qa-regression`; no regression failures; no skipped tests. `AirPlayTXTRecordTests` `_airplay` checks in full bundle passed. `R2` high-water updated to **153**; **TASK-047** added; baseline/test count **153**; test count stays 153; no existing test removed or skipped. Current checkout arithmetic reconciles repo prior TASK-049 baseline **148** + TASK-047's five `HAPTXTRecordTests` = **153**. `git diff HEAD --check` clean. Regression log `/tmp/opencode/task-047-qa-test.log`, archive `20261208T014423Z-test.log`.

## Unverifiable on this host

None for TASK-047 acceptance; verification ran on approved Mac. Not checked / out of scope for this task: real `_hap._tcp` network publication (TASK-048), Home app / Apple TV pairing, real device `sf` acceptance, human observation, physical iPhone, real sender. Linux itself cannot run Swift/XCTest/Xcode; no Mac-only criterion step was skipped. Mac check reports harmless `devicectl`, `SO_NECP_LISTENUUID`, scene/config, tested `Address already in use`, disk-space diagnostics; no XCTest failures. No key or plaintext material recorded. No credentials or keys printed.

## Verdict

`PASS` — all 4 criteria independently verified, corrected `sf` polarity confirmed, full bundle 153/0, regression + scope checks clean, no findings.

**Next:** BA G4; no developer rework required. Commit only after BA reads report + diff.
