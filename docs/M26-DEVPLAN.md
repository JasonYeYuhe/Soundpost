# M26 — "Coming up" on the Home Screen

Jason said yes to H4 on 2026-12-23 ("你直接做吧"). This is the plan and the record; the starting
design is M23 §11 and M22 D10.

## 1. What it is

A second Home Screen widget, small and medium, that shows the next days a capsule opens or echoes:
the date, how far away it is, and which of the two. Tapping it opens the app. It never shows which
capsule, a note, a place, a sound or a count.

## 2. Decisions

| # | Decision | Why |
|---|---|---|
| D1 | Seals **and** echoes | The app's own "Coming up" strip shows both, with the same two glyphs and words |
| D2 | **Home Screen only**: no Lock Screen family, `.disfavoredLocations` for the Lock Screen, StandBy, CarPlay and a Mac, and `.privacySensitive()` on every date | A date alone can give away an anniversary. A Lock Screen face can be added later; taking one away removes it from people's phones |
| D3 | "Nothing is coming up." and "Open Soundpost to show your dates here." are two states | After the update and before the app is first opened, the widget does not know; saying "nothing" would be untrue |
| D4 | The app writes one small JSON file to the App Group; the extension only reads it | The store stays in the app's own container, pinned by `groupContainer: .none` since 1.13.0 (`StoreLocationTests`) |
| D5 | Written from `NotificationCoordinator.planAndReconcile`, only when the dates changed | It already runs at every point where a date can change, so there is no new trigger to forget |
| D6 | Twelve dates in the file, three on the widget | The widget stays right after some have passed without the app being opened |

D1 and D2 were H4's two sub-questions. Jason was told the defaults twice and has not changed them; he
still can before it ships.

## 3. Before it can ship

All four are done (2026-12-24, §5).

1. **The App Group `group.com.soundpost.Soundpost` is registered** and on both App IDs
   (`com.soundpost.Soundpost`, `com.soundpost.Soundpost.Widgets`). Without it no build for a device can
   be signed with these entitlements, so the branch waited for it: master must stay able to make a release.
2. All jobs green on the branch, and the widget looked at in both sizes, in three languages, at the
   largest text size, in its two empty states, and on a real Home Screen.
3. **The upgrade test**: 1.14.x with capsules in it, updated to this build, still shows them. The pin
   says it will; this is the first build in which the pin matters.
4. An archive passes `verify-archive.sh`, which now also reads what each binary is signed with.

## 4. What guards it

- `UpcomingDatesTests`: the calendar count, the redraw times, what the file holds, when the widget is
  reloaded, an unreadable file, and the real `sync` writing it.
- `WidgetExtensionTests`: the extension's files, imports, strings, kinds and entitlements; that an item
  carries a date and a kind only; that the widget has no Lock Screen family.
- `verify-archive.sh`: both binaries signed with exactly this App Group, and no entitlement that is not
  listed. Its four faults were run against the previous script, which passed all four.

## 5. Record

- **2026-12-23, registering the App Group.** `xcodebuild -allowProvisioningUpdates` with the release API
  key fails, twice, with "Authentication failed: Make sure a bearer token was provided"; the same key
  reads App Store Connect's API at the same moment. Without the key it says "No Accounts": Xcode has no
  account signed in. App Store Connect's API has no call for App Groups. So this needs a sign-in at
  developer.apple.com.
- **2026-12-23, the pin is what keeps the library.** The first CI runs on this branch (`c963534`: 51250880000
  on iOS 27, 51250929209 on iOS 18.5) passed 800 of 801 tests on each. The one that failed compared the
  pinned store with the configuration 1.12.0 shipped, and was written when the app had no App Group: with
  one, the unpinned store resolves to `Shared/AppGroup/…/Library/Application Support/default.store`, and
  the pinned one stays in the app's own container. So the risk M22 D10 named is real on both systems, and
  the pin holds. The test now asserts exactly that (`withoutThePinTheStoreWouldMoveIntoTheAppGroup`). §3.3,
  the update of a real library, is still to be seen.
- **2026-12-23, after M25.** `072e05c` (master) is green: runs 51238884991 and 51238885042, 792 tests each.
  Deleted on Jason's word, local and remote: `ci/old-ios-spike` (was `1f916e0`) and `ci/xcode-27.3` (was
  `b842460`).
- **2026-12-23, `71331ab`.** iOS 27 green (51253774354, 801 tests). iOS 18.5 (51253765196) failed once on
  `theOtherPerPassLibraryWalksAreLinearAndCheap`: the storage figure's ratio was 8.48× against a limit of 8.
  Nothing here touches that code, a single sum over the library; the same test read 4.58×, 6.12× and 6.27×
  on the three runs before, and 5.28× on the rerun, which passed all 801. The limit stays at 8 (a scan is
  about 16); that one figure is now sampled in three alternating rounds.
- **2026-12-23, `aa01dee`.** Green on both: 51257414883 (iOS 27) and 51257407388 (iOS 18.5), 801 tests each;
  the storage figure read 3.95× and 4.35×.
- **2026-12-23, H2 / S0: the push arrives.** Jason asked for it to be done without his phone. A Debug
  build of 1.14.1 on the iOS 18.5 simulator, with one local change that was never committed: a random test
  user key, because a simulator has no iCloud account and so never registers. A capsule was sealed in the
  app to 25 December; the server had its job at once (`pending`, 09:00 Asia/Tokyo). Only that row was moved
  to three minutes ahead. With the app killed and the screen locked, the job was `sent` at 14:54:01 JST, on
  the first cron pass after it fell due, no failed attempts, and "A capsule has resurfaced" was on the Lock
  Screen at the same second. Opening it went to that capsule, still sealed. The test user's rows were then
  deleted with the app's own "Delete my cloud data" call: 0 jobs and 0 devices left, the other jobs
  untouched, and one opt-out marker for the random key, which is how that call works.
  **What it does not prove:** the production APNs host (a Debug build registers with the sandbox), a real
  iCloud identity, or two devices. Those still need a phone with the App Store build.
- **2026-12-23, the upgrade test.** On the same simulator this branch was installed over 1.14.1 holding two
  capsules, one sealed and one with an echo. Both were still there, the sealed one still sealed;
  `default.store` had not moved, and the App Group held `upcoming-dates.json` (two dates, two kinds) and
  nothing else. The two capsules were made in code: the Mac's microphone prompt could not be answered.
- **2026-12-23, the strip and the widget disagreed.** The gallery's "Coming up" said "in 1 day" on the 23rd
  about the 25th, and "in 1 week" for nine days: it counted 24-hour periods, as the shipped versions do. It
  now uses `UpcomingDates.distance`, and read "in 2 days" and "in 9 days".
- **2026-12-23, the widget's view.** Drawn at 158 pt and 148 pt in a throwaway app, from this file with one
  line changed (the size comes in from outside), in three languages. At the largest text size the first
  version cut dates ("Jan 2…") and let a glyph out of its frame. Now the title goes first, then the word
  beside the glyph (VoiceOver still reads it), the text stops growing at the first accessibility size, and
  the longest date, "2028年12月28日", is whole on the narrowest phone.
- **2026-12-23, why not on a Home Screen.** On this Mac, that afternoon, with its screen locked, no
  simulator could start an extension: on iOS 18.5 Apple's own Maps and Photos widgets timed out after 15 s
  like ours, and the `iPhone 17 Pro` (iOS 27.0) stopped on the Apple logo twice. The cause was not found.
- **2026-12-24, the App Group is registered** at developer.apple.com, with Jason's sign-in, and assigned to
  both App IDs; each page, reopened, says "Enabled App Groups (1)", and the app's iCloud container and push
  are still on. Apple says this invalidates the profiles that hold these App IDs; the build in review is
  already signed, and `-allowProvisioningUpdates` makes new ones.
- **2026-12-24, a signed archive.** `build-upload-asc.sh archive` at `6933ab4` (nothing sent anywhere):
  archived, `verify-archive.sh` passed, exported for the App Store. Read back from the `.ipa`, the app and
  the extension each carry exactly this App Group, in the signature and in the profile, and push is
  `production`. The release key could make the new profiles; it is only the App Group itself it cannot make.
- **2026-12-24, on a Home Screen.** On `iPhone 17 Pro` (iOS 27.0), with the Mac's screen unlocked, extensions
  start again. A capsule recorded and saved in the app with an echo on 8 January: the gallery's widget list
  shows sample dates, and once added the small widget said "Echo, Jan 8, 2027, in 15 days". Sealing a second
  capsule to 26 December, with notifications refused, changed it to "Opens, Dec 26, in 2 days" by the time the
  Home Screen was back. Medium shows both. A tap opens the app. The recordings were silent (this simulator
  hears nothing), and a day passing with the app closed has been tested (`UpcomingDatesTests`), not watched.
- **2026-12-24, a trap on that device.** Onboarding did not appear on a first launch: the simulator's own
  `Library/Preferences/com.soundpost.Soundpost.plist`, last written on 17 December, holds
  `hasCompletedOnboarding`, and an app falls back to it. Uninstalling does not clear it. Not a defect.
