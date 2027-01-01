#!/bin/sh
set -eu
app="/Applications/SnipTouch.app/Contents/MacOS/SnipTouch"
pid="$(pgrep -x -u "$(id -u)" SnipTouch | head -1)"
case "$(ps -p "$pid" -o comm= | sed 's/^ *//')" in
    "$app"|"$HOME$app") ;;
    *) echo "No installed instance running."; exit 1 ;;
esac
file="$(getconf DARWIN_USER_TEMP_DIR)SnipTouch-$pid.status"
if [ -f "$file" ] && [ ! -L "$file" ]; then unlink "$file"; fi
[ ! -L "$file" ] || exit 1
kill -USR1 "$pid"
for _ in 1 2 3 4 5 6 7 8 9 10; do
    if [ -s "$file" ] && [ ! -L "$file" ]; then
        cat "$file"
        unlink "$file"
        exit 0
    fi
    sleep 0.10
done
echo 'No fresh response within one second.' >&2
exit 1
