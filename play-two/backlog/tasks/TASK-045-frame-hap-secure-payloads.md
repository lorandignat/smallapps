---
id: TASK-045
title: Frame HAP-secure payloads
feature: FEAT-012
status: in-review
attempts: 1
owner: developer
depends_on: [TASK-044]
estimate: small
---

# TASK-045 — Frame HAP-secure payloads

## Goal

`HAPSecureChannel` seals and opens one HAP frame:
`[2-byte little-endian length][ciphertext][16-byte tag]`, using the derived
control keys and a 12-byte counter nonce.

## Context for the developer

- Where it lives: `src/HAP/HAPSecureChannel.swift`,
  `test/HAPSecureChannelTests.swift`.
- Use `ChaChaPoly`; no AAD. The counter is 12 bytes, little-endian, starting at
  zero and incrementing per successful seal/open in each direction.
- Do not touch: `src/RTSP/`, `src/FairPlayC/`, `project.yml`, `docs/`, `qa/`,
  journals other than `journal/<role>.md`.

## Acceptance criteria

1. [ ] Given a 5-byte plaintext, when sealed, then the first two bytes are
       `15 00` (21 little-endian) and the following 21 bytes are the
       ciphertext plus 16-byte tag; `open` returns the exact plaintext.
2. [ ] Given two seals of the same plaintext, then the two frames differ
       (the counter advanced), and opening them in order returns both.
3. [ ] Given a frame with one flipped tag byte, when opened, then it throws
       and returns no plaintext.
4. [ ] `HAPSecureChannelTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-045-test.log
grep -E "Test Suite 'HAPSecureChannelTests' (passed|failed)" /tmp/opencode/task-045-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-045-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-045-review.md`; verdict `PASS`
- [ ] Only the two files above changed; commit
      `play-two/TASK-045: frame HAP-secure payloads`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

A frame length below 16 or above 1 MiB is invalid; TASK-046 turns that into a
typed error and adds receive buffering. No plaintext or key bytes in logs.
