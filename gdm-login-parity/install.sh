#!/usr/bin/env bash
# Install the GDM login screen package.
set -euo pipefail

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
extension_name='gdm-background@luis.local'
blur="${BLUR:-10}"
dim="${DIM:-20}"

# Locate the user's assets even when the script is started through sudo, where
# HOME points at /root.  ASSET_HOME overrides the detection.
if [[ -n "${ASSET_HOME:-}" ]]; then
    asset_home=$ASSET_HOME
elif [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != root ]]; then
    asset_home=$(getent passwd "$SUDO_USER" | cut -d: -f6)
    asset_home=${asset_home:-$HOME}
else
    asset_home=$HOME
fi

wallpaper="${1:-${asset_home}/Downloads/wpp.jpg}"

background_dir='/usr/local/share/backgrounds/luishowin'
extension_root='/usr/local/share/gnome-shell/extensions'
icons_root='/usr/local/share/icons'
cursor_source="${asset_home}/.local/share/icons/WhiteSur-cursors"
cursor_name='WhiteSur-cursors'
icon_white="${asset_home}/.local/share/icons/WhiteSur"
icon_custom="${asset_home}/.local/share/icons/WhiteSur-System-Status-Custom"
icon_name='WhiteSur-GDM'
dconf_file='/etc/dconf/db/gdm.d/20-luis-login-parity'

if [[ ! -f "$wallpaper" ]]; then
    printf 'Wallpaper not found: %s\n' "$wallpaper" >&2
    printf 'Pass a path as the first argument, put wpp.jpg in ~/Downloads,\n' >&2
    printf 'or set ASSET_HOME if the script runs through sudo.\n' >&2
    exit 1
fi

if [[ ! -d "$cursor_source" ]]; then
    printf 'Cursor theme not found: %s\n' "$cursor_source" >&2
    printf 'Set ASSET_HOME to the home directory holding .local/share/icons.\n' >&2
    exit 1
fi

for context in actions categories devices places status; do
    if [[ ! -d "$icon_white/$context/symbolic" ]]; then
        printf 'WhiteSur icon directory not found: %s\n' \
            "$icon_white/$context/symbolic" >&2
        printf 'Set ASSET_HOME to the home directory holding .local/share/icons.\n' >&2
        exit 1
    fi
done

if [[ ! -d "$icon_custom/status/symbolic" ]]; then
    printf 'Custom status icon directory not found: %s\n' \
        "$icon_custom/status/symbolic" >&2
    printf 'Set ASSET_HOME to the home directory holding .local/share/icons.\n' >&2
    exit 1
fi

if command -v magick >/dev/null; then
    image_tool=magick
elif command -v convert >/dev/null; then
    image_tool=convert
else
    printf '%s\n' 'ImageMagick (magick or convert) is required.' >&2
    exit 1
fi

if ! command -v sudo >/dev/null; then
    printf '%s\n' 'sudo is required to install system-wide files and update GDM dconf.' >&2
    exit 1
fi

if ! [[ "$blur" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
    printf 'BLUR must be a number, got: %s\n' "$blur" >&2
    exit 1
fi

if ! [[ "$dim" =~ ^[0-9]+$ ]] || (( dim < 0 || dim > 80 )); then
    printf 'DIM must be an integer between 0 and 80, got: %s\n' "$dim" >&2
    exit 1
fi

sudo -v

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# The reference design is 1920x1080 at scale 1.0.  The clear copy feeds the
# live BackgroundManager in extension.js; the blurred copy is the CSS fallback
# if the extension's JavaScript side cannot run.
"$image_tool" "$wallpaper" \
    -auto-orient -resize '1920x1080^' -gravity center -extent 1920x1080 \
    -strip -quality 90 "$tmp/wpp.jpg"

"$image_tool" "$tmp/wpp.jpg" \
    -blur "0x${blur}" -modulate "$((100 - dim)),100,100" \
    -strip -quality 90 "$tmp/wpp-blur.jpg"

sudo install -d -m 755 \
    "$background_dir" "$extension_root" "$icons_root" /etc/dconf/db/gdm.d

sudo install -m 644 "$tmp/wpp.jpg" "$background_dir/wpp.jpg"
sudo install -m 644 "$tmp/wpp-blur.jpg" "$background_dir/wpp-blur.jpg"

sudo rm -rf "$extension_root/$extension_name"
sudo cp -a "$script_dir/$extension_name" "$extension_root/"
sudo chmod -R a+rX "$extension_root/$extension_name"

sudo rm -rf "$icons_root/$cursor_name"
sudo cp -a "$cursor_source" "$icons_root/"
sudo chmod -R a+rX "$icons_root/$cursor_name"

# Build the minimal icon theme for the GDM top bar.  The home bar uses
# WhiteSur-System-Status-Custom over WhiteSur; the GDM copy keeps the exact
# padded status artwork and the WhiteSur symbolic actions/devices/places used
# by the panel's power, keyboard and menu icons.  Everything else falls back
# to Adwaita.
icon_tmp="$tmp/$icon_name"
mkdir -p "$icon_tmp"
for context in actions categories devices places status; do
    mkdir -p "$icon_tmp/$context"
    cp -a "$icon_white/$context/symbolic" "$icon_tmp/$context/"
done
# WhiteSur ships aliases as symlinks; replace them instead of writing the
# overlay through the link, or the artwork lands in the link target.
cp -a --remove-destination "$icon_custom/status/symbolic/." "$icon_tmp/status/symbolic/"

cat > "$icon_tmp/index.theme" <<'ICONEOF'
[Icon Theme]
Name=WhiteSur GDM
Comment=Minimal WhiteSur symbolic set for the GDM top bar
Inherits=Adwaita
Directories=actions/symbolic,categories/symbolic,devices/symbolic,places/symbolic,status/symbolic

[actions/symbolic]
Size=16
Context=Actions
Type=Scalable
MinSize=8
MaxSize=512

[categories/symbolic]
Size=16
Context=Categories
Type=Scalable
MinSize=8
MaxSize=512

[devices/symbolic]
Size=16
Context=Devices
Type=Scalable
MinSize=8
MaxSize=512

[places/symbolic]
Size=16
Context=Places
Type=Scalable
MinSize=8
MaxSize=512

[status/symbolic]
Size=16
Context=Status
Type=Scalable
MinSize=8
MaxSize=512
ICONEOF

sudo rm -rf "$icons_root/$icon_name"
sudo cp -a "$icon_tmp" "$icons_root/"
sudo chmod -R a+rX "$icons_root/$icon_name"

sudo tee "$dconf_file" >/dev/null <<'EOF'
# Managed by ~/Documents/fedora-changes/gdm-login-parity/install.sh.
# See revert.sh to undo.  The legacy 10-luis-login-screen file still sets
# [org/gnome/login-screen] logo=''.
[org/gnome/shell]
enabled-extensions=['gdm-background@luis.local']

[org/gnome/desktop/interface]
clock-format='12h'
clock-show-weekday=true
cursor-theme='WhiteSur-cursors'
icon-theme='WhiteSur-GDM'
accent-color='slate'
color-scheme='prefer-dark'

[org/gnome/desktop/background]
picture-uri='file:///usr/local/share/backgrounds/luishowin/wpp.jpg'
picture-uri-dark='file:///usr/local/share/backgrounds/luishowin/wpp.jpg'
picture-options='zoom'
EOF

sudo dconf update

"$script_dir/verify.sh"

printf '\n%s\n' 'Installed the GDM login package.'
printf '%s\n' 'Log out and back in to start a fresh greeter and see it.'
printf 'Fallback blur: %s px; dim: %s%%. Override with BLUR=... DIM=... ./install.sh\n' \
    "$blur" "$dim"
