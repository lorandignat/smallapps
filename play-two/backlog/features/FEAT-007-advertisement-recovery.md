---
id: FEAT-007
title: Advertisement and listener recovery after a Wi-Fi change
status: proposed
slice: The phone leaves and rejoins the Wi-Fi network, and the Apple TV offers it as a speaker again within 30 seconds, without the app being relaunched.
spec_ref: product/SPEC.md#4-scope-v1
depends_on: [FEAT-001, FEAT-004]
---

# FEAT-007 — Advertisement and listener recovery after a Wi-Fi change

**Demo:** 1. With the app foregrounded, turn Wi-Fi off on the iPhone 6s, wait
for the listener to fail, turn Wi-Fi back on and let the phone rejoin the same
network. 2. On the Apple TV, the phone is offered again as a speaker within 30
seconds, under the configured name, without touching the app. 3. The exported
log shows the listener failure and the successful re-advertisement.

This is the first reliability slice of increment 4 of `DEC-002` ("useful"), and
the owner of success criterion `S6`. SPEC v1.1 (`DEC-019`) adds this recovery
to increment 4: the listener restarts on `.failed`/`.waiting` and re-advertises
without a relaunch. Trace: SPEC §4 increment 4 row, §6 `S6`, `DEC-019`.

**Not broken down in this job.** One feature is broken down at a time
(`DEC-002`); FEAT-005 is the active feature, so this file stays at feature
level until its turn.

## User value

A receiver that silently vanishes after the phone drops off Wi-Fi is a receiver
the owner cannot trust: the failure looks like the app is broken and the only
fix is to reopen it. This slice makes the receiver come back on its own, which
is what "a full listening session with the app never brought to the foreground"
(SPEC §4 increment 4) requires.

## In scope

- [ ] Detect that the listener/network has failed or is waiting (the listener
      enters `.failed` or `.waiting`) and recover without an app relaunch
      (SPEC §4 increment 4, `S6`; `DEC-019`).
- [ ] Restart the listener on the AirPlay port and re-publish the
      `_airplay._tcp` service after the phone rejoins the network, with the
      configured name and the same pairing identity (SPEC §6 `S6`).
- [ ] Re-advertise within 30 seconds of the network returning, with bounded
      retry/backoff so a flapping network does not spin (SPEC §6 `S6`).
- [ ] Leave exactly one live advertisement after recovery — no duplicate or
      stale entry for the same phone.
- [ ] Show the recovering and recovered states on the state screen, and log the
      failure, each retry and the successful re-advertisement (SPEC §4, "A log
      view exportable to a file").

## Out of scope

- Keeping audio playing across the Wi-Fi change — a stream cannot survive its
  transport; this feature recovers the advertisement, not the stream. Mid-stream
  recovery is not claimed.
- Routing to the Bluetooth speaker and background execution — the other
  increment-4 work (`S4`), not this feature.
- Changing the advertised name or its persistence — `FEAT-004`.
- Pairing and the stored pairing identity — `FEAT-003`; recovery must not
  re-pair or change the pairing.
- Now-playing metadata and artwork — `FEAT-008`. Audio-only mirroring —
  `FEAT-009`.
- Adding a framework, SDK, package or tool without a `DEC-###` and human
  approval (`docs/STACK.md`, SPEC §7).

## Acceptance criteria (feature level)

- [ ] **S6 (human).** Given the app is foregrounded on the iPhone 6s and the
      Apple TV currently offers it, when the phone leaves the Wi-Fi network and
      rejoins it, then the Apple TV offers the phone again within 30 seconds,
      under the configured name, without the app being relaunched or
      foregrounded again. Only the human on the device and the Apple TV can
      observe this; no agent may claim PASS from a simulator run.
- [ ] **Recovery (automated).** Given a listener that transitions to `.failed`
      and then to `.waiting` and back to ready, when the recovery logic runs on
      `platform=iOS Simulator,name=iPhone 14,OS=16.2`, then the listener is
      restarted and the service is re-published exactly once per recovery, with
      the configured name and the AirPlay port, with 0 failures.
- [ ] **Backoff (automated).** Given a listener that keeps failing, when
      recovery is attempted repeatedly, then retries are bounded by the backoff
      policy agreed at G3 and a single successful transition stops further
      retries — no unbounded restart loop.
- [ ] **No duplicate advertisement (automated).** Given one completed recovery,
      then exactly one service registration is live; the previous registration
      is withdrawn before the new one is published.
- [ ] **No re-pairing (automated).** Given a stored pairing before the Wi-Fi
      change, when recovery completes, then the pairing identity and stored
      pairing are unchanged.
- [ ] **Regression (automated).** `R2` is ≥ the high-water mark set by
      `FEAT-006`, the `FEAT-001` advertisement checks still pass, and `S5`'s
      graceful-withdrawal behaviour still holds.
- [ ] **No new dependencies or entitlements.** `grep -c 'packages:'
      play-two/project.yml` → `0` unless a `DEC-###` explicitly allows one; no
      multicast entitlement is added.
- [ ] Every task in this feature is `done` with a `qa` verdict of `PASS`.

## Tasks

Not broken down until this feature's turn arrives (`DEC-002`: one feature
broken down at a time; FEAT-005 is active, FEAT-006 is next). No task IDs are
reserved or created for this feature in this job.

| ID | Title | Status |
| --- | --- | --- |
| — | Not yet broken down | — |

## Notes

**Dependency order.** Depends on `FEAT-001`, which built the listener, the
`ServiceAdvertiser` and the foreground-state handling, and on `FEAT-004`, which
owns the configured advertised name this feature must re-publish. It also
assumes `FEAT-003`'s pairing identity is in place but does not depend on it for
its own demo.

**Multicast lock is explicitly NOT adopted (`DEC-019`).** Android's
`WifiManager.MulticastLock` has no iOS equivalent and is not used here. On iOS
the receiver relies on Bonjour through `NWListener` plus the local-network
permission and `NSBonjourServices`; raw multicast would require Apple's
multicast entitlement and is deliberately not requested. No work in this
feature may introduce a multicast entitlement or a raw multicast socket.

**`.failed`/`.waiting` are the trigger, not a design.** `DEC-019` names the
listener states to recover from. The concrete restart/backoff mechanism and its
timing numbers are a task-level decision at G3, pinned by a test, not assumed
in this file.

**`S6` is a human observation.** No simulator run can drop and rejoin the
iPhone 6s's Wi-Fi and observe the Apple TV's speaker list. The log is supporting
evidence only, as with `S2a`/`S2b` and `S3`.

**Kill-switch.** Increment 4 fails if the receiver cannot be kept available
across a Wi-Fi change, and increment 5 is not written on a failed increment 4
(`DEC-002`).
