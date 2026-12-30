#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

name=$(/usr/bin/plutil -extract CFBundleExecutable raw Info.plist)
identifier=$(/usr/bin/plutil -extract CFBundleIdentifier raw Info.plist)
icon=$(/usr/bin/plutil -extract CFBundleIconFile raw Info.plist)
app="$HOME/Applications/$name.app"
if [[ -L "$app" ]]; then
    echo "Refusing to replace a symlink at $app" >&2
    exit 1
fi
if [[ -e "$app" ]]; then
    installed_id=$(/usr/bin/plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")
    if [[ "$installed_id" != "$identifier" ]]; then
        echo "Refusing to replace an unrelated app at $app" >&2
        exit 1
    fi
fi

# Keep an unchanged ad-hoc signature and its Accessibility grant across setup runs.
arch=$(uname -m)
sources=(*.swift)
build=$( { echo "$arch"; cat Info.plist "${sources[@]}" "$icon"; } | /usr/bin/shasum -a 256)
stamp="Contents/Resources/build-id"
if [[ -f "$app/$stamp" && "$(cat "$app/$stamp")" == "$build" ]] &&
    /usr/bin/codesign --verify "$app" 2>/dev/null; then
    /usr/bin/open -gj "$app"
    exit 0
fi

mkdir -p "$HOME/Applications"
stage=$(mktemp -d "$HOME/Applications/.$name.XXXXXXXX")
new="$stage/$name.app"
previous="$stage/previous.app"
installed=false
cleanup() {
    local status=$?
    if [[ $status -ne 0 ]]; then
        # Keep the staging directory if either move fails during recovery.
        if [[ $installed == true ]]; then mv "$app" "$new" || return 1; fi
        if [[ -d "$previous" ]]; then
            echo "Installation failed. Restoring $app from $previous" >&2
            mv "$previous" "$app" || return 1
            /usr/bin/open -gj "$app" || echo "Reopen $app manually." >&2
        fi
    fi
    rm -rf "$stage"
}
trap cleanup EXIT

mkdir -p "$new/Contents/MacOS" "$new/Contents/Resources"
cp Info.plist "$new/Contents/"
cp "$icon" "$new/Contents/Resources/"
echo "$build" > "$new/$stamp"
/usr/bin/xcrun swiftc -O -target "$arch-apple-macos13.0" "${sources[@]}" \
    -o "$new/Contents/MacOS/$name"
/usr/bin/codesign --force --sign - "$new"
/usr/bin/codesign --verify --strict "$new"

if [[ -d "$app" ]]; then
    # Stop only the existing helper at this path, after the replacement builds.
    for pid in $(/usr/bin/pgrep -x -u "$UID" "$name" || true); do
        [[ "$(/bin/ps -p "$pid" -o comm=)" == "$app/Contents/MacOS/$name" ]] || continue
        kill -TERM "$pid"
        for ((i = 0; i < 50; i++)); do
            kill -0 "$pid" 2>/dev/null || break
            sleep 0.1
        done
        if kill -0 "$pid" 2>/dev/null; then
            echo "Quit $name and retry setup." >&2
            exit 1
        fi
    done
    mv "$app" "$previous"
fi
mv "$new" "$app"
installed=true
/usr/bin/open -gj "$app" --args --install
echo "[dotfiles] Enable $name in System Settings → Privacy & Security → Accessibility."
