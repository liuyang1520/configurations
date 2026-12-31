#!/bin/sh
set -eu

case ${2:-} in
  -h|--help|-V|--version) exec "$@" ;;
esac

node --input-type=module - "$1" <<'JS'
import { lookup } from 'node:dns/promises'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { homedir } from 'node:os'

const { SPLASH_PORT } = process.env
async function splashHost() {
  // Keep existing Apple Container localhost forwarding when configured.
  try {
    return (await lookup('host.container.internal', 4)).address
  } catch (err) {
    if (err.code !== 'ENOTFOUND') throw err
  }

  // Linux reports the IPv4 gateway in little-endian hex on arm64 and x86.
  const routes = readFileSync('/proc/net/route', 'utf8').split('\n')
  for (const line of routes) {
    const [, destination, gateway, flags] = line.split(/\s+/)
    if (destination === '00000000' && (parseInt(flags, 16) & 3) === 3) {
      return Buffer.from(gateway, 'hex').reverse().join('.')
    }
  }
  throw Error('no default IPv4 gateway found')
}

let host = 'host.container.internal'
let baseUrl, models
try {
  host = await splashHost()
  baseUrl = `http://${host}:${Number(SPLASH_PORT)}/v1`
  const response = await fetch(baseUrl + '/models', { signal: AbortSignal.timeout(5000) })
  if (!response.ok) throw Error(`HTTP ${response.status}`)
  models = (await response.json()).data
  if (!models[0]?.id) throw Error('no model loaded')
} catch (err) {
  console.error(`sandbox: Splash on ${host}:${SPLASH_PORT}: ${err.cause?.message ?? err.message}. Check Splash and SPLASH_PORT.`)
  process.exit(1)
}

const model = models[0].id
if (process.argv[2] === 'pi') {
  const dir = homedir() + '/.pi/agent'
  mkdirSync(dir, { recursive: true })
  const piModels = models.map(({ id, context_length, max_model_len, input_modalities, vision, reasoning }) => {
    const images = input_modalities?.includes('image') ?? vision
    const model = {
      id,
      contextWindow: context_length ?? max_model_len,
      input: images ? ['text', 'image'] : ['text'],
      reasoning: reasoning?.thinks === true,
    }
    if (model.reasoning) {
      model.thinkingLevelMap = {
        off: reasoning.off === false ? null : 'none',
        ...Object.fromEntries((reasoning.efforts ?? []).map(level => [level, level])),
      }
    }
    return model
  })
  const splash = { baseUrl, api: 'openai-completions', apiKey: 'splash', models: piModels }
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
