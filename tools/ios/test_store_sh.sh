#!/bin/bash
# Plays tools/ios/store.sh and store_release.sh on Linux with stand-ins for Apple's tools and the real Godot export with the real add-ons in the middle.
# What it cannot show: Xcode, signing, the phone, a real ad. Usage: tools/ios/test_store_sh.sh <godot> <ios.zip of the export templates> [folder with the add-ons' files] [bash to use]
set -u
HERE="$(cd "$(dirname "$0")/../.." && pwd)"
GODOT="$1"; TEMPLATE="$2"; SH="${4:-/bin/bash}"
W="$(mktemp -d)"
B="$W/Cross County Courier Z"; F="$W/fake"; S="$W/state"; P="$B/Game/store/project"
mkdir -p "$B/Game/store/files" "$B/Phone logs" "$F" "$S" "$W/home" "$W/Xcode.app"
[ -n "${3:-}" ] && cp "$3"/*.zip "$B/Game/store/files/"
fresh() { rm -rf "$P"; mkdir -p "$P"; (cd "$HERE" && git ls-files -co --exclude-standard | tar cf - -T -) | tar xf - -C "$P"; }
fake() { printf '#!/bin/bash\nS="%s"\n%s\n' "$S" "$2" > "$F/$1"; chmod +x "$F/$1"; }
fake sw_vers 'echo 26.6'
fake open 'echo "open $*" >> "$S/calls"'
fake osascript 'cat > /dev/null'
fake xcodebuild 'echo "xcodebuild $*" >> "$S/calls"
[ "$1" = -version ] && { echo "Xcode 27.3"; exit 0; }
[ "$1" = -checkFirstLaunchStatus ] && exit 0
if [ -f "$S/noteam" ]; then echo "error: No Account for Team \"7DJ29R83T7\"."; exit 65; fi
case "$*" in *-exportArchive*) [ -f "$S/refused" ] && { echo "error: The bundle version must be higher."; exit 70; }; while [ $# -gt 0 ]; do [ "$1" = -exportOptionsPlist ] && cp "$2" "$S/send.plist"; shift; done; exit 0 ;; esac
while [ $# -gt 0 ]; do [ "$1" = -derivedDataPath ] && d="$2"; [ "$1" = -scheme ] && s="$2"; [ "$1" = -project ] && p="$2"; [ "$1" = -archivePath ] && a="$2"; shift; done
[ -f "$p/xcshareddata/xcschemes/$s.xcscheme" ] || { echo "error: no scheme $s"; exit 1; }
if [ -n "${a:-}" ]; then      # as Xcode does it: what Godot wrote, with the names filled in
  o="$a/Products/Applications/$s.app"; mkdir -p "$o"; v() { sed -n "s/^[[:space:]]*$1 = \"*\([^\";]*\)\"*;.*/\1/p" "$p/project.pbxproj" | head -1; }
  sed -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/$(v PRODUCT_BUNDLE_IDENTIFIER)/" -e "s/\${PRODUCT_BUNDLE_IDENTIFIER}/$(v PRODUCT_BUNDLE_IDENTIFIER)/" -e "s/\$(INFOPLIST_KEY_CFBundleDisplayName)/$(v INFOPLIST_KEY_CFBundleDisplayName)/" -e "s/\$(MARKETING_VERSION)/$(v MARKETING_VERSION)/" -e "s/\$(CURRENT_PROJECT_VERSION)/$(v CURRENT_PROJECT_VERSION)/" "$(dirname "$p")/$s/$s-Info.plist" > "$o/Info.plist"
  exit 0
fi
mkdir -p "$d/Build/Products/Release-iphoneos/$s.app"'
fake xcrun 'echo "xcrun $*" >> "$S/calls"
case "$*" in
  *"list devices"*|*"info details"*) while [ $# -gt 0 ]; do [ "$1" = --json-output ] && cp "$S/device" "$2"; shift; done ;;
  *"copy from"*) while [ $# -gt 0 ]; do [ "$1" = --destination ] && d="$2"; shift; done; mkdir -p "$d/logs"; echo "store: rewarded ad ready" > "$d/logs/godot.log" ;;
esac'
fake plutil 'python3 -c "
import plistlib,sys
v=plistlib.load(open(sys.argv[2],\"rb\")).get(sys.argv[1]); print(str(v).lower() if isinstance(v,bool) else v, end=\"\")" "$2" "${!#}"'
phone() { printf '{"result":{"devices":[{"connectionProperties":{"pairingState":"paired","transportType":"%s"},"deviceProperties":{"name":"x","osVersionNumber":"26.3.1","developerModeStatus":"enabled"},"hardwareProperties":{"deviceType":"iPhone","marketingName":"iPhone 16 Pro Max","udid":"0000-ABC"}}]}}' "$1" > "$S/device"; }
bad=0
ok() { if [ "$1" = 0 ]; then echo "ok    $2"; else bad=1; echo "WRONG $2"; fi; }
go() {      # name, words that must be there, exit code, answers
  fresh
  out="$(printf "${4:-q\n}" | HOME="$W/home" PATH="$F:$PATH" CCZ_BASE="$B" CCZ_XCODE="$W/Xcode.app" CCZ_TEST_GODOT="$GODOT" CCZ_TEST_TEMPLATE="$TEMPLATE" "$SH" "$P/tools/ios/store.sh" 2>&1)"
  code=$?
  if printf '%s' "$out" | grep -qF "$2" && [ $code -eq "$3" ]; then echo "ok    $1"; else bad=1; echo "WRONG $1 (exit $code)"; printf '%s\n' "$out" | tail -25; fi
}
if [ "${ONLY:-}" != release ]; then      # ONLY=release  plays the last part alone
echo '{"result":{"devices":[]}}' > "$S/device"; go "no phone" "plug in your iPhone" 2
phone wired
touch "$S/noteam"; go "Xcode does not know the paid team" "let Xcode see your paid Apple account" 2
rm "$S/noteam"; go "first time" "store: rewarded ad ready" 0 '\nq\n'
grep -q "bundle\|install app --device 0000-ABC" "$S/calls" && ! grep -q "archive\|altool\|exportArchive" "$S/calls"; ok $? "it went to the phone and nothing was uploaded"
go "again, made already" "This build is made already" 0 'n\nq\n'
X="$B/Game/store/xcode"; J="$X/CrossCountryCourierZ.xcodeproj/project.pbxproj"
grep -q "PRODUCT_BUNDLE_IDENTIFIER = com.wabbilly.crosscountrycourierz;" "$J" && grep -q "DEVELOPMENT_TEAM = 7DJ29R83T7" "$J" && grep -q 'TARGETED_DEVICE_FAMILY = "1,2"' "$J"; ok $? "app ID, team, iPhone and iPad"
[ "$(grep -c "PoingGodotAdMobDeps in Frameworks" "$J")" = 2 ] && grep -q "GodotIap.framework" "$J"; ok $? "Google's kits and the purchase add-on are in the Xcode project"
[ "$(grep -c 'void your_music_begin' "$X/CrossCountryCourierZ/dummy.cpp")" = 1 ]; ok $? "the game can tell when his own music plays"
"$(dirname "$0")/test_your_music.sh" --builds "$X/CrossCountryCourierZ/dummy.cpp"; ok $? "and the file it is in can be built, with what the add-ons put there"
! strings -a "$X/CrossCountryCourierZ.pck" | grep -qE "addons/(admob/(assets|android)|godot-iap/android)/[A-Za-z0-9_/.-]+[.](import|remap)|phone_test/[a-z_]+[.](gdc|gd[.]remap)"; ok $? "nothing of the add-ons' own pictures or the test ride goes to players"
strings -a "$X/CrossCountryCourierZ.pck" | grep -q "addons/admob/gdscript/src/api/RewardedAdLoader"; ok $? "the ad classes are in the game"
fresh; sed -i 's/"ids": "test"/"ids": "real"/' "$P/scripts/game.gd"; out="$(CCZ_BASE="$B" PATH="$F:$PATH" "$SH" "$P/tools/ios/store.sh" 2>&1)"; printf '%s' "$out" | grep -q "asks for real ads"; ok $? "a build with real ads is refused"
printf broken > "$B/Game/store/files/godot-iap-4.7.0.zip"; printf '#!/bin/bash\nwhile [ $# -gt 0 ]; do [ "$1" = -o ] && echo other > "$2"; shift; done\n' > "$F/curl"; chmod +x "$F/curl"
fresh; out="$(PATH="$F:$PATH" "$SH" "$P/tools/ios/store_prepare.sh" "$P" "$B/Game/store/files" "$GODOT" "$TEMPLATE" "$W/x" test 2>&1)"; printf '%s' "$out" | grep -q "is not the file expected"; ok $? "a changed download is refused"
fi
# ---------- the version for players
unzip -tq "$B/Game/store/files/godot-iap-4.7.0.zip" >/dev/null 2>&1 || cp "${3:-/nowhere}"/godot-iap-4.7.0.zip "$B/Game/store/files/" 2>/dev/null
R="$B/Game/release"; P="$R/project"
send() {      # name, words that must be there, exit code, what Billy types
  fresh; : > "$S/calls"
  out="$(printf "$4\n" | HOME="$W/home" PATH="$F:$PATH" CCZ_BASE="$B" CCZ_XCODE="$W/Xcode.app" CCZ_TEST_GODOT="$GODOT" CCZ_TEST_TEMPLATE="$TEMPLATE" "$SH" "$P/tools/ios/store_release.sh" 2>&1)"
  code=$?
  if printf '%s' "$out" | grep -qF "$2" && [ $code -eq "$3" ]; then echo "ok    $1"; else bad=1; echo "WRONG $1 (exit $code)"; printf '%s\n' "$out" | tail -25; fi
}
send "release: anything but the word sends nothing and is asked again" "That was not the word." 0 "yes\\nstop"
! grep -q exportArchive "$S/calls"; ok $? "and nothing went to Apple"
printf '%s' "$out" | grep -q "Version: 1.0" && printf '%s' "$out" | grep -q "Encryption of its own: false" && printf '%s' "$out" | grep -q "Name on the home screen: Courier Z"; ok $? "version, encryption and the name are in the app"
grep -q '"ids": "real"' "$P/scripts/game.gd" && grep -q '"ids": "test"' "$HERE/scripts/game.gd"; ok $? "real ads in the copy only"
! grep -q "file_logging/enable_file_logging=true" "$P/project.godot"; ok $? "a player's game writes no log"
printf '%s' "$out" | grep -q "NOT SENT"; ok $? "and it says so"
send "release: the word sends it, made already, in any spelling" "SENT. Version 1.0" 0 "no\\n Upload "
printf '%s' "$out" | grep -q "This build is made already" && ! grep -q " archive$" "$S/calls"; ok $? "without making it again"
grep -q "<string>upload</string>" "$S/send.plist" && grep -q "app-store-connect" "$S/send.plist" && grep -q 7DJ29R83T7 "$S/send.plist"; ok $? "to App Store Connect, for his team"
touch "$S/refused"; send "release: Apple says no" "Apple did not take it" 1 "UPLOAD"; rm "$S/refused"
rm -f "$R/made.txt"; touch "$S/noteam"; send "release: not signed in" "sign in to your Apple account in Xcode" 2 "UPLOAD"; rm "$S/noteam"
rm -rf "$W"
[ $bad = 0 ] && echo "STORE SCRIPT PASS" || echo "STORE SCRIPT FAIL"
exit $bad
