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
- FairPlay v3 session negotiation and stream-key decryption through vendored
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

The receiver handles the `fp-setup` v3 exchange and the encrypted stream key
that arrives with `SETUP`, using the vendored libplayfair implementation. It
does **not** handle `fp-setup` v2 or the older `rsaaeskey` form, and no DRM keys
or key tables are bundled. The development-only synthetic tone in `FairPlay` is
a placeholder for audible demos, never a claim of decryption. Protected content
such as Apple Music in-app audio or video DRM is out of scope.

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

The test target runs entirely in the simulator; none of its fixtures use real
DRM material. The authoritative regression list is `qa/REGRESSION.md`.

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
- No Apple DRM material is handled; only the public AirPlay audio path is in
  scope, and the synthetic demo tone is explicitly not decryption.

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
  [FD-/RPiPlay](https://github.com/FD-/RPiPlay); its notices are in
  `src/FairPlayC/`.
- [openairplay/airplay-spec](https://github.com/openairplay/airplay-spec) is the
  community protocol reference used throughout the implementation.
