---
id: TASK-032
title: Build retransmit requests for missing packets
feature: FEAT-006
status: in-progress
attempts: 1
owner: null
depends_on: [TASK-031]
estimate: small
---

# TASK-032 — Build retransmit requests for missing packets

## Goal

Produce an AirPlay-2 retransmit request for a missing RTP sequence number, so
brief packet loss can be recovered within the buffer window.

## Wire form (RE-CUT 2026-11-29 by BA — was conflicting with reference)

The AirPlay 2 retransmit request is **not** RTCP NACK and carries **no SSRC**.
Pinned from named reference (name the source in the code comment):

- **8 bytes** total.
- byte 0: `0x80` (V=2, marker not required here; reference uses plain `0x80`).
- byte 1: `0xD5` (= marker bit 0x80 + payload type 85; shairport-sync uses
  `0xD5`, airplay2-rs §6.5 says marker set + PT=85). Pin `0xD5`.
- bytes 2-3: retransmit request's own sequence number, big-endian. shairport-sync
  uses `0x0001`; airplay2-rs uses `0x0001`. Pin `0x00 0x01`.
- bytes 4-5: first lost sequence number (`missingSequence`), big-endian.
- bytes 6-7: count of lost packets in this request, big-endian. Single-packet
  retransmit uses `0x00 0x01`.
- **No SSRC.**

### Required re-cuts (BA resolves the original conflict)

1. **Signature:** `RetransmitRequest.make(missingSequence:)` -> `Data`. The
   original `ssrc` parameter is removed (no source/reference puts SSRC in an
   AirPlay retransmit; inventing it is what the task forbids). 
   (If the chosen reference is actually RTCP NACK, pin both SSRCs + PT=205/FMT=1
   and say so — but then this is a different, RTCP feature; prefer AirPlay-2.)
2. **AC1 re-cut:** Given missing sequence number 42, when
   `RetransmitRequest.make(missingSequence:)` runs, output equals the pinned
   8-byte fixture (known-answer), per named reference. **Drop "SSRC in expected
   positions."**
3. **Marker bit:** `0xD5` already includes marker(0x80)+PT85. shairport-sync
   is the safest receiver reference; pin `0x80 0xD5 0x00 0x01 <seq> 0x00 0x01`.
4. **"retransmit window/backoff pinned by tests"** belongs to gap detection /
   sending (TASK-034/037), not this pure-bytes builder. Remove it here.

## Context for the developer

- Where it lives: `src/Audio/RetransmitRequest.swift` (new),
  `test/RetransmitRequestTests.swift` (new).
- Interfaces it may touch: `Foundation`; `RTPPacket` from TASK-031 for the
  sequence-number type.
- Files in scope (2): the two above.
- Explicitly **do not** touch: `project.yml`, `src/Net/`, `src/HAP/`,
  `src/AirPlay/`, `src/Diagnostics/`, `src/RTSP/`, `src/PlayTwoApp.swift`,
  `src/ContentView.swift`, `docs/`, `qa/`, journals other than
  `journal/<role>.md`, `scripts/`, `.opencode/`.
- The request wire form follows AirPlay 2 receiver reference behaviour
  (shairport-sync / OwnTone / airplay2-rs); pin exact bytes + name source.
- **Do NOT invent a header value.** If it cannot be pinned, stop and report.

## Acceptance criteria

1. [ ] Given missing sequence number 42, when
       `RetransmitRequest.make(missingSequence:)` runs, then output equals the
       pinned 8-byte fixture (known-answer) per named reference (no SSRC).
2. [ ] Given missing sequence number 0, when called, returns a non-empty request
       differing from the sequence-42 request.
3. [ ] Given two different missing sequence numbers, called twice, outputs
       differ.
4. [ ] `RetransmitRequestTests` passes: `Executed 3 tests, with 0 failures`.

## Verification commands

```sh
ls play-two/src/Audio play-two/test
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-032-test.log
grep -E "Test Suite 'RetransmitRequestTests' (passed|failed)" /tmp/opencode/task-032-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-032-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-032-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only files listed above changed
- [ ] Regression list still passes: `R2` count ≥ 113
- [ ] One commit `play-two/TASK-032: build retransmit requests for missing packets`

## Notes

- The request is built as pure bytes; sending it over UDP is the receiver's job.
  Do not open a socket here.
- Re-cut 2026-11-29 (BA): original AC1 required SSRC in output, which contradicts
  every named AirPlay-2 reference (no SSRC in retransmit). Faithful no-SSRC form
  pinned instead; signature simplified to `make(missingSequence:)`.
