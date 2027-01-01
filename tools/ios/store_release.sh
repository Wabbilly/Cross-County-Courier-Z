#!/bin/bash
# Makes the version for players (preset "iOS", REAL ads), looks it over and, after Billy has typed upload, sends it to App Store Connect.
# Started by "Send the game to Apple.command". (Jan 1: an answer that is not the word is asked for again. Billy took "Not sent." for sent.) Runs with the old bash of macOS (3.2). It never submits the game for review: that is a button on Apple's page.
# The code says "test" ads everywhere. Only the copy this script works in is changed to "real" (CFG.store.ids), so no other build can show real ads by mistake.

BASE="${CCZ_BASE:?start the .command file instead}"
STORE="$BASE/Game/store"        # where the App Store version for his own phone is made: its downloads are used here too
REL="$BASE/Game/release"
PROJECT="$REL/project"
LOGS="$BASE/Phone logs"
APP="CrossCountryCourierZ"
BUNDLE="com.wabbilly.crosscountrycourierz"
FILE="Send the game to Apple"
XCODE="${CCZ_XCODE:-/Applications/Xcode.app}"
TEAM="$(sed -n 's/^application\/app_store_team_id="\([A-Z0-9]\{10\}\)"/\1/p' "$PROJECT/export_presets.cfg" | head -1)"
REAL_APP="$(grep -oE 'ca-app-pub-[0-9]+~[0-9]+' "$PROJECT/scripts/game.gd" | grep -v 3940256099942544 | head -1)"

say() { printf '%s\n' "$*"; }
your_step() {      # title, then one line per thing to do
  say ""
  say "------------------------------------------------------------"
  say "YOUR STEP: $1"
  shift
  for l in "$@"; do say "  $l"; done
  say ""
  say "Then double-click $FILE again."
  say "------------------------------------------------------------"
  exit 2
}
stop() { say ""; say "STOPPED: $*"; say "Nothing was sent. Tell Claude it stopped. The details are in: Phone logs/release.log"; exit 1; }
account_step() {
  open -a "$XCODE" 2>/dev/null
  your_step "sign in to your Apple account in Xcode" "In Xcode: menu Xcode, Settings, Accounts. Click your account. If it asks you to sign in again, do that." \
    "Your name should be there without the words Personal Team."
}

build="$(cat "$PROJECT/build.txt")"
VERSION="$(sed -n 's/^application\/short_version="\(.*\)"/\1/p' "$PROJECT/export_presets.cfg" | head -1)"
NUMBER="$(printf '%s' "$build" | sed -e 's/-//g' -e 's/\.0*\([0-9]\)/.\1/')"      # 2027-01-01.061514 is 20270101.61514: every build has a higher one than the last, as Apple wants
say "Build $build, version $VERSION ($NUMBER), macOS $(sw_vers -productVersion)"
[ -n "$TEAM" ] && [ -n "$REAL_APP" ] && [ -n "$VERSION" ] || stop "the team, the version or the AdMob App ID is not in the build."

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

# ---------- 2. Real ads, in this copy only
G="$PROJECT/scripts/game.gd"
[ "$(grep -c '"ids": "test"' "$G")" = 1 ] || stop "the switch for the ads is not where it was."
sed -e 's/"ids": "test"/"ids": "real"/' "$G" > "$G.new" && cat "$G.new" > "$G" && rm -f "$G.new"
[ "$(grep -c '"ids": "real"' "$G")" = 1 ] || stop "the ads did not change to the real ones."
sed -e "s|^application/version=.*|application/version=\"$NUMBER\"|" "$PROJECT/export_presets.cfg" > "$PROJECT/presets.new" && mv "$PROJECT/presets.new" "$PROJECT/export_presets.cfg"

# ---------- 3. The app
ARCHIVE="$REL/$APP.xcarchive"
rm -rf "$REL/sent"
if [ -d "$ARCHIVE" ] && [ "$(cat "$REL/made.txt" 2>/dev/null)" = "$build" ]; then
say "This build is made already."
else
rm -rf "$REL/xcode" "$ARCHIVE"
rm -f "$REL/made.txt"
say "Preparing the game with the ads and purchase add-ons (a minute or two) ..."
/bin/bash "$PROJECT/tools/ios/store_prepare.sh" "$PROJECT" "$STORE/files" "$GODOT" "$TEMPLATE" "$REL/xcode" || stop "the Xcode project could not be made."
say "Building it with Xcode (several minutes) ..."
say "If your Mac asks whether codesign may use a key: type your Mac password there and press Always Allow."
xcodebuild -project "$REL/xcode/$APP.xcodeproj" -scheme "$APP" -configuration Release -destination "generic/platform=iOS" -archivePath "$ARCHIVE" \
  -derivedDataPath "$REL/derived" -clonedSourcePackagesDirPath "$STORE/derived/SourcePackages" -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" PROVISIONING_PROFILE_SPECIFIER="" archive > "$LOGS/release-xcode.log" 2>&1
if [ $? -ne 0 ]; then
  L="$LOGS/release-xcode.log"
  grep -E "error:|is not installed|requires a" "$L" | sort -u | head -20
  grep -qiE "No Accounts|no account for team|session has expired|Unable to log in|PLA Update available|license agreement" "$L" && account_step
  stop "Xcode could not build the app."
fi

printf '%s\n' "$build" > "$REL/made.txt"
fi

# ---------- 4. Is it the right thing?
I="$ARCHIVE/Products/Applications/$APP.app/Info.plist"
[ -f "$I" ] || stop "Xcode finished, but the app is not where it should be."
is() {      # what, key, what it has to be
  got="$(plutil -extract "$2" raw -o - "$I" 2>/dev/null)"
  [ "$got" = "$3" ] || stop "$1 is \"$got\" and should be \"$3\"."
  say "  $1: $got"
}
say "Looking it over:"
is "App" CFBundleIdentifier "$BUNDLE"
is "Version" CFBundleShortVersionString "$VERSION"
is "Build number" CFBundleVersion "$NUMBER"
is "AdMob app" GADApplicationIdentifier "$REAL_APP"
is "Encryption of its own" ITSAppUsesNonExemptEncryption false
is "Name on the home screen" CFBundleDisplayName "Courier Z"
say "  Ads: real"

# ---------- 5. To Apple
say ""
say "Ready. This sends version $VERSION, build $NUMBER, to App Store Connect, where only you can see it."
say "It does NOT submit the game for review and does not put it in the store."
while true; do
  printf 'Type the word  upload  and press Return to send it (or  stop  to leave it): '
  read -r answer || { say ""; say "NOT SENT. The game is still only on this Mac."; exit 0; }
  case "$(printf '%s' "$answer" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')" in
    upload) break ;;
    stop) say "NOT SENT. The game is still only on this Mac. Start the file again when you want to send it."; exit 0 ;;
    *) say "That was not the word. Nothing is sent yet." ;;
  esac
done
cat > "$REL/send.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>teamID</key><string>$TEAM</string>
<key>signingStyle</key><string>automatic</string>
<key>uploadSymbols</key><true/>
<key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
P
say "Sending it (a few minutes) ..."
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$REL/send.plist" -exportPath "$REL/sent" -allowProvisioningUpdates > "$LOGS/release-upload.log" 2>&1
if [ $? -ne 0 ]; then
  L="$LOGS/release-upload.log"
  grep -iE "error" "$L" | sort -u | head -20
  grep -qiE "No Accounts|no account for team|session has expired|Unable to log in|PLA Update available|license agreement" "$L" && account_step
  stop "Apple did not take it."
fi
printf '%s %s (%s)\n' "$build" "$VERSION" "$NUMBER" >> "$LOGS/release-sent.txt"
say ""
say "SENT. Version $VERSION, build $NUMBER, is at Apple. It takes them 10 to 30 minutes to get it ready; they send you an email."
say "Tell Claude it is sent."
exit 0
