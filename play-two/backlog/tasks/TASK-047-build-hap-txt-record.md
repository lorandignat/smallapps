---
id: TASK-047
title: Build the _hap._tcp TXT record with setup hash
feature: FEAT-012
status: done
attempts: 2
owner: developer
depends_on: [TASK-043]
estimate: small
---

# TASK-047 — Build the `_hap._tcp` TXT record with setup hash

## Goal

Build a HAP TXT record with `id`, `md`, `pv`, `c#`, `s#`, `ff`, `ci`, `sf`
and `sh`, including the setup hash derived from the device id and a four-
character setup ID.

## Context for the developer

- Where it lives: `src/AirPlay/HAPTXTRecord.swift` (new),
  `test/HAPTXTRecordTests.swift` (new).
- `sh` is base64 of the first four bytes of SHA-512 over UTF-8
  `setupID + deviceID`. Use setup ID `PLAY`; reuse `HAPServer.setupCode` only
  for the pairing flow, not for `sh`.
- `ci` is `34` (speaker, uncertain; see FEAT-012 Notes). `sf` is `0` paired,
  `1` unpaired.
- Do not touch: `src/Net/`, `src/RTSP/`, `project.yml`, `docs/`, `qa/`,
  journals other than `journal/<role>.md`.

## Acceptance criteria

1. [ ] Given device id `AA:BB:CC:DD:EE:FF`, when `sh` is computed from
       `setupID + deviceID` with `setupID == "PLAY"`, then it is exactly
       `ntbrEA==`.
2. [ ] Given a valid device id, when the record is built, then its dictionary
       has all nine keys, each non-empty, `ci == "34"`, and `sf` is `"0"` when
       paired and `"1"` when not.
3. [ ] Given an invalid device id, then the initializer returns `nil` and no
       record is produced.
4. [ ] `HAPTXTRecordTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-047-test.log
grep -E "Test Suite 'HAPTXTRecordTests' (passed|failed)" /tmp/opencode/task-047-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-047-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-047-review.md`; verdict `PASS`
- [ ] Only the two files above changed; commit
      `play-two/TASK-047: build the HAP TXT record`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

`md = AudioAccessory1,1`, `pv = 1.1`, `c# = 1`, `s# = 1`, `ff = 0` are
placeholders aligned with the HAP speaker shape. Only `ci` is called out as
uncertain; do not add speculative fields.
