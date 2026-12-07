---
id: TASK-054
title: Answer GET_PARAMETER, SET_PARAMETER, ANNOUNCE
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-053]
estimate: small
---

# TASK-054 — Answer `GET_PARAMETER`, `SET_PARAMETER`, `ANNOUNCE`

## Goal

The transport session answers parameter and announce methods: `GET_PARAMETER`
returns the current volume as a binary plist, `SET_PARAMETER` stores the volume,
and `ANNOUNCE` accepts a valid SDP audio description.

## Context for the developer

- Where it lives: `src/RTSP/RTSPTransportSession.swift`,
  `test/RTSPTransportSessionTests.swift`.
- Volume is `0.0...1.0`, default `0.5`. `SET_PARAMETER` reads `volume` from the
  plist body. `ANNOUNCE` requires an SDP line containing `m=audio` and
  `RTP/AVP 96`; anything else is 400.
- Do not touch: `src/RTSP/RTSPRouter.swift`, `src/FairPlayC/`, `project.yml`,
  `docs/`, `qa/`, journals other than `journal/<role>.md`.

## Acceptance criteria

1. [ ] Given a session, `GET_PARAMETER` returns 200 and a binary plist with
       `volume` equal to `0.5`.
2. [ ] Given `SET_PARAMETER` with `volume: 0.25`, then a later
       `GET_PARAMETER` returns `0.25`.
3. [ ] Given a valid `ANNOUNCE` SDP with `m=audio ... RTP/AVP 96`, then status
       is 200; a body without `m=audio` returns 400.
4. [ ] `RTSPTransportSessionTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-054-test.log
grep -E "Test Suite 'RTSPTransportSessionTests' (passed|failed)" /tmp/opencode/task-054-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-054-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-054-review.md`; verdict `PASS`
- [ ] Only the two files above changed; commit
      `play-two/TASK-054: answer parameter methods`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

A real Apple TV may send `GET_PARAMETER` with an empty body as a keepalive;
accept that as a 200 with the stored volume. Do not parse or store media.
