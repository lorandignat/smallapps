---
id: TASK-044
title: Derive HAP control-channel keys with HKDF-SHA512
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-043]
estimate: small
---

# TASK-044 — Derive HAP control-channel keys with HKDF-SHA512

## Goal

Derive the two 32-byte HAP control-channel keys from the pair-verify shared
secret and arm them on the session, replacing the temporary
`clientT.prefix(32)` key.

## Context for the developer

- Where it lives: `src/HAP/HAPSecureChannel.swift` (new),
  `src/HAP/HAPPairVerify.swift`, `test/HAPSecureChannelTests.swift` (new),
  `test/HAPPairVerifyTests.swift`.
- Salt is UTF-8 `Control-Salt`; info strings are
  `Control-Write-Encryption-Key` (controller→accessory) and
  `Control-Read-Encryption-Key` (accessory→controller), HKDF-SHA512, 32 bytes.
- Do not touch: `src/RTSP/`, `src/FairPlayC/`, `project.yml`, `docs/`, `qa/`,
  journals other than `journal/<role>.md`.

## Acceptance criteria

1. [ ] Given shared secret
       `4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742`,
       when derived, then `writeKey` is
       `2810b79ee34b206ecaf5a4cdbfec0114c8fa89e485cd0e37b6de0163e8ab1d5f`
       and `readKey` is
       `dfa2879e5e8a43379c3569bd1d5b53d38ff9c3d126cabbdb093f66af2adb1d81`.
2. [ ] Given a different shared secret, when derived, then both keys differ
       from the KAT values.
3. [ ] Given a completed pair-verify, `session.controlKeys` holds the derived
       write/read keys and `session.key` is the write key, not
       `clientT.prefix(32)`; the old assertion is updated.
4. [ ] `HAPSecureChannelTests` and `HAPPairVerifyTests` pass inside the full
       bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-044-test.log
grep -E "Test Suite '(HAPSecureChannelTests|HAPPairVerifyTests)' (passed|failed)" /tmp/opencode/task-044-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-044-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-044-review.md`; verdict `PASS`
- [ ] Only the four files above changed; commit
      `play-two/TASK-044: derive HAP control-channel keys`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

`CryptoKit.HKDF<SHA512>` is in-stack. Keys are opaque; never log them.
