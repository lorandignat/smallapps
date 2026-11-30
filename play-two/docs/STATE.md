# STATE — PlayTwo

> Resume point; history belongs in the role journals. Keep under 40 lines.

**Updated:** 2026-11-30 · **Phase:** build (increment 3) · **Active feature:** FEAT-006 (approved)
**Active task:** none — G2/G3 FEAT-011 approved; next TASK-038 (v2 provenance notice)

## Status

FEAT-005 code/task level complete (TASK-022..028 PASS; DEC-016 stubs + DEC-020 placeholder). FEAT-006 (ALAC playback, SPEC v1.1) approved/broken down (TASK-029..037). TASK-029..035 PASS. R2 high-water **127/0** (clean, 2026-11-30; TASK-035 attempt 2). Owner FairPlay implementation committed `0817aad`, hands-off per DEC-022; public history pushed at `81d01e3`, FairPlay byte-identical (119 kept/5 skipped). Owner chose spike-first for v2: SPIKE-002 done, DEC-023/024 accepted with exact additive file list. Mac bridge up (disk ~99% full — watch space).

## Next action

Run the FEAT-011 build loop one task at a time in dependency order: **TASK-038** (provenance notice) → 039 (C setup branch) → 040 (phase-2 echo) → 041 (Swift setup guard) → 042 (Swift handshake guard), each developer → QA → G4/commit/push. FEAT-006/TASK-036/037 stay approved but queued per DEC-025; resume them after FEAT-011 closes. Real Apple Music / iTunes sender interop remains the human's observation. FEAT-010 (HAP `_hap._tcp` discovery) remains the pairing/S2 blocker and should be prioritized once scheduled/approved. S2a/S2b still pending human observation on iPhone 6s. Device "unable to connect" from another phone is expected at this increment (no HAP discovery, RTSP SETUP unwired, FairPlay stub per DEC-016); owner decision 2026-11-30: keep build loop, flag as expected.

## Blocker

Pairing blocked on device: PlayTwo advertises only `_airplay._tcp`; Home needs `_hap._tcp` (FEAT-010 proposed, not approved/implemented). No real FairPlay material in repo/bundle; stubs only.

## Approved gates

G1 2026-11-15; SPEC v1.1/DEC-019 2026-11-29 · G2/G3 FEAT-005 2026-11-22, FEAT-006 2026-11-29, FEAT-011 2026-11-30 · G4 TASK-001..035. DEC-015/016/018/019/020/021/022/023/024/025 accepted; DEC-017 proposed. SPIKE-002 done. QQ-011/012 closed.
