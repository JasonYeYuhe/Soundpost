# M24 — Swift 6 language mode

> Status: **S1 and S2 built** (2026-11-30, 2026-12-01); **1.14.0 (27)** live since 2026-12-08 (§5). Written alongside the work, not before it: M23 had closed
> (`docs/M23-DEVPLAN.md` §13, "M23 closes") with every remaining item waiting on Jason, and Jason said
> 「跳过我的事情 你直接继续」 — skip what waits on him and carry on. Of M23 §11's list, the one item the
> agent could do alone was "the Swift 6 strict-concurrency re-measure and flip". Nothing here ships until
> a version is built, submitted and released, and the release is Jason's word.

---

## 0. Why this, and why now

- **Nothing else in §11 can move without Jason.** The "Coming up" widget needs him to register the App
  Group and choose seals/echoes and Home/Lock Screen; the stale-cancel family, B1 and the daily count wait
  on S0 (his phone); `sealedAt` needs a Console deploy on his go; the preview video is his recording.
- **Nothing in the field needs fixing.** Sentry, last 14 days (read-only, 2026-11-30): three unresolved
  issues, none a crash (M23 §13, "M23 closes").
- **The last two bugs were concurrency bugs.** 1.13.1's take loss was a lifecycle race (a `Task` hop that
  could land after suspension); `b30f8ff`'s session leak was an unbalanced exit. The Swift 6 language mode
  turns one class of these — shared mutable state crossing isolation — into compile errors.
- `docs/SWIFT6-TRIAL.md` (M12) measured 7 diagnostics on 55 files / 6.4k lines and called the flip "a
  follow-on of ~7 localized edits". The code is now ~2.6× that, plus a widget extension.

## 1. Measure (2026-11-30, `5764af1`, Xcode 27.2 toolchain)

- **`SWIFT_STRICT_CONCURRENCY=complete`, Swift 5 mode** (`build-for-testing`, generic simulator): **32**
  diagnostics in our sources — **12** in the app, **20** in tests, **0** in the widget. Five kinds:
  `Notification` sent into a main-actor hop (3), `KeyPath<Model, Date>` not `Sendable` in a
  `SortDescriptor` (7), the notification scheduler and its content closure sent off the main actor (2 + 6
  in tests), the backfill's `ModelContext` sent off its actor (2 + 9 in tests).
- **`SWIFT_VERSION=6`** reports fewer, in batches (a file with an error stops the rest of its frontend
  job): 2, then 1, then 2, then **0** across app, widget and tests. The seven `KeyPath` warnings do not
  exist in Swift 6 mode: key-path literals are inferred `Sendable` there (SE-0418), which is the
  "toolchain nuance" the M12 trial predicted.

## 2. What changed (S1)

1. **`SoundprintBackfill` runs on its caller's actor** (`Soundpost/Services/SoundprintBackfill.swift`).
   `backfill(in:)`, `batch(in:)` and `analyse(_:)` were `nonisolated static … async`, and a `nonisolated`
   async function runs on the global executor. So the `ModelContext` — this `@ModelActor`'s own, from
   `drain` — and every `Capsule` it fetched were used off the actor they belong to. How much that mattered
   in the shipped build is limited: each `drain` (`LaunchSequence`, and Settings when listening is turned
   on) makes its own actor and context, so nothing else touched that context at the same time. What was
   wrong is that a `ModelContext` was used away from the executor it was made for, which SwiftData does
   not promise to support, and the compiler could not say so until now. `backfill(in:)` and `batch(in:)`
   now take `isolation: isolated (any Actor)? = #isolation`, so the fetch, the capsule reads and the save
   run on the actor that owns the context.

   **The first version of this fix was a regression, caught before commit.** It also isolated the per-clip
   work (`analyse`) to the caller. A probe test then showed where that is: **a `@ModelActor` here runs on
   the main thread** — made on the main actor or in `Task.detached`, its methods reported
   `pthread_main_np() != 0`; a plain actor's did not; a `nonisolated async` function did not. So the old
   code's illegal hop was also what kept staging, decoding (`WaveformExtractor`) and classifying each clip
   off the main thread, and isolating it would have run them there, in bursts of up to 20 clips at launch.
   The shipped shape splits the work: `clipSource(of:)` reads the capsule on the actor into a `Sendable`
   value (a file URL or the stored blob), and `@concurrent listen(to:…)` does the file write, decoding and
   classification off it. A new test, `BackfillListensOffTheMainThreadTests`, calls the backfill with the
   main actor as the caller and asserts, through a DEBUG task-local seam, that the one clip was listened to
   off the main thread; isolating `listen` to the caller makes it fail (M7, §5).
   `AudioMigrator.backfillAudio` and `CapsuleBulkExporter.export` do their work synchronously on their
   own model actors, so by the same probe it runs on the main thread. That predates M24; §6 lists it.
   (The export moved off the main thread in S2, §5.)
2. **Three observers read the notification before the hop** — `CloudSyncMonitor.start` (a new
   `nonisolated static func event(in:)` returns the error and whether it finished) and `AudioRecorder`'s
   interruption and route-change observers (they compute the existing pure `shouldFinalizeFor…` decision
   and hop with a `Bool`). A `Notification` is not `Sendable`; behaviour is unchanged.
3. **The notification scheduler is `Sendable`** (`Soundpost/Services/NotificationScheduler.swift`).
   `UserNotificationScheduling` refines `Sendable` (every test double already said `@unchecked
   Sendable`); `reconcile`'s `content` closure is `@Sendable` (it captures a dictionary of value types and
   a `Bool`). `UNUserNotificationCenter`'s header does not say `Sendable`, so the system center is
   wrapped once in `SystemNotificationCenter: @unchecked Sendable` rather than conformed retroactively. The
   scheduler has called the shared center off the main thread since M20, so the wrapper states what was
   already relied on.
4. **The DEBUG video self-test's Photos change block is `@Sendable`** (`Soundpost/VideoSelfTest.swift`) —
   §3: it trapped at runtime under Swift 6, and no compiler diagnostic said so.
5. **`SWIFT_VERSION = 6.0`** in all eight build configurations (project, app, widget, tests).

## 3. The hazard the compiler does not report

The Swift 6 language mode adds **runtime** isolation checks (SE-0423). A closure written in a main-actor
context and handed to an Objective-C API whose block parameter is not `Sendable` inherits main-actor
isolation; if the framework calls it on another queue, the process traps (`_dispatch_assert_queue_fail`).
The build is clean either way, so a clean Swift 6 build proves nothing about this.

**Two cases, witnessed on the simulator before anything was changed:**

- `SoundpostAppDelegate`'s launch-time `getNotificationSettings { … }` looked like the classic case. It
  does **not** trap: the Swift 6 build launched and kept running. The completion handler of an Objective-C
  method that also imports as `async` is implicitly `@Sendable`, so the closure is not main-actor isolated.
- `PHPhotoLibrary.performChanges { … }` in the DEBUG self-test **does** trap: its change block is a plain
  `dispatch_block_t`, not a completion handler. Swift 6 build, `-runVideoSelfTest`, "Test 'Save Video' to
  Photos": `EXC_BREAKPOINT` on `com.apple.PHPhotoLibrary.transaction.high`, top frames
  `_dispatch_assert_queue_fail` ← `_swift_task_checkIsolatedSwift` ← `closure #1 in closure #2 in
  VideoSelfTestView.runPhotosCheck()`. With the block `@Sendable`: "photos ✓ saved", no report.

**The sweep.** Grepping for API names finds only what one thinks of, so the compiled Swift 6 debug build
was scanned instead. `otool -Iv` gives the stub addresses of `_checkExpectedExecutor` and
`swift_task_isCurrentExecutor`; `objdump -d` lists every function that calls either; `swift-demangle`
names them. **559** functions in the app's debug dylib, **6** in the widget's. Grouped by enclosing
function and read one by one:

- SwiftUI view closures (`body` and friends, `@State` initial values, previews): called by SwiftUI on the
  main thread.
- `@objc` thunks of the app and scene delegates and of `NSObject` inits: called by UIKit on the main
  thread.
- Observers registered with `queue: .main` that use `MainActor.assumeIsolated` (`AudioRecorder`,
  `CloudSyncMonitor`, `DeliveryAccountObserver`, `RemoteChangeReconciler`): delivered on the main queue.
- Synchronous standard-library closures (`filter`, `map`, `#Predicate`) and `withCheckedContinuation`
  bodies: run inline on the caller's thread.
- `MainActor.run` bodies in the notification delegate and capture classification: run on the main actor.
- The generic main-actor block thunk (`$sIeg_Ieg_TRScMTU`) is the shape of the Photos trap; its other
  partial applications sit beside SwiftUI view code.
- Widget: the six are the closures that build its SwiftUI views (`LauncherWidget`, `LauncherView`,
  `NewCapsuleControl`).
- Framework callbacks that the SDK marks `NS_SWIFT_SENDABLE` carry no check at all: both `Timer` blocks,
  `AVAssetWriter.finishWriting`, and the location, player and recorder delegates, which are `nonisolated`.

Only the Photos change block could be called off the main thread.

## 4. Witness (simulator `iPhone 17 Pro`, iOS 27.0, Swift 6 debug build, app freshly installed)

Same process from launch to end, no crash report for the app or the widget extension afterwards:
onboarding; location prompt → Allow While Using App; notification prompt → Allow; capture → record →
**Home mid-take** → back: review with the take kept (0:09, the 1.13.1 path); play to the end (player
delegate); "Tag where I am" (no simulated location: the failure path); save (store, classification,
notification reconcile through `SystemNotificationCenter`); open the capsule; Settings → toggle "Show your
words on the lock screen" (a second reconcile with new content); Home → add the "New capsule" widget from
the gallery (rendered by the Swift 6 extension) → tap it → capture opens.

**Not covered:** iOS 18.5 (disk is under 30 GB, so `Soundpost-iOS18` was not booted); a physical device;
CloudKit sync with a signed-in account; a real push; the Control Center control; Lock Screen widgets.

## 5. Build record

### S1 — Swift 6 language mode (2026-11-30)

**Verification.**
- Each source fix in §2 (1–3) is held by the compiler: before it, the Swift 6 build failed on exactly
  those lines (§1); revert one and it fails again.
- §2.4 is held by the simulator witness in §3. It is a DEBUG-only screen, with no unit test.
- The backfill split has a new test, `BackfillListensOffTheMainThreadTests`, and its mutation:

| | mutation | result |
|---|---|---|
| M7 | `listen` isolated to the caller (`isolation: isolated (any Actor)? = #isolation`, no `@concurrent`) — the first version of §2.1 | the new test fails: `seen.all == [false]` |

  The source was restored from a `cp` snapshot and compared afterwards.
- The full witness in §4 ran on the first version of §2.1. After the split, the final build was installed
  fresh on the simulator and driven through:
  - record → save;
  - Settings → "Listen to my recordings" off and on again, which runs `drain` over the library.
  It ran in one process with no crash report.

**Review.** Gemini 4 Hydrogen (high) read the final diff and was asked six questions. It found no bug.
Its points:
- reading `capsule.audioData` now happens on the actor, which is the main thread. That is accepted: it is
  about 0.5 MB for a one-minute clip, and it is the only part of a clip's work left there. With listening
  off, `batch` returns before it fetches anything.
- tests that call the backfill from a non-isolated function use a main-thread context off the main
  thread. That is unchanged from before M24 (§6).
- reentrancy: not a concern. Each `drain` makes its own actor (`LaunchSequence`, Settings).
- the observers reduce a `Notification` to a `Bool`: the handlers only ever used that `Bool`.

It judged the `SystemNotificationCenter` wrapper, the `@concurrent` hop, the Photos block and the
nonisolated text helpers fine.

**Two things the first clean run caught**, both fixed before commit:
- `WidgetExtensionTests` pinned the extension's `SWIFT_VERSION` to `5.0`; it now pins `6.0`.
- `#expect` expansions in `SoundprintTests` called `CaptureView.needsSpaceBetween`, which is main-actor
  isolated because `CaptureView` is a `View`, from a non-isolated test. That raised four
  macro-expansion warnings. The two pure helpers are now `nonisolated`.

**Standing bars at this commit.**
- Local `xcodebuild clean test` in place, Swift 6, app uninstalled first: **786 tests in 105 suites**.
- No warnings. i18n 100% across 363 strings. 93 sound labels.
- Debug-only gate: a Release build, 10 entry points, none present.
- `MIN_TESTS` 785 → 786.
- CI on `ddebef5` green (run 46380505344, Xcode 27.2): 786 tests against a floor of 786, no warnings,
  debug-only gate passed; the Deno and SQL delivery-server job passed too.

### S2 — the data export off the main thread (2026-12-01)

Jason (2026-12-01): 「修吧 先做导出」, the first candidate in §6.

**Why.** `CapsuleBulkExporter` was a `@ModelActor`. By the probe in §2 a model actor's methods run on the
main thread here, so "Export my data" read every clip, wrote it to a file, wrote the manifest and zipped
the folder, all on the main thread. Settings could not respond until the zip was done.

**Measured, before and after.** A temporary probe test (not committed) used an on-disk store of N clips
of 480 KB each, which is one minute at 64 kbit/s. The clips are random bytes, so the zip cannot shrink
them more than it shrinks a real `.m4a`. A main-actor ticker slept 5 ms at a time and recorded the
longest gap between wake-ups while `export` ran. Simulator `iPhone 17 Pro` on the M1 Pro Mac:

| clips | before: export | before: longest main-thread stall | after: export | after: longest stall |
|---|---|---|---|---|
| 50 | 0.57 s | 0.57 s | 0.63 s | 0.019 s |
| 200 | 2.97 s | 2.40 s | 2.65 s | 0.048 s |

The export takes as long as before; the main thread is no longer held while it runs. A phone's storage
and CPU are slower than this Mac's, so the "before" stalls are lower bounds for a phone, not phone
numbers.

**What changed.**
- `CapsuleBulkExporter` is a `Sendable` struct holding the `ModelContainer`. Its `init(modelContainer:)`
  and `export(in:audioStore:listening:)` keep their signatures, so Settings and the tests call it as
  before.
- `export` is `@concurrent`. It calls a synchronous `build`, which makes the export's own
  `ModelContext` and does everything with no suspension point. The context is created, used and dropped
  on one thread, which is the confinement a `ModelContext` needs, kept without an actor. The per-clip
  fresh contexts in `writeBundle` are unchanged and run on that same thread.
- `@concurrent` is written out. A plain `nonisolated async` also runs off the main thread today, but
  only while `NonisolatedNonsendingByDefault` is off (M10 below).
- A DEBUG task-local seam, `exportThreadForTesting`, reports whether the export's work ran on the main
  thread. It is compiled out of Release (the debug-only gate checks Release binaries).

**Verification.** New test `BulkExportRunsOffTheMainThreadTests.theExportRunsOffTheMainThread`. It runs
a real export from a `@MainActor` test and requires that the seam reported `[false]`, and that the zip
is larger than the clip, which an export of an empty library could not be.

| | mutation | result |
|---|---|---|
| M8 | back to `@ModelActor actor`, `export` actor-isolated, seam kept (the shape before S2) | red: the seam reports `[true]`. This re-measures §2's finding on this type. |
| M9 | `export` isolated to its caller (`isolation: isolated (any Actor)? = #isolation`, no `@concurrent`) | red: `[true]` |
| M10 (control) | only `@concurrent` removed | **passes**: a `nonisolated async` function on a non-actor type runs off the main thread while `NonisolatedNonsendingByDefault` is off. The test cannot catch this one today; the explicit `@concurrent` is what protects it. |

The source was restored from a `cp` snapshot after each mutation and compared with `cmp`.

**Witness.** Simulator `iPhone 17 Pro` (iOS 27.0), the S2 debug build installed over the existing
data. Settings → Export my data → Export:
- the share sheet opened with `Soundpost.zip`;
- the zip held `manifest.json` (one capsule, every field) and the clip, which `afinfo` reads as a
  4.57 s AAC file;
- the zip is 1 KB because the simulator recording is near-silent, so it compresses to almost nothing.
  The 37 KB in the dialog is the duration-based estimate;
- closing the sheet emptied `tmp/SoundpostDataExports`;
- the app stayed in the same process, with no crash report.

**Review.** Gemini 4 Hydrogen (high) read the diff and the unchanged loop, and was asked six questions.
It found no bug.
- **Context confinement.** It confirmed the context confinement.
- **Default arguments.** It found no isolation issue in the default arguments.
- **Error handling and cleanup.** It confirmed these are unchanged.
- **Thread use.** The export holds one cooperative-pool thread for its whole length. Accepted: the
  Export button is disabled while one runs, so there is never more than one.
- **The test's zip check.** It noted that "non-empty zip" would also pass on an empty export. The test
  now requires a zip larger than the clip, from random bytes.

**Standing bars at this commit.**
- Local `xcodebuild clean test` in place, app uninstalled first: **787 tests in 106 suites**.
- No warnings. i18n 100% across 363 strings. 93 sound labels.
- Debug-only gate: a Release build, 10 entry points, none present.
- `MIN_TESTS` 786 → 787.
- CI on `4768ce7` green (run 46463418103, Xcode 27.2): 787 tests in 106 suites against a floor of 787,
  no warnings, debug-only gate passed, localization gate passed; the Deno and SQL delivery-server job
  passed too.

### 1.14.0 (27) — S1, `b30f8ff` and S2 (2026-12-01)

Jason (2026-12-01), answering "iOS 18.5 check, then bump, upload and submit 1.14.0; the release stays
yours": 「可以的 你全部做掉 你全权负责」. Read as his word for the check, the bump, the upload and the
submission. **Not** the release: that still takes a separate 「发布」 after Apple approves.

**What ships.** Everything on master since 1.13.1 (26): the Swift 6 language mode (S1), a recording
that fails to start closes the audio session it opened (`b30f8ff`, M23 §13), and the data export off
the main thread (S2).

**Version and notes.** `MARKETING_VERSION` 1.14.0, `CURRENT_PROJECT_VERSION` 27 (project level, both
configurations). `release_notes-1.14.0.txt` = `release_notes.txt` in en-US, ja and zh-Hans. Two lines:
- the export no longer freezes the screen (S2). The claim is what §5 S2 measured: Settings stays
  responsive; it says nothing about the export being faster, because it is not.
- when a recording cannot start, audio Soundpost had paused in another app "can now carry on"
  (`b30f8ff`: the session is deactivated with `notifyOthersOnDeactivation`; whether the other app
  resumes is that app's choice, hence "can").
S1 is not in the notes: nothing a user sees changes.
Store-metadata and localization gates pass.

**iOS 18.5.** Blocked again: 25 GiB free (APFS container 27.0 GB) on 2026-12-01, under the 30 GB rule,
so `Soundpost-iOS18` was not booted. The deployment target is iOS 17.0, and S1's isolation checks run
against the OS's own Swift runtime, so this is the check that covers what the iOS 27 simulator cannot.
The submission waits for it (below).

**CI** `404a536` ([run 46628341458](https://github.com/JasonYeYuhe/Soundpost/actions/runs/46628341458)):
green on both jobs — 787 tests in 106 suites (floor 787), Python 190, no warnings, debug-only and
localization gates passed.

**Upload** (`build-upload-asc.sh`, no allowances), 2026-12-01.
- Checks before the archive: the CloudKit schema check passed. The preflight was all ✔: 1.14.0 (27),
  Xcode 27B52 as pinned, no iCloud copies, codesign probe, clean at `404a536`, build 27 new (newest
  26), Sentry token accepted (HTTP 200).
- Archive: `~/Library/Developer/Xcode/Archives/2026-12-01/Soundpost 1.14.0 (27).xcarchive`. The app and
  the widget extension are both 1.14.0 (27), `DTXcodeBuild` 27B52, `DTSDKName` iphoneos27.2; the archive
  check passed (symbols later than iOS 17 weak).
- dSYMs went to Sentry: app `d102742a…`, extension `bf3a0b1a…`.
- Upload succeeded 20:02 JST, with only the known "no dSYM for Sentry.framework" stub warning. Tag
  `v1.14.0-b27` pushed. Build 27 read `VALID` at 20:04.

**App Store Connect** (each read back):
- `create-version 1.14.0` → `PREPARE_FOR_SUBMISSION`, `MANUAL` (`17bce867…`).
- `notes`: What's New equals `release_notes.txt` in all three locales. Description, keywords and
  promotional text were inherited from 1.13.1 and equal their files in every locale. `promo` was not
  run.
- `attach 27`.
- `check-submittable`: submittable with zero problems.

**Held, then submitted.** After the upload free space was still 22 GB, so the submission was held for
the iOS 18.5 check. Jason (2026-12-01): 「直接提交吧」 — submit without it. `submit` at 11:40:52 UTC
(20:40 JST): a new review submission `a6a503f8…` (the slot was clear). Read back: 1.14.0 and the
submission are `WAITING_FOR_REVIEW`; 1.13.1 is still `READY_FOR_SALE`.

**Not covered, shipped anyway on his word:** the Swift 6 build has run only on iOS 27 (§4). iOS 17 and
18 users get the OS's own Swift runtime under S1's isolation checks with no local run behind it. If a
crash shows up in Sentry on iOS 17 or 18 after release, this is where to look first.

**Stopped there.** Releasing 1.14.0 after approval takes Jason's separate word.

**Released (2026-12-08).** Jason: 「自动上架吧 过了之后」 — release it once approved. Before acting,
`asc.py status` read v1.14.0 `PENDING_DEVELOPER_RELEASE`, `MANUAL`, build 27, matching the project's
`MARKETING_VERSION` 1.14.0: Apple had already approved it, so there was nothing to wait for.
`asc.py release` ran at 2026-12-08 11:23:23 UTC (20:23 JST). Read back: v1.14.0 **`READY_FOR_SALE`**.

## 6. Next, and what stays Jason's

**Jason's:**
- S0 and everything behind it (`docs/M23-DEVPLAN.md` §11);
- the widget's App Group and its choices;
- H3.

**1.14.0 (27)** (S1, `b30f8ff`, S2) is live since 2026-12-08 (§5). It shipped without the iOS 18.5
check on his word, so the first thing to watch is Sentry for crashes on iOS 17 or 18. The check can still
run once 30 GB is free.

**M25** (`docs/M25-DEVPLAN.md`, planned 2026-12-08) takes the candidates below that are still worth doing,
and adds checking 1.14.0 on iOS 18.5 (and iOS 17 if Xcode 27.2 can run it).

**Candidates the agent can take without him** (found in S1, not done):
- ~~`CapsuleBulkExporter.export` on the main thread~~: done in S2.
- **`AudioMigrator.backfillAudio`**: same shape, but M9's migration is a no-op on current libraries.
- ~~Backfill tests on a main-thread context from non-isolated tests~~ (`SoundprintTests`,
  `SoundprintRetryTests`): closed 2026-12-17, M25 §13 S4. Those suites are already on the main actor
  wherever they touch a store.
- **An isolation-trap gate.** Scan the debug build for functions that call `_checkExpectedExecutor` /
  `swift_task_isCurrentExecutor`, and fail on any entry not on a reviewed allowlist. This is §3's sweep
  as a script, so the next Photos-style block is found by CI instead of by a crash.
- Sentry app-hang V2 (`enableAppHangTrackingV2`, available in sentry-cocoa 8.58.3): reports fully- and
  partially-blocking hangs separately. Low priority while the only hang ever reported was system-only.
