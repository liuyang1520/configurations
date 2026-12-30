#!/bin/bash
# Exercise the real compiler and installer without launching an app or touching login items.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/localconfigkit-tests.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
export HOME="$work/home"
mkdir -p "$HOME"
cp -R dotfiles/localconfigkit "$work/source"

swiftc -warnings-as-errors dotfiles/localconfigkit/Layout.swift tests/LocalConfigKit.swift -o "$work/tests"
"$work/tests"

install_helper() {
    /bin/bash -c '
        function /usr/bin/pgrep() { return 1; }
        function /usr/bin/open() {
            if [[ $* == *--install* ]]; then
                echo install >> "$HOME/launches"
                [[ ${FAIL_LAUNCH:-0} != 1 ]]
            else
                echo reopen >> "$HOME/launches"
            fi
        }
        source "$0"
    ' "$work/source/install.sh"
}

app="$HOME/Applications/LocalConfigKit.app"
install_helper
/usr/bin/codesign --verify --strict "$app"
stamp="$app/Contents/Resources/build-id"
cp "$stamp" "$work/initial"
install_helper
cmp "$stamp" "$work/initial"

# Force a new build, then simulate Launch Services rejecting it.
echo '// test upgrade' >> "$work/source/main.swift"
if FAIL_LAUNCH=1 install_helper; then
    echo "Expected failed launch to fail installation" >&2
    exit 1
fi
printf '%s\n' install reopen install reopen > "$work/expected"
diff -u "$work/expected" "$HOME/launches"
cmp "$stamp" "$work/initial"
/usr/bin/codesign --verify --strict "$app"
echo "Installer tests passed"
