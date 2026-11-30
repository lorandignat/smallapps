---
id: TASK-039
title: Add the v2 setup reply branch in fairplay_playfair.c
feature: FEAT-011
status: approved
attempts: 0
owner: null
depends_on: [TASK-038]
estimate: small
---

# TASK-039 — Add the v2 setup reply branch in fairplay_playfair.c

## Goal

A `FPLY 02` setup request returns the pinned 142-byte v2 reply with the mode
byte patched from the request, while `FPLY 03` keeps its existing reply bytes.

## Context for the developer

- Where it lives: `src/FairPlayC/fairplay_playfair.c` (modified),
  `test/FairPlayV2Tests.swift` (new; later tasks append to this same file).
- Interfaces it may touch: `fairplay_setup`, `fairplay_init`,
  `fairplay_destroy` and their existing C signatures in `fairplay.h`.
- Files in scope (2): the two above.
- Explicitly **do not** touch: `reply_message`, `fp_header`,
  `fairplay_handshake`, `fairplay_decrypt`, `src/RTSP/PlayFairSession.swift`,
  `src/FairPlayC/v2-source-notice.md`, `src/FairPlayC/source-notice.md`,
  `project.yml`, `docs/`, `qa/`, journals other than `journal/<role>.md`,
  `scripts/`, `.opencode/`. No deletion, stubbing, renaming or replacement of
  owner code (`DEC-022`, `DEC-023`, `DEC-024`).

## Acceptance criteria

1. [ ] Given a 16-byte setup request with `req[4] == 0x02` and `req[14] == 2`,
       when `fairplay_setup` runs, then it returns `0` and fills 142 bytes whose
       first 16 are
       `46 50 4c 59 02 01 02 00 00 00 00 82 02 02 2f 7b`; byte 13 equals
       `req[14]` and bytes 14..141 equal the pinned upstream `fply_2` array
       copied into the test fixture.
2. [ ] Given two identical v2 setup requests whose only difference is
       `req[14]` (`2` versus `3`), when both run, then the two replies differ
       **only** at index 13 (`2` versus `3`).
3. [ ] Given setup requests with `req[4] == 0x03` and `req[14]` in `0..3`, when
       each runs, then all 142 reply bytes equal the corresponding existing
       `reply_message[mode]` entry copied verbatim into the test fixture, and
       the `reply_message` initializer in the source is unchanged.
4. [ ] Given `req[4] == 0x04`, when setup runs, then it returns `-1` and a
       following `fairplay_decrypt` call returns `-1` (no key message was
       captured).
5. [ ] Given the completed change, when the suite runs on the simulator, then
       `Test Suite 'FairPlayV2Tests' passed` appears, the last line is
       `Executed N tests, with 0 failures` with N ≥ 127, and all pre-existing
       suites still pass.

## Verification commands

```sh
# on this host
git -C /homedir/agent/opencode/apps diff -- play-two/src/FairPlayC/fairplay_playfair.c
grep -nE 'fply_2|req\[4\] == 0x02' play-two/src/FairPlayC/fairplay_playfair.c

# on the Mac
rsync -a <project> <build-host>:<build-dir>/
xcodegen generate
xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-039-test.log
grep -E "Test Suite 'FairPlayV2Tests' (passed|failed)" /tmp/opencode/task-039-test.log
grep -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-039-test.log | tail -1
```

## Definition of done

- [ ] All criteria have evidence in `qa/reports/TASK-039-review.md`
- [ ] `qa` verdict is `PASS`
- [ ] Only the two files listed above changed; no hunk touches
      `reply_message`, `fp_header`, `fairplay_handshake` or `fairplay_decrypt`
- [ ] Regression list still passes: `R2` ≥ 127 with 0 failures
- [ ] One commit `play-two/TASK-039: add the v2 setup reply branch in fairplay_playfair.c` exists

## Rework log

| Attempt | Date | Tester findings | Outcome |
| --- | --- | --- | --- |
| — | — | — | — |

## Notes

- Copy the four arrays (`fply_1`..`fply_4`) and the version branch from the
  pinned blob `006fd934b01d4d4e34adba9ac4693187bae43ac9` on branch
  `fairplay_v2`, values unchanged. Copy the selected table into the response
  buffer, then set `res[13] = req[14]`; do not mutate the source array, so a
  later request starts from the pinned bytes. Do not copy the upstream file's
  unused `fply_header`/`payload` locals.
- No DRM key or protected media is involved: these are public protocol reply
  bytes named in `DEC-024`. Do not log key bytes or add a dependency.
- `xcodegen generate` is required because a new file appeared under `test/`.
