---
id: FEAT-010
title: HAP accessory discovery (_hap._tcp)
status: superseded
slice: The Home app's "Add Accessory" finds PlayTwo and completes pairing, so the phone is listed as a speaker and paired.
spec_ref: product/SPEC.md#4-scope-v1 (increment 2 / S2)
depends_on: [FEAT-003]
---

# FEAT-010 — HAP accessory discovery (`_hap._tcp`)

Folded into FEAT-012 (DEC-027).

**Demo:** 1. Launch PlayTwo on the iPhone. 2. On another iPhone, open the Home
app → Add Accessory → More options → PlayTwo appears. 3. Enter setup code
`00102003`. 4. PlayTwo appears in Home as a speaker and survives a restart.

This is the missing half of increment 2 (`DEC-002`, pairable) and is what makes
success criterion `S2` actually achievable. `FEAT-003` implemented the HAP
endpoints on port 7000 (`GET /info`, `POST /pair-setup`, `POST /pair-verify`,
pairing persistence) but never published the `_hap._tcp` Bonjour service or its
TXT record, so the Home app cannot discover the accessory and pairing is
impossible on a device today. `FEAT-010` closes that gap. It depends on
`FEAT-003`: the endpoints and pairing state must exist before discovery can
advertise a meaningful accessory. Trace: SPEC §4 increment 2 row, §6 `S2`,
`DEC-002`, `DEC-003`.

**Not broken down in this job.** One feature is broken down at a time
(`DEC-002`); this file stays at feature level until its turn. No task IDs are
reserved or created here.

## User value

The owner wants the phone to be addable from the Home app, not only visible to
the Apple TV. `FEAT-003` made the pairing endpoints answer on port 7000, but
without a Bonjour advertisement the Home app has no way to find them; this
slice makes "Add Accessory" succeed end to end and leaves the phone listed as a
speaker that survives a restart.

## In scope

- [ ] Publish a `_hap._tcp` Bonjour service on the same port as the receiver
      (7000), alongside the existing `_airplay._tcp` registration, with no
      duplicate port binding (one listener, two service advertisements).
- [ ] Build a HAP-compliant TXT record for `_hap._tcp` containing at least:
      `id` (device id), `md` (model), `pv` (protocol version), `c#`
      (configuration number), `s#` (state number), `ff` (feature flags),
      `ci` (category: speaker), `sf` (status flags, reflecting paired/unpaired
      state), and `sh` (setup hash).
- [ ] Compute `sh` (setup hash) from the setup code and the salt produced by
      `FEAT-002` (`TASK-012`), and verify the derivation against the HAP
      specification and a known-answer test.
- [ ] Keep `sf` in step with the pairing store so it reflects the current
      paired/unpaired state (reusing `FEAT-003` `TASK-020`'s semantics).
- [ ] Co-exist with the existing `_airplay._tcp` registration: both services
      resolve to the same host and port, and neither registration cancels or
      shadows the other.
- [ ] Unit tests for the HAP TXT record: field set present, `sf` reflects
      pairing state, `sh` present and matches the derived value.
- [ ] Device verification: the Home app "Add Accessory" flow finds PlayTwo and
      completes pairing on the iPhone 6s.

## Out of scope

- Video, screen video and HLS — non-goal (SPEC §5).
- Home app control beyond adding the accessory (volume/playback control from
  Home) — non-goal (SPEC §5).
- Multi-room grouping with the Apple TV's own output — non-goal (SPEC §5,
  `DEC-002`).
- The HAP crypto primitives (SRP-3072, Ed25519, TLV8) — `FEAT-002`.
- The HAP endpoints and pairing persistence — `FEAT-003`.
- Configurable advertised name — `FEAT-004`.
- RTSP, FairPlay, audio — increment 3 (`FEAT-005`, `FEAT-006`).
- Adding a framework, SDK, package or tool without a `DEC-###` and human
  approval (`docs/STACK.md`, SPEC §7).

## Acceptance criteria (feature level)

- [ ] **S2a (human, device).** Given the app is foregrounded on the iPhone 6s,
      when the human opens the Home app → Add Accessory → More options, then
      PlayTwo appears in the list, selecting it and entering setup code
      `00102003` completes without error, and the phone is listed as a speaker.
      Only the human on the iPhone 6s can observe this; no agent may claim PASS
      from a simulator run.
- [ ] **S2b (human, device).** Given the phone is paired, when the app is killed
      and relaunched, then the Home app still shows it as paired (no re-pair
      prompt) and the app's state screen shows the paired state.
- [ ] **HAP TXT field set (automated).** Given the pairing state and setup code,
      when the HAP TXT record is built on
      `platform=iOS Simulator,name=iPhone 14,OS=16.2`, then it contains `id`,
      `md`, `pv`, `c#`, `s#`, `ff`, `ci`, `sf` and `sh`, each with a non-empty
      value, and `ci` identifies the speaker category.
- [ ] **`sf` reflects pairing state (automated).** Given an unpaired accessory,
      then `sf` reports the unpaired flag; given a paired accessory, then `sf`
      reports the paired flag; the value changes when the pairing store changes.
- [ ] **`sh` present and derived (automated).** Given the setup code
      `00102003` and the salt from `FEAT-002`, when `sh` is computed, then it
      is present in the TXT record and equals the value produced by the verified
      derivation, with a known-answer test pinning the result.
- [ ] **Co-existence (automated/structural).** The `_hap._tcp` registration
      uses the same port as the existing `_airplay._tcp` registration; there is
      one listener on port 7000 and two service instances; publishing one does
      not cancel or replace the other.
- [ ] **Regression (automated).** The increment-1 `_airplay._tcp` advertisement
      checks still pass (`R2` ≥ the high-water mark set by `FEAT-003`), and the
      `FEAT-003` endpoint/pairing checks still pass.
- [ ] **Every task in this feature is `done` with a `qa` verdict of `PASS`.**

## Tasks

Not broken down until this feature's turn arrives (`DEC-002`: one feature
broken down at a time). No task IDs are reserved or created for this feature in
this job.

| ID | Title | Status |
| --- | --- | --- |
| — | Not yet broken down | — |

## Notes

**Why this feature exists.** `FEAT-003` was marked `done` at the code/task level
on 2026-11-22 (all six tasks `PASS`, feature-close review `PASS`), but its
`S2a`/`S2b` are still pending human observation on the iPhone 6s — and, more
fundamentally, the Home app could never reach the endpoints because no
`_hap._tcp` service was ever published. `FEAT-010` is what makes `S2`
actually achievable; it does not re-open `FEAT-003`'s endpoints, it adds the
discovery layer on top of them.

**DEC-017 (SRP perf/watchdog) may be relevant.** If pairing is slow on the
iPhone 6s, the SRP-3072 exchange in `FEAT-003` `TASK-018` could trip a
watchdog or timeout during "Add Accessory"; `DEC-017` (if recorded) governs
that. PM is not choosing a mitigation here; it is flagged for the BA at G2/G3.

**`sh` derivation.** `FEAT-002` `TASK-012` derives the SRP verifier from the
setup code and salt; the same salt feeds `sh`. The exact byte derivation must
be verified against the HAP specification and pinned by a known-answer test
before any task is closed. PM is not asserting the formula here.

**Discovery vs. pairing state.** `sf` must move with the pairing store
(`FEAT-003` `TASK-017`/`TASK-020`), not with a separate flag, so a restart
that reloads the paired state also republishes the correct `sf`. The
`_airplay._tcp` `sf` change from `TASK-020` is the precedent.

**Port binding.** One `NWListener` on 7000 serves both protocols' HTTP traffic;
`_hap._tcp` and `_airplay._tcp` are two `NWBrowser`/service registrations
pointing at that listener. No second socket is opened.

**S2 is a human observation.** As with `FEAT-003` `S2a`/`S2b`, no agent may
claim `PASS` from a simulator run; the log and automated TXT checks are
supporting evidence only.
