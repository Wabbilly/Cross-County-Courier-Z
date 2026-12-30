#!/bin/bash
# Makes the test app ("iOS Test" in export_presets.cfg) and puts it on the iPhone, then fetches what the test ride wrote.
# Started by "Put Courier Z on my iPhone.command", which keeps this file up to date. Runs with the old bash of macOS (3.2).
# It looks at what is there first, and when something only Billy can do is missing it says that ONE step and stops.

BASE="${CCZ_BASE:?start the .command file instead}"
PHONE="$BASE/Game/phone"
PROJECT="$PHONE/project"
LOGS="$BASE/Phone logs"
BUNDLE="com.wabbilly.crosscountrycourierz.test"
APP="CourierZTest"
PRESET="iOS Test"
XCODE="${CCZ_XCODE:-/Applications/Xcode.app}"

# Where Godot's iOS part sits inside the big download of export templates (1.2 GB for every system). Only that part is fetched.
# For another Godot version: read the numbers with tools/ios/template_part.py and change them here.
T_VERSION="4.6.3-stable"
T_FROM=437978118
T_SIZE=197728623
T_CRC='\066\020\066\071\324\070\020\014'
T_SHA="592423759481773552274d71c73c0ae6875799c31f93f28eb80fa6d63455ea85"

say() { printf '%s\n' "$*"; }
get() { curl -fL --retry 2 --connect-timeout 10 "$@"; }
box() {      # the same words in a box in front of everything: Xcode or the App Store may have just opened over this window
  sleep 2
  osascript - "$1" "$2" >/dev/null 2>&1 <<'APPLE'
on run argv
  activate
  display dialog (item 2 of argv) with title (item 1 of argv) buttons {"OK"} default button "OK"
end run
APPLE
}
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
  box "Courier Z on my iPhone" "${words}Then double-click Put Courier Z on my iPhone again."
  exit 2
}
stop() { say ""; say "STOPPED: $*"; say "Tell Claude it stopped. The details are in: Phone logs/phone-build.log"; exit 1; }
sha() { shasum -a "$1" "$2" | awk '{print $1}'; }
older() { [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -t. -k1,1n -k2,2n -k3,3n | head -1)" = "$1" ]; }

mkdir -p "$PHONE" "$LOGS"
build="$(cat "$PROJECT/build.txt")"
macos="$(sw_vers -productVersion)"
free="$(df -g "$BASE" | awk 'NR == 2 {print $4}')"
say "Build $build, macOS $macos, ${free} GB free"

# ---------- 1. Xcode
if [ ! -d "$XCODE" ]; then
  if older "$macos" "26.6"; then
    your_step "update macOS first" "The newest Xcode needs macOS 26.6 or later. This Mac has $macos." "Open System Settings, General, Software Update."
  fi
  open "macappstore://apps.apple.com/app/id497799835" 2>/dev/null
  your_step "install Xcode" "The App Store is open on its page. Press Get, then Install, and wait until it is done."
fi
export DEVELOPER_DIR="$XCODE/Contents/Developer"      # (so that nothing has to be switched with sudo)
xv="$(xcodebuild -version 2>&1)"
say "$(printf '%s' "$xv" | tr '\n' ' ')"
if ! printf '%s' "$xv" | grep -q '^Xcode [0-9]' || ! xcodebuild -checkFirstLaunchStatus >/dev/null 2>&1; then
  open -a "$XCODE" 2>/dev/null
  your_step "open Xcode once" "Xcode is opening. Accept Apple's terms and type your Mac password if it asks." \
    "When it asks which platforms you want, leave iOS ticked and let it download. Wait until it is finished."
fi

# ---------- 2. Apple account (a free one will do)
teams="$(defaults read com.apple.dt.Xcode 2>/dev/null)"
TEAM="$(printf '%s\n' "$teams" | sed -n 's/.*teamID = "\{0,1\}\([A-Z0-9]\{10\}\)"\{0,1\};.*/\1/p' | head -1)"
if [ -z "$TEAM" ]; then      # or from a signing certificate Xcode has already made
  TEAM="$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -subject 2>/dev/null | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | head -1)"
fi
[ -f "$PHONE/team.txt" ] && TEAM="$(tr -d '[:space:]' < "$PHONE/team.txt")"      # a chosen one, if there are several
if [ -z "$TEAM" ]; then
  say "Xcode's own settings about accounts and teams (names only): $(printf '%s\n' "$teams" | grep -oE '^    "?[A-Za-z0-9_.]*(Team|Account|Provisioning)[A-Za-z0-9_.]*' | tr -d ' "' | sort -u | tr '\n' ' ')"
  open -a "$XCODE" 2>/dev/null
  if defaults read com.apple.dt.Xcode DVTDeveloperAccountManagerAppleIDLists 2>/dev/null | grep -q '@'; then      # signed in, but Xcode has not written down his team yet: a certificate carries it
    say "Signed in: yes. Team: not written down yet."
    your_step "make a certificate in Xcode" "You are signed in, good. Xcode just has not set up your team yet." \
      "Click on Xcode and press Command and comma together. Click Accounts, then your account, then the line with (Personal Team)." \
      "Press Manage Certificates, then + at the bottom left, then Apple Development, then Done."
  fi
  your_step "sign in to Xcode with your Apple ID" "Xcode is open. At the top left of the screen click the word Xcode, then Settings, then Accounts (it may be called Apple Accounts)." \
    "Press + or Add Apple Account and sign in. A free one is enough, nothing to pay." "Click on your account once, so that your name with (Personal Team) shows. You do not need a project."
fi
say "Signing team found"

# ---------- 3. Godot, the same one the Mac launcher uses
ver="$(tr -d '[:space:]' < "$PROJECT/tools/godot-version.txt")"
GODOT="$BASE/Game/godot-$ver/Godot.app/Contents/MacOS/Godot"
[ -n "$CCZ_TEST_GODOT" ] && GODOT="$CCZ_TEST_GODOT"
[ -x "$GODOT" ] || your_step "play the game on the Mac once" "Double-click Play Cross Country Courier Z. It installs what is missing."

# ---------- 4. The phone
read_phone() {
  line="$("$GODOT" --headless --script "$PROJECT/tools/ios/devices.gd" -- "$1" 2>/dev/null | grep '^DEVICE|' | head -1)"
  IFS='|' read -r _ UDID p_name p_model p_ios p_dev p_pair p_wire <<EOF
$line
EOF
}
# The list is what the Mac remembers about the phone, which can be from before a setting was changed. Asking the phone itself gives what is true now.
pick_phone() {
  fresh=no
  xcrun devicectl list devices --json-output "$PHONE/devices.json" >/dev/null 2>&1
  read_phone "$PHONE/devices.json"
  [ -n "$UDID" ] || return
  kept="$line"
  rm -f "$PHONE/device.json"
  if xcrun devicectl device info details --device "$UDID" --timeout 40 --json-output "$PHONE/device.json" > "$PHONE/device.log" 2>&1; then
    read_phone "$PHONE/device.json"
    [ -n "$UDID" ] && fresh=yes
  fi
  if [ "$fresh" = no ]; then
    say "The phone did not answer by itself:"
    tail -5 "$PHONE/device.log"
    printf '%s\n' "$kept" > "$PHONE/device.line"
    IFS='|' read -r _ UDID p_name p_model p_ios p_dev p_pair p_wire < "$PHONE/device.line"
  fi
}
developer_mode() {
  your_step "turn on Developer Mode on the iPhone" "On the phone: Settings, Privacy and Security, all the way down, Developer Mode, on." \
    "The phone restarts. Unlock it, then say yes to the question it asks (Turn On) and type the phone's code. Without that yes it stays off." \
    "Not in the list? Keep the phone plugged in, close Settings on the phone completely and look again."
}
say "Asking the phone (keep it unlocked) ..."
pick_phone
if [ -z "$UDID" ] || [ "$p_wire" = "none" ]; then
  your_step "plug in your iPhone" "Connect it with a cable and unlock it." "If the phone asks Trust This Computer, tap Trust and type the phone's code."
fi
if [ "$p_pair" != "paired" ]; then      # this makes the phone ask for Trust
  xcrun devicectl manage pair --device "$UDID" >/dev/null 2>&1
  pick_phone
fi
say "Phone: $p_model, iOS $p_ios, developer mode $p_dev, $p_pair, $p_wire, asked just now: $fresh"
[ "$p_pair" = "paired" ] || your_step "tap Trust on the iPhone" "Unlock the phone. It asks Trust This Computer: tap Trust and type the phone's code." "No question? Pull the cable out and plug it in again."
if [ "$p_dev" = "disabled" ]; then
  [ "$fresh" = yes ] && developer_mode
  say "The Mac remembers Developer Mode as off, but that may be old. Going on."      # if it really is off, Xcode or the install says so below
fi

# ---------- 5. Does the phone have this build already?
fetch() {      # what the app wrote: frame-rate logs, test rides, what the engine complained about, and the pictures (into a folder of their own)
  rm -rf "$PHONE/fetched"
  mkdir -p "$PHONE/fetched"
  if xcrun devicectl device copy from --device "$UDID" --domain-type appDataContainer --domain-identifier "$BUNDLE" --source Documents --destination "$PHONE/fetched" > "$PHONE/fetch.log" 2>&1; then
    n=0; p=0
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      case "$(basename "$f")" in
        pic-*) mkdir -p "$LOGS/Pictures"; cp -p "$f" "$LOGS/Pictures/" && p=$((p + 1)) ;;
        *) cp -p "$f" "$LOGS/" && n=$((n + 1)) ;;
      esac
    done <<EOF
$(find "$PHONE/fetched" -type f \( -name 'ride-*' -o -name 'long-*' -o -name 'fast-*' -o -name 'ground-*' -o -name 'first-*' -o -name 'errors-*' -o -name 'log-*' -o -name 'pic-*' \))
EOF
    say "Fetched $n files and $p pictures from the phone into Phone logs."
    [ $n -gt 0 ] || say "There is nothing on the phone yet. Open Courier Z Test and press Test ride first."
    newest="$(ls -t "$LOGS"/ride-*.txt "$LOGS"/long-*.txt "$LOGS"/fast-*.txt "$LOGS"/ground-*.txt "$LOGS"/first-*.txt 2>/dev/null | head -1)"
    [ -n "$newest" ] && { say "Newest result: $(basename "$newest")"; }
  else
    cat "$PHONE/fetch.log"
    say "Could not fetch the logs. Is the phone plugged in and unlocked? On the phone you can also press Copy and paste the result to Claude."
  fi
}
start_app() { xcrun devicectl device process launch --terminate-existing --device "$UDID" "$BUNDLE" > "$PHONE/launch.log" 2>&1; }

now="$(date +%s)"
read -r on_build on_time on_phone 2>/dev/null < <(cat "$PHONE/installed.txt" 2>/dev/null)
again=yes
if [ "$on_build" = "$build" ] && [ "$on_phone" = "$UDID" ] && [ $((now - ${on_time:-0})) -lt 518400 ]; then
  days=$(( 7 - (now - on_time) / 86400 ))
  say "The phone already has this build (good for about $days more days)."
  printf 'Press Return to fetch the results, or type n and Return to put it on again: '
  read -r answer
  [ "$answer" = n ] || again=no
fi

if [ "$again" = yes ]; then
  # ---------- 6. Godot's part for iPhones (once)
  TEMPLATE="$BASE/Game/godot-ios-$ver.zip"
  [ -n "$CCZ_TEST_TEMPLATE" ] && TEMPLATE="$CCZ_TEST_TEMPLATE"
  if [ ! -f "$TEMPLATE" ]; then
    [ "$ver" = "$T_VERSION" ] || stop "this build needs Godot $ver, but phone.sh knows only where the iPhone part of $T_VERSION is."
    say ""
    say "One download is needed, once: Godot's iPhone part, 198 MB, from Godot's own page on GitHub."
    printf 'Press Return to download it, or close this window to leave it. '
    read -r _
    raw="$PHONE/template.part"
    get -# -r "$T_FROM-$((T_FROM + T_SIZE - 1))" -o "$raw" "https://github.com/godotengine/godot/releases/download/$T_VERSION/Godot_v${T_VERSION}_export_templates.tpz" || stop "Godot's iPhone part did not download."
    { printf '\037\213\010\0\0\0\0\0\0\003'; cat "$raw"; printf "$T_CRC"; } | gunzip > "$TEMPLATE.new" || stop "Godot's iPhone part is damaged. Run this again."
    [ "$(sha 256 "$TEMPLATE.new")" = "$T_SHA" ] || stop "Godot's iPhone part is not the one expected."
    mv "$TEMPLATE.new" "$TEMPLATE"
    rm -f "$raw"
  fi

  # ---------- 7. The Xcode project
  say "Preparing the game (a minute or two) ..."
  if [ ! -d "$PROJECT/.godot/imported" ]; then
    "$GODOT" --headless --path "$PROJECT" --import > "$PHONE/import.log" 2>&1 || { tail -20 "$PHONE/import.log"; stop "the build could not be prepared."; }
  fi
  [ -f "$PROJECT/export_presets.orig" ] || cp "$PROJECT/export_presets.cfg" "$PROJECT/export_presets.orig"
  sed -e "s/^application\/app_store_team_id=.*/application\/app_store_team_id=\"$TEAM\"/" -e "s|^custom_template/release=.*|custom_template/release=\"$TEMPLATE\"|" \
    "$PROJECT/export_presets.orig" > "$PROJECT/export_presets.cfg"
  sed -e 's/^config\/name=.*/config\/name="Courier Z Test"/' "$PROJECT/project.godot" > "$PHONE/project.new" && cat "$PHONE/project.new" > "$PROJECT/project.godot"
  OUT="$PROJECT/build/ios-test"
  rm -rf "$OUT"
  mkdir -p "$OUT"
  "$GODOT" --headless --path "$PROJECT" --export-release "$PRESET" "$OUT/$APP.xcodeproj" > "$PHONE/export.log" 2>&1
  [ -d "$OUT/$APP.xcodeproj" ] && [ -f "$OUT/$APP.pck" ] || { grep -i error "$PHONE/export.log" | head -20; stop "Godot could not make the Xcode project."; }
  /bin/bash "$PROJECT/tools/ios/your_music.sh" "$OUT/$APP/dummy.cpp"

  # ---------- 8. The app
  say "Building the app with Xcode (a few minutes the first time) ..."
  say "If your Mac asks whether codesign may use a key: type your Mac password there and press Always Allow."
  xcodebuild -project "$OUT/$APP.xcodeproj" -scheme "$APP" -configuration Release -destination "id=$UDID" -derivedDataPath "$PHONE/derived" \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
    DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" PROVISIONING_PROFILE_SPECIFIER="" build > "$PHONE/xcode.log" 2>&1
  code=$?
  cp "$PHONE/xcode.log" "$LOGS/xcode.log"
  if [ $code -ne 0 ]; then
    grep -E "error:|is not installed|Unable to find a destination|requires a" "$PHONE/xcode.log" | sort -u | head -20
    if grep -qE "iOS [0-9.]+ is not installed|platform.*not installed" "$PHONE/xcode.log"; then
      open -a "$XCODE" 2>/dev/null
      your_step "let Xcode download its iPhone part" "In Xcode: menu Xcode, Settings, Components. Press Get next to the newest iOS. It is several GB."
    fi
    grep -qiE "developer mode (is )?(disabled|not enabled)|enable developer mode" "$PHONE/xcode.log" && developer_mode
    if grep -qE "No Accounts|no account for team|session has expired|Unable to log in|PLA Update available" "$PHONE/xcode.log"; then
      open -a "$XCODE" 2>/dev/null
      your_step "sign in to Xcode again" "In Xcode: menu Xcode, Settings, Accounts. Sign in to your Apple ID again, and accept new terms if it shows any."
    fi
    stop "Xcode could not build the app."
  fi
  BUILT="$PHONE/derived/Build/Products/Release-iphoneos/$APP.app"
  [ -d "$BUILT" ] || BUILT="$(find "$PHONE/derived/Build/Products" -maxdepth 2 -name '*.app' | head -1)"
  [ -d "$BUILT" ] || stop "Xcode finished, but the app is not where it should be."

  # ---------- 9. Onto the phone
  say "Putting it on the phone. Keep it unlocked ..."
  if ! xcrun devicectl device install app --device "$UDID" "$BUILT" > "$PHONE/install.log" 2>&1; then
    cat "$PHONE/install.log"
    grep -qi "developer mode" "$PHONE/install.log" && developer_mode
    stop "the app did not go onto the phone. Unlock the phone and run this again; if it stops here twice, tell Claude."
  fi
  printf '%s %s %s\n' "$build" "$(date +%s)" "$UDID" > "$PHONE/installed.txt"
  say "The app is on the phone. It is called Courier Z Test."
  if ! start_app; then
    cat "$PHONE/launch.log"
    say ""
    say "The app did not open by itself. The first time, the phone wants to know that you trust your own app:"
    say "  On the phone: Settings, General, VPN and Device Management, your Apple ID, Trust."
    say "  Then open Courier Z Test on the phone."
  fi
fi

# ---------- 10. The results
say ""
say "On the phone, in Courier Z Test. Everything plays by itself, so put the phone down meanwhile:"
say "  First launch: the app closes itself, you open it again and leave it alone. Four times, a minute and a half each."
say "  Then 3 times fresh, on the card at the end: the same, three times more."
say "  Test ride: about eight minutes. Ground check: a minute and a half."
say "All of it once normally and once in Low Power Mode. Each says when it is done."
while true; do
  printf 'When it is done, press Return here to fetch the result (or type q and Return to finish): '
  read -r answer || break
  [ "$answer" = q ] && break
  fetch
done
