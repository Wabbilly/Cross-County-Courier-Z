#!/bin/bash
# Makes the Xcode project of the App Store build (preset "iOS") with the two add-ons in it: ads and the Remove ads purchase.
#   store_prepare.sh <copy of the project> <folder for the add-ons' files> <godot> <Godot's iPhone part> <folder for the Xcode project> [test]
# The copy is changed (add-ons put in, project.godot, export_presets.cfg), so never give it the repo or the game Billy plays.
# "test" writes the game's messages to Documents/logs on the phone, for tools/ios/store.sh to fetch. Without it, it is the version for players (store_release.sh).
# Runs on a Mac (old bash 3.2) and on Linux.

PROJECT="$1"; FILES="$2"; GODOT="$3"; TEMPLATE="$4"; OUT="$5"; KIND="$6"
APP="CrossCountryCourierZ"

# name | web address | sha256. For a new version: put in the new line, read what changed, run every test on the phone again.
ADMOB_V="5.1.0"
ADMOB="https://github.com/poingstudios/godot-admob-plugin/releases/download/v5.1.0/poing-godot-admob-v5.1.0.zip"
ADMOB_SHA="8c53ff52719edf6a81cc7d32a9cdaad2d9e11693c85faca25008a1c19355726f"
ADMOB_IOS="https://github.com/poingstudios/godot-admob-plugin/releases/download/v5.1.0/ios-template-v4.6.3.zip"
ADMOB_IOS_SHA="1943a989353a2a3c609adc7cba47a939e3f6b619f805becd9b5e49eb0d4cc7df"
IAP="https://github.com/hyodotdev/openiap/releases/download/godot-iap-4.7.0/godot-iap-4.7.0.zip"
IAP_SHA="5941edaf224ba0a3a41a15c7474fb9f8646622adfdc0dd354977a1f045dcbd32"

say() { printf '%s\n' "$*"; }
stop() { say "STOPPED: $*"; exit 1; }
sha() { if command -v shasum >/dev/null; then shasum -a 256 "$1"; else sha256sum "$1"; fi | awk '{print $1}'; }
[ -f "$PROJECT/project.godot" ] && [ -n "$OUT" ] || stop "store_prepare.sh was started without what it needs."
[ -d "$PROJECT/.git" ] && stop "that is the repo itself. Give this script a copy."
[ -d "$PROJECT/addons" ] && stop "this copy has been prepared before. Start from a fresh one."

need() {      # web address, sha256: the file is in $FILES afterwards, and it is the right one
  f="$FILES/$(basename "$1")"
  if [ ! -f "$f" ] || [ "$(sha "$f")" != "$2" ]; then
    say "Downloading $(basename "$1") ..."
    curl -fL --retry 2 --connect-timeout 10 -sS -o "$f.new" "$1" || stop "$(basename "$1") did not download."
    [ "$(sha "$f.new")" = "$2" ] || { rm -f "$f.new"; stop "$(basename "$1") is not the file expected. Nothing was used."; }
    mv "$f.new" "$f"
  fi
}
mkdir -p "$FILES" "$OUT" || stop "could not create a folder."
need "$ADMOB" "$ADMOB_SHA"
need "$ADMOB_IOS" "$ADMOB_IOS_SHA"
need "$IAP" "$IAP_SHA"

# ---------- the add-ons go into the copy
T="$PROJECT/addons.new"
rm -rf "$T"
mkdir -p "$T/a" "$T/i" "$PROJECT/addons" || stop "could not write into the copy."
unzip -q "$FILES/$(basename "$ADMOB")" -d "$T/a" && unzip -q "$FILES/$(basename "$IAP")" -d "$T/i" || stop "an add-on did not unpack."
mv "$T/a/poing-godot-admob/addons/admob" "$T/i/addons/godot-iap" "$PROJECT/addons/" || stop "an add-on is not built the way it was."
A="$PROJECT/addons/admob"
mkdir -p "$A/ios/bin" "$A/android/bin"
unzip -q "$FILES/$(basename "$ADMOB_IOS")" -d "$A/ios/bin" || stop "the iPhone part of the ads add-on did not unpack."
printf 'const VERSION := "%s"\n' "$ADMOB_V" > "$A/android/bin/package.gd"      # without this the add-on downloads its Android part by itself
rm -rf "$T" "$A/csharp" "$A/gdscript/sample" "$A/docs" "$A/skills"             # not for the player

# ---------- switched on, in the copy only
APP_ID="$(grep -oE 'ca-app-pub-[0-9]+~[0-9]+' "$PROJECT/scripts/game.gd" | grep -v 3940256099942544 | head -1)"      # his own, in CFG.store.ios.real: the consent forms belong to it
[ -n "$APP_ID" ] || stop "the AdMob App ID is not in CFG.store."
awk -v kind="$KIND" -v id="$APP_ID" '
  { print }
  /^\[autoload\]/ { print ""; print "GodotIapPlugin=\"*res://addons/godot-iap/godot_iap.gd\"" }      # before Store, which looks for it
  END {
    print ""; print "[editor_plugins]"; print ""
    print "enabled=PackedStringArray(\"res://addons/admob/plugin.cfg\", \"res://addons/godot-iap/plugin.cfg\")"
    print ""; print "[admob]"; print ""
    print "general/ios/enabled=true"; print "general/ios/app_id=\"" id "\""
    if (kind == "test") { print ""; print "[debug]"; print ""; print "file_logging/enable_file_logging=true"; print "file_logging/enable_file_logging.pc=false" }
  }' "$PROJECT/project.godot" > "$PROJECT/project.new" || stop "project.godot could not be changed."
if [ "$KIND" = test ]; then
  sed -e 's|^\[application\]$|[application]\
\
run/flush_stdout_on_print=true|' "$PROJECT/project.new" > "$PROJECT/project.godot"
else
  cat "$PROJECT/project.new" > "$PROJECT/project.godot"
fi
rm -f "$PROJECT/project.new"
NAME="Courier Z"      # under the icon on the home screen, where the whole title would be cut off. The save's folder has a name of its own (custom_user_dir_name)
sed -e "s|^config/name=.*|config/name=\"$NAME\"|" "$PROJECT/project.godot" > "$PROJECT/project.new" && cat "$PROJECT/project.new" > "$PROJECT/project.godot" && rm -f "$PROJECT/project.new"
NOT_IN="addons/admob/assets/*, addons/admob/android/*, addons/admob/internal/editor/*, addons/admob/internal/exporters/*, addons/admob/internal/handlers/*, addons/godot-iap/android/*"      # only the Godot window needs these
sed -e "s|^custom_template/release=.*|custom_template/release=\"$TEMPLATE\"|" -e "s|^exclude_filter=\"|exclude_filter=\"$NOT_IN, |" "$PROJECT/export_presets.cfg" > "$PROJECT/presets.new" && mv "$PROJECT/presets.new" "$PROJECT/export_presets.cfg"

# ---------- the Xcode project
"$GODOT" --headless --path "$PROJECT" --import > "$OUT/import.log" 2>&1 || { tail -20 "$OUT/import.log"; stop "the build could not be prepared."; }
"$GODOT" --headless --path "$PROJECT" --export-release "iOS" "$OUT/$APP.xcodeproj" > "$OUT/export.log" 2>&1
P="$OUT/$APP.xcodeproj/project.pbxproj"
[ -f "$P" ] && [ -f "$OUT/$APP.pck" ] || { grep -i error "$OUT/export.log" | head -20; stop "Godot could not make the Xcode project."; }

# Version 5.1.0 of the ads add-on forgets this when Godot runs without its window: Google's kits have to be named in the Xcode project.
if ! grep -q PoingGodotAdMobDeps "$P"; then
  cat > "$PROJECT/addons/patch.gd" <<'GD'
extends SceneTree
func _init() -> void:
    load("res://addons/admob/internal/services/pbxproj_service.gd").patch(OS.get_cmdline_user_args()[0])
    quit()
GD
  "$GODOT" --headless --path "$PROJECT" --script res://addons/patch.gd -- "$P" >> "$OUT/export.log" 2>&1
fi
grep -q PoingGodotAdMobDeps "$P" && [ -f "$OUT/admob_spm/Package.swift" ] || stop "Google's kits are not in the Xcode project."
IOS_EXPORT_DIR="$OUT" GODOT_IAP_ADDON_DIR="$PROJECT/addons/godot-iap" XCODEPROJ="$OUT/$APP.xcodeproj" \
  bash "$PROJECT/addons/godot-iap/scripts/fix_ios_embed.sh" >> "$OUT/export.log" 2>&1 || { tail -5 "$OUT/export.log"; stop "the purchase add-on is not in the Xcode project."; }
/bin/bash "$PROJECT/tools/ios/your_music.sh" "$OUT/$APP/dummy.cpp"

I="$OUT/$APP/$APP-Info.plist"
for k in GADApplicationIdentifier SKAdNetworkItems NSUserTrackingUsageDescription; do grep -q "$k" "$I" || stop "$k is missing in the app's Info.plist."; done
grep -q "$APP_ID" "$I" || stop "the app has another AdMob App ID than the game."
say "The Xcode project is ready."
