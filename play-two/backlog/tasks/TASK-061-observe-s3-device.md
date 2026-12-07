---
id: TASK-061
title: Observe S3 on the iPhone 6s and Apple TV
feature: FEAT-012
status: proposed
attempts: 0
owner: ba
depends_on: [TASK-060]
estimate: small
---

# TASK-061 — Observe `S3` on the iPhone 6s and Apple TV

## Goal

The human observes the iPhone 6s playing the Apple TV's AirPlay 2 audio for ten
minutes without dropping. This is the only basis for an `S3` claim.

## Context for the developer

- No source changes. The BA runs the observation and records it in
  `qa/reports/FEAT-012-s3-observation.md`.
- Preconditions: signed app installed on the iPhone 6s, Apple TV and phone on
  the same Wi-Fi, Home app pairing complete, `_hap._tcp` and `_airplay._tcp`
  visible.
- Agents cannot perform or claim this task; only the human can.

## Acceptance criteria

1. [ ] Given the paired app in the foreground, when the Apple TV selects
       PlayTwo and plays for ten minutes, then audio is heard on the phone
       speaker and no interruption is observed.
2. [ ] The exported log shows `_hap._tcp` publication, pair-verify, `SETUP`
       200 with `Session`, `RECORD` 200, NTP requests answered, and type-96 RTP
       packets decrypted; it shows no repeated underrun or decode failure.
3. [ ] The BA records the observation, the app commit and the log path in
       `qa/reports/FEAT-012-s3-observation.md` and the project `docs/STATE.md`.

## Verification commands

```sh
# Human, on the iPhone 6s and Apple TV; no agent command proves this.
# Export the PlayTwo log after the ten-minute session and cite its path.
grep -E 'SETUP|RECORD|NTP|decrypt|underrun' <exported-log> | tail -50
```

## Definition of done

- [ ] Observation recorded with the date, commit and log path
- [ ] BA records `S3` as met, or a `FAIL`/`BLOCKED` with the observed symptom
- [ ] No source change; no agent claims `PASS`

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

If audio is silent or the sender rejects the session, capture the first
`SETUP`/`RECORD` exchange and open a `DEC-###`; do not patch around it.
