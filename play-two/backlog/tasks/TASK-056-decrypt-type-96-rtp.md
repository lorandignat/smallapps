---
id: TASK-056
title: Decrypt type-96 RTP payloads with ChaCha20-Poly1305
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-052]
estimate: small
---

# TASK-056 — Decrypt type-96 RTP payloads with ChaCha20-Poly1305

## Goal

A type-96 RTP datagram yields its ALAC ciphertext after ChaCha20-Poly1305
authentication with the 32-byte `PayloadKey`, the RTP-sequence nonce and the
RTP timestamp/SSRC AAD.

## Context for the developer

- Where it lives: `src/Audio/RTPPayloadDecryptor.swift` (new),
  `test/RTPPayloadDecryptorTests.swift` (new).
- Datagram layout from `SPIKE-003`: 12-byte RTP header, ciphertext, 16-byte tag,
  8 trailing nonce bytes. Nonce is 12 zero bytes except bytes 4..5, which are
  the RTP sequence in native little-endian order. AAD is header bytes 4..11
  (timestamp and SSRC, big-endian).
- Reject payload type != 96 and payload shorter than 24 bytes.
- Do not touch: `src/Audio/PlaybackCoordinator.swift`, `src/Audio/StreamKey.swift`,
  `src/RTSP/`, `src/FairPlayC/`, `project.yml`, `docs/`, `qa/`.

## Acceptance criteria

1. [ ] Given a datagram assembled from a known plaintext, key, sequence, timestamp
       and SSRC, when decrypted, then it returns the exact plaintext.
2. [ ] Given one flipped tag byte, then decryption throws and returns no data.
3. [ ] Given payload type 97, then it throws
       `RTPPayloadDecryptor.Error.unsupportedPayloadType`; given a datagram
       shorter than 24 payload bytes, then it throws `.truncatedPayload`.
4. [ ] `RTPPayloadDecryptorTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-056-test.log
grep -E "Test Suite 'RTPPayloadDecryptorTests' (passed|failed)" /tmp/opencode/task-056-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-056-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-056-review.md`; verdict `PASS`
- [ ] Only the two files above changed; commit
      `play-two/TASK-056: decrypt type-96 RTP`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

The test builds its own ciphertext with `ChaChaPoly.seal`; it is not a captured
Apple TV packet. If device evidence contradicts the layout, re-cut with a
`DEC-###` and the capture, never a silent change.
