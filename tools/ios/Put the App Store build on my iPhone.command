#!/bin/bash
# Cross Country Courier: Z, the App Store version of the game on your own iPhone, with Google's TEST ads and the real store parts.
# Double-click it any time. It fetches the newest build, adds the ads and purchase add-ons in a folder of their own, and puts the app on the phone.
# Nothing is uploaded or sent to Apple's store. The game on the Mac, its save and Courier Z Test are not touched.
# Everything it does is written to "Phone logs/store-build.log" next to the game, so Claude can read it.

REPO="Wabbilly/Cross-County-Courier-Z"
BASE="$HOME/SuperDev/Cross County Courier Z"
[ -d "$BASE" ] || BASE="$(cd "$(dirname "$0")" && pwd)"
STORE="$BASE/Game/store"
LOGS="$BASE/Phone logs"
mkdir -p "$STORE" "$LOGS" || { echo "Could not create $STORE"; exit 1; }
LOG="$LOGS/store-build.log"
[ -f "$LOG" ] && mv -f "$LOG" "$LOGS/store-build-before.log"
exec > >(tee "$LOG") 2>&1

echo "Cross Country Courier: Z, App Store version on the iPhone (test ads)"
date
have="$(cat "$STORE/game.txt" 2>/dev/null)"
latest="$(curl -fsL --retry 2 --connect-timeout 10 "https://raw.githubusercontent.com/$REPO/main/build.txt" 2>/dev/null)"
if [ -z "$latest" ] && [ -z "$have" ]; then echo "STOPPED: could not reach GitHub. Check the internet and try again."; exit 1; fi
if [ -n "$latest" ] && [ "$latest" != "$have" ]; then
  echo "Downloading build $latest ..."
  if curl -fL --retry 2 -sS -o "$STORE/game.new" "https://github.com/$REPO/archive/refs/heads/main.tar.gz" && tar -tzf "$STORE/game.new" >/dev/null 2>&1; then
    mv -f "$STORE/game.new" "$STORE/game.tar.gz"
    printf '%s\n' "$latest" > "$STORE/game.txt"
  else
    [ -n "$have" ] || { echo "STOPPED: the game did not download. Try again."; exit 1; }
    echo "The newest build did not download. Going on with $have."
  fi
fi
rm -rf "$STORE/project"      # a clean copy every time: the add-ons are put into it
mkdir -p "$STORE/project" && tar -xzf "$STORE/game.tar.gz" -C "$STORE/project" --strip-components 1 || { echo "STOPPED: the game did not unpack."; exit 1; }
export CCZ_BASE="$BASE"
/bin/bash "$STORE/project/tools/ios/store.sh" "$@"
code=$?
echo ""
echo "You can close this window."
sleep 1
exit $code
