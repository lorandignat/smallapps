---
id: TASK-033
title: Decode ALAC frames to PCM with AudioToolbox
feature: FEAT-006
status: done
attempts: 2
owner: null
depends_on: []
estimate: small
---

# TASK-033 — Decode ALAC frames to PCM with AudioToolbox

## Goal

Decode an ALAC-encoded frame to PCM bytes using AudioToolbox, with no new
dependency, proven against a known-answer fixture.

## Context for the developer

- Where it lives: `src/Audio/ALACDecoder.swift` (new),
  `test/ALACDecoderTests.swift` (new).
- Interfaces it may touch: `AudioToolbox`, `AVFoundation` (for
  `AVAudioConverter`/`AVAudioFormat`), `Foundation`. No new package or SDK
  (`DEC-021`).
- Files in scope (2): the two above.
- Explicitly **do not** touch: `project.yml`, `src/Net/`, `src/HAP/`,
  `src/AirPlay/`, `src/Diagnostics/`, `src/RTSP/`, `src/PlayTwoApp.swift`,
  `src/ContentView.swift`, `docs/`, `qa/`, journals other than
  `journal/<role>.md`, `scripts/`, `.opencode/`.
- AudioToolbox is part of the iOS SDK; no `project.yml` change and no
  `packages:` entry.

## Acceptance criteria

1. [ ] Given a valid ALAC frame and its expected PCM bytes, when
       `ALACDecoder.decode(_:)` runs, then output equals expected PCM exactly.
       **RE-CUT 2026-11-29 (BA):** the fixture must be a REAL ALAC frame
       produced by a real encoder (e.g. `afconvert` on macOS), committed as
       synthetic test data with provenance, NOT a handcrafted synthetic frame.
       A synthetic frame that passes a reference decoder is NOT accepted if iOS
       AudioToolbox rejects it. **If no real ALAC fixture can be embedded,
       relax criterion 1 to "decodes valid ALAC to correctly-sized PCM without
       error" and report what was verified; do not invent output.**
2. [ ] Given a corrupted ALAC frame, when `ALACDecoder.decode(_:)` runs, then
       it throws `ALACDecoder.Error.invalidFrame` and produces no partial output.
3. [ ] Given an empty `Data`, when `ALACDecoder.decode(_:)` runs, then it throws
       `ALACDecoder.Error.emptyInput`.
4. [ ] `ALACDecoderTests` passes: `Test Suite 'ALACDecoderTests' passed` and
       `Executed 3 tests, with 0 failures` — covering the three cases above.

## Verification commands

```sh
# on this host
ls play-two/src/Audio play-two/test

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-033-test.log
grep -E "Test Suite 'ALACDecoderTests' (passed|failed)" /tmp/opencode/task-033-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-033-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-033-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only files listed above changed
- [ ] Regression list still passes: `R2` count ≥ 111 (expect ≈ 111 after the
      run; QA/BA update `qa/REGRESSION.md`)
- [ ] One commit `play-two/TASK-033: decode ALAC frames to PCM with
      AudioToolbox` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- The fixture and its expected PCM must be traceable: name the source (reference
  implementation, device capture, or synthetic vector) in the test comment. Do
  not make the expected bytes equal to whatever the code produces.
- If AudioToolbox cannot handle the AirPlay ALAC packet framing, stop and report
  for a `DEC-###`; do not add a third-party decoder (`DEC-021`).
- Keep the decoder stateless per call; no global `AudioConverter` instance.