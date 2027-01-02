#!/bin/sh
set -eu

case ${2:-} in
  -h|--help|-V|--version) exec "$@" ;;
esac

node --input-type=module - "$1" <<'JS'
import { mkdirSync, writeFileSync } from 'node:fs'
import { homedir } from 'node:os'

const { SPLASH_PORT } = process.env
const host = '127.0.0.1'
const baseUrl = `http://${host}:${SPLASH_PORT}/v1`
let models
try {
  const response = await fetch(baseUrl + '/models', { signal: AbortSignal.timeout(5000) })
  if (!response.ok) throw Error(`HTTP ${response.status}`)
  models = (await response.json()).data
  if (!models[0]?.id) throw Error('no model loaded')
} catch (err) {
  console.error(`sandbox: Splash on ${host}:${SPLASH_PORT}: ${err.cause?.message ?? err.message}. Check Splash and SPLASH_PORT.`)
  process.exit(1)
}

const model = models[0].id
const preset = process.env.SANDBOX_MCP === undefined ? null : JSON.parse(process.env.SANDBOX_MCP)
if (preset !== null && (!preset.mcpServers || typeof preset.mcpServers !== 'object' || Array.isArray(preset.mcpServers))) {
  throw Error('sandbox/mcp.json must contain an mcpServers object')
}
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
  if (preset) writeFileSync(dir + '/mcp.json', JSON.stringify(preset))
} else {
  const dir = homedir() + '/.codex'
  mkdirSync(dir, { recursive: true })
  // Splash cannot run native Responses web search. MCP tools run in the client.
  const mcp = []
  if (preset) {
    mcp.push('web_search = "disabled"')
    for (const [name, server] of Object.entries(preset.mcpServers)) {
      mcp.push(`[mcp_servers.${JSON.stringify(name)}]`)
      for (const [key, value] of Object.entries(server)) {
        if (key === 'exposure' || key === 'type') continue // Pi-specific
        if (key === 'headers' || key === 'env') {
          const fields = Object.entries(value).map(([k, v]) => `${JSON.stringify(k)} = ${JSON.stringify(v)}`)
          mcp.push(`${key === 'headers' ? 'http_headers' : 'env'} = { ${fields.join(', ')} }`)
        } else if (['command', 'args', 'cwd', 'url', 'enabled'].includes(key)) {
          mcp.push(`${key} = ${JSON.stringify(value)}`)
        } else {
          throw Error(`sandbox/mcp.json: unsupported Codex setting ${name}.${key}`)
        }
      }
    }
  }
  // Apple Container provides the filesystem isolation for Codex commands.
  writeFileSync(dir + '/config.toml', `model = ${JSON.stringify(model)}
model_provider = "splash"
sandbox_mode = "danger-full-access"
${mcp.length ? mcp.join('\n') + '\n' : ''}[model_providers.splash]
name = "Splash"
base_url = ${JSON.stringify(baseUrl)}
wire_api = "responses"
`)
}
JS

unset SANDBOX_MCP
exec "$@"
