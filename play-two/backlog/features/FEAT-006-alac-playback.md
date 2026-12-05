---
id: FEAT-006
title: Buffered ALAC playback on the phone speaker
status: approved
slice: With the 16-byte key from the owner-supplied real FairPlay v3 session (FPLY 03, DEC-022), a real Apple TV stream is NTP-timed, buffered, ALAC-decoded and heard on the phone's own speaker for ten minutes without dropping, recovering from brief packet loss.
spec_ref: product/SPEC.md#4-scope-v1
depends_on: [FEAT-005]
---

# FEAT-006 — Buffered ALAC playback on the phone speaker

**Demo:** 1. On the iPhone 6s with the app foregrounded, select the phone on the
Apple TV and play a track: the audio is heard from the phone's own speaker,
following the sender's own timeline rather than drifting against it. 2. Let it
play for 10 continuous minutes and export the log: it records decoded ALAC
frames, NTP-derived timing and zero buffer underruns, and the human reports no
drop across the whole listen. 3. While it plays, cause brief packet loss (for
example by moving out of Wi-Fi range for a moment): the log shows retransmit
requests and the audio continues without an audible dropout.

This is the second slice of increment 3 of `DEC-002`, the "buffered audio +
ALAC decode — play through the phone speaker" phase of `SPIKE-001`, and the
owner of success criterion `S3`. SPEC v1.1 (`DEC-019`) extends this slice: NTP
timing and UDP audio with retransmit recovery belong to FEAT-006, not to a
later increment, and `S3` now reads "without dropping" against that retransmit
path. Trace: SPEC §4 increment 3, §6 `S3`, SPEC v1.1 change note, `DEC-019`.
It depends on `FEAT-005`: there is nothing to buffer or decode until the RTSP
exchange has yielded the stream key. The key now comes from the owner-supplied
real FairPlay v3 implementation (`PlayFairSession`, `FPLY 03`), which `DEC-022`
makes hands-off; the `DEC-020` placeholder is a demo helper only, not this
feature's source.

FEAT-006 is broken down (TASK-029..037). TASK-036/037 were re-cut on 2026-12-05
against the real FairPlay implementation; the feature is **not** dispatch-ready
for `S3` until the RTSP `SETUP`/transport and RTP-payload decryption gaps are
cut (see Tasks).

## User value

The owner wants to hear the TV's audio. This is the first slice with sound: the
stream is decrypted, decoded and played on hardware they already own. The
phone's own speaker is the target here because it is the only output with the
timing needed for the increment's demonstration; Bluetooth output belongs to
the next increment (`DEC-002`, SPEC §7).

## In scope

- [ ] Consume the 16-byte stream key from the owner-supplied real FairPlay v3
       session to decrypt the received audio into a bounded buffer that tolerates
       packet jitter (SPEC §4, "buffered audio"; `DEC-022`).
- [ ] Derive the stream's playback clock from the sender's NTP timing packets,
       so playback follows the sender's own timeline rather than a local clock
       (SPEC §4 increment 3, "NTP timing"; SPEC v1.1, `DEC-019`; SPEC §6 `S3`
       "in sync with itself").
- [ ] Receive audio over UDP and recover from brief packet loss by requesting
       retransmission of missing packets within the buffer window, continuing
       playback without an audible dropout (SPEC §4 increment 3, "UDP audio
       with retransmit recovery"; SPEC v1.1, `DEC-019`).
- [ ] Decode ALAC frames to PCM in-project (SPEC §4, "ALAC decode"), proven by
       a known-answer unit test.
- [ ] Play the decoded PCM through `AVAudioSession` on the phone's **own**
       speaker, with no Bluetooth route selected (SPEC §4, increment 3; SPEC
       §3 step 3).
- [ ] Keep playback following the stream's own timeline for one continuous
        10-minute listen — `S3`; pause, resume and track changes during that
        listen do not stop the receiver (SPEC §3 step 4). Brief packet loss
        during the listen must not become an audible dropout.
- [ ] Log buffer underruns, retransmit requests and recoveries, decode failures
       and output-route changes so the human's 10-minute observation has
       evidence (SPEC §4, "A log view exportable to a file").

## Out of scope

- RTSP `SETUP` 200 / transport binding and the FairPlay `/fp-setup` exchange —
  `FEAT-005` plus the transport gap named in Tasks. The real FairPlay session
  itself is in-tree and hands-off (`DEC-022`).
- Routing to the paired Bluetooth speaker and keeping the receiver alive with
  the screen off or the app backgrounded — increment 4 (`DEC-002`, `S4`).
- Home app volume/playback control — non-goal (SPEC §5).
- Multi-room grouping with the Apple TV's own output — non-goal, Bluetooth
  timing makes it impossible (`DEC-002`, SPEC §5).
- Screen mirroring as a picture, video, HLS, AirPlay 1 senders and multiple
  concurrent senders — non-goals (SPEC §5). Audio-only mirroring is increment 5
  and belongs to `FEAT-009` (`DEC-019`), not to this feature.
- Advertisement recovery after a Wi-Fi change — `FEAT-007`. Now-playing
  metadata and artwork — `FEAT-008`.
- The advertised-name settings screen — `FEAT-004` (not broken down in this
  job).
- Adding a framework, SDK, package or tool without a `DEC-###` and human
  approval (`docs/STACK.md`, SPEC §7).

## Acceptance criteria (feature level)

- [ ] **S3 (human).** Given the phone is paired and the app is foregrounded on
      the iPhone 6s with a stream key from `FEAT-005`, when the human selects
      the phone on the Apple TV and plays audio for 10 continuous minutes,
      including a moment of brief packet loss, then sound comes from the phone's
      own speaker without dropping, and the exported log records that session
      with NTP-derived timing, retransmit recoveries and zero unhandled
      underruns. Only the human on the iPhone 6s can observe the sound; no agent
      may claim PASS from a simulator run.
- [ ] **NTP timing (automated).** Given recorded NTP timing packets from the
      sender and their RTP timestamps, when the playback clock is derived on
      `platform=iOS Simulator,name=iPhone 14,OS=16.2`, then the estimated
      playback instant for each fixture timestamp matches its expected value
      within 1 ms (pinned by TASK-030), with 0 failures.
- [ ] **Retransmit (automated).** Given a fixture with a missing audio packet
      inside the buffer window, when the receiver requests retransmission and
      the resent packet arrives, then the gap is filled and no underrun is
      logged; when the packet never arrives, a logged underrun is produced
      rather than silent corruption or a stall.
- [ ] **Decode (automated).** Given an ALAC fixture and its expected PCM, when
      the decoder runs on `platform=iOS Simulator,name=iPhone 14,OS=16.2`, then
      the output bytes equal the expected PCM, with 0 failures, and a corrupted
      frame produces a logged failure rather than partial audio.
- [ ] **Buffer (automated).** Given a fixture that introduces a delay within the
      pinned buffer depth (`AudioBuffer.defaultDepth = 8`, TASK-034), when the
      consumer reads it, then no underrun is recorded; a gap beyond that depth
      produces a logged underrun.
- [ ] **FairPlay key (automated).** Given a real `PlayFairSession` after setup and
      handshake, when its 16-byte `decrypt(input:)` output is wrapped as
      `StreamKey`, then the key is exactly 16 bytes and no placeholder audio is
      used as a key source; `StreamKeyTests` 3/0.
- [ ] **Coordinator (automated).** Given a received packet and the injected
      `StreamKey` seam, when the coordinator runs on `platform=iOS
      Simulator,name=iPhone 14,OS=16.2`, then ALAC PCM is scheduled on the
      output and a sequence gap emits exactly one retransmit request;
      `PlaybackCoordinatorTests` 3/0.
- [ ] **Regression (automated).** `R2` is ≥ **127**, the high-water mark after
      TASK-035, and the FEAT-005 RTSP/FairPlay checks still pass.
- [ ] **No new dependencies.** `grep -c 'packages:' play-two/project.yml` →
      `0` unless a `DEC-###` explicitly allows an audio-decode dependency.
- [ ] Every task in this feature is `done` with a `qa` verdict of `PASS`.

## Tasks

Dependency order, one at a time. Only this feature is broken down; FEAT-007,
FEAT-008 and FEAT-009 stay at feature level until their turn (`DEC-002`).

TASK-029 parses the RTSP `SETUP` transport ports; TASK-030 derives NTP timing;
TASK-031 receives RTP; TASK-032 builds retransmit requests; TASK-033 decodes
ALAC; TASK-034 buffers with underrun detection; TASK-035 plays PCM; TASK-036
exposes the 16-byte key from the owner-supplied real `PlayFairSession`; TASK-037
coordinates the pipeline and runs last.

TASK-029..035 are `done` with a QA `PASS`; R2 high-water is **127** after
TASK-035 (`qa/REGRESSION.md` R2). TASK-036/037 were re-cut on 2026-12-05 against
the real FairPlay implementation (`PlayFairSession`, `FPLY 03`, `DEC-022`), not
the `DEC-020` placeholder. The placeholder stays a demo helper only and is not
the FEAT-006 production path.

| ID | Title | Status |
| --- | --- | --- |
| TASK-029 | Parse RTSP SETUP transport ports | done |
| TASK-030 | Derive playback timing from NTP packets | done |
| TASK-031 | Receive RTP audio packets | done |
| TASK-032 | Build retransmit requests for missing packets | done |
| TASK-033 | Decode ALAC frames to PCM with AudioToolbox | done |
| TASK-034 | Buffer audio packets with underrun detection | done |
| TASK-035 | Play PCM buffers through the phone speaker | done |
| TASK-036 | Expose the real FairPlay stream key to the audio pipeline | approved |
| TASK-037 | Coordinate reception, decoding, playback | approved |

**Why FEAT-006 is not `S3`-dispatch-ready.** TASK-036 and TASK-037 can be built
and tested in isolation with injected fixtures, but the Apple TV cannot stream
into this pipeline yet. `RTSPRouter.handleFairPlaySetup` validates and decrypts
the key, then answers `501 Not Implemented`: there is no RTSP `SETUP` 200 /
transport binding, and the 16-byte key is discarded at that call site, which
`DEC-022` makes hands-off. No task decrypts RTP payloads with that key. Those
gaps, and the payload-crypto algorithm, must be settled before `S3` can be
demonstrated.

## Notes

**Re-cut 2026-12-05 (`DEC-026`).** TASK-036 and TASK-037 were rewritten against
the owner-supplied real FairPlay implementation (`PlayFairSession`, `FPLY 03`)
after `DEC-022` made it hands-off. TASK-036 no longer falls back to the `DEC-020`
placeholder; it defines the typed 16-byte `StreamKey` boundary fed by the real
session. TASK-037 injects that key into the coordinator through a
payload-decryption seam. Neither task edits `src/RTSP/` (`DEC-022`).
`TASK-030` was marked `done` on the board, matching its existing review and R18.

**Scope amended 2026-11-29 (SPEC v1.1, `DEC-019`).** NTP timing and UDP audio
with retransmit recovery were added to increment 3 and are owned by this
feature. This file now traces to SPEC §4 increment 3 (v1.1 row), §6 `S3`, the
v1.1 change note and `DEC-019`. The feature title and ID are unchanged; the
slice line, demo, in-scope list and acceptance criteria carry the addition.
No task is created here.

**Open question — RTP payload crypto (BA decision needed).** FEAT-006 assumes
the FairPlay 16-byte output is the audio key (`SPEC` §4 "AES key"), but AirPlay 2
RTP media is commonly ChaCha20-Poly1305 keyed by a `SETUP` `shk`; `STACK.md`
lists CryptoKit ChaCha20-Poly1305. The BA must record the algorithm, key source
and nonce/counter before a payload-decryption task is cut. TASK-037's seam is
deliberately algorithm-neutral.

**ALAC decode route resolved (`DEC-021`).** AudioToolbox `AudioConverter`, no new
dependency; TASK-033 is done.

**Playback timing and buffer pins.** TASK-030 pins the NTP→RTP mapping at 1 ms;
TASK-034 pins `AudioBuffer.defaultDepth = 8`. The feature-level tolerances are
those tests, not new assumptions.

**`S3` is a 10-minute human observation.** Nothing on this host, and nothing on
the simulator, can claim it. The log is supporting evidence only. As with
`S2a`/`S2b` in FEAT-003, a code/task PASS does not close `S3` until the human
reports the observation. The retransmit half is additionally a human
observation: only the room can tell whether a recovered gap was audible.

**Kill-switch.** Increment 3 fails if ten minutes of drop-free audio cannot be
demonstrated; increment 4 is not written on a failed increment 3 (`DEC-002`).
