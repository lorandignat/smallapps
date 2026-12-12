# BOARD — PlayTwo

Owner: `pm`. The single place to see what is happening in this project. The BA
reads it every cycle.

**Updated:** 2026-12-08 · **Phase:** build (native AirPlay 2) · **Active feature:** FEAT-012 — native AirPlay 2 transport (`DEC-027`), 19 tasks TASK-043..061; FEAT-010 folded in, FEAT-011 parked
· **Active task:** none — FEAT-012 code tasks done; TASK-061 awaits human S3 observation

## Features

| ID | Title | Slice (demoable outcome) | Status | Tasks |
| --- | --- | --- | --- | --- |
| FEAT-001 | Discoverable AirPlay 2 receiver | Launch the app: the Apple TV offers the phone as a speaker under the app's name, and port 7000 answers | approved | 10 |
| FEAT-002 (done) | HAP crypto primitives | An SRP-3072 handshake completes between the accessory and a test client and both sides agree on a session key; TLV8 round-trips; an Ed25519 identity key persists across launches | approved | 5 |
| FEAT-003 | HAP pairing endpoints and persistence | The Home app completes "Add Accessory" with the phone and lists it as a speaker, and the pairing survives an app restart | done | 6 done |
| FEAT-004 | Configurable advertised name | The owner sets the advertised name in the app, and the Apple TV and Home app show that name instead of the default | proposed | 0 |
| FEAT-005 | RTSP setup and FairPlay v3 key decryption | An Apple TV RTSP setup completes and FairPlay v3 yields the AES stream key; the phone speaker is still silent | approved | 7 |
| FEAT-006 | Buffered ALAC playback on the phone speaker | With the AES key, a real Apple TV stream is NTP-timed, buffered, ALAC-decoded and heard on the phone's own speaker for 10 minutes without dropping, recovering from brief packet loss | approved | 9 (TASK-029..037) |
| FEAT-007 | Advertisement and listener recovery after a Wi-Fi change | The phone leaves and rejoins Wi-Fi, and the Apple TV offers it again within 30 seconds without relaunching the app | proposed | 0 |
| FEAT-008 | Now-playing metadata and album artwork | While audio plays, the app shows the track's title, artist, album and artwork, updating as tracks change and clearing when the stream ends | proposed | 0 |
| FEAT-009 | Audio-only mirroring (AAC-ELD, AAC-LC, ALAC) | With the Apple TV mirroring, its system audio plays on the phone speaker, and starting/stopping mirroring starts/stops the audio cleanly; no video | proposed | 0 |
| FEAT-010 (superseded) | HAP accessory discovery (_hap._tcp) | Folded into FEAT-012 (`DEC-027`); the Home app path is delivered there | superseded | 0 |
| FEAT-011 | FairPlay fp-setup v2 for Apple Music / iTunes RAOP senders | An Apple Music or iTunes RAOP sender completes an `FPLY 02` `fp-setup` exchange against the phone while existing `FPLY 03` replies stay byte-identical | approved (parked per DEC-026) | 5 |
| FEAT-012 | Native AirPlay 2 transport | An Apple TV completes HAP-secure RTSP, `SETUP`/`RECORD`, timing, and the phone decrypts and plays the type-96 stream | approved | 19 (TASK-043..061) |

FEAT-002/003 are increment 2 (`DEC-002`, pairable); FEAT-004 is the settings
screen listed under "Also in v1" (`SPEC` §4), assigned to increment 2 by
`DEC-003`. FEAT-003 depends on FEAT-002; FEAT-004 depends on FEAT-001.
FEAT-005/006 are increment 3 (`DEC-002`, audible, SPEC §4/S3): FEAT-005 is the
RTSP/FairPlay kill-switch, FEAT-006 owns S3 and is building. FEAT-005 depends
on FEAT-003. Increment 4 (useful) is covered by FEAT-007/008; increment 5
(audio-only mirroring) by FEAT-009, and FEAT-010 closes HAP discovery.
FEAT-011 is an additive v2 extension of increment 3 under `DEC-024`, depends
on FEAT-005 and is broken down into approved TASK-038..042. G2/G3 passed
2026-11-30; `DEC-025` schedules it ahead of the queued FEAT-006 tasks.
FEAT-004 and FEAT-007..009 remain proposed and are not broken down.
FEAT-010 is superseded by FEAT-012 (`DEC-027`); FEAT-012 is approved and
broken down into TASK-043..061.

## Tasks

| ID | Feature | Title | Status | Attempts | Verdict |
| --- | --- | --- | --- | --- | --- |
| TASK-001 | FEAT-001 | Scaffold the XcodeGen app with one unit test | done | 1 | PASS 2026-11-16 |
| TASK-010 | FEAT-001 | Rename the Xcode project to PlayTwo | done | 1 | PASS 2026-11-16 |
| TASK-002 | FEAT-001 | Build the AirPlay TXT record from a stable device id | done | 2 | PASS 2026-11-16 |
| TASK-003 | FEAT-001 | Answer TCP connections on port 7000 | done | 3 | PASS 2026-11-18 (6/6, 2 MINOR); attempts 1-2 BLOCKED |
| TASK-004 | FEAT-001 | Publish the `_airplay._tcp` service | done | 2 | PASS 2026-11-19 — 17/17 simulator, device-proven, R2 high-water 13→17 |
| TASK-005 | FEAT-001 | Show the receiver state on the main screen | done | 1 | PASS 2026-11-19 — 21/21, R9 added |
| TASK-006 | FEAT-001 | Keep the advertisement in step with the foreground state | done | 2 | PASS 2026-11-19 (5/5, attempt 2) |
| TASK-007 | FEAT-001 | Record advertisement events in a diagnostic log | done | 1 | PASS 2026-11-19 (6/6, attempt 1) |
| TASK-008 | FEAT-001 | Export the diagnostic log to a file | done | 2 | PASS 2026-11-20 (4/4, crit. 4 relocated to O6 human observation at FEAT-001 close) |
| TASK-009 | FEAT-001 | Install a signed build on the device | done | 1 | PASS 2026-11-20 (4/5, crit. 5 = O1 human observation) |
| TASK-011 | FEAT-002 | TLV8 codec (encode and decode) | done | 1 | PASS 2026-11-20 — `TLV8Tests` 5/5, suite 38/38 |
| TASK-012 | FEAT-002 | Derive SRP-3072 verifier from setup code and salt | done | 3 | PASS (qa/reports/TASK-012-review.md) |
| TASK-013 | FEAT-002 | SRP-3072 server generates salt and ephemeral B | done | 1 | PASS (qa/reports/TASK-013-review.md) |
| TASK-014 | FEAT-002 | SRP-3072 server verifies client proof and derives session key | done | 1 | PASS (qa/reports/TASK-014-review.md) |
| TASK-015 | FEAT-002 | Ed25519 accessory identity key with Keychain persistence | done | 1 | PASS (qa/reports/TASK-015-review.md) |
| TASK-016 | FEAT-003 | Serve `GET /info` on port 7000, replacing the fixed reply | done | 1 | PASS 2026-11-22 — qa/reports/TASK-016-review.md |
| TASK-017 | FEAT-003 | Expose the pairing state in the pairing store | done | 1 | PASS 2026-11-22 — qa/reports/TASK-017-review.md |
| TASK-018 | FEAT-003 | Complete `POST /pair-setup` (SRP M1–M6) using the SRP primitives | done | 1 | PASS 2026-11-22 — qa/reports/TASK-018-review.md |
| TASK-019 | FEAT-003 | Establish an encrypted session with `POST /pair-verify` | done | 1 | PASS 2026-11-22 — qa/reports/TASK-019-review.md |
| TASK-020 | FEAT-003 | Advertise the paired status in the AirPlay TXT record | done | 1 | PASS 2026-11-22 — qa/reports/TASK-020-review.md |
| TASK-021 | FEAT-003 | Restart survival — show the setup code and paired state on the state screen | done | 1 | PASS 2026-11-22 — qa/reports/TASK-021-review.md |
| TASK-022 | FEAT-005 | Parse an RTSP request line and headers | done | 1 | PASS 2026-11-22 — qa/reports/TASK-022-review.md |
| TASK-023 | FEAT-005 | Answer an RTSP OPTIONS request with 200 OK | done | 1 | PASS 2026-11-22 — qa/reports/TASK-023-review.md |
| TASK-024 | FEAT-005 | Route RTSP requests on the AirPlay port | done | 1 | PASS 2026-11-22 — qa/reports/TASK-024-review.md |
| TASK-025 | FEAT-005 | Decide how FairPlay key tables enter the app | done | 1 | BA 2026-11-22 — DEC-015 proposed, human approval required before 027/028 |
| TASK-026 | FEAT-005 | Parse the FairPlay fields of a SETUP request | done | 2 | PASS 2026-11-22 attempt 2 — qa/reports/TASK-026-review.md |
| TASK-027 | FEAT-005 | Generate Apple-Response from a challenge and test key table | done | 1 | PASS 2026-11-29 — qa/reports/TASK-027-review.md (96/0) |
| TASK-028 | FEAT-005 | Decrypt the stream key with FairPlay v3 and a test key table | done | 1 | PASS 2026-11-29 — qa/reports/TASK-028-review.md (7/0) |
| TASK-029 | FEAT-006 | Parse RTSP SETUP transport ports | done | 1 | PASS 2026-11-29 (unit 3/0; full bundle flaky — Mac sleep) |
| TASK-030 | FEAT-006 | Derive playback timing from NTP packets | done | 1 | PASS 2026-11-29 — qa/reports/TASK-030-review.md (3/0, 109/0) |
| TASK-031 | FEAT-006 | Receive RTP audio packets | done | 1 | PASS 2026-11-29 — qa/reports/TASK-031-review.md (4/0)
| TASK-032 | FEAT-006 | Build retransmit requests for missing packets | done | 1 | PASS 2026-11-29 — qa/reports/TASK-032-review.md (3/0)
| TASK-033 | FEAT-006 | Decode ALAC frames to PCM with AudioToolbox | done | 2 | PASS 2026-11-29 — qa/reports/TASK-033-review.md (3/0, 119/0)
| TASK-034 | FEAT-006 | Buffer audio packets with underrun detection | done | 2 | PASS 2026-11-30 — qa/reports/TASK-034-review.md (3/0, 122/0)
| TASK-035 | FEAT-006 | Play PCM buffers through the phone speaker | done | 2 | PASS 2026-11-30 — qa/reports/TASK-035-review.md (3/0, 127/0) |
| TASK-036 | FEAT-006 | Expose the real FairPlay stream key to the audio pipeline | done | 1 | PASS 2026-12-05 — qa/reports/TASK-036-review.md (3/0, 130/0) |
| TASK-037 | FEAT-006 | Coordinate reception, decoding, playback | done | 1 | PASS 2026-12-05 — qa/reports/TASK-037-review.md (3/0, 133/0) |
| TASK-038 | FEAT-011 | Add the v2 reply provenance notice | blocked | 2 | dev 127/0; QA re-run flaked, then Mac dropped; v2 parked (DEC-026) |
| TASK-039 | FEAT-011 | Add the v2 setup reply branch in fairplay_playfair.c | approved | 0 | — |
| TASK-040 | FEAT-011 | Echo the request version in the phase-2 reply header | approved | 0 | — |
| TASK-041 | FEAT-011 | Accept v2 setup requests in PlayFairSession | approved | 0 | — |
| TASK-042 | FEAT-011 | Accept v2 handshake requests in PlayFairSession | approved | 0 | — |
| TASK-043 | FEAT-012 | Derive the X25519 shared secret in pair-verify | done | 1 | PASS 2026-12-07 — qa/reports/TASK-043-review.md (5/0, 133/0) |
| TASK-044 | FEAT-012 | Derive HAP control-channel keys with HKDF-SHA512 | done | 2 | PASS 2026-12-07 — qa/reports/TASK-044-review.md (135/0) |
| TASK-045 | FEAT-012 | Frame HAP-secure payloads | done | 1 | PASS 2026-12-07 — qa/reports/TASK-045-review.md (139/0) |
| TASK-046 | FEAT-012 | Maintain the HAP secure channel counters and buffering | done | 1 | PASS 2026-12-07 — qa/reports/TASK-046-review.md (143/0) |
| TASK-047 | FEAT-012 | Build the `_hap._tcp` TXT record with setup hash | done | 3 | PASS 2026-12-08 — qa/reports/TASK-047-review.md (153/0; sh + sf corrected) |
| TASK-048 | FEAT-012 | Publish `_hap._tcp` alongside `_airplay._tcp` | done | 1 | PASS 2026-12-08 — qa/reports/TASK-048-review.md (160/0) |
| TASK-049 | FEAT-012 | Switch RTSP to the HAP-secure channel after pair-verify | done | 1 | PASS 2026-12-07 — qa/reports/TASK-049-review.md (148/0) |
| TASK-050 | FEAT-012 | Answer binary-plist SETUP with Transport/Session | done | 2 | PASS 2026-12-08 — qa/reports/TASK-050-review.md (174/0; strict type rework) |
| TASK-051 | FEAT-012 | Route plist SETUP to the transport handler | done | 1 | PASS 2026-12-08 — qa/reports/TASK-051-review.md (179/0; R36; 1 MINOR) |
| TASK-052 | FEAT-012 | Add the 32-byte payload key from SETUP `shk` | done | 2 | PASS 2026-12-08 — qa/reports/TASK-052-review.md (179/0; PayloadKey + TransportSession) |
| TASK-053 | FEAT-012 | Answer RECORD, PAUSE, FLUSH, TEARDOWN | done | 1 | PASS 2026-12-08 — qa/reports/TASK-053-review.md (204/0) |
| TASK-054 | FEAT-012 | Answer GET_PARAMETER, SET_PARAMETER, ANNOUNCE | done | 1 | PASS 2026-12-08 — qa/reports/TASK-054-review.md (204/0) |
| TASK-055 | FEAT-012 | Route the session and parameter RTSP methods | done | 1 | PASS 2026-12-08 — qa/reports/TASK-055-review.md (207/0) |
| TASK-056 | FEAT-012 | Decrypt type-96 RTP payloads with ChaCha20-Poly1305 | done | 1 | PASS 2026-12-12 — qa/reports/TASK-056-review.md (213/0) |
| TASK-057 | FEAT-012 | Use the payload key in PlaybackCoordinator | done | 1 | PASS 2026-12-12 — qa/reports/TASK-057-review.md (214/0) |
| TASK-058 | FEAT-012 | Start and stop the stream pipeline from SETUP/RECORD/TEARDOWN | done | 1 | PASS 2026-12-12 — qa/reports/TASK-058-review.md (224/0) |
| TASK-059 | FEAT-012 | Answer NTP timing requests on the session timing port | done | 1 | PASS 2026-12-12 — qa/reports/TASK-059-review.md (230/0; DEC-030) |
| TASK-060 | FEAT-012 | Wire the production RTSP session to the audio pipeline | done | 1 | PASS 2026-12-12 — qa/reports/TASK-060-review.md (235/0) |
| TASK-061 | FEAT-012 | Observe S3 on the iPhone 6s and Apple TV | proposed | 0 | — |

Dependency order for the build loop: 001 → 010 → 002 → 003 → 004 → 005 → 006 →
007 → 008 → 009. Tasks 002, 003 and 010 all depended only on 001; TASK-010 ran
first among them because every later command names the `PlayTwo` scheme, then
TASK-002 (`done`, `PASS` 2026-11-16), and TASK-003 is `done` (`PASS` 2026-11-18).
TASK-004 is next and is the first task with a visible outcome. TASK-009 is
last because it needs the whole tree and the
exported log for the S5 observation.

Dependency order for FEAT-003: 016 → 017 → 018 → 019 → 020 → 021
(017 needs 016; 018 needs 016+017; 020 needs 017; 021 needs 018+020). All six
are `done` on attempt 1 with QA PASS; G3 was recorded 2026-11-22 and the build
loop ran one task at a time, BA → developer → qa per task.

Dependency order for FEAT-005: 022 → 023 → 024 → (025, 026) → 027 → 028.
023 needs 022; 024 needs 023; 025 needs 024 (decision gate, BA-owned); 026
needs 024 and can run in parallel with 025; 027 needs 025+026 and the
TASK-025 DEC recorded; 028 needs 025+027 and the same DEC. TASK-027/028 are
approved in the backlog but **MUST NOT** be moved to `in-progress` until
TASK-025's FairPlay key-table DEC is recorded and any required human approval
is present. G2/G3 approved 2026-11-22 (BA); TASK-022 is next.

Dependency order for FEAT-006 (approved, G2/G3 2026-11-29; TASK-036/037 re-cut
2026-12-05): 029 → 030 → 031 → (032, 034) → 035 → 036 → 037. 030 and 031 ran
after 029; 032 needs 031; 034 needs 031; 035 needs 033+034; 036 depends on the
FEAT-005 FairPlay boundary (028); 037 integrates 030–036 and runs last.
TASK-029..035 are `done` with QA `PASS`; R2 high-water is **127** after
TASK-035. TASK-036 exposes the 16-byte key from the owner-supplied real
`PlayFairSession` (`FPLY 03`, `DEC-022`); TASK-037 injects it into the
coordinator. The DEC-020 placeholder is a demo helper only, not this feature's
path. TASK-036/037 are `approved` but not startable for `S3`: RTSP `SETUP` still
answers `501`, the key is discarded at the hands-off `RTSPRouter` call site
(`DEC-022`), and no task decrypts RTP payloads (see Blockers).

Dependency order for FEAT-011 (approved, G2/G3 2026-11-30): 038 → 039 → 040 →
041 → 042. 038 records provenance before any upstream bytes are copied; 039
adds the C v2 setup branch, 040 adds the single phase-2 header echo byte, 041
relaxes the Swift setup guard and 042 relaxes the Swift handshake guard and
covers the decrypt flow. 041 needs 039; 042 needs 040 and 041. All five append
to one new `test/FairPlayV2Tests.swift`. No task may start until the BA records
G2/G3; TASK-036/037 stay `approved` and untouched by this breakdown.

Dependency order for FEAT-012 (approved 2026-12-07, `DEC-027`):
043 → 044 → 045 → 046 → 049; 047 → 048;
050 → 051 → 052 → 053 → 054 → 055; 056 → 057;
058 needs 055 + 057; 059 needs 058; 060 needs 058 + 059; 061 needs 060.
049 needs the shared secret (043), control keys (044) and framing (046).
048 is independent of the RTSP chain. 052 lands the 32-byte `PayloadKey`
before any RTP work; 056 decrypts, 057 moves the coordinator seam to the packet
and payload key; 058 starts/stops the pipeline; 059 adds NTP; 060 wires the
production server. TASK-061 is human-only and `S3` is not claimed until it runs.
`TASK-043` is first; no task is `in-progress`.

## Blockers

- **FEAT-006 is not `S3`-dispatch-ready (2026-12-05).** `RTSPRouter.handleFairPlaySetup`
  decrypts the key and answers `501 Not Implemented`; there is no RTSP `SETUP`
  200 / transport binding. The 16-byte key is discarded at that call site, which
  `DEC-022` makes hands-off, and no task decrypts RTP payloads with it. The
  payload-crypto algorithm is also unresolved (AirPlay 2 media is commonly
  ChaCha20-Poly1305 keyed by a `SETUP` `shk`, not the FairPlay AES key). TASK-036/
  037 may be built in isolation but cannot deliver audible `S3` until these are
  cut and the algorithm is recorded.
- **Scripted launch works again.** Xcode 27 ships no iOS 15 developer disk image,
  so `ios-deploy --justlaunch` refused until a 15.7 image was placed in the
  user's `DeviceSupport` directory; it now launches and reports `success`.
- **TASK-004 criterion 4 is proven on the device.** After adding the local-network
  declarations and tapping Allow, `dns-sd -B _airplay._tcp` shows exactly one
  `PlayTwo`, resolving to `<device>.local.:7000`; `nc <device-ip>
  7000` succeeds; a second iPhone offers PlayTwo in its AirPlay picker. The
  simulator suite for the rework still needs a Mac run; the `policyDenied` unit
  test is in the tree. QA is the next step.
- **RESOLVED 2026-11-22 — Agents no longer run on Tidepool Alpha.** The free-pool
  exhaustion no longer applies. (Previously all launches used
  `opencode/tidepool-alpha-free`.)
- **RESOLVED 2026-11-22 — The Mac is online.** The bridge is up (macOS 12.7.6 /
  Xcode 14.2); the earlier ssh and `/dev/tcp` timeouts to `<build-host>` and
  `ro-w2kq9641jp.ts.net` no longer apply. TASK-008 is `done`, not `blocked`.
  All verification uses `platform=iOS Simulator,name=iPhone 14,OS=16.2`.

- `QQ-005` resolved 2026-11-16: the bridge builds and tests on the Mac
  (Xcode 26.6, iOS 26.5 SDK).
- `QQ-008` resolved by `DEC-008` (2026-11-16): the free Apple ID
  `<apple-id>` (team in local configuration as `MAC_TEAM_ID`, never
  committed) signs device builds; profile expires 2026-11-23. TASK-009 is no
  longer blocked.
- The iPhone 6s **is** connected: "<device>", iOS 15.8.8, UDID
  `<udid>`. Build, install and launch were
  proven by hand on 2026-11-16; S1b/S1c/S5 stay the human's observations at
  feature close, not a blocker.
- `QQ-006` resolved by `DEC-003`: increment 1 uses the default name, the rename
  UI is increment-2 work.
- `QQ-007` resolved by `DEC-004`: verify graceful withdrawal; post-kill expiry is
  Bonjour's cache and is measured, not asserted.
- `rsync -a <project> <build-host>:<build-dir>/` does not run `xcodegen`; regenerate on the Mac
  after any `project.yml` change (see FEAT-001 Notes).

## Legend

`proposed → approved → in-progress → in-review → done`, plus `rework`,
`blocked`, `dropped`. A task is `done` only after a `PASS` from `qa` and BA gate
G4. `Attempts` counts developer launches; three means escalate.

## Counts

- features: 3 done (FEAT-001, FEAT-002, FEAT-003) / 12 total; 4 approved (FEAT-005, FEAT-006, FEAT-011 — parked per DEC-026, FEAT-012), 4 proposed (FEAT-004, FEAT-007, FEAT-008, FEAT-009), 1 superseded (FEAT-010, folded into FEAT-012)
- tasks: 46 done / 61 total; FEAT-012 9 done (TASK-043..051), 9 approved (TASK-052..060), 1 proposed (TASK-061, human-only `S3`); FEAT-011 parked: 4 approved (TASK-039..042), 1 blocked (TASK-038)
- blocked: 1 (TASK-038/QQ-013 — v2 parked per DEC-026; QA could not independently reproduce dev's 127/0 before the Mac dropped again; profile expires 2026-11-23; S2a/S2b and v2 sender interop are human observations, not blockers)

## Recent changes

- 2026-12-07 — FEAT-012 opened and broken down under `DEC-027` (native AirPlay
  2 transport): 18 approved atomic tasks TASK-043..060 plus human-only TASK-061
  (`proposed`, owner `ba`). Scope: X25519/HKDF-SHA512/ChaCha20-Poly1305 secure
  RTSP, `_hap._tcp` TXT and publication, binary-plist `SETUP` with
  `Transport`/`Session`, the 32-byte `shk` payload key kept separate from
  `StreamKey`, type-96 RTP decryption, pipeline start/stop, NTP responder and
  real-device `S3`. FEAT-010 marked `superseded` and folded in; its file is
  kept. No source, docs, qa or journal file edited; nothing set `in-progress`.
  Counts: features 11 → 12 (4 approved, 4 proposed, 1 superseded), tasks 42 →
  61 (37 done, 22 approved, 1 proposed, 1 blocked). Open device risks: `ci = 34`,
  provisional `SETUP` port ownership/field names, and `SYNC`/PTP deferred until
  a capture exists.

- 2026-12-05 — FEAT-006 re-cut against the owner's real FairPlay
  (`DEC-022`/`DEC-026`): TASK-036 rewritten from the DEC-020 placeholder/DEC-016
  stub to expose the real `PlayFairSession` 16-byte `StreamKey` (no RTSP edit;
  the call site is hands-off); TASK-037 rewritten to inject that key and wire
  `RTPReceiver` → `AudioBuffer` → `ALACDecoder` → `AudioOutput` with a
  payload-decrypt seam and gap retransmit. Both stay `approved`, `small`.
  FEAT-006 task table synced (029–035 done, 036/037 approved; TASK-030 corrected
  to done) and R2 high-water recorded as **127**. FEAT-006 is **not**
  `S3`-dispatch-ready (RTSP `SETUP` 501, key discarded at the `DEC-022` call
  site, no RTP-payload decryption, payload crypto unresolved); recommend
  FEAT-010 `_hap._tcp` next. Counts unchanged (35 done / 42 total); TASK-038
  stays blocked, FEAT-011 parked.

- 2026-11-30 — PM stand-in breakdown of `SPIKE-002`/`DEC-024`: added FEAT-011
  (FairPlay `fp-setup` v2 for Apple Music / iTunes RAOP senders), `proposed`,
  depending on FEAT-005, with five `proposed` tasks TASK-038..042 in dependency
  order 038 → 039 → 040 → 041 → 042. The tasks carry the pinned v2 setup
  header/length/mode patch, the single phase-2 version-echo byte, v3
  byte-for-byte regression, unsupported-version rejection, the unchanged
  decrypt flow, and the provenance notice; all verification uses the iPhone 14
  / iOS 16.2 simulator destination. G2/G3 checked by the PM stand-in and
  pending BA approval; no task set in-progress, no source/qa/docs/journal file
  edited, TASK-036/037 statuses unchanged. Counts: features 10 → 11, proposed
  5 → 6; tasks 37 → 42, proposed 5. Real-sender interop with the `0x02` phase-2
  header stays the unresolved risk in `SPIKE-002`.

- 2026-11-29 — FEAT-006 approved (G2/G3) and broken down: TASK-029..037 (9 tasks, approved). DEC-021 records ALAC route (AudioToolbox, no new dependency); QQ-011 resolved. FEAT-005 code/task level complete (FairPlay stubs); FEAT-006 build loop starts with TASK-029. Counts: features 2 approved (FEAT-005, FEAT-006); tasks 9 approved.

- 2026-11-29 — FEAT-006 breakdown proposed (G3 pending): added 9 tasks
  TASK-029..TASK-037 (RTSP SETUP transport ports; NTP timing; RTP reception;
  retransmit requests; ALAC decode via AudioToolbox; audio buffering with
  underrun detection; phone-speaker playback; FairPlay call-site wiring using the
  DEC-016 stub + DEC-020 placeholder audio; reception/decoding/playback
  coordinator). FEAT-006 stays `proposed` until BA approves G2/G3. Carried
  caveat: FEAT-005 is code/task level complete (TASK-022..028 done, 96/0) but
  its FairPlay layer is an honest stub (DEC-016) returning `.notImplemented`,
  plus a DEC-020 placeholder audio (synthetic sine tone) for audible demos;
  FEAT-006 builds on that stub boundary and uses the placeholder for audible
  output until the real implementation lands. Counts: tasks 28 → 37 (9
  proposed); features unchanged (3 done / 10 total). No task set in-progress; no
  source/qa/docs/state changed.
- 2026-11-29 — Added FEAT-010 (HAP accessory discovery, `_hap._tcp`), `proposed`, feature-level, no tasks. Closes the gap FEAT-003 left: HAP endpoints exist on port 7000 but no `_hap._tcp` Bonjour service or TXT record was ever published, so the Home app cannot discover the accessory and pairing is impossible on a device. FEAT-010 publishes `_hap._tcp` (id, md, pv, c#, s#, ff, ci, sf, sh) on port 7000 alongside `_airplay._tcp`, computes `sh` from the setup code + salt (FEAT-002), and device-verifies S2. depends_on [FEAT-003]. Counts: features 9→10, proposed 5→6. No task status moved; TASK-027/TASK-028 untouched.
- 2026-11-29 — SPEC v1.1 scope applied at feature level (DEC-019; G1 2026-11-29).
  FEAT-006 amended (still `proposed`, feature level): NTP timing and UDP audio
  with retransmit recovery added to its slice, demo, scope and criteria; trace
  now names SPEC §4 increment 3 (v1.1), §6 S3 and DEC-019. New feature files,
  all `proposed` and **not** broken down: FEAT-007 (advertisement/listener
  recovery after a Wi-Fi change, S6, depends on FEAT-001 + FEAT-004, records
  that Android's multicast lock is NOT adopted), FEAT-008 (now-playing DMAP
  metadata + album artwork, increment 4/SPEC §4, no numbered criterion, depends
  on FEAT-006), FEAT-009 (audio-only mirroring AAC-ELD/AAC-LC/ALAC, no video,
  S7, depends on FEAT-006 + FEAT-007). Dependency order: FEAT-005 → FEAT-006 →
  FEAT-008; FEAT-001/FEAT-004 → FEAT-007 → FEAT-009 (also requires FEAT-006).
  FEAT-006 stays at feature level until FEAT-005 closes (PROCESS §5 step 15).
  Counts line updated (9 features). No task created, no task status moved,
  TASK-027/028 untouched. Note: the paragraph under the Features table still
  says "Increment 4 (useful) has no feature files yet"; this entry supersedes
  that sentence, which awaits a BA-approved board edit.

- 2026-11-22 — Human approved DEC-015 (FairPlay key-table injection boundary,
  QQ-010 unblocked). TASK-027/028 may proceed with synthetic/injected fixtures
  only; no real DRM may be obtained/committed/bundled/uploaded/logged by agents.
  Added `play-two/local-secrets/` to `.gitignore` as leak guard.
- 2026-11-22 — TASK-025 BA decision (DEC-015 proposed): recorded FairPlay v3
  key-table supply/injection boundary in `play-two/docs/DECISIONS.md` (DEC-015,
  proposed, human approval required) and `play-two/docs/QUESTIONS.md` (QQ-010).
  No real DRM key table committed/bundled/uploaded; tests synthetic/injected
  only; no new dependency. TASK-027/028 remain approved but **MUST NOT** start
  until a human approves DEC-015. TASK-026 is next dev task.
- 2026-11-22 — BA G2/G3 approval recorded (backlog only): FEAT-005 approved
  (vertical slice, demoable, dependency-ordered after FEAT-003, traces to SPEC §4
  increment 3 / §6 S3 path, not infra-only). TASK-022..028 approved (G3;
  TASK-025 BA-owned decision task). TASK-022 is next; TASK-027/028 remain
  approved in backlog but **MUST NOT** be moved to `in-progress` until TASK-025's
  FairPlay key-table DEC is recorded and any required human approval is present
  (now recorded as DEC-015 proposed; human approval still required).
  FEAT-004 and FEAT-006 remain proposed. Carried caveat: FEAT-003 S2a/S2b pending
  human observation on the iPhone 6s; human asked to proceed.
- 2026-11-22 — PM increment 3 breakdown (G2/G3 pending): added FEAT-005 (RTSP
  setup and FairPlay v3 key decryption, 7 tasks TASK-022..028, proposed) and
  FEAT-006 (buffered ALAC playback on the phone speaker, feature-level only,
  owns S3, not broken down). FEAT-004 remains proposed and not broken down.
  Carried forward FEAT-003 caveat: S2a/S2b still pending human observation on
  the iPhone 6s; human asked to proceed into increment 3. Recorded open
  questions: QQ-010/TASK-025 FairPlay key-table supply/injection boundary (DEC +
  human approval required; TASK-027/028 must not start before it) and QQ-011
  ALAC decode route (DEC needed before FEAT-006 G3). R2 high-water 81;
  planned FEAT-005 counts 84/87/89/unchanged/92/94/96. No task set in-progress.

- 2026-11-22 — FEAT-003 closed at the code/task level: feature status `done`,
  all six tasks `done` (QA PASS, attempt 1), feature-close review PASS
  (`qa/reports/FEAT-003-feature-review.md`). **S2a/S2b remain pending human
  observations on the iPhone 6s and are not represented as demonstrated**; feature
  file checkboxes reflect the code/task close only. Board counts updated (3 features
  done, 21 tasks done, none active). Stale "Agents run on Tidepool Alpha" and "The
  Mac is offline" blocker rows marked RESOLVED (bridge up, Xcode 14.2; verification
  uses `platform=iOS Simulator,name=iPhone 14,OS=16.2`). PM cleanup applied: TASK-020
  `ServiceAdvertiserTests` count 9 → 4; TASK-021 grep path `src/HAPServer.swift` →
  `src/HAP/HAPServer.swift` and "four from TASK-020" → "four existing AppStateTests
  (TASK-006)". No new features or tasks; IDs unchanged.
- 2026-11-22 — TASK-021 `done` on attempt 1 (QA PASS, 81/0, R2 high-water 81);
  commit `a453eb9`. All FEAT-003 tasks are done; feature close is next. Two LOW
  task-text typos (TASK-021 grep path and "four from TASK-020" label) plus the
  stale TASK-020 `ServiceAdvertiserTests` count and the stale blocker rows above
  (Mac offline / Tidepool Alpha) need a PM cleanup pass.
- 2026-11-22 — PM breakdown of FEAT-003: six tasks added (TASK-016..021,
  `proposed`); FEAT-003 approved (G3 done); feature file updated (Tasks
  section, R4 note names TASK-016). R2 high-water expectations: 62 → 68 → 73 →
  78 → 79 → 81 after TASK-016..021; QA/BA record the actuals.
- 2026-11-18 — TASK-003 `done` on attempt 3 (`PASS` 6/6, 2 MINOR), so FEAT-001
  S1d stays open: nothing constructed the listener yet. TASK-004 is `approved`
  and its scope now includes `src/PlayTwoApp.swift`, which starts the advertiser
  once at launch — without a caller, criterion 4 (the `dns-sd` browse) could not
  be reached, the same trap that blocked TASK-003 twice. Its journal exclusion is
  narrowed to journals other than `journal/<role>.md` (`PROCESS.md` §5 step 10).

- 2026-11-16 — TASK-002 `done` on attempt 2 (`PASS`, 5/5). The rework narrowed
  device-id validation to ASCII `0-9A-F`; the suite is 7 tests in
  `AirPlayTXTRecordTests` and 8 overall. Known minor, unscheduled: the
  fullwidth-letters case at `AirPlayTXTRecordTests.swift:114` is rejected by the
  shape check rather than by the character guard, so it does not pin the guard
  on its own.

- 2026-11-16 — `DEC-008` applied: `QQ-008` answered, so TASK-009 is rewritten as
  one `small` approved task with no `Signing.xcconfig` design. It documents the
  proven device path in `play-two/README.md` only (the four commands, the UDID,
  `ios-deploy` because `devicectl` needs iOS 17, the 2026-11-23 profile expiry);
  the team lives in local configuration as `MAC_TEAM_ID` and is never committed.
  The 6s is connected (iOS 15.8.8). TASK-010 is `done` (`PASS`), so TASK-002 is
  next.
- 2026-11-16 — `DEC-005` and `DEC-007` applied to the backlog; `DEC-006` (Relay)
  is superseded. TASK-010 renamed to `TASK-010-rename-to-playtwo.md` and rewritten
  as one coherent task for the code/manifest half (`depends_on: [TASK-001]`,
  `approved`, `small`): target/scheme `PlayTwo`, tests `PlayTwoTests`, bundle ids
  `com.lorand.playtwo` / `com.lorand.playtwo.tests`, no `CFBundleDisplayName`.
  TASK-002..009 swept: project argument `play-two`, scheme `PlayTwo`, simulator
  `iPhone 16e`, Mac path
  `<build-dir>` — no `Relay` and no
  hyphenated `com.lorand.play-two` remained. TASK-001 is `done` (`PASS`,
  2026-11-16).
- 2026-11-15 — post-G3 gaps closed: TASK-007 gained the `Restart` launch marker
  that S5's log half needs (criterion 4, `EventLogTests` 4 → 5); TASK-009 added
  for the signed device build/install/launch that S1b, S1c and S5 require, and
  marked `blocked` on `QQ-008`.

- 2026-11-19 — TASK-006 `done` on attempt 2 (`PASS`, 5/5, 2026-11-19): the
  rework clears `ServiceAdvertiser.listener` on `.cancelled`, so returning to
  the foreground republishes the advertisement. Board, project state and journal
  updated; commit `play-two/TASK-006: keep the advertisement in step with the
  foreground state`.

- 2026-11-20 — PM breakdown of increment 2: added FEAT-002 (HAP crypto primitives,
  5 tasks TASK-011..015), FEAT-003 (HAP pairing endpoints and persistence, feature
  level), FEAT-004 (configurable advertised name, feature level). Settings screen
  placed in increment 2, not increment 1, per DEC-003 (increment 1 is shipped).
  FEAT-002 is the first feature broken down; FEAT-003/004 stay at feature level.
  Phase → breakdown.

- 2026-11-19 — TASK-007 `done` (`PASS`, 6/6, attempt 1, 2026-11-19): `EventLog`
  records one timestamped line per advertisement event (`Advertising as
  PlayTwo`, `Stopped`, `Advertiser failed`); `AppState.init` records `Restart`
  as the first entry of every launch; storage is in-memory, bounded at 2000
  entries (drop-oldest), appended under `NSLock`; `EventLogTests` grows to 5.
  Board, state and journal updated; regression high-water mark raised 25 → 30
  (`qa/REGRESSION.md` R2, per `qa/reports/TASK-007-review.md`); commit
  `play-two/TASK-007: record advertisement events in a diagnostic log` (wip
  commit `55ca41b`).
