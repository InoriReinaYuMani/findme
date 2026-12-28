import { randomBytes, randomInt, randomUUID } from 'node:crypto'

import { circles, depart, editTeam, teamView } from './circles.mjs'

const minute = 60_000
const secret = () => randomBytes(24).toString('hex')
const deny = status => ({status, body: {}})

// All mutations are synchronous, including redemption and grant installation.
export function invitations(grants, now = Date.now, number = () => randomInt(1_000_000)) {
  const graph = circles(now)
  const rooms = new Set()
  const active = new Map()
  const tickets = new Map()
  const limits = new Map()

  function allowed(key, cap) {
    const bucket = limits.get(key) ?? {count: 0, until: now() + minute}
    limits.set(key, bucket)
    return ++bucket.count <= cap
  }

  function invalidate(ticket) {
    tickets.delete(ticket.value)
    ticket.room.tickets.delete(ticket)
  }

  function issue(room, kind) {
    const value = kind === 'code' ? String(number()).padStart(6, '0') : secret()
    if (tickets.has(value)) return null
    const until = Math.min(room.until, now() + (kind === 'link' ? 1440 : 15) * minute)
    const ticket = {room, value, kind, until}
    tickets.set(value, ticket)
    room.tickets.add(ticket)
    return ticket
  }

  function remove(person) {
    depart(person.room, person.uid, person.room.blocked.has(person.uid))
    active.delete(person.uid)
    grants.delete(person.uid)
    person.room.people.delete(person)
  }

  function close(room) {
    room.closed = true
    room.tickets.forEach(invalidate)
    for (const person of room.people) if (person.pending) remove(person)
  }

  function destroy(room) {
    close(room)
    room.people.forEach(remove)
    rooms.delete(room)
  }

  function prune() {
    graph.prune()
    for (const [key, bucket] of limits) if (bucket.until <= now()) limits.delete(key)
    for (const ticket of tickets.values()) if (ticket.until <= now()) invalidate(ticket)
    for (const room of rooms) {
      if (room.until <= now()) destroy(room)
      else for (const person of room.people) if (person.pending && person.until <= now()) remove(person)
    }
  }

  function approve(person) {
    person.pending = false
    const {room, name, id, uid} = person
    grants.set(uid, {room: room.id, name, id, until: room.until})
  }

  function add(room, uid, name, pending) {
    const person = {room, uid, name, pending, id: randomUUID(), until: now() + 15 * minute}
    room.people.add(person)
    active.set(uid, person)
    if (!pending) approve(person)
  }

  function view(uid) {
    const person = active.get(uid)
    if (!person) return {state: 'outside', ...graph.contacts(uid)}
    if (person.pending) return {state: 'waiting', id: person.id}
    const {room, id} = person
    const info = {state: 'inside', room: room.id, id, host: uid === room.host, until: room.until}
    Object.assign(info, graph.contacts(uid), teamView(room, uid, active), {restricted: room.restricted})
    if (info.host) {
      info.closed = room.closed
      info.review = room.review
      info.tickets = Array.from(room.tickets, ({kind, value, until}) => ({kind, value, until}))
      info.people = Array.from(room.people, ({name, id, pending}) => ({name, id, pending}))
    }
    return info
  }

  function handle(uid, peer, {action, target, name, value}) {
    const person = active.get(uid)
    const room = person?.room
    if (action === 'status') return {status: 200, body: view(uid)}
    if (!allowed(uid, 40)) return deny(429)
    if (action === 'register' || action === 'friend') {
      if (person?.pending || !(action === 'register' ? graph.register(uid) : graph.link(uid, value, name))) return deny(403)
    } else if (action === 'create' || action === 'createCircle' || action === 'join') {
      if (person || typeof name !== 'string' || !name.trim() || name.length > 64 ||
          /[\p{Cc}\p{Cf}]/u.test(name)) return deny(400)
      if (!allowed('attempt:' + uid, 8) || !allowed('peer:' + peer, 120)) return deny(429)
      if (action !== 'join') {
        if (rooms.size >= 1000) return deny(429)
        const created = {id: randomUUID(), host: uid, until: now() + 48 * 60 * minute,
          restricted: action === 'createCircle', teams: [], people: new Set(), blocked: new Set(), tickets: new Set(), review: false, closed: false}
        rooms.add(created)
        add(created, uid, name.trim(), false)
        for (let tries = 0; tries < 32; tries++) if (issue(created, 'code')) break
        if (!created.tickets.size) { destroy(created); return deny(503) }
        issue(created, 'qr')
      } else {
        const ticket = tickets.get(value)
        const dest = ticket?.room
        if (!dest || dest.closed || dest.blocked.has(uid) || dest.people.size >= 200) return deny(403)
        if (dest.restricted && !graph.eligible(dest.host, uid)) return deny(403)
        if (ticket.kind === 'link') invalidate(ticket)
        add(dest, uid, name.trim(), dest.review || ticket.kind === 'code')
      }
    } else if (!person || target !== undefined && typeof target !== 'string') {
      return deny(403)
    } else if (action === 'leave' && target === person.id) {
      if (room.host === uid) destroy(room)
      else remove(person)
    } else {
      if (typeof action === "string" && action.startsWith("team")) {
        if (person.pending || !editTeam(room, uid, action, target, graph, active)) return deny(403)
        return {status: 200, body: view(uid)}
      }
      if (room.host !== uid) return deny(403)
      const other = [...room.people].find(entry => entry.id === target && entry.uid !== uid)
      const ticket = [...room.tickets].find(entry => entry.value === target)
      if (action === 'close') close(room)
      else if (room.closed && action !== 'remove') return deny(403)
      else if (action === 'review' && typeof value === 'boolean') room.review = value
      else if (action === 'approve' && other?.pending) {
        if (room.restricted && !graph.eligible(uid, other.uid)) return deny(403)
        approve(other)
      }
      else if (action === 'remove' && other) {
        room.blocked.add(other.uid)
        remove(other)
      } else if (action === 'extend' && ticket?.kind === 'code') {
        ticket.until = Math.min(room.until, ticket.until + 15 * minute)
      } else if (action === 'revoke' && ticket?.kind === 'link') invalidate(ticket)
      else if (action === 'link' && room.tickets.size < 202) issue(room, 'link')
      else if (action === 'qr' || action === 'code') {
        const old = [...room.tickets].find(entry => entry.kind === action)
        let fresh
        for (let tries = 0; !fresh && tries < 32; tries++) fresh = issue(room, action)
        if (!fresh) return deny(503)
        if (old) invalidate(old)
      } else return deny(400)
    }
    return {status: 200, body: view(uid)}
  }
  return {handle, prune}
}
