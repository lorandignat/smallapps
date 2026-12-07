---
id: TASK-050
title: Answer binary-plist SETUP with Transport/Session
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-049]
estimate: small
---

# TASK-050 — Answer binary-plist SETUP with Transport/Session

## Goal

A binary-plist `SETUP` with a type-96 stream gets a 200 response carrying a
`Session` header and a `Transport` header built from an injected server-port
provider, instead of `501`.

## Context for the developer

- Where it lives: `src/RTSP/RTSPTransportSession.swift` (new),
  `src/RTSP/RTSPResponse.swift`, `test/RTSPTransportSessionTests.swift` (new).
- Preserve `RTSPResponse.response` callers by adding an optional `headers`
  parameter defaulting to `[:]`. The session id is `1` for the first stream.
- Parse `streams` from the plist; require exactly one dictionary with
  `type == 96`; read `dataPort`/`controlPort` when present. The reply body is a
  binary plist echoing the stream with the server's ports.
- Do not touch: `src/FairPlayC/`, `src/RTSP/PlayFairSession.swift`,
  `src/RTSP/FairPlaySetup.swift`, `project.yml`, `docs/`, `qa/`.

## Acceptance criteria

1. [ ] Given a plist body with `streams: [{type: 96, dataPort: 5000,
       controlPort: 5001}]` and a provider returning `(6000, 6001, 6002)`,
       when `SETUP` is handled, then status is 200, `Session: 1`, and
       `Transport` contains `server_port=6000`, `control_port=6001`,
       `timing_port=6002`.
2. [ ] The reply body parses as a binary plist whose type-96 stream carries the
       server's data and control ports.
3. [ ] Given an empty body, a non-plist body, or no type-96 stream, then status
       is 400 and no `Session` header is produced.
4. [ ] `RTSPTransportSessionTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-050-test.log
grep -E "Test Suite 'RTSPTransportSessionTests' (passed|failed)" /tmp/opencode/task-050-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-050-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-050-review.md`; verdict `PASS`
- [ ] Only the three files above changed; commit
      `play-two/TASK-050: answer plist SETUP`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

The field names and port ownership are provisional; no real capture exists.
The router is not wired here, so the existing 501 path is untouched.
