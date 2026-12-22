import { createServer } from 'node:http'
import { invitations } from './invitations.mjs'
import { randomUUID } from 'node:crypto'

// Single-process test relay. Membership comes exclusively from a trusted issuer.
export function relay(identify, members, now = Date.now, lobby = null, gate = null) {
  const sessions = new Map()
  function prune() {
    lobby?.prune()
    for (const [uid, entry] of sessions) {
      const grant = members.get(uid)
      if (!grant || grant !== entry.grant || grant.until <= now() || entry.until <= now() || entry.deadline <= now()) sessions.delete(uid)
      else if (entry.freshUntil <= now()) delete entry.point
    }
  }
  const timer = setInterval(prune, 1000)
  timer.unref()
  const server = createServer(async (req, res) => {
    if (gate && !gate(req, res)) return
    const send = (status, data = {}) => {
      res.writeHead(status, {'Content-Type':'application/json', 'Cache-Control':'no-store'})
      res.end(JSON.stringify(data))
    }
    try {
      if (req.method !== 'POST' || req.headers['content-type'] !== 'application/json') return send(400)
      const auth = /^Bearer (\S+)$/.exec(req.headers.authorization || '')
      if (!auth) return send(401)
      let body = ''
      for await (const chunk of req) {
        body += chunk
        if (body.length > 2048) return send(413)
      }
      const data = JSON.parse(body)
      const uid = await identify(auth[1])
      if (!uid) return send(401)
      prune()
      if (lobby && req.url === '/lobby') {
        const result = lobby.handle(uid, req.socket.remoteAddress, data)
        prune()
        return send(result.status, result.body)
      }
      const grant = members.get(uid)
      if (!grant || !(grant.until > now())) return send(403)
      const keys = Object.keys(data).sort().join(',')
      if (req.url === '/begin') {
        if (keys !== 'room' || data.room !== grant.room) return send(403)
        const session = randomUUID()
        sessions.set(uid, {grant, session, deadline: now() + 21600000, until: now() + 30000})
        return send(200, {session})
      }
      const entry = sessions.get(uid)
      if (!entry || data.session !== entry.session) return send(403)
      if (req.url === '/publish') {
        const {latitude, longitude} = data
        if (keys !== 'latitude,longitude,session' || !Number.isFinite(latitude) || Math.abs(latitude) > 90 ||
            !Number.isFinite(longitude) || Math.abs(longitude) > 180) return send(400)
        entry.point = {id: grant.id, displayName: grant.name, latitude, longitude}
        entry.freshUntil = now() + 15000
        return send(200)
      }
      if (keys !== 'session') return send(400)
      if (req.url === '/end') {
        sessions.delete(uid)
        return send(200)
      }
      if (req.url === '/snapshot') {
        entry.until = now() + 30000
        return send(200, [...sessions.values()].filter(e => e.grant.room === grant.room && e.point).map(e => e.point))
      }
      return send(404)
    } catch { send(400) }
  })
  server.on('close', () => clearInterval(timer))
  return server
}

// Inject an initialized Firebase Admin Auth instance from the trusted host.
export function firebaseRelay(auth, members) {
  return relay(async token => {
    try { return (await auth.verifyIdToken(token, true)).uid }
    catch { return null }
  }, members)
}

// Staging only. A random bearer capability represents one anonymous app process.
export function guestRelay(now = Date.now, number, gate) {
  const members = new Map()
  return relay(token => /^[a-f0-9]{64}$/.test(token) ? token : null,
    members, now, invitations(members, now, number), gate)
}
