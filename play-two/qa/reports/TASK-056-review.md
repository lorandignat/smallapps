---
id: TASK-056-review
task: TASK-056
feature: FEAT-012
verdict: PASS
date: 2026-12-12
attempt: 1
---

# Review — TASK-056 Decrypt type-96 RTP payloads with ChaCha20-Poly1305

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | A datagram assembled from known plaintext, key, sequence, timestamp and SSRC decrypts to the exact plaintext. | PASS | **Checked-in test:** `testDecryptsKnownPlaintext`, `play-two/test/RTPPayloadDecryptorTests.swift:70-81` — `makeDatagram` (`:38-62`) really calls `ChaChaPoly.seal` (`:48-53`) with a 32-byte `SymmetricKey`, the nonce for sequence `0x1234` and AAD `headerBytes[4..<12]`, appends the 8 trailing bytes, and the assertion is `XCTAssertEqual(decrypted, plaintext)`, not a constant comparison. `testDecryptsEmptyCiphertext` (`:83-92`) pins the 36-byte minimum datagram and the empty plaintext. **Implementation:** header gate/parse `src/Audio/RTPPayloadDecryptor.swift:73-93`, ciphertext/tag split `:95-98`, nonce `:100`, AAD `:101`, `ChaChaPoly.open` `:103-113`. **Independent QA probe (not the checked-in test):** `qa/scratch-t056-verify/main.swift` seals with a **hand-written** nonce `[0,0,0,0,0x34,0x12,0,0,0,0,0,0]` and a hand-written AAD, never calling `RTPPayloadDecryptor.nonce`; production `decrypt` returns the plaintext (`CHECK opens-datagram-with-hand-written-nonce-and-aad true`), incl. max field values `seq 0xFFFF / ts 0xFFFFFFFF / ssrc 0xFFFFFFFF` and a 1-byte ciphertext. | 
| 2 | One flipped tag byte makes decryption throw and return no data. | PASS | **Checked-in test:** `testFlippedTagByteThrows`, `play-two/test/RTPPayloadDecryptorTests.swift:96-112` — computes the real tag start (`count - 8 - 16`), flips `datagram[tagStart] ^= 0x01` (`:104-106`), and asserts the specific error `.authenticationFailed` (`:109-111`). A throw cannot return data. **Independent probe:** `flipped-first-tag-byte-throws-authentication true`, `flipped-last-tag-byte-throws-authentication true`, `flipped-ciphertext-byte-throws-authentication true`, `wrong-key-throws-authentication true`. **Implementation:** any `ChaChaPoly.open` failure maps to `.authenticationFailed` (`src/Audio/RTPPayloadDecryptor.swift:103-113`). |
| 3 | Payload type 97 throws `Error.unsupportedPayloadType`; payload shorter than 24 bytes throws `.truncatedPayload`. | PASS | **Checked-in tests:** `testPayloadType97ThrowsUnsupported` (`test/RTPPayloadDecryptorTests.swift:116-127`) builds a 97 header + 24 zero bytes and asserts `.unsupportedPayloadType`; `testPayloadShorterThanMinimumThrowsTruncated` (`:129-142`) builds a 96 header + exactly 23 bytes and asserts `.truncatedPayload`; `testDatagramShorterThanHeaderThrowsTruncated` (`:144-149`) covers 2 bytes. **Implementation:** 7-bit PT equality gate `src/Audio/RTPPayloadDecryptor.swift:78-81` (no silent acceptance; probe confirms PT 97 rejected even with a well-formed length), 24-byte minimum `:54-56`, `:83-86` (`minimumPayloadLength = tagLength + trailingNonceLength`). **Probe boundaries:** `23-byte-payload-throws-truncated true`, `24-byte-payload-passes-length-gate true` (same bytes then fail auth, proving the length gate ends at 24), `11-byte-datagram-throws-truncated true`, `empty-datagram-throws-truncated true`, `marker-bit-payload-type-96-still-opens true`. |
| 4 | `RTPPayloadDecryptorTests` passes inside the full bundle. | PASS | My independent run: `Test Suite 'RTPPayloadDecryptorTests' passed` + `Executed 6 tests, with 0 failures` (`/tmp/opencode/task-056-qa.log:482-483`), inside `Executed 213 tests, with 0 failures (0 unexpected)` (`:757,759`), `** TEST SUCCEEDED **` (`:767`), `TEST_EXIT=0`; archive `20261212T191343Z-test.log:759,761,769`. `grep -c "Test Case .* failed"` → `0`. Six test methods, all named in the log: `testDecryptsKnownPlaintext`, `testDecryptsEmptyCiphertext`, `testFlippedTagByteThrows`, `testPayloadType97ThrowsUnsupported`, `testPayloadShorterThanMinimumThrowsTruncated`, `testDatagramShorterThanHeaderThrowsTruncated`. |

## What I ran

Mac lock checked first (`pgrep -f xcodebuild`) → `FREE`, no wait. One independent verification cycle from the workspace root:

```sh
pgrep -f xcodebuild >/dev/null && echo BUSY || echo FREE   # FREE
rsync -a <project> <build-host>:<build-dir>/
/tmp/task-056-qa/probe; echo PROBE_EXIT=$?
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' \
  2>&1 | tee /tmp/opencode/task-056-qa.log
```

Probe result: **35 checks, 35 true, `FAILED_CHECK_COUNT=0`, `ALL_CHECKS_PASSED`, `PROBE_EXIT=0`**, `20261212T191328Z-run.log`. Suite result: `Executed 213 tests, with 0 failures`, `** TEST SUCCEEDED **`, exit 0, no flake, no reset, no retry.

Full-bundle lines I read rather than trusted:

```text
/tmp/opencode/task-056-qa.log:483:	 Executed 6 tests, with 0 failures (0 unexpected) in 0.008 (0.011) seconds
/tmp/opencode/task-056-qa.log:759:	 Executed 213 tests, with 0 failures (0 unexpected) in 802.543 (802.665) seconds
/tmp/opencode/task-056-qa.log:767:** TEST SUCCEEDED **
```

### Layout probes beyond the criteria

The checked-in test seals with `RTPPayloadDecryptor.nonce(forSequenceNumber:)`, the same helper the decryptor uses, so it cannot by itself catch a nonce byte-order regression. The scratch probe therefore pins the nonce independently and attacks the layout:

- `nonce-seq-1234-is-34-12-little-endian true`, `nonce-seq-0100-high-byte-at-index-5 true`, `nonce-seq-ffff-is-ff-ff true`, `nonce-seq-0-is-twelve-zeros true`, and all seven sequences `[0,1,255,256,4660,48879,65535]` equal a hand-written little-endian literal.
- `big-endian-nonce-does-not-open true`: same key/plaintext sealed with `nonce[4]=0x12, nonce[5]=0x34` fails `.authenticationFailed`, so the code truly uses the RTP sequence little-endian.
- `empty-aad-does-not-open true`; `tampered-timestamp-throws-authentication true`, `tampered-ssrc-throws-authentication true`, `tampered-sequence-throws-authentication true` — AAD is header bytes 4..11 and the sequence reaches the nonce, not the AAD.
- `trailing-bytes-not-used-by-open true`: changing the 8 trailing bytes leaves the plaintext intact, which matches the task text ("they only count toward the minimum payload length") and `src/Audio/RTPPayloadDecryptor.swift:9-16`.
- `rtp-version-1-throws-malformed-header true` (the fourth error path, not claimed by a criterion).

No probe output contains key bytes, plaintext, ciphertext, nonce bytes or error descriptions; every line is a check name plus boolean.

### Scope, regressions and hygiene

- **Only two new files** under `src/`/`test/`: `src/Audio/RTPPayloadDecryptor.swift` and `test/RTPPayloadDecryptorTests.swift` (`git status -uall`; `git ls-tree HEAD` shows neither exists in `HEAD`). No existing test file modified, no test removed: suite was 207, now 213, exactly the six new tests.
- **Protected paths untouched:** `git diff HEAD -- play-two/src/FairPlayC play-two/src/Audio/StreamKey.swift play-two/src/Audio/PlaybackCoordinator.swift play-two/src/RTSP play-two/src/HAP play-two/project.yml play-two/docs` → only `play-two/docs/STATE.md` (the dispatcher's "Active task: TASK-056" line, BA-owned bookkeeping, not developer work). `BOARD.md`/task-status edits are the same bookkeeping. The untracked `src/FairPlayC/v2-source-notice.md` predates this task (mtime 2026-11-30, TASK-038/R25).
- **No new dependency:** `grep -n '^import' src/Audio/RTPPayloadDecryptor.swift` → `CryptoKit`, `Foundation` only; `grep -c 'packages:' project.yml` → `0`.
- **No key logging:** `grep -nE 'print\(|NSLog|os_log|Logger|debugPrint|dump\('` over both new files → no match; `PayloadKey` is opaque and only wrapped into `SymmetricKey` (`src/Audio/RTPPayloadDecryptor.swift:62-64`).
- **No skips:** `grep -rnE 'XCTSkip|\.skip' play-two/test` → `no skips`; `git diff --check` clean.

## Findings

1. **MINOR (test strength, non-blocking, no rework):** the checked-in round-trip test derives its nonce from production code. `test/RTPPayloadDecryptorTests.swift:46` calls `RTPPayloadDecryptor.nonce(forSequenceNumber: sequence)` and seals with it, so changing the nonce byte order (little → big endian) would keep `testDecryptsKnownPlaintext` green while breaking AirPlay interop. The production code is correct — verified independently by my probe — but the suite has no regression guard for the layout the task names as core (`docs/SPIKE-003-native-airplay2.md:22`). **Smallest acceptable fix (developer-owned file, follow-up, not this task's bar):** add one assertion pinning the literal bytes, e.g. `XCTAssertEqual(RTPPayloadDecryptor.nonce(forSequenceNumber: 0x1234), [0,0,0,0,0x34,0x12,0,0,0,0,0,0])`, and seal one fixture with a hand-built nonce. Evidence that it is only a test-strength gap: probe `nonce-seq-1234-is-34-12-little-endian true` and `big-endian-nonce-does-not-open true`.

## Regressions

From `qa/REGRESSION.md` (full list re-read; every Mac-observable row exercised by the same 213/0 bundle):

- **R2 high-water 207 → 213** — `Executed 213 tests, with 0 failures`, `/tmp/opencode/task-056-qa.log:757,759,767`; archive `20261212T191343Z-test.log:759,761,769`. TASK-056 added exactly 6.
- **R41 added** for the TASK-056 type-96 decryption contract (details in `qa/REGRESSION.md`).
- **Spot checks from the same run** (`/tmp/opencode/task-056-qa.log`): `FairPlayTests` 6/0 (`:307`), `HAPServerTests` 10/0 (`:391`), `HAPPairVerifyTests` 5/0 (`:331`), `HAPSecureChannelTests` 10/0 (`:367`), `ReceiverListenerTests` 4/0 (`:649`), `RTSPRouteTests` 16/0 (`:555`), `RTSPTransportSessionTests` 34/0 (`:629`), `PayloadKeyTests` 5/0 (`:437`), `SRPTests` 14/0 (`:702`), `ServiceAdvertiserTests` 7/0 (`:723`), `StreamKeyTests` 3/0 (`:732`), `RTPPacketTests` 4/0 (`:467`), `PlaybackCoordinatorTests` 3/0 (`:446`), `AirPlayTXTRecordTests` 8/0 (`:223`), `AppStateTests` 5/0 (`:241`), `ALACDecoderTests` 3/0 (`:193`), `AudioBufferTests` 3/0 (`:250`), `AudioOutputTests` 3/0 (`:259`), `EventLogExportTests` 3/0 (`:268`), `ReceiverStatusTests` 5/0 (`:662`), `StreamTransportTests` 3/0 (`:741`). 37 suites, 0 failed cases.
- **Static rows:** R3 `project.yml` — 0 `packages:`, `iOS: "15.0"` at line 13, scheme `PlayTwo:`, 0 `DEVELOPMENT_TEAM`; R5 no skips; R7 unchanged paths; R16 no `generateAppleResponse`/`decryptStreamKey`/`placeholderAudio`/`notImplemented` in `src/` or `test/`; R25 notice untouched.
- **No regression failed.**

## Unverifiable on this host

- **Real Apple TV datagram.** The ciphertext is synthetic (task Notes say so); no captured AP2 packet exists, so the on-wire layout — including the meaning of the 8 trailing bytes, which this implementation ignores for crypto — is verified only against `docs/SPIKE-003-native-airplay2.md:22` and the task text, not against a device. Per the task Notes, contradicting device evidence requires a re-cut with a `DEC-###`, never a silent change.
- **iOS 15.0 runtime.** The only destination here is `iPhone 14,OS=16.2`; 15.0 is a compile-time target.

## Verdict

**Verdict:** PASS

All 4 criteria have evidence: the checked-in tests seal real `ChaChaPoly` boxes and assert plaintext equality, a specific `.authenticationFailed` on a genuinely flipped tag byte, `.unsupportedPayloadType` for PT 97 and `.truncatedPayload` at 23 payload bytes; and `RTPPayloadDecryptorTests` is 6/0 inside my independent **213/0** full bundle. My own probe additionally pins the nonce/AAD layout against hand-written bytes and proves the byte order is load-bearing. Suite grew by exactly the six new tests, protected paths and `project.yml` are unchanged, no key is printed, no dependency was added. One MINOR test-strength finding (nonce layout not pinned by the checked-in test) is recorded; it does not affect a criterion and does not block.

**Next:** BA G4; no rework required. Optional follow-up for the developer: pin the literal nonce bytes in `RTPPayloadDecryptorTests` as described in finding 1.
