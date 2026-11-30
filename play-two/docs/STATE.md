# STATE — PlayTwo

> Resume point; history belongs in the role journals. Keep under 40 lines.

**Updated:** 2026-11-30 · **Phase:** build (increment 3) · **Active feature:** FEAT-006 (approved)
**Active task:** TASK-035 (FEAT-006, in-progress, attempt 2, rework) — play PCM on phone speaker

## Status

FEAT-005 code/task level complete (TASK-022..028 PASS; DEC-016 stubs + DEC-020 placeholder). FEAT-006 (ALAC playback, SPEC v1.1) approved/broken down (TASK-029..037). TASK-029..034 PASS. R2 high-water **122/0** (clean, 2026-11-30); owner added 5 FairPlay tests, so the bundle is now 127 tests and QA will set the new high-water on the first clean run. Owner FairPlay implementation committed `0817aad`, hands-off per DEC-022; public history pushed at `b1015c5`, FairPlay byte-identical. Mac bridge up (disk ~99% full — watch space).

## Next action

Continue FEAT-006 loop one task at a time: **TASK-035** attempt 2 rework is in progress after attempt 1 failed with three AVAE `SetFormat -10868` errors at `AudioOutput` construction; `AudioOutputTests` now 3/0 but the full bundle crashed in unrelated HAP/RTP/RTSP suites, so a clean rerun is in flight → QA → G4/commit/push, then TASK-036/037. FEAT-010 (HAP `_hap._tcp` discovery) remains the pairing/S2 blocker and should be prioritized once scheduled/approved. S2a/S2b still pending human observation on iPhone 6s. Device "unable to connect" from another phone is expected at this increment (no HAP discovery, RTSP SETUP unwired, FairPlay stub per DEC-016); owner decision 2026-11-30: keep build loop, flag as expected.

## Blocker

Pairing blocked on device: PlayTwo advertises only `_airplay._tcp`; Home needs `_hap._tcp` (FEAT-010 proposed, not approved/implemented). No real FairPlay material in repo/bundle; stubs only.

## Approved gates

G1 2026-11-15; SPEC v1.1/DEC-019 2026-11-29 · G2/G3 FEAT-005 2026-11-22, FEAT-006 2026-11-29 · G4 TASK-001..033. DEC-015/016/018/019/020/021 accepted; DEC-017 proposed. QQ-011/012 closed.
