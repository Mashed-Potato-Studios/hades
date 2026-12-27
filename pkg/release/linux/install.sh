#!/bin/sh
# Puts Hades into your home folder. It needs no administrator and installs nothing else.
#   sh install.sh          installs this version, or changes to it
#   sh install.sh remove   takes Hades away again; your data stays
set -eu

apps="$HOME/.local/share/hades-app"
bin="$HOME/.local/bin"
menu="$HOME/.local/share/applications/hades.desktop"
icon="$HOME/.local/share/icons/hicolor/512x512/apps/hades.png"

stop() { printf '%s\n' "$*" >&2; exit 1; }

# Only a link that leads into Hades' own folder is ours.
our_link() {
    [ -L "$bin/hades" ] || return 1
    case "$(readlink "$bin/hades")" in "$apps"/*) return 0 ;; *) return 1 ;; esac
}

remove() {
    if our_link; then rm -f "$bin/hades"; fi
    if [ -f "$menu" ] && grep -q '^Name=Hades$' "$menu"; then rm -f "$menu" "$icon"; fi
    rm -rf "$apps"
    echo "Hades is gone. Your tasks and settings are still in $HOME/.local/share/hades."
    echo "Your keys stay in this computer's key storage until you remove them there."
}

check_system() {
    [ "$(uname -s)" = Linux ] || stop "This package is for Linux. Your download page has one for the Mac."
    case "$(uname -m)" in x86_64) here=linux-x64 ;; aarch64 | arm64) here=linux-arm64 ;; *) stop "Hades has no version for this processor ($(uname -m))." ;; esac
    [ "$here" = "$system" ] || stop "This package is for $system, and this computer is $here. Take the other file from your download page."
    said=$("$from/hades" --version 2>&1) || stop "Hades does not start on this system:
$said
It needs a system from 2024 or newer, with glibc 2.39. Install what is named above, then run this again."
}

copy_program() {
    mkdir -p "$apps" "$bin"
    if [ -e "$bin/hades" ] || [ -L "$bin/hades" ]; then our_link || stop "$bin/hades is there already and does not belong to Hades. Move it away, then run this again."; fi
    if [ "$from" != "$apps/$version" ]; then
        rm -rf "$apps/.new"
        cp -R "$from" "$apps/.new"
        rm -rf "${apps:?}/$version"
        mv "$apps/.new" "$apps/$version"
    fi
    # A new link takes the old one's name in one step, so there is a Hades at every moment.
    ln -sfn "$apps/$version/hades" "$bin/.hades-new"
    mv -f "$bin/.hades-new" "$bin/hades"
}

write_menu() {
    mkdir -p "$(dirname "$menu")" "$(dirname "$icon")"
    cp "$from/hades.png" "$icon"
    # The menu wants the whole path, between quotes, with these four signs marked.
    quoted=$(printf '%s' "$bin/hades" | sed 's/[\\"`$]/\\\\&/g; s/%/%%/g')
    while IFS= read -r line; do
        if [ "$line" = Exec=PROGRAM ]; then printf 'Exec="%s"\n' "$quoted"; else printf '%s\n' "$line"; fi
    done < "$from/hades.desktop" > "$menu.new"
    mv -f "$menu.new" "$menu"
}

say_missing() {
    missing=
    for one in git:git bwrap:bubblewrap pasta:passt secret-tool:libsecret; do
        command -v "${one%%:*}" >/dev/null 2>&1 || missing="$missing ${one#*:}"
    done
    [ -n "$missing" ] || return 0
    echo
    echo "Hades also needs:$missing"
    if command -v pacman >/dev/null 2>&1; then
        echo "Install it with: sudo pacman -S$missing"
    elif command -v apt-get >/dev/null 2>&1; then
        echo "Install it with: sudo apt install$(printf '%s' "$missing" | sed 's/libsecret/libsecret-tools/')"
    elif command -v dnf >/dev/null 2>&1; then
        echo "Install it with: sudo dnf install$missing"
    else
        echo "Install it with your system's packages."
    fi
}

[ -n "${HOME:-}" ] || stop "HOME is not set, so there is no place to install to."
case "${1:-}" in
    remove) remove; exit 0 ;;
    "") ;;
    *) stop "Use: sh install.sh, or: sh install.sh remove" ;;
esac

from=$(cd "$(dirname "$0")" && pwd -P)
version=$(cat "$from/version")
system=$(cat "$from/system")
check_system
copy_program
write_menu
echo "Hades $version is installed. Open it from your menu, or type: hades"
case ":$PATH:" in
    *":$bin:"*) ;;
    *) echo "$bin is not in your PATH yet, so for the short name add this line to your shell's settings: export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac
say_missing
