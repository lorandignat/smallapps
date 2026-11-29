---
id: TASK-031
title: Receive RTP audio packets
feature: FEAT-006
status: in-progress
attempts: 1
owner: null
depends_on: []
estimate: small
---

# TASK-031 — Receive RTP audio packets

## Goal

Parse RTP audio packet headers and payload, and provide a small UDP receiver
that emits parsed packets, so audio data arriving on the AirPlay audio port can
enter the buffer.

## Context for the developer

- Where it lives: `src/Audio/RTPPacket.swift` (new), `src/Net/RTPReceiver.swift`
  (new), `test/RTPPacketTests.swift` (new).
- Interfaces it may touch: `Foundation`, `Network.framework`.
- Files in scope (3): the three above.
- Explicitly **do not** touch: `project.yml`, `src/HAP/`, `src/AirPlay/`,
  `src/Diagnostics/`, `src/RTSP/`, `src/PlayTwoApp.swift`,
  `src/ContentView.swift`, `docs/`, `qa/`, journals other than
  `journal/<role>.md`, `scripts/`, `.opencode/`.
- RTP header form: 12-byte fixed header (version 2, padding bit, extension bit,
  CSRC count, marker, payload type, sequence number, timestamp, SSRC) followed
  by the payload. Field layout follows RFC 3550; no invention.

## Acceptance criteria

1. [ ] Given a datagram whose first 12 bytes are a valid RTP header with
       sequence number 7, timestamp 12345, payload type 96 and marker bit set,
       followed by 4 payload bytes, when `RTPPacket.parse(_:)` runs, then it
       returns a non-nil packet with `sequenceNumber == 7`,
       `timestamp == 12345`, `payloadType == 96`, `marker == true` and
       `payload.count == 4`.
2. [ ] Given a datagram shorter than 12 bytes, when `RTPPacket.parse(_:)`
       runs, then it returns `nil` with no crash.
3. [ ] Given a datagram whose RTP version field is not 2, when
       `RTPPacket.parse(_:)` runs, then it returns `nil` with no crash.
4. [ ] Given an `RTPReceiver` constructed on an ephemeral port, when `start()`
       then `stop()` is called on the simulator, then the calls complete without
       a crash (the resulting state may be `.listening` or `.failed`).
5. [ ] `RTPPacketTests` passes: `Test Suite 'RTPPacketTests' passed` and
       `Executed 4 tests, with 0 failures` — covering the four cases above.

## Verification commands

```sh
# on this host
ls play-two/src/Audio play-two/src/Net play-two/test

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-031-test.log
grep -E "Test Suite 'RTPPacketTests' (passed|failed)" /tmp/opencode/task-031-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-031-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-031-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only files listed above changed
- [ ] Regression list still passes: `R2` count ≥ 105 (expect ≈ 105 after the
      run; QA/BA update `qa/REGRESSION.md`)
- [ ] One commit `play-two/TASK-031: receive RTP audio packets` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- `RTPReceiver` mirrors `ReceiverListener`: it owns the socket, binds a UDP
  port, calls an `onPacket: (RTPPacket) -> Void` handler, and exposes state
  changes. Tests bind an ephemeral port; do not bind a fixed port in tests.
- CSRCs, extensions and padding are not required for v1 audio; reject or skip
  them explicitly rather than silently mis-parsing. Document the choice in the
  test comment.
- Audio decryption of the RTP payload is out of scope here; the payload is
  passed through as `Data`.