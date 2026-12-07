# PlayTwo

PlayTwo turns an iPhone into a small, software AirPlay 2 audio receiver. The
phone advertises on the local network, accepts HomeKit-style pairing, negotiates
a FairPlay session, and plays decoded AirPlay audio through the device's own
speaker. It is a personal, sideloaded experiment for hardware you own — not a
product, and not a way to play DRM-protected content.

| | |
| --- | --- |
| Current phase | Build — increment 3 (audible streaming) |
| Platform | iOS 15.0+, Swift 5, SwiftUI, `Network.framework`, CryptoKit |
| Project definition | `product/SPEC.md` (v1.1) |
| Authoritative status | `docs/STATE.md`, `backlog/BOARD.md` |

## What it does today

Implemented and covered by unit tests:

- `_airplay._tcp` advertisement on the AirPlay port with a device identity and
  feature mask, plus a TCP listener that answers connections.
- HAP pairing primitives (SRP-3072, Ed25519, TLV8) and pairing endpoints with
  persistence, so the accessory can be added and recognised across launches.
- HTTP/1.1 and RTSP/1.0 request routing on one listener. `OPTIONS`,
  `POST /fp-setup` and `SETUP` are answered; unimplemented methods fail closed.
- FairPlay v3 `fp-setup` session negotiation and decryption of the
  FairPlay-wrapped `ekey` into the 16-byte AES stream key, through vendored
  native libplayfair sources derived from RPiPlay. The C sources are unmodified
  and keep their upstream license notices in `src/FairPlayC/`.
- NTP-based playback timing, RTP reception with no-SSRC retransmit requests,
  ALAC frame decoding to PCM, and a bounded jitter buffer with underrun
  accounting.

In progress: connecting those pieces into a live playback path and scheduling
PCM on the phone's speaker. See the board for the exact task state.

Not implemented yet: end-to-end RTSP stream transport, `_hap._tcp` discovery for
the Home app, Bluetooth route selection, Wi-Fi recovery, DMAP metadata and
artwork, and audio-only mirroring. A sender that finds PlayTwo but cannot
complete a handshake is expected at this stage.

## FairPlay scope

The receiver implements the AirPlay 2 FairPlay v3 path end to end at the key
exchange layer: `POST /fp-setup` phase 1 and phase 2, followed by decryption of
the 72-byte FairPlay-wrapped `ekey` from `SETUP` into the 16-byte AES stream key.
That decryption is performed by the vendored RPiPlay-derived libplayfair C core;
no private keys, captured stream keys or protected media are added to the
repository.

This is deliberately narrower than PhairPlay's Kotlin handshake layer. PlayTwo
supports `fp-setup` v3 only; the `fp-setup` v2 branch and the separate AirPlay 1
`rsaaeskey` (RSA-OAEP) path are **not** implemented here. There is no synthetic
audio or placeholder decryption path: the vendored implementation above is the
only FairPlay path. Protected content such as Apple Music in-app audio or video
DRM is not played by this receiver.

## Requirements

- A Mac with Xcode 14.2 or later, XcodeGen and `ios-deploy`.
- An Apple ID and development team configured locally for device builds. No
  account, team identifier or provisioning profile is part of this repository.
- An iPhone on iOS 15.0 or later on the same Wi-Fi network as the sender.
- A sender such as an Apple TV or another iPhone on that network.

## Build and test

From a checkout on the Mac, regenerate the Xcode project after every source
change (`project.yml` is the source of truth):

```sh
xcodegen generate
xcodebuild -project PlayTwo.xcodeproj -scheme PlayTwo \
  -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' test
```

The test target runs entirely in the simulator; none of its fixtures contain
protected media or private keys. The authoritative regression list is
`qa/REGRESSION.md`.

## Install on a device

Configure signing for your own team in Xcode, then build and install:

```sh
xcodegen generate
xcodebuild -project PlayTwo.xcodeproj -scheme PlayTwo \
  -sdk iphoneos -allowProvisioningUpdates \
  -derivedDataPath build build
ios-deploy --bundle build/Build/Products/Debug-iphoneos/PlayTwo.app \
  --id <your-device-udid> --justlaunch
```

`-allowProvisioningUpdates` lets Xcode refresh a development profile when it
expires. Device builds must run in an Aqua login session so `codesign` can reach
the login keychain; an SSH session alone fails with `errSecInternalComponent`.
`xcrun devicectl` does not support iOS 15, so installation uses `ios-deploy`.

## Using the receiver

1. Launch PlayTwo on the iPhone. The screen shows the advertised name.
2. Add the accessory in the Home app if pairing is requested, then select
   PlayTwo as an AirPlay output from the sender.
3. Keep the app in the foreground while the increment-3 playback path is still
   under construction.

Audible playback on a real phone is a human observation; the simulator proves
construction and scheduling only.

## Known limitations

- Experimental software: pairing discovery, live transport and end-to-end audio
  are not complete, so a sender may report that it cannot connect.
- No multi-room grouping with the sender's own output: AP2 timing cannot be held
  over the latency of a Bluetooth route.
- No video is received, decoded or displayed.
- FairPlay v3 key exchange and wrapped-key decryption are implemented, but
  protected content (Apple Music in-app audio, video DRM) is out of scope and
  no private keys or captured stream keys are bundled. The synthetic demo tone
  is explicitly not decryption.

## Layout

```text
product/  idea and approved spec
docs/     state, stack, decisions, questions, spike notes
backlog/  board, features, atomic tasks
qa/       test plan, regression list, per-task verdicts
src/      application, networking, HAP, RTSP, audio and vendored C
test/     unit tests colocated by feature
journal/  one log per role
```

The workspace process, gates and agent roles are described in the workspace
`README.md` and `docs/PROCESS.md`. Architecture notes live in `docs/DESIGN.md`.

## References and credits

- `docs/SPIKE-001-airplay2.md` records the protocol feasibility work and its
  sources.
- The vendored FairPlay C code comes from
  [FD-/RPiPlay](https://github.com/FD-/RPiPlay) at commit
  `64d0341ed3bef098c940c9ed0675948870a271f9`; its notices are in
  `src/FairPlayC/`. RPiPlay credits the original FairPlay library,
  [EstebanKubata/playfair](https://github.com/EstebanKubata/playfair) (GPL-3.0),
  and [Juho Vähä-Herttua's ShairPlay](https://github.com/juhovh/shairplay) for
  FairPlay support based on it.
- [openairplay/airplay-spec](https://github.com/openairplay/airplay-spec) is the
  community protocol reference used throughout the implementation.
