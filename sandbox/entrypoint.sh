#!/bin/sh
set -eu

case ${2:-} in
  -h|--help|-V|--version) exec "$@" ;;
esac

node --input-type=module - "$1" <<'JS'
import { lookup } from 'node:dns/promises'
import { mkdirSync, writeFileSync } from 'node:fs'
import { homedir } from 'node:os'

const { SPLASH_PORT } = process.env
const host = 'host.container.internal'
let baseUrl, models
try {
  // Splash accepts IP addresses by default, but requires an allowlist for DNS names.
  const { address } = await lookup(host, 4)
  baseUrl = `http://${address}:${Number(SPLASH_PORT)}/v1`
  const response = await fetch(baseUrl + '/models', { signal: AbortSignal.timeout(5000) })
  if (!response.ok) throw Error(`HTTP ${response.status}`)
  models = (await response.json()).data.map(({ id }) => ({ id }))
  if (!models[0]?.id) throw Error('no model loaded')
} catch (err) {
  console.error(`sandbox: Splash on ${host}:${SPLASH_PORT}: ${err.cause?.message ?? err.message}. Check Splash and SPLASH_PORT.`)
  process.exit(1)
}

const model = models[0].id
if (process.argv[2] === 'pi') {
  const dir = homedir() + '/.pi/agent'
  mkdirSync(dir, { recursive: true })
  const splash = { baseUrl, api: 'openai-completions', apiKey: 'splash', models }
  writeFileSync(dir + '/models.json', JSON.stringify({ providers: { splash } }))
  writeFileSync(dir + '/settings.json', JSON.stringify({ defaultProvider: 'splash', defaultModel: model }))
} else {
  const dir = homedir() + '/.codex'
  mkdirSync(dir, { recursive: true })
  // Apple Container provides the filesystem isolation for Codex commands.
  writeFileSync(dir + '/config.toml', `model = ${JSON.stringify(model)}
model_provider = "splash"
sandbox_mode = "danger-full-access"
[model_providers.splash]
name = "Splash"
base_url = ${JSON.stringify(baseUrl)}
wire_api = "responses"
`)
}
JS

exec "$@"
