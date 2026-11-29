---
id: FEAT-009
title: Audio-only mirroring (AAC-ELD, AAC-LC and ALAC)
status: proposed
slice: With the Apple TV mirroring, its system audio plays on the phone speaker, and starting or stopping mirroring starts or stops the audio cleanly, with no video shown.
spec_ref: product/SPEC.md#4-scope-v1
depends_on: [FEAT-006, FEAT-007]
---

# FEAT-009 — Audio-only mirroring (AAC-ELD, AAC-LC and ALAC)

**Demo:** 1. Mirror the Apple TV screen to the phone: the TV's system audio is
heard on the phone speaker, and no video is displayed anywhere in the app.
2. Stop mirroring on the TV: the audio stops cleanly and the app shows an idle
state, with no stuck silent session. 3. Start mirroring again: audio starts
again. 4. Repeat with senders using each supported codec path: AAC-ELD,
AAC-LC and ALAC all produce audio.

This is increment 5 of `DEC-002`, added by SPEC v1.1 (`DEC-019`), and the owner
of success criterion `S7`. It is audio-only by decision: no video is received,
decoded or shown. Trace: SPEC §4 increment 5 row, §5 non-goals ("video" stays
out; audio-only mirroring is in), §6 `S7`, `DEC-019`.

**Not broken down in this job.** One feature is broken down at a time
(`DEC-002`); this file stays at feature level until its turn.

## User value

The owner wants anything the TV plays — not just a music stream — to come out
of the better speaker. System audio from mirroring covers video apps, games and
anything else that is not an AirPlay audio stream, without asking the app to
handle pictures.

## In scope

- [ ] Accept a mirroring session from the Apple TV and negotiate the audio
      portion only; no video stream is set up (SPEC §4 increment 5; SPEC §5;
      `S7`).
- [ ] Receive and decode realtime audio in AAC-ELD, AAC-LC and ALAC, selecting
      the codec the sender negotiates (SPEC §4 increment 5, `DEC-019`).
- [ ] Start and stop the audio session independently on mirroring start/stop, so
      stopping mirroring leaves no stuck silent session and starting it again
      resumes cleanly (SPEC §4 increment 5; §6 `S7`).
- [ ] Play the mirrored audio on the phone speaker (the output route in use),
      following the realtime stream rather than a buffered music timeline.
- [ ] Log codec negotiation, stream start/stop and decode failures so the
      human's `S7` observation has evidence (SPEC §4, "A log view exportable to
      a file").
- [ ] Keep the existing buffered-audio receiver working when no mirroring
      session is active (regression against `FEAT-006`).

## Out of scope

- Video of any kind: no H.264/HEVC decode, no rendering, no HLS, no screen
  capture (SPEC §5; `DEC-019`).
- AirPlay 1 senders, multiple concurrent senders, multi-room grouping —
  non-goals (SPEC §5).
- Bluetooth latency compensation and lip-sync — not a goal (SPEC §7).
- Replacing the buffered `FEAT-006` music path; mirroring is an additional
  realtime path.
- Advertisement recovery — `FEAT-007`; now-playing metadata — `FEAT-008`.
- Adding a framework, SDK, package or tool without a `DEC-###` and human
  approval (`docs/STACK.md`, SPEC §7).

## Acceptance criteria (feature level)

- [ ] **S7 (human).** Given the app is foregrounded on the iPhone 6s and the
      Apple TV starts mirroring to it, when the human watches and listens, then
      the TV's system audio comes from the phone speaker, no video is shown, and
      stopping and starting mirroring stops and starts the audio without a stuck
      silent session. Only the human on the device can observe this; no agent
      may claim PASS from a simulator run.
- [ ] **Codec decode (automated).** Given AAC-ELD, AAC-LC and ALAC realtime
      fixtures with their expected PCM, when the decoders run on
      `platform=iOS Simulator,name=iPhone 14,OS=16.2`, then each produces the
      expected PCM with 0 failures, and a corrupted frame produces a logged
      failure rather than noise or a stall.
- [ ] **Start/stop (automated).** Given mirroring start and stop events, when
      the audio session is driven, then it starts once on start and stops once
      on stop; a repeated stop is safe and leaves no session holding the audio
      route. No lingering silent session after stop.
- [ ] **No video (automated/structural).** No video decoder, video renderer or
      video track is requested or instantiated by this feature's code path;
      `grep` over the feature's sources finds no video-decode or
      video-render entry point, and the stream setup requests audio only.
- [ ] **Regression (automated).** `R2` is ≥ the high-water mark set by
      `FEAT-006`, and the `FEAT-006` buffered-audio checks and the `FEAT-007`
      recovery checks still pass.
- [ ] **No new dependencies.** `grep -c 'packages:' play-two/project.yml` → `0`
      unless a `DEC-###` explicitly allows a codec dependency.
- [ ] Every task in this feature is `done` with a `qa` verdict of `PASS`.

## Tasks

Not broken down until this feature's turn arrives (`DEC-002`: one feature
broken down at a time). No task IDs are reserved or created for this feature in
this job.

| ID | Title | Status |
| --- | --- | --- |
| — | Not yet broken down | — |

## Notes

**Dependency order.** Depends on `FEAT-006` (the decrypt/decode/play pipeline
and the audio session this feature reuses) and on `FEAT-007` (the receiver must
stay advertised and recover across network changes for a mirroring session to
be offered). It does not depend on `FEAT-008`; metadata is not part of `S7`.

**Codec availability is not asserted here (`DEC-019`).** `docs/STACK.md`
authorises no realtime audio codec beyond what the platform provides. Whether
AAC-ELD, AAC-LC and ALAC are all available through the in-stack audio
frameworks is a decision for the BA before this feature is broken down; if any
codec needs a dependency not in the stack, that requires its own `DEC-###` and
human approval first. PM is not choosing the route here.

**Realtime vs buffered.** Mirroring audio is realtime and cannot use the
`FEAT-006` music buffer's depth or retransmit window assumptions. The start/stop
and latency behaviour of this path is decided at G3 and pinned by tests, not
assumed in this file.

**`S7` is a human observation.** No simulator and nothing on this host can
mirror an Apple TV's system audio to the iPhone 6s. The log is supporting
evidence only.

**Kill-switch.** Increment 5 is the last one; if audio-only mirroring cannot be
demonstrated, v1 ships at increment 4 and this feature is dropped rather than
weakened into video support (`DEC-002`, SPEC §5).
