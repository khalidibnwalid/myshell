#!/bin/sh
# Face in the shell's administrator prompts (sudo ./install.sh, or sudo ./install.sh --remove).
# After Howdy recognises you the shell's dialog asks Allow or Decline; with no match, or when the
# shell is not running, the password prompt works as before.
#
# What it writes (nothing else is touched):
#   /usr/local/lib/quickshell-polkit/confirm.py   the root-owned helper PAM runs after a match
#   /etc/tmpfiles.d/quickshell-polkit.conf        the folder for the shell's answer socket
#   /etc/pam.d/polkit-1                           two lines before the normal login stack
#                                                 (the original is kept as polkit-1.quickshell-backup)
set -e
[ "$(id -u)" = 0 ] || { echo "Run with sudo." >&2; exit 1; }
D=/usr/local/lib/quickshell-polkit
P=/etc/pam.d/polkit-1
T=/etc/tmpfiles.d/quickshell-polkit.conf

if [ "$1" = "--remove" ]; then
    if [ -f "$P.quickshell-backup" ]; then
        mv -f "$P.quickshell-backup" "$P"
    elif grep -q quickshell-polkit "$P" 2>/dev/null; then
        rm -f "$P"   # there was no file of our own before: the system's /usr/lib/pam.d/polkit-1 applies again
    fi
    rm -rf "$D" "$T"
    echo "Removed. Administrator prompts ask for the password only."
    exit 0
fi

cd "$(dirname "$0")"
[ -r /usr/lib/security/pam_howdy.so ] || { echo "pam_howdy.so not found: install howdy-next first." >&2; exit 1; }
if grep -q quickshell-polkit "$P" 2>/dev/null; then
    echo "Already set up."
else
    BASE="$P"
    [ -f "$BASE" ] || BASE=/usr/lib/pam.d/polkit-1
    [ -f "$BASE" ] || { echo "No polkit PAM service found." >&2; exit 1; }
    NEW=$(mktemp)
    sed '0,/^auth/s//auth       [success=ok default=1]         pam_howdy.so\nauth       [success=done default=ignore]  pam_exec.so quiet \/usr\/local\/lib\/quickshell-polkit\/confirm.py\n&/' "$BASE" > "$NEW"
    grep -q quickshell-polkit "$NEW" || { echo "Could not place the lines in $BASE; nothing changed." >&2; rm -f "$NEW"; exit 1; }
    [ -f "$P" ] && cp -n "$P" "$P.quickshell-backup"
    install -d -m755 "$D"
    install -m755 -o root -g root confirm.py "$D/confirm.py"
    printf 'd /run/quickshell-polkit 1777 root root -\n' > "$T"
    systemd-tmpfiles --create "$T"
    install -m644 -o root -g root "$NEW" "$P"
    rm -f "$NEW"
fi
echo "Done. Turn on Settings -> Face unlock -> Administrator prompts."
echo "Keep a terminal with sudo open while you test; --remove puts everything back."
