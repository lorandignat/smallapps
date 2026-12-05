---
id: TASK-036
title: Expose the real FairPlay stream key to the audio pipeline
feature: FEAT-006
status: done
attempts: 1
owner: developer
depends_on: [TASK-028]
estimate: small
---

# TASK-036 — Expose the real FairPlay stream key to the audio pipeline

## Goal

Give the audio pipeline a typed 16-byte stream key produced by the
owner-supplied real FairPlay v3 session (`PlayFairSession`, `FPLY 03`), so the
pipeline has a real key input and no longer treats the `DEC-020` placeholder as
its audio source. This task defines the key boundary only; it does not edit the
owner-supplied RTSP call site (`DEC-022`).

## Context for the developer

- Where it lives: `src/Audio/StreamKey.swift` (new),
  `test/StreamKeyTests.swift` (new).
- Interfaces it may touch: `PlayFairSession` / `FairPlay.Session`
  (`setup(request:)`, `handshake(request:)`, `decrypt(input:)`), `Foundation`.
- Files in scope (2): the two above.
- Explicitly **do not** touch: `project.yml`, `src/RTSP/` (including
  `FairPlay.swift`, `PlayFairSession.swift`, `RTSPRouter.swift`,
  `FairPlaySetup.swift`), `src/Net/`, `src/HAP/`, `src/AirPlay/`,
  `src/Diagnostics/`, `src/PlayTwoApp.swift`, `src/ContentView.swift`, `docs/`,
  `qa/`, journals other than `journal/<role>.md`, `scripts/`, `.opencode/`.
- The real implementation is owner-supplied and hands-off (`DEC-022`). Tests use
  the real `PlayFairSession` with synthetic 16/164/72-byte request bytes; no
  real DRM material, no fake crypto, no network.
- `FairPlay.placeholderAudio` is a `DEC-020` demo helper and must not be used as
  a key source. The honest stub errors from `DEC-016` are gone from this path;
  the real session is the source.

## Acceptance criteria

1. [x] Given a real `PlayFairSession` that has completed `setup(request:)` and
       `handshake(request:)`, when its `decrypt(input:)` returns 16 bytes and
       those bytes are wrapped with `StreamKey`, then the wrapped key has
       exactly 16 bytes equal to the decrypt output.
2. [x] Given 0, 15 or 17 bytes, when `StreamKey` is constructed, then it throws
       `StreamKey.Error.invalidLength(expected: 16, actual:)` and stores no key
       bytes.
3. [x] Given the two files in scope, when searched, then neither references
       `FairPlay.placeholderAudio` as a key source; the placeholder stays only
       in the demo helper (`grep` shows no match in `StreamKey` or its tests).
4. [x] `StreamKeyTests` passes: `Test Suite 'StreamKeyTests' passed` and
       `Executed 3 tests, with 0 failures` — covering the three cases above.

## Verification commands

```sh
# on this host
ls play-two/src/Audio play-two/test

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-036-test.log
grep -E "Test Suite 'StreamKeyTests' (passed|failed)" /tmp/opencode/task-036-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-036-test.log | tail -1
grep -n "placeholderAudio" play-two/src/Audio/StreamKey.swift play-two/test/StreamKeyTests.swift || echo "no placeholder in StreamKey path"
```

## Definition of done

- [x] All criteria have evidence in `qa/reports/TASK-036-review.md`
- [x] `qa` verdict is `PASS`
- [x] Only files listed above changed
- [x] Regression list still passes: `R2` count ≥ 127 (the high-water mark after
      TASK-035; expect 130 after this task; QA/BA update `qa/REGRESSION.md`)
- [x] One commit `play-two/TASK-036: expose the real FairPlay stream key` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| 1 | 2026-12-05 | `qa/reports/TASK-036-review.md`: 4/4 PASS, `StreamKeyTests` 3/0, full bundle 130/0, no findings | PASS → done |

## Notes

- `RTSPRouter.handleFairPlaySetup` currently calls the real
  `session.decrypt(input:)`, discards the 16-byte result, and answers `501`.
  `DEC-022` makes that call site hands-off, so extracting the key from it is a
  separate transport task and a blocker for `S3`; this task only defines the
  pipeline input that task will feed.
- Do not log key bytes. The key is an opaque 16-byte value; the test prints
  counts, not contents.
- `StreamKey` performs no encryption or decryption. It is the validated key
  carrier that the payload-decryption task will consume.
- The synthetic decrypt input is `Data(count: 72)`; the real session returns a
  16-byte output for it, as `FairPlayTests.testDecryptRequiresHandshakeAndUsesCImplementation`
  already establishes. No DRM table is involved.
