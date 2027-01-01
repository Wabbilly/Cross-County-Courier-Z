# iOS release: what is ready, and what only Billy can do

Nothing has been submitted anywhere. No Apple, Google or AdMob account was touched. This file is the hand-off.

## The test app on Billy's own iPhone (Dec 19, 2026)

For trying the game on one phone and measuring it. Free: a normal Apple ID is enough, the $99 program is not needed yet.

- Limits of a free Apple ID, from Apple's own page (developer.apple.com/support/compare-memberships, read Dec 19): the app
  stops opening after 7 days and has to be put on again, 3 such apps on a phone, 3 phones and 10 app IDs at a time. No
  purchases, no TestFlight, no App Store.
- One double-click does it: `Put Courier Z on my iPhone.command` (kept in `tools/ios/`, a copy sits next to the game on the
  Mac). It fetches the newest build, runs `tools/ios/phone.sh`, and that looks at what is there. When something only Billy
  can do is missing it says that one step and stops: macOS too old, Xcode missing, Xcode never opened, no Apple ID in Xcode,
  no phone, Trust, Developer Mode, Xcode's iPhone part. Then it exports, builds, installs, opens the app and fetches results.
- The steps that are Billy's: get Xcode (it needs macOS 26.6 or later for Xcode 27), open it once and accept the terms, sign
  in under Xcode, Settings, Accounts, tap Trust on the phone, turn on Developer Mode (Settings, Privacy and Security), and
  after the first install trust his own Apple ID (Settings, General, VPN and Device Management).
- Godot's iPhone part is 198 MB. `phone.sh` fetches only that part of the 1.2 GB export templates and checks it against the
  official file. It asks first.
- The test app is the preset `iOS Test`: app ID `com.wabbilly.crosscountrycourierz.test`, name Courier Z Test, feature
  `phonetest`. The preset `iOS` is the release and leaves the folder `phone_test/` out. The trip test checks both.
- In the test app: a readout (frames a second now and the worst of the last 5 seconds, frame time, the share of the scripts
  and of drawing, draw calls, triangles, memory, build stamp). A tap hides it. "Test ride" plays 22 scenes by itself and then
  leaves out one thing at a time (shadows, dash, scenery ...) to see what costs what, about eight minutes in all. "10 min"
  drives for ten minutes and writes a line for every 45 seconds, for heat and battery. The player's game is not touched.
- Since Dec 22 the log and the table also hold every frame over 25 ms, with what happened in it (`phone_test/watch.gd`: buttons, sounds, buzzes, what was
  built or read) and who took the time: scripts, drawing, or waiting.
- Loading times since Dec 28: `build` (the game makes the screen), `wait` (from the button until you see it), `after` (the longest frame in the half second after that), and `own`, what the ride itself
  needs for the scene (its car, its trip, the jump to a mile), which is in none of the others. "Drive, from the map" and "Challenge, from the map" press the real button, for a road of the same length.
- "120 check": press it, close the app for good and open it again. It plays a few scenes with 120 pictures a second allowed, about a minute and a half, writes
  `fast-<when>.txt`, and the start after that is a normal one again.
- "Ground check" (Dec 26, note N50): five places, each driven twice, first as every phone build drew them until Dec 26, with no ground, then as it is now. A picture and the
  frame times of each, about a minute and a half, `ground-<when>.txt`. Press it once normally and once in Low Power Mode.
- "First launch" (Dec 28, `phone_test/first.gd`): what a player meets in the first minutes after installing. It closes the app, you open it again and leave it alone until it closes, four times, about a
  minute and a half each. Before the first and the third start it empties what Godot and the graphics driver keep of this app (their caches in the test app only, nothing of the game), so that is like a
  fresh install; the first two starts play the game as it was until Dec 28. After the last one a table shows all four side by side (`first-all-<when>.txt`). "3 times fresh" on that page plays the
  finished way three times. Press it once normally and once in Low Power Mode. Not known yet: whether emptying those folders really is the same as installing again.
- Every scene of a ride leaves a picture (`Phone logs/Pictures/pic-<when>-<number>-<scene>.jpg`, half the screen's size) and the table says how much of it is ground, measured by drawing the
  moment with the land and without it. "NO GROUND" means the land is not drawn.
- Everything the engine or a script complains about is counted (`phone_test/complaints.gd`): in the ride's table per scene and by kind, on the readout, in `errors-<when>.txt`, and the first time in the
  log with where the player was. The table also says whether Low Power Mode was on (a screen that can do 120 says 60 then).
- Rides are measured at the full picture size since Dec 26, whatever level `scripts/quality.gd` had picked. Rides before that date were measured without the ground, and "Full road" and
  "Empty road, plains" went to Albuquerque, because the bosses had shut the roads to New Orleans and Salina on the ride's new car.
- Results: `Phone logs/` next to the game on the Mac, fetched by the double-click file, or Copy on the phone.
- `log-runs.txt` among them is about the runs Billy drives himself in the test app (`phone_test/run_log.gd`): quiet stretches, what the road
  director did (`scripts/run_director.gd`), what hit the car, where and why the run ended. The last 200 runs. Not in the release build.
- Tested here: `tools/ios/test_phone_sh.sh` plays the script with stand-ins for Apple's tools, also on bash 3.2, the old one
  macOS has, with the real Godot export in the middle. Not tested: the real Xcode, signing, and a phone.
- To try readout and ride on a computer: `godot --path . -- --phone-test` (and `--ride`). Numbers: `phone_test/phone_cfg.gd`.

## The App Store version on Billy's own iPhone (Dec 25, 2026)

The real app ID, the real add-ons and Google's test ads, signed with the paid account. For trying ads, the purchase and the consent form.

- One double-click: `Put the App Store build on my iPhone.command` (kept in `tools/ios/`, a copy sits next to the game on the Mac). It works in
  `Game/store/`, so the game on the Mac, its save and Courier Z Test are left alone. It uploads nothing and refuses a build that asks for real ads.
- The add-ons are not in the repo. `tools/ios/store_prepare.sh` puts them into a copy of the project: it fetches three files, once, and stops if their
  sha256 is not the one written in the script. AdMob by Poing Studios 5.1.0 (its add-on and its iPhone part) and godot-iap 4.7.0. 5.2.0 of the AdMob add-on exists only as
  nightly builds, and godot-iap 4.7.1 was hours old on Dec 25.
- Xcode itself fetches Google's kits while it builds: Google Mobile Ads 13.9.0 and User Messaging Platform 3.1.0, the versions the add-on names.
- Two things the script does because 5.1.0 does not: without Godot's window that version leaves Google's kits out of the Xcode project (fixed in its nightlies), and
  it would download its Android part by itself.
- `test` as the last word of `store_prepare.sh` makes the game write its messages to a file on the phone; the double-click file fetches them into `Phone logs/`
  (`store-godot.log`, and `store-console.log` with Google's own). Lines that begin with "store:" say what the ads and the purchase did. A build for Apple leaves that word out.
- Rehearsed on Linux with stand-ins for Apple's tools and the real add-ons: `tools/ios/test_store_sh.sh`. Not shown by that: Xcode, signing, the phone, an ad.

## Measured on a phone (Dec 19, 2026)

iPhone 16 Pro Max, iOS 26.3.1, Compatibility renderer (OpenGL ES on Metal), build 2026-12-20.015253, the test ride three times:

| Frames a second | Ride 1, app just opened | Ride 2, same session | Ride 3, Low Power Mode off |
|---|---|---|---|
| Empty roads (three) | 57 | 60 | 60 |
| Rain, city, every camera | 60 | 60 (a break of 28 s in one) | 60 |
| Full road | 57 | 56 (a break near it) | 60 |
| Five bikes | 60 | 60 | 60 |
| Boss, behind the car and driver's view | 60, 60 | 60, 60 | 60, 60 |
| Longest frame on an empty road | 349 ms | 18 ms | 24 ms |

Rides 1 and 2 had Low Power Mode on, which slows the phone and its screen. Fingers on the screen changed some scenes of ride 1.
- The game's own work is 1 to 2.5 ms a frame. Nearly all the rest is the graphics chip. In Low Power Mode it was near its limit: 30% more pixels
  each way gave 43 to 50 frames a second. With it off that still held 60.
- The long frames of ride 1 were materials compiled the first time they were drawn. Fixed: `scripts/run_warm.gd` gets every kind ready behind a cover
  while the first run loads. To see them on Linux: the test ride's "got ready while loading" lines, and the trip test's check "phone".
- The screen runs at 120 and the game at 60, which came out uneven (up to 39% of frames a little late with five bikes). The app now asks for 60
  (`display/window/ios/allow_high_refresh_rate` off).
- `scripts/quality.gd` draws the 3D picture less fine on a phone that cannot keep up, by itself. Levels and first guesses per model: `CFG.quality`.
  Not tried on an older phone yet.
- Battery: less than 1% in a ride of five minutes. Heat not noted.

## Long frames and loading (Dec 22, 2026)

From three test rides of build 2026-12-20.075448, two in Low Power Mode. From now on every phone check runs twice: normal, and in Low Power Mode as the worst case.
- The 67 ms frame at Phoenix to Tucson, mile 38, in "Everything once": the first boost there. It is the first knock hard enough to buzz the phone. Godot lets the
  iPhone's haptic engine switch itself off when nothing has buzzed for a while, and the next buzz woke it on the thread that draws. Every buzz now goes through
  `scripts/buzz.gd`, beside the game. Found by ruling out the rest on Linux (no script over 8 ms, nothing compiled, read or sent to the graphics chip in that
  second) and in Godot's source. Not yet seen on the phone: the log's "buzz sent off in N ms" shows how long the phone takes.
- Also made or read at first sight until now, and ready before a run since: the blood on the windscreen (the surface test ride 2 caught: it only existed once something had been
  run over in the Driver camera), the words over pickups (5 shaders and 24 MB of letters sent one by one), every sound, the blockades of the trip's closed exits.
- The boss's loading time was mostly the test ride's own: it tried the way to him from every depot to find a good place to start. Here on Linux 785 of 1,120 ms.
  His road takes no longer to load than another. What the first run of a session has to read is now read at the launch and in the menus (`scripts/read_ahead.gd`).
- 120 pictures a second: not settled whether this renderer can show them on an iPhone. The app of Dec 19 was allowed 120 and stayed at exactly 60 in every scene that drew
  something, the flat map and the 3D at half size included; with nothing drawn it ran at 120. The "120 check" is there to find out.

### With the ground drawn (Dec 26, 2026)

Build 2026-12-26.230739, the same phone, the test ride once normally and once in Low Power Mode (`Phone logs/ride-2026-12-26_184038.txt` and `ride-2026-12-26_184730.txt`). Every ride before it ran
without the ground, and its "Full road" and "Empty road, plains" went another way, so do not compare those two.

| | Low Power Mode off | Low Power Mode on |
|---|---|---|
| Empty roads, rain, city, every camera | 59.5 to 60 a second | 60 |
| Full road / from the driver's seat | 59.2 / 60 | 59.6 / 60 |
| Five bikes / boss / boss from the driver's seat | 60 / 60 / 59.9 | 60 / 59.9 / 60 |
| Late frames, worst scene of those | 1.0% | 1.9% |
| Errors and warnings | 0 | 0 |

- The ground costs nothing that can be measured: the full road with it 59.2 to 60 a second in Low Power Mode, without it 58.6. Without scenery, without zombies or at half the picture size it was not
  faster either. So Low Power Mode needs no lighter scenery. What runs short there is the time to hand over the draw calls, and the phone slows down by itself after some minutes.
- The pictures of all 19 scenes were compared with a computer's, both modes: the same, but for the car's shadow. It had teeth like a saw. Fixed in the build after this one.
- The long frames of the first ride (up to 134 ms) are all in the drawing step and at things seen for the first time after installing. The second ride did not have them. That is also what made the first
  seconds of Dec 26's App Store build rough.

## Five-minute check on the phone

1. Garage, all four tabs: nothing hidden by the camera cutout or the home bar, small words readable at arm's length.
2. A drive: steer with the right thumb and hold FIRE with the left at the same time. Both thumbs reach everything. Say if the steering is
   too quick or too slow. Then push the wheel forward (faster), let it rest in the middle (cruising) and pull it back (brakes): is the middle
   easy to keep while you steer, and does the car speed up when you did not mean it to?
3. Run into something big: the phone buzzes, not too much.
4. Silent mode on: the game goes quiet. Off: the sound is back. Nothing crackles on the speaker.
   Tap the small radio above the camera button a few times: is it easy to hit without looking, and do you still hear the guns and the warnings over it?
   Then your own music: start a song in Spotify or Apple Music and open the game. The game has no music now and no radio button, the engine and the guns are there. Stop
   your song: a few seconds later the game's music is back. If it is not like that, the readout says "your music on" or "off", or nothing at all: tell Claude which.
5. In a drive, swipe up to the home screen, wait, come back: "Pulled over" is up, nothing fires by itself, the sound is back after
   "Back to the road". The same after a call, or after pulling down Control Center.
6. In a drive, close the app for good and open it: the car is at the depot it left from, loads and cash as they were at the start of that drive.
7. The eye button through every view, the seat swap, aiming and shooting from the gun.
8. After ten minutes: is the phone warm or hot, how much battery did it take.
9. Drive until a wreck lies in the road: do you see early enough which lane is free? The small stuff (tires, crates, cones, holes) too? When red drums stand
   in front of one, get into that lane and hold FIRE.

How it is meant to work: silent mode mutes the game and music from another app keeps playing (Godot's "Ambient" sound setting). The game's own music, the radio and the sound of
the studio intro are quiet as long as it does, and come back about 4 seconds after it has stopped (Billy, Dec 29; "Your own music" below). A drive itself is not saved, only what was
there when it began.

### Your own music (Dec 29, 2026)

Godot cannot tell whether another app plays music. About 25 lines of C++ (`tools/ios/your_music.cpp`) can: once a second they ask iOS for `secondaryAudioShouldBeSilencedHint`, which Apple made
for exactly this, and leave the answer in the environment (`CCZ_YOUR_MUSIC`, "1" or "0"), where `scripts/music.gd` reads it. `tools/ios/your_music.sh` adds them to `dummy.cpp` in the Xcode
project, after every export and before Xcode builds; `phone.sh` and `store_prepare.sh` call it, so both versions have it and Billy does nothing extra. If Apple's compiler does not take the
lines, the script says "Left out: ..." and the app is built without them: then the game's music plays on top of his until he switches Music off. Whoever makes the Xcode project another way
has to run it too. On a Mac nobody can tell, nothing changes there.

- Tested here: `tools/ios/test_your_music.sh` (the lines with stand-ins for iOS), both scripts' tests with the real export, where the finished file is built for an iPhone's chip with
  Apple's open headers, and `--only=music` in the trip test (its part "yours"). Not tested: the real Xcode, and what iOS answers while Spotify, Apple Music, a podcast or a call is on.
- The test app's log says "# your own music on at ..." every time it changes, and "no answer yet" at the top. If nothing else ever comes, the lines are not in the app.

Checked without a phone (`--only=phone` in the trip test, with the edges of an iPhone 16 Pro Max): menus and HUD clear of cutout and home bar, two
fingers at once, nothing stays pressed after a pause, opening again after being closed in a run. To see the edges on a computer: `-- --notch=55,30`.

## Privacy entries

In both presets, under `privacy/`. Godot writes them into the app's privacy file (`PrivacyInfo.xcprivacy`) and Info.plist.

| What Apple asks about | Reason given | Why |
|---|---|---|
| File times | C617.1 | Godot reads them for files inside the app's own folders |
| Time since the phone was started | 35F9.1 | Godot measures time between frames with it |
| Free space | E174.1 | Godot can check there is room before writing |
| Keyboards, user defaults | none | Godot 4.6 does not use either (looked for in the library itself) |
| Tracking | no, in the game's own file | the game's own code tracks nobody. Google's kits bring a privacy file of their own (since 11.2.0) and have to answer for themselves. To check in the first Xcode build |
| Apple's tracking question | "If you allow this, ads can be matched to your interests. ..." | needed in Info.plist (`NSUserTrackingUsageDescription`) or the question cannot come up. The ads add-on does not write it. In `iOS` since Dec 25 (`application/additional_plist_content`) |
| Ad networks (`SKAdNetworkItems`) and the AdMob App ID | from the add-on, and from `CFG.store.ios.real` | written by `store_prepare.sh`'s export |
| Camera, microphone, photos | "This game does not use ..." | Godot's library names the microphone, so Apple wants words for it. The game never asks |

Not checked: Apple's own check after an upload, because nothing has been uploaded.

## What is already in the repo

- `export_presets.cfg`: an iOS export preset named `iOS`. Portrait, iPhone and iPad (since Dec 25), minimum iOS 17.0, version 1.0.
  The bundle identifier is set to `com.wabbilly.crosscountrycourierz`. `application/app_store_team_id` has
  Billy's Team ID since Dec 24. In `iOS Test` it stays empty: the double-click file fills that one in on the Mac.
- `assets/app/`: the real app icon and launch image since Dec 24 (Billy's pick: the game's own car on a sunburst). `icon_1024.png`,
  `icon_1024_dark.png` and `icon_1024_tinted.png` go into the preset `iOS`, `icon_test_1024.png` (yellow TEST band) into `iOS Test`. Godot makes
  every iPhone and iPad size out of them. `splash.png`, the launch image, is one plain dark colour since Dec 26 (#0D0E13): the studio's intro
  (`studio_intro/`, README there) opens on it. The same colour stands in project.godot (`boot_splash/bg_color`) and twice in export_presets.cfg
  (`storyboard/custom_bg_color`); the trip test compares them. All of them are made by `tools/ios/make_icons.py --godot <godot>`;
  its switches are at the top of the file. Run it again after a change to the car's look or to `TitleScreen._paint_burst`.
  The same script draws the title screen's logo, `assets/ui/title_logo.png` (`--logo` makes only that one).
  Not possible from Godot 4.6: Apple's layered icon file (Icon Composer, Liquid Glass). Apple still takes flat pictures.
- `scripts/store.gd` (autoload `Store`): ads and the remove-ads purchase behind one switch, `CFG.store.mode` in
  `scripts/game.gd`:
  - `"off"`: no ads, nothing for sale. The Mac build, the trip test and the test app are always this.
  - `"mock"`: stand-in ads (a grey card with a countdown) and an instant pretend purchase. Use it to feel the flow on
    the Mac: run the game with `-- --store=mock`, or set the mode in `CFG.store`.
  - `"live"`: real AdMob and StoreKit 2, on a phone, once the two plugins below are installed. Since Dec 23 the App Store build (preset `iOS`) picks this
    by itself on an iPhone or iPad (`CFG.store.phone_mode`, `Store.mode_for()`), so `mode` stays `"off"` in the repo. Without the plugins it stays off too.
- The rules from the overview are built into `Store`, and the trip test checks them with the stand-in ads:
  - a full-screen ad only when the garage opens at a depot after a run, never during a run
  - a cap: none in the first 3 runs ever, then at most one per 3 runs and never two within 4 minutes (`CFG.store`)
  - no banner ads (none are ever requested)
  - reward ads only from a button the player presses, offered to everyone, buyers included. There are three:
    - "x1.5 your take" on the board after a run: everything earned on that run (loads, bounties, races, boss money, pickups) pays half
      again, and never less than $300 or the haul itself if that is smaller. Once per run, no cap (`CFG.store.take`)
    - "Free" beside each row on Service (health, gas, ammo): fills that row. Each row once per visit to a depot, kept in the save
    - "Save the load" on the board after a wreck (note N43, `scripts/save_load.gd`, `CFG.store.save_load`): everything that was on board
      comes back for one ad, at 50% condition at most. The car is then towed to the last depot it passed, never forward; the fee stays. Once
      per wreck. Closing the game there counts as no. It takes the place of the bigger take on that screen
  - after a reward ad no forced ad shows for 4 minutes either
  - Remove ads: one non-consumable purchase that stops the forced ads only
  - Restore Purchases in Settings (garage, Settings button), plus Privacy choices where the law requires it
  - "Privacy policy" and "Help and contact" in Settings, side by side, in every build, with the store off too (since Dec 28, 2026). They open
    https://wabbilly.github.io/privacy.html and https://wabbilly.github.io/support.html in Safari. Apple wants both inside the app: App Review guidelines
    5.1.1(i) and 1.5. "Privacy choices" is something else, Google's consent form. Settings opens from the garage and from the gear on the title screen. The
    addresses are constants in `scripts/settings_sheet.gd`; the trip test (`--only=links`) checks them, and that Settings fits on the smallest iPhones
- `scripts/store_admob.gd` and `scripts/store_iap.gd`: the wiring to the two plugins. They look the plugins up by name
  when the store goes live, so the game runs the same with or without them installed.
- Ad unit IDs: `CFG.store.ios` has two sets, `test` (Google's public ones, they always serve test ads) and `real` (from Billy's AdMob account, in
  since Dec 23). `CFG.store.ids` says which is used. It stays `"test"` in the code; only `store_release.sh` changes it, in its own copy. If a real one is missing the test ones are used.
- What the live wiring does since Dec 23, checked by the trip test (`--only=store_live`) with stand-ins for the two plugins:
  - no ad is asked for before consent is settled (given, or not needed there). Without internet it is looked up again later
  - the consent form never comes up during a run: it waits for the depot
  - an ad that did not load is asked for again (15 seconds, then longer and longer, 5 minutes at most), one older than 55 minutes is replaced
  - ads are held to a teen rating (`CFG.store.ad_rating` "T")
  - a purchase that waits for a parent's approval, a cancelled one, and a phone without internet no longer leave the buttons grey
  - Restore Purchases counts only what the player still owns (not a refunded one) and says so when the App Store does not answer

## What has NOT been tested

- The live wiring was written against the plugins' source and compared with the versions used (AdMob 5.1.0, godot-iap 4.7.0) on Dec 25. It has never been run with
  them on a phone, only with stand-ins. Expect a round of fixes on the first real phone build.
- An iPad. Every menu and five views of a run were looked at in the shape of a 13 inch iPad on Dec 23 (software renderer, 633 x 844): nothing is
  cut off or out of reach. Weakest is the driver's view: the mirror runs off the right edge and the messages stand on the dash.
- Building with Xcode. Since Dec 19 Godot's own step is checked: both presets make an Xcode project here on Linux, with the
  team, the app ID and a privacy file in it. Xcode has not built it yet.
- On an iPhone: the five-minute check above has not been gone through yet. Frame rate has (above). No older model was tried.

## What Billy has to do

In order. Steps marked (decision) are choices only you can make. Steps marked (account) need you signed in.

### 1. Decisions
1. Decided (Dec 13, 2026): the store name is Cross Country Courier: Z. It is the official title (24 of the 30
   characters allowed). Both name checks were run on Dec 13, 2026:
   - App Store: no game or app with this name turned up in web searches of App Store and Google Play listings, and
     Billy did not see one in the store either. The App Store's own search could not be run by script. The only final
     answer is App Store Connect, which accepts or refuses the name when you create the app record (a name can be
     held by an app that is not released yet).
   - US trademarks (USPTO search): no live mark is the title or contains "Cross Country Courier" or "Courier Z". The
     only exact matches are two dead registrations of CROSS COUNTRY COURIER for courier services (class 39) by a North
     Dakota freight company, the last one cancelled on Sep 27, 2024 because it was not renewed. That company still
     trades as CrossCountry Freight Solutions. No live mark with COURIER covers games. The nearest live filing is
     CROSS COUNTRY COLLECTOR (serial 99863286, JVP, LLC, pending), a mobile license plate scavenger hunt game.
     This is a search, not a legal opinion, and it covers the US register only. A trademark lawyer is the one to say
     whether that neighbour matters before you spend money on the name.
2. Decided (Dec 13, 2026, Billy left the pick to Claude): the bundle identifier is `com.wabbilly.crosscountrycourierz`,
   already set in `export_presets.cfg`. Players never see it. It follows Apple's usual pattern (your handle, then the
   game) and it spells out the title, so it will not clash with a later game of yours. It can still be changed up to
   the moment you create the app record in App Store Connect; after that it is permanent. Use exactly this string
   there and for the AdMob app.
3. Decided (Dec 23, 2026): iPhone and iPad. In the preset since Dec 25 (`application/targeted_device_family` 2). iPad needs its own screenshots. Once released for iPad it cannot be taken back.
4. Decided (Dec 14, 2026): Remove ads costs $4.99. Pick the $4.99 price when you create the `remove_ads` purchase in
   App Store Connect (step 2.7). The game shows "$4.99" (`CFG.store.remove_ads_price_hint`) until the store answers
   with its own price text, which also covers other countries' prices.
5. Decided (Dec 14, 2026): minimum iOS 17.0 is accepted. It is forced by the purchase plugin, and it leaves out phones
   that cannot run iOS 17 (iPhone 8, iPhone X and older).
6. Decided (Dec 23, 2026): Billy joins Apple as an individual, so his legal name is shown as the seller on the App Store.
   Still to decide with the app record: in the EU a seller who counts as a trader also has an address or P.O. box, phone number and email shown on the app's
   page. The other way is not to sell there.
7. Decided (Dec 23, 2026): the contact email is contact.wabbilly@gmail.com, the website is a GitHub Pages site, wabbilly.github.io.

### 2. Apple
1. (Done Dec 24, 2026: approved, as an individual, renews Dec 24, 2027) (account) Join the Apple Developer Program at developer.apple.com/programs ($99 a year). Your Apple ID needs
   two-factor sign-in.
2. (Done Dec 24, 2026: 7DJ29R83T7, in the preset `iOS`) (account) Find your Team ID (10 characters) under Membership details. It goes in `export_presets.cfg` as
   `application/app_store_team_id`.
3. On the Mac: install Xcode from the Mac App Store, open it once, accept the licence, and sign in with your Apple ID
   under Xcode, Settings, Accounts. Then run once in Terminal: `sudo xcode-select -switch /Applications/Xcode.app`
4. On the iPhone: turn on Developer Mode (Settings, Privacy & Security, Developer Mode), plug it into the Mac and tap Trust.
5. (Done Dec 24, 2026: Free and Paid Apps agreements, bank account and W-9 all "Active") (account) In App Store Connect: accept the agreements, and complete the Paid Apps agreement with tax and banking.
   In-app purchases do not work without it, even in a free app.
6. (Done Dec 24, 2026: the name was free, Apple ID 6851932463, SKU `cross-country-courier-z`, free, 147 countries: without the 27 of the EU, because Billy does not want an address shown, and without China mainland, which wants filings. Allowed on Apple silicon Macs and Vision Pro by Apple's default: decide before release) (account) In App Store Connect: create the app record (name, bundle identifier, primary language, an SKU of your choice).
7. (Done Dec 24, 2026: `remove_ads`, $4.99, US English text, every country the game is in; the review screenshot is still missing) (account) In App Store Connect, under the app's In-App Purchases: create one Non-Consumable with product ID
   `remove_ads` (it must match `CFG.store.remove_ads_product`), set its price, display name and description, and attach
   a screenshot for review.
8. (account) In App Store Connect, Users and Access, Sandbox: create a sandbox tester, to try the purchase without paying.

### 3. Google AdMob
1. (Done Dec 23, 2026: account made, payment details in; approved by Google Dec 24) (account) Create an AdMob account at admob.google.com and fill in payments and tax details.
2. (Done Dec 23, 2026, as "not published yet". Link it to the App Store once the game is out: only then does Google review it and serve ads fully) (account) Add an iOS app in AdMob. It gives you an App ID (`ca-app-pub-...~...`).
3. (Done Dec 23, 2026: "Depot full screen" and "Bonus reward") (account) Create two ad units for that app: one Interstitial, one Rewarded. Each gives an ID (`ca-app-pub-.../...`).
   The three IDs go into `real` in `CFG.store.ios`; `CFG.store.ids` keeps the test ones in use until the release build: showing real ads
   while testing can get an AdMob account suspended.
4. (Done Dec 24, 2026, published with Billy's yes: "Courier Z Europe", "Courier Z US states", "Courier Z tracking explainer". Leave them as they are until after release) (account) In AdMob, Privacy & messaging: create and publish the consent message for Europe and US states, and the
   IDFA explainer message. Without them the consent form has nothing to show.
5. Done (Dec 23, 2026): https://wabbilly.github.io/privacy.html and https://wabbilly.github.io/support.html, from the repo Wabbilly/wabbilly.github.io
   (`build.py` there writes them). The App Store requires the privacy link for an app with ads, and AdMob asks for it too.
6. Done (Dec 23, 2026): https://wabbilly.github.io/app-ads.txt has the publisher line. AdMob checks it against the website listed on your
   App Store page.

### 4. On the Mac
1. Double-click `Put the App Store build on my iPhone`, with the iPhone plugged in and unlocked. See "The App Store version on Billy's own iPhone" above. Nothing has to be
   installed or switched in Godot.
2. On the phone, normal and in Low Power Mode: the consent words on the first start; a test ad at a depot after a few runs and never during one; the three reward ads give
   what they say; Remove ads with the sandbox tester stops the forced ads only; Restore Purchases brings it back after deleting the app.

### 5. Release
1. Double-click `Send the game to Apple` (since Jan 1, 2027; `tools/ios/store_release.sh`). It makes the version for players in a folder of its own, `Game/release`, looks it over
   (app, version, build number, AdMob app, encryption, name) and sends it to App Store Connect after Billy has typed upload (anything else is asked again, `stop` leaves it). Started again with the same build it does not make it anew. It never submits for review. The iPhone is not needed.
   - **Real ads only there.** In the code `CFG.store.ids` stays `"test"` for good (the trip test checks it). The script changes its own copy to `"real"`. So the version on the cable and
     the one at Apple are the same game with the same build stamp, and only the ads differ.
   - `test_devices` stays empty: Google's id for a phone changes when the app is deleted and put back (seen on Billy's iPhone on Jan 1), so it cannot be relied on. In the version from
     TestFlight or the store Billy must not tap ads. For trying ads there is the version on the cable.
   - Version 1.0 in both presets (`application/short_version`, the same as on Apple's page). The build number comes from `build.txt`: 2027-01-01.175417 is 20270101.175417, so a later build is always
     higher. To send something twice, push a new stamp first.
   - On the home screen it is called Courier Z (`store_prepare.sh`), because the whole title is cut off there.
   - Apple's question about encryption is answered in the app (`ITSAppUsesNonExemptEncryption` false): the game's own code encrypts nothing and opens no connection. Google's kit uses what iOS has.
   - Rehearsed on Linux: `tools/ios/test_store_sh.sh` (`ONLY=release` for this part alone). Not shown by that: Xcode's archive, Apple's signing and the upload.
2. Done on Jan 1, 2027: App Privacy (published by Billy), age rating 13+, text, pictures, trailer, and the note for Apple's reviewer. What was entered: claude/app-store-listing.md in the project.
3. On the version's page: pick the build, and add the purchase `remove_ads` under In-App Purchases.
4. (account) Submit for Review.
5. Once the game is out: link it in AdMob to its App Store page. Until then Google serves few real ads or none.
