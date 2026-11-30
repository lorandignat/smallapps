# WORKSPACE STATE — resume point

> Workspace-level only. Each project has its own `docs/STATE.md`. Under 40 lines.

**Updated:** 2026-11-30 · **Active project:** `play-two`
**Mode:** build — FEAT-006 loop (TASK-035 done; next TASK-036); SPEC v1.1 approved
**Shared toolchain:** git under `.tooling/`

## Status

One project, in build. FEAT-003 closed at code/task level (S2a/S2b pending human
observation). FEAT-005 code/task level done (TASK-022..028 PASS; honest FairPlay
stubs per DEC-016). FEAT-006 building increment 3: TASK-029..034 PASS;
TASK-035 (PCM playback) done after a clean 127/0 run, TASK-036/037 approved. R2 high-water 127/0.
SPEC v1.1 approved (DEC-019): NTP/retransmit in increment 3, advertisement
recovery + DMAP metadata in increment 4, audio-only mirroring in increment 5.
DEC-021 accepted: ALAC decode via AudioToolbox, in-project NTP, retransmit via
Network.framework — no new dependency. pm on deepseek low; developer and qa on
big-pickle (deepseek free quota exhausted).

## Open questions and blockers

DEC-017 (SRP perf/watchdog) still proposed. S2a/S2b pending human Home-app
observation. Real-phone "unable to connect" is expected at this increment (no
`_hap._tcp` discovery — FEAT-010 proposed; RTSP SETUP unwired; FairPlay stub per
DEC-016); owner decision 2026-11-30: keep build loop, flag as expected.
Owner-supplied FairPlay implementation is in `main` at `0817aad` and hands-off
per DEC-022; no extracted keys or protected media were added.
Provisioning profile expired 2026-11-23; rebuild with `-allowProvisioningUpdates`
regenerates it. Public history scrubbed/pushed at `8cefa42` (DEC-014).

## Recent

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
