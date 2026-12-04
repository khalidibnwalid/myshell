#!/bin/sh
# Run from this folder:  sudo ./install.sh [username] [--face | --no-face]
#   --face     also let Howdy (face recognition) log you in: adds "auth sufficient pam_howdy.so" to
#              /etc/pam.d/greetd (the original is kept as greetd.quickshell-backup)
#   --no-face  takes that line out again
# Without either flag the PAM file is left as it is.
# Copies the wallpaper, colours and font from your quickshell config into the greeter.
# No (or an invalid) wallpaper is fine: the greeter then uses a plain background.
set -e
U=""; FACEFLAG=""
for a in "$@"; do
    case "$a" in
        --face|--no-face) FACEFLAG="$a";;
        *) U="$a";;
    esac
done
U="${U:-${SUDO_USER:?run with sudo}}"
H=$(getent passwd "$U" | cut -d: -f6)
[ -n "$H" ] || { echo "No such user: $U" >&2; exit 1; }
CFG="$H/.config/quickshell"
D=/etc/greetd/quickshell-greeter
N="$D.new"   # everything is built here first and swapped in at the end, so a failure leaves the working greeter alone
rm -rf "$N"

# read a value from the appearance settings: the override file wins over config.json, like the shell
cfg() {
    v=$(jq -r ".appearance.$1 // empty" "$CFG/config.overrides.json" 2>/dev/null || true)
    [ -n "$v" ] || v=$(jq -r ".appearance.$1 // empty" "$CFG/config.json" 2>/dev/null || true)
    printf '%s' "$v"
}

# the same for the lock screen's settings (idle.*): the Octo mascot and whether faces are on
icfg() {
    v=$(jq -r ".idle.$1 // empty" "$CFG/config.overrides.json" 2>/dev/null || true)
    [ -n "$v" ] || v=$(jq -r ".idle.$1 // empty" "$CFG/config.json" 2>/dev/null || true)
    printf '%s' "$v"
}

# wallpaper: optional. Without a usable image the greeter shows a plain background in your colours.
WP=$(cfg wallpaper)
case "$WP" in "~/"*) WP="$H/${WP#\~/}";; esac
USE_WP=0
if [ -z "$WP" ]; then
    echo "No wallpaper set; using a plain background."
elif [ ! -f "$WP" ]; then
    echo "Wallpaper not found ($WP); using a plain background."
else
    case "$(file -b --mime-type "$WP")" in
        image/jpeg|image/png|image/webp) USE_WP=1; echo "Using wallpaper: $WP";;
        *) echo "Wallpaper is not a usable image ($WP); using a plain background.";;
    esac
fi

pacman -S --needed --noconfirm greetd
install -d "$N"
cp qmldir Theme.qml shell.qml "$N"/
# the Octo mascot is shared with the lock screen (greeter/octo is a link to ../components/octo)
if [ -d octo ]; then cp -rL octo "$N/octo"; else echo "No octo folder: the greeter will have no mascot."; fi
if [ "$USE_WP" = 1 ]; then install -m644 "$WP" "$N/wallpaper"; fi
# theme colours and font from the config (invalid values keep the defaults in Theme.qml)
for k in bgColor fgColor accentColor accentColorLight; do
    v=$(cfg "$k")
    case "$v" in
        \#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]|\#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F])
            sed -i "s|\(property color $k: \)\"[^\"]*\"|\1\"$v\"|" "$N/Theme.qml";;
    esac
done
f=$(cfg fontFamily)
case "$f" in ""|*[\"\\\|\&]*) ;; *) sed -i "s|\(property string fontFamily: \)\"[^\"]*\"|\1\"$f\"|" "$N/Theme.qml";; esac
# the mascot: colours, opacity, size and whether it shows (the config's defaults when unset)
for k in octoFill octoBorder octoFace; do
    v=$(icfg "$k")
    case "$v" in
        \#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]) sed -i "s|\(property color $k: \)\"[^\"]*\"|\1\"$v\"|" "$N/Theme.qml";;
    esac
done
v=$(icfg octoOpacity); case "$v" in 0.[0-9]*|1|1.0) sed -i "s|\(property real octoOpacity: \)[0-9.]*|\1$v|" "$N/Theme.qml";; esac
v=$(icfg octoSize); case "$v" in [0-9]|[0-9][0-9]|[0-9][0-9][0-9]) sed -i "s|\(property int octoSize: \)[0-9]*|\1$v|" "$N/Theme.qml";; esac
if [ "$(icfg octoEnabled)" = "false" ]; then sed -i "s|\(property bool octoEnabled: \)true|\1false|" "$N/Theme.qml"; fi

# face login: Howdy goes first in the greetd PAM service, the password stays as the fallback
PAMF=/etc/pam.d/greetd
case "$FACEFLAG" in
    --face)
        command -v howdy >/dev/null || { echo "howdy is not installed (howdy-next from the AUR)" >&2; exit 1; }
        if ! grep -q pam_howdy "$PAMF"; then
            cp -n "$PAMF" "$PAMF.quickshell-backup"
            sed -i '0,/^auth[[:space:]]\+include/s//-auth       sufficient   pam_howdy.so\n&/' "$PAMF"
        fi;;
    --no-face) sed -i '/pam_howdy/d' "$PAMF";;
esac
if grep -q pam_howdy "$PAMF" 2>/dev/null; then
    sed -i "s|\(property bool faceUnlock: \)false|\1true|" "$N/Theme.qml"
    echo "Face login is on (pam_howdy is in $PAMF). Passwords still work; the keyring is not unlocked by a face."
fi
sed -i "s/__USER__/$U/" "$N/shell.qml"
grep -q __USER__ "$N/shell.qml" && { echo "The user name was not filled in; keeping the old greeter." >&2; rm -rf "$N"; exit 1; }
install -d -o greeter -g greeter /var/cache/quickshell-greeter
rm -f /etc/greetd/hyprland-greeter.conf
install -m644 hyprland-greeter.lua /etc/greetd/hyprland-greeter.lua
# the greeter at the same scale as your desktop (Hyprland's "auto" picks a larger one on dense screens);
# read from your running session, so a monitor that is not plugged in now keeps "auto"
scales=$(runuser -u "$U" -- env XDG_RUNTIME_DIR="/run/user/$(id -u "$U")" hyprctl -i 0 monitors -j 2>/dev/null |
    jq -r '.[] | select(.name | test("^[A-Za-z0-9-]+$")) | "hl.monitor({ output = \"\(.name)\", mode = \"preferred\", position = \"auto\", scale = \(.scale) })"' 2>/dev/null) || scales=""
if [ -n "$scales" ]; then
    printf '\n-- your desktop scales, written by install.sh\n%s\n' "$scales" >> /etc/greetd/hyprland-greeter.lua
    echo "Greeter scale copied from your session."
else
    echo "Could not read your monitor scale (run this from your desktop session); the greeter keeps \"auto\"."
fi
cat > /etc/greetd/config.toml <<EOT
[terminal]
vt = 1

[default_session]
command = "systemd-cat -t greeter-hyprland start-hyprland -- -c /etc/greetd/hyprland-greeter.lua"
user = "greeter"
EOT
chown -R greeter:greeter "$N" 2>/dev/null || true
# swap the finished folder in
rm -rf "$D.old"
[ -d "$D" ] && mv "$D" "$D.old"
mv "$N" "$D"
echo "Installed. Enable with: sudo systemctl enable greetd"
