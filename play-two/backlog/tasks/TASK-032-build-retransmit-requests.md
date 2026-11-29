---
id: TASK-032
title: Build retransmit requests for missing packets
feature: FEAT-006
status: approved
attempts: 0
owner: null
depends_on: [TASK-031]
estimate: small
---

# TASK-032 — Build retransmit requests for missing packets

## Goal

Produce a retransmit request (NACK-style) for a missing RTP sequence number, so
brief packet loss can be recovered within the buffer window.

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
- The request wire form (NACK/RTCP feedback) follows the AirPlay 2 receiver
  reference behaviour; pin the exact bytes in the test fixture and name the
  source in the comment.

## Acceptance criteria

1. [ ] Given a missing sequence number 42 and SSRC 0x01020304, when
       `RetransmitRequest.make(missingSequence:ssrc:)` runs, then the output
       bytes equal the pinned fixture (known-answer), including the sequence
       number and SSRC in their expected positions.
2. [ ] Given missing sequence number 0, when the same function runs, then it
       returns a non-empty request that differs from the sequence-42 request.
3. [ ] Given two different missing sequence numbers, when called twice, then the
       two outputs differ.
4. [ ] `RetransmitRequestTests` passes: `Test Suite 'RetransmitRequestTests'
       passed` and `Executed 3 tests, with 0 failures` — covering the three
       cases above.

## Verification commands

```sh
# on this host
ls play-two/src/Audio play-two/test

# on the Mac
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
- [ ] Regression list still passes: `R2` count ≥ 108 (expect ≈ 108 after the
      run; QA/BA update `qa/REGRESSION.md`)
- [ ] One commit `play-two/TASK-032: build retransmit requests for missing
      packets` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- The request is built as pure bytes; sending it over UDP is the receiver's
  job. Do not open a socket here.
- If the exact RTCP feedback form cannot be pinned from a fixture or reference,
  stop and report rather than inventing a header value; a wrong NACK shape is a
  silent failure on the device.