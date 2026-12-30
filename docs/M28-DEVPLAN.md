# M28 — 1.16.0: found, and passed on

Written 2026-12-29 at `53ae7a5`, for a fresh session; revised the same day after two reviews (§9). Plan and record
in one file: add what you did to §9. §2 is a snapshot; check it again before relying on it.

## 1. Goal

The app works. Almost nobody finds it, and nobody who has it can show a capsule to anyone else. 1.16.0 changes both:

1. **Sharing is open to everyone.** "Share as image" and "Share as video" were built in M11 and M13, tested on every
   push since, and have never been usable by anyone: they belong to Pro, and Pro is hidden.
2. **The store listing uses the words people type.** Name, subtitle, keywords, and screenshots that say what the app is.

Nothing else new goes in unless Jason asks.

## 2. Where things stand (2026-12-29)

| What | State |
|---|---|
| master | `53ae7a5`, both workflows green (52234029405, 52234029363), 806 tests each, Python 204 |
| 1.14.1 (28) | live since 2026-12-28 |
| 1.15.0 (29) | submitted 2026-12-28, `WAITING_FOR_REVIEW`, `MANUAL`. Waits for Jason's 「发布」 (§4 S0) |
| Version on master | 1.15.0 (29) |
| Toolchain | Xcode 27.3 (27C47), pinned; the Mac's default |
| Disk | 12 GB free: under the 30 GB line, so no simulator may be booted without Jason's exception |
| `iPhone 17 Pro` | booted, shared, no lock |
| TestFlight | no tester group exists |

**Search, measured 2026-12-29** with Apple's public iTunes Search API (`/search?term=…&country=…&entity=software&limit=200`).
It is not the App Store's own ranking, only the nearest thing that can be read. Place of Soundpost among the results:

| Store | Found | Not in the results at all |
|---|---|---|
| US | sound capsules 1, soundpost 2, sound memories 38, sound journal 132 | sound diary, audio diary, audio journal, voice journal, voice diary, voice memo, time capsule, future self, letter to future self, on this day, mood journal, field recorder, audio memories |
| JP | soundpost 2, 音信 2, 音の記憶 98 of 103, 環境音 録音 129 of 136, 思い出 録音 176 of 179 | 音日記, タイムカプセル, ボイスメモ, 音声日記, 声の記録, 未来の自分, 未来への手紙 |
| CN | 声音胶囊 1, soundpost 1, 声音收藏 8, 时光胶囊 73 | 声笺, 声音日记, 时间胶囊, 语音日记, 给未来的自己, 声音记录, 录音日记 |

**What does rank:** apps with the exact phrase in their *name*, even with no ratings. Places of such apps with 0–3 ratings:

| Phrase | Places |
|---|---|
| US "sound journal" | 3, 7, 11, 12, 13 |
| US "sound diary" | 1, 2, 4 |
| US "time capsule" | 3, 5, 6, 8, 9, 10 |
| JP タイムカプセル | 6, 7, 8, 11, 12, 15, 16 |
| JP 音日記 | 2, then 27 and below |
| CN 时间胶囊 | 14, 29, 30, 46 (harder: the leaders have thousands of ratings) |
| CN 声音日记 | 24 |

The subtitle does much less: the live one says "voice journal", and Soundpost is not in the first 189 for it.

**The store and the repo disagree.** The live subtitles are "Audio memories & voice journal", 「音の記憶とボイスジャーナル」
and 「声音的记忆与语音日记」. `metadata/*/subtitle.txt` says something else in all three: `asc.py` has no command that
sends a name or a subtitle, and nothing compares them.

**Screenshots.** Four bare app screens with no words, taken 2026-11-12. Search results show the first three. The
waveforms in them look alike, because `DemoData.seed` draws all of them with one formula.

Store analytics: `asc.py analytics`. Its numbers never go into this file (§3).

## 3. Rules

M25 §1 still holds, with the App Group and the 27.3 pin as M27 §3 says. The ones that matter most here:

- Pro stays hidden (`ProOffer.isOnSaleInThisBuild == false`); iOS 17.0 stays the floor. Settled.
- Calm, literal copy in EN, JA and ZH-Hans. **Every listing word is true of the shipped app**, keywords included.
- No prompts to share, no counters, no reward for sharing, no link or tracking added to what is shared.
- A sealed capsule that is not due cannot be shared. Today only the video has a check of its own, and only at the tap (S1).
- The repo is public: no analytics numbers, no user data.
- Every commit: all tests pass, no warnings, both workflows green. Floors go up with new tests, and down only by tests
  removed on purpose, named in §9. A new test is seen failing on the old code first.
- **Nothing in §7 is decided until Jason says so.** The code for D1, D2 and D7 may be built with the recommended answers;
  nothing is uploaded, and the site is not pushed, before his answers are in §9.

## 4. Steps

**S0 — 1.15.0.** Check `asc.py status` first and restart the watch if it is still in review.

| 1.15.0 is | Do |
|---|---|
| In review | Keep building. Never cancel the submission. 1.16.0 cannot be created until 1.15.0 is out |
| `PENDING_DEVELOPER_RELEASE` | Tell Jason. Release only on his 「发布」. If master already says 1.16.0, run `asc.py release` from a copy of the tag `v1.15.0-b29` (M27 §8, 2026-12-28) |
| Rejected | Tell Jason why in plain words first. Rebuild from `v1.15.0-b29`; keep the review thread |

A day and a week after release, read Sentry for the full name `com.soundpost.Soundpost@1.15.0+29` (a short name
matches nothing). It is the first build with an App Group: look for store-opening errors.

**S1 — sharing for everyone.** (Jason's D1.)

- Remove the gate rather than set it to true: `ProGate.canExport`, the `gate` argument and `.needsPro` in
  `VideoExportPolicy`, and in `CapsuleDetailView` the paywall branch and sheet (`exportControl`, `exportVideoTapped`,
  `showingPaywall`) and the `StoreService` it then no longer uses. The video-size warning, the progress row, Cancel and
  the temp-file cleanup stay as they are.
- **A capsule can be sealed while its video renders, and is then shared anyway.** "Seal to the future" stays tappable
  during a render; `seal(until:)` waits for a sync before it leaves the screen, and stays on it when reminders are off;
  the finished render then opens the share sheet. The picture path has no check at all. Turn off Seal and
  Edit while a render runs (Cancel is there; an open Seal or Edit sheet would also swallow the share sheet and leave the
  file behind), and check `isContentVisible()` on both paths immediately before the share sheet is presented. Test first.
- **The place comes off the shared card** (D7). `ShareCardView` prints it, and `LocationProvider.reverseGeocode` takes
  `placemark.name` first, which is often a street address: someone who tagged home would send their address and the time.
  It also keeps an App Store answer true: `sharedLocation` is "no" because the card could not be reached (M23 §13,
  2026-11-21). Date, mood and note stay. If Jason wants the place on it, that answer is his to give again before `submit`.
- "Share as video" is not offered for a capsule whose sound is not on this phone. Today it would answer "Please try
  again", which cannot help.
- Pro must stop promising it: two rows in `ProPaywallView`, the header there and the Settings footer that say Pro "adds richer ways to
  make and share", `Soundpost.storekit`, the unused catalog strings, and the comments that say export is Pro: `ProGate`, `ProOffer`,
  `VideoExportPolicy`, `CapsuleExporter`, `CapsuleDetailView`, `ProPaywallView`, `ProOfferTests`, `PrivacyInfo.xcprivacy`.
  What's New (§5) already reuses the removed row's sentence about the video.
- Tests that pin the old rule change on purpose: `ProGateTests`, `LapseSafetyTests`, `VideoGateTests`,
  `ProOfferTests.paywallViews` (the detail screen no longer opens a paywall), and `CapsuleExporterTests` if the `.m4a`
  goes. Write "anyone may share a visible capsule" first and see it fail.
- **"Share as image" sends two items today, a picture and an `.m4a`.** An app that takes only one kind may not be
  offered at all. Look at the real share sheet: is "Save Image" there, with both items and with the picture alone?
  Default: the picture alone, since the video carries the sound. Then `CapsuleExporter.audioFileURL` goes if nothing
  else uses it.
- Look at a picture and a video with a short note and with one of about 500 characters, in three languages. Notes have no
  length limit and the picture has no line limit; cap it as the video does if the long one is unreadable. The demo capsules
  have no sound, so the video needs a capsule recorded in the simulator.
- "Made with Soundpost" is on both. It is enough to find the app: "soundpost" finds it first or second in all
  three stores. Check that again after S2's names are live.
- **Copy that sharing makes untrue.** Lines 20 and 23 of each `description.txt` say recordings go "nowhere but your own
  iCloud" and "nowhere else". §5 has all six corrected lines and the line for the feature. Its claim in
  `check-store-metadata.py` keys on "picture or a short video", 画像や短い動画 and 图片或短视频, because "share" is now in line 20 too. Search the app's
  own strings for the same promise.
- Nothing is collected, so the privacy label does not change. The privacy page gets one paragraph (S4).

**S2 — the words in the listing.** (Jason's D2; drafts in §5.)

- `asc.py listing`: sends `name.txt` and `subtitle.txt`. **Until 1.15.0 is released, the app info that is not live is
  1.15.0's**, so it first needs `editable_version()` (the project's own version) and `guard_not_in_review`, and only then
  `asc_policy.editable_app_info`. Two fields only, read back. Pure parts in `asc_policy`, with tests; one of them has
  1.15.0 in review and expects a refusal. Update the note in `cmd_keywords` that says there is no such command. Building it
  is S2; running it is §6.
- `check-submittable` compares name, subtitle, keywords, description and notes in App Store Connect with the repo, in
  each language, and fails on a difference. That is what would have caught the subtitle.
- `check-store-metadata.py`: a 30-character limit for `name`; no keyword that already stands in the name or
  subtitle (English: the same whole word; Japanese and Chinese: the keyword is a substring of either); no space after a
  comma. Same commit as the new texts: today's fail it.
- Repeat §2's two tables with the same phrases 7 and 28 days after 1.16.0 is live, 3 seconds between calls.

**S3 — screenshots that say what it is.** Needs one boot of `iPhone 17 Pro Max`: 30 GB free, or Jason's exception (D3).

- `DemoData.seed`: give each sample the shape of its sound (steady rain, a bell's even beats, bursts of laughter, slow
  humming). Fixed functions, no randomness, so two runs match.
- Five screens in this order: gallery, detail, a sealed capsule, search, capture. The sealed one needs a new
  `-screenshotScreen` case; it is the demo library's own sealed capsule, a state the app really has.
- One short line above each, from `metadata/<locale>/screenshot_captions.txt`, so the off-sale word check reads it too.
  That check reads a fixed list: add the file to `STORE_FIELDS`.
- `screenshots.sh` writes today into the folder `asc.py screenshots` uploads from, so bare captures could go to the store.
  Raw captures get a folder of their own outside `asc_policy.screenshot_dir()`; a small script composes them into it at
  1320×2868 under the `NN-<screen>.png` names. It uses Pillow (in this Mac's `python3`, not in CI, so its layout maths is
  tested without it) and a font whose licence allows this. Measure the blank-screen threshold in `screenshot_check.py`
  again on the sealed screen, which is nearly empty.
- `asc_policy.SCREENSHOT_SCREENS` and its tests follow.
- **Replacing the old four.** 1.16.0 inherits them. `asc.py screenshots` refuses a set that holds images, and
  `screenshots-prune` never touches that set. Add a mode that removes the editable version's own placements of that group:
  a placement delete, as today, so the live version keeps its images (M23 §13 S1 (b)); dry run first. If the set still
  answers as full afterwards, Jason removes the four per language on 1.16.0's page.
- If the disk never allows it, 1.16.0 ships with the old four. S1 and S2 do not wait for this.

**S4 — the site** (`JasonYeYuhe/soundpost-site`, public; D4). A paragraph on sharing in `privacy.html` that says what a
shared card carries, and the same correction in `index.html`, whose description says "nowhere but your own private iCloud".
Both live before 1.16.0 is. Then Apple's app banner tag, and `og:` tags with a picture, so a pasted link shows a card.

**S5 — something for Jason to post** (D5). Two or three sample videos made with the app's own export, from sounds he
records himself (the app takes sound only from the microphone), and a short text for each place he chooses, in that
place's language. They say he made the app. Send them to him; nothing goes in this repo and the agent posts nothing.

**S6 — 1.16.0 (30).** §6.

Order: S1, S2, S4's paragraph, S3 when the disk allows, S5, S6. Building S1 to S5 does not wait for 1.15.0;
everything in §6 from step 5 does. Drop order if it drags: S5, S4's tags, S3. Never S1's copy change.

## 5. Copy drafts

Not approved yet. Lengths are characters; the limits are 30, 30 and 100.

| | Name | Subtitle |
|---|---|---|
| EN now | Soundpost: Sound Capsules | Audio memories & voice journal |
| EN new | **Soundpost: Sound Journal** (24) | **Audio diary & time capsule** (26) |
| JA now | 音信 | 音の記憶とボイスジャーナル |
| JA new | **音信 - 音日記とタイムカプセル** (16) | **声や環境音を録音して未来の自分へ** (16) |
| ZH now | 声笺 · 声音胶囊 | 声音的记忆与语音日记 |
| ZH new | **声笺 · 声音日记与时间胶囊** (14) | **录下此刻的声音，寄给未来的自己** (15) |

The name under the icon stays "Soundpost". What is given up is first place for "sound capsules" and 声音胶囊, which
describe this app and nothing people look for. If Apple says a name is taken: "Soundpost: Sound Diary" with "Audio
journal & time capsule"; 「音信 - 音日記・タイムカプセル」; 「声笺 - 声音日记与时间胶囊」.

**Keywords** (the gate checks them)

> EN: voice,memo,recorder,memory,ambient,nature,rain,field,mood,future,self,keepsake,waveform,widget
> JA: ボイスメモ,音声日記,録音日記,自然音,雨音,音の記憶,声の記録,思い出,気分,波形,ウィジェット,ジャーナル,レコーダー
> ZH: 语音备忘录,语音日记,录音日记,录音,环境音,自然声音,雨声,时光胶囊,回忆,心情,留声,声音收藏,声音记录,波形,小组件

"Letter", 手紙, 信, 旅行 and 手账 were in the first draft and are out: the app has none of them.

**What's New**

> EN
> • You can share a capsule: as a picture of its card, or as a short video whose waveform lights up in time with the sound. Nothing is shared unless you choose to.
>
> JA
> • カプセルを共有できるようになりました。カードの画像、または波形が音に合わせて左から順に光る短い動画にできます。共有を選ばないかぎり、何も共有されません。
>
> ZH-Hans
> • 现在可以分享胶囊了：一张卡片图片，或者一段短视频，波形会随声音从左到右逐段亮起。只有你主动分享，内容才会发出去。

The bars light up as the playhead passes them. They do not react to the sound, and no copy may say they do
(`WaveformGeometry.isPlayed`).

**Description:** the new line, then lines 20 and 23

> EN: - Share a capsule as a picture or a short video, only when you choose to
> EN 20: - Private and offline-first — no account, and your recordings go nowhere but your own iCloud unless you share one yourself
> EN 23, end: … sync across your devices — nowhere else unless you share one yourself, and never to us.
>
> JA: - カプセルを画像や短い動画にして共有（共有を選んだときだけ）
> JA 20: - プライベートでオフライン優先——アカウント不要。自分で共有しないかぎり、録音はあなた自身の iCloud 以外のどこにも渡りません
> JA 23, end: … お使いの端末間で同期されます——自分で共有しないかぎり、それ以外のどこにも送られません。私たちのもとに送られることもありません。
>
> ZH: - 把胶囊做成图片或短视频分享——只在你主动选择分享时
> ZH 20: - 私密、离线优先——无需账号。除非你自己分享，否则录音只会去往你自己的 iCloud，不去别处
> ZH 23, end: …… 并在你的设备间同步——除非你自己分享，否则不会去往别处；无论如何都不会到我们这里。

**Screenshot captions**

| Screen | EN | JA | ZH |
|---|---|---|---|
| gallery | Keep how a moment sounded | あの瞬間の音を、残す | 留住那一刻的声音 |
| detail | It names what it hears, on your iPhone | 何の音かを、iPhoneの中で聞き分ける | 在 iPhone 上听出是什么声音 |
| sealed | Seal one for a day in the future | 未来の日付まで、封印する | 封存到未来的某一天 |
| search | Find it again by its sound | 音から、思い出を探す | 凭声音找回那一刻 |
| capture | Up to a minute, one tap | ワンタップで、最大1分 | 轻点一下，最长一分钟 |

## 6. Release

1. `MARKETING_VERSION` 1.16.0 and `CURRENT_PROJECT_VERSION` 30 (or the next unused number) at the project level, Debug
   and Release, with `release_notes-1.16.0.txt` identical to `release_notes.txt`, in one commit. Both workflows green on
   exactly it.
2. **Show Jason every word that changes in three languages, and the screenshots, before anything is uploaded.**
   Uploading and submitting wait for his yes.
3. Unlocked screen and the two signing probes (global CLAUDE.md). `eval "$(grep -E '^export SENTRY_' ~/.zshrc)"`, then
   `scripts/build-upload-asc.sh`. An archive needs several GB free.
4. **His phone, before submitting (D6).** This video export has run on simulators only: M13's phone test was never
   done, and nobody could do it by accident. With an internal TestFlight group: share one capsule as a picture and one as a
   video, save the video to Photos, play it, and leave the app once while a video renders. Creating the group is his, or
   on his word. If he would rather not test, that is his call: say so in §9.
5. **Once 1.15.0 is `READY_FOR_SALE`:** `asc.py create-version 1.16.0`, `listing`, `notes`, `description`, `keywords`,
   the old pictures out and `screenshots` if S3 is done, `attach <build>`, `check-submittable`, `submit`. Not `promo`: it also writes the live version. A new age-rating
   question stops here for him, and so does an old answer that sharing changes: `check-submittable` only sees empty ones.
6. Tell him. Release only on 「发布」.
7. After release: the store page in three countries, "soundpost" still finds it, Sentry for `@1.16.0+<build>`.

## 7. Jason's decisions

| # | Question | Recommended |
|---|---|---|
| D1 | Make sharing (picture and video) free for good? It cannot decently be taken back later; Pro would then sell longer recordings, themes and colours | **Yes.** Pro earns nothing while hidden, and this is the only way a user can show the app to someone |
| D2 | The new store names and subtitles in §5 | **Yes**, final text shown before upload |
| D3 | 30 GB free, or an exception for one boot of `iPhone 17 Pro Max` | Free the space; otherwise 1.16.0 keeps the old pictures |
| D7 | The place on a shared card. It can be a street address | **Leave it off.** Then the App Store's location answer stays "no" |
| D4 | Push S4 to the public site | **Yes** |
| D5 | Will he post it himself in one to three places, and where | His choice; the listing alone may not be enough |
| D6 | An internal TestFlight group with him in it, and five minutes on his phone | **Yes.** The same evening can start the push test below |

## 8. Not in this version

- **Still waiting on him:** a push on his real phone (M27 §7: seal about three days ahead, then leave the app closed for
  the last 24 hours), and the S5.2 deploy, which waits for that.
- **iPad layout.** The app is iPhone-only and shows on iPads in a frame. Reopen if the analytics say iPads matter.
- **Korean or Traditional Chinese.** A fourth language in every string, with nobody to read it. Reopen on demand.
- **An App Store preview video.** Next, if people find the page and leave.
- Paid ads, an in-app event, Pro, Sentry hang tracking V2, migration 0004.

**How to judge 1.16.0**, 28 days after release: is Soundpost in the first 50 for "sound journal", "sound diary",
音日記 and タイムカプセル, where it is now 132nd or absent? If yes and the page is still not opened, the pictures are next.
If no, more keywords will not help; D5 is what is left.

## 9. Record

**Review, 2026-12-29.** Two readers, independent of each other: Gemini 4 Hydrogen (`agy`, given the plan and 29 files as
text, since headless `agy` may not read files) and a fresh Claude agent with the repo. Each finding was checked against
the code before the plan changed. What changed: the place on the shared card and the age-rating answer behind it (D7);
sharing a capsule sealed during a render; the video sentence, which claimed the waveform moves with the sound; how the
inherited screenshots are replaced, and raw captures kept away from the upload folder; `asc.py listing` aimed at 1.15.0;
keywords for things the app does not have; the missing Japanese and Chinese corrections; the site's home page.
Round 2 (Gemini, the revised plan): approve with five small changes, all right and all made.
Not taken: making the phone test a condition for submitting. It is recommended, and it is Jason's to decide (D6).

**Jason's decisions, 2026-12-29.** D1: sharing a picture and a video is free for everyone, for good. D2: names and
subtitles as §5 has them; he sees the final text before it is uploaded. D3: a simulator is booted for screenshots only
with 30 GB free; without it the old pictures stay and the release does not wait. D4: the site may change; he sees the
text before it is pushed. D5: the agent prepares samples and texts, he decides whether and where to post. D6: he makes
the TestFlight group and tries a share on his phone before the version is submitted. D7: no place on a shared card.
Still his word each time: any release, 1.16.0's upload and submission.

**Checked again on 2026-12-29, 20:57.** 1.15.0 (29) `WAITING_FOR_REVIEW`, MANUAL; 1.14.1 live in the US, Japan and
China; `c692816` green on both workflows; 18 GB free, so no screenshots yet. 1.15.0's keywords, description and What's
New in App Store Connect are byte for byte those of `v1.15.0-b29`.

**S1, built 2026-12-29.** As §4 has it. What was decided or found on the way:

- "Share as image" sends the picture alone. In the real share sheet (iPhone 17 Pro simulator, iOS 27) "Save Image" is
  there and works, and so does "Save Video"; the video's temporary file is gone afterwards.
- While a video renders, the whole More menu is off, Delete included: its dialog would swallow the share sheet too.
- A note on the picture stops at 40 lines. About 500 characters come out whole in all three languages; 5,000 made a
  picture so tall that it could not be written as a PNG at all.
- **Three faults nobody had met, because sharing was hidden.** Each has a test that failed first.
  - The share menu opened while the sound was playing and then answered no tap until it ended: the screen read the
    20 Hz playback position in its own body and rebuilt the menu each time. Only the waveform reads it now.
  - Every shared picture ended in a black line one pixel high. The card is rarely a whole number of pixels tall.
  - A capsule with no mood made a blue card over an orange waveform: `Color.accentColor` is the system's blue in an
    `ImageRenderer`. `MoodPalette.tint(for: nil)` names the asset now.
- Pictures and video frames looked at with a short and a 500-character note in EN, JA and ZH: all readable. The video
  shows four lines of a long note, as before.
- The app's own strings: none promises what sharing makes untrue.
- **Ten tests removed on purpose**, with the rule they pinned: `freeGateCannotExport`, `proGateCanExport`;
  `freeMeetsThePaywallRatherThanTheMenu`, `theFreePathDoesNotLeakWhichCapsulesAreExportable`,
  `anExportedVideoOutlivesTheEntitlementThatMadeIt`, `theVideoFeatureIsPurelyAdditiveToTheGate`;
  `audioFileMirrorsCapsuleDataExactly`, `audioFileIsNilWhenCapsuleHasNoAudio`, `audioFallsBackToLegacyFile` (now in
  `VideoExporterTests`), `payloadBundlesImageAndAudio`. Twelve added: 806 → 808.

**S2, built 2026-12-29. Nothing sent to App Store Connect.**

- `asc.py listing`, and `check-submittable` compares all five texts in each language. Run read-only against 1.15.0:
  `listing` refuses because it is in review, and the comparison finds the three subtitles that had differed for months.
- §4 says today's keywords fail the new rule. They do against the subtitles the store shows ("journal", 日记), not
  against the repo's own, which were never sent. Against the new names, twelve of them fail.
- **If 1.15.0 is rejected, use a checkout of `v1.15.0-b29`, never master:** master's texts are 1.16.0's from this commit
  on, and `asc.py description` or `keywords` from here would write them onto 1.15.0.

**S3 and S4 approved by Jason, 2026-12-29:** every text in §5 in all three languages, the site's text, and captures from
the iPhone 17 Pro that is always booted instead of the iPhone 17 Pro Max (this replaces D3), and the two fonts below. The
finished pictures still go to him before the upload.

**S3, built 2026-12-29.**

- Five screens with a line above each. `screenshots.sh` writes bare captures to `…/Soundpost-build/screenshots-store-raw`
  and then runs `compose_screenshots.py`, which writes the finished ones to `screenshots-store`, the only folder
  `asc.py screenshots` reads. A new name, so the older set in `screenshots-69` is left alone.
- A capture is 1206×2622 and is made smaller to fit under its line, so the device does not need the store's own size. The
  finished picture is 1320×2868.
- The lines are in `metadata/<locale>/screenshot_captions.txt`; the off-sale word check reads them.
- `asc.py screenshots-prune --replace` (dry run unless `--apply`) takes the inherited pictures off the new version,
  only for the languages whose five new pictures are all on disk. Not run against App Store Connect yet.
- The demo library's waveforms have the shape of their sounds. Its rain note says "glass" instead of "window" in English:
  the search picture looks for "wind", and the first result was "Rain on the **wind**ow".
- The sealed screen reads about 200 in `screenshot_check.py`, well over its limit of 25, which stays.
- The first set was thrown away: the simulator paints the Dynamic Island into the odd frame (4 of 32, any screen), and
  all three recording pictures had it. `screenshot_check.py` refuses such a frame, and the script keeps the second of two
  good frames in a row; it used to keep one shot after the check.
- The fonts are in `~/Library/Caches/Soundpost-build/fonts/`: `NotoSansJP[wght].ttf` and `NotoSansSC[wght].ttf` (OFL),
  from github.com/google/fonts at `d50d12f`, checked against GitHub's own hashes.

**S4, live 2026-12-29** (`9ed2079` in soundpost-site). `privacy.html` has a section on sharing and a Photos line, and is
effective from that day; `index.html` has both corrections, the App Store banner tag, and `og:` tags with `og.png`.

**1.16.0 (30), 2026-12-29.** Jason approved the finished pictures and an upload to TestFlight. Submitting still waits for
his test on a phone (§6 step 4) and his yes. This commit is made while 1.15.0 is still in review, so **release 1.15.0 from
a checkout of `v1.15.0-b29`**: `asc.py release` on master now means 1.16.0.
Uploaded 2026-12-29 23:44 from `41ba435`, both workflows green on it; tag `v1.16.0-b30`. Its dSYMs are in Sentry.

**D6, 2026-12-30.** On Jason's word the agent made the internal TestFlight group "Internal" (every build, automatically)
with him as its only tester. Build 30 is `IN_BETA_TESTING`. The three things to try on the phone are his: a picture, a
video saved to Photos and played, and leaving the app while a video renders.

**D6 closed, 2026-12-30: Jason skips the phone test.** His call, as §6 step 4 allows. So 1.16.0 is submitted with the
video export seen on simulators only, never on a phone; after release, a failed or stuck export is the first thing to look
for in Sentry and in reviews.

**Read again because nobody tries it on a phone, 2026-12-30.** `VideoExporter.pump` never looks at `writer.status`, so the
worry was a render that waits for ever after iOS takes the encoder away in the background. A small Mac program with the
same loop, its writer failing on a full disk, says no: a failed writer reports itself ready and refuses the next frame, so
the export throws, the app says so, and "Video export failed" reaches Sentry. Not seen on a phone. Not checked, and left
alone: `reader.status` after the last sound sample, so a recording that stops being readable half way would give a video
whose sound ends early.
