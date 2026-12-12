# DECISIONS — Relay

Append only. Reverse a decision with a new entry, never by editing the old one.
Workspace-level decisions live in `../../docs/DECISIONS.md`.

```md
## DEC-001 — <title>
- date: YYYY-MM-DD
- status: proposed | accepted | superseded by DEC-###
- owner: ba
- context: what forced a choice
- decision: what we chose
- consequences: what it costs, what it enables
```

---

## DEC-001 — Build the AirPlay 2 receiver as a sideloaded iOS app

- date: 2026-11-15
- status: accepted
- owner: ba (human decision)
- context: The product goal is an iPhone 6s that receives AirPlay 2 from an Apple
  TV and forwards audio to a Bluetooth speaker, with Home app entry. SPIKE-001
  established that AP2 receiving is software-feasible (five implementations), that
  a software receiver can be added to the Home app on iOS 15.3, and that no iOS
  implementation exists. The two real risks are iOS background discovery and
  FairPlay key material, which is extracted DRM.
- decision: Attempt the iOS AP2 receiver anyway. Personal use, sideloaded to the
  owner's own iPhone 6s; not for distribution and not for the App Store, because
  of the FairPlay key material.
- consequences: 3-4 months of work with an early kill-switch at the discovery
  phase; no App Store path ever; every iOS upgrade can break it; the phone must
  stay on a sideloading routine (7-day resign on a free account, annual on a paid
  one). Accepted by the human with the risk stated.
- revisit if: discovery cannot be made to work from an iOS app, background audio
  cannot be kept alive, or the DRM exposure becomes unacceptable.

## DEC-002 — Scope ladder: prove one layer at a time

- date: 2026-11-15
- status: accepted (G1, 2026-11-15)
- owner: ba
- context: The full product spans discovery, HAP pairing, FairPlay, buffered
  audio decoding, Bluetooth output and background execution. Building it as one
  milestone would hide failure until month three.
- decision: Four increments, each independently demonstrable:
  1. **Discoverable**: the phone advertises `_airplay._tcp`, appears in the Apple
     TV's speaker list.
  2. **Pairable**: HAP pairing works and the phone can be added to the Home app.
  3. **Audible**: an Apple TV stream decrypts and plays through the phone's own
     speaker.
  4. **Useful**: audio is routed to the paired Bluetooth speaker and the app
     survives backgrounding for a full listening session.
- consequences: v1 is defined as increment 4; multi-room grouping with the Apple
  TV's own output is explicitly out of scope because Bluetooth timing cannot
  support it. Each increment is a kill-switch: if it fails, the next one is not
  written.

## DEC-003 — The advertised name is fixed in increment 1; the settings screen lands in increment 2

- date: 2026-11-15
- status: accepted
- owner: ba
- context: SPEC §4 lists a name settings screen as in v1 but assigns it to no
  increment; FEAT-001 therefore advertises a default name and S1 says "under the
  configured name" (QQ-006).
- decision: Increment 1 advertises the default `AirPlay Receiver`, taken from
  `AppInfo.displayName`. The rename UI belongs to increment 2, where pairing and
  the Home app make a stable, human-chosen name matter.
- consequences: S1 is verified with the default name in increment 1 and
  re-verified with a renamed device when the UI lands. No task is added to
  FEAT-001.

## DEC-004 — S1's disappearance check means a graceful withdrawal, not cache expiry

- date: 2026-11-15
- status: accepted
- owner: ba
- context: S1 says the entry disappears "within 30 seconds of the app being
  killed", but no app code runs after a kill: the Apple TV's Bonjour cache decides
  (QQ-007).
- decision: Verify the half the app controls — backgrounding or stopping the
  receiver withdraws the advertisement promptly (TASK-006) — and record the
  post-kill disappearance as cache expiry, measured once and noted, not as a
  pass/fail on app code. S5 keeps the stale-entry check, which is the part that
  actually matters to the owner.
- consequences: the increment-1 demo measures both, and QA states which one is
  the app's responsibility. S1's wording is read this way until the next G1
  touch, when it can be paraphrased.

## DEC-005 — Simulator destination is `iPhone 16e`; the Mac runs Xcode 26.6

- date: 2026-11-16
- status: accepted
- owner: ba
- context: The Mac has Xcode 26.6 with the iOS 26.5 SDK and no `iPhone 16`
  simulator; the only iPhone-shaped simulator installed is `iPhone 16e`
  (`xcrun simctl list devices available`). Task files and the QA plan were
  written against a guessed name.
- decision: Use `platform=iOS Simulator,name=iPhone 16e` in every verification
  command. The deployment target stays iOS 15.0: it builds with the 26.5 SDK, and
  the 6s is the real target, not the simulator.
- consequences: PM updates the remaining task files; the simulator's iOS is 26.5,
  so passing there proves compilation and unit behaviour, never iOS 15 runtime
  behaviour. Only the 6s does that.
- update (2026-11-22): the build host now runs Xcode 14.2 (14C18) with only an
  iOS 16.2 simulator. Every verification command uses
  `platform=iOS Simulator,name=iPhone 14,OS=16.2`; `iPhone 16e`/`OS 26.5` no
  longer exists here. The deployment target is still iOS 15.0 and the 6s is
  still the real target.

## DEC-006 — The app is called Relay (superseded by DEC-007)

- date: 2026-11-16
- status: superseded by DEC-007
- owner: ba (human decision)
- context: "AirPlay 2 Receiver" was a description, not a name: two words of
  Apple trademark, no identity, and it reads as a component. The name is what
  the Apple TV shows in its speaker list and what the Home app would store, so
  changing it later costs the pairing identity.
- decision: The product is **Relay**. Project directory `relay/`, Xcode target
  and scheme `Relay`, test target `RelayTests`, bundle identifier
  `com.lorand.relay`, displayed name `Relay`. The protocol work is unchanged;
  "AirPlay 2" stays in the documentation as the thing implemented, not as the
  product name.
- consequences: one mechanical rename before the code grows. TASK-010 does the
  code and manifest half; the directory, docs and registry were renamed first.
  Pairing keys do not exist yet, so nothing is invalidated in the Home app.

## DEC-007 — The app is called PlayTwo

- date: 2026-11-16
- status: accepted
- owner: ba (human decision)
- context: DEC-006 chose Relay, which the human rejected: the name has to
  reflect that this is AirPlay 2, not a generic bridge. Nothing had been built
  under the Relay name except the directory and docs, and pairing keys do not
  exist yet, so the cost of changing again was one commit.
- decision: The product is **PlayTwo**. Project directory `play-two/`, Xcode
  target and scheme `PlayTwo`, test target `PlayTwoTests`, bundle identifier
  `com.lorand.playtwo`, displayed name `PlayTwo`. "AirPlay 2" stays in the
  documentation as the thing implemented; "PlayTwo" is the product.
- consequences: same mechanical rename as DEC-006, applied once. TASK-010 does
  the code and manifest half. The name avoids Apple's "AirPlay" trademark while
  still reading as AirPlay 2 to anyone who knows the protocol.

## DEC-008 — Device builds use a free Apple ID

- date: 2026-11-16
- status: accepted
- owner: ba (human decision)
- context: device builds need a signing team. The free tier was chosen over the
  paid programme because this is a personal receiver on one phone, and the cost
  of the free tier — a seven-day profile and a periodic re-sign — is acceptable.
- decision: device builds are signed with a free Apple ID's personal team. The
  account and the team identifier live in local configuration and are not part of
  this repository; nothing about signing is committed.
- consequences: profiles expire weekly, so the app must be rebuilt and reinstalled
  about once a week. The free tier allows three devices and ten app ids per week,
  which is enough here.

## DEC-009 — Default title, glass treatment and auto-advertise

- date: 2026-11-16
- status: accepted
- owner: ba (human decision)
- context: the human's post-G1 requests (see `product/IDEA.md`) needed three
  answers before SPEC v1.1 could be drafted: what the Apple TV shows before
  anyone edits it, whether an approximation of the requested glass look is
  acceptable on iOS 15, and whether advertising is a switch that must be turned
  on or a state the app enters by itself.
- decision: the default advertised title is the phone's own name
  (`UIDevice.current.name`, which reads `<device>` on this device),
  editable in the app (increment 2). The human chose the device name over a
  hardcoded literal because it is simpler and follows the phone if it is
  renamed. The UI may use `ultraThinMaterial` / vibrancy for the glass
  treatment — an approximation, understood as such, not Liquid Glass. The
  receiver advertises as soon as it launches; the on/off control turns it off,
  the default is on.
- consequences: increment 2 carries the title setting, the on/off control and the
  idle-timer work; increment 3 carries the visual treatment, because it needs
  something playing to show. Advertising at launch means the first thing a new
  user sees is the phone already offered to the Apple TV, so the state screen must
  say so plainly, and any failure to advertise must be visible rather than silent.

## DEC-010 — Port-7000 tests run on the iPhone, not the simulator

- date: 2026-11-17
- status: superseded by `DEC-011`
- owner: ba (human decision)
- context: TASK-003 binds TCP 7000 because that is where an AirPlay 2 receiver
  is looked for. On the simulator the listener shares the Mac's network
  namespace, and macOS keeps 7000 for its own AirPlay Receiver: `lsof -nP
  -iTCP:7000 -sTCP:LISTEN` names ControlCenter, and `NWListener` fails with
  `bind … [48: Address already in use]`. The developer proved all four
  behaviours by running the same suite on a free port, so the code is right and
  the destination is wrong.
- decision: tests that need the real port 7000 run on the reference iPhone 6s
  (`xcodebuild test -destination 'id=<udid>'`, routed through the Mac's GUI
  session like every device build). Simulator tests stay for everything that
  does not bind a fixed port. The Mac's AirPlay Receiver is neither disabled nor
  part of the test setup.
- consequences: a port-7000 test cycle needs the phone connected, trusted and
  signed, and takes longer than a simulator run; the seven-day profile applies
  to it. Port-7000 evidence becomes device evidence, which is stronger than a
  simulator claim. `qa/TEST-PLAN.md` keeps the simulator for the general suite
  and names the device wherever port 7000 is the subject.

## DEC-011 — The listener port is injectable; 7000 is the default

- date: 2026-11-17
- status: accepted
- owner: ba (human decision)
- context: `DEC-010` moved the fixed-port tests to the phone because macOS owns
  TCP 7000. That does not work either: Xcode 26.6 refuses to plan any unit test
  on a physical device — `Cannot test target "PlayTwoTests" … Logic Testing
  Unavailable` — so the suite could only run on the simulator, where it is red
  by construction, which takes `R2` down with it for every later task. A second
  blocker is independent of the toolchain: nothing calls the listener until
  TASK-004, so a network check against the phone could not pass in TASK-003 no
  matter where the tests ran.
- decision: `ReceiverListener` takes `port: NWEndpoint.Port = .init(rawValue:
  7000)!`; the app always passes nothing and therefore uses 7000. Unit tests bind
  a free ephemeral port and assert every behaviour there, plus one assertion that
  the default initialiser's port is 7000. The real port 7000 is proven on the
  phone when the listener has a caller (TASK-004 wiring, feature close), not
  before.
- consequences: the simulator suite stays the evidence for unit behaviour and
  `R2` can be green again; the AirPlay port itself moves to an app-level
  observation on the device. No second Xcode is installed and `DEC-010`'s
  device-test path is dropped. Tests must still prove the reply byte for byte,
  two sequential connections, the port-in-use failure and the refusal after
  `stop()` — on a free port, which is the same code path.

## DEC-012 — Discovery is proven on the 6s, not on the simulator

- date: 2026-11-18
- status: accepted
- owner: ba (human decision)
- context: TASK-004 registers the `_airplay._tcp` service on the listener's port,
  7000. On the simulator that port is already held by macOS ControlCenter, so the
  listener never becomes ready, the registration never appears, and a `dns-sd`
  browse run on the Mac shows nothing — the same collision that blocked TASK-003
  attempt 1. The alternatives were to switch the Mac's AirPlay Receiver off before
  every run, or to advertise on a random port under a debug flag, which would prove
  a registration the Apple TV never uses.
- decision: the discovery criterion runs against the signed app on the iPhone 6s,
  with the Mac browsing `_airplay._tcp` on the same LAN. The simulator suite stays
  the unit evidence: it proves the service descriptor (type, name, TXT values) and
  the failure path without needing port 7000. The app-level 7000 check on the
  simulator is dropped, not deferred.
- consequences: TASK-004 needs the device path the bridge already provides
  (`build … iphoneos`, `install`, `ios-deploy --justlaunch`), and the app must be
  in the foreground and the phone unlocked while the browse runs. The free-Apple-ID
  profile expires 2026-11-23, so the check must happen while it is valid; after
  that the app has to be rebuilt. This makes discovery the first thing observed on
  the real hardware, which is S1b, and it remains a human observation for the Apple
  TV's own speaker list.

## DEC-014 — TASK-006 rework scope expansion (clear the listener)

- date: 2026-11-19
- status: accepted
- owner: ba (human decision)
- context: TASK-006 was delivered with `src/Net/ServiceAdvertiser.swift` out of
  scope; QA attempt 1 (FAIL) showed the real-app bug: `start()` no-ops because
  `listener` is never cleared, so returning to the foreground does not republish
  the service and `AppState.status` stays `.stopped`. The unit tests passed only
  because the spy has no `listener` guard, masking the defect.
- decision: the developer's rework clears `self.listener = nil` in
  `listenerChanged(.cancelled)` before `report(.stopped)` (one line in
  `ServiceAdvertiser.swift`). QA attempt 2 passed 5/5 on the suite
  (`Executed 25 tests, with 0 failures`); criterion 2's republish path is
  verified statically. The expansion is recorded so any future re-cut of
  TASK-006 includes it.
- consequences: the task's stated scope is narrower than the code that closed
  it; the only source change beyond TASK-006's normal closure artifacts is the
  one line in `ServiceAdvertiser.swift`.

## DEC-015 — FairPlay v3 key-table supply and injection boundary

- date: 2026-11-22
- status: accepted (human approved 2026-11-22; "lets try, make sure not leakd")
- owner: ba
- context: FEAT-005/TASK-027/028 need FairPlay v3 key-table material to generate
  `Apple-Response` and decrypt the stream key (SPEC §4 increment 3, SPIKE-001).
  SPEC §7 and DEC-001 classify FairPlay key tables as Apple DRM material:
  personal use only, never distributed, never uploaded, never shared. STACK.md
  has no FairPlay dependency; adding one needs a DEC and human approval. Agents
  must not obtain, copy, commit, bundle, upload, or document acquisition of real
  DRM key material.
- decision: Define the boundary, not the DRM material.
  - **Source/format:** the device owner's personally obtained FairPlay v3 key
    table material, supplied out-of-band for personal sideload use only. The
    project does not document acquisition, extraction, or circumvention. At the
    code boundary the key table is treated as an opaque `Data` blob whose byte
    format is whatever the in-project FairPlay v3 implementation consumes; the
    format is pinned by synthetic test fixtures and by the implementation, not by
    a repo-committed real table.
  - **Runtime injection boundary:** production code receives key-table bytes only
    through an explicit injection point (initializer parameter or protocol
    returning `Data`/bytes). No hardcoded repo path, no bundled resource, no
    default real table. For the owner's personal device build, the app may load
    bytes from a local file URL supplied outside the repository/bundle (e.g. a
    user-selected file or a local gitignored configuration path outside source
    control); that path is a runtime configuration choice, never a source
    constant pointing at committed DRM.
  - **Git/distribution exclusion:** no real Apple DRM key table is committed,
    bundled in a distributable artifact, uploaded, attached to reports/logs, or
    copied into the workspace. Any local owner-supplied file used for personal
    testing must live outside the repo or be covered by a gitignore rule; `git
    ls-files` must not show it. CI/build artifacts must not package it.
  - **Tests:** tests use only synthetic/injected fixtures (known-answer bytes
    constructed for the test or small synthetic tables). No test may read a real
    key table from disk unless the human explicitly provides a local,
    non-committed path in an ignored environment; default CI/simulator runs use
    synthetic fixtures only.
  - **Personal use/sideload-only:** unchanged from DEC-001/SPEC §7. Any use that
    distributes the app or key material is out of scope and rejected.
  - **Dependencies:** no new dependency, SDK, tool, or package. The FairPlay v3
    implementation is in-project Swift using Foundation/CryptoKit as allowed by
    `docs/STACK.md`. If implementation later proves a dependency is needed, that
    requires a new DEC and human approval before TASK-027 starts.
- consequences: Human approved 2026-11-22; TASK-027/TASK-028 may proceed against
  the injected-byte boundary with synthetic fixtures only. The human supplies any
  real key table out-of-band on their own hardware; agents must not request,
  search for, download, generate, commit, bundle, upload, or log real FairPlay
  key material. A future DEC is needed if the injection mechanism requires a new
  dependency or if the real-table format forces an interface change.

## DEC-016 — FairPlay v3 boundary stub (not implemented)

- date: 2026-11-29
- status: accepted (human decision)
- owner: ba
- context: TASK-027/028 require FairPlay v3 implementation; real algorithm
  requires secret material that agents must not obtain. Human will supply the
  real Swift implementation later. The boundary interface (functions accepting
  injected keyTable: Data) is needed now so the receiver pipeline can be wired
  and tested honestly.
- decision: Build the FairPlay injection boundary as honest stubs: functions
  accept challenge/keyTable as Data parameters and return a typed
  `FairPlay.Error.notImplemented` error. No fake crypto, no XOR stand-in, no
  external library call, no file loading. Synthetic tests verify boundary
  validation (invalid input → typed error, no crash, no partial output).
- consequences: TASK-027/028 can proceed as boundary stubs. Tests prove the
  interface contract, not interop. No interop claim. No DRM material in repo.
  Human supplies real implementation and material separately. Future DEC needed
  if the real implementation requires a new dependency or interface change.

## DEC-021 — FEAT-006 ALAC decode route: AudioToolbox

- date: 2026-11-29
- status: accepted (human decision, "make it go faster")
- owner: ba
- context: QQ-011 asks which ALAC decode route FEAT-006 uses. STACK.md pins
  Foundation/CryptoKit; any new dependency needs a DEC and human approval. The
  only in-stack decoder on iOS 15 is AudioToolbox's `AudioConverter` (and
  `AVAudioConverter`), which decodes ALAC to PCM without a third-party library.
- decision: FEAT-006 decodes ALAC with AudioToolbox (`AudioConverter`/`AVAudioConverter`),
  in-process, no new dependency. NTP timing uses a small in-project
  implementation over UDP (no external NTP library). UDP retransmit is implemented
  against the AirPlay control port using the existing Network.framework.
- consequences: QQ-011 resolved. No new dependency or SDK. FEAT-006 can be broken
  down. If AudioToolbox proves insufficient (e.g. ALAC packet framing from the
  AirPlay stream), a follow-up DEC is required before adding a decoder.

## DEC-020 — Demo placeholder audio for the FairPlay path

- date: 2026-11-29
- status: accepted (human decision)
- owner: ba
- context: FairPlay v3 is not implemented (DEC-016). The receiver therefore
  produces no audible output during development, which blocks any end-to-end
  listening test. The human wants audible feedback now, without waiting for
  real FairPlay material.
- decision: Add a clearly-marked demo placeholder that returns a synthetic
  audio tone (a short sine wave, generated in code, no external file, no DRM
  material) wherever FairPlay v3 decryption would occur. The placeholder is a
  separate function, never presented as FairPlay output, and carries a
  `// TODO: replace with real FairPlay v3 decryption`. The honest
  `notImplemented` stubs from DEC-016 remain unchanged and keep their tests.
  No fake crypto, no external library, no new dependency.
- consequences: The playback path can produce audible output during development
  and demos. The placeholder must not be mistaken for real interop; it is
  removed or replaced when the real implementation lands. No DRM material in
  repo.

## DEC-019 — SPEC v1.1: reliability, recovery, metadata and audio-only mirroring

- date: 2026-11-29
- status: accepted (human decision at G1, 2026-11-29)
- owner: ba
- context: The human reviewed a list of AirPlay 2 receiver capabilities. Four
  are already satisfied by FEAT-002/FEAT-003 and the current listener; one
  (Android's `WifiManager.MulticastLock`) has no iOS equivalent; the rest are
  real gaps for an audible, reliable receiver. The Apple TV is the only sender.
- decision: Extend the spec to v1.1:
  - **Increment 3 (audible)** gains NTP timing and UDP audio with retransmit
    recovery; they belong to FEAT-006, not a later increment.
  - **Increment 4 (useful)** gains advertisement/listener recovery after a
    Wi-Fi change (restart on `.failed`/`.waiting`, re-advertise without relaunch)
    and now-playing metadata (DMAP) with an album-artwork overlay.
  - **New increment 5** adds audio-only mirroring: AAC-ELD, AAC-LC and ALAC
    realtime streams with independent audio start/stop. **No video** is
    received, decoded or shown.
  - Multicast lock is explicitly **not** adopted: it is an Android API. iOS uses
    Bonjour through `NWListener` plus the local-network permission and
    `NSBonjourServices`; raw multicast would need Apple's multicast entitlement
    and is not used.
- consequences: SPEC v1.1 re-approved at G1. Success criteria S6 (Wi-Fi
  rejoin recovery) and S7 (audio-only mirroring) added. PM cuts the increment-3
  additions into FEAT-006 and adds feature-level entries for increment 4/5.
  No new dependency or SDK is authorised by this DEC; any realtime audio codec
  that is not available through AudioToolbox needs its own DEC.

## DEC-022 — Owner-supplied FairPlay implementation is hands-off

- date: 2026-11-30
- status: accepted (owner directive)
- owner: ba
- context: The owner added their own FairPlay implementation to the working
  tree (Swift session wrapper, C sources, bridging header, RTSP `/fp-setup`
  and `SETUP` handling, and their tests). It is uncommitted at the time of the
  directive. The owner explicitly requires that no agent delete, modify in a
  breaking manner, stub out, or work around it.
- decision: Every FairPlay-related file and the RTSP files changed to carry
  that implementation are a hard no-touch boundary for pm, developer and qa.
  Agents may read them for interface understanding and may include them in
  builds/tests, but must not edit, rename, move, delete, or rewrite them.
  The owner later allowed **additive, non-breaking edits only, outside the
  FairPlay paths**: transport work may add routes to the RTSP files as long as
  no FairPlay code or call site changes, and the BA reviews that diff before
  commit. Commits made by agents name files explicitly; when publishing, the
  owner directed that the implementation be included and that sanitisation
  must not change it. If a build or test fails because of the owner's
  implementation, agents report the failure verbatim; they do not repair or
  bypass it.
- consequences: Work on transport and playback prefers new files. Any change
  that appears to alter FairPlay behaviour is a question for the owner, not an
  assumption. The published history carries the FairPlay sources byte-for-byte
  as the owner wrote them; verification compares each FairPlay path between
  `main` and `public-history`. This decision does not authorise extracting,
  adapting or importing DRM material; DEC-015 and DEC-016 still govern the
  no-fake-crypto rule.

## DEC-023 — Narrow additive exception for `fp-setup` v2

- date: 2026-11-30
- status: accepted (human decision: "Yes, narrow exception")
- owner: ba
- context: The owner asked for `fp-setup` v2 so Apple Music / iTunes RAOP
  senders can complete the handshake. PlayTwo currently accepts only
  `FPLY 03`. DEC-022 makes the owner-supplied FairPlay files hands-off, but a
  v2 path needs a version branch in the session wrapper or the `/fp-setup`
  dispatch. The owner chose a spike first and authorised a narrow exception
  only after the spike names the exact file list.
- decision: Additive, non-breaking edits to the owner-supplied FairPlay files
  are permitted **only** for the v2 work, and only to files named in
  `SPIKE-002-fp-setup-v2.md` and an accepted follow-up DEC. No deletion,
  stubbing, renaming or replacement of the owner-supplied implementation;
  phase 2 and `playfair_decrypt` stay unchanged; v3 behaviour stays
  byte-for-byte equivalent. Any edit is reviewed by the BA against the named
  file list before commit. This does not authorise extracting, importing,
  bundling or logging DRM keys or protected media; DEC-015/016 still govern the
  no-fake-crypto rule. The spike may not edit any FairPlay file.
- consequences: The v2 spike can investigate without touching protected paths.
  Implementation waits for a DEC recording the exact file list and upstream
  reply provenance/licence. If the spike cannot settle provenance or impact,
  v2 stays blocked and FEAT-006 continues with TASK-036/037.

## DEC-024 — `fp-setup` v2 implementation shape and exact additive file list

- date: 2026-11-30
- status: accepted (owner exception DEC-023; BA review after SPIKE-002)
- owner: ba
- context: SPIKE-002 established a pinned public source for the v2 reply
  (`joerg-krause/shairplay @ fairplay_v2`, tree `d5f0953d`, blob `006fd934`),
  its GPL-3.0 playfair licence, and the smallest non-breaking edit shape. The
  upstream branch always replies with a `0x03` phase-2 header; PhairPlay
  states v2 senders expect the request version echoed (`0x02`). No real
  sender is available to settle interop here.
- decision: Implement v2 by additive edits only, using option A from
  SPIKE-002. The exact FairPlay-side file list is:
  1. `play-two/src/FairPlayC/fairplay_playfair.c` — add four v2 arrays and the
     `req[4] == 0x02` setup branch; echo `req[4]` into the phase-2 reply header.
     Do not change the v3 tables or `fairplay_decrypt`.
  2. `play-two/src/RTSP/PlayFairSession.swift` — accept `0x02` in the setup
     and handshake version guards, keeping the mode check; no decrypt change.
  3. `play-two/test/FairPlayV2Tests.swift` — new test file for v2 and v3
     byte-for-byte behaviour.
  4. `play-two/src/FairPlayC/v2-source-notice.md` — new provenance/GPL-3.0
     notice naming the branch, PhairPlay and `EstebanKubata/playfair` via
     the pinned RPiPlay commit. `source-notice.md` is not edited.
  Phase 2 and `playfair_decrypt` are otherwise unchanged. No new dependency,
  no key extraction, no bundled private keys or protected media. The BA
  reviews the diff against this list before any commit.
- consequences: PM may cut a feature/task with these files and the v2/v3
  byte-level criteria. The only unresolved risk is real-sender acceptance of
  the `0x02` phase-2 header; if a device rejects it, revisit with evidence and
  a new DEC rather than an unverified change. v3 behaviour must remain
  byte-for-byte identical in tests.

## DEC-025 — Schedule FEAT-011 ahead of FEAT-006

- date: 2026-11-30
- status: accepted (owner sequencing choice: "Spike first")
- owner: ba
- context: When the owner asked for `fp-setup` v2 they chose the spike-first
  path, knowing FEAT-006/TASK-036 was the next approved task. The spike and
  DEC-024 are now done, and FEAT-011 has five approved tasks. FEAT-006's
  TASK-036/037 remain approved but not started.
- decision: Run FEAT-011/TASK-038..042 next, one task at a time, and resume
  FEAT-006/TASK-036/037 after FEAT-011 closes. TASK-036/037 keep their
  `approved` status and are explicitly queued, not active. The G2 rule "only
  the next feature has tasks" is read as "only the next feature is being
  dispatched"; the queued FEAT-006 tasks are recorded here rather than
  silently dropped.
- consequences: Only one feature is dispatched at a time. If v2 interop fails
  on a real sender, record the evidence with a new DEC before changing the
  header; FEAT-006 is not used as a workaround.

## DEC-026 — Apple TV is the target sender; FEAT-011 v2 is parked

- date: 2026-12-05
- status: accepted (owner directive: "i want to stream from apple tv to it, not
  apple music")
- owner: ba
- context: FEAT-011 was opened for `FPLY 02` RAOP senders such as Apple Music
  and iTunes. The owner's actual goal is an Apple TV AirPlay 2 stream. The
  Apple TV path is `FPLY 03`, which the owner-supplied implementation and
  FEAT-005 already cover; v2 does not advance the Apple TV goal.
- decision: Park FEAT-011/TASK-038..042. Do not spend further build cycles on
  `fp-setup` v2 unless the owner asks for Apple Music/iTunes later. Prioritize
  the Apple TV path: speaker discovery/pairing (`FEAT-010` and the HAP/routing
  gaps), RTSP `SETUP`/transport instead of the current `501`, then
  reception/decoding/playback (FEAT-006, re-cut where its tasks still assume
  the DEC-020 placeholder rather than the owner's real FairPlay
  implementation). No v2 code is committed under this decision.
- consequences: The v2 spike/decisions remain valid and reusable, but v2 is not
  on the critical path. FEAT-006 TASK-036/037 are likely stale: TASK-036 still
  describes the `.notImplemented` placeholder fallback, so PM must re-cut
  FEAT-006 against the real implementation before the next build task.

## DEC-027 — Authorize native AirPlay 2 transport (FEAT-012)

- date: 2026-12-07
- status: accepted (owner directive: "continue with development until it all
  works and i can connect the iphone 6s to apple tv with airplay 2", with the
  Mac reachable again)
- owner: ba
- context: FEAT-006 is complete at task level (133/0) but cannot deliver `S3`:
  RTSP `SETUP` still answers `501`, no transport is bound, the FairPlay `ekey`
  result is discarded at the hands-off call site, and RTP payloads are not
  decrypted. `SPIKE-003` established that finishing the owner's goal requires a
  native AirPlay 2 transport feature, not more tasks inside FEAT-006, and asked
  for explicit scope approval before cutting it.
- decision: Open `FEAT-012` — native AirPlay 2 transport — and authorize PM to
  cut it into atomic tasks, then run the normal build loop. Scope, all within
  existing constraints and no new dependency:
  1. HAP-secure RTSP channel after pair-verify (X25519/HKDF, ChaCha20-Poly1305,
     `[2-byte LE length][ciphertext][16-byte tag]` framing, `X-Apple-HKP`).
  2. `_hap._tcp` accessory advertisement alongside `_airplay._tcp`, with the
     HAP TXT keys, so pairing and discovery work (absorbs FEAT-010).
  3. RTSP `SETUP` (session and stream), `RECORD`, `FLUSH`, `TEARDOWN`,
     `GET_PARAMETER`, `SET_PARAMETER`, `PAUSE`, `ANNOUNCE` as required by a
     native AP2 sender, binary-plist bodies and a real `Transport`/`Session`
     reply instead of `501`.
  4. A 32-byte payload key (`shk`) obtained from `SETUP`, kept strictly separate
     from the 16-byte FairPlay `StreamKey`. No conflation, no fake crypto.
  5. ChaCha20-Poly1305 decryption of type-96 RTP payloads, wired through
     `RTPReceiver` → `PlaybackCoordinator` → `ALACDecoder` → `AudioOutput`.
  6. Timing: NTP responder / `SYNC` first; PTP only if a real Apple TV requires
     it and evidence exists.
  7. Real-device verification on the owner's iPhone 6s + Apple TV as the only
     basis for an `S3` claim.
- consequences: FEAT-012 becomes the active feature; FEAT-010 is folded into it
  and FEAT-011 stays parked. FairPlay files remain hands-off under DEC-022
  unless a later, explicit additive exception is recorded; the `ekey`-derived
  key is not treated as the payload key. No task may claim `S3` without human
  observation on the real hardware. The current `StreamKey` type stays as the
  FairPlay artifact; a separate payload-key type is expected.

## DEC-028 — Remove the synthetic placeholder audio helper

- date: 2026-12-07
- status: accepted (owner directive: the owner supplied the full FairPlay
  implementation and no stubs are to remain)
- owner: ba
- context: `FairPlay.placeholderAudio` was a DEC-020 demo aid that generated a
  synthetic sine tone from an ignored key. It was never on the production
  path: only `FairPlayTests` called it. The real `PlayFairSession` and vendored
  C core have been the only FairPlay implementation since `0817aad`, but the
  leftover helper and its wording made the code look stubbed.
- decision: Delete `FairPlay.placeholderAudio` and its single test. `FairPlay`
  keeps only the `Session`/`Error` aliases to `PlayFairSession`. This is a
  deliberate, owner-directed removal in an otherwise hands-off file under
  DEC-022; no FairPlay algorithm, table or key handling is changed.
- consequences: No synthetic audio path remains in `src/`. `FairPlayTests`
  drops from 7 to 6 cases and the suite total drops by one. `DEC-020` is
  superseded in practice; the QA regression row that still describes the old
  `notImplemented` stubs must be corrected by QA on the next verification.

## DEC-029 — Name the FairPlay session after its PlayFair implementation

- date: 2026-12-07
- status: accepted (owner directive: "if FairPlay.Session is using PlayFair, it
  should be reflected in naming")
- owner: ba
- context: `src/RTSP/FairPlay.swift` was a facade enum whose only content was
  `typealias Session = PlayFairSession` and `typealias Error`. Call sites read
  `FairPlay.Session`, which hides that the owner-supplied PlayFair core does
  the work.
- decision: Remove the facade and call `PlayFairSession` /
  `PlayFairSession.Error` directly in `RTSPRouter` and the tests. No behaviour
  change; this is a rename plus deletion of the now-empty alias file.
- consequences: The type names match the implementation. `FairPlayTests` keeps
  its name because it tests the FairPlay protocol, not the alias.

## DEC-030 — NTP response timestamp fields follow NTP semantics

- date: 2026-12-12
- status: accepted
- owner: ba
- context: TASK-059's context says "origin timestamp copied from request bytes
  40..47, receive and transmit timestamps from the clock", while its
  acceptance criterion 1 says the response's bytes 40..47 equal the request's
  transmit timestamp. Those two sentences cannot both be true: in NTP the
  response's origin timestamp (bytes 24..31) echoes the client's transmit
  timestamp (request bytes 40..47), and the response's transmit timestamp
  (bytes 40..47) comes from the server clock.
- decision: The context sentence and NTP semantics win. Response layout:
  byte 0 `0x24`, origin at 24..31 = request 40..47, receive at 32..39 and
  transmit at 40..47 from the injected clock. QA verifies both fields
  explicitly and records the criterion-1 wording as a task defect to re-cut,
  not a code failure.
- consequences: No code change beyond the implemented NTP semantics; PM
  should reword criterion 1 when TASK-059 is re-cut.
