#!/bin/bash
# Called only by the sync button. Exit 75 specifically means a pre-write USB
# connection failure. Never retry a write with an uncertain result.
cd "$(dirname "$0")/../MacOS" || exit 1
./tc-camera
status=$?
[[ $status == 75 ]] || exit "$status"

# macOS sometimes claims the FX30 first. Reuse the local, one-camera USB
# recovery. Pause only the current user's running Apple camera service.
pid=$(/usr/bin/pgrep -u "$UID" -f '^/usr/libexec/ptpcamerad$' | /usr/bin/head -1)
[[ -n "$pid" ]] || exit 75
state=$(/bin/ps -o state= -p "$pid")
[[ "$state" != *T* ]] || exit 75
/bin/kill -STOP "$pid" 2>/dev/null || exit 75
resume() { /bin/kill -CONT "$pid" 2>/dev/null || true; }
trap resume EXIT
trap 'exit 1' TERM INT HUP
# Restore the system service even if this process is forcibly closed.
( trap - EXIT TERM INT HUP; sleep 20; resume ) </dev/null >/dev/null 2>&1 &
watchdog=$!
if ! ./tc-usb-reset; then
    echo 'TC_ERROR La connexion USB reste occupée. Fermez les applications photo, puis rebranchez la FX30.' >&2
    exit 75
fi
sleep 3
./tc-camera
status=$?
resume
kill "$watchdog" 2>/dev/null || true
exit "$status"
