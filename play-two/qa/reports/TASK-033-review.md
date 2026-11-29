---
id: TASK-033-review
task: TASK-033
feature: FEAT-006
verdict: PASS
date: 2026-11-29
attempt: 2
---

# Review — TASK-033 Decode ALAC frames to PCM with AudioToolbox (attempt 2)

Criterion 1 is verified in its **strict RE-CUT form**: exact PCM byte equality
against a **real `afconvert`-encoded ALAC frame**, independently regenerated on
the Mac and confirmed byte-for-byte identical to the committed fixture. The
relaxed "correctly-sized PCM without error" variant was **not** needed.

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Valid ALAC frame → output equals expected PCM exactly; fixture must be a REAL encoder frame, not handcrafted | PASS | `/tmp/opencode/task-033-qa.log:113` `Test Case '-[PlayTwoTests.ALACDecoderTests testDecodesAlacFrameToExactPCM]' passed (0.046 seconds)`; assertion at `test/ALACDecoderTests.swift:59-64` compares `decoded` to both `expectedPCM()` and `originalSamplesLE()`. Fixture provenance independently re-generated on the Mac: `20261129T203105Z-run.log` (mirror `/tmp/opencode/task-033-provenance.log`) — `afconvert -f caff -d alac` on a WAV of the 16 declared samples produced `packet_hex: 0000120000002000000003fffe0005fffc00c9ff3807d1f830ffff000060739f8e4001c0000201c0`, identical to the 40-byte committed fixture (`AAASAAAAIAAAAAP//gAF//wAyf84B9H4MP//AABgc5+OQAHAAAIBwA==`), and `cookie_hex: 000010000010280a0e0100ff0000002800000d750000ac44`, identical to the cookie documented at `test/ALACDecoderTests.swift:26-29`. `afinfo` reports `audio 16 valid frames`, `audio bytes: 40`, `bit rate: 3445`. `expectedPCMHex` was independently confirmed here to equal the 16 declared samples packed little-endian, i.e. not derived from decoder output. |
| 2 | Corrupted ALAC frame → `invalidFrame`, no partial output | PASS | `/tmp/opencode/task-033-qa.log:111` `Test Case '-[PlayTwoTests.ALACDecoderTests testCorruptedFrameThrowsInvalidFrame]' passed (0.008 seconds)`; test at `test/ALACDecoderTests.swift:68-77` flips a bit in the 12-bit `unused` field and asserts `error as? ALACDecoder.Error == .invalidFrame`. Local bit-level check: valid frame → `unused=0` accepted; corrupted frame → `unused=2048` rejected by `inspectHeader` (`ALACDecoder.swift:187-188`) before any output is built; `decode` returns `Data` only on success (`:161-164`), so a throw yields no partial output. |
| 3 | Empty `Data` → `emptyInput` | PASS | `/tmp/opencode/task-033-qa.log:115` `Test Case '-[PlayTwoTests.ALACDecoderTests testEmptyInputThrowsEmptyInput]' passed (0.003 seconds)`; guard at `src/Audio/ALACDecoder.swift:65` `guard !frame.isEmpty else { throw Error.emptyInput }`, asserted at `test/ALACDecoderTests.swift:81-85`. |
| 4 | `ALACDecoderTests` passes: suite line + `Executed 3 tests, with 0 failures` | PASS | `/tmp/opencode/task-033-qa.log:116` `Test Suite 'ALACDecoderTests' passed at 2026-11-29 22:30:30.902.`; `:117` `Executed 3 tests, with 0 failures (0 unexpected) in 0.057 (0.060) seconds`. |

## What I ran

Preamble (from workspace root) — all exit 0:

```sh
xcodebuild -version
# == xcode == Xcode 14.2 / Build version 14C18; log 20261129T202926Z-check.log
rsync -a <project> <build-host>:<build-dir>/
# ok — log: 20261129T202945Z-sync.log
xcodegen generate
# Created project at .../play-two/PlayTwo.xcodeproj; log 20261129T202945Z-run.log
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' > /tmp/opencode/task-033-qa.log 2>&1
# TEST_EXIT=0; archived log 20261129T202949Z-test.log
```

Result lines, quoted with paths:

```text
/tmp/opencode/task-033-qa.log:109: Test Suite 'ALACDecoderTests' started at 2026-11-29 22:30:30.843
/tmp/opencode/task-033-qa.log:111: Test Case '-[PlayTwoTests.ALACDecoderTests testCorruptedFrameThrowsInvalidFrame]' passed (0.008 seconds).
/tmp/opencode/task-033-qa.log:113: Test Case '-[PlayTwoTests.ALACDecoderTests testDecodesAlacFrameToExactPCM]' passed (0.046 seconds).
/tmp/opencode/task-033-qa.log:115: Test Case '-[PlayTwoTests.ALACDecoderTests testEmptyInputThrowsEmptyInput]' passed (0.003 seconds).
/tmp/opencode/task-033-qa.log:116: Test Suite 'ALACDecoderTests' passed at 2026-11-29 22:30:30.902.
/tmp/opencode/task-033-qa.log:117:  Executed 3 tests, with 0 failures (0 unexpected) in 0.057 (0.060) seconds
/tmp/opencode/task-033-qa.log:441:  Executed 119 tests, with 0 failures (0 unexpected) in 886.760 (886.856) seconds
/tmp/opencode/task-033-qa.log:451: ** TEST SUCCEEDED **
/tmp/opencode/task-033-qa.log:455: TEST_EXIT=0
```

Full bundle was clean on the first run — `grep -c "Test Case '.*' failed"` → `0`;
no simulator restarts and no re-run needed (the slow suites passed: SRP
`Executed 14 tests, with 0 failures ... in 474.071 seconds` at `:404`, HAPServer
`Executed 10 tests ... in 60.653 seconds` at `:274`).

Independent provenance probe (QA-authored helper, `qa/scratch-alac-provenance/`,
no production code touched):

```sh
./scripts/mac-build.sh run "$(cat play-two/qa/scratch-alac-provenance/mac-command.txt)"
# creates /tmp/alacqa/in16.wav from the declared 16 samples, runs afconvert,
# compiles dump.swift (AudioFileReadPacketData) with swiftc, prints cookie/packet.
```

```text
20261129T203105Z-run.log: cookie_hex: 000010000010280a0e0100ff0000002800000d750000ac44
20261129T203105Z-run.log: packets: 1
20261129T203105Z-run.log: bytes: 40
20261129T203105Z-run.log: packet_hex: 0000120000002000000003fffe0005fffc00c9ff3807d1f830ffff000060739f8e4001c0000201c0
```

That `packet_hex` is byte-for-byte the committed `alacFrameB64` fixture; the
RE-CUT's real-encoder requirement is therefore satisfied by observation, not
by trusting the developer's report. Note the attempt-1 journal recorded the
same bytes as a handcrafted frame: for these 16 high-entropy samples ALAC takes
the deterministic uncompressed/escape path, so handcrafting and `afconvert`
converge on identical bytes. That is why this independent `afconvert`
re-generation was necessary, and it resolved the discrepancy in favour of the
provenance claim.

Scope / constraint checks (all static, on this host):

- `git status --short -- play-two` → only `src/Audio/ALACDecoder.swift` and
  `test/ALACDecoderTests.swift` are the task's new files; no other source,
  manifest, `docs/`, `scripts/` or journal file was written by the developer for
  this attempt. (Other dirty paths — task file, `journal/<role>.md`, `journal/<role>.md`,
  `qa/REGRESSION.md`, `qa/reports/TASK-032-review.md`, `qa/scratch-rtpcheck/`,
  `qa/scratch-rtpreceiver/` — pre-date this attempt and are owned by other roles.)
- `project.yml` unchanged: `packages:` count `0`; `iOS: "15.0"` at line 13;
  `schemes:` → `PlayTwo:`; `DEVELOPMENT_TEAM` count `0`.
- `src/Audio/ALACDecoder.swift:1-2` imports only `Foundation` and
  `AudioToolbox`; no `AVFoundation`, no third-party SDK, no new dependency
  (`DEC-021`). Test uses `XCTest` + `@testable import PlayTwo` only.
- No network or file loading in either file: grep for `Data(contentsOf|`,
  `Bundle`, `FileManager`, `URLSession`, `Process(`, `NWConnection` → no match;
  the fixture is a base64 literal and a hex literal embedded in test code
  (`test/ALACDecoderTests.swift:43,46`), i.e. synthetic test-only data. No DRM
  material.
- `grep -rnE 'XCTSkip|\.skip' play-two/test` → `no skips`.
- Decoder is stateless per call: fresh `AudioConverterNew`/`Dispose` per call
  (`ALACDecoder.swift:98-101`), no global converter.

## Findings

Ordered by severity. No BLOCKER or MAJOR.

1. **MINOR** — `journal/<role>.md` ends at the TASK-033 **attempt 1** section
   (`:2170-2278`: handcrafted frame, `AVAudioConverter`, Mac unreachable, no test
   run). The attempt-2 implementation on disk (CoreAudio
   `AudioConverterFillComplexBuffer` rewrite, real `afconvert` fixture, Mac test
   run) has **no** journal entry, contrary to PROCESS.md step 10. Repro: read
   the tail of `play-two/journal/<role>.md` or `grep -n 'TASK-033' ...` → only one
   hit, and it describes code that is no longer on disk. Smallest fix: developer
   appends an attempt-2 section recording the rewrite, the real fixture
   provenance and the Mac test result. Does not affect any acceptance criterion:
   QA verified the on-disk code and ran the tests independently.
2. **MINOR** — `test/ALACDecoderTests.swift:68-77` corrupts a field the
   decoder's own structural pre-check inspects (`unused != 0`), so criterion 2's
   test exercises `inspectHeader` (`ALACDecoder.swift:187-188`) rather than an
   AudioToolbox rejection of corrupt compressed payload. The criterion as
   written is met (a genuinely corrupt frame throws the right typed error with
   no output), but the decoder's handling of a bit-flipped payload that passes
   the header check is untested. Optional follow-up: add a payload-corruption
   case; not a blocker for this task.

## Regressions

From `qa/REGRESSION.md`: **all pass**, clean first run.

- R2 high-water raised **116 → 119** (116 + 3 ALAC tests), actual
  `Executed 119 tests, with 0 failures` at `/tmp/opencode/task-033-qa.log:441,443`
  and `** TEST SUCCEEDED **` at `:451`; archived
  `20261129T202949Z-test.log:443,453`.
- R21 (`RetransmitRequestTests` 3/0) stays green in the same bundle
  (`/tmp/opencode/task-033-qa.log:426-427`).
- R3/R5 static checks re-run above: no packages, iOS 15.0, scheme `PlayTwo`, no
  team, no skips, generated project ignored.
- **R22 added** for the ALAC decoder behaviour (see `qa/REGRESSION.md`).
- No regression row failed, so no `BLOCKER` finding arises.

## Unverifiable here

None for the acceptance criteria: every criterion has quoted simulator output
plus independent fixture evidence. Out of scope of this unit-test task and
therefore **not claimed**: iOS 15.0 device runtime behaviour (simulator is
iOS 16.2; 15.0 is compile-time only), and decoding of a live AirPlay ALAC
stream with real packet framing/ FairPlay material.

## Verdict

**Verdict:** PASS

Reason: all four criteria have direct evidence from a clean 119/0 simulator run,
and criterion 1 is proven in the strict RE-CUT form — the fixture was
independently reproduced with real `afconvert` and the exact expected PCM was
asserted on iOS AudioToolbox. Two MINOR process/test-depth findings are recorded
and do not block.

**Next:** BA gate G4 — read this report and the two new files, then commit
`play-two/TASK-033: decode ALAC frames to PCM with AudioToolbox`, mark the task
`done`, and update the board/state. The developer should append the missing
attempt-2 journal entry (finding 1) as part of the hand-off.
