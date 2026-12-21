import {test} from 'node:test'
import assert from 'node:assert/strict'
import {guestRelay} from './relay.mjs'

async function setup(t) {
  let time = 100
  const numbers = [1, 1, 2]
  const server = guestRelay(() => time, () => numbers.shift() ?? 3)
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve))
  t.after(() => server.close())
  async function call(user, body, status = 200, path = 'lobby') {
    const result = await fetch('http://127.0.0.1:' + server.address().port + '/' + path, {
      method: 'POST', headers: {'Content-Type': 'application/json', Authorization: 'Bearer ' + user.repeat(64)},
      body: JSON.stringify(body)
    })
    assert.equal(result.status, status)
    return result.json()
  }
  const host = await call('a', {action:'create', name:'Host'})
  const ticket = (kind, state = host) => state.tickets.find(item => item.kind === kind).value
  const join = (user, value, status) => call(user, {action:'join', value, name:'Guest'}, status)
  return {host, ticket, join, call, advance: minutes => { time += minutes * 60000 }}
}

test('code collisions, pending privacy, approval, expulsion and stop', async t => {
  const {host, ticket, join, call} = await setup(t)
  const next = await call('d', {action:'create', name:'Other'})
  assert.notEqual(ticket('code'), ticket('code', next))
  const pending = await join('b', ticket('code'))
  assert.deepEqual(Object.keys(pending).sort(), ['id','state'])
  const start = {room:host.room}
  await call('b', start, 403, 'begin')
  await call('b', {action:'approve', target:pending.id}, 403)
  await call('a', {action:'approve', target:pending.id})
  const peer = await call('b', start, 200, 'begin')
  const owner = await call('a', start, 200, 'begin')
  await call('b', {...peer, latitude:1, longitude:2}, 200, 'publish')
  assert.equal((await call('a', owner, 200, 'snapshot')).length, 1)
  await call('a', {action:'remove', target:pending.id})
  await call('b', peer, 403, 'snapshot')
  assert.deepEqual(await call('a', owner, 200, 'snapshot'), [])
  await join('b', ticket('qr'), 403)
  await call('a', {action:'leave', target:host.id})
  await call('a', owner, 403, 'snapshot')
})

test('one redemption, revocation, forced review, rotation and closing', async t => {
  const {ticket, join, call} = await setup(t)
  const link = ticket('link', await call('a', {action:'link'}))
  assert.equal((await join('b', link)).state, 'inside')
  await join('c', link, 403)
  const another = ticket('link', await call('a', {action:'link'}))
  await call('a', {action:'revoke', target:another})
  await join('c', another, 403)
  const fresh = ticket('qr', await call('a', {action:'qr'}))
  await join('c', ticket('qr'), 403)
  await call('a', {action:'review', value:true})
  assert.equal((await join('c', fresh)).state, 'waiting')
  const last = ticket('link', await call('a', {action:'link'}))
  assert.equal((await join('d', last)).state, 'waiting')
  await call('a', {action:'close'})
  await join('e', fresh, 403)
  assert.equal((await call('c', {action:'status'})).state, 'outside')
  assert.equal((await call('b', {action:'status'})).state, 'inside')
})

test('server time enforces extension, expiry, throttling and session ceiling', async t => {
  const {host, ticket, join, call, advance} = await setup(t)
  const link = ticket('link', await call('a', {action:'link'}))
  await call('a', {action:'extend', target:ticket('code')})
  advance(15)
  await join('b', ticket('qr'), 403)
  assert.equal((await join('b', ticket('code'))).state, 'waiting')
  advance(15)
  await join('c', ticket('code'), 403)
  assert.equal((await call('b', {action:'status'})).state, 'outside')
  advance(1410)
  await join('c', link, 403)
  for (let count = 0; count < 7; count++) await join('c', 'invalid', 403)
  await join('c', 'invalid', 429)
  const owner = await call('a', {room:host.room}, 200, 'begin')
  advance(360)
  await call('a', owner, 403, 'snapshot')
})
