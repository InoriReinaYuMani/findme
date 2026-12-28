import { randomBytes, randomUUID } from 'node:crypto'

// Pairing codes are independent of bearer credentials. Both people must enter a code.
export function circles(now) {
  const profiles = new Map()
  const codes = new Map()
  const mutual = (a, b) => profiles.get(a)?.links.has(b) && profiles.get(b)?.links.has(a)
  function eligible(host, guest) {
    if (mutual(host, guest)) return true
    for (const middle of profiles.get(host)?.links.keys() ?? []) {
      if (mutual(host, middle) && mutual(middle, guest)) return true
    }
    return false
  }
  function prune() {
    for (const [uid, profile] of profiles) {
      if (profile.until > now()) continue
      profiles.delete(uid)
      codes.delete(profile.code)
      for (const other of profiles.values()) other.links.delete(uid)
    }
  }
  function register(uid) {
    if (profiles.has(uid)) return true
    if (profiles.size >= 2000) return false
    const code = randomBytes(8).toString('hex')
    if (codes.has(code)) return false
    codes.set(code, uid)
    profiles.set(uid, {code, links: new Map(), until: now() + 48 * 3600000})
    return true
  }
  function link(uid, value, name) {
    const profile = profiles.get(uid)
    const friend = codes.get(value)
    if (!profile || !friend || friend === uid || profile.links.size >= 100 ||
        typeof name !== 'string' || !name.trim() || name.length > 64 || /[\p{Cc}\p{Cf}]/u.test(name)) return false
    profile.links.set(friend, name.trim())
    return true
  }
  function contacts(uid) {
    const profile = profiles.get(uid)
    if (!profile) return {}
    return {friendCode: profile.code, friends: Array.from(profile.links, ([other, name]) =>
      ({id: profiles.get(other).code, name, confirmed: mutual(uid, other)}))}
  }
  return {eligible, prune, register, link, contacts, mutual, lookup: code => codes.get(code)}
}

export function teamOf(room, uid) {
  return room.teams.find(team => team.members.has(uid))
}

export function depart(room, uid, blocked = false) {
  const team = teamOf(room, uid)
  if (!team) return
  if (team.leader === uid) room.teams.splice(room.teams.indexOf(team), 1)
  else if (blocked) team.members.delete(uid)
  else team.members.get(uid).checked = false
}

export function editTeam(room, uid, action, target, graph, active) {
  const team = teamOf(room, uid)
  if (action === 'teamStart' && !team) {
    let number = 1
    while (room.teams.some(item => item.number === number)) number++
    room.teams.push({number, leader: uid, members: new Map([[uid, {id: randomUUID(), checked: false}]])})
    return true
  }
  if (!team || team.leader !== uid) return false
  if (action === 'teamEnd') { depart(room, uid); return true }
  if (action === 'teamAdd') {
    const other = graph.lookup(target)
    if (!graph.mutual(uid, other) || team.members.size >= 5 || teamOf(room, other) ||
        room.blocked.has(other) || (room.restricted && !graph.eligible(room.host, other))) return false
    const name = graph.contacts(uid).friends.find(friend => friend.id === target).name
    team.members.set(other, {name, id: randomUUID(), checked: false})
    return true
  }
  for (const [other, row] of team.members) {
    if (row.id !== target) continue
    if (action === 'teamDrop' && uid !== other) return team.members.delete(other)
    const person = active.get(other)
    if (action === 'teamCheck' && person?.room === room && !person.pending) {
      row.checked = !row.checked
      return true
    }
  }
  return false
}

export function teamView(room, uid, active) {
  const pins = {}
  for (const person of room.people) {
    const team = teamOf(room, person.uid)
    if (team && !person.pending) pins[person.id] = team.number
  }
  const team = teamOf(room, uid)
  if (!team) return {pins}
  const leader = team.leader === uid
  const info = {pins, teamNumber: team.number, leader}
  if (leader) {
    info.roster = Array.from(team.members, ([other, row]) => {
      const person = active.get(other)
      const inside = person?.room === room && !person.pending
      return {id: row.id, name: row.name ?? person.name, inside, checked: row.checked}
    })
  }
  return info
}
