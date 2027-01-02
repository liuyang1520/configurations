#!/usr/bin/env bash
# Exercise the launcher, host relay and entrypoint without Apple Container or Splash.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
cp bin/sandbox "$work/bin/"
cp -R sandbox "$work/"
cd "$work"
export PATH="$work:$PATH" NODE_OPTIONS="--require=$work/splash.cjs"
echo 'global.fetch = async () => Response.json({ data: [{ id: "test" }] })' > "$work/splash.cjs"

cat > "$work/container" <<'SH'
#!/usr/bin/env bash
set -eu
[[ $1 == run ]] || exit 0
while [[ $1 != local-llm-sandbox:* ]]; do
  if [[ $1 == --env ]]; then shift; export "$1"; fi
  shift
done
shift
exec sh sandbox/entrypoint.sh "$@"
SH
cat > "$work/pi" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$@"
SH
cp "$work/pi" "$work/codex"
chmod +x "$work"/{container,pi,codex}

export HOME="$work/plain"
[[ $(bin/sandbox pi --mcp 'two words') == $'--mcp\ntwo words' ]] || exit 1
[[ ! -e $HOME/.pi/agent/mcp.json ]] || exit 1
[[ $(bin/sandbox codex --search) == --search ]] || exit 1
if grep -Eq 'web_search|mcp_servers' "$HOME/.codex/config.toml"; then exit 1; fi

# Add servers to a private copy to exercise the shared preset beyond Exa.
node --input-type=module <<'JS'
import { readFileSync, writeFileSync } from 'node:fs'
const file = 'sandbox/mcp.json'
const config = JSON.parse(readFileSync(file))
config.mcpServers.docs = { url: 'https://example.org/mcp', headers: { 'X-Mode': 'test' } }
config.mcpServers.local = { command: 'node', args: ['a b.js'], env: { MODE: 'test' } }
writeFileSync(file, JSON.stringify(config, null, 2))
JS
export HOME="$work/mcp"
[[ $(bin/sandbox --mcp pi -p 'two words') == $'-p\ntwo words' ]] || exit 1
node -e 'require("node:assert/strict").deepEqual(
  require(process.env.HOME + "/.pi/agent/mcp.json"), require("./sandbox/mcp.json"))'
[[ $(bin/sandbox --mcp codex exec --search) == $'exec\n--search' ]] || exit 1
grep -Fx 'web_search = "disabled"' "$HOME/.codex/config.toml"
grep -Fx '[mcp_servers."docs"]' "$HOME/.codex/config.toml"
grep -Fx 'http_headers = { "X-Mode" = "test" }' "$HOME/.codex/config.toml"
grep -Fx '[mcp_servers."local"]' "$HOME/.codex/config.toml"
grep -Fx 'args = ["a b.js"]' "$HOME/.codex/config.toml"
grep -Fx 'env = { "MODE" = "test" }' "$HOME/.codex/config.toml"
grep -Fx '[mcp_servers."exa"]' "$HOME/.codex/config.toml"
grep -Fx 'url = "https://mcp.exa.ai/mcp"' "$HOME/.codex/config.toml"

for arg in shell cleanup attach update --search --mcp ''; do
  status=0
  bin/sandbox --mcp ${arg:+"$arg"} 2>/dev/null || status=$?
  [[ $status == 2 ]] || exit 1
done
