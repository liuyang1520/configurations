// Each end runs for the lifetime of its child (container run or the agent).
import { spawn } from 'node:child_process'
import { mkdtempSync, rmdirSync, rmSync } from 'node:fs'
import { connect, createServer } from 'node:net'
import { constants } from 'node:os'

const [, , side, ...args] = process.argv
const host = side === 'host'
const port = Number(process.env.SPLASH_PORT)
if (!Number.isInteger(port) || port < 1 || port > 65535) {
  console.error('sandbox: SPLASH_PORT must be a port number from 1 to 65535')
  process.exit(2)
}

const tcp = { host: '127.0.0.1', port }
const mount = '/run/splash.sock'
const dir = host && mkdtempSync('/private/tmp/sandbox-splash-')
const socket = host ? dir + '/splash.sock' : mount
if (host) {
  process.on('exit', () => {
    rmSync(socket, { force: true })
    rmdirSync(dir)
  })
}

// Forward raw bytes so streamed responses, keep-alive and cancellation work.
const server = createServer(client => {
  const upstream = connect(host ? tcp : { path: socket })
  client.on('error', () => upstream.destroy())
  upstream.on('error', err => {
    if (err.code !== 'ECONNRESET' && err.code !== 'EPIPE') console.error(`sandbox: Splash relay: ${err.message}`)
    client.destroy()
  })
  // pipe ends the peer after flushing buffered writes on normal EOF.
  client.pipe(upstream).pipe(client)
})

server.listen(host ? { path: socket } : tcp, () => {
  const child = host
    ? spawn('container', ['run', '--volume', socket + ':' + mount, ...args], { stdio: 'inherit' })
    : spawn('sh', ['/entrypoint.sh', ...args], { stdio: 'inherit' })
  for (const signal of ['SIGINT', 'SIGTERM', 'SIGHUP']) {
    process.on(signal, () => child.kill(signal))
  }
  child.on('exit', (code, signal) => process.exit(code ?? 128 + constants.signals[signal]))
})
