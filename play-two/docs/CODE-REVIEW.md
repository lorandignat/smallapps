# CODE-REVIEW — PlayTwo AirPlay 2 receiver

- **Date:** 2026-12-12
- **Scope:** the AirPlay 2 receive path at `main` after TASK-060
  (`235/0`): discovery and TXT records, HAP pairing/verify, HAP-secure RTSP,
  transport session, RTP receive/decrypt, playback coordinator, audio output,
  NTP timing, production pipeline.
- **Out of scope:** `src/FairPlayC/`, `PlayFairSession`, `FairPlaySetup`
  (owner-supplied, `DEC-022`) — read-only context, no finding asks to change
  them.

Every finding below is either a concrete code defect (with file:line) or an
interop risk that needs a sanitized Apple TV capture before it can be settled.
No S3 claim is made here.

## What holds up

- HAP pair-setup/pair-verify, X25519 shared secret, HKDF-SHA512 control keys
  and ChaCha20-Poly1305 frame handling match the RFC vectors and are tested.
- `PayloadKey` (32 bytes) is a separate type from the FairPlay 16-byte
  `StreamKey`; nothing in the payload path reads FairPlay material.
- The transport session state machine answers 454 without a `Session` header
  before `SETUP` and after `TEARDOWN`, and an invalid `SETUP` does not leave a
  session ready.
- The fairness of the test suite is good: fixture-based ALAC, synthetic RTP,
  injected clocks, no fixed ports in unit tests.

## Findings

Severity: **A** = likely blocks real audio or a real sender; **B** = bug or
real risk; **C** = quality.

### A1. ALAC decoding assumes mono 44.1 kHz

`src/Audio/ALACDecoder.swift:40-41` fix `sampleRate = 44100` and
`channelCount = 1`, and `:52` only accepts the single-channel element tag
`ID_SCE`. AirPlay audio from an Apple TV is commonly ALAC **stereo**; a stereo
packet starts with a channel-pair element (CPE, tag 1), so `inspectHeader`
throws `invalidFrame` and nothing plays. `AudioOutput.defaultFormat` is mono
too, so the whole chain assumes one channel.

The real ALAC magic cookie is carried in the `ANNOUNCE` SDP `fmtp` line
(`a=fmtp:96 <frameLength> <compatibleVersion> <bitDepth> <pb> <mb> <kb>
<numChannels> <maxRun> ... <sampleRate>`), and `RTSPTransportSession` currently
validates SDP but discards it. Fix: parse `fmtp` on `ANNOUNCE`, carry the
cookie to the pipeline, decode with the stream's real channel count, and make
`AudioOutput` accept it. This is the single biggest functional risk.

### A2. The 8 trailing nonce bytes are ignored

`src/Audio/RTPPayloadDecryptor.swift:14-15` builds the nonce from the RTP
sequence only and treats the 8 bytes after the tag as length filler. SPIKE-003
says the same, but if a real Apple TV derives the nonce from those bytes
instead, every packet fails authentication and the app is silent with no
obvious clue. Do not change it speculatively: capture one packet at TASK-061
and settle it with a `DEC-###`.

### A3. Fixed transport ports shared by every session

`src/RTSP/RTSPRouter.swift:39` defaults to `(6000, 6001, 6002)` for every
connection. Two simultaneous senders advertise the same UDP ports, and with
`allowLocalEndpointReuse` both sockets can bind, silently splitting datagrams
between them. If another app owns 6000, the pipeline fails after it has already
promised the port in `SETUP`. Fix: allocate ports per session (bind at `SETUP`
or reserve ephemeral ports) and advertise the allocated values.

### A4. Retransmit is never wired

`src/Audio/PlaybackCoordinator.swift:97` defaults `sendRetransmit` to a no-op,
and `ProductionRTSPStreamPipeline` stores `controlPort`
(`src/RTSP/RTSPStreamPipeline.swift:72`) but never uses it. Lost Wi-Fi packets
are never requested again, and the jitter buffer can never fill a gap. Fix:
read the sender's address and `control_port` from the `SETUP` request/RTSP
connection and send `RetransmitRequest` there.

### A5. The jitter buffer does nothing

`src/Audio/PlaybackCoordinator.swift:199-200` drains the buffer immediately
after every enqueue. A reordered packet is therefore decoded in arrival order
(or dropped), and the documented `depth` window only affects retransmit gap
detection. Fix: a playout pre-roll (hold until `depth` packets or a time
threshold) or timestamp-based scheduling using the NTP timing that is already
answered but unused (`PlaybackTiming` has no caller in `src`).

### A6. AirPlay TXT record is minimal, and the feature mask over-claims

`src/AirPlay/AirPlayTXTRecord.swift:71-79` publishes `deviceid`, `features`,
`model`, `srcvers`, `sf`, `vv`. Real AirPlay 2 receivers also publish `pk`
(accessory public key), `pi`, `flags`, `vn`, `tp`, `vs` and often `am`; a
missing `pk` can stop a sender from pairing. The `features` mask is the HomePod
mask (`:23`) and advertises capabilities this receiver does not implement
(video paths among them); a narrower mask is safer. Needs a capture.

### A7. `GET /info` is a three-field JSON document

`src/HAP/HAPServer.swift:227-232` answers
`{"name", "category", "paired"}`. AirPlay senders expect an info plist with at
least `deviceid`, `features`, `model`, `pk`, `protocolVersion`, `srcvers`,
`vv`, `statusFlags` and `name` (plus audio format/latency keys). This is an
increment-1 artifact; align it with the TXT record values.

### A8. `SETUP` accepts exactly one type-96 stream

`src/RTSP/RTSPTransportSession.swift:298-300` requires exactly one stream of
type 96. SPIKE-003 describes a **session** `SETUP` before the stream `SETUP`;
a session-level plist (no single type-96 stream) is answered 400 and can abort
the whole session. Handle the session `SETUP` shape separately from the
stream `SETUP` once a capture shows the exact fields.

### B1. `controlKeys` is an unsynchronized shared variable

`src/HAP/HAPServer.swift:39` is written on the HAP server queue at `:203` and
read by `RTSPRouter` on its own queue at `:65`. That is a Swift data race, and
it also means one pairing arms every connection on the accessory. Guard it
with a lock (or scope keys to the verified session).

### B2. Plaintext RTSP is still accepted after pairing

`src/RTSP/RTSPRouter.swift:63-110`: when a plaintext RTSP/HTTP request line is
detected, it is served even if `controlKeys != nil`. Once paired, an
unauthenticated LAN peer can still drive `SETUP`/`RECORD`/parameters. Fix:
require the secure channel for RTSP after pairing (keep plaintext for the HAP
pairing endpoints).

### B3. `allowLocalEndpointReuse` on UDP contradicts the comments

`src/Net/RTPReceiver.swift:68` and `src/Net/NTPResponder.swift:78` set it while
the comment claims it "does not let a second responder share a port". With
`SO_REUSEADDR` on UDP, a second socket can bind the same port. Either drop the
flag for UDP or verify exclusivity explicitly.

### B4. Silent pipeline failure

`src/RTSP/RTSPStreamPipeline.swift:115-118`: a failed `coordinator.start()`
stops the pipeline and returns with no state, no log and a `RECORD` 200 already
sent. The sender believes audio is playing. Surface a state/event and, if
possible, fail the `RECORD` response.

### B5. `Session` is always `1`

`RTSPTransportSession.sessionID` is a constant, so two senders get the same
session id. Use a per-connection value.

### B6. Stopping the advertiser does not tear down live connections

`AppState.handleScenePhase` calls `advertiser.stop()` on background, and
`ServiceAdvertiser.stop()` cancels the listener and drops the router and
pairing server. Accepted `NWConnection`s and their per-connection state are
owned by the router's closures, not by the listener, so a started pipeline can
keep playing (and keep UDP ports 6000-6002 bound) after the app went to the
background. On return, the new router's pipeline competes for the same ports.
Fix: the router should track its connections and pipelines and stop them when
the advertiser stops.

### C1. `PlaybackTiming.swift` has eight near-identical initializers

Collapse to one generic initializer (`referenceRTP: some BinaryInteger` or
`Double`) instead of the overload matrix.

### C2. `ALACDecoder` builds a converter per packet

At roughly ten packets per second this is harmless, but a per-stream converter
would be cleaner, and `outputCapacityFrames = expectedFrames + framesPerPacket`
over-allocates a full 4096 frames for every packet.

### C3. `pairVerifySession` is never cleared

`src/HAP/HAPServer.swift:192-216` keeps the session after a successful verify,
so a replayed request 2 can re-arm keys. Clear it after success.

### C4. `AudioOutput.schedule` assumes `Data` alignment

`src/Audio/AudioOutput.swift` binds the raw bytes to `Int16`; `Data` does not
promise 2-byte alignment. Copy into `[Int16]` or use `loadUnaligned`.

### C5. Test hardening from earlier QA findings

- `test/RTPPayloadDecryptorTests.swift` seals with the production
  `nonce(forSequenceNumber:)`, so a nonce byte-order regression would not be
  caught. Pin the literal nonce bytes.
- The NTP UDP round-trip test would silently pass if the bind failed. Assert
  `.listening` before sending, or fail explicitly.

## Suggested order

1. A1 (mono/stereo) and A8 (SETUP shape) before any device run: they decide
   whether audio can reach the decoder at all.
2. A3, A4, A5 and B4 together: they are one "make the pipeline real" change;
   B6 belongs to the same lifecycle work.
3. A6, A7 and A2 after the TASK-061 capture, with a `DEC-###` for each
   protocol value changed.
4. B1, B2, B3, B5, C1-C5 as small hardening tasks.

Nothing here changes FairPlay behaviour, and no finding proposes editing
`src/FairPlayC/`.
