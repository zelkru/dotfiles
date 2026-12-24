#!/bin/bash
# Login screen (LightDM slick-greeter) with the Ash look and your current wallpaper.
# Run with sudo. Run it again after changing the wallpaper.
# Undo: sudo rm /etc/lightdm/slick-greeter.conf
set -eu
[ "$(id -u)" = 0 ] && [ -n "${SUDO_USER:-}" ] || { echo "run with: sudo bash $0"; exit 1; }
home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"

wall="$(sudo -u "$SUDO_USER" gsettings get org.cinnamon.desktop.background picture-uri | tr -d "'")"
wall="${wall#file://}"
[ -f "$wall" ] || { echo "wallpaper not found: $wall"; exit 1; }
# the greeter runs as its own user and cannot read your home folder
target="/usr/share/backgrounds/login-wallpaper.${wall##*.}"
install -m 644 "$wall" "$target"

install -d /usr/local/share/fonts/IosevkaTermNF
install -m 644 "$home"/.local/share/fonts/IosevkaTermNF/*.ttf /usr/local/share/fonts/IosevkaTermNF/
fc-cache -f /usr/local/share/fonts

cat > /etc/lightdm/slick-greeter.conf <<CONF
[Greeter]
background=$target
background-color=#000000
draw-user-backgrounds=false
draw-grid=false
theme-name=Mint-Y-Dark-Blue
icon-theme-name=Mint-Y-Blue
cursor-theme-name=Bibata-Modern-Classic
font-name=IosevkaTerm Nerd Font Mono 13
logo=
other-monitors-logo=
content-align=center
clock-format=%a %d %b   %H:%M
show-hostname=false
show-a11y=false
show-keyboard=false
show-quit=true
play-ready-sound=false
CONF
echo "Done. Log out to see it."
