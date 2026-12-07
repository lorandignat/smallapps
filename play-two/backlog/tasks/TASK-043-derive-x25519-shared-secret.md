---
id: TASK-043
title: Derive the X25519 shared secret in pair-verify
feature: FEAT-012
status: in-review
attempts: 1
owner: developer
depends_on: []
estimate: small
---

# TASK-043 — Derive the X25519 shared secret in pair-verify

## Goal

After pair-verify request 2 verifies the client proof, the session holds the
X25519 shared secret between the accessory ephemeral key and the client
ephemeral key `A_e`.

## Context for the developer

- Where it lives: `src/HAP/HAPPairVerify.swift`,
  `test/HAPPairVerifyTests.swift`.
- Interfaces it may touch: `HAPPairVerify.Session.verify`; add an internal
  initializer accepting the ephemeral private key so the KAT is deterministic.
- Do not touch: `src/RTSP/`, `src/FairPlayC/`, `src/RTSP/PlayFairSession.swift`,
  `project.yml`, `docs/`, `qa/`, journals other than `journal/<role>.md`.
- Keep the current `key = clientT.prefix(32)` arming untouched until TASK-044
  replaces it; this task only adds `sharedSecret`.

## Acceptance criteria

1. [ ] Given the RFC 7748 §6.1 vector (client public
       `de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f`,
       ephemeral private
       `77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a`),
       when a valid proof is verified, then `session.sharedSecret` is
       `4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742`.
2. [ ] Given a tampered proof, when `verify` runs, then it returns `nil` and
       `sharedSecret` stays `nil`.
3. [ ] `HAPPairVerifyTests` and the full bundle pass, and the existing
       four pair-verify behaviours are unchanged.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-043-test.log
grep -E "Test Suite 'HAPPairVerifyTests' (passed|failed)" /tmp/opencode/task-043-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-043-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-043-review.md`; verdict `PASS`
- [ ] Only the two files above changed; one commit
      `play-two/TASK-043: derive the X25519 shared secret`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

`CryptoKit.Curve25519.KeyAgreement` supplies the primitive; no new dependency.
Never log the secret or any key bytes.
