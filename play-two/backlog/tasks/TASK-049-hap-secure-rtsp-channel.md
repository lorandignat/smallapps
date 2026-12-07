---
id: TASK-049
title: Switch RTSP to the HAP-secure channel after pair-verify
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-043, TASK-044, TASK-046]
estimate: small
---

# TASK-049 — Switch RTSP to the HAP-secure channel after pair-verify

## Goal

When a HAP control channel is armed, RTSP requests on that connection are
decrypted from HAP frames, handled as plaintext RTSP, and the response is
sealed into a HAP frame.

## Context for the developer

- Where it lives: `src/RTSP/RTSPRouter.swift`, `src/HAP/HAPServer.swift`,
  `test/RTSPRouteTests.swift`.
- `HAPServer` exposes the armed `controlKeys` after pair-verify. `RTSPRouter`
  treats a connection as secure when keys exist and the first bytes are a
  plausible HAP frame; otherwise it keeps the plaintext protocol detection.
- Inbound uses `writeKey`; outbound uses `readKey`. Do not change the existing
  plaintext RTSP/HTTP paths or the FairPlay call site (`DEC-022`).
- Do not touch: `src/FairPlayC/`, `src/RTSP/PlayFairSession.swift`,
  `src/RTSP/FairPlaySetup.swift`, `project.yml`, `docs/`, `qa/`.

## Acceptance criteria

1. [ ] Given `server.controlKeys` is armed, when a HAP-framed `OPTIONS` with
       `CSeq: 9` arrives, then the client opens a HAP-framed
       `RTSP/1.0 200 OK` response with `CSeq: 9`.
2. [ ] Given no keys, when the same framed bytes arrive, then the connection is
       cancelled and no plaintext response is sent.
3. [ ] Given a plaintext `HTTP/1.1 GET /info` after a fresh router, then it
       still answers 200 (the secure path is opt-in by keys plus framing).
4. [ ] `RTSPRouteTests` passes, including the existing `ekey` 501 assertion.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-049-test.log
grep -E "Test Suite 'RTSPRouteTests' (passed|failed)" /tmp/opencode/task-049-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-049-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-049-review.md`; verdict `PASS`
- [ ] Only the three files above changed; commit
      `play-two/TASK-049: use the HAP-secure RTSP channel`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

Riskiest task: a real Apple TV may open a new connection after pair-verify or
send `X-Apple-HKP` differently. Record device evidence and re-cut with a
`DEC-###` rather than guessing. The test drives a real pair-verify exchange so
the keys are not fabricated.
