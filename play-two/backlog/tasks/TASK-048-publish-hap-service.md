---
id: TASK-048
title: Publish _hap._tcp alongside _airplay._tcp
feature: FEAT-012
status: approved
attempts: 0
owner: developer
depends_on: [TASK-047]
estimate: small
---

# TASK-048 — Publish `_hap._tcp` alongside `_airplay._tcp`

## Goal

`ServiceAdvertiser.start()` publishes `_hap._tcp` on the same port as the
existing `_airplay._tcp` service, using the HAP TXT record, without opening a
second socket.

## Context for the developer

- Where it lives: `src/Net/ServiceAdvertiser.swift`,
  `src/Net/HAPServicePublisher.swift` (new), `project.yml`,
  `test/ServiceAdvertiserTests.swift`, `test/HAPServicePublisherTests.swift`
  (new).
- `NWListener.Service` advertises one type. Publish `_hap._tcp` with
  Foundation `NetService` pointed at the existing listener port; inject a
  `HAPServicePublisher` protocol so tests use a spy and no run loop is needed.
- Add `_hap._tcp` to `NSBonjourServices` in `project.yml`; regenerate the
  project on the Mac.
- Do not touch: `src/RTSP/`, `src/HAP/`, `src/FairPlayC/`, `docs/`, `qa/`,
  journals other than `journal/<role>.md`.

## Acceptance criteria

1. [ ] Given a spy publisher, when `start()` runs, then exactly one `_hap._tcp`
       registration is recorded with the listener's port, the advertised name
       and the HAP TXT dictionary.
2. [ ] When `stop()` runs, then the HAP registration is withdrawn and the
       existing `_airplay._tcp` lifecycle still reports `.stopped`.
3. [ ] `grep -c '_hap._tcp' play-two/project.yml` returns at least `1`, and
       `grep -c 'packages:' play-two/project.yml` returns `0`.
4. [ ] `ServiceAdvertiserTests` and `HAPServicePublisherTests` pass inside the
       full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-048-test.log
grep -E "Test Suite '(ServiceAdvertiserTests|HAPServicePublisherTests)' (passed|failed)" /tmp/opencode/task-048-test.log
grep -c '_hap._tcp' play-two/project.yml
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-048-review.md`; verdict `PASS`
- [ ] Only the five files above changed; commit
      `play-two/TASK-048: publish the HAP service`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

No second `NWListener`: the HAP registration is a DNS-SD advertisement only.
The simulator does not prove local-network permission; S2 stays human-only.
