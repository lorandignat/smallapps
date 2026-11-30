# SPIKE-002 — can `fp-setup` v2 be added without breaking v3 or the owner's implementation?

- **Owner:** ba
- **Status:** done — evidence gathered, recommendation below, `DEC-024`
- **Timebox:** two working sessions (used: one)
- **Blocks:** the v2 feature and any additive FairPlay edit under `DEC-023`

## The question

Can PlayTwo accept `FPLY 02` (`fp-setup` v2, the Apple Music / iTunes RAOP
audio path) by additive, non-breaking edits only, with a defensible source and
licence for the reply bytes, leaving phase 2 and `playfair_decrypt` unchanged?

Sub-questions, each able to fail independently:

| # | Question | Verdict |
| --- | --- | --- |
| Q1 | Is there a pinned, attributable source for the v2 reply bytes? | **Yes** — `joerg-krause/shairplay @ fairplay_v2`, tree `d5f0953d`, blob `006fd934`; independently cited by PhairPlay |
| Q2 | Is the licence compatible with the already-vendored PlayFair code? | **Yes, with attribution** — `src/lib/playfair/LICENSE.md` on that branch is GPL-3.0, the same text as the vendored `playfair/LICENSE.md`; the fork root reports `NOASSERTION`, so attribution must name the branch and the original library |
| Q3 | What is the smallest exact file set? | **Two owner files edited additively, one new test file, one new notice file**, plus role-owned docs (see below) |
| Q4 | Can v3 bytes and `playfair_decrypt` stay unchanged? | **Yes** — v3 keeps its four-table branch byte for byte; the decrypt function is not touched; phase 2 differs only in the version byte of the reply header, which is `0x03` for v3 requests |

## Evidence

| Source | Finding | Answers |
| --- | --- | --- |
| GitHub trees API, `joerg-krause/shairplay` ref `fairplay_v2` | Tree `d5f0953d2380502366592e30a0a59fe3879f3c59`; `src/lib/fairplay_playfair.c` blob `006fd934b01d4d4e34adba9ac4693187bae43ac9`; `src/lib/playfair/LICENSE.md` blob `09f984dbcff9d11a9d5c7827ec7d6272fc55d762`; 212 entries total | Q1 |
| Raw `fairplay_v2/src/lib/fairplay_playfair.c` (fetched and diffed against the vendored copy into `/tmp/opencode/fairplay_playfair_v2.c`) | Adds `fply_1`, `fply_2` (142 bytes), `fply_3`, `fply_4`; `fairplay_setup` branches on `req[4] == 0x02`, patches `fply_2[13]` from `req[14]`; `fairplay_handshake` accepts both versions; `fairplay_decrypt` body is unchanged | Q1, Q3, Q4 |
| Raw `fairplay_v2/LICENSE` | `src/lib/*` is LGPL-2.1-or-later; `src/*` is MIT. More specific `src/lib/playfair/LICENSE.md` is GPL-3.0 and matches the vendored notice | Q2 |
| PhairPlay `FairPlay.kt` (fetched to `/tmp/opencode/FairPlay.kt`, lines 33–61, 95–99) | v2 phase 1 is one 142-byte reply with offset 13 patched from `req[14]`; phase 2 echoes the request version into the reply header (`FPLY 02 01 04…` for v2) and appends `req[144..164)`; cites `joerg-krause/shairplay @ fairplay_v2` | Q1, Q3, Q4 |
| Local `play-two/src/FairPlayC/fairplay_playfair.c` and `src/RTSP/PlayFairSession.swift` | C setup rejects anything but `req[4] == 0x03`; Swift guards reject `0x02` in both setup and handshake. The actual v3 tables and the whole decrypt path are otherwise identical to the upstream v3 source | Q3, Q4 |
| Local `project.yml` | `sources: [src]` and `sources: [test]` are directory globs, so a new Swift test and a new notice file need no project-file change | Q3 |

## Proven / disproven / unknown

- **Proven:** a fixed, attributable 142-byte v2 reply exists in a public branch
  that PhairPlay also names; the vendored GPL-3.0 playfair notice is the same
  text; the v2 change is a version branch plus one table, not a new cipher.
- **Disproven:** the claim that the v2 blob is unavailable or unlicensed. It is
  available; the licence needs attribution rather than invention.
- **Unknown:** whether a real Apple Music / iTunes sender accepts the chosen
  phase-2 header. The upstream v2 branch always returns the `0x03` header,
  while PhairPlay echoes `req[4]` and states v2 senders expect `0x02`. The echo
  is chosen because it leaves v3 bytes unchanged; only a real sender can
  confirm interop. No device or sender is available in this spike.

## What cannot be settled here

Real sender interop needs the iPhone 6s, a signed app with a complete RTSP
`SETUP`/transport path, and an Apple Music or iTunes sender on the same Wi-Fi.
This spike cannot prove audibility; it only proves the source, licence and
non-breaking shape of the change. The fork's root licence reports
`NOASSERTION` on GitHub, so the branch and the original library must be named
in the repo notice rather than relying on the API label.

## Options

| Option | What it means | Risk |
| --- | --- | --- |
| A (recommended) | Add the v2 tables and version branch to `fairplay_playfair.c`; relax the two Swift version guards in `PlayFairSession.swift`; echo `req[4]` in the phase-2 header; add a new test file and a new v2 notice file | Two owner-supplied files get small additive edits; BA reviews the diff line by line |
| B | Build a parallel v2 C file and Swift session, leaving all owner files untouched, and dispatch on version in the RTSP router | Also edits an owner file (the router call site), duplicates the session/decrypt plumbing, and gives two places to keep in sync |
| C | Do not implement v2 | Apple Music / iTunes RAOP senders stay unable to complete `fp-setup` |

## Recommendation

Choose A. It is the smallest change that reuses the existing, owner-supplied
decrypt path: phase 1 gains a second table and a version branch, phase 2 accepts
both versions and echoes the request version, and `playfair_decrypt` is not
touched. The v3 branch keeps the same four captures and produces the same
bytes; the version echo is `0x03` for v3 requests, so v3 replies are unchanged.
The v2 reply bytes come from a named public branch whose playfair licence is
GPL-3.0, matching the notice already in the repo; the new notice names that
branch, PhairPlay and `EstebanKubata/playfair` via the pinned RPiPlay commit.
What would change my mind: a real v2 sender rejecting the `0x02` phase-2
header, or the owner withdrawing the `DEC-023` exception.

## Exact additive file list

Owner-supplied files, additive edits only under `DEC-023`:

1. `play-two/src/FairPlayC/fairplay_playfair.c` — add the four v2 arrays and
   the `req[4] == 0x02` branch; change the phase-2 header's byte 4 to
   `req[4]`; no change to `reply_message`, `fairplay_decrypt`, or any deletion.
2. `play-two/src/RTSP/PlayFairSession.swift` — accept `0x02` in the setup and
   handshake version guards; keep the `request[14] < 4` mode check for v3 and
   apply it to v2 as well; no change to decrypt or state transitions.

New files (not owner-supplied):

3. `play-two/test/FairPlayV2Tests.swift` — v2 phase-1 length/header/mode patch,
   v2 phase-2 version echo and 32-byte reply, v3 byte-for-byte regression,
   unsupported version, and decrypt flow through the existing C function.
4. `play-two/src/FairPlayC/v2-source-notice.md` — provenance and GPL-3.0
   notice for the added v2 reply bytes; the existing `source-notice.md` is
   left untouched.

Role-owned documentation: `play-two/README.md`, `play-two/qa/REGRESSION.md`,
`play-two/qa/TEST-PLAN.md`, `play-two/backlog/**` (pm), project state and
journals. No new dependency, SDK, licence file rewrite, or project.yml change.

## Exit

`DEC-024` records this choice, the exact file list and the conditions for
revisiting. No FairPlay file was edited during the spike.
