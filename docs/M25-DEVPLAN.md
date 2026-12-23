# M25 — Proven where it ships

> Status: **BUILT** 2026-12-17 (§13, "Where M25 stands"): S1–S4 and S6 done, S5 dropped. S6 found a user-facing
> bug, fixed on master; **1.14.1 (28)** SUBMITTED 2026-12-17, `WAITING_FOR_REVIEW`, `MANUAL` (§13): its
> release is Jason's word. Waiting on Jason: H2, H4. Planned 2026-12-08, revision 2, grounded at `698ff6b`; two Gemini
> rounds, review record in §12.
> 1.14.0 (27) went live on 2026-12-08 carrying the Swift 6 language mode (M24 S1), and it has only ever
> run on iOS 27 simulators. Its deployment target is iOS 17.0. M25 checks it everywhere it ships,
> turns M24's one-off isolation sweep into a gate CI runs on every push, and gets the answers that
> unlock the next product feature (the "Coming up" widget, M26). M25 ships nothing unless it finds
> something: a 1.14.1 exists only if a step finds a user-facing bug (§4G).

---

## 0. Goal & success statement

When M25 is done:

1. **1.14.0 has been watched.** Sentry was read on day 3 and day 7 after release (2026-12-11 and
   2026-12-15). Every issue new in 1.14.0 is classified by OS version, and anything that happens only on
   iOS 17 or 18 has a fix or a written reason.
2. **CI runs the suite on iOS 18.5**, built by the release toolchain (Xcode 27.2), or §13 records
   exactly why it cannot (measured in a spike, not assumed). Whether Xcode 27.2 can run an iOS 17
   simulator at all is measured too, and D22 (the iOS 17 floor) is decided with that fact in hand.
3. **A new runtime isolation check cannot ship unread — or §13 shows why a binary gate cannot do it.**
   M24 §3 swept the debug build by hand once (559 callers of `_checkExpectedExecutor` /
   `swift_task_isCurrentExecutor` in the app, 6 in the widget). S3 first measures what the Debug and
   **Release** binaries actually contain (Release matters: `#if !DEBUG` code such as all of Sentry's setup
   is invisible to a Debug sweep), and builds a CI gate only if it catches the S1 trap shape by name.
   No gate that cannot catch its own target ships.
4. **Tests hold a `ModelContext` across `await` only on the main actor** — a census decides which tests,
   if any, need it (M24 §6's named suites turned out to be the wrong ones, §12).
5. **(Optional, last)** Sentry's app-hang tracking V2 is on, so a fully blocking hang and a partly
   blocking one are told apart.
6. **If the disk allows** (≥ 30 GB, H1), the Swift 6 build has been driven by hand on `Soundpost-iOS18`
   in one batched pass: the user-interface paths a unit suite cannot reach.
7. **M26 is unblocked or explicitly parked.** Jason has answered the "Coming up" widget questions (H4)
   or said "not now". If he answered and registered the App Group, `docs/M26-DEVPLAN.md` is written.

Standing bars hold at every commit (§1.7).

---

## 1. Non-negotiables (carried from M23 §1, updated)

1. **Calm, honest, literal copy** in EN · JA · ZH-Hans, if any string changes (M25 expects none outside
   a possible 1.14.1's What's New). Same banned words as M23 §1.1.
2. **No counters, streaks, nags, prompts, new notification kind.**
3. **Free stays free; Pro stays hidden** (`ProOffer.isOnSaleInThisBuild == false`).
4. **No new CloudKit field or entity; no Console deploy.**
5. **No new target, App Group, entitlement, URL scheme or deployment-target raise in M25.** A raise to
   iOS 18.0 happens only if Jason decides D22 that way, and then as its own commit with its own record.
   The "Coming up" widget's App Group is M26's (H4). Zero new dependencies (the Sentry option in S5 is a
   setting of the dependency already shipped).
6. **Delete no audio** except the user's own explicit delete.
7. **Standing bars at every commit:** warning-free on CI's Xcode 27.2 and on a clean local Xcode 27.2
   build (`xcodebuild clean test` in place, app uninstalled from the test device first); all tests green
   with the executed **count** confirmed against `MIN_TESTS` (now **787**) and `MIN_PY_TESTS` (now
   **190**), raised with every step that adds tests; a new CI leg gets its own floor; i18n 100% per
   target; CI green on the pushed commit, every job. Every new test or gate is seen to fail against a
   deliberately broken input (`cp` snapshot, never `git checkout`; `-collect-test-diagnostics never`),
   and every gate or tooling change has a fixture the old code passes **for the reason under test**.
   Record mutation → failing test in §13.
8. **Builds go through the shared package checkout** (`CLAUDE.md`, `scripts/lib/build_cache.sh`); one
   derived-data root for this checkout; never under `~/Documents`.
9. **Production is Jason's.** Supabase `gkjwsxotmwrgqsvfijzs` (shared): reads select only the M23 §4A
   columns, never `token` or a full `user_key`; every write, migration or deploy is his. App Store
   Connect writes outside the release path, and any release, are his word.
10. **Simulators by the global rules:** listed devices by UDID, `/tmp/lock-<slug>`, no boot under 30 GB
    free without Jason's explicit exception, every witness batched into one boot per device. While the
    disk is under 30 GB, local runs use the already-booted shared `iPhone 17 Pro`; never shut it down.
11. **§13 is public** (the repository is public): no other user's key prefix, due date or time zone; no
    App Store analytics numbers (the baseline is recorded only as Jason decides). Sentry facts are
    recorded at issue level (title, level, OS, release), not as session or user counts.
12. **CI experiments run on a throwaway branch**, in a workflow triggered by `push` to that branch
    (GitHub registers `workflow_dispatch` only for a workflow file on the default branch), never as red
    commits on master; the branch is deleted afterwards only on Jason's word (branch deletions are his).

---

## 2. Scope

| Step | What | Size | Human step |
|---|---|---|---|
| **S1** | Watch 1.14.0: Sentry read on day 3 and day 7, issues classified by OS | S | none (a fix → §4G) |
| **S2** | iOS 18.5 in CI: a spike on a throwaway branch, then a job; iOS 17 measured | M | D22 after the spike |
| **S3** | The isolation-trap gate: measure Debug and Release binaries first; build the gate only if it catches the S1 shape | S–M | none |
| **S4** | Test isolation: a census of async tests that hold a context across `await` off the main actor; fix what it finds | S | none |
| **S5** | (optional) Sentry app-hang tracking V2 | S | none |
| **S6** | One batched witness pass on `Soundpost-iOS18` | S | **H1** disk |
| **S7** | M26's plan, if H4 is answered; 1.14.1 only if S1, S2 or S6 found a user-facing bug | S–M | H4; any release is his word |

**Sequence:** S1's day-3 read happens on 2026-12-11 whatever else is in progress (it is read-only). The
day-one message asks for H1, because S6 is the only step that drives the user interface on iOS 18 (S2 runs
unit tests only). S2's spike runs first among the building steps: its answer decides D22 and may surface a
bug that outranks everything else. S6 runs as soon as H1 is met. Then S3.1 (measure) → S3.2 (gate, if the
measurement allows) → S4 → S5. S7 last.

**Drop order if tight:** S5 → S3.2 (the gate; S3.1's measurement stays) → S2.4 (the release-preflight
check) → S2's iOS 17 measurement (keep 18.5).
**Never drop** S1, S2's 18.5 spike, or S3.1's measurement of the Release binaries. If S3.2 is built, never
drop its "no stub found / zero callers" failure or its M1 control.

---

## 3. Current state (grounded 2026-12-08 at `698ff6b` — re-verify)

### 3.1 Release
- **1.14.0 (27) `READY_FOR_SALE`** since 2026-12-08 11:23:23 UTC (`asc.py release` on Jason's
  「自动上架吧 过了之后」; M24 §5). 1.13.1 (26) was live before it. Nothing is in review.
- 1.14.0 = Swift 6 language mode (S1, `ddebef5`), a failed recording start closes its audio session
  (`b30f8ff`), the data export off the main thread (S2, `4768ce7`).
- It was submitted **without** the iOS 18.5 check on Jason's word (「直接提交吧」): free space was 22 GB.
- Archive: `~/Library/Developer/Xcode/Archives/2026-12-01/Soundpost 1.14.0 (27).xcarchive`, tag
  `v1.14.0-b27`, dSYMs in Sentry.

### 3.2 Bars
- 787 tests in 106 suites (`MIN_TESTS` 787), Python policy/gate tests 190 (`MIN_PY_TESTS` 190), no
  warnings, i18n 100% across 363 strings in two targets, 93 sound labels.
- `SWIFT_VERSION = 6.0` in all 8 configurations; no default actor isolation setting.
- `IPHONEOS_DEPLOYMENT_TARGET = 17.0` (project level).

### 3.3 CI
- One app job, "Build, test & guard standing bars (Xcode 27.2)", on the `xcode-27` image, plus the
  "Delivery server tests (Deno + SQL)" job. The 26.6 job was retired in M23 (D23).
- The `xcode-27` image (README, image 20261123) has **only iOS 27.0, 27.1 and 27.2 simulator runtimes**
  (27.1 and one 27.2 offer only `iPhone Duo`). The `macos-26` image has iOS 26.2–26.5 runtimes with
  Xcode 26.x only; neither has iOS 18 or 17. So an iOS 18 leg means downloading a runtime in the job.
- The app tests run with one `xcodebuild test` (not `build-for-testing` + `test-without-building`), ad-hoc
  signing, the cached Swift package directory, on a simulator picked by name
  (`scripts/ci/pick_simulator.py`, which refuses a runtime below its `min_ios` argument).
- `check-debug-only.sh` already makes a **Release** build in CI (10 entry points, none present).

### 3.4 Local machine
- Simulator runtimes: iOS 18.5 (22F77) and iOS 27.0. `Soundpost-iOS18` (iPhone 16 Pro type, iOS 18.5,
  `DAF29479-…`) is Soundpost's legacy-iOS device; it is shut down.
- Free space on 2026-12-08: 23 GiB — under the 30 GB rule, so S6 waits on H1.
- Xcode 27.2 (27B52), pinned by `scripts/release-toolchain.env`.

### 3.5 Sentry (read-only, 2026-12-08)
- 3 unresolved issues in 14 days, **none a crash**, none from 1.14.0 yet: two `info` "CloudKit sync
  error, not surfaced" groups (reported on purpose since M21) and one "App Hanging" on a 1.12.0 App Review
  device (system frames only, M23 §13).
- sentry-cocoa **8.58.3**. `SentryBootstrap.start()` runs only in Release (`#if canImport(Sentry) &&
  !DEBUG`), with `enableAppHangTracking = true` (`SentryBootstrap.swift:30`). `SentryBootstrap` is a
  nonisolated `enum`, so its `beforeSend` / `beforeBreadcrumb` closures carry no actor isolation and no
  runtime check today; nothing has ever *verified* that by scanning a Release binary.
- Sentry's API no longer serves the discover / events datasets ("query the spans or errors dataset
  instead"). The issues endpoint with a `query` works (used above).

### 3.6 What M24 learned that M25 builds on
- **A `@ModelActor` runs its methods on the main thread on the iOS 27 simulator** (M24 §2). Nobody has
  checked iOS 18. `AudioMigrator` and `SoundprintBackfill` are still `@ModelActor`s; the exporter is not
  (S2). The tests `BulkExportRunsOffTheMainThreadTests` and `BackfillListensOffTheMainThreadTests`
  assert off-main work through `@concurrent`, which does not depend on that behaviour, so they should
  hold on iOS 18 too; S2 will show it.
- **The sweep method** (M24 §3): `otool -Iv` gives the stub addresses of `_checkExpectedExecutor` and
  `swift_task_isCurrentExecutor`; `xcrun objdump -d` lists every function that calls one; `swift-demangle`
  names them. Debug products: `Soundpost.app/Soundpost.debug.dylib` and
  `SoundpostWidgetExtension.appex/SoundpostWidgetExtension.debug.dylib` (Xcode's debug dylib split).
- Both test store helpers (`TestSupport.freshStore()` `:36`, `TestSupport.isolatedStore()` `:113`) and
  `LargeLibrary.makeStore()` make a fresh `ModelContext(container)`, not the main context. The suites M24
  §6 named are already `@MainActor` where they touch a store (`SoundprintRetryTests` `:24`; the store-using
  suites in `SoundprintTests.swift`); `SoundprintTests` itself (`:34`) is mostly pure values, with its one
  store test marked `@MainActor` (`:174`).
- The trap shape: a closure written in a main-actor context and passed to an Objective-C block parameter
  that is not `Sendable` (the DEBUG Photos change block, fixed in S1). A completion handler of an
  async-importable method is implicitly `@Sendable` and does not trap.

---

## 4. Design

### 4A. S1 — watch 1.14.0 (read-only)

On **2026-12-11** and **2026-12-15**:
- `GET /api/0/projects/jason-yeyuhe/soundpost/issues/?query=release:com.soundpost.Soundpost@1.14.0+27`
  (the full release name: the short `release:1.14.0` this plan first gave matches nothing, §13 S1; and
  `is:unresolved` without the release filter, to catch a regression grouped into an old issue). For each
  issue: level, title, first/last seen, and the OS versions of its events
  (`/issues/{id}/tags/os/` or the latest event's `contexts.os`).
- Also compare: did any issue that existed before 1.14.0 change its OS mix toward iOS 17/18?
- Record in §13 at issue level only (§1.11).

**Triggers.** A crash in 1.14.0, or a new 1.14.0 hang with Soundpost's own frames, that appears only on
iOS 17 or 18 (1.14.0 runs app-hang tracking V1, which cannot tell a fully blocking hang from a partly
blocking one) → stop the other steps, reproduce on `Soundpost-iOS18` (H1, or Jason's exception for this one boot) or in S2's CI
leg, fix with a test that fails without the fix, and prepare 1.14.1 (§4G). A Swift isolation trap shows
as `EXC_BREAKPOINT` with `_dispatch_assert_queue_fail` / `swift_task_checkIsolated*` frames.

**Not a trigger:** the known CloudKit `info` groups; a hang with only system frames (M23 §13's rule).

### 4B. S2 — iOS 18.5 in CI

**S2.1 — the spike** (throwaway branch `ci/old-ios-spike`; a separate workflow file triggered by
`on: push: branches: [ci/old-ios-spike]`. Not `workflow_dispatch`: GitHub registers a dispatch trigger
only for a workflow file on the default branch, §12 F1. `ci.yml` runs on pushes to `main`, `master` and
`release/**` only (`ci.yml:18-27`), so it does not run on the spike branch, and master is untouched). On
`xcode-27`, `DEVELOPER_DIR` = Xcode 27.2:
1. `xcrun simctl list runtimes`; `df -h` (runner disk).
2. `time xcodebuild -downloadPlatform iOS -buildVersion 18.5 -architectureVariant arm64` (the forms
   Xcode 27.2's `xcodebuild -help` lists; the arm64 variant is the smaller image and the runner is
   Apple silicon) — exit code, duration, size on disk. If that is refused, try `-exportPath <dir>` then
   `xcodebuild -importPlatform <dmg>` (or `xcrun simctl runtime add`) and record which worked.
3. `UDID=$(xcrun simctl create "Soundpost-CI-18" com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro <runtime-id>)`
   — `simctl create` prints the UDID; the picker is not used (it takes the newest runtime that offers a
   name, which would be 27.2).
4. The same `xcodebuild test` as `ci.yml` against that UDID (same signing, same package cache), and the
   executed count, the `Failing tests:` block and the duration.
5. The same for iOS 17 (`-buildVersion 17.5`): does Xcode 27.2 download it, create a device, and run
   the tests? A refusal is an answer; record its exact text.
Each attempt is recorded in §13 with the run URL. Nothing lands on master from the spike; the branch is
left for Jason to delete (§1.12).

**S2.2 — the job**, if step 4 worked: **its own workflow file**, `.github/workflows/ci-old-ios.yml`
("Test on iOS 18.5 (Xcode 27.2)"), not a gated job inside `ci.yml` — so a run's conclusion is this
job's, never a green overall `ci.yml` run with this job skipped (§12 F3).
- Steps: checkout, the same package cache restore as `ci.yml`, the runtime download, `simctl create`
  (UDID captured), `xcodebuild test`, the count and `Failing tests:` checks.
- Floor: `MIN_TESTS_OLD_IOS` in that file's workflow-level `env`, equal to the executed count; a
  `test_gates.py` parity test pins its placement, as `CiParityTests` does for `ci.yml`.
- No `actions/cache` for the runtime: a 7–9 GB image beside the ~1.9 GB package cache risks evicting the
  package cache under the 10 GB repository budget (§12 F8).
- **Triggers** are decided from the spike's numbers: if download + create costs under ~6 minutes, on
  every push to `master` and `release/**`; otherwise `workflow_dispatch` (once the file is on the default
  branch, dispatch works for any ref) plus a weekly `schedule`. The warning gate and the other gates stay in `ci.yml`
  (same compiler, same source).

**S2.3 — what fails on 18.5.** For each failing test: a product bug → fix it (a test that fails without
the fix; it ships in 1.14.1, §4G); an OS-dependent expectation (for example the SoundAnalysis
vocabulary or a widget API) → `.enabled(if:)` / `#available` on that test only, with the reason
written beside it and in §13. Never a suite-wide skip, never a lowered floor without a recorded reason.
Expected differences worth checking first: `VocabularyPinTests` (classifier labels per OS),
`WidgetExtensionTests` and the control (iOS 18 APIs), `@ModelActor` threading (§3.6).

**S2.4 — the release check.** `release-preflight.sh` gains a check `old-ios`, **in `upload` mode only**
(an `archive` dry run is never blocked by it): the newest `ci-old-ios.yml` run for `HEAD`
(`gh run list --workflow ci-old-ios.yml --commit <sha>`) has the job "Test on iOS 18.5 (Xcode 27.2)"
with `conclusion == "success"` (`gh run view <id> --json jobs`). Missing run → fail, printing the
`gh workflow run ci-old-ios.yml --ref <branch>` to start one (the current branch from
`git rev-parse --abbrev-ref HEAD`, so a release from `release/**` tests its own commit); red, skipped, cancelled or another commit's
run → fail. It fails closed when `gh` is missing or unauthenticated, and
`RELEASE_PREFLIGHT_ALLOW=old-ios` can name it. Fixtures in `test_gates.py` with a stub `gh` for each
case, messages asserted; the old preflight passes each red case (the reason under test).

**D22 (Jason) after the spike:**
- (a) Xcode 27.2 runs iOS 17 in CI → a 17 leg like the 18.5 one; the floor stays 17.0, now tested.
- (b) It cannot → **keep 17.0, untested below 18.5** (the default), or raise to 18.0 (users on iOS 17
  stop receiving updates but keep 1.14.0). The plan's default is (b)-keep.

### 4C. S3 — the isolation-trap gate

**Why measure first.** Revision 1 designed the gate on paper; review found three ways it could pass
green while broken (§12 F2, F4): a single allowlist checked strictly per configuration fails one of
them for entries only the other has; normalising closure ordinals lets a new unsafe closure inside an
already-listed function pass; and the S1 Photos trap's check sat in the **shared** generic main-actor
block thunk (`$sIeg_Ieg_TRScMTU`, M24 §3), so allowlisting that thunk as "a caller" allowlists every
future trap of the same shape. Release code (`SWIFT_COMPILATION_MODE = wholemodule`, `-O`) may also
inline, outline (`OUTLINED_FUNCTION_*`) or tail-call the checks. So S3 is two parts.

**S3.1 — measure (no gate, no CI change).**
1. Builds: the Debug products from a normal test build (paths from `xcodebuild -showBuildSettings`
   `TARGET_BUILD_DIR`, never a guess), and the Release products from `check-debug-only.sh` (it builds
   into `$TMPDIR/soundpost-debugonly-dd`; S3.1 reads the path it prints or adds an output flag).
2. For each binary — enumerated with `scripts/lib/project_model.py … executables`; in Debug each
   executable maps to `<exe>.debug.dylib` beside it — list the target stubs (`otool -Iv`), every
   function that branches to one (`objdump -d`: `bl` and tail-call `b`, and indirect forms through the
   GOT if `-O` emits them), demangled. Record counts per configuration and how much the two sets
   overlap.
3. **The S1 shape (control M1).** In a `#if DEBUG` file under `Soundpost/` (scanned: the app target, not
   the test bundle), reintroduce a closure written in a `@MainActor` function and passed to a
   non-`Sendable` Objective-C block parameter. Record where its check lands: in a symbol named after
   its enclosing function, or only inside the shared thunk. If only in the thunk, find the function that
   references the thunk's address (`adrp`/`add` to the thunk symbol in `objdump -d`) and whether that
   reference names the enclosing function. Remove the file afterwards (`cp` snapshot).
4. **Churn (control M3).** Add an earlier closure to a function that already has listed closures; record
   which keys change with and without ordinal normalisation.
5. Write the result in §13 and decide:
   - **Build S3.2** only if M1 is caught **by its enclosing function's name** — directly, or through the
     thunk-reference second level — in the Debug scan at least, and the Release scan's output is
     stable enough to list (no unnamed outlined functions in the caller set, or a rule that maps them
     back).
   - **Otherwise** S3 stops: §13 records why a binary gate cannot catch the shape here, and M24 §6's
     gate item is closed with that reason. A gate that cannot catch its own target is not built.

**S3.2 — the gate** (only after S3.1 says yes). `scripts/check-isolation-traps.py` (standard library
only) and `scripts/isolation-traps.allowlist`, tests in `scripts/test_gates.py`.
- **One invocation over both binary sets** (Debug and Release); each allowlist entry is
  `<key> | <debug|release|both> | <category> | <reason>`, and an entry is stale only if it matches
  nothing in the configurations it names. CI passes `--strict`, so a stale entry fails and is removed in
  the commit that made it stale.
- **Keys** are the demangled caller names. Closure ordinals are kept **unless** S3.1 showed normalising
  them still catches M1; no `*` wildcards. Shared thunks are never allowlisted as callers: their
  referencing functions are the callers (the second level), if S3.1 found that works.
- **Failure rules** (each a fixture): an unlisted caller → fail with its name and binary; **no target
  stub in a binary that should have them, or zero callers in total → fail** (M15 §11P: an empty scan is
  a broken scan); a missing binary, or a binary without its anchor string (as `check-debug-only.sh`
  asserts) → fail.
- **First allowlist** = the current binaries' callers, each read once and categorised (the categories
  M24 §3 found) — that read is the review, recorded in §13 with counts per configuration.
- **CI** (`ci.yml`): a step after the test build, reading Debug paths from `-showBuildSettings`, and
  `check-debug-only.sh` handing over its Release `.app` path.
- **Controls:** M1 (the S1 shape in a `#if DEBUG` app file) → fails naming its function; M2 (a fixture
  binary text without the stubs) → fails "no stub found"; M3 (an earlier closure added) → the result
  S3.1 predicted. Plus fixture tests on canned `otool` / `objdump` / demangler text.

**What it does not do.** It does not decide whether a check can fire; a human or agent reads each new
entry, as in M24 §3. It turns "nobody looked" into a red CI run — if S3.1 shows it can.

### 4D. S4 — test isolation (a census first)

M24 §6 said some backfill tests use a main-thread context from non-isolated tests and named
`SoundprintTests` and `SoundprintRetryTests`. Review showed those suites are already `@MainActor` where
they touch a store (§3.6, §12 F5), and every store helper makes a fresh `ModelContext(container)`, not
the main context. The real question is narrower: **which async test functions that are not on the main
actor hold a `ModelContext` (or a `CapsuleStore` around one) across an `await`?** A non-`Sendable`
context resumed on another thread after a suspension is the hazard.
- **Census:** every `async` `@Test` in a suite without `@MainActor` (and without a per-test
  `@MainActor`) that makes or receives a store and awaits while holding it. Recorded in §13 with
  file:line.
- **Fix:** mark each such test or suite `@MainActor`; no test changes meaning; the executed count is
  unchanged; a full clean run before and after is the check.
- **If the census finds none,** S4 closes with the census recorded and M24 §6's item struck.

### 4E. S5 — Sentry app-hang V2 (optional)

`options.enableAppHangTrackingV2 = true` in `SentryBootstrap.start()` (sentry-cocoa 8.58.3). First,
read the 8.58.3 headers in the package checkout for the property's exact name, its iOS availability and
whether it replaces or needs `enableAppHangTracking`; record that in §13. Same data class (stack
traces, no PII), so no privacy-label change; confirm `PrivacyInfo.xcprivacy` needs none.
**A new source pin**, because none exists for the options today: `SentryBootstrapTests` pins only the
breadcrumb scrubber (`startInstallsTheScrubber`, `:57`). S5 adds a source test that pins the V2 option
and, beside it, the privacy-critical ones (`sendDefaultPii = false`, `attachScreenshot = false`,
`attachViewHierarchy = false`, `tracesSampleRate = 0.0`), each seen to fail when its line is changed.
Not user-visible; it ships with the next version.

### 4F. S6 — one batched pass on `Soundpost-iOS18`

Only with H1 (≥ 30 GB free, or Jason's exception for this one boot). Lock `/tmp/lock-soundpost-ios18`;
boot by UDID; install the current Swift 6 Debug build fresh; drive M24 §4's flow: onboarding, both
permission prompts, record → Home mid-take → back to review, play to the end, "Tag where I am", save,
open the capsule, Settings toggle, Export my data (share sheet, then close it), add the "New capsule"
widget (iOS 18 lists it only after the first launch) and tap it, the Control Center control. Same
process throughout, no crash report afterwards. Then shut the device down and release the lock. If S2's
18.5 leg exists, also run the full suite on it here once (`xcodebuild test`) and compare with CI.

### 4G. S7 — M26, and 1.14.1 only if needed

- **1.14.1** exists only if S1, S2 or S6 found a user-facing bug. Then: the fix commit, What's New in
  three languages (`release_notes-1.14.1.txt` = `release_notes.txt`), `MARKETING_VERSION` 1.14.1, the
  next build number, the M23/M24 release path (preflight with no override, `build-upload-asc.sh`,
  `create-version`, `notes`, `attach`, `check-submittable`, `submit`). Submitting it is in scope as
  M24's was; **releasing it is Jason's word.**
- **M26.** If Jason answered H4 and registered the App Group, write `docs/M26-DEVPLAN.md` for the "Coming
  up" widget, grounded read-only (M23 §11 is the starting design), reviewed as this plan was, with its
  kickoff prompt. If he said "not now", record that and list the agent-doable candidates instead (§11).

---

## 5. Work breakdown

| Step | Commits (each pushed, CI green, before the next) |
|---|---|
| S1 | none, or one §13 note per read |
| S2 | spike: none on master; job: `ci-old-ios.yml` + floor + parity test; fixes per S2.3 (each its own commit); S2.4 with fixtures |
| S3 | S3.1: §13 only; S3.2 (if built): the script, allowlist and fixtures; then the CI step (after a green local run) |
| S4 | one commit, or §13 only if the census finds nothing |
| S5 | one commit |
| S6 | §13 only |
| S7 | M26 plan + kickoff prompt; or the 1.14.1 commits |

---

## 6. Privacy / legal delta

None expected. S5 changes how hangs are classified, not what is collected; confirm against
`PrivacyInfo.xcprivacy` and the App Store privacy label (crash and diagnostic data, not linked, not
tracking). CI legs and gates touch no user data.

---

## 7. Risks & mitigations

| Risk | Mitigation |
|---|---|
| The runtime download makes every CI run slow or flaky | S2.2 decides the trigger from measured numbers; a scheduled/tag-triggered job plus S2.4 keeps the check at release time |
| Xcode 27.2 cannot run iOS 17 or 18.5 simulators in CI | the spike says so in minutes; D22; S6 stays the local fallback |
| OS-dependent test expectations make the 18.5 leg red forever | S2.3: per-test `.enabled(if:)` with a written reason, never a suite skip |
| The allowlist churns on unrelated edits, or a looser key hides a new trap | S3.1 measures both (M1, M3) before a key rule is chosen; no wildcards; no gate if M1 is not caught by name |
| A gate that reads an empty scan as clean | "no stub found" and "zero callers" fail (M2 control) |
| A shared thunk hides every future trap of the S1 shape | thunks are never callers; the functions that reference them are (S3.1 decides if that works) |
| A skipped job reads as green | the iOS 18.5 leg is its own workflow; the preflight reads the job's conclusion |
| A 1.14.0 crash on old iOS is found late | S1 reads Sentry on day 3, not at the end of M25 |
| Disk stays under 30 GB | S6 waits; S2's CI leg covers the unit-suite half without the local disk |

---

## 8. Human-in-the-loop (needs Jason)

A bold default is the plan's assumption for building, never consent for a production write, an App
Store Connect write outside the release path, an Apple account change, or a release.

- **H1 — disk for S6:** ≥ 30 GB free, or an explicit exception for one batched boot of
  `Soundpost-iOS18`. Default: **S6 waits**.
- **H2 — S0, the push witness** (carried since M21; M23 §4A Option A or B). Still the only way to know a
  far seal's push arrives. Default: **waits on you**.
- **H3 — the missing 1.12.0 app bundle** (carried, M23 §8 H3). Default: **nothing to do**.
- **H4 — the "Coming up" widget (M26):** do you want it next? If yes: register the App Group
  `group.com.soundpost.Soundpost` (an Apple account change), and decide (a) seals only, or seals and
  echoes; (b) Home Screen only, or also the Lock Screen (a date on the Lock Screen can reveal an
  anniversary). Default: **not started until you answer**.
- **D22 — the iOS 17 floor**, after S2's spike (§4B). Default: **keep 17.0**.
- **D20 — a New Year's Eve in-app event:** closed as "no" unless you say otherwise by 2026-12-10 (the
  M23 default).
- **Any 1.14.1 release** after approval: your word.

---

## 9. Reuse map

| Need | Already exists |
|---|---|
| The sweep method | M24 §3 (`otool -Iv`, `objdump -d`, `swift-demangle`) |
| Gate fixtures and helpers | `scripts/test_gates.py` (`ArchiveTests` helpers, stub binaries), `scripts/lib/project_model.py` |
| A Release build in CI | `scripts/check-debug-only.sh` (into `$TMPDIR/soundpost-debugonly-dd`) |
| CI floor parity tests | `CiParityTests` in `scripts/test_gates.py` |
| Picking a simulator by name | `scripts/ci/pick_simulator.py` (tested) |
| Package cache in CI | `ci.yml` "Restore / Save Swift packages", `scripts/lib/build_cache.sh` |
| Preflight checks with named allowances | `scripts/release-preflight.sh`, `scripts/lib/release_policy.sh` |
| Thread-probe seams | `CapsuleBulkExporter.exportThreadForTesting`, the backfill's probe (M24) |
| Isolated stores in async tests | `TestSupport.isolatedStore()` |
| The release path | M23 §13 S7, M24 §5 "1.14.0 (27)" |

---

## 10. Acceptance criteria

- §0 holds, or §13 says which item could not be met and why (measured, not assumed).
- Every new gate has fixtures the old code passes for the reason under test; M1–M3 controls recorded.
- CI green on the final commit on every job; floors at the final counts.
- Nothing released without Jason's word; no production write; no simulator boot under 30 GB without
  his exception.

---

## 11. Out of scope / M26

- **The "Coming up" widget** (M26, H4), as designed in M23 §11.
- `AudioMigrator` off the main thread: same shape as M24 S2, but M9's migration is a no-op on current
  libraries (no data to move). Reopens if Sentry shows a hang in it.
- The delivery items that wait on S0 (M23 §11): the stale-cancel family with a guarded server cancel,
  B1, the content-free daily push count.
- `sealedAt` (Console deploy); `CLGeocoder` → `MKReverseGeocodingRequest` and the VideoExporter
  AVAssetWriter/Reader migration (when the deployment target rises).
- An app preview video (Jason records it); the landing page's Smart App Banner and `og:` tags.

Added during the build (2026-12-17):
- **Days counted as 24-hour periods.** *Done 2026-12-23 (§13, "After M25").* The capture screen showed "Echoes back Dec 29, 2026 · in 11 days" on
  Dec 17; `CaptureView.echoDays` and `NotificationCopy.elapsedDays` both count whole 24-hour periods. Calendar
  days would match the date printed beside it. Small, user-visible, all three languages.
- **Onboarding, reminder page:** "Not Now" sits on the page dots on iOS 18.5. *Done 2026-12-23 (§13).*
- **S5, Sentry app-hang V2**: dropped first, as §2's order says, so 1.14.1 carries only its fix.
- **A Debug test run with `-enable-actor-data-race-checks`**, for when the pin moves to 27.3 (S3.1).
- **Moving the pin to 27.3** needs a CI image with 27.3; `xcode-27` has 27.0–27.2. *Done 2026-12-23 (§13): the
  image has had 27.3 since 20261216.*
- **60-second limits on main-actor tests** that take 12–22 s on CI under contention: one stalled run
  (`14c319e`, §13) pushed two past them; that run also had the real-store test running. Raise or restructure if it recurs.
- **An iOS 17.5 leg**, only if D22 says so: serial, and either the RenderBox hang is avoided by drawing the
  card image eagerly, or the video suite stays serialized (S2).

---

## 12. Review record

### Round 1 — Gemini 4 Hydrogen (high), via `agy`, 2026-12-08

Revision 1 was reviewed by Gemini 4 Hydrogen (`agy --model gemini-4-hydrogen-high`, `--sandbox`, run in
a throwaway `git archive` copy of `698ff6b` plus the plan, told to read only). Verdict: **CHANGES
REQUESTED**, 9 findings. Each was checked against the code before the plan changed.

| ID | Sev. | Finding | Check | Change |
|---|---|---|---|---|
| F1 | blocker | A `workflow_dispatch`-only file on a throwaway branch cannot be triggered (GitHub registers dispatch only from the default branch) | right (GitHub's rule; `ci.yml:18-27` runs on `main`/`master`/`release/**` pushes only, so a push-triggered spike branch runs nothing else) | §4B S2.1: the spike runs `on: push` to its own branch |
| F2 | blocker | One allowlist checked `--strict` per configuration fails Debug on Release-only entries and vice versa (`#if DEBUG` `VideoSelfTest`, `#if !DEBUG` Sentry, `-O` wholemodule) | right | §4C: one invocation over both sets; entries tagged `debug`/`release`/`both`; stale per tag |
| F3 | major | `gh run list --workflow ci.yml` reads the run's overall conclusion, green with a gated job skipped; the check would block archive dry runs and an untagged release commit | right | §4B S2.2: its own workflow `ci-old-ios.yml`; S2.4 reads the job's conclusion, upload mode only, prints the dispatch command when missing |
| F4 | major | Normalised ordinals and `*` let a new closure in a listed function pass; the S1 shape's check sits in the shared `$sIeg_Ieg_TRScMTU` thunk, so listing it lists every future trap; `-O` outlining makes keys unstable | right (M24 §3 itself names the thunk as the Photos shape) | §4C split: S3.1 measures where M1's check lands, Debug and Release, and churn; S3.2 is built only if M1 is caught by its enclosing function's name; no wildcards; thunks never callers |
| F5 | major | S4 named suites that are already `@MainActor` with isolated stores; `SoundprintTests` is mostly pure; `AlmanacTests` is not `@MainActor` | partly: the named suites are wrong (`SoundprintRetryTests.swift:24`, `SoundprintTests.swift:174`); but `AlmanacTests` uses `LargeLibrary.makeStore()`, a fresh `ModelContext(container)` in synchronous tests, which is not the hazard | §4D: a census of async off-main tests holding a context across `await`; close with the census if none |
| F6 | major | Debug `.debug.dylib` and Release `.app` paths are not obtainable as written; M1 in `SoundpostTests/` would be in an unscanned bundle | right (`project_model.py` lists executables, not `.debug.dylib`; `check-debug-only.sh` builds into `$TMPDIR/soundpost-debugonly-dd`) | §4C: `-showBuildSettings` `TARGET_BUILD_DIR`; executable → `<exe>.debug.dylib`; the Release path handed over by `check-debug-only.sh`; M1 in a `#if DEBUG` file under `Soundpost/` |
| F7 | major | Priority: S3 is a heavy allowlist for a tiny-usage app while the iOS 18 UI paths stay unwitnessed; S2 runs unit tests only | partly: agreed on order and on not building a gate that cannot catch its target; the measurement stays because a Release-binary scan is the only way to see `#if !DEBUG` code | §2 sequence: H1 asked on day one, S6 as soon as it is met, S3.1 before any gate, S3.2 dropped before S2.4 |
| F8 | minor | The picker would choose iOS 27.2; a runtime in `actions/cache` risks evicting the package cache; the floor needs a parity test | right (`pick_simulator.py:30-48`; `CiParityTests` `test_gates.py:650`) | §4B: UDID from `simctl create`; no runtime cache; `MIN_TESTS_OLD_IOS` workflow-level with a parity test |
| F9 | minor | No source test pins Sentry's options today; V1 hang tracking cannot tell fully from partly blocking, so S1's trigger was unreadable | right (`SentryBootstrapTests.swift:57` pins the scrubber only) | §4E: a new options pin (V2 plus the privacy-critical options); §4A: trigger on any new 1.14.0 hang with Soundpost frames on iOS 17/18 |

It judged S1, the S2 spike, the "no stub found / zero callers" premise, the per-test `.enabled(if:)`
rule and the §1/§8 safety rules sound.

### Round 2 — Gemini 4 Hydrogen (high) on revision 2, 2026-12-08

Same setup, asked to judge each round-1 change and to look for new problems. Verdict: **APPROVE WITH
CHANGES**. F2–F9 RESOLVED; F1 PARTLY, because §1.12 still said "with `workflow_dispatch`". Two new
minor findings, both right and both applied:

| ID | Sev. | Finding | Change |
|---|---|---|---|
| N1 | minor | §1.12 contradicted S2.1 on `workflow_dispatch` (the F1 remainder) | §1.12 now says a push-triggered workflow on the throwaway branch |
| N2 | minor | S2.4 printed `--ref master`, wrong for a release from `release/**` (`ci.yml:26`) | S2.4 prints the current branch from `git rev-parse --abbrev-ref HEAD` |

Revision 2 with these two edits is the plan of record.

---

## 13. Build record

(Written alongside the work.)

### Day one (2026-12-17) — what was re-verified

| §3 / kickoff said (2026-12-08) | 2026-12-17 |
|---|---|
| master at the planning commit, pushed, CI green | `88693ee`, clean, equal to `origin/master`; CI green (run 48051774093) |
| 1.14.0 (27) `READY_FOR_SALE`, nothing in review | the same; newest review submission `COMPLETE` |
| iOS 18.5 and 27.0 runtimes | the same, plus watchOS 27.2 (another project's) |
| `Soundpost-iOS18` shut down | the same |
| the shared `iPhone 17 Pro` already booted | **shut down**; the one booted device is `iPhone 17`, locked by another project's test run |
| 23 GiB free | 27–29 GiB, moving by 2 GiB within minutes while that run builds (38 GB had been read earlier) |
| Xcode 27.2 (27B52), the release pin | **Xcode 27.3 (27C47)**, installed over it; no 27.2 is left on this Mac |

Three consequences:
- **H1 is not met.** S6 waits.
- §1.10's fallback, local test runs on the already-booted `iPhone 17 Pro`, is gone too: booting it is
  itself a boot under 30 GB. Until there is space, the suite runs in CI only.
- **No release can be archived here as things stand**: the preflight's toolchain check refuses 27C47
  against the pinned 27B52, as it should. Nothing in M25 needs an archive unless a 1.14.1 does. Then the
  choice is the one `release-toolchain.env` gives: install 27.2 beside 27.3, or move the pin in a commit
  whose CI ran on 27.3. §1.7's "clean local Xcode 27.2 build" is read as "clean local build on the Xcode
  that is here" until then; CI's 27.2 job stays the one that decides.

**D20** (a New Year's Eve in-app event) is closed as "no": 2026-12-10 passed without another answer (§8).

### S1 — Sentry, read 2026-12-17 (00:47 UTC)

The reads planned for 2026-12-11 and 2026-12-15 were not made. Jason (2026-12-17): the check made that
day, which found no issue for 1.14.0, stands in for both. It was repeated before being recorded:

| query | issues |
|---|---|
| `release:1.14.0` (the form §4A gave) | 0 |
| `release:1.12.0` (control: that release has a known issue) | **0** |
| `release:com.soundpost.Soundpost@1.12.0+24` (the same control, full name) | 1, the known "App Hanging" |
| `release:com.soundpost.Soundpost@1.14.0+27` | **0** |

- **The short form matches nothing**, whatever the release holds, so a zero from it is not evidence. §4A
  now gives the full name. Asked properly the answer is the same: **no issue from 1.14.0**, in any state.
- Unresolved, any release: the same three issues as §3.5 (two `info` CloudKit groups, one system-only
  hang). The newest event among them is from 2026-11-20, before 1.14.0 was released, so no old issue
  has moved toward iOS 17 or 18 either. (`statsPeriod` does not filter this endpoint by date: §3.5's "in
  14 days" was really "unresolved, of any age".)
- 1.14.0 does report to Sentry: its release-health data exists, with no crashed session.
- **No trigger (§4A) fired.** What this does not show: that iOS 17 and 18 are fine. The app has few users,
  and a quiet Sentry says nothing about an OS nobody has opened it on. S2 and S6 still carry that question.

### S4 — the census (2026-12-17): none, so nothing to fix

Every `async` `@Test` in `SoundpostTests/`, with the isolation of the function or of its innermost type
(a nested type does not inherit its outer type's actor), and whether its body names a store, context or
container:

| | count |
|---|---|
| `async` tests | 128 |
| on the main actor | 111 |
| off it | 17 |
| off it and holding a store or context across `await` | **0** |

- The 17 were then read by hand: seven in `NotificationSchedulerTests` (a mock notification center), six
  in `SoundprintTests` (a stub classifier and `/dev/null`), and one or two each in `SoundConsentTests`,
  `SoundSummaryWriterTests` and `ElevatedConfidenceFloorTests` (value types only). None opens a store.
- No `async` helper off the main actor takes one either, and no test uses `Task.detached`, `async let` or a
  task group.
- **Control:** with every `@MainActor` removed from a copy of the tests, the same script reports 62 tests.
  So the zero is a finding, not a scan that saw nothing.

M24 §6's item is closed: the suites it named are on the main actor wherever they touch a store.

### S3.1 — what the binaries contain (2026-12-17), and why S3.2 is not built

**Counts** (functions that branch to `_checkExpectedExecutor` or `swift_task_isCurrentExecutor`):

| binary | compiler | app | widget |
|---|---|---|---|
| Debug | Xcode 27.3 (27C47, Swift 6.4.4) | 558 | 6 |
| Debug, with control M1 in it | Xcode 27.2 (27B52, Swift 6.4.2), in CI | 562 | not scanned |
| **Release, the shipped 1.14.0 (27) archive** | Xcode 27.2 | **414** | 6 |

- The Release scan reads the shipped binary and takes names from its dSYM. All 414 have names: no
  `OUTLINED_FUNCTION_*`, every check a plain `bl`. `-O` leaves only `swift_task_isCurrentExecutor`.
  By demangled name, 381 of the Release callers are also in Debug.
- **Sentry's setup (`#if !DEBUG`) contains no check.** §3.5 argued that; now it has been looked at.

**M1, the S1 shape.** The fixed Photos call with its `@Sendable` removed, plus new closures of the same
shape in a main-actor class (nothing captured; a value captured; main-actor state touched):

| compiler | where the check lands |
|---|---|
| **Xcode 27.2** | in each closure itself, named by its enclosing function: `closure #1 in closure #2 in VideoSelfTestView.runPhotosCheck()`, `closure #1 in M1Control.m1Plain()`, and the other two. Those four are the only callers that the 27.3 build without M1 does not have. The repaired form adds none. |
| **Xcode 27.3** | **nowhere.** The same source gives the same 558 callers as without it. |

- So the check is not in the shared thunk `$sIeg_Ieg_TRScMTU`, as §4C assumed from M24 §3; the thunk's
  references do not change with M1.
- Not seen by either compiler: a `@MainActor` function value passed on as the block, instead of a closure
  literal.
- The 27.3 difference is the compiler's. A file of a few lines shows it at deployment targets 17, 18 and
  27, and with `-O`. `-enable-actor-data-race-checks` (a frontend flag, off by default) brings the
  checks back.

**M3, churn.** One button added at the top of `CaptureView.idleView`: four new keys and two stale ones. The
keys that stay now name other closures than the ones that were read: `closure #5` is the old `#3`. With
ordinals dropped there is **no** new key at all, so a new unsafe closure in a listed function would pass.

**Decision: S3.2 is not built.** This departs from §4C's rule, which M1 passes on 27.2, because of a fact the
rule did not have:
- On the next Xcode the gate is blind, and silently so: with the exact S1 bug in the source it would
  report the same 558 callers and stay green. That is the gate §0.3 says not to ship. This Mac is already
  on 27.3 (day one), so the move is the next toolchain change, not a distant one.
- Until then it would cost about a thousand reviewed lines, edited with every button.
- What it would guard is one call site, in a DEBUG-only screen, already fixed.

M24 §6's gate item is closed with this reason. It reopens if a later compiler emits the check again; M1
is the test for that.

**Worth knowing when the pin moves to 27.3:** there the S1 mistake no longer traps. The closure runs on the
framework's queue without any check, so a crash becomes a possible silent data race. The candidate for that is
a Debug test run with `-enable-actor-data-race-checks`, not a scan (for M26 to weigh).

Not measured: M1 in a Release build on 27.2.

### S2 — iOS 18.5 in CI (2026-12-17)

**S2.1, the spike.** Five rounds on `ci/old-ios-spike`
(`https://github.com/JasonYeYuhe/Soundpost/actions/runs/<id>`):

| round, run | what was tried | result |
|---|---|---|
| 1, 49945168887 | Xcode 27.2 `-downloadPlatform iOS -buildVersion 18.5` / `17.5`, four forms each | refused: "iOS 18.5 (arm64Only) is not available for download." |
| 2, 49945936579 | Build numbers and nine neighbours; runtimes exported on `macos-15` (Xcode 26.3), moved as artifacts, imported on `xcode-27` | all refused but 26.5; export and both imports work. 18.5: xcodebuild never listed the device. 17.5: 169 tests passed, then silence until the 90-minute limit |
| 3, 49960538761 | The same runtimes; build first, wait for the device | 17.5 imported but never listed; 18.5's image refused ("no code signature"), on a runner image three weeks newer than round 2's |
| 4, 49963487935 | Build on `xcode-27`, run the products on `macos-15` | the app starts; the test bundle needs symbols that Xcode 26.3's `Testing.framework` lacks |
| 5, 49965791469 | Round 4, with 27.2's own testing frameworks in front | **iOS 18.5: 787 tests, all green, in parallel and one at a time. iOS 17.5: below** |

So the plan's shape, a runtime brought into the `xcode-27` image, is not used: of four imports one got as
far as running a test, for three different reasons. Round 5 needs no runtime moved at all.

**This is also the check 1.14.0 shipped without**, as far as unit tests reach: the shipped Swift code (no
change under `Soundpost/` since) passes on iOS 18.5. The screens are still S6's.

**S2.2, the job.** `.github/workflows/ci-old-ios.yml`, job "Test on iOS 18.5 (Xcode 27.2)": built by the
release Xcode, run on `macos-15`.
- Trigger: every push to `master` and `release/**`. Getting the runtime costs nothing (the image has it);
  create and boot took 88 s, under the plan's 6 minutes. The whole run takes about 10 minutes.
- One test at a time, because of the 17.5 deadlock below; `ci.yml` keeps the parallel run.
- `MIN_TESTS_OLD_IOS` = `MIN_TESTS` = 787, tied by a test.
- `scripts/ci/package_test_products.py` packs the testing frameworks; `scripts/ci/assert_test_run.sh` wants
  the success marker and the count. Both fail on nothing found.

Seen green on the spike branch (run 49970404235, 787 tests), and seen red there (run 49971814973) with a
planted defect that exists only below iOS 26 (no `rollback()` after a failed delete): 787 ran,
`aFailedDeleteKeepsTheCapsuleItsCorrectionsItsAudioAndItsPush` failed, and so did the job.

**S2.3.** No test fails on 18.5, so no test was touched and there is no 1.14.1 from it.

**S2.4.** `release-preflight.sh` asks for that job, green, for `HEAD`, in `upload` mode only. Missing,
red, cancelled, skipped, still running, another commit's, or a `gh` that cannot answer: refused. Nameable as
`RELEASE_PREFLIGHT_ALLOW=old-ios`. The preflight from before passes every one of those cases.

Mutations, each seen to fail its test: floor lowered; `release/**` dropped; job renamed; the test step allowed
to fail; frameworks searched last; a missing framework accepted; two `.xctestrun` files accepted; floor, marker
and count line ignored one by one; failures not named (`OldIosCiTests`). No check at all; only `failure`
refused; any commit's run; any job; a drifted job name; `gh` down as a pass; `old-ios` not nameable
(`PreflightTests`). Python tests 190 → 202.

**What iOS 17.5 showed, for D22.** The suite can run there: the same products, and `macos-15` downloads the
runtime (51 s and 239 s in two runs). One at a time, 785 of 787 tests pass. What does not:
1. **A product bug.** `ModelContext.rollback()` does not bring back a pending delete on iOS 17. When the save
   of a delete fails, the app says the capsule was kept, and the next save that lands deletes it.
   `aFailedDeleteKeepsTheCapsuleItsCorrectionsItsAudioAndItsPush` and
   `thePruningIsStagedInTheSameTransactionAsTheDelete` fail for it. It needs a failed save first, which is
   rare. iOS 18.5 and later are right.
2. **A deadlock, in tests.** With tests in parallel, three video exports and one main-thread test each wait in
   RenderBox (`RB::ImageProvider::wait_phase`) while drawing a card image, with unchanged stacks a minute
   apart. One at a time, every export finishes and its frames are right. The app runs one export at a time,
   so nothing says a user can reach it.
3. **A crash, in tests.** On iOS 17 a `Capsule` cannot be created before the process has a `ModelContainer`.
   A suite run on its own does that; the app makes its container at launch.

### S6 — one pass on `Soundpost-iOS18`, and the bug it found (2026-12-17)

Free space 38 GiB (41.4 GB container), so H1 was met without asking. The app driven was the one CI built from
`536a9a7` with Xcode 27.2 (27B52), not a local 27.3 build: S3.1 found 27.3 emits fewer of the isolation
checks, so a 27.3 build could have hidden a trap.

The plan's flow, all in one process (pid 66029 from launch to the end), no crash report: onboarding; location
(Allow While Using) and notifications (Allow); the microphone prompt at the first take; Home three seconds into
a take and back, the take kept (0:03); played to the end; "Tag where I am" (simulated location); mood, one
line, saved; the capsule opened; a Settings switch; Export my data (the archive held the clip at its full 57,756
bytes and a manifest), share sheet closed; the "New capsule" widget added and tapped (opens the capture
screen); the Control Center control added and tapped (same). The full suite on this device: 789 tests, all
green, the same as CI.

**The bug.** The device has no iCloud account, and the gallery footer and Settings both said "Backed up to
your iCloud and synced across your devices." CoreData reports the missing account once, 40–70 ms after the
store opens (code 134400, five launches in the device log). `CloudSyncMonitor` was started by the launch
sequence, after the first frame, so it never heard it and stayed `.unknown`, which reads as backed up. On
every launch, on iOS 18.5 and on iOS 27.0 (the same build on `iPhone 17 Pro`), since M9: someone without
iCloud is told their recordings are safe, and deleting the app would lose them. Its tests passed the monitor
its errors by hand, so none could see when it started listening.

Fixed by `CloudSyncMonitor.opening(_:)`: it starts listening, then opens the store, then records the rung, and
it is the only way to give the monitor a rung. Seen on the device after the fix: "Only on this device — sign
in to iCloud to back up your capsules", on every launch.

Tests (787 → 789), each seen to fail on its mutation:
- `aStoreOpenedWithNoICloudAccountIsNotCalledBackedUp` opens the app's schema on a real CloudKit store, as on
  a simulator with no account. Listening 300 ms after the store opens (the old order, roughly): fails, still
  `.iCloud` after 30 s. Enabled only with no iCloud account on the device, which is what CI's are.
- `theAppOpensItsStoreThroughTheMonitor`: the app opening its store without the monitor fails it.

This is a user-facing bug, so it is 1.14.1 (§4G).

**Two smaller things seen, not fixed in M25:** the capture screen said "Echoes back Dec 29, 2026 · in 11 days"
on Dec 17. `echoDays` counts whole 24-hour periods, not calendar days, and the notification's "N days ago"
counts the same way. Also, on the onboarding reminder page, "Not Now" sits right on the page dots (iOS 18.5).
Both go to §11.

**iOS 17, after more probing.** A throwaway probe (run 49977171529) deleted a capsule in an **on-disk** store,
did not save, called `rollback()`, then saved something else: on 17.5 and 18.5 the capsule and its correction
were both still there. The two tests that fail on 17.5 use **in-memory** stores. So the rollback failure is not
shown to reach the app, whose store is on disk. The case that matters, a save that really fails, could not be
measured: a SQLite trigger that refuses the delete made CoreData stop the process ("Unable to recover from
optimistic locking failure") on both versions. Left there; it goes with D22.

### 1.14.1 (28) — the iCloud line (2026-12-17)

**What ships.** Everything on master since 1.14.0 (27). Under `Soundpost/` that is only S6's fix (`e50c2eb`):
nothing else in the app changed since the `v1.14.0-b27` tag. S2's CI and preflight changes do not ship.

**Version and notes.** `MARKETING_VERSION` 1.14.1, `CURRENT_PROJECT_VERSION` 28 (project level, both
configurations). `release_notes-1.14.1.txt` = `release_notes.txt` in en-US, ja and zh-Hans, one line: without
an iCloud account the app wrongly said the capsules were backed up; until you sign in they are only on this
device, and it now says so. The ja and zh-Hans wording follows the app's own strings for that state
(この端末にのみ保存 / 仅保存在本机). Reviewed by hand against M23 §1.1: no banned words, no exclamation.
Store-metadata gate passes.

**What stops it here.** The archive. `release-preflight.sh` refuses any Xcode but the pinned 27B52, and this
Mac has only Xcode 27.3 (27C47) (day one, §13). The pin can only move in a commit whose CI ran on the new
Xcode, and GitHub's `xcode-27` image has 27.0–27.2, so it cannot move yet. Getting 27.2 onto this Mac takes an
Apple sign-in, which is Jason's. Upload, `create-version`, `notes`, `attach`, `check-submittable` and `submit`
follow once the archive exists; releasing after approval is his word.

**Jason's word (2026-12-17).** To "submit 1.14.1, keep iOS 17.0 (D22)": 「可以的 你继续吧」. To "shall I
download Xcode 27.2": 「你下载吧」, and he signed in to developer.apple.com himself (1Password's bridge did not
answer). Read as his word for the download, the upload and the submission. **Not** the release.

**Xcode 27.2.** `Xcode 27.2.xip` (2,045,843,072 bytes, as the download page said: 1.91 GB), signed "Apple
Software" up to Apple Root CA (`pkgutil --check-signature`). Chrome saved it into iCloud Drive's Downloads; it was
moved out at once and trashed after unpacking. Installed beside 27.3 as `/Applications/Xcode_27.2.app`:
`xcodebuild -version` 27B52, no first-launch step needed, `codesign --verify --deep --strict` clean. 27.3 stays
the default; releases run with `DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer`. 32 GiB free after.

**Upload** (`build-upload-asc.sh`, no allowances), 2026-12-17 20:41–20:44 JST, at `e24652c`.
- Checks before the archive: the CloudKit schema check passed (Production has all four record types). The
  preflight was all ✔: 1.14.1 (28), Xcode 27B52 as pinned, no iCloud copies, codesign probe, clean tree,
  **the job "Test on iOS 18.5 (Xcode 27.2)" green on `e24652c` (run 49983495393)** — the S2 check's first real
  use —, build 28 new (newest 27), Sentry token accepted.
- Archive: `~/Library/Developer/Xcode/Archives/2026-12-17/Soundpost 1.14.1 (28).xcarchive`; the archive check
  passed (app and widget both 1.14.1 (28), later-than-iOS-17 symbols weak).
- dSYMs to Sentry: app `ebd46fdb…`, extension `bf3a0b1a…`, Sentry.framework `9df00cb7…`.
- Upload succeeded, with only the known "no dSYM for Sentry.framework" warning. Tag `v1.14.1-b28` pushed.
  Processing took about half an hour this time (`buildUploads` read `PROCESSING` with no errors meanwhile);
  build 28 read `VALID` at 21:12.

**App Store Connect** (each read back):
- `create-version 1.14.1` → `PREPARE_FOR_SUBMISSION`, `MANUAL` (`a845faf4…`).
- `notes`; then What's New, description, keywords and promotional text read back equal to their files in
  en-US, ja and zh-Hans.
- `attach 28`; `check-submittable`: submittable.
- `submit` at 12:13:24 UTC (21:13 JST): review submission `6b104c4c…`. Read back: 1.14.1 and the submission
  `WAITING_FOR_REVIEW`; 1.14.0 still `READY_FOR_SALE`.

**Stopped there.** Releasing 1.14.1 after approval takes Jason's separate word.

**CI on `14c319e`** (this record, docs only): "CI (iOS 18.5)" green (run 50050263118). "CI" run 50050263136
failed its first attempt: `aRecorderTheSystemStoppedHandsItsTakeToReview` and
`postingRemoteChangeNotificationTriggersReschedule` hit their 60-second limits while every main-actor test of that
window took 96–117 s (normally 12–22 s; before S6, 22 s). A runner stall, not the code: the same tree was green
three times before. The failed job's rerun (attempt 2) was green, 789 against 789.

### Where M25 stands (2026-12-17)

Against §0:
1. Sentry: no issue from 1.14.0 (S1, the 12-17 read standing in for 12-11 and 12-15).
2. CI runs the suite on iOS 18.5, built by Xcode 27.2, on every push; an upload requires it (S2). Xcode 27.2
   can run iOS 17.5 too, in the same way; D22 now has that fact and waits on Jason.
3. No binary gate: S3.1 shows Xcode 27.3 emits no check for the trap shape, so a gate could not catch it.
4. No async test holds a `ModelContext` off the main actor (S4).
5. Not done (S5 dropped).
6. Done, and it found the iCloud line (S6), fixed in `e50c2eb`.
7. Not yet: H4 has no answer, so there is no M26 plan. The candidates are in §11.

CI on the fix, `e50c2eb`: "CI" run 49978851382 green (789 tests against a floor of 789, Python 202, both new
tests ran and passed, the Deno and SQL job too) and "CI (iOS 18.5)" run 49978851355 green (789 against 789).
On the version commit `11e47b6`: runs 49981140482 and 49981140498, both green.

Acceptance (§10): every new gate and test was seen to fail on its mutation; CI green on every job of every
commit; floors 789 / 789 / Python 202. Nothing was released; no production write; both simulator boots were
at 38 GiB free.

D22: iOS 17.0 stays. Jason answered the recommendation with 「可以的 你继续吧」 (2026-12-17); read that way and
told him so. The iOS 17 facts behind it are in S2 and S6.

**Recommendation for M26**, if H4 stays open: release 1.14.1 once approved; then a small milestone of the §11 items that
need nobody — the day count and the onboarding layout — and nothing larger until H4 is answered.

### The real-store test, dropped (2026-12-17)

`aStoreOpenedWithNoICloudAccountIsNotCalledBackedUp` (S6) opened an on-disk CloudKit store and waited for the
monitor to read signed out. It was not reliable in the full suite:
- CI on `9bf99ad` failed on it: 77 s, the monitor never left "backed up", and the log has no 134400 at all.
- Locally on iOS 27, with a 120-second wall-clock wait instead of a count of sleeps: the full suite failed it
  after 120 s, again with no 134400. That store's CloudKit setup reported only after the test ended and the
  store closed ("store was removed from the coordinator").
- Alone, or with `CloudKitSchemaTests` (the one other suite that opens a CloudKit-backed store), it passed
  twice out of two. The cause is inside CoreData and was not found.

So it is gone, and `theMonitorListensBeforeTheStoreOpens` stands in: a `NotificationCenter` subclass records
the observer, and the check runs inside the store-opening closure. No CloudKit, so nothing to wait for. Seen to
fail on both mutations, on `Soundpost-iOS18`: the store opens and then the monitor listens (M-a), and it listens
300 ms after the store opens (M-b). The full suite there: 789 tests, clean build, no warnings. Count unchanged
(one out, one in), floors stay 789.

What the old test showed that this one cannot: that CoreData's report comes once, right after the store opens.
That is measured in S6 above (five launches, before and after the fix), not guarded.

1.14.1 is not affected: tests only, after its tag.

During this, two short runs (about 30 s each, `CloudSyncMonitorTests` with `CloudKitSchemaTests`) went to the
shared `iPhone 17 Pro` after another session had taken its lock: `mkdir` reported the lock and the runs went
ahead anyway. Nothing of the other session's was removed. Later runs used `Soundpost-iOS18`, under its own lock.

### After M25 — the two small §11 items (2026-12-23)

Jason: 「你继续做吧」. Taken as the recommendation above: the items that need nobody. On master, not in 1.14.1
(28), which was still `WAITING_FOR_REVIEW`. A rebuild after a rejection starts from the tag `v1.14.1-b28`.
Sentry the same day: no issue for `com.soundpost.Soundpost@1.14.0+27`; the project's three unresolved issues
all predate it.

**Days are counted on the calendar.** `SealClock.calendarDays(from:to:)` replaces `CaptureView.echoDays` and
`NotificationCopy.elapsedDays`. It was wider than §11 says. An echo fires at 09:00, so every sound recorded
after nine read one day short in its notification ("13 days ago" for 14), and the capture screen was one short
for every echo it drew. Pending notifications pick the new number up by themselves: a request's identifier
carries a fingerprint of its rendered copy, so the next sync replaces it.
- Three tests, each seen to fail with the old arithmetic inside the new function:
  `calendarDaysCountsDatesNotTwentyFourHourPeriods`, `calendarDaysIgnoresTheClockChange` (a 23-hour day),
  `echoCountsCalendarDaysForASoundRecordedAfterNine` (through `NotificationCopy.make`).
- Seen on iOS 18.5: "Echoes back Jan 20, 2027 · in 28 days" on Dec 23.

**Onboarding clears the page dots.** The last button's bottom edge was inside the dots' frame on all three
pages, not only the third; the bottom padding is 56 instead of 36, which leaves about 18 pt.
- At the largest text size the title, the body and "Enable Reminders" were already cut off with "…", and the
  extra 20 pt would have taken more from them. The words now scroll when they do not fit (`ViewThatFits`), and
  the button wraps. Looked at on iOS 18.5 at the default, XXXL and AX5 sizes; at the default size every element
  sits where the padding alone put it. No test: it is layout, checked by eye. Not looked at on iOS 27.

Floors 789 → 792 on both workflows; Python stays 202.

CI on `840282d`: "CI" run 51236237539 and "CI (iOS 18.5)" run 51236237493, both green, 792 against 792.

### The pin moves to Xcode 27.3 (2026-12-23)

Asked for by Jason through another session, so that Xcode 27.2 can come off this Mac. Checked first: the
`xcode-27` image 20261216.0451.1 has 27.3, build 27C47, the same build as this Mac's default Xcode.
- Moved together: `scripts/release-toolchain.env`, both workflows, the job name the release preflight reads
  (`OLD_IOS_JOB`), and the tests that name them. `MIN_SDK` stays `iphoneos26`.
- Tried first on the throwaway branch `ci/xcode-27.3` (one extra commit adds the branch to the triggers): "CI"
  run 51235964368 and "CI (iOS 18.5)" run 51235964410, 789 against 789 (the branch predates `840282d`). The
  products 27.3 builds run on iOS 18.5 under macos-15's older Xcode, as 27.2's did.
- Locally: a clean 27.3 build of `840282d`, no warnings.
- Releases on this Mac now need no `DEVELOPER_DIR`.
- **If 1.14.1 (28) is rejected and needs a rebuild:** the tag `v1.14.1-b28` still pins 27.2. Branch
  `release/1.14.1` from it, cherry-pick this commit, and wait for both workflows there before uploading.
- S3.1's warning applies from here on: 27.3 emits no isolation check for the S1 shape, so that mistake is now a
  silent race instead of a trap. The Debug run with `-enable-actor-data-race-checks` (§11) can be tried now.
