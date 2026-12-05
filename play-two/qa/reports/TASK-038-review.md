---
id: TASK-038-review
task: TASK-038
feature: FEAT-011
verdict: BLOCKED   # PASS | FAIL | BLOCKED
date: 2026-12-05
attempt: 3
---

# Review — TASK-038 Add the v2 reply provenance notice

## Criteria

| # | Criterion | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | Notice contains all eight literal strings | PASS | Host `grep -F` with all eight `-e` literals → exit 0; per-string counts: shairplay 2, `fairplay_v2` 2, tree 1, blob 1, PhairPlay 2, EstebanKubata/playfair 1, RPiPlay 1, GPL-3.0 3. Full text read at `src/FairPlayC/v2-source-notice.md:1-37`. |
| 2 | Notice is the only new/changed file; `source-notice.md` unchanged | PASS (this task's diff) | `git diff -- play-two/src/FairPlayC/source-notice.md` → empty, exit 0. `git status --short -uall` filtered to developer-owned paths shows exactly one entry: `?? play-two/src/FairPlayC/v2-source-notice.md`. See MINOR finding 2 for the whole-tree caveat. |
| 3 | `grep -c 'packages:'` prints 0; notice names no SDK/package/tool to install | PASS | `grep -c 'packages:' play-two/project.yml` printed `0` (grep exit 1 = no match). Full notice read: it names source repositories, a branch/tree/blob and licence files only; `src/FairPlayC/v2-source-notice.md:37` states "no SDK, package or tool is added." Install-language scan matched only `RPiPlay` (a credit) and that negation line. |
| 4 | Simulator suite's last line `Executed N tests, with 0 failures`, N ≥ 127 | BLOCKED (inconclusive) | My independent attempt 2 run (`sync` + `xcodegen generate` + exact test command, `20261205T153420Z-test.log`, tee `/tmp/opencode/task-038-qa2-test.log`) did **not** produce the required final line. It progressed to `HAPPairSetupTests` then hit `testCompleteReturnsProofAndKeyAndMarksPaired` async-wait timeout (300 s) and `failed (509.270 seconds)`; the run never completed and `grep -E "Executed [0-9]+ tests?, with 0 failures" ... | tail` returned only per-suite lines up to FairPlayTests (no final bundle summary, no `TEST SUCCEEDED`). The developer-cited earlier log `20261205T151759Z-test.log` does contain `Executed 127 tests, with 0 failures (0 unexpected) in 819.960 (820.037) seconds` and `** TEST SUCCEEDED **` (verified on disk), but my independent re-run could not reproduce a clean pass. The failure is in SRP/HAP pair-setup (unrelated to this doc-only notice), but criterion 4 requires a clean suite line and I cannot claim it from my own run. |

Criteria 1-3 remain verified on the host (unchanged since attempt 1). Criterion 4 is not met by my independent run: the Mac bridge is up, but the suite did not complete cleanly. This is BLOCKED (environmental SRP flake / incomplete evidence), not a code defect in TASK-038's notice.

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

### Attempt 3 (2026-12-05, requested one more clean cycle) — bridge down again

```sh
xcodebuild -version
# exit 1 (retry 1): ssh: connect to host <build-host> port 22: Connection timed out
# log: 20261205T155707Z-check.log
sleep 10 && xcodebuild -version
# exit 1 (single retry, per MAC-BUILD.md): ssh: connect to host <build-host> port 22: Connection timed out
# log: 20261205T155736Z-check.log
# Clean cycle could not be completed; no sync/xcodegen/test run.
```

### Attempt 2 (2026-12-05, Mac bridge restored) — QA independent re-run

```sh
xcodebuild -version
# exit 0
# == host == agotagabriellanagy@Agotas-MacBook-Pro.local / 12.7.6 / x86_64
# == xcode == Xcode 14.2 / Build version 14C18
# log: 20261205T153359Z-check.log

rsync -a <project> <build-host>:<build-dir>/
# ok — log: 20261205T153412Z-sync.log

xcodegen generate
# Created project at <workspace>play-two/PlayTwo.xcodeproj
# log: 20261205T153415Z-run.log

xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-038-qa2-test.log; echo "TEST_EXIT=$?"
# ... build/test ran on iPhone 14 / iOS 16.2 ...
# Test Suite 'ALACDecoderTests' passed ... Executed 3 tests, with 0 failures ...
# ...
# Test Suite 'FairPlayTests' passed ... Executed 7 tests, with 0 failures ...
# Test Suite 'HAPPairSetupTests' started at 2026-12-05 17:35:00.005
# Test Case '-[PlayTwoTests.HAPPairSetupTests testCompleteReturnsNilWhenTheProofIsTampered]' passed (141.015 seconds).
# Test Case '-[PlayTwoTests.HAPPairSetupTests testCompleteReturnsProofAndKeyAndMarksPaired]' started.
# /.../test/HAPPairSetupTests.swift:98: error: ... Asynchronous wait failed: Exceeded timeout of 300 seconds, with unfulfilled expectations: "complete".
# Test Case '-[PlayTwoTests.HAPPairSetupTests testCompleteReturnsProofAndKeyAndMarksPaired]' failed (509.270 seconds).
# Test Case '-[PlayTwoTests.HAPPairSetupTests testRestartReusesTheStoredVerifier]' started.
# (command exceeded local 1200000 ms tool timeout; no final summary line produced)
# archive: 20261205T153420Z-test.log (45284 bytes, ends at the same point)

grep -E "Executed [0-9]+ tests?, with 0 failures|TEST SUCCEEDED|TEST FAILED" /tmp/opencode/task-038-qa2-test.log | tail -15
# (only per-suite 0-failure lines for suites before HAPPairSetupTests; no final "Executed N tests..." bundle line, no TEST SUCCEEDED/FAILED)

# Developer-cited log verified on disk (not my run, but real artifact):
grep -E "Executed [0-9]+ tests?, with 0 failures|TEST SUCCEEDED|TEST FAILED" 20261205T151759Z-test.log | tail -5
# 	 Executed 5 tests, with 0 failures (0 unexpected) in 0.005 (0.007) seconds
# 	 Executed 127 tests, with 0 failures (0 unexpected) in 819.960 (820.035) seconds
# 	 Executed 127 tests, with 0 failures (0 unexpected) in 819.960 (820.037) seconds
# ** TEST SUCCEEDED **
```

## Findings

1. **BLOCKER (evidence gap / pre-existing flake, not a TASK-038 code defect)** — `test/HAPPairSetupTests.swift:98` / criterion 4 — my independent attempt 2 run did not produce the required final `Executed N tests, with 0 failures` line (N ≥ 127). Repro (attempt 2): `rsync -a <project> <build-host>:<build-dir>/ && xcodegen generate && xcodebuild test -scheme PlayTwo -destination 'platform=iOS Simulator,name=iPhone 14,OS=16.2' | tee /tmp/opencode/task-038-qa2-test.log` → suite ran through FairPlayTests (all passing) then `HAPPairSetupTests.testCompleteReturnsProofAndKeyAndMarksPaired` failed with `Asynchronous wait failed: Exceeded timeout of 300 seconds, with unfulfilled expectations: "complete"` (509.270 s) and the run never reached a final bundle summary (`20261205T153420Z-test.log`, 45284 bytes, ends mid-HAPPairSetupTests). The developer-cited log `20261205T151759Z-test.log` *does* show `Executed 127 tests, with 0 failures (0 unexpected) ... ** TEST SUCCEEDED **` (verified on disk), and the TASK-038 diff is documentation-only (`src/FairPlayC/v2-source-notice.md`), so this is not caused by TASK-038. Smallest acceptable fix: re-run the exact test command once more to obtain a clean `Executed 127 tests, with 0 failures` final line (or confirm the SRP timeout is an environmental flake and capture a clean run); if the flake recurs, track the HAPPairSetup async-timeout as its own defect/flake finding.

2. **MINOR** — `backlog/tasks/TASK-038-add-v2-reply-provenance-notice.md:37-39` — a strictly literal reading of criterion 2 ("the notice is the only new or changed file") is not true of the whole working tree: `git status --short -uall` also lists `M backlog/BOARD.md`, `M backlog/tasks/TASK-038-….md`, `M docs/STATE.md`, `M journal/<role>.md` and `qa/scratch-*` / QA-owned files. All are role-owned artifacts predating this review, and the task's own "do not touch" list forbids the developer from editing them; the developer's only new source file is the notice. Repro: `git status --short -uall` from the workspace root. Smallest acceptable fix: BA rewords criterion 2 to "the only new/changed file introduced by this task", or cleans the role-owned dirt before G4. Not task-caused and not a code defect.

3. **MINOR** — `journal/<role>.md:2666-2669` — the developer's report says "five non-notice entries" in `git status`, but the actual count is larger (includes untracked `qa/scratch-*` dirs). Repro: compare the quoted status block with a fresh `git status --short -uall`. Smallest acceptable fix: correct the count in the journal entry. Reporting accuracy only; it does not change any criterion verdict.

No finding indicates a code defect in TASK-038. No scope violation by this task's diff was found: no source/test/manifest/doc/qa/backlog/script file other than the new notice was written by the developer (the journal entry is explicitly allowed).

## Regressions

Host-runnable static rows: **pass**. `R3` — `packages:` 0, `iOS: "15.0"` at `project.yml:13`, scheme `PlayTwo`, `DEVELOPMENT_TEAM` 0; `R5` — `no skips` and ignore patterns `*.xcodeproj/`, `build/`; `R7` — no `AirPlayReceiver`, `bundleIdPrefix` 0, `CFBundleDisplayName` 0, both generated plists ignored by `play-two/.gitignore:8-9`; `R8` static — features constant at `AirPlayTXTRecord.swift:23`, bit 38 `True`; `R4` static — three routes plus 404 at `HAPServer.swift:134-145`, no `static let response` in `ReceiverListener.swift`.

Mac/suite rows (attempt 2): **inconclusive, not passed by this QA run**. `R1` build path exercised (xcodebuild test built the app+tests). `R2`/full-suite evidence is mixed: developer-cited `20261205T151759Z-test.log` shows `Executed 127 tests, with 0 failures` / `** TEST SUCCEEDED **` (verified on disk), but my independent re-run `20261205T153420Z-test.log` hit an SRP async-wait timeout in `HAPPairSetupTests.testCompleteReturnsProofAndKeyAndMarksPaired` and never produced a final summary line. No row was deleted or retired. Because the independent run did not complete cleanly, I do not mark R2 green for this review turn.

Added in attempt 1 (kept): **R25** — static provenance-notice contract, pass 2026-11-30 (TASK-038). R2's high-water mark stays **127**; no tests were added or changed by this task.

## Unverifiable on this host

None of the required checks are host-impossible now (the Mac bridge is up, Xcode 14.2 confirmed). What remains **unverified by this QA run** is criterion 4's required clean final line from an independent run: my attempt 2 run timed out mid-`HAPPairSetupTests` (SRP async wait) and produced no final `Executed N tests, with 0 failures` summary. A prior on-disk log (`20261205T151759Z-test.log`) does show 127/0 `** TEST SUCCEEDED **`, but I did not reproduce a clean pass myself in this re-verification.

Also out of scope here, as in earlier tasks: human device/Apple TV observations and iOS 15 device runtime.

## Verdict

Criteria 1-3 pass (host-verified, unchanged). Criterion 4 is not confirmed by an independent clean run: the developer-cited 127/0 log exists on disk, but my own re-run hit a pre-existing SRP/HAPPairSetup async-timeout and never emitted the required final summary line. Because the task is documentation-only this is not a code defect, but I cannot record a PASS without the clean independent suite evidence the criterion requires.

**Verdict:** BLOCKED

**Next:** Restore the Mac bridge and re-run one clean cycle (`check`, `sync play-two`, `xcodegen generate`, exact test command on `platform=iOS Simulator,name=iPhone 14,OS=16.2`). Two independent clean 127/0 QA runs were not obtained: attempt 2 hit a pre-existing HAPPairSetup SRP async-timeout (no final summary), attempt 3 could not run because SSH to `<build-host>:22` timed out again. Developer-cited `20261205T151759Z-test.log` shows 127/0 on disk but QA has not independently reproduced a clean pass. No TASK-038 code rework is requested.
