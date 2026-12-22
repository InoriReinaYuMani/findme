import { timingSafeEqual } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { guestRelay } from './relay.mjs'

const assets = new Map([
  ['/', ['index.html', 'text/html']],
  ['/app.js', ['app.js', 'text/javascript']],
  ['/style.css', ['style.css', 'text/css']]
].map(([route, [name, type]]) => [route, {
  type, bytes: readFileSync(new URL('./web/' + name, import.meta.url))
}]))

export function stagingServer({FINDME_STAGE_KEY: key, FINDME_MODE: mode}) {
  if (mode !== 'staging' || !/^[A-Za-z0-9+/=_-]{32,128}$/.test(key ?? '')) {
    throw new Error('Staging configuration required')
  }
  const expected = Buffer.from(key)
  const server = guestRelay(Date.now, undefined, (req, res) => {
    res.setHeader('Cache-Control', 'no-store')
    res.setHeader('X-Content-Type-Options', 'nosniff')
    res.setHeader('Referrer-Policy', 'no-referrer')
    res.setHeader('X-Robots-Tag', 'noindex, nofollow')
    res.setHeader('Permissions-Policy', 'geolocation=(self)')
    res.setHeader('Content-Security-Policy',
      "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'")
    if (req.method === 'GET' || req.method === 'HEAD') {
      if (req.url === '/healthz') {
        res.writeHead(200, {'Content-Type':'application/json'})
        res.end('{"service":"findme-staging"}')
      } else {
        const file = assets.get(req.url)
        if (file) res.setHeader('Content-Type', file.type + '; charset=utf-8')
        res.writeHead(file ? 200 : 404)
        res.end(file?.bytes)
      }
      return false
    }
    const supplied = Buffer.from(req.headers['x-findme-stage'] ?? '')
    if (supplied.length !== expected.length || !timingSafeEqual(supplied, expected)) {
      res.writeHead(401)
      res.end()
      return false
    }
    return true
  })
  server.requestTimeout = 15000
  server.headersTimeout = 10000
  return server
}
