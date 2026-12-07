# STATE — PlayTwo

> Resume point; history belongs in the role journals. Keep under 40 lines.

**Updated:** 2026-12-07 · **Phase:** build (increment 3) · **Active feature:** FEAT-012
**Active task:** FEAT-012 breakdown pending (PM dispatched)

## Status

FEAT-005 code/task level complete (TASK-022..028 PASS; DEC-016 stubs + DEC-020 placeholder). FEAT-006 (ALAC playback, SPEC v1.1) approved/broken down (TASK-029..037). TASK-029..037 PASS. R2 high-water **133/0** (clean, 2026-12-05; TASK-037). Owner FairPlay implementation committed `0817aad`, hands-off per DEC-022; public history pushed at `ae48d60`, FairPlay byte-identical (128 kept/5 skipped after TASK-037). Owner chose spike-first for v2: SPIKE-002 done, DEC-023/024 accepted with exact additive file list. Mac bridge up (disk ~99% full — watch space).

## Next action

DEC-027 (2026-12-07) authorizes **FEAT-012, native AirPlay 2 transport**: HAP-secure RTSP, `_hap._tcp`, real `SETUP`/`RECORD`/`FLUSH`/`TEARDOWN`, a **32-byte `shk`** payload key kept separate from the 16-byte FairPlay `StreamKey`, ChaCha20-Poly1305 type-96 RTP decryption, production wiring, NTP responder, and real-device `S3`. FEAT-010 is folded in; FEAT-011 v2 stays parked. PM is cutting FEAT-012 into atomic tasks; the build loop follows developer → QA → G4 one task at a time. FEAT-006 TASK-029..037 are done at 133/0 but remain **not S3-ready** on their own.

## Blocker

Pairing blocked on device: PlayTwo advertises only `_airplay._tcp`; Home needs `_hap._tcp` (FEAT-010 proposed, not approved/implemented). No real FairPlay material in repo/bundle; stubs only.

## Approved gates

G1 2026-11-15; SPEC v1.1/DEC-019 2026-11-29 · G2/G3 FEAT-005 2026-11-22, FEAT-006 2026-11-29, FEAT-011 2026-11-30 · G4 TASK-001..037. DEC-015/016/018/019/020/021/022/023/024/025 accepted; DEC-017 proposed. SPIKE-002 done. QQ-011/012 closed.
