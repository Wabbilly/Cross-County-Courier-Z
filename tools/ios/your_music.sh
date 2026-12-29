#!/bin/bash
# your_music.sh <dummy.cpp of the Xcode project>: puts your_music.cpp into the app, so that the game's music can go quiet while the player's own is on.
# phone.sh and store_prepare.sh call it once Godot has made the Xcode project. It never stops them: if Apple's compiler does not take the lines, or they are in
# already, the app is built without a change, and then the game's music plays on top of his until he switches it off. Runs with the old bash of macOS (3.2).
FILE="$1"; PART="$(dirname "$0")/your_music.cpp"
[ -f "$FILE" ] && [ -f "$PART" ] || { echo "Left out: the game's music going quiet while yours plays. A file is missing. Tell Claude."; exit 0; }
grep -q CCZ_YOUR_MUSIC "$FILE" && exit 0
T="$(mktemp -d)"
cp "$FILE" "$T/before.cpp" && cat "$FILE" "$PART" > "$T/dummy.cpp" || exit 0
if command -v xcrun >/dev/null && ! xcrun --sdk iphoneos clang++ -arch arm64 -miphoneos-version-min=17.0 -std=gnu++11 -fsyntax-only "$T/dummy.cpp" > "$T/log" 2>&1; then
  echo "Left out: the game's music going quiet while yours plays. Tell Claude. Apple's compiler says:"
  grep -E "error" "$T/log" | head -5
else
  cat "$T/dummy.cpp" > "$FILE" && echo "Built in: the game's music goes quiet while yours plays." || cat "$T/before.cpp" > "$FILE"
fi
rm -rf "$T"
exit 0
