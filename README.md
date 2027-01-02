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

## Local coding agents

The launcher requires [Apple Container](https://github.com/apple/container)
and Node.js on your Mac. Start [Splash](https://github.com/incoai/splash)
with an installed model. Its default address is `127.0.0.1:8000`, so you
can start it before any containers are running.

```bash
splash serve --model unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL
```

Each Pi or Codex session forwards its own loopback port to the same port
on your Mac through a temporary Unix socket. The launcher mounts the socket
only in that container and removes it when the session ends. Any process in
that session can use the forwarded port. No DNS or firewall changes are needed.

Run these commands from the project you want the agent to edit.

```bash
sandbox pi -p "Explain this project"
sandbox codex exec "Review the current diff"
sandbox --mcp pi -p "Find the latest Node.js LTS release and cite the source"
sandbox --mcp codex exec "Check the latest Python release on python.org"
```

Put `--mcp` **before** `pi` or `codex` to load [sandbox/mcp.json](sandbox/mcp.json)
into the agent's global configuration for that container only. Arguments after
the agent name pass through unchanged. For example, `sandbox codex --search`
requests Codex's native search, which Splash cannot run.

The preset includes [Exa](https://exa.ai/mcp) for web search and page fetching.
Exa receives the queries and URLs sent to its tools. Keyless access is rate-limited.
Pi exposes Exa directly. Codex disables native search when using the preset.

To add another server, add a named entry under `mcpServers`. Changes apply on
the next `--mcp` launch without rebuilding the image. Both agents support HTTP
servers (`url`, optional `headers`) and local commands (`command`, optional
`args`, `env`, `cwd`). Commands run inside the container. Use `enabled: false`
to disable an entry or `"exposure": "direct"` to expose its tools directly in Pi.
Keep secrets out of this tracked file.

`sandbox` uses the first model from Splash on port 8000. If you start Splash with `--port 8001`, set
`export SPLASH_PORT=8001` in the agent terminal.

The first run builds `local-llm-sandbox` locally from [sandbox/Containerfile](sandbox/Containerfile).
It includes Pi, Codex, Node.js 26, Python 3 with pip and venv, Git, ripgrep, and fd.
Normal launches reuse the cached image until the Containerfile, entrypoint,
or relay changes. Run `sandbox update` to rebuild without the build cache and install
both agents from npm's `latest` tags. After a successful build, update removes
stopped sandbox containers and unused older sandbox images. Existing sessions
keep their versions.
Check the versions for new sessions with `sandbox pi --version` and
`sandbox codex --version`.

Run `sandbox shell` for a fresh Bash shell without Splash. To open a second
shell in a running Pi, Codex, or Bash container, run `sandbox attach` from the
same project directory in another terminal. Attach requires `jq` on the Mac.
If several containers share the directory, choose one with
`sandbox attach <container-id>`. Use `exit` to leave the second shell while
the original session continues.

Cleanup applies across projects. Both update and cleanup require `jq`.

- `sandbox cleanup` removes stopped sandbox containers and all unused sandbox
  images, including the current image if idle. The next launch rebuilds it.
- `sandbox cleanup --all` also force-removes running sandbox sessions. This
  discards container-only files and interrupts any commands in progress.

Both commands leave mounted project files, shared Node images, and BuildKit alone.

Each new session gets a fresh container with **write access to the current directory**
at `/workspace`. Edits persist on your Mac. By default, sessions and credentials stay inside the
disposable container. Codex relies on container isolation instead of its nested
Linux sandbox. The container has network access.

`sandbox pi` generates `~/.pi/agent/models.json` and `settings.json` inside the
container from Splash's model list. It leaves your Mac's `~/.pi` alone. To keep
[Pi project settings](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/configuration.md)
across runs, use `.pi/settings.json` in the directory where you launch `sandbox`.
Once you trust the project, those settings override the generated defaults.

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
