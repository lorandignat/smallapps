# STATE — PlayTwo

> Resume point; history belongs in the role journals. Keep under 40 lines.

**Updated:** 2026-11-30 · **Phase:** build (increment 3) · **Active feature:** FEAT-006 (approved)
**Active task:** none — FEAT-006 tasks done (TASK-001..037); not S3-ready

## Status

FEAT-005 code/task level complete (TASK-022..028 PASS; DEC-016 stubs + DEC-020 placeholder). FEAT-006 (ALAC playback, SPEC v1.1) approved/broken down (TASK-029..037). TASK-029..037 PASS. R2 high-water **133/0** (clean, 2026-12-05; TASK-037). Owner FairPlay implementation committed `0817aad`, hands-off per DEC-022; public history pushed at `ae48d60`, FairPlay byte-identical (128 kept/5 skipped after TASK-037). Owner chose spike-first for v2: SPIKE-002 done, DEC-023/024 accepted with exact additive file list. Mac bridge up (disk ~99% full — watch space).

## Next action

Owner clarified the target is the **Apple TV**, not Apple Music/iTunes. DEC-026 parks FEAT-011 (v2) and puts the Apple TV `FPLY 03` path first. Next: PM re-cut FEAT-006 because TASK-036/037 still describe the DEC-020 placeholder fallback; then prioritize `_hap._tcp` discovery (FEAT-010) and RTSP `SETUP`/transport instead of `501`. TASK-038 remains blocked: developer's attempt 2 produced 127/0, but QA's independent rerun hit the known `HAPPairSetupTests` async timeout and the next cycle lost SSH again. The notice stays uncommitted; v2 is not on the Apple TV critical path. TASK-036/037 closed at 3/0 and 133/0. FEAT-006 is complete at task level but **not S3-ready**: RTSP `SETUP` still `501`, the 16-byte key is discarded at the hands-off call site, and RTP payload decryption is not cut. Next needs a transport/payload task or a spike (PM) plus a crypto decision; nothing further to dispatch without it. FEAT-010 (HAP `_hap._tcp` discovery) remains the pairing/S2 blocker and should be prioritized once scheduled/approved. S2a/S2b still pending human observation on iPhone 6s. Device "unable to connect" from another phone is expected at this increment (no HAP discovery, RTSP SETUP unwired, FairPlay stub per DEC-016); owner decision 2026-11-30: keep build loop, flag as expected.

## Blocker

Pairing blocked on device: PlayTwo advertises only `_airplay._tcp`; Home needs `_hap._tcp` (FEAT-010 proposed, not approved/implemented). No real FairPlay material in repo/bundle; stubs only.

## Approved gates

G1 2026-11-15; SPEC v1.1/DEC-019 2026-11-29 · G2/G3 FEAT-005 2026-11-22, FEAT-006 2026-11-29, FEAT-011 2026-11-30 · G4 TASK-001..037. DEC-015/016/018/019/020/021/022/023/024/025 accepted; DEC-017 proposed. SPIKE-002 done. QQ-011/012 closed.
