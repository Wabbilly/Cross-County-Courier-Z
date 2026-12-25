#!/bin/bash
# Makes the App Store version of the game (preset "iOS") with Google's test ads, puts it on Billy's iPhone and fetches its messages.
# Started by "Put the App Store build on my iPhone.command". Runs with the old bash of macOS (3.2). It uploads nothing.
# When something only Billy can do is missing it says that ONE step and stops. The test app has its own script, phone.sh.

BASE="${CCZ_BASE:?start the .command file instead}"
STORE="$BASE/Game/store"
PROJECT="$STORE/project"
LOGS="$BASE/Phone logs"
APP="CrossCountryCourierZ"
BUNDLE="com.wabbilly.crosscountrycourierz"
FILE="Put the App Store build on my iPhone"
XCODE="${CCZ_XCODE:-/Applications/Xcode.app}"
TEAM="$(sed -n 's/^application\/app_store_team_id="\([A-Z0-9]\{10\}\)"/\1/p' "$PROJECT/export_presets.cfg" | head -1)"

say() { printf '%s\n' "$*"; }
your_step() {      # title, then one line per thing to do
  say ""
  say "------------------------------------------------------------"
  say "YOUR STEP: $1"
  words="Your step: $1

"
  shift
  for l in "$@"; do say "  $l"; words="$words$l

"; done
  say ""
  say "Then double-click this file again."
  say "------------------------------------------------------------"
  sleep 1
  osascript - "Courier Z on my iPhone" "${words}Then double-click $FILE again." >/dev/null 2>&1 <<'APPLE'
on run argv
  activate
  display dialog (item 2 of argv) with title (item 1 of argv) buttons {"OK"} default button "OK"
end run
APPLE
  exit 2
}
stop() { say ""; say "STOPPED: $*"; say "Tell Claude it stopped. The details are in: Phone logs/store-build.log"; exit 1; }

build="$(cat "$PROJECT/build.txt")"
say "Build $build, macOS $(sw_vers -productVersion)"
grep -qE '^ *"?ids"?: *"test"' "$PROJECT/scripts/game.gd" || stop "this build asks for real ads. Only test ads may run on your own phone."
[ -n "$TEAM" ] || stop "the Team ID is not in the build."

# ---------- 1. What is on the Mac
[ -d "$XCODE" ] || your_step "install Xcode" "Get it from the Mac App Store and open it once."
export DEVELOPER_DIR="$XCODE/Contents/Developer"
say "$(xcodebuild -version 2>&1 | tr '\n' ' ')"
xcodebuild -checkFirstLaunchStatus >/dev/null 2>&1 || { open -a "$XCODE" 2>/dev/null; your_step "open Xcode once" "Xcode is opening. Accept Apple's terms and let it finish, with iOS ticked."; }
ver="$(tr -d '[:space:]' < "$PROJECT/tools/godot-version.txt")"
GODOT="${CCZ_TEST_GODOT:-$BASE/Game/godot-$ver/Godot.app/Contents/MacOS/Godot}"
[ -x "$GODOT" ] || your_step "play the game on the Mac once" "Double-click Play Cross Country Courier Z. It installs what is missing."
TEMPLATE="${CCZ_TEST_TEMPLATE:-$BASE/Game/godot-ios-$ver.zip}"
[ -f "$TEMPLATE" ] || your_step "put the test app on the phone once" "Double-click Put Courier Z on my iPhone. It fetches Godot's iPhone part, which this one uses too."

# ---------- 2. The phone
read_phone() {
  line="$("$GODOT" --headless --script "$PROJECT/tools/ios/devices.gd" -- "$1" 2>/dev/null | grep '^DEVICE|' | head -1)"
  [ -n "$line" ] || return
  IFS='|' read -r _ UDID p_name p_model p_ios p_dev p_pair p_wire <<END
$line
END
}
say "Asking the phone (keep it unlocked) ..."
xcrun devicectl list devices --json-output "$STORE/devices.json" >/dev/null 2>&1
read_phone "$STORE/devices.json"
if [ -n "$UDID" ]; then
  rm -f "$STORE/device.json"
  xcrun devicectl device info details --device "$UDID" --timeout 40 --json-output "$STORE/device.json" >/dev/null 2>&1 && read_phone "$STORE/device.json"
fi
[ -n "$UDID" ] && [ "$p_wire" != none ] || your_step "plug in your iPhone" "Connect it with a cable and unlock it." "If the phone asks Trust This Computer, tap Trust and type the phone's code."
say "Phone: $p_model, iOS $p_ios, developer mode $p_dev, $p_pair, $p_wire"
[ "$p_pair" = paired ] || your_step "tap Trust on the iPhone" "Unlock the phone, pull the cable out and plug it in again, then tap Trust."

# ---------- 3. The app
BUILT="$STORE/derived/Build/Products/Release-iphoneos/$APP.app"
if [ -d "$BUILT" ] && [ "$(cat "$STORE/built.txt" 2>/dev/null)" = "$build" ]; then
  say "This build is made already."
else
  rm -rf "$STORE/xcode" "$BUILT"
  rm -f "$STORE/built.txt"
  say "Preparing the game with the ads and purchase add-ons (a minute or two) ..."
  /bin/bash "$PROJECT/tools/ios/store_prepare.sh" "$PROJECT" "$STORE/files" "$GODOT" "$TEMPLATE" "$STORE/xcode" test || stop "the Xcode project could not be made."
  say "Building the app with Xcode. The first time it also fetches Google's ad and consent kits (several minutes) ..."
  say "If your Mac asks whether codesign may use a key: type your Mac password there and press Always Allow."
  xcodebuild -project "$STORE/xcode/$APP.xcodeproj" -scheme "$APP" -configuration Release -destination "id=$UDID" -derivedDataPath "$STORE/derived" \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
    DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" PROVISIONING_PROFILE_SPECIFIER="" build > "$LOGS/store-xcode.log" 2>&1
  if [ $? -ne 0 ]; then
    L="$LOGS/store-xcode.log"
    grep -E "error:|is not installed|Unable to find a destination|requires a" "$L" | sort -u | head -20
    if grep -qiE "developer mode (is )?(disabled|not enabled)|enable developer mode" "$L"; then
      your_step "turn on Developer Mode on the iPhone" "On the phone: Settings, Privacy and Security, all the way down, Developer Mode, on. It restarts; say yes to Turn On."
    fi
    if grep -qE "iOS [0-9.]+ is not installed|platform.*not installed" "$L"; then
      open -a "$XCODE" 2>/dev/null
      your_step "let Xcode download its iPhone part" "In Xcode: menu Xcode, Settings, Components. Press Get next to the newest iOS."
    fi
    if grep -qiE "No Accounts|no account for team|session has expired|Unable to log in|PLA Update available|license agreement" "$L"; then
      open -a "$XCODE" 2>/dev/null
      your_step "let Xcode see your paid Apple account" "In Xcode: menu Xcode, Settings, Accounts. Click your account. If it asks you to sign in again, do that." \
        "Your name should now be there without the words Personal Team. If it is not, remove the account with the minus button and add it again."
    fi
    stop "Xcode could not build the app."
  fi
  [ -d "$BUILT" ] || stop "Xcode finished, but the app is not where it should be."
  printf '%s\n' "$build" > "$STORE/built.txt"
fi

# ---------- 4. Onto the phone
put_on() {
  say "Putting it on the phone. Keep it unlocked ..."
  xcrun devicectl device install app --device "$UDID" "$BUILT" > "$STORE/install.log" 2>&1 || { cat "$STORE/install.log"; stop "the app did not go onto the phone. Unlock it and run this again."; }
  say "The app is on the phone. Test ads only: every ad must say Test Ad or Test mode."
}
CONSOLE=""
open_app() {      # its messages, and Google's, go into a file for as long as it runs
  [ -n "$CONSOLE" ] && kill "$CONSOLE" 2>/dev/null
  xcrun devicectl device process launch --console --terminate-existing --environment-variables '{"OS_ACTIVITY_DT_MODE":"enable"}' --device "$UDID" "$BUNDLE" >> "$LOGS/store-console.log" 2>&1 &
  CONSOLE=$!
}
fetch() {
  rm -rf "$STORE/fetched"
  mkdir -p "$STORE/fetched"
  if xcrun devicectl device copy from --device "$UDID" --domain-type appDataContainer --domain-identifier "$BUNDLE" --source Documents --destination "$STORE/fetched" > "$STORE/fetch.log" 2>&1; then
    find "$STORE/fetched" -type f -name '*.log' | while IFS= read -r f; do cp -p "$f" "$LOGS/store-$(basename "$f")"; done
    say "Fetched. What the store did:"
    find "$STORE/fetched" -type f -name 'godot.log' | head -1 | while IFS= read -r f; do grep -E "^store:|AdMob|StoreKit|Store:|ERROR" "$f" | tail -25; done
  else
    cat "$STORE/fetch.log"
    say "Could not fetch the messages. Is the phone plugged in and unlocked?"
  fi
}
: > "$LOGS/store-console.log"
put_on
open_app
say ""
say "Play on the phone. Leave the cable in if you can. Claude has the list of what to try."
while true; do
  printf 'Return = fetch the messages.  n and Return = put it on again after you deleted it.  o and Return = open it.  q and Return = finish: '
  read -r answer || break
  case "$answer" in
    q) break ;;
    n) put_on; open_app ;;
    o) open_app ;;
    *) fetch ;;
  esac
done
fetch
[ -n "$CONSOLE" ] && kill "$CONSOLE" 2>/dev/null
exit 0
