import {test} from 'node:test'
import assert from 'node:assert/strict'
import {invitations} from './invitations.mjs'

function setup() {
  let time = 0
  const lobby = invitations(new Map(), () => time)
  function call(uid, action, fields = {}, status = 200) {
    lobby.prune()
    const result = lobby.handle(uid, 'peer', {action, ...fields})
    assert.equal(result.status, status, action)
    return result.body
  }
  const code = uid => call(uid, 'register').friendCode
  function pair(first, second) {
    const left = code(first)
    const right = code(second)
    call(first, 'friend', {name: second, value: right})
    call(second, 'friend', {name: first, value: left})
  }
  const host = call('host', 'createCircle', {name:'Host'})
  const ticket = kind => host.tickets.find(item => item.kind === kind).value
  const join = (uid, value = ticket('qr'), status) => call(uid, 'join', {name:'same', value}, status)
  return {call, code, pair, ticket, join, advance: ms => { time += ms }}
}

test('mutual links only, two hops from host, no leaking or consuming an invite on refusal', () => {
  const {call, code, pair, ticket, join} = setup()
  const hostCode = code('host')
  code('stranger')
  call('stranger', 'friend', {name:'host', value:hostCode})
  pair('host', 'one')
  pair('one', 'two')
  pair('two', 'three')
  const link = call('host', 'link').tickets.find(item => item.kind === 'link').value
  for (const value of [ticket('code'), ticket('qr'), link]) {
    for (const uid of ['three', 'stranger']) assert.deepEqual(join(uid, value, 403), {})
  }
  assert.equal(join('two', link).state, 'inside')
  const pending = join('one', ticket('code'))
  assert.equal(pending.state, 'waiting')
  call('one', 'teamStart', {}, 403)
  call('host', 'approve', {target:pending.id})
  assert.equal(call('one', 'status').state, 'inside')
})

test('leader pre-registers, checks only admitted members, resets on departure, separate pins', () => {
  const {call, pair, code, join} = setup()
  pair('host','lead')
  join('lead')
  const start = call('lead','teamStart')
  const second = call('host','teamStart')
  assert.notEqual(start.teamNumber, second.teamNumber)
  for (const uid of ['a','b','c','d','e']) {
    pair('lead', uid)
    call('lead','teamAdd',{target:code(uid)}, uid === 'e' ? 403 : 200)
  }
  const before = call('lead','status')
  assert.equal(before.roster.length, 5)
  const target = before.roster[1].id
  assert.equal(before.roster[1].inside, false)
  call('lead','teamCheck',{target},403)
  const guest = join('a')
  assert.equal(guest.roster, undefined)
  assert.equal(guest.pins[guest.id], guest.pins[start.id])
  assert.equal(guest.teamNumber, start.teamNumber)
  call('a','teamStart',{},403)
  call('a','teamCheck',{target},403)
  call('host','teamCheck',{target},403)
  assert.equal(call('lead','teamCheck',{target}).roster[1].checked, true)
  call('a','leave',{target:guest.id})
  assert.equal(call('lead','status').roster[1].checked, false)
  assert.equal(join('a').teamNumber, start.teamNumber)
  call('host','remove',{target:start.id})
  assert.equal(call('a','status').teamNumber, undefined)
})

test('expired friendships are checked again before approval', () => {
  const {call, pair, advance, join, ticket} = setup()
  pair('host','peer')
  advance(48 * 3600000 - 60000)
  // Recreate in a later room before the profiles expire.
  call('host','leave',{target:call('host','status').id})
  const room = call('host','createCircle',{name:'Host'})
  const waiting = join('peer', room.tickets.find(item => item.kind === 'code').value)
  advance(61000)
  call('host','approve',{target:waiting.id},403)
  join('other',ticket('qr'),403)
})
