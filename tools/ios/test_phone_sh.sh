#!/bin/bash
# Plays tools/ios/phone.sh on Linux with stand-ins for Apple's tools: every "your step" in turn, then a whole build with the real Godot export.
# What it cannot show: whether the real Xcode, signing and the phone agree. Usage: tools/ios/test_phone_sh.sh <godot> <ios.zip of the export templates> [bash to use]
set -u
HERE="$(cd "$(dirname "$0")/../.." && pwd)"
GODOT="$1"; TEMPLATE="$2"; SH="${3:-/bin/bash}"
W="$(mktemp -d)"
B="$W/Cross County Courier Z"; F="$W/fake"; S="$W/state"
mkdir -p "$B/Game/phone" "$F" "$S" "$W/home"
cp -r "$HERE" "$B/Game/phone/project"
rm -rf "$B/Game/phone/project/build" "$B/Game/phone/project/.git"
fake() { printf '#!/bin/bash\nS="%s"\n%s\n' "$S" "$2" > "$F/$1"; chmod +x "$F/$1"; }
fake sw_vers 'cat "$S/macos"'
fake df 'echo head; echo "disk 900 100 756 1% /"'
fake open 'echo "open $*" >> "$S/calls"'
fake osascript 'cat > /dev/null; echo "box $3" >> "$S/calls"'
fake defaults '[ -f "$S/signed" ] && echo "username = a@b.c;"
[ -f "$S/team" ] && cat "$S/team"'
fake shasum 'a="$2"; shift 2; exec sha${a}sum "$@"'
fake xcodebuild 'echo "xcodebuild $*" >> "$S/calls"
[ "$1" = -version ] && { [ -f "$S/license" ] || { echo "you have not agreed"; exit 69; }; echo "Xcode 27.3"; echo "Build version 27D1"; exit 0; }
[ "$1" = -checkFirstLaunchStatus ] && exit 0
if [ -f "$S/noplatform" ]; then echo "error: iOS 27.3 is not installed. To use with Xcode, first download and install the platform"; exit 70; fi
while [ $# -gt 0 ]; do [ "$1" = -derivedDataPath ] && d="$2"; [ "$1" = -scheme ] && s="$2"; [ "$1" = -project ] && p="$2"; shift; done
[ -f "$p/xcshareddata/xcschemes/$s.xcscheme" ] || { echo "error: no scheme $s"; exit 1; }
mkdir -p "$d/Build/Products/Release-iphoneos/$s.app"'
fake xcrun 'echo "xcrun $*" >> "$S/calls"
case "$*" in
  *"list devices"*) while [ $# -gt 0 ]; do [ "$1" = --json-output ] && cp "$S/devices" "$2"; shift; done ;;
  *"info details"*) [ -f "$S/device" ] || { echo "ERROR: timed out"; exit 1; }; while [ $# -gt 0 ]; do [ "$1" = --json-output ] && cp "$S/device" "$2"; shift; done ;;
  *"install app"*) [ ! -f "$S/noinstall" ] ;;
  *"process launch"*) [ -f "$S/trusted" ] || { echo "Unable to launch: invalid code signature, inadequate entitlements or its profile has not been explicitly trusted by the user"; exit 1; } ;;
  *"copy from"*) while [ $# -gt 0 ]; do [ "$1" = --destination ] && d="$2"; shift; done; mkdir -p "$d/Documents/perf"; echo table > "$d/Documents/perf/ride-2026-12-19_200000.txt"; echo table > "$d/Documents/perf/ground-2026-12-26_200000.txt"; echo table > "$d/Documents/perf/first-all-2026-12-28_200000.txt"; echo x > "$d/Documents/perf/errors-2026-12-26_200000.txt"; mkdir -p "$d/Documents/perf/pictures"; echo x > "$d/Documents/perf/pictures/pic-2026-12-26_200000-01-rockies_old.jpg"; echo x > "$d/Documents/save.json" ;;
esac'
answers() { printf '{"result":{"connectionProperties":{"pairingState":"paired","transportType":"wired"},"deviceProperties":{"name":"x","osVersionNumber":"27.1","developerModeStatus":"%s"},"hardwareProperties":{"deviceType":"iPhone","marketingName":"iPhone 17 Pro","udid":"0000-ABC"}}}' "$1" > "$S/device"; }      # what the phone itself says
phones() { printf '{"result":{"devices":[{"hardwareProperties":{"deviceType":"iPad","udid":"PAD"}},{"identifier":"X","connectionProperties":{"pairingState":"%s"%s},"deviceProperties":{"name":"Billy|s iPhone","osVersionNumber":"27.1","developerModeStatus":"%s"},"hardwareProperties":{"deviceType":"iPhone","marketingName":"iPhone 17 Pro","udid":"0000-ABC"}}]}}' "$1" "$2" "$3" > "$S/devices"; }
bad=0
go() {      # name, words that must be there, exit code
  out="$(printf "${4:-q\n}" | HOME="$W/home" PATH="$F:$PATH" CCZ_BASE="$B" CCZ_XCODE="$W/Xcode.app" CCZ_TEST_GODOT="$GODOT" CCZ_TEST_TEMPLATE="$TEMPLATE" "$SH" "$B/Game/phone/project/tools/ios/phone.sh" 2>&1)"
  code=$?
  if printf '%s' "$out" | grep -qF "$2" && [ $code -eq "$3" ]; then echo "ok    $1"; else bad=1; echo "WRONG $1 (exit $code)"; printf '%s\n' "$out" | tail -25; fi
}
echo 26.1 > "$S/macos"; go "old macOS" "update macOS first" 2
echo 27.2 > "$S/macos"; go "no Xcode" "install Xcode" 2
mkdir -p "$W/Xcode.app"; go "Xcode never opened" "open Xcode once" 2
touch "$S/license"; go "no Apple ID" "sign in to Xcode" 2
touch "$S/signed"; go "signed in, no team" "make a certificate in Xcode" 2
printf '{\n  "A-1" = (\n  {\n  isFreeProvisioningTeam = 1;\n  teamID = AB12CD34EF;\n  teamName = "Billy (Personal Team)";\n  });\n}\n' > "$S/team"
echo '{"result":{"devices":[]}}' > "$S/devices"; go "no phone" "plug in your iPhone" 2
phones unpaired ',"transportType":"wired"' disabled; go "phone not trusted" "tap Trust on the iPhone" 2
phones paired ',"transportType":"wired"' disabled; answers disabled; go "developer mode off" "turn on Developer Mode" 2
touch "$S/noplatform"; rm "$S/device"; go "the phone does not answer, the list is old" "let Xcode download its iPhone part" 2
answers enabled; go "developer mode on, the list is old" "developer mode enabled, paired, wired, asked just now: yes" 2
go "iOS part missing in Xcode" "let Xcode download its iPhone part" 2
rm "$S/noplatform"; go "first time on the phone" "trust your own app" 0 '\nq\n'
[ -f "$B/Phone logs/ride-2026-12-19_200000.txt" ] && echo "ok    the result was fetched" || { bad=1; echo "WRONG the result was not fetched"; }
[ -f "$B/Phone logs/ground-2026-12-26_200000.txt" ] && [ -f "$B/Phone logs/first-all-2026-12-28_200000.txt" ] && [ -f "$B/Phone logs/errors-2026-12-26_200000.txt" ] && [ -f "$B/Phone logs/Pictures/pic-2026-12-26_200000-01-rockies_old.jpg" ] && [ ! -e "$B/Phone logs/save.json" ] && echo "ok    the pictures and the engine's messages were fetched" || { bad=1; echo "WRONG the pictures or the engine's messages were not fetched"; }
touch "$S/trusted"; go "same build again" "already has this build" 0 '\nq\n'
go "put it on again" "The app is on the phone" 0 'n\nq\n'
O="$B/Game/phone/project/build/ios-test"
grep -q "DEVELOPMENT_TEAM = AB12CD34EF" "$O/CourierZTest.xcodeproj/project.pbxproj" && grep -q "com.wabbilly.crosscountrycourierz.test" "$O/CourierZTest.xcodeproj/project.pbxproj" && echo "ok    team and test app ID are in the Xcode project" || { bad=1; echo "WRONG team or app ID"; }
R="$O/PrivacyInfo.xcprivacy"
for c in C617.1 35F9.1 E174.1; do grep -q "$c" "$R" || { bad=1; echo "WRONG the privacy file has no $c"; }; done
[ "$(grep -c 'void your_music_begin' "$O/CourierZTest/dummy.cpp")" = 1 ] && grep -q "dummy.cpp in Sources" "$O/CourierZTest.xcodeproj/project.pbxproj" && grep -q "xcrun --sdk iphoneos clang++" "$S/calls" && echo "ok    the game can tell when his own music plays" || { bad=1; echo "WRONG your_music.cpp is not in the app"; }
"$(dirname "$0")/test_your_music.sh" --builds "$O/CourierZTest/dummy.cpp" && echo "ok    and the file it is in can be built" || { bad=1; echo "WRONG the file with your_music.cpp in it cannot be built"; }
grep -q "does not use the microphone" "$O/CourierZTest/CourierZTest-Info.plist" && ! grep -A1 "UsageDescription" "$O/CourierZTest/CourierZTest-Info.plist" | grep -q "<string></string>" && echo "ok    privacy file and the words for camera, microphone and photos" || { bad=1; echo "WRONG empty words for camera, microphone or photos"; }
cp "$O/CourierZTest.pck" "$W/test.pck"; echo "test pack: $W/test.pck"
[ $bad = 0 ] && echo "PHONE SCRIPT PASS" || echo "PHONE SCRIPT FAIL"
exit $bad
