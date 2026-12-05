---
id: FEAT-011
title: FairPlay fp-setup v2 for Apple Music / iTunes RAOP senders
status: approved
slice: An Apple Music or iTunes RAOP sender completes an `FPLY 02` `fp-setup` exchange against the phone, while every existing `FPLY 03` sender receives byte-identical replies.
spec_ref: product/SPEC.md#4-scope-v1
depends_on: [FEAT-005]
---

# FEAT-011 — FairPlay fp-setup v2 for Apple Music / iTunes RAOP senders

**Demo:** 1. On the Mac simulator, run the test suite: the new `FairPlayV2Tests`
proves the v2 setup reply's header, length and mode byte, the v2 phase-2 header
echo, the unchanged v3 replies, and rejection of unsupported versions. 2. On the
iPhone 6s, an Apple Music or iTunes RAOP sender selects PlayTwo; the exported log
shows the v2 `fp-setup` milestones for that session. The human performs step 2:
no Apple Music sender is available to the agents.

This is an additive extension of increment 3 of `DEC-002`, not a new increment.
It traces to `SPEC` v1.1 §4 ("RTSP setup, FairPlay v3 handshake") and the S3
path in §6: it lets the RAOP senders named in `SPIKE-002` reach the same key
exchange. It follows `FEAT-005` in dependency order because it extends the
owner-supplied `PlayFairSession` and C implementation that feature made part of
the tree. The exact shape and file list are fixed by `DEC-024` and
`SPIKE-002-fp-setup-v2.md`; `DEC-023` permits only additive, non-breaking edits
to the two named owner files.

**G2/G3 approved 2026-11-30; parked 2026-12-05 by DEC-026.** The owner's target
sender is the Apple TV, which uses `FPLY 03` and does not need this v2 feature.
The five tasks stay approved but are not dispatched unless the owner asks for
Apple Music/iTunes senders later.

## User value

The owner also wants to send audio from Apple Music / iTunes through the phone.
Those senders open `fp-setup` with version `0x02`; the current implementation
rejects it, so the handshake never starts. Adding the v2 path makes those
senders reach the same unchanged decrypt boundary as the Apple TV's v3 path.

## In scope

- [ ] Four pinned v2 reply arrays and a `req[4] == 0x02` setup branch in
      `src/FairPlayC/fairplay_playfair.c`, with `fply_2[13]` patched from
      `req[14]` (`DEC-024` file 1).
- [ ] A one-byte phase-2 header echo: `res[4] = req[4]` for accepted versions,
      leaving the `0x03` reply for v3 requests unchanged (`DEC-024` file 1).
- [ ] `0x02` accepted in both `PlayFairSession` version guards, retaining the
      16/164-byte length checks, the `request[14] < 4` mode check and every
      state transition (`DEC-024` file 2).
- [ ] A new `test/FairPlayV2Tests.swift` covering v2 header/length/mode patch,
      phase-2 echo, v3 byte-for-byte replies, unsupported-version rejection and
      the decrypt flow through the unchanged C function (`DEC-024` file 3).
- [ ] A new `src/FairPlayC/v2-source-notice.md` naming the pinned upstream
      branch/tree/blob, PhairPlay, `EstebanKubata/playfair` via the pinned
      RPiPlay commit, and GPL-3.0; `source-notice.md` stays untouched
      (`DEC-024` file 4).

## Out of scope

- Any deletion, stubbing, renaming or replacement of the owner-supplied
      implementation; any change to `reply_message`, `playfair_decrypt`, the
      `fp_header` initializer, or the v3 tables (`DEC-022`, `DEC-023`,
      `DEC-024`).
- Extracting, importing, bundling, logging or documenting acquisition of DRM
      keys or protected media (`DEC-015`, `DEC-016`, SPEC §7).
- Audio decode, output, Bluetooth routing, NTP timing and playback —
      `FEAT-006` and increment 4.
- A new dependency, SDK, package, `project.yml` change, licence rewrite or
      edit to the existing `source-notice.md` (`docs/STACK.md`, `DEC-024`).
- AP1 senders, video, Home app control beyond adding the accessory, multiple
      concurrent senders, and distribution of any kind (SPEC §5, `DEC-001`).
- Claiming real-sender interop. The `0x02` phase-2 header is the unresolved
      risk in `SPIKE-002`; a rejecting sender becomes a new `DEC-###` with
      evidence, not an unverified change.

## Acceptance criteria (feature level)

- [ ] **v2 setup (automated).** Given a 16-byte `FPLY 02` setup request with
      `req[14] == 2`, when the C setup and Swift wrapper run, then they return
      142 bytes whose first 16 bytes are
      `46 50 4c 59 02 01 02 00 00 00 00 82 02 02 2f 7b`, with byte 13 equal
      to `req[14]` and bytes 14..141 identical to the pinned upstream `fply_2`
      array.
- [ ] **Phase 2 (automated).** Given a 164-byte handshake request, when the
      version is `0x02` the 32-byte reply header is
      `46 50 4c 59 02 01 04 00 00 00 00 14` and when the version is `0x03` it
      is the same header with byte 4 equal to `0x03`; bytes 12..31 are
      `req[144..164)` in both cases.
- [ ] **v3 regression (automated).** Given `FPLY 03` setup requests with
      modes 0..3 and a v3 handshake, when they run after any v2 call, then all
      142-byte setup replies and the 32-byte handshake reply are byte-for-byte
      equal to the current `reply_message` tables and `fp_header` with `0x03`.
- [ ] **Rejection (automated).** Given version `0x04` in setup or handshake,
      when the request is submitted, then the C functions return `-1` and the
      Swift wrapper throws `PlayFairSession.Error.unsupportedVersion`;
      wrong lengths throw `.invalidRequestLength`.
- [ ] **Suite and scope (automated).** `xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2'` ends with
      `Executed N tests, with 0 failures` (N ≥ 127, the high-water mark after
      TASK-035), `FairPlayV2Tests` is present and passing, and
      `grep -c 'packages:' play-two/project.yml` returns `0`.
- [ ] Every task in the table below is `done` with a `qa` verdict of `PASS`,
      and the BA has reviewed the diff against the four files named in
      `DEC-024` before each commit.

## Tasks

Dependency order, one at a time: TASK-038 → 039 → 040 → 041 → 042. TASK-038
lands the provenance before any upstream bytes are copied. TASK-039/040 edit
different parts of the same C file; TASK-041/042 edit different guards in the
same Swift file. All five append to the single new `FairPlayV2Tests.swift`.
Only this feature is broken down by this job; no other feature gains tasks.

| ID | Title | Status |
| --- | --- | --- |
| TASK-038 | Add the v2 reply provenance notice | proposed |
| TASK-039 | Add the v2 setup reply branch in fairplay_playfair.c | proposed |
| TASK-040 | Echo the request version in the phase-2 reply header | proposed |
| TASK-041 | Accept v2 setup requests in PlayFairSession | proposed |
| TASK-042 | Accept v2 handshake requests in PlayFairSession | proposed |

## Notes

**Source and licence.** The reply bytes come only from
`joerg-krause/shairplay @ fairplay_v2`, tree
`d5f0953d2380502366592e30a0a59fe3879f3c59`, blob
`006fd934b01d4d4e34adba9ac4693187bae43ac9`, whose `src/lib/playfair/LICENSE.md`
is GPL-3.0 and matches the vendored notice. The fork root reports
`NOASSERTION`, so the notice must name the branch and the original library;
it must not invent a licence. The upstream `fply_2` array is copied verbatim,
including its existing byte 13 (`0x02`); the patch replaces that byte with the
request's mode. The upstream file's unused `fply_header`/`payload` locals are
not copied.

**Unknown risk.** `SPIKE-002` could not test a real Apple Music / iTunes
sender. The upstream branch always replies with `0x03` in phase 2 while
PhairPlay reports that v2 senders expect the request version echoed; the echo
is chosen because it leaves v3 bytes unchanged. If a real sender rejects it,
record the evidence and reopen with a `DEC-###`; do not change the header
silently.

**Verification whole truth.** Simulator runs prove byte-level behaviour only.
The device/sender observation is the human's; no agent may claim it here. Every
command uses `platform=iOS Simulator,name=iPhone 14,OS=16.2` (`DEC-005` update,
2026-11-22). `R2` is 127 after TASK-035; QA/BA record the actual count after
each task rather than treating a planned number as evidence.
