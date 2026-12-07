---
id: TASK-044-review
task: TASK-044
feature: FEAT-012
verdict: PASS
date: 2026-12-07
attempt: 1
---

# Review — TASK-044 Derive HAP control-channel keys with HKDF-SHA512

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given the pinned shared secret, when `HAPSecureChannel.deriveControlKeys(sharedSecret:)` runs, then `writeKey` and `readKey` equal the corrected known-answer values. | PASS | `play-two/src/HAP/HAPSecureChannel.swift:16-48` derives both keys with `CryptoKit.HKDF<SHA512>`, salt UTF-8 `Control-Salt`, info UTF-8 `Control-Write-Encryption-Key` / `Control-Read-Encryption-Key`, `outputByteCount == 32`. `play-two/test/HAPSecureChannelTests.swift:10-21` `testDerivesWriteAndReadKeysUsingHAPHKDFParameters` pins the PM-corrected input/output known-answer vector (no key bytes repeated here); it passed. Clean run `Test Suite 'HAPSecureChannelTests' passed ... Executed 2 tests, with 0 failures`, `/tmp/opencode/task-044-qa-test.log:1050-1051`, archive `20261207T190127Z-test.log`. Independently verified on this host with a pure-Python HMAC-SHA512 HKDF-SHA512 implementation and OpenSSL 3 `kdf ... HKDF`, salt `Control-Salt`, both directional infos, 32-byte output; both outputs match the pinned test vector. KAT byte contents are intentionally not reproduced in this report. The corrected pinned KAT, not a re-derivation through the same CryptoKit API, is checked in XCTest. |
| 2 | Given a different shared secret, when keys are derived, then both keys differ from the known-answer `writeKey` / `readKey`. | PASS | `play-two/test/HAPSecureChannelTests.swift:26-35` `testDifferentSharedSecretDerivesDifferentKeys` changes the final shared-secret byte and asserts both outputs differ from the original KAT; passed. Independent pure-Python check with a one-bit-different secret also confirmed both outputs change. Clean run `HAPSecureChannelTests` 2/0; full bundle 135/0. |
| 3 | Given a completed pair-verify, `session.controlKeys` holds derived write/read keys, `session.key` is `controlKeys.writeKey`, not `clientT.prefix(32)`; `sharedSecret` + `controlKeys` are derived after proof verification; `session.key = controlKeys.writeKey`. | PASS | `play-two/src/HAP/HAPPairVerify.swift:93-122`: `verify` first checks `SRP.sha512(expected) == clientT` (`:99`); only then constructs `Curve25519.KeyAgreement.PublicKey`, calls `ephemeral.sharedSecretFromKeyAgreement`, copies `secret`, calls `HAPSecureChannel.deriveControlKeys`, then assigns `proof`, `sharedSecret`, `controlKeys`, and `key = derivedControlKeys.writeKey`. `session.key` is the derived write key, not `clientT.prefix(32)`. `play-two/test/HAPPairVerifyTests.swift:39-69` `testRequestOneCarriesTheAccessoryKeyAndRequestTwoVerifies` completes request 1 + request 2 and asserts `session.key != nil`, `session.controlKeys != nil`, `session.key == controlKeys.writeKey`; passed. The old `XCTAssertEqual(session.key, Data(clientT.prefix(32)))` assertion is gone. `grep -rnE 'clientT\.prefix\(32\)|prefix\(32\)' play-two/src play-two/test` finds no production/test `clientT.prefix(32)`; scans hit only negative checks / historical comments / pre-existing historical reports, not active keying. `sharedSecret`, `controlKeys`, `key`, `proof`, `readKey`, `writeKey` source inspection confirms 32-byte outputs and no `clientT` slicing. |
| 4 | `HAPSecureChannelTests` and `HAPPairVerifyTests` pass inside the full bundle. | PASS | `HAPSecureChannelTests` 2/0: `/tmp/opencode/task-044-qa-test.log:1050-1051`. `HAPPairVerifyTests` 5/0: `/tmp/opencode/task-044-qa-test.log:1030-1031`. Full `PlayTwoTests` bundle `Executed 135 tests, with 0 failures (0 unexpected)`, `** TEST SUCCEEDED **`, `TEST_EXIT=0`: `/tmp/opencode/task-044-qa-test.log:1265-1279`, `/tmp/opencode/task-044-qa-test.log`, archive `20261207T190127Z-test.log`. No test skipped; `grep -rnE 'XCTSkip|\.skip' play-two/test` → no matches; no test removed; one existing assertion replaced; `HAPSecureChannelTests` adds two tests; baseline 133 + 2 = 135. |

## What I ran

```sh
# Mac bridge pre-check — exit 0; Xcode 14.2 (14C18), macOS 12.7.6, iOS Simulator iPhone 14 / OS 16.2.
# `xcrun devicectl` prints an unavailable-tool warning on Xcode 14.2; `check` exits 0; not criterion-relevant.
xcodebuild -version
# log: 20261207T190028Z-check.log

# Clean verification cycle, run from workspace root.
rsync -a <project> <build-host>:<build-dir>/
# ok — log: 20261207T190100Z-sync.log
# exit 0

xcodegen generate
# Created project at .../play-two/PlayTwo.xcodeproj
# log: 20261207T190104Z-run.log
# exit 0

# Optional generated-build cleanup on the disposable Mac copy only.
xcodebuild clean -project PlayTwo.xcodeproj -scheme PlayTwo -derivedDataPath "play-two/build"
# ** CLEAN SUCCEEDED **
# log: 20261207T190120Z-run.log
# exit 0

set -o pipefail
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' 2>&1 | tee /tmp/opencode/task-044-qa-test.log
# ** TEST SUCCEEDED **
# Executed 135 tests, with 0 failures (0 unexpected)
# log: 20261207T190127Z-test.log
# TEST_EXIT=0

# Required TASK-044 greps, run against /tmp/opencode/task-044-qa-test.log.
grep -E "Test Suite '(HAPSecureChannelTests|HAPPairVerifyTests)' (passed|failed)" /tmp/opencode/task-044-qa-test.log
# Test Suite 'HAPPairVerifyTests' passed at 2026-12-07 21:06:46.739.
# Test Suite 'HAPSecureChannelTests' passed at 2026-12-07 21:06:46.777.
# exit 0

grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-044-qa-test.log | tail -1
# 	 Executed 135 tests, with 0 failures (0 unexpected) in 795.688 (795.773) seconds
# exit 0
```

Quoted log lines above are copied verbatim from the cited `/tmp/opencode/task-044-qa-test.log`; matching per-suite lines are at `:1030-1031`, `:1050-1051`, `:1265-1267`, `:1275`, `:1279`; `** TEST SUCCEEDED **` is at `/tmp/opencode/task-044-qa-test.log:1275`. No whole log is reproduced.

```sh
# Independent known-answer verification on this Linux host, reading only the
# pinned test vector; no key bytes printed. Run from workspace root.
python3 - <<'PYEOF'
import re,hmac,hashlib
from pathlib import Path
src=Path('play-two/test/HAPSecureChannelTests.swift').read_text()
start=src.index('testDerivesWriteAndReadKeysUsingHAPHKDFParameters')
end=src.index('// MARK: - Criterion 2', start)
vals=re.findall(r'hexData\("([0-9a-f]+)"\)', src[start:end])
assert len(vals)==3, len(vals)
secret=bytes.fromhex(vals[0]); expected_write=bytes.fromhex(vals[1]); expected_read=bytes.fromhex(vals[2])
def hkdf_sha512(ikm, salt, info, length):
    prk=hmac.new(salt,ikm,hashlib.sha512).digest()
    out=b''; t=b''; counter=1
    while len(out)<length:
        t=hmac.new(prk,t+info+bytes([counter]),hashlib.sha512).digest(); out+=t; counter+=1
    return out[:length]
salt=b'Control-Salt'
assert hkdf_sha512(secret,salt,b'Control-Write-Encryption-Key',32)==expected_write
assert hkdf_sha512(secret,salt,b'Control-Read-Encryption-Key',32)==expected_read
print('independent KAT match')
PYEOF
# independent KAT match; exit 0; key bytes not printed.

# OpenSSL 3.0.13 was separately run for both infos against the same pinned
# vector (OpenSSL `kdf -keylen 32 -kdfopt digest:SHA512 -kdfopt hexkey:...`
# `-kdfopt salt:Control-Salt -kdfopt info:... HKDF`); outputs match; key bytes
# not reproduced; exit 0. `...` denotes omitted key material in this report,
# not literal command placeholders in the actual verification run.
```

```sh
# Source + scope + no-logging + stale-wording scans; no key bytes printed.
grep -nE 'print\(|NSLog|os_log|Logger|debugPrint|dump\(' play-two/src/HAP/HAPSecureChannel.swift play-two/src/HAP/HAPPairVerify.swift || echo no-key-logging
# no match / no-key-logging; exit checked

grep -rnE 'XCTSkip|\.skip' play-two/test || echo no-skips
# no match / no-skips

grep -rnE 'clientT\.prefix\(32\)|prefix\(32\)' play-two/src play-two/test || echo no-clientT-prefix-32
# no active `clientT.prefix(32)`; historical/negative comment references inspected separately

grep -n 'sharedSecret' play-two/src/HAP/HAPPairVerify.swift
# derivation + storage only after proof + key-agreement guards

grep -n 'key = derivedControlKeys.writeKey' play-two/src/HAP/HAPPairVerify.swift
# `key = derivedControlKeys.writeKey`

git diff --check
# no output; exit 0
```

### Fail-closed path inspection + independent probe

- Source fail-closed: `play-two/src/HAP/HAPPairVerify.swift:99` returns `nil` when proof does not verify; `:104-106` wraps `Curve25519.KeyAgreement.PublicKey(rawRepresentation:)` and `sharedSecretFromKeyAgreement` in `try?` + `guard let`, returning `nil` when client public key construction or key agreement cannot produce a shared secret; `:108-122`, which set `proof`, `sharedSecret`, `controlKeys`, `key`, are reachable only after both guards. No newly armed state is set on either failure. `key`, `controlKeys`, `sharedSecret`, `proof` start unset / empty (`:48-56`, `:85`); invalid proof and invalid key agreement leave them unset. On an already-armed session, failed verify returns `nil` without changing previously armed fields; nothing new is armed. `HAPServer.pairVerifyResponse` returns `400 Bad Request` when `session.verify` returns `nil` (`play-two/src/HAP/HAPServer.swift:188-197`).
- Independent scratch probe compiled on the approved Mac against actual `HAPPairVerify.Session`, `HAPSecureChannel`, and `SRP` sources, printing booleans only. Log `20261207T191624Z-run.log`. Relevant matching output:
  - `B invalidProof resultNil=true`
  - `B invalidProof keyNil=true`
  - `B invalidProof proofEmpty=true`
  - `B invalidProof sharedSecretNil=true`
  - `B invalidProof controlKeysNil=true`
  - `C secondCallFails resultNil=true`
  - `C secondCallFails keyUnchanged=true`
  - `C secondCallFails proofUnchanged=true`
  - `C secondCallFails sharedSecretUnchanged=true`
  - `C secondCallFails controlKeysUnchanged=true`
  - `D invalidClientKey resultNil=true`
  - `D invalidClientKey keyNil=true`
  - `D invalidClientKey proofEmpty=true`
  - `D invalidClientKey sharedSecretNil=true`
  - `D invalidClientKey controlKeysNil=true`
- Source probe also checked `Curve25519.KeyAgreement` behaviour separately; on this CryptoKit, some 32-byte low-order points still return output (some all-zero) rather than throwing. The acceptance condition verified is fail-closed when key agreement *can't produce shared secret*, i.e. `PublicKey` construction fails / `sharedSecretFromKeyAgreement` throws; those paths return `nil`. No extra rejection (e.g. all-zero shared secret) was added because it is not in TASK-044.
- No key logging in `HAPSecureChannel` or `HAPPairVerify`: no `print`, `NSLog`, `os_log`, `Logger`, `debugPrint`, `dump`, or `EventLog` key output; no secret bytes in this report. Pinned known-answer test vectors live only in the required test source; runtime `key`, `controlKeys`, `sharedSecret`, `proof` are not printed. Production keys are opaque `Data`; `symmetricKeyData` copies bytes only into `Data`, it does not expose or log them (`play-two/src/HAP/HAPSecureChannel.swift:51-53`).

## Findings

Ordered by severity. **Findings: none.**

1. None. No BLOCKER / MAJOR / MINOR finding. Currently-stale QA docs corrected in `qa/REGRESSION.md`; historical per-task reports / append-only journal entries are accurate at their verification time, with stale key-arming wording superseded by TASK-044 rather than rewritten.

### Stale-wording scan classification

Scanned `qa/REGRESSION.md`, `qa/TEST-PLAN.md`, `qa/reports/*.md`, `journal/<role>.md`, production + test source for `clientT.prefix(32)`, `clientT.prefix`, `prefix(32)`, `T[0..<32]`, `Session.key armed (T[0..<32])`, `key = clientT.prefix(32)`, `key armed (T[0..<32])`, `existing key = clientT.prefix(32)`, stale KAT / `clientT.prefix` / `prefix(32)` / `T[0..<32]`, `133` high-water claims, stale `Session.key armed`, stale `key = ...`, stale `133` / `135` claims, and key-printing calls.

- **Currently stale:** none remaining. `R15`, `R28`, `R29`, `R2` in `qa/REGRESSION.md` corrected. `R2` high-water is **135** after TASK-044; previous 133 / 133 history retained; **R29** added once; no duplicate `R29`; `R28` / `R29` table rows are contiguous inside the same table; `R28` / `R29` boundaries and `R4` following blank line verified; table has 5 columns for both rows. `clientT.prefix(32)` / `prefix(32)` hits in current docs are negative checks (`no`, `removed`, `not`, `no-clientT-prefix-32`, `grep ... || echo`) or historical references, not active key arming. `full bundle 133/0` in `R28`'s last-result column records TASK-043 at verification time; current check says full bundle 135/0. `R28` historical last-result lines retain TASK-043's 133/0 evidence; current state is R2/R29 135/0.
- **Historical append-only:** `journal/<role>.md` TASK-043 line says `key = clientT.prefix(32)` unchanged *for TASK-043*; TASK-044 verdict appended here supersedes it. `qa/reports/TASK-019-review.md`, `qa/reports/TASK-043-review.md` historical verification evidence are accurate at TASK-019 / TASK-043 verification time; not rewritten. The scan's `qa/reports/TASK-019-review.md`, `qa/reports/TASK-043-review.md` `clientT.prefix(32)` match(es) are therefore historical, superseded by TASK-044. `qa/reports/TASK-019-review.md`, `qa/reports/TASK-043-review.md` were not edited; `journal/*` historical lines were not rewritten.
- **Source + test scan:** `clientT.prefix(32)` removed; `session.key == controlKeys.writeKey`; `session.key` is `controlKeys.writeKey`; no `clientT.prefix(32)` in `src/` or `test/`; no test skip; no key bytes logged; no production source/test edit by QA.

### Regression update made

- `qa/REGRESSION.md` **R2**: high-water mark **133 → 135**; TASK-044 adds `HAPSecureChannelTests` two tests, replaces one `HAPPairVerifyTests` assertion, adds no extra test; actual `Executed 135 tests, with 0 failures`; clean first attempt; no known simulator cascade, no reset/re-run needed. TASK-044 requested known simulator cascade recovery `reset iPhone 14, rerun once, report both`; **first attempt already passed**, so second run not triggered and no second result to report.
- `qa/REGRESSION.md` **R15**: corrected `Session.key armed (T[0..<32])` → `Session.key == controlKeys.writeKey`; `controlKeys`; `sharedSecret`; no `clientT.prefix(32)`; fail-closed + no key logging.
- `qa/REGRESSION.md` **R28**: removed stale `key = clientT.prefix(32)`; current `key = controlKeys.writeKey`; `controlKeys` fail-closed; full bundle 135/0; prior 133/0 evidence retained as TASK-043 history.
- `qa/REGRESSION.md` **R29**: added TASK-044 `deriveControlKeys` HKDF-SHA512 KAT + different-secret + pair-verify arming + fail-closed + no-logging checks; `HAPSecureChannelTests` 2/0; `HAPPairVerifyTests` 5/0; full 135/0.

## Regressions

From `qa/REGRESSION.md`, full bundle run; **all pass; no failures**. Full `PlayTwoTests`: **135 tests, 0 failures**, `** TEST SUCCEEDED **`, `TEST_EXIT=0`, one clean attempt, 0 skipped, 0 failed cases. Baseline 133 + 2 = 135; `HAPSecureChannelTests` 2/0; `HAPPairVerifyTests` 5/0; no existing test removed / skipped; one assertion replaced. Regression rows R1-R29 checked against the 135/0 run; `R2` high-water raised. Spot checks run separately: independent KAT (Python + OpenSSL), fail-closed scratch probe, source/no-key-logging scan, `clientT.prefix(32)` removal scan, no-skipped-tests scan, stale-wording scan, table-structure scan, scope scan, `git diff --check`. Known simulator cascade not observed; no reset + rerun required; no flaky test observed; first and only clean run passed.

Scope check: QA changes in this turn are confined to `qa/REGRESSION.md`, `qa/reports/TASK-044-review.md`, and `journal/<role>.md`. No QA edit to `src/`, `app/`, `test/`, manifests, `project.yml`, `docs/`, `backlog/`, other journals, or other projects. Developer scope for TASK-044 is `src/HAP/HAPSecureChannel.swift`, `src/HAP/HAPPairVerify.swift`, `test/HAPSecureChannelTests.swift`, `test/HAPPairVerifyTests.swift`, `journal/<role>.md`, plus BA/PM lifecycle files; no `src/RTSP/`, `src/FairPlayC/`, `project.yml`, `docs/`, `qa/`, other-project, or journal-other-role file was changed by QA. Pre-existing unrelated worktree changes (BA/developer/pre-existing QA scratch, including `src/FairPlayC/v2-source-notice.md`, `qa/scratch-*`, and historical artifacts) were not attributed to TASK-044 and not edited by QA. QA scratch was created on the disposable Mac copy / `/tmp`, not in repo `src/`, `app/`, or `test/`; no production records, logs fixtures, or test data in the repo were changed. Test helpers/fixtures, if any, are inside `qa/`; none added for TASK-044.

KAT discrepancy note: PM corrected original mismatched TASK-044 known-answer values; corrected known-answer vector is pinned in `test/HAPSecureChannelTests.swift`; independently reproduced here with pure-Python HKDF-SHA512 + OpenSSL. Stale FEAT-012 / historical values were not used; PM-corrected TASK-044 criterion 1 is authoritative. No key bytes are printed.

## Unverifiable on this host

- This Linux host cannot run Swift / XCTest / Xcode / iOS Simulator; verification was performed through approved the build bridge on the Mac bridge, Mac copy, Xcode 14.2, `PlayTwo` scheme, `platform=iOS Simulator,name=iPhone 14,OS=16.2`, generated `PlayTwo.xcodeproj`. No criterion-relevant check is left unverified on this host.
- Human / device observations are not required by TASK-044. No Home-app pairing, Apple TV, real accessory, Apple account, signing credential, network credential, FairPlay material, RTSP, `_hap._tcp`, shared-key `shk`, ChaCha20-Poly1305 control-channel framing, or physical iPhone 14 device check is required. FEAT-012 later tasks (`HAPSecureChannel` framing/counters/buffering, `_hap._tcp`, HAP-secure RTSP, production wiring, real sender S3, etc.) are out of scope.
- `xcrun devicectl list devices` is unavailable in the Mac's Xcode 14.2 `check` output; `xcodebuild -version` exits 0; no iOS 17+ device enumeration is criterion-relevant. `nw_listener_socket_inbox_create_socket`, `SO_NECP_LISTENUUID`, scene-configuration, and `Address already in use` lines inside passing tests are test-runtime diagnostics, not failures; no test case failed.
- Disk on the Mac was ~99% full (small free space); no disk-space blocker occurred. No known simulator cascade occurred; reset iPhone 14 + rerun not needed; no second run results to report. No Mac-only step was missing. Nothing iOS runs on this host, but the approved Mac verification was available and used.

## Verdict

**Verdict:** PASS

**Reasoning:** All 4 acceptance criteria have independent evidence; pinned HKDF-SHA512 KAT was reproduced independently; pair-verify arming uses derived `controlKeys.writeKey`; `sharedSecret` + `controlKeys` are derived only after verified proof + key agreement; invalid proof / invalid client key / key agreement failure returns `nil` with nothing newly armed; `clientT.prefix(32)` removed; no key logging; `HAPSecureChannelTests` 2/0; `HAPPairVerifyTests` 5/0; full bundle **135/0**; regression scan corrected currently-stale QA wording while preserving historical accuracy; scope respected.

**Next:** BA G4 may read `qa/reports/TASK-044-review.md` + diff; commit only after BA confirms; suggested commit `play-two/TASK-044: derive HAP control-channel keys`. No rework instruction; no blocker.
