---
id: TASK-046
title: Maintain the HAP secure channel counters and buffering
feature: FEAT-012
status: done
attempts: 1
owner: developer
depends_on: [TASK-045]
estimate: small
---

# TASK-046 — Maintain the HAP secure channel counters and buffering

## Goal

The channel survives TCP chunking: it buffers partial frames, rejects
impossible lengths, keeps independent read/write counters and does not advance
a counter when authentication fails.

## Context for the developer

- Where it lives: `src/HAP/HAPSecureChannel.swift`,
  `test/HAPSecureChannelTests.swift`.
- Add `func openFrames(_ data: Data) throws -> [Data]` that consumes every
  complete frame and retains the remainder. Maximum frame length is 1 MiB.
- Do not touch: `src/RTSP/`, `src/FairPlayC/`, `project.yml`, `docs/`, `qa/`,
  journals other than `journal/<role>.md`.

## Acceptance criteria

1. [ ] Given two sealed frames concatenated and fed one byte at a time, then
       `openFrames` returns exactly two plaintexts and retains no bytes.
2. [ ] Given `validateDeclaredBodyLength` receives a declared body length whose
       total frame would exceed `maxFrameLength` (1 MiB) — which cannot occur
       from a `[2-byte LE length]` frame in `openFrames`, since two bytes
       cannot encode such a value — it throws
       `HAPSecureChannelError.invalidFrameLength` before any frame is
       allocated; the largest permitted declaration passes. Checked-in test
       `testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating` verifies
       boundary `maximumFrameLength - lengthByteCount` accepted and `+1`
       rejected.
3. [ ] Given a tampered frame, then `openFrames` throws, the read counter does
       not advance, and the next valid frame opens successfully.
4. [ ] `HAPSecureChannelTests` passes inside the full bundle.

## Verification commands

```sh
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-046-test.log
grep -E "Test Suite 'HAPSecureChannelTests' (passed|failed)" /tmp/opencode/task-046-test.log
grep -E "Executed [0-9]+ tests, with 0 failures" /tmp/opencode/task-046-test.log | tail -1
```

## Definition of done

- [ ] Evidence in `qa/reports/TASK-046-review.md`; verdict `PASS`
- [ ] Only the two files above changed; commit
      `play-two/TASK-046: buffer HAP-secure frames`
- [ ] R2 count ≥ 133

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

Counter rollover is not reachable in a session; do not invent behaviour for it
beyond wrapping UInt64. The channel is per connection.
