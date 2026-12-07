# WORKSPACE STATE — resume point

> Workspace-level only. Each project has its own `docs/STATE.md`. Under 40 lines.

**Updated:** 2026-12-07 · **Active project:** `play-two`
**Mode:** build — Apple TV native AP2 (DEC-027 / FEAT-012); developer on
deepseek-v4.1-flash-free, other subagents on big-pickle, fall back to
seaglass-alpha-free on all roles when deepseek quota is exhausted
**Shared toolchain:** git under `.tooling/`

## Status

One project, in build. FEAT-003 closed at code/task level (S2a/S2b pending human
observation). FEAT-005 code/task level done (TASK-022..028 PASS; honest FairPlay
stubs per DEC-016). FEAT-006 building increment 3: TASK-029..036 PASS;
TASK-036/037 done at 133/0; FEAT-006 complete at task level, not S3-ready. R2 high-water 133/0. Owner clarified the target is Apple TV, not Apple Music: DEC-026 parks FEAT-011 v2 and puts the Apple TV `FPLY 03` path first. FEAT-006 TASK-036/037 need a PM re-cut because they assume the DEC-020 placeholder; FEAT-010 discovery and RTSP SETUP/transport are the real blockers.
SPEC v1.1 approved (DEC-019): NTP/retransmit in increment 3, advertisement
recovery + DMAP metadata in increment 4, audio-only mirroring in increment 5.
DEC-021 accepted: ALAC decode via AudioToolbox, in-project NTP, retransmit via
Network.framework — no new dependency. pm on deepseek low; developer and qa on
big-pickle (deepseek free quota exhausted).

## Open questions and blockers

QQ-013: Mac SSH down; TASK-038 blocked with QA verdict BLOCKED, FEAT-011 paused until bridge returns. DEC-017 (SRP perf/watchdog) still proposed. S2a/S2b pending human Home-app
observation. Real-phone "unable to connect" is expected at this increment (no
`_hap._tcp` discovery — FEAT-010 proposed; RTSP SETUP unwired; FairPlay stub per
DEC-016); owner decision 2026-11-30: keep build loop, flag as expected.
Owner-supplied FairPlay implementation is in `main` at `0817aad` and hands-off
per DEC-022; no extracted keys or protected media were added.
Provisioning profile expired 2026-11-23; rebuild with `-allowProvisioningUpdates`
regenerates it. Public history scrubbed/pushed at `ae48d60` (DEC-014; after
TASK-036/037); v2 real-sender interop remains unverified until RTSP
SETUP/transport is wired.

## Recent

- 2026-12-05 — TASK-037 PASS (QA 4/4, `PlaybackCoordinatorTests` 3/0, full
  bundle 133/0); committed as `play-two/TASK-037: coordinate reception,
  decoding, playback`. FEAT-006 not S3-ready; transport/payload gap remains.
  Scrubbed `public-history` rebuilt and pushed `ae48d60` (128 kept/5 skipped;
  remote = public-history; no `f1-stream-proxy` paths).
- 2026-12-05 — TASK-036 PASS (QA 4/4, `StreamKeyTests` 3/0, full bundle
  130/0); committed as `play-two/TASK-036: expose the real FairPlay stream key`.
  FEAT-006 re-cut against the real FairPlay path; TASK-037 next.
- 2026-11-30 — Owner chose spike-first + narrow FairPlay exception for v2.
  SPIKE-002 done with pinned upstream blob/GPL-3.0 provenance and exact file
  list; DEC-023/024 accepted. Scrubbed history pushed at `81d01e3` (119 kept,
  5 skipped; README/FairPlay blobs verified, 0 `f1-stream-proxy` paths).
- 2026-11-30 — TASK-035 PASS on attempt 2 (QA 4/4, 3/0, full bundle 127/0);
  committed as `play-two/TASK-035: play PCM buffers through the phone speaker`.
- 2026-11-30 — README provenance credit committed `bc1c2eb`; scrubbed
  `public-history` rebuilt (`8cefa42`, 117 kept/5 skipped) and pushed to
  `origin/main`. README, all checked FairPlay paths and `f1-stream-proxy`
  exclusion verified before push.
- 2026-11-30 — TASK-034 PASS on attempt 2 (one-line CoreAudio qualification),
  3/0 + 122/0 twice; committed `779f3b0`; TASK-035 dispatched.
- 2026-11-30 — owner-supplied FairPlay committed as `0817aad` (hands-off per
  DEC-022); scrubbed `public-history` pushed to `origin/main` at `b1015c5`.
  Every FairPlay path is byte-identical on `main` and `public-history`; only
  `project.yml` has its usual private-comment rewrite. No `f1-stream-proxy`
  commits or paths in the public history.
- 2026-11-30 — owner chose to continue FEAT-006 and treat device connection
  failure as expected for the current increment.
- 2026-11-29 — SPEC v1.1 approved (DEC-019); DEC-021 accepted; ALAC tests 3/0.
- 2026-11-22 — Human approved play-two DEC-015 (QQ-010 closed); leak guard added
  (`play-two/local-secrets/` gitignored).
