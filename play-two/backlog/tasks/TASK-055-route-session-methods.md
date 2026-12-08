---
id: TASK-055
title: Route the session and parameter RTSP methods
feature: FEAT-012
status: in-progress
attempts: 1
owner: developer
depends_on: [TASK-054]
estimate: small
---

# TASK-055 — Route the session and parameter RTSP methods

## Goal

The router dispatches `RECORD`, `PAUSE`, `FLUSH`, `TEARDOWN`,
`GET_PARAMETER`, `SET_PARAMETER` and `ANNOUNCE` to the transport session
instead of answering `501`.

## Context for the developer

- Where it lives: `src/RTSP/RTSPRouter.swift`, `test/RTSPRouteTests.swift`.
- A session exists after a successful plist `SETUP` on the same connection.
  Methods before that answer 454. `POST /fp-setup` and the `ekey` `SETUP` path
  stay unchanged.
- Do not touch: `src/FairPlayC/`, `src/RTSP/PlayFairSession.swift`,
  `src/RTSP/FairPlaySetup.swift`, `src/HAP/`, `project.yml`, `docs/`, `qa/`.

## Acceptance criteria

1. [ ] Given `SETUP` then `RECORD` on one connection, then `RECORD` answers
       `RTSP/1.0 200 OK` with `Session: 1`.
2. [ ] Given `SETUP` then `GET_PARAMETER`, then the response is 200 and its
       body parses as a binary plist with a `volume` key.
3. [ ] Given `SETUP`, `RECORD`, `TEARDOWN`, then a following `RECORD` answers
       454.
4. [ ] `RTSPRouteTests` passes, including the existing `ekey` 501 assertion.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-055-test.log
grep -E "Test Suite 'RTSPRouteTests' (passed|failed)" /tmp/opencode/task-055-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-055-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-055-review.md`; verdict `PASS`
- [ ] Only the two files above changed; commit
      `play-two/TASK-055: route session methods`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

The transport session is per connection. Do not add a global session or route
across connections; the Apple TV uses one session id at a time.
