#!/bin/bash
# Cross Country Courier: Z, the version for players, with REAL ads, to App Store Connect.
# It fetches the newest build, makes the app in a folder of its own, looks it over, and asks you to type upload before anything is sent.
# It never submits the game for review. The iPhone is not needed. The game on the Mac and its save are not touched.
# Everything it does is written to "Phone logs/release.log" next to the game, so Claude can read it.

REPO="Wabbilly/Cross-County-Courier-Z"
BASE="$HOME/SuperDev/Cross County Courier Z"
[ -d "$BASE" ] || BASE="$(cd "$(dirname "$0")" && pwd)"
REL="$BASE/Game/release"
LOGS="$BASE/Phone logs"
mkdir -p "$REL" "$LOGS" || { echo "Could not create $REL"; exit 1; }
LOG="$LOGS/release.log"
[ -f "$LOG" ] && mv -f "$LOG" "$LOGS/release-before.log"
exec > >(tee "$LOG") 2>&1

echo "Cross Country Courier: Z, the version for players, to App Store Connect (real ads)"
date
have="$(cat "$REL/game.txt" 2>/dev/null)"
latest="$(curl -fsL --retry 2 --connect-timeout 10 "https://raw.githubusercontent.com/$REPO/main/build.txt" 2>/dev/null)"
if [ -z "$latest" ] && [ -z "$have" ]; then echo "STOPPED: could not reach GitHub. Check the internet and try again."; exit 1; fi
if [ -n "$latest" ] && [ "$latest" != "$have" ]; then
  echo "Downloading build $latest ..."
  if curl -fL --retry 2 -sS -o "$REL/game.new" "https://github.com/$REPO/archive/refs/heads/main.tar.gz" && tar -tzf "$REL/game.new" >/dev/null 2>&1; then
    mv -f "$REL/game.new" "$REL/game.tar.gz"
    printf '%s\n' "$latest" > "$REL/game.txt"
  else
    [ -n "$have" ] || { echo "STOPPED: the game did not download. Try again."; exit 1; }
    echo "The newest build did not download. Going on with $have."
  fi
fi
rm -rf "$REL/project"      # a clean copy every time: the add-ons are put into it
mkdir -p "$REL/project" && tar -xzf "$REL/game.tar.gz" -C "$REL/project" --strip-components 1 || { echo "STOPPED: the game did not unpack."; exit 1; }
export CCZ_BASE="$BASE"
/bin/bash "$REL/project/tools/ios/store_release.sh" "$@"
code=$?
echo ""
echo "You can close this window."
sleep 1
exit $code
