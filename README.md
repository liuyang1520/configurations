# Description

This repo contains personal configuration files for local development environment.

# Setup

## Clone

```bash
git clone https://github.com/liuyang1520/configurations.git ~/.liuyang1520-configurations
```

## Initialize (recommended)

```bash
source ~/.liuyang1520-configurations/dotfiles/zshrc.local
dotfiles-setup --init
```

`dotfiles-setup --init` will:

- install oh-my-zsh if missing
- install Homebrew if missing
- install required brew dependencies if missing
- build LocalConfigKit on macOS, start it, and register it to open at login
- create/update all configuration symlinks
- ensure `source ~/.zshrc.local` is present before `source $ZSH/oh-my-zsh.sh` in `~/.zshrc`

## LocalConfigKit macOS helper

On macOS 13 or later, `dotfiles-setup --init` builds a Swift background app with
Xcode Command Line Tools. Enable **LocalConfigKit** in **System Settings → Privacy &
Security → Accessibility**. Only the helper needs this permission. Quit Rectangle
if it still uses any of these shortcuts.

### Window shortcuts

| Keys | Action |
| --- | --- |
| ⌥⌘← | Align left and cycle through ½, ⅔, ⅓ of the desktop width |
| ⌥⌘→ | Align right and cycle through ½, ⅔, ⅓ of the desktop width |
| ⌃⌥⌘← | Move to the previous display |
| ⌃⌥⌘→ | Move to the next display |
| ⌥⌘C | Center on the current display and keep the current size |
| ⌥⌘F | Fill the usable desktop without entering full-screen mode |
| ⇧⌥⌘F | Center at 82% width and full usable height |

These shortcuts take precedence over app shortcuts such as browser tab switching.
Try **Option–Command–Left** in a resizable window. Each press advances from the
window's current layout. Switching sides starts at ½. Display moves wrap in
left-to-right order and preserve the percentage of usable width and height
independently. A window using 60% of the width and 75% of the height keeps
those proportions even on a portrait monitor. Display moves do nothing on
a single display. The helper skips full-screen windows.

LocalConfigKit runs without a Dock or menu bar icon. Manage startup under
**System Settings → General → Login Items & Extensions**. Quit it in Activity
Monitor and reopen it with `open ~/Applications/LocalConfigKit.app`.

Edit the bindings in [Shortcuts.swift](dotfiles/localconfigkit/Shortcuts.swift) or the geometry
in [Layout.swift](dotfiles/localconfigkit/Layout.swift). Run
`bash ~/.liuyang1520-configurations/dotfiles/localconfigkit/install.sh` to rebuild just
the helper. Unchanged builds are reused. Plain `dotfiles-setup` leaves the helper alone.

Run `bash tests/localconfigkit.sh` from the repository root to test window layouts,
build reuse, and rollback after a failed launch. The installer tests use a temporary
home directory and leave your running helper untouched.

### If shortcuts open Accessibility settings

After a rebuild, macOS can show LocalConfigKit as enabled while its approval still
refers to the previous executable. Quit LocalConfigKit in Activity Monitor, then
reset only its Accessibility entry and reopen the installed app.

```bash
tccutil reset Accessibility com.liuyang1520.LocalConfigKit
open ~/Applications/LocalConfigKit.app
```

Reopen **Privacy & Security → Accessibility** and enable **LocalConfigKit** again.
If it is missing, use **+** to add `~/Applications/LocalConfigKit.app`.

## Symlink only

```bash
source ~/.liuyang1520-configurations/dotfiles/zshrc.local
dotfiles-setup
```

## Optional auto setup on shell startup

```bash
export DOTFILES_AUTO_SETUP=symlink  # use init|symlink|off
source ~/.zshrc.local
```
