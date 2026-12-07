---
id: TASK-057
title: Use the payload key in PlaybackCoordinator
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-056]
estimate: small
---

# TASK-057 — Use the payload key in `PlaybackCoordinator`

## Goal

The coordinator's decryption seam takes the whole `RTPPacket` and a
`PayloadKey`, so the production decryptor can build the nonce and AAD.

## Context for the developer

- Where it lives: `src/Audio/PlaybackCoordinator.swift`,
  `test/PlaybackCoordinatorTests.swift`.
- Change `PayloadDecryptor` from `(Data, StreamKey) -> Data` to
  `(RTPPacket, PayloadKey) -> Data` and store `PayloadKey`. Keep retransmit,
  buffering, decoding and scheduling behaviour unchanged.
- Do not touch: `src/Audio/StreamKey.swift`, `src/Audio/RTPPayloadDecryptor.swift`,
  `src/RTSP/`, `src/FairPlayC/`, `project.yml`, `docs/`, `qa/`.

## Acceptance criteria

1. [ ] Given a coordinator with a `PayloadKey`, when a packet is handled, then
       the injected decryptor receives that exact packet and key and the
       decoded PCM is scheduled once.
2. [ ] Given a forward sequence gap, then exactly one retransmit request is
       still emitted for the missing sequence.
3. [ ] Given a decryptor that throws, then the packet is skipped, the failure
       is logged, and no PCM is scheduled.
4. [ ] `PlaybackCoordinatorTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-057-test.log
grep -E "Test Suite 'PlaybackCoordinatorTests' (passed|failed)" /tmp/opencode/task-057-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-057-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-057-review.md`; verdict `PASS`
- [ ] Only the two files above changed; commit
      `play-two/TASK-057: use the payload key in the coordinator`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

This removes the last `StreamKey` read from the playback path. `StreamKey`
stays as the FairPlay artifact only.
