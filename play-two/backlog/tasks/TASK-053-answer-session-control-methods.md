---
id: TASK-053
title: Answer RECORD, PAUSE, FLUSH, TEARDOWN
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-052]
estimate: small
---

# TASK-053 — Answer `RECORD`, `PAUSE`, `FLUSH`, `TEARDOWN`

## Goal

The transport session tracks its RTSP state and answers `RECORD`, `PAUSE`,
`FLUSH` and `TEARDOWN` with 200 and the session id, or 454 when no `SETUP`
preceded them.

## Context for the developer

- Where it lives: `src/RTSP/RTSPTransportSession.swift`,
  `test/RTSPTransportSessionTests.swift`.
- State: `idle → ready` on `SETUP`, `recording` on `RECORD`, `paused` on
  `PAUSE`, `recording` on `FLUSH`, `ended` on `TEARDOWN`. Every response echoes
  `Session: 1`.
- Do not touch: `src/RTSP/RTSPRouter.swift`, `src/FairPlayC/`, `project.yml`,
  `docs/`, `qa/`, journals other than `journal/<role>.md`.

## Acceptance criteria

1. [ ] Given a session after `SETUP`, when `RECORD` arrives, then status is 200,
       `Session: 1` is present and the state is `recording`.
2. [ ] Given a recording session, `PAUSE` returns 200 and `paused`; `FLUSH`
       returns 200; `TEARDOWN` returns 200 and `ended`.
3. [ ] Given no `SETUP`, each of the four methods returns 454 with no
       `Session` header and no crash.
4. [ ] `RTSPTransportSessionTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-053-test.log
grep -E "Test Suite 'RTSPTransportSessionTests' (passed|failed)" /tmp/opencode/task-053-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-053-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-053-review.md`; verdict `PASS`
- [ ] Only the two files above changed; commit
      `play-two/TASK-053: answer session control methods`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

454 is RTSP "Session Not Found". Do not invent a body; an empty body is
sufficient unless a test proves otherwise.
