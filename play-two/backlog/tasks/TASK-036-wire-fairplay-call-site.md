---
id: TASK-036
title: Wire the FairPlay call site into the audio pipeline
feature: FEAT-006
status: approved
attempts: 0
owner: null
depends_on: [TASK-027, TASK-028, TASK-029]
estimate: small
---

# TASK-036 — Wire the FairPlay call site into the audio pipeline

## Goal

Call the FairPlay boundary at the point where the stream key is needed, fall
back to the DEC-020 placeholder audio when it returns `.notImplemented`, and
expose whether the placeholder was used, so the pipeline produces audible
output while the real implementation is outstanding.

## Context for the developer

- Where it lives: `src/Audio/FairPlayAudioSource.swift` (new),
  `test/FairPlayAudioSourceTests.swift` (new).
- Interfaces it may touch: `FairPlay` from TASK-027/TASK-028,
  `FairPlaySetup` from TASK-026, `StreamTransport` from TASK-029,
  `Foundation`.
- Files in scope (2): the two above.
- Explicitly **do not** touch: `project.yml`, `src/Net/`, `src/HAP/`,
  `src/AirPlay/`, `src/Diagnostics/`, `src/RTSP/FairPlay.swift`,
  `src/RTSP/FairPlaySetup.swift`, `src/PlayTwoApp.swift`,
  `src/ContentView.swift`, `docs/`, `qa/`, journals other than
  `journal/<role>.md`, `scripts/`, `.opencode/`.
- The honest stubs from DEC-016 stay unchanged; this task calls them and
  handles `.notImplemented` via the DEC-020 placeholder. No fake crypto.

## Acceptance criteria

1. [ ] Given a valid `FairPlaySetup`, when `FairPlayAudioSource.audioBytes(for:)`
       runs, then it calls `FairPlay.decryptStreamKey(encryptedKey:keyTable:)`
       which throws `FairPlay.Error.notImplemented`, and returns the bytes from
       `FairPlay.placeholderAudio(for:)` (non-empty) without throwing.
2. [ ] Given the placeholder path is taken, when the call completes, then
       `usedPlaceholder == true` and no key bytes are stored or returned.
3. [ ] Given `FairPlay.decryptStreamKey` is invoked, when it throws
       `.notImplemented`, then no partial key is retained
       (`resolvedKey == nil`).
4. [ ] `FairPlayAudioSourceTests` passes: `Test Suite 'FairPlayAudioSourceTests'
       passed` and `Executed 3 tests, with 0 failures` — covering the three
       cases above.

## Verification commands

```sh
# on this host
ls play-two/src/Audio play-two/test

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-036-test.log
grep -E "Test Suite 'FairPlayAudioSourceTests' (passed|failed)" /tmp/opencode/task-036-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-036-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-036-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only files listed above changed
- [ ] Regression list still passes: `R2` count ≥ 119 (expect ≈ 119 after the
      run; QA/BA update `qa/REGRESSION.md`)
- [ ] One commit `play-two/TASK-036: wire the FairPlay call site into the
      audio pipeline` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- The key table is injected (DEC-015); do not load it from a file or bundle.
  Tests use a synthetic non-empty `Data` and never a real DRM table.
- Log the milestone as `FairPlay key decrypted` only when a real key is
  obtained; while the stub is in place, log `FairPlay placeholder audio
  (DEC-020)` instead. Do not log key bytes.
- When the real FairPlay implementation lands, this task's call site is the
  single place that changes; the rest of the pipeline is unaffected.