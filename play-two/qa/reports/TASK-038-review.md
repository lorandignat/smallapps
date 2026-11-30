---
id: TASK-038-review
task: TASK-038
feature: FEAT-011
verdict: BLOCKED   # PASS | FAIL | BLOCKED
date: 2026-11-30
attempt: 1
---

# Review — TASK-038 Add the v2 reply provenance notice

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Notice contains all eight literal strings | PASS | Host `grep -F` with all eight `-e` literals → exit 0; per-string counts: shairplay 2, `fairplay_v2` 2, tree 1, blob 1, PhairPlay 2, EstebanKubata/playfair 1, RPiPlay 1, GPL-3.0 3. Full text read at `src/FairPlayC/v2-source-notice.md:1-37`. |
| 2 | Notice is the only new/changed file; `source-notice.md` unchanged | PASS (this task's diff) | `git diff -- play-two/src/FairPlayC/source-notice.md` → empty, exit 0. `git status --short -uall` filtered to developer-owned paths shows exactly one entry: `?? play-two/src/FairPlayC/v2-source-notice.md`. See MINOR finding 2 for the whole-tree caveat. |
| 3 | `grep -c 'packages:'` prints 0; notice names no SDK/package/tool to install | PASS | `grep -c 'packages:' play-two/project.yml` printed `0` (grep exit 1 = no match). Full notice read: it names source repositories, a branch/tree/blob and licence files only; `src/FairPlayC/v2-source-notice.md:37` states "no SDK, package or tool is added." Install-language scan matched only `RPiPlay` (a credit) and that negation line. |
| 4 | Simulator suite's last line `Executed N tests, with 0 failures`, N ≥ 127 | BLOCKED | No such line exists for this attempt: `grep -c -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-038-qa-test.log` → `0`, grep exit 1. The exact test command exited 1 with `ssh: connect to host <build-host> port 22: Connection timed out`, so the Mac-only evidence was never produced. |

Criteria 1-3 are host-verifiable and pass; criterion 4 is a Mac-only step and is unverifiable here, which makes the verdict BLOCKED rather than PASS. Nothing in criteria 1-3 was inferred from the developer's report — every command was re-run independently.

## What I ran

```sh
# Criterion 1 — all eight literals (workspace root)
grep -F -e 'joerg-krause/shairplay' -e 'fairplay_v2' -e 'd5f0953d2380502366592e30a0a59fe3879f3c59' -e '006fd934b01d4d4e34adba9ac4693187bae43ac9' -e 'PhairPlay' -e 'EstebanKubata/playfair' -e 'RPiPlay' -e 'GPL-3.0' play-two/src/FairPlayC/v2-source-notice.md
# exit 0; representative matched lines:
# [joerg-krause/shairplay](https://github.com/joerg-krause/shairplay), branch
# `fairplay_v2`, tree `d5f0953d2380502366592e30a0a59fe3879f3c59`. The specific
# `006fd934b01d4d4e34adba9ac4693187bae43ac9`. The branch and both identifiers
# On that branch, `src/lib/playfair/LICENSE.md` is GPL-3.0 and matches the
# than relying on the repository-level label. The pinned [RPiPlay](https://github.com/FD-/RPiPlay)
# sources in this directory were taken, credits [EstebanKubata/playfair](https://github.com/EstebanKubata/playfair)
# as the original FairPlay library under GPL-3.0. The existing
# `PhairPlay` was used only as an independent cross-check of the v2 reply

# Criterion 2 — empty diff
git diff -- play-two/src/FairPlayC/source-notice.md
# (no output), exit 0
git status --short -uall | grep -vE 'play-two/(journal/(dev|qa)\.md|backlog/|docs/STATE\.md|qa/)'
# ?? play-two/src/FairPlayC/v2-source-notice.md

# Criterion 3 — dependency contract
grep -c 'packages:' play-two/project.yml
# 0  (grep exit 1 = no match)
grep -inE 'install|brew|apt|pod|CocoaPods|SwiftPM|XcodeGen|dependency|SDK|package|carthage|npm|pip' play-two/src/FairPlayC/v2-source-notice.md
# 21:than relying on the repository-level label. The pinned [RPiPlay](https://github.com/FD-/RPiPlay)
# 37:existing GPL-3.0 notice are unchanged; no SDK, package or tool is added.

# Provenance probe — notice facts agree with the spike/decision
grep -rnE 'd5f0953d…|006fd934…|142-byte|GPL-3\.0' play-two/docs/SPIKE-002-fp-setup-v2.md play-two/docs/DECISIONS.md
# play-two/docs/SPIKE-002-fp-setup-v2.md:27: Tree `d5f0953d2380502366592e30a0a59fe3879f3c59`; `src/lib/fairplay_playfair.c` blob `006fd934b01d4d4e34adba9ac4693187bae43ac9`
# play-two/docs/SPIKE-002-fp-setup-v2.md:28: Adds `fply_1`, `fply_2` (142 bytes) … patches `fply_2[13]` from `req[14]`
# play-two/docs/DECISIONS.md:490: (`joerg-krause/shairplay @ fairplay_v2`, tree `d5f0953d`, blob `006fd934`), … its GPL-3.0 playfair licence

# Criterion 4 — ONE check retry, per docs/MAC-BUILD.md §"When the Mac is unreachable"
xcodebuild -version
# check_exit=1
# 20261130T115423Z-check.log:2 ssh: connect to host <build-host> port 22: Connection timed out
# 20261130T115423Z-check.log:3 error: cannot reach agotagabriellanagy@<build-host> over ssh (see /homedir/agent/opencode/apps/20261130T115423Z-check.log)

# Criterion 4 — exact test command, ONE attempt (not a retry loop)
timeout 100 xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' > /tmp/opencode/task-038-qa-test.log 2>&1
# exit 1; /tmp/opencode/task-038-qa-test.log:
# ssh: connect to host <build-host> port 22: Connection timed out
# error: project not found at <workspace>play-two on the Mac — run: rsync -a <project> <build-host>:<build-dir>/
grep -c -E "Executed [0-9]+ tests?, with 0 failures" /tmp/opencode/task-038-qa-test.log
# 0 (grep exit 1) — no summary line
# Archive of my attempt: 20261130T115503Z-test.log:1-3 (header only, no test output)
```

## Findings

1. **BLOCKER** — `backlog/tasks/TASK-038-add-v2-reply-provenance-notice.md:43-45` and `qa/REGRESSION.md:23` (R2) — criterion 4 has no evidence. The required `Executed N tests, with 0 failures` line with N ≥ 127 was never produced because build could not reach the Mac. Repro: run `xcodebuild -version` here → exit 1, `ssh: connect to host <build-host> port 22: Connection timed out`; then run the exact test command → exit 1, `error: project not found at …play-two on the Mac — run: rsync -a <project> <build-host>:<build-dir>/`. Smallest acceptable fix: restore SSH reachability to `<build-host>`, then run `rsync -a <project> <build-host>:<build-dir>/` and `xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-038-test.log`, and quote the final `Executed 127 tests, with 0 failures` (`** TEST SUCCEEDED **`) line into this report. No production-code change is needed for this finding.

2. **MINOR** — `backlog/tasks/TASK-038-add-v2-reply-provenance-notice.md:37-39` — a strictly literal reading of criterion 2 ("the notice is the only new or changed file") is not true of the whole working tree: `git status --short -uall` also lists `M backlog/BOARD.md`, `M backlog/tasks/TASK-038-….md`, `M docs/STATE.md`, `M journal/<role>.md` and eight untracked files under four `qa/scratch-*` directories. All are role-owned (BA/PM/QA/developer-journal) artifacts predating this review, and the task's own "do not touch" list forbids the developer from editing them; the developer's only new source file is the notice. Repro: `git status --short -uall` from the workspace root. Smallest acceptable fix: BA rewords criterion 2 to "the only new/changed file introduced by this task", or cleans the role-owned dirt before G4. Not task-caused and not a code defect.

3. **MINOR** — `journal/<role>.md:2666-2669` — the developer's report says "five non-notice entries" in `git status`, but there are seven non-notice entries (three modified role-owned files plus four untracked `qa/scratch-*` directories, containing eight files under `-uall`). Repro: compare the quoted status block with a fresh `git status --short -uall`. Smallest acceptable fix: correct the count in the journal entry. Reporting accuracy only; it does not change any criterion verdict.

No finding indicates a code defect. No scope violation by this task's diff was found: no source/test/manifest/doc/qa/backlog/script file other than the new notice was written by the developer (the journal entry is explicitly allowed).

## Regressions

Host-runnable static rows: **pass**. `R3` — `packages:` 0, `iOS: "15.0"` at `project.yml:13`, scheme `PlayTwo`, `DEVELOPMENT_TEAM` 0; `R5` — `no skips` and ignore patterns `*.xcodeproj/`, `build/`; `R7` — no `AirPlayReceiver`, `bundleIdPrefix` 0, `CFBundleDisplayName` 0, both generated plists ignored by `play-two/.gitignore:8-9`; `R8` static — features constant at `AirPlayTXTRecord.swift:23`, bit 38 `True`; `R4` static — three routes plus 404 at `HAPServer.swift:134-145`, no `static let response` in `ReceiverListener.swift`.

Mac/suite rows: **blocked, not passed**. `R1` (build), `R2` (full suite, high-water 127/0), `R4`/`R8`/`R9`/`R10`/`R11`/`R12`/`R13`/`R14`/`R15`/`R16`/`R17`/`R18`/`R19`/`R20`/`R21`/`R22`/`R23`/`R24` (unit evidence) and `R6` (one-off mutation probe, not due) could not be re-run because the SSH bridge is down. No row failed and no row was deleted or retired. Per `qa/REGRESSION.md` rules, a blocked row is recorded here, never treated as green.

Added this turn: **R25** — static provenance-notice contract, pass 2026-11-30 (TASK-038). R2's high-water mark stays **127**; no tests were added or changed by this task.

## Unverifiable on this host

The only missing evidence is criterion 4 / R2's Mac-only suite run. Exactly what is missing: a real `xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2'` log whose final matching line is `Executed N tests, with 0 failures` with N ≥ 127, plus `** TEST SUCCEEDED **`. The unblock command sequence is: restore SSH to `agotagabriellanagy@<build-host>:22`, run `xcodebuild -version`, then `rsync -a <project> <build-host>:<build-dir>/`, then the exact test command above. There is no Swift, Xcode or simulator on this host (`docs/STACK.md:49-55`), so no alternative check can substitute. The developer's unchanged code is not evidence of a passing suite.

Also out of scope here, as in earlier tasks: human device/Apple TV observations and iOS 15 device runtime.

## Verdict

Three of four criteria are verified on the host; criterion 4 and the suite half of the regression list require the unavailable Mac bridge, so this task cannot be closed from this host.

**Verdict:** BLOCKED

**Next:** BA to restore the Mac bridge (or obtain pasted build output from the human per the private build notes §"Manual fallback"), then re-run QA with the sync + exact test command above and quote the `Executed N tests, with 0 failures` line with N ≥ 127 into this report. No developer rework is requested: no code defect or scope violation was found. Do not infer a PASS from the unchanged source.
