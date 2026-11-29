# WORKSPACE STATE — resume point

> Workspace-level only. Each project has its own `docs/STATE.md`. Under 40 lines.

**Updated:** 2026-11-29 · **Active project:** `play-two`
**Mode:** build — FEAT-005 loop (TASK-027 in progress); SPEC v1.1 approved
**Shared toolchain:** git under `.tooling/`

## Status

One project, in build. FEAT-003 closed at code/task level (S2a/S2b pending human
observation). FEAT-005 G2/G3 approved; TASK-022..024,026 PASS (bundle 93/0).
QQ-012 resolved as DEC-016: the FairPlay layer is an honest stub over injected
bytes (`notImplemented`), no fake crypto, no external library, no file loading.
TASK-027 (boundary stub) is in the dev → QA loop; TASK-028 is next.
SPEC v1.1 approved at G1 (DEC-019): NTP/retransmit in increment 3, advertisement
recovery + DMAP metadata in increment 4, audio-only mirroring in increment 5.
QQ-011 (ALAC decode route) still needs a DEC before FEAT-006 G3.

## Open questions and blockers

QQ-011 (ALAC decode route) needs DEC before FEAT-006 G3. DEC-017 (SRP
perf/watchdog) still proposed. S2a/S2b pending human Home-app observation.
Provisioning profile expired 2026-11-23; rebuild with `-allowProvisioningUpdates`
regenerates it. Public history scrubbed and pushed (DEC-014).

## Recent

- 2026-11-29 — SPEC v1.1 approved (DEC-019); subagents moved to deepseek v4.1
  flash low; DEC-016 recorded; public-history pushed.
- 2026-11-22 — Human approved play-two DEC-015 (QQ-010 closed); leak guard added
  (`play-two/local-secrets/` gitignored).
- 2026-11-22 — TASK-026 PASS (FEAT-005, attempt 2, 93/0, R2 93).