---
id: TASK-059
title: Answer NTP timing requests on the session timing port
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-058]
estimate: small
---

# TASK-059 — Answer NTP timing requests on the session timing port

## Goal

The stream pipeline starts an NTP responder on the session's timing port and
answers each 48-byte NTP request with a 48-byte server response.

## Context for the developer

- Where it lives: `src/Net/NTPResponder.swift` (new),
  `src/RTSP/RTSPStreamPipeline.swift`, `test/NTPResponderTests.swift` (new).
- Bind a UDP port through `Network.framework`; the port is injectable and tests
  use `.any`. Inject a clock returning `Date`/`TimeInterval`.
- Response: byte 0 `0x24` (LI 0, VN 4, mode 4), origin timestamp copied from
  request bytes 40..47, receive and transmit timestamps from the clock.
  Packets shorter than 48 bytes are ignored, no crash.
- Do not touch: `src/RTSP/RTSPRouter.swift`, `src/FairPlayC/`, `project.yml`,
  `docs/`, `qa/`, journals other than `journal/<role>.md`.

## Acceptance criteria

1. [ ] Given a 48-byte request on the bound port, then the datagram that comes
       back is 48 bytes, byte 0 is `0x24`, and bytes 40..47 equal the request's
       transmit timestamp.
2. [ ] Given a 20-byte datagram, then no response is sent and the responder
       keeps running.
3. [ ] `start()` twice is a no-op and `stop()` twice is safe; no fixed port is
       used in tests.
4. [ ] `NTPResponderTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-059-test.log
grep -E "Test Suite 'NTPResponderTests' (passed|failed)" /tmp/opencode/task-059-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-059-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-059-review.md`; verdict `PASS`
- [ ] Only the three files above changed; commit
      `play-two/TASK-059: answer NTP timing requests`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

`SYNC` and PTP are out of scope until a real capture proves NTP is insufficient.
Do not add them speculatively.
