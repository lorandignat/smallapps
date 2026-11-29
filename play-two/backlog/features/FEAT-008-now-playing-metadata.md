---
id: FEAT-008
title: Now-playing metadata and album artwork
status: proposed
slice: While audio plays, the app shows the track's title, artist and album plus an album-artwork overlay, updating as tracks change and clearing when the stream ends.
spec_ref: product/SPEC.md#4-scope-v1
depends_on: [FEAT-006]
---

# FEAT-008 — Now-playing metadata and album artwork

**Demo:** 1. With the app foregrounded and a track playing from the Apple TV,
the app shows the track's title, artist and album, and an album-artwork
overlay. 2. Skip to another track on the Apple TV: the text and artwork update
to the new track. 3. Stop the stream: the metadata clears. 4. Play a track with
no artwork: a placeholder is shown and the audio is unaffected.

This is the metadata slice of increment 4 of `DEC-002` ("useful"). SPEC v1.1
(`DEC-019`) adds now-playing metadata (DMAP) and an album-artwork overlay to
increment 4. Trace: SPEC §4 increment 4 row ("now-playing metadata and album
artwork are shown"), `DEC-019`. It has **no numbered success criterion**; it is
verified by the demo and the criteria below at feature close.

**Not broken down in this job.** One feature is broken down at a time
(`DEC-002`); this file stays at feature level until its turn.

## User value

The owner wants to glance at the phone and know what is playing, instead of
walking to the TV or opening the Remote. Showing the current track and its
artwork also makes the receiver feel like a speaker rather than a black box
with a log.

## In scope

- [ ] Parse the sender's now-playing metadata in DMAP form from the control
      channel, into a model carrying title, artist and album, with failure
      paths for malformed or unknown tags (SPEC §4 increment 4; `DEC-019`).
- [ ] Show title, artist and album on the state screen while a stream plays,
      updating when the sender sends new metadata (track change).
- [ ] Show album artwork as an overlay, updating with the track, and show a
      neutral placeholder when the sender supplies no artwork or the artwork
      cannot be obtained.
- [ ] Clear the metadata and artwork when the stream ends or the sender
      disconnects, so stale track data is never left on screen.
- [ ] Log each metadata update and any malformed or unobtainable artwork so the
      demo has evidence (SPEC §4, "A log view exportable to a file").

## Out of scope

- Queue browsing, playlist management, transport control or lyrics from the
  phone UI.
- Video or animated artwork; the overlay is a still image.
- Persisting a play history or showing metadata when nothing is playing.
- Metadata for audio-only mirroring — `FEAT-009` (increment 5).
- Changing the audio path, decode, timing or retransmit behaviour — `FEAT-006`.
- Adding a framework, SDK, package or tool without a `DEC-###` and human
  approval (`docs/STACK.md`, SPEC §7).

## Acceptance criteria (feature level)

- [ ] **Parse (automated).** Given a recorded DMAP metadata fixture from the
      sender and its expected title, artist and album, when the parser runs on
      `platform=iOS Simulator,name=iPhone 14,OS=16.2`, then the model matches
      the fixture, with 0 failures; a malformed record is ignored and logged,
      not fatal to the stream.
- [ ] **Display (human).** Given a track playing from the Apple TV, when the
      human looks at the app on the iPhone 6s, then the title, artist and album
      are shown with the album artwork, and they update when the track changes.
      Only the human on the device can observe this.
- [ ] **Clear on end (human).** Given metadata is showing, when the stream
      stops or the sender disconnects, then the metadata and artwork clear
      rather than remaining stale.
- [ ] **Missing artwork (automated).** Given a metadata record with no artwork,
      or an artwork load that fails, then a placeholder is shown and no error
      interrupts playback — the `FEAT-006` audio checks still pass.
- [ ] **Regression (automated).** `R2` is ≥ the high-water mark set by
      `FEAT-006`, and the `FEAT-006` decode, timing and retransmit checks still
      pass.
- [ ] **No new dependencies.** `grep -c 'packages:' play-two/project.yml` → `0`
      unless a `DEC-###` explicitly allows one.
- [ ] Every task in this feature is `done` with a `qa` verdict of `PASS`.

## Tasks

Not broken down until this feature's turn arrives (`DEC-002`: one feature
broken down at a time). No task IDs are reserved or created for this feature in
this job.

| ID | Title | Status |
| --- | --- | --- |
| — | Not yet broken down | — |

## Notes

**Dependency order.** Depends on `FEAT-006`: there is no now-playing state to
show until a decrypted stream is playing and the control channel is
established. It does not depend on `FEAT-007`; metadata is meaningful on a
stable stream, and a Wi-Fi change ends the stream anyway.

**Trace has no success-criterion number.** Unlike `S3`, `S6` and `S7`, SPEC v1.1
adds metadata to the increment-4 row without a numbered criterion. It is
therefore verified by the demo and the criteria above; it must not be reported
as satisfying a numbered success criterion.

**Artwork source is a task-level question.** The sender may supply artwork by
URL, by an embedded payload, or both, and the AirPlay 2 control channel decides
which. The concrete route is a G3 decision pinned by a fixture, not assumed
here; if it requires a dependency not in `docs/STACK.md`, that is a `DEC-###`
and human approval before the task starts.

**No audio impact.** A metadata failure is a display failure: it must never
interrupt, delay or degrade the `FEAT-006` audio path. The regression criterion
enforces that.
