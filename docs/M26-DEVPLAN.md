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

D1 and D2 were H4's two sub-questions. Jason has not answered them; these are defaults he can change
before it ships.

## 3. Before it can ship

1. **The App Group `group.com.soundpost.Soundpost` is registered** and on both App IDs
   (`com.soundpost.Soundpost`, `com.soundpost.Soundpost.Widgets`). Not done: see §5. Until then no
   build for a device can be signed with these entitlements, so **this branch is not merged**: master
   must stay able to make a release.
2. All jobs green on the branch, and the widget looked at in both sizes, in three languages, at the
   largest text size, in its two empty states.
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
