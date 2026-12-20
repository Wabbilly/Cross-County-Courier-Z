#!/bin/bash
# Cross Country Courier: Z, test app for the iPhone.
# Double-click it any time. It fetches the newest build, makes the test app and puts it on the phone that is plugged in.
# If something is missing it says which step is yours and stops; do the step and double-click again.
# Everything it does is written to "Phone logs/phone-build.log" next to the game, so Claude can read it.

REPO="Wabbilly/Cross-County-Courier-Z"
BASE="$HOME/SuperDev/Cross County Courier Z"
[ -d "$BASE" ] || BASE="$(cd "$(dirname "$0")" && pwd)"
PHONE="$BASE/Game/phone"
PROJECT="$PHONE/project"
NEW="$PHONE/download"
LOGS="$BASE/Phone logs"
mkdir -p "$PHONE" "$LOGS" || { echo "Could not create $PHONE"; exit 1; }
LOG="$LOGS/phone-build.log"
[ -f "$LOG" ] && mv -f "$LOG" "$LOGS/phone-build-before.log"
exec > >(tee "$LOG") 2>&1

echo "Cross Country Courier: Z, iPhone test app"
date
have="$(cat "$PROJECT/build.txt" 2>/dev/null)"
latest="$(curl -fsL --retry 2 --connect-timeout 10 "https://raw.githubusercontent.com/$REPO/main/build.txt" 2>/dev/null)"
if [ -z "$latest" ]; then
  if [ -z "$have" ]; then echo "STOPPED: could not reach GitHub. Check the internet and try again."; exit 1; fi
  echo "Could not check for a newer build. Going on with $have."
elif [ "$latest" != "$have" ]; then
  echo "Downloading build $latest ..."
  rm -rf "$NEW"
  mkdir -p "$NEW/project"
  if curl -fL --retry 2 -# -o "$NEW/game.tar.gz" "https://github.com/$REPO/archive/refs/heads/main.tar.gz" &&
     tar -xzf "$NEW/game.tar.gz" -C "$NEW/project" --strip-components 1 && [ -f "$NEW/project/tools/ios/phone.sh" ]; then
    rm -rf "$PROJECT"
    mv "$NEW/project" "$PROJECT"
    rm -rf "$NEW"
  else
    [ -n "$have" ] || { echo "STOPPED: the game did not download. Try again."; exit 1; }
    echo "The newest build did not download. Going on with $have."
  fi
fi
export CCZ_BASE="$BASE"
/bin/bash "$PROJECT/tools/ios/phone.sh" "$@"
code=$?
echo ""
echo "You can close this window."
sleep 1
exit $code
