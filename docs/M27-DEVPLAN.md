# M27 — 1.15.0: the widget reaches people

Written 2026-12-25 at `6edcc98`, for a fresh session. Plan and record in one file: add what you did to §8.
Everything in §2 is a snapshot; check it again before relying on it.

## 1. Goal

Ship what is already on master (the "Coming up" widget, calendar-day counts, the onboarding fix) as **1.15.0 (29)**,
with one more user-visible bug fixed (S1) and a store page that says the widget exists.

It is a small version on purpose. The widget is its feature; nothing else new goes in unless Jason asks.

## 2. Where things stand (2026-12-25)

| What | State |
|---|---|
| master | `6edcc98`, both workflows green (51374143402, 51374144045), 801 tests each |
| 1.14.0 (27) | live since 2026-12-08; Sentry has no issue for it (read 2026-12-25) |
| 1.14.1 (28) | submitted 2026-12-17, `WAITING_FOR_REVIEW`, `MANUAL`. 1.12.0 once waited 11 days |
| Version on master | still 1.14.1 (28): nothing can be uploaded before the bump |
| Floors | `MIN_TESTS` 801, `MIN_TESTS_OLD_IOS` 801, `MIN_PY_TESTS` 203 |
| Toolchain | Xcode 27.3 (27C47), pinned; the Mac's default, so no `DEVELOPER_DIR` |
| App Group | registered, on both App IDs; a signed archive and App Store export passed at `6933ab4` |
| Disk | 15 GB free: under the 30 GB line, so no simulator may be booted without Jason's exception |
| `iPhone 17 Pro` | booted, shared; its lock was held by another session when this was written |

On master and not in 1.14.1: `840282d` (day counts, onboarding), M26 `c963534`..`6edcc98` (the widget; the app's strip
counts calendar days). `072e05c` is the toolchain only.

## 3. Settled: do not ask again

- Pro stays hidden (`ProOffer.isOnSaleInThisBuild == false`). iOS 17.0 stays the floor.
- The widget shows seals and echoes, Home Screen only. Jason was told these defaults and has not changed them.
- The rules of M25 §1 still hold, except that the App Group and its entitlement now exist and the pin is 27.3:
  calm, literal copy in EN/JA/ZH-Hans; no counters, streaks, nags or new notification kind; no new CloudKit
  field, URL scheme or dependency; delete no audio.

## 4. Steps

**S1 — the opened capsule counts days like its notification.** `ResurfaceView.elapsedPhrase`
(`Soundpost/Views/ResurfaceView.swift:218`) passes two dates to `RelativeDateTimeFormatter`, which counts elapsed
time. The notification that leads to that screen counts calendar days since `840282d`. Measured with the
formatter, for sounds recorded at 20:00 and opened at 09:00:

| Calendar days | The notification says | The screen says |
|---|---|---|
| 14 | 14 days ago | 1 week ago |
| 2 | 2 days ago | 1 day ago |
| 1 | 1 days ago | 13 hours ago |

- Count from calendar components, as `UpcomingDates.distance` does for future dates. Reuse or extend that function
  rather than write a third one. It names only today and tomorrow today; decide what the past needs ("yesterday")
  and read the whole sentence "You captured this …" in all three languages.
- The same phrase goes to `SoundSummaryWriter` as a fact; check that nothing there parses it.
- Tests must fail with the old arithmetic, including one across a clock change.
- English has no plural forms for these counts: "1 days ago" in the three strings of `NotificationCopy.swift`, and
  "in 1 days" on the capture screen (`CaptureView.swift:420`). An echo can be set for tomorrow (it is the edit sheet's
  default), so people can see both. Give the strings plural forms in the catalog; Japanese and Chinese need none.

**S2 — a run with the data-race checks on.** Since the pin moved to 27.3 the compiler no longer emits a check for the
M24 S1 mistake, so it would be a silent race (M25 §13, S3.1). Run the suite once in Debug with
`-Xfrontend -enable-actor-data-race-checks`.
- Do it on a throwaway branch by editing `ci-old-ios.yml` there and starting it with
  `gh workflow run ci-old-ios.yml --ref <branch>`. It costs no local disk.
- First prove the run can fail: put the S1 shape in a `#if DEBUG` path that a test reaches, and see it trap.
- If the real code is clean, record that and decide whether keeping the flag in that workflow is worth it. If it
  finds something, fix it before the release.

**S3 — Sentry app-hang V2 (optional, first to drop).** `options.enableAppHangTrackingV2 = true`. Read in the 8.58.3
headers: it wins over `enableAppHangTracking`, and `enableReportNonFullyBlockingAppHangs` is on by default. Follow
M25 §4E, including the source pins for the privacy options.

**S4 — the store page and What's New.** Drafts are in §5.
- Add the widget line to each `description.txt`, and a claim for it to `CLAIMS` in
  `scripts/check-store-metadata.py`. The existing `"widget"` claim already passes on the launcher's line, so use
  the widget's own name.
- `release_notes-1.15.0.txt` and `release_notes.txt` must be identical in each language.

**S5 — screenshots (only with disk or Jason's exception).** The store's four, taken 2026-11-12, still match the app
except that the strip now reads in days where it said "in 1 week". They carry over to a new version by
themselves, so 1.15.0 can ship without new ones. With 30 GB free, or his yes: retake the four with
`scripts/screenshots.sh`, and propose a fifth of the widget on a Home Screen. The fifth needs a new screen in
`asc_policy.SCREENSHOT_SCREENS` and hand work, because the script only drives the app.

**S6 — 1.15.0 (29).** §6.

Order: S1, S2, S4, then S3 and S5 if they are worth it, then S6. S1 to S5 do not wait for 1.14.1.

## 5. Copy drafts

Not reviewed by Jason yet. The names match the widget's own strings.

**What's New**

EN
> • A new Home Screen widget, "Coming up", shows the next days a capsule opens or echoes. It shows dates only, never which capsule or what is in it.
> • Days are now counted on the calendar. An echo could say "13 days ago" for a sound recorded 14 days earlier.
> • At large text sizes, the welcome pages no longer cut off their text and buttons.

JA
> • ホーム画面に置ける新しいウィジェット「もうすぐ」で、次にカプセルが開く日や、こだまする日を確認できます。表示するのは日付だけで、どのカプセルか、何が入っているかは表示しません。
> • 日数を暦の日付で数えるようになりました。これまでは、14日前に録音した音が「13日前」と表示されることがありました。
> • 文字サイズを大きくしているとき、最初の案内画面の文章やボタンが途中で切れないようになりました。

ZH-Hans
> • 新的主屏幕小组件「即将到来」会显示接下来胶囊开启或回响的日子。只显示日期，不显示是哪个胶囊，也不显示里面的内容。
> • 天数现在按日历计算。以前，14 天前录下的声音可能会显示成「13 天前」。
> • 系统字号较大时，欢迎页的文字和按钮不再被截断。

**Description, one new line after the capture-doors line**

> EN: - A "Coming up" widget for your Home Screen shows the next days a capsule opens or echoes — dates only, never what is inside
> JA: - ホーム画面の「もうすぐ」ウィジェットに、次にカプセルが開く日やこだまする日を表示——表示するのは日付だけで、中身は表示しません
> ZH: - 主屏幕小组件「即将到来」显示接下来胶囊开启或回响的日子——只显示日期，不显示里面的内容

## 6. Release

**1.14.1 comes first.** App Store Connect holds one unreleased version at a time, so 1.15.0 cannot be created
there until 1.14.1 is out.

| 1.14.1 is | Do |
|---|---|
| `WAITING_FOR_REVIEW` / `IN_REVIEW` | Keep building. Never cancel the submission |
| `PENDING_DEVELOPER_RELEASE` | Tell Jason. `asc.py release` only when he says 「发布」 |
| Rejected | Tell Jason the reason in plain words. Rebuild route: end of M25 §13. Keep the review thread (`asc_policy.THREAD_KEEPING_PATH`) |

Then, for 1.15.0:

1. `MARKETING_VERSION` 1.15.0 and `CURRENT_PROJECT_VERSION` 29 (project level, Debug and Release), with the notes,
   in one commit. **Both** workflows must be green on exactly that commit; the preflight refuses the upload otherwise.
2. Before archiving: the screen must be unlocked
   (`ioreg -n Root -d1 -a | grep -A1 IOConsoleLocked`) and the two signing probes in the global CLAUDE.md must pass.
3. **Ask Jason before uploading and submitting.** Show him the final three-language text in that message.
4. `eval "$(grep -E '^export SENTRY_' ~/.zshrc)"`, then `scripts/build-upload-asc.sh`. Without the token the dSYMs are
   skipped.
5. `asc.py create-version 1.15.0`, `notes`, `description`, `attach 29`, `check-submittable`, `submit`. Not `promo`:
   it also writes the live version. If Apple added an age-rating question, stop and ask him.
6. Stop there and tell him. Release only on 「发布」.
7. Afterwards read Sentry for `com.soundpost.Soundpost@1.15.0+29`. This is the first shipped build with an App
   Group, so watch for store-opening errors and for anyone reporting an empty library.

## 7. Waiting on Jason, outside 1.15.0

- **A push on his real phone.** Delivery was proven on a simulator through Apple's sandbox, not through production.
  M23 §4A's Option B needs no database change: seal a capsule about three days ahead, keep the app open ten
  seconds, then leave Soundpost closed on every device for the 24 hours before 09:00 on that day, and see whether
  the notification comes. The agent reads the job's status before he opens anything.
- **The S5.2 deploy** (failure reasons in the delivery log; in the repo since `d0a4a30`, never deployed). It waited for the push test.
  The agent prepares the command and the before/after reads; he runs it.
- **Not planned:** the stale-cancel family (migration 0004), B1 and B2 (M23 §11, §4F.3). Wait for the real-phone push.

## 8. Record

- **2026-12-26, the state checked again.** 1.14.1 (28) still `WAITING_FOR_REVIEW`; `2b138f0` green on both workflows;
  no Sentry issue for 1.14.0; 20 GB free, so no simulator is booted. `iPhone 17 Pro` was already running and its lock
  was free.
- **2026-12-26, S1.** The reveal counts calendar days: `ResurfaceView.elapsedPhrase` now goes through
  `UpcomingDates.distance`, which also handles the past ("yesterday", "14 days ago", "8 months ago").
  - **§4's table is wrong on one point.** An echo's notification opens the capsule's page, not the reveal
    (`CapsuleOpenRoute`), and a seal's notification gives no count. So nobody saw "14 days ago" lead to "1 week
    ago". The reveal was still wrong by itself: yesterday evening read "13 hours ago".
  - "today" can happen (a capsule can be sealed until later the same day), so the sentence has to take it. In
    Japanese に does not follow 昨日 or 今日, so that sentence is now 「この音を残したのは%@です」. English and
    Chinese read right unchanged.
  - **A second cause of the same error.** Counts started from the beginning of the day, which is 01:00 where the
    clocks skip midnight (Chile, Egypt, Lebanon, the Azores, Cuba): everything recorded on that day was one day
    short, everywhere the app counts. Both ends are now taken at noon, as `Almanac` already did.
  - English plurals for the three echo notifications and the capture screen. "%lld days" on the Pro screen has
    none: that screen is hidden.
  - `SoundSummaryWriter` only puts the phrase in its prompt; nothing parses it.
  - 801 → 806 tests. All five new ones failed with the old arithmetic, the start of the day and the old catalog
    put back. Clean local build, no warnings. Floors 806 / 806 / Python 203.
  - `a13e64a` green: 51905379233 (iOS 27) and 51905379242 (iOS 18.5), 806 each.
- **2026-12-26, S4.** The widget's line is in the three descriptions, and `check-store-metadata.py` asks for it by the
  widget's own name (`coming-up-widget`). The new Python test removes that line and leaves the launcher's: the old
  gate passed all three languages, the new one fails each. Python floor 203 → 204. What's New is §5's draft with one
  measure word changed in Chinese (哪个胶囊 → 哪一枚胶囊, as the description says it). Jason approved the text in
  all three languages on 2026-12-26.
- **2026-12-26, S3 dropped.** Nothing in Sentry asks for it (the one hang on record is from 2026-11-10). 1.15.0 is the
  first build with an App Group and its reports are to be read for that; changing how hangs are reported in the
  same version would blur them.
- **2026-12-26, S5 not done.** Under 30 GB free. The four screenshots carry over.
- **2026-12-26, the version.** 1.15.0 (29) at the project level, Debug and Release, with the notes.
  `0e7d073` green: 51906720779 (iOS 27) and 51906720873 (iOS 18.5), 806 each, Python 204.
- **2026-12-26, S1 on a screen.** On `iPhone 17 Pro` (already running), in Japanese, with the demo data changed for the
  look and put back: a capsule recorded at 20:00 the day before opens on 「この音を残したのは昨日です」, one line.
- **2026-12-26, S2: no race found.** Branch `ci/race-checks`, runs 51905969339 and 51908519484: a Debug build with
  `-enable-actor-data-race-checks`, run on iOS 27 and on iOS 18.5.
  - 806 of 806 tests on each, no crash, and no "data race detected" line. Then the app over the demo data, 12 s on
    each of the six store screens (gallery, detail, search, capture, settings, doors): still running every time.
  - **The run can fail.** The control is the S1 mistake: a main-actor closure handed on as `() -> Void` and run on a
    global queue. It stopped the test process on both systems, in `closure #1 in RaceControl.make(the:)`.
  - What 27.3 leaves out, more exactly than M25 S3.1 had it: the check is missing from a `() -> Void` closure (Photos'
    change block) and still emitted in one that takes an argument and returns a value (`UIColor`'s provider).
  - Not covered: recording, the share and export sheets, and the widget extension, which no test here runs.
  - The first run counted nothing on iOS 27. The branch had asked for parallel testing, which clones the simulator and
    prints another log; its 806 passes were counted by hand, and the second run is the proper one.
  - **Kept.** `ci-old-ios.yml` now builds with the flag on every push, at no extra time. A step fails if the app holds
    fewer than 3,000 of these calls (5,416 with the flag, 1,108 without), so a later Xcode cannot drop it in silence.
  - `ci/race-checks` held the control and was never to be merged. Deleted 2026-12-26 with Jason's yes; its tip was
    `ae0a28d`.
  - `47ae67b` green: 51910044737 (iOS 27, Python 204) and 51910044763 (iOS 18.5, 5,406 of the calls), 806 each.
- **2026-12-26, Jason's answer: 「可以的 没问题 直接发就行」.** Taken as: the text is approved; 1.14.1 is released as
  soon as Apple approves it, without asking again; then 1.15.0 is uploaded and submitted. 1.15.0's own release still
  waits for his 「发布」. 1.14.1 was still `WAITING_FOR_REVIEW` when he said it.
- **2026-12-28, 1.14.1 (28) released.** Apple approved it (seen 14:38 JST); live since 05:39:01 UTC, and the public
  App Store lookup answers 1.14.1. `asc.py release` takes only the project's own version, and master already said
  1.15.0, so it was run from a copy of the tag: `git archive v1.14.1-b28 scripts
  Soundpost.xcodeproj/project.pbxproj | tar -x -C <empty dir>`. Raising the version before the previous one is out
  always needs this.
- **2026-12-28, 1.15.0 (29) uploaded and submitted.** Built from `9b0f38e` (51919280135 and 51919280172 green), tag
  `v1.15.0-b29`, preflight with no override. dSYMs of the app and the widget are in Sentry; the `Sentry.framework`
  dSYM warning is the known one. The text read back from App Store Connect is the approved text in all three
  languages. Read from Apple's copy of the build: `aps-environment` production, CloudKit Production, the App Group on
  both the app and the widget. Submission `6763bb31-59ed-4b88-841b-d997998732c5`, 05:44:48 UTC,
  `WAITING_FOR_REVIEW`, MANUAL.
- **Left:** Jason's 「发布」 once Apple approves 1.15.0. Then Sentry for `com.soundpost.Soundpost@1.15.0+29` (§6.7).
