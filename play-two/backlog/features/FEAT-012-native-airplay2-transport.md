---
id: FEAT-012
title: Native AirPlay 2 transport
status: approved
slice: An Apple TV completes HAP-secure RTSP, session and stream `SETUP`, `RECORD`, receives timing, and the phone decrypts and plays the type-96 audio stream.
spec_ref: product/SPEC.md#4-scope-v1
depends_on: [FEAT-003, FEAT-005, FEAT-006, FEAT-010]
---

# FEAT-012 — Native AirPlay 2 transport

Folded from `FEAT-010` by `DEC-027`; `FEAT-011` stays parked.

**Demo:** 1. On the iPhone 6s, pair PlayTwo from the Home app; `_hap._tcp` and
`_airplay._tcp` both resolve on port 7000. 2. Select PlayTwo on the Apple TV;
the exported log shows a HAP-secure RTSP channel, `SETUP` 200 with a `Session`,
`RECORD` 200, timing requests answered and type-96 RTP packets decrypted. 3. The
Apple TV's audio is heard on the phone for 10 minutes without dropping. Step 3
is the human-only `S3` observation; no agent may claim it.

This is the native AirPlay 2 transport authorized by `DEC-027`. It closes the
gaps `SPIKE-003` found: RTSP runs plaintext, `SETUP` answers `501`, the FairPlay
`ekey` is discarded, there is no `shk`, and RTP payloads are not decrypted.
FairPlay files remain hands-off under `DEC-022`; the `ekey`-derived 16-byte key
stays `StreamKey` and is never the payload key.

## User value

The owner wants the Apple TV to stream to the iPhone 6s with AirPlay 2, not only
to discover it. This feature makes the phone complete the transport handshake,
receive timing, decrypt the stream and hand decodable audio to the existing
`PlaybackCoordinator`.

## In scope

- [ ] HAP-secure RTSP after pair-verify: X25519 shared secret, HKDF-SHA512
      control keys, ChaCha20-Poly1305 framing
      `[2-byte LE length][ciphertext][16-byte tag]`, `X-Apple-HKP`.
- [ ] `_hap._tcp` advertisement alongside `_airplay._tcp` on port 7000, with
      `id`, `md`, `pv`, `c#`, `s#`, `ff`, `ci`, `sf`, `sh`.
- [ ] RTSP `SETUP` (session and stream), `RECORD`, `PAUSE`, `FLUSH`,
      `TEARDOWN`, `GET_PARAMETER`, `SET_PARAMETER`, `ANNOUNCE`, binary plists,
      a real `Transport`/`Session` reply instead of `501`.
- [ ] A 32-byte `shk` payload key obtained from `SETUP`, typed separately from
      the 16-byte FairPlay `StreamKey`.
- [ ] ChaCha20-Poly1305 decryption of type-96 RTP payloads wired through
      `RTPReceiver` → `PlaybackCoordinator` → `ALACDecoder` → `AudioOutput`.
- [ ] NTP responder on the session timing port; `SYNC`/PTP only after evidence.
- [ ] Real-device `S3` verification on the owner's iPhone 6s and Apple TV.

## Out of scope

- Video, screen mirroring, HLS and multi-room grouping (SPEC §5).
- Any edit that changes FairPlay behaviour (`DEC-022`); no DRM material.
- `fp-setup` v2 / Apple Music senders (`DEC-026`, FEAT-011 parked).
- PTP unless a captured Apple TV exchange proves NTP is insufficient.
- New dependencies, SDKs or packages (`docs/STACK.md`).

## Acceptance criteria (feature level)

- [ ] **Secure channel (automated).** Given the RFC 7748 X25519 vector, when
      pair-verify runs, then the shared secret is
      `4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742`;
      HKDF-SHA512 with salt `Control-Salt` yields write key
      `55af022545eaa2dc8d998d047e055ec37025a759d96aef78d1523a832844b011`
      and read key
      `522fa526a28d246e23ad85295ab1be5f06d279cf67da2e1263e34dab427fe463`;
      a framed RTSP `OPTIONS` round-trips.
- [ ] **Discovery (automated).** Given the pairing store and setup ID `PLAY`,
      the `_hap._tcp` TXT record contains all nine keys, `ci` is `34`, `sf`
      tracks pairing, `sh` equals `ntbrEA==`, and both services use the
      listener's port.
- [ ] **RTSP methods (automated).** Given a binary-plist `SETUP` with stream
      type 96 and no `ekey`, then the phone answers 200 with a `Session` and a
      `Transport`; `RECORD`, `PAUSE`, `FLUSH`, `TEARDOWN`, `GET_PARAMETER`,
      `SET_PARAMETER` and `ANNOUNCE` answer 200, and unknown sessions answer
      454. The legacy `ekey` `SETUP` path still answers 501.
- [ ] **Payload key (automated).** Given a 32-byte `shk`, the session exposes a
      `PayloadKey` of exactly 32 bytes; 31/33 bytes are rejected, and neither
      `PayloadKey` nor `RTPPayloadDecryptor` references `StreamKey`.
- [ ] **RTP decryption (automated).** Given a type-96 datagram built with a
      known key, nonce and AAD, when it is decrypted, then the exact ALAC
      ciphertext is returned and a tampered tag throws with no output.
- [ ] **Pipeline and timing (automated).** `RECORD` starts and `TEARDOWN`
      stops the injected pipeline exactly once; a 48-byte NTP request receives
      a 48-byte mode-4 response on the timing port.
- [ ] **S3 (human, device).** The iPhone 6s plays the Apple TV stream for 10
      minutes with no drop; only the human observes this.
- [ ] **Suite (automated).** `Executed N tests, with 0 failures`, N ≥ 133, and
      `grep -c 'packages:' play-two/project.yml` returns `0`.

## Tasks

Dependency order: 043 → 044 → 045 → 046 → 049; 047 → 048;
050 → 051 → 052 → 053 → 054 → 055; 056 → 057;
058 needs 055 + 057; 059 needs 058; 060 needs 058 + 059; 061 needs 060.
Only this feature is broken down.

| ID | Title | Status |
| --- | --- | --- |
| TASK-043 | Derive the X25519 shared secret in pair-verify | approved |
| TASK-044 | Derive HAP control-channel keys with HKDF-SHA512 | approved |
| TASK-045 | Frame HAP-secure payloads | approved |
| TASK-046 | Maintain the HAP secure channel counters and buffering | approved |
| TASK-047 | Build the `_hap._tcp` TXT record with setup hash | approved |
| TASK-048 | Publish `_hap._tcp` alongside `_airplay._tcp` | approved |
| TASK-049 | Switch RTSP to the HAP-secure channel after pair-verify | approved |
| TASK-050 | Answer binary-plist SETUP with Transport/Session | approved |
| TASK-051 | Route plist SETUP to the transport handler | approved |
| TASK-052 | Add the 32-byte payload key from SETUP `shk` | approved |
| TASK-053 | Answer RECORD, PAUSE, FLUSH, TEARDOWN | approved |
| TASK-054 | Answer GET_PARAMETER, SET_PARAMETER, ANNOUNCE | approved |
| TASK-055 | Route the session and parameter RTSP methods | approved |
| TASK-056 | Decrypt type-96 RTP payloads with ChaCha20-Poly1305 | approved |
| TASK-057 | Use the payload key in PlaybackCoordinator | approved |
| TASK-058 | Start and stop the stream pipeline from SETUP/RECORD/TEARDOWN | approved |
| TASK-059 | Answer NTP timing requests on the session timing port | approved |
| TASK-060 | Wire the production RTSP session to the audio pipeline | approved |
| TASK-061 | Observe S3 on the iPhone 6s and Apple TV | proposed |

## Notes

**Uncertain values.** `ci = 34` is the HAP speaker category value but was not
confirmed against the Apple TV; if a device rejects the TXT record, re-cut
TASK-047 with the observed value and a `DEC-###`. The `SETUP` reply port
ownership and the exact binary-plist field names are provisional because no
real capture exists; TASK-050 injects the port provider, and TASK-060 is where
real ports are bound. Device evidence may require a new decision, not a silent
change.

**Timing.** Only an NTP responder is cut. `SYNC` semantics and PTP are not
evidenced; add them only after a sanitized Apple TV capture shows NTP is not
enough.

**FairPlay boundary.** `StreamKey` remains the 16-byte FairPlay artifact.
`shk` is a separate 32-byte `PayloadKey`. Conflating them would be fake crypto
and must fail review (`DEC-027`).
