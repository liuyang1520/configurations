#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

app="$HOME/Applications/LocalConfigKit.app"
identifier="com.liuyang1520.LocalConfigKit"
if [[ -e "$app" ]]; then
    installed_id=$(/usr/bin/plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")
    if [[ "$installed_id" != "$identifier" ]]; then
        echo "Refusing to replace an unrelated app at $app" >&2
        exit 1
    fi
fi

# Keep an unchanged ad-hoc signature and its Accessibility grant across setup runs.
arch=$(uname -m)
build=$( { echo "$arch"; cat Info.plist *.swift LocalConfigKit.icns; } | /usr/bin/shasum -a 256)
stamp="Contents/Resources/build-id"
if [[ -f "$app/$stamp" && "$(cat "$app/$stamp")" == "$build" ]] &&
    /usr/bin/codesign --verify "$app" 2>/dev/null; then
    /usr/bin/open -gj "$app"
    exit 0
fi

mkdir -p "$HOME/Applications"
stage=$(mktemp -d "$HOME/Applications/.LocalConfigKit.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
new="$stage/LocalConfigKit.app"
mkdir -p "$new/Contents/MacOS" "$new/Contents/Resources"
cp Info.plist "$new/Contents/"
cp LocalConfigKit.icns "$new/Contents/Resources/"
echo "$build" > "$new/$stamp"
/usr/bin/xcrun swiftc -O -target "$arch-apple-macos13.0" *.swift \
    -o "$new/Contents/MacOS/LocalConfigKit"
/usr/bin/codesign --force --sign - "$new"
/usr/bin/codesign --verify --strict "$new"

if [[ -d "$app" ]]; then
    # Stop only the existing helper at this path, after the replacement builds.
    for pid in $(/usr/bin/pgrep -x -u "$UID" LocalConfigKit || true); do
        [[ "$(/bin/ps -p "$pid" -o comm=)" == "$app/Contents/MacOS/LocalConfigKit" ]] || continue
        kill -TERM "$pid"
        for ((i = 0; i < 50; i++)); do
            kill -0 "$pid" 2>/dev/null || break
            sleep 0.1
        done
        if kill -0 "$pid" 2>/dev/null; then
            echo "Quit LocalConfigKit and retry setup." >&2
            exit 1
        fi
    done
    mv "$app" "$stage/previous.app"
fi
if ! mv "$new" "$app"; then
    if [[ -d "$stage/previous.app" ]]; then mv "$stage/previous.app" "$app"; fi
    exit 1
fi
/usr/bin/open -gj "$app" --args --install
echo "[dotfiles] Enable LocalConfigKit in System Settings → Privacy & Security → Accessibility."
