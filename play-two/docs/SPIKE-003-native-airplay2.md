# SPIKE-003 — what still stands between PlayTwo and a real Apple TV AirPlay 2 session

- **Owner:** ba
- **Status:** done — evidence gathered from source and public protocol references
- **Timebox:** two working sessions (used: one)
- **Blocks:** any claim that PlayTwo can be selected by the Apple TV and hear audio

## The question

Can PlayTwo reach a working Apple TV → iPhone 6s AirPlay 2 audio session with
only the current code and approved tasks, or does native AirPlay 2 need a
larger transport/security feature before any “until it works” claim?

## Evidence

| Source | Finding | Answers |
| --- | --- | --- |
| `explore` read of `src/**`, `test/**` (file:line in the tool output) | `_airplay._tcp` is published; `_hap._tcp` is absent (FEAT-010 proposed). HAP pair-setup/pair-verify exist but `HAPPairVerify` does not compute X25519 shared secret, `pairVerifySession.key` is not used, `seal`/`open` is unused, and RTSP runs **plaintext**, not HAP-encrypted. | Discovery/security gaps |
| `RTSPRouter.swift` | `/fp-setup` works for `FPLY 03`; `SETUP` decrypts `ekey`, **discards the 16-byte result**, returns `501`. Unknown `RECORD`/`FLUSH`/`TEARDOWN`/`ANNOUNCE`/`PAUSE` return `501`. `StreamTransport.parse` is not wired. No UDP sockets are opened, no `Transport` response, no `Session`, no plist `SETUP` response. | RTSP gap |
| `RTPReceiver.swift`, `RTPPacket.swift` | `RTPReceiver` receives UDP but is not connected to `SETUP`; payload is **not decrypted**. | Payload gap |
| `PlaybackCoordinator.swift`, `StreamKey.swift` | Coordinator contract is proven with an injected `PayloadDecryptor` and `NTPTiming`; **no production decryptor**; `StreamKey` is **16-byte FairPlay output**. It is not constructed in `src`. | Pipeline gap |
| Public protocol reference `airplay-cli` `DESIGN.md` §3/§7 (fetched 2026-12-05) | Native AP2: encrypted RTSP + HAP framing `[2-byte LE length][ChaCha20-Poly1305 + 16-byte tag]`, `X-Apple-HKP:3/4`, session `SETUP` binary plist, `RECORD`, stream `SETUP`, `shk` **32-byte** audio key. Realtime type 96 packet `[12B RTP][ALAC ciphertext][16B tag][8B trailing nonce]`, ChaCha20-Poly1305 key=`shk`, nonce=12B zero except 2-byte RTP sequence at offset 4 native byte order, AAD=RTP header bytes 4..11. Apple TV may require PTP or NTP responder; `RECORD` before stream `SETUP`. | The implemented FEAT-006 shape is not enough |
| `README.md`, `docs/STATE.md` | Public docs already say `SETUP` `501`, no RTSP `SETUP`, no HAP discovery, no `shk`; v3 `fp-setup` + `ekey` is implemented. | No contradictory claim to preserve |

## Proven / disproven / unknown

- **Proven:** TASK-029..037 are valid units against a *fed* packet source; `FPLY 03` setup/handshake/`ekey` decrypt is implemented; no DRM material is in the repo. The playback coordinator and ALAC decode are testable without a real Apple TV.
- **Disproven:** “Apple TV should already work once `ekey` decrypts.” `ekey`→16-byte AES is not the AP2 payload key; `SETUP` still returns `501`; no encrypted RTSP session; no `shk`; no production payload decryptor; no production coordinator wiring; no `RECORD`/`FLUSH`/`TEARDOWN`.
- **Unknown:** exact `SETUP` fields the Apple TV 6s sends; whether it accepts NTP-only or requires PTP; whether it accepts transient `X-Apple-HKP:4` on this receiver; exact `features` adjustments needed; real-world `shk`/`ekey` interop; whether the owner-supplied vendored FairPlay is interoperable on real Apple TV. **What it would take:** a Mac + iPhone 6s + Apple TV on the same Wi-Fi, HAP pairing, and a sanitized packet capture/log of `GET /info`, pairing, `SETUP`, `RECORD`, first RTP packets. No agent can run that here.

## What cannot be settled here

No iPhone 6s, no Apple TV, no Mac reachable reliably for a device run, no Apple account/profile renewal, and no real capture. The honest result is **blocked at hardware observation**, not “all works.”

## Options

| Option | What it means | Risk |
| --- | --- | --- |
| A (recommended) | Add a native-AP2 transport feature *before* any claim: finish HAP secure session (X25519/HKDF/ChaCha20-Poly1305 RTSP framing), add `_hap._tcp`, implement `SETUP`/`RECORD`/`FLUSH`/`TEARDOWN` binary-plist + `Transport`, extract `shk` as a **32-byte** payload key separate from `StreamKey`, add ChaCha20-Poly1305 RTP type-96 decryptor, wire `PlaybackCoordinator` + `AudioOutput`, then NTP/PTP responder. | Large; must not be faked; requires human device evidence. |
| B | Stop here; keep FEAT-011 v2 parked; report FEAT-006 complete at task level and honest `S3` not met. | No fake working claim; user does not get Apple TV audio. |
| C | Add only FEAT-010 `_hap._tcp` discovery. | Helps Home app, not proof of Apple TV audio; does not remove `SETUP` 501. |

## Recommendation

Choose B for honesty right now, and treat A as a **new feature requiring PM breakdown + explicit scope**. Do not claim “until it works” from the current backlog. One concrete correctness finding is worth recording before any AP2 task: current `StreamKey` is 16-byte FairPlay output, while AP2 payload `shk` is 32-byte; conflating them would ship fake crypto. What would change my mind: a sanitized real capture showing PlayTwo receives `SETUP` and a first encrypted RTP packet on the actual Apple TV/iPhone 6s, which would turn the unknowns above into concrete fields.

## Exit

No new `DEC-###` is added because no design choice is being made; this spike recommends pausing. If the owner authorises native-AP2 transport, PM should cut FEAT-012 with tasks for HAP-secure RTSP, discovery, SETUP/RECORD transport, `shk`+RTP ChaCha20-Poly1305, production wiring, NTP/PTP, and human S3 verification. No FairPlay file is edited by this spike.
