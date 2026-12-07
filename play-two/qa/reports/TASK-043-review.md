---
id: TASK-043-review
task: TASK-043
feature: FEAT-012
verdict: PASS
date: 2026-12-07
attempt: 1
---

# Review — TASK-043 Derive the X25519 shared secret in pair-verify

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Given the RFC 7748 §6.1 vector (client public `de9edb7d...882b4f`, ephemeral private `77076d...2c2a`), when a valid proof is verified, then `session.sharedSecret` is `4a5d9d...1742`. | PASS | `play-two/src/HAP/HAPPairVerify.swift:65-72` adds internal `init(clientA:ephemeralPrivateKey:)` (deterministic key injection); `:85-104` `verify` checks proof then derives `sharedSecret` via `Curve25519.KeyAgreement.PublicKey(rawRepresentation:)` + `ephemeral.sharedSecretFromKeyAgreement` (`:99-102`), storing raw bytes. `play-two/test/HAPPairVerifyTests.swift:104-136` `testVerifiedProofDerivesTheX25519SharedSecret` constructs the session with the two RFC 7748 §6.1 values, asserts `sharedSecret == nil` before verify (`:119`), verifies a proof built from `session.b`/salt, asserts server proof count 64 (`:130`) and `session.sharedSecret == hex("4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742")` (`:131-135`). QA independently confirmed the vector with a pure-Python X25519 calculation (RFC 7748 §6.1): alice pub `8520f0...4e6a`, bob pub == client key `de9edb...2b4f`, shared secret `4a5d9d...1742` — match. Clean run: `Test Case '-[PlayTwoTests.HAPPairVerifyTests testVerifiedProofDerivesTheX25519SharedSecret]' passed (0.001 seconds).` (`/tmp/opencode/task-043-qa-test.log`, archive `20261207T165928Z-test.log`). |
| 2 | Given a tampered proof, when `verify` runs, then it returns `nil` and `sharedSecret` stays `nil`. | PASS | `HAPPairVerify.swift:92` returns `nil` on proof mismatch before arming key/proof/sharedSecret (`:97-103` only reached on success). `HAPPairVerifyTests.swift:82-102` `testTamperedProofVerifiesNothing` flips one bit in `clientT` (`:90-91`), routes/returns 400, asserts `key` nil, `proof` empty, and `session.sharedSecret` nil (`:98-101`). Clean run: `Test Case '-[PlayTwoTests.HAPPairVerifyTests testTamperedProofVerifiesNothing]' passed (0.007 seconds).` (`/tmp/opencode/task-043-qa-test.log`). |
| 3 | `HAPPairVerifyTests` and the full bundle pass, and the existing four pair-verify behaviours are unchanged. | PASS | `HAPPairVerifyTests` 5/5 passed (the 4 existing + 1 new): request-1/2 verify, seal-before-verify, tampered proof, sealed round trip, RFC KAT — all passed in `/tmp/opencode/task-043-qa-test.log` (`Test Suite 'HAPPairVerifyTests' passed ... Executed 5 tests, with 0 failures`). Full bundle: `Executed 133 tests, with 0 failures (0 unexpected) in 779.360 (779.445) seconds` and `** TEST SUCCEEDED **` (`/tmp/opencode/task-043-qa-test.log` tail; archive `20261207T165928Z-test.log`). Existing behaviour preserved by inspection: `key = Data(clientT.prefix(32))` still set on success (`HAPPairVerify.swift:98`), proof computation unchanged (`:86-97`), `seal/open` unchanged (`:106-122`); no existing test modified except the added `sharedSecret` nil assertion in tampered-proof test. |

## What I ran

```sh
# Pre-check (Mac bridge) — PASS
xcodebuild -version
# == host == agotagabriellanagy@Agotas-MacBook-Pro.local / 12.7.6 / x86_64
# == xcode == Xcode 14.2 Build version 14C18
# log: /homedir/agent/opencode/apps/20261207T165905Z-check.log
# exit 0

# Clean cycle (sync + xcodegen + exact task test), run by QA
rsync -a <project> <build-host>:<build-dir>/
# syncing play-two -> ... ok — log: 20261207T165925Z-sync.log
# SYNC_EXIT=0

xcodegen generate
# ok — log: 20261207T165928Z-run.log
# XCODEGEN_EXIT=0

xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-043-qa-test.log
# Test Suite 'HAPPairVerifyTests' passed at 2026-12-07 19:04:37.409.
# 	 Executed 5 tests, with 0 failures (0 unexpected) in 0.030 (0.032) seconds
# ...
# Test Suite 'All tests' passed at 2026-12-07 19:12:35.128.
# 	 Executed 133 tests, with 0 failures (0 unexpected) in 779.360 (779.445) seconds
# ** TEST SUCCEEDED **
# ok — log: /homedir/agent/opencode/apps/20261207T165928Z-test.log
# TEST_EXIT=0

# Task-required grep evidence (from /tmp/opencode/task-043-qa-test.log):
# "Test Suite 'HAPPairVerifyTests' passed at 2026-12-07 19:04:37.409."
# "	 Executed 5 tests, with 0 failures (0 unexpected) in 0.030 (0.032) seconds"
# "	 Executed 133 tests, with 0 failures (0 unexpected) in 779.360 (779.445) seconds"

# Scope / logging / contract checks (local)
git diff --name-only -- play-two/src/HAP/HAPPairVerify.swift play-two/test/HAPPairVerifyTests.swift
# play-two/src/HAP/HAPPairVerify.swift
# play-two/test/HAPPairVerifyTests.swift

grep -rnE "print\(|NSLog|os_log|Logger\(" play-two/src/HAP/HAPPairVerify.swift play-two/test/HAPPairVerifyTests.swift
# (no output — no logging calls)

grep -rnE "sharedSecret|ephemeralPrivateKey|rawRepresentation" play-two/src/HAP/HAPPairVerify.swift
# 30:    /// armed and `sharedSecret` is the X25519 shared secret...
# 50:        var sharedSecret: Data?
# 67:        convenience init(clientA: Data, ephemeralPrivateKey: Data) throws {
# 70:                ephemeral: Curve25519.KeyAgreement.PrivateKey(rawRepresentation: ephemeralPrivateKey)
# 77:            b = Data(ephemeral.publicKey.rawRepresentation)
# 99:            if let clientPublicKey = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: a),
# 100:               let agreement = try? ephemeral.sharedSecretFromKeyAgreement(with: clientPublicKey) {
# 101:                sharedSecret = agreement.withUnsafeBytes { Data($0) }
# (property/API usage only; no logging/printing)

grep -rnE 'XCTSkip|\.skip' play-two/test || echo 'no skips'
# no skips

# Static contract (R3/R5/R7)
grep -c 'packages:' play-two/project.yml        # 0
grep -n 'iOS: "15.0"' play-two/project.yml      # 13:    iOS: "15.0"
grep -A1 '^schemes:' play-two/project.yml        # PlayTwo:
grep -c 'DEVELOPMENT_TEAM' play-two/project.yml  # 0

# RFC 7748 §6.1 vector cross-check (local, pure Python X25519)
# alice pub:  8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a  RFC match True
# shared:     4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742  expected match True
# bob pub:    de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f  == client key True
```

## Findings

1. **MINOR** — `play-two/src/HAP/HAPPairVerify.swift:99-102` — `sharedSecret` derivation uses `try?` for `PublicKey(rawRepresentation:)` and `sharedSecretFromKeyAgreement`. If a client public key is representationally invalid but the proof somehow verified, `key`/`proof` would be armed while `sharedSecret` stayed `nil` (silent downgrade). Not triggered by criteria 1/2 and the developer flagged it for TASK-044; no current regression observed. Fix: in TASK-044 decide whether invalid-key-after-verify must fail the request (return `nil` / clear armed state) rather than leaving `sharedSecret` nil.

2. **MINOR (process/DoD)** — Task DoD states "Only the two files above changed; one commit `play-two/TASK-043: derive the X25519 shared secret`". The TASK-043 code diff is scoped to the two named files (`src/HAP/HAPPairVerify.swift`, `test/HAPPairVerifyTests.swift`), but the worktree also contains unrelated modified/untracked files from other in-flight workspace work (docs/board/state/journals, DEC-028/029 FairPlay renames, FEAT-012 task files, QA scratch dirs) and no commit exists. BA should commit only the intended TASK-043 scope after PASS.

3. **MINOR (docs, fixed by QA this turn)** — `play-two/qa/REGRESSION.md` R2 still read "high-water 133 after TASK-037" without noting DEC-028 removed one placeholder test (baseline became 132) before TASK-043 added one back to 133. Corrected in this review; R16 stale `notImplemented`/`placeholderAudio` stub row also corrected (DEC-028/DEC-029).

## Regressions

- Full bundle: **133 tests, 0 failures** (`/tmp/opencode/task-043-qa-test.log`, `20261207T165928Z-test.log`, `TEST_EXIT=0`, clean first attempt). No simulator restart cascade observed (HAPPairSetupTests 4/4 passed; no "Restarting after unexpected exit" in log).
- `HAPPairVerifyTests`: 5/0 (includes new RFC 7748 KAT). Existing 4 behaviours passed.
- R2 updated to 133 after TASK-043 (honest baseline note: 132 pre-TASK-043 after DEC-028). R16 corrected to real PlayFairSession boundary (6/0) per DEC-028/DEC-029. R28 added for shared-secret derivation.
- Static spot checks: R3/R5/R7 contract green (`packages:0`, `iOS 15.0`, scheme `PlayTwo`, no `DEVELOPMENT_TEAM`, no skips, no `AirPlayReceiver`). No key/secret logging in changed source.
- No regression row failed or deleted.

## Unverifiable on this host

- No Swift/Xcode/simulator runs on this Linux host; all build/test evidence comes from build on the configured Mac (Xcode 14.2, iPhone 14 / iOS 16.2), per STACK. This is the normal verification path, not a block.
- Real Apple TV / HomeKit pair-verify wire behaviour remains a hardware/manual observation (out of scope for this unit task). The RFC 7748 KAT and proof-failure path are covered by unit tests.

## Verdict

**Verdict:** PASS

All three acceptance criteria have direct evidence. The RFC 7748 §6.1 shared secret matches the pinned expected value in a deterministic test using the injected ephemeral private key; tampered proof leaves `sharedSecret`/`key`/`proof` unset; the full bundle passed 133/0 on a clean QA-owned check/sync/xcodegen/test cycle with no simulator restart. Scope of TASK-043 code changes is limited to the two named files and contains no key/secret logging. Minor notes (try?-downgrade risk, missing commit/worktree dirt outside task scope, stale R2/R16 wording fixed) do not block the criteria.

**Next:** BA may record G4 PASS and commit only the TASK-043-scoped changes as `play-two/TASK-043: derive the X25519 shared secret` (excluding unrelated dirty files). Carry the `try?` shared-secret downgrade note into TASK-044.
