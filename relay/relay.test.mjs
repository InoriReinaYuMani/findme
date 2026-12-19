import test from 'node:test'
import assert from 'node:assert/strict'
import {randomUUID} from 'node:crypto'
import {firebaseRelay, relay} from './relay.mjs'

test('independent HTTP callers, grants, revocation and expiry', async t => {
  let time = 1
  const grants = new Map(['a','b','c'].map(name => [name, {name, id:randomUUID(), room:name==='c'?'other':'one', until:100000}]))
  const server = relay(token => token, grants, () => time)
  await new Promise(resolve => server.listen(0,'127.0.0.1',resolve))
  t.after(() => server.close())
  async function call(user, path, body, status=200) {
    const res = await fetch('http://127.0.0.1:'+server.address().port+'/'+path, {
      method:'POST', headers:{'Content-Type':'application/json', ...(user?{Authorization:'Bearer '+user}:{})},
      body:JSON.stringify(body)
    })
    assert.equal(res.status,status)
    return res.json()
  }
  const room = {room:'one'}
  await call('', 'begin', room, 401)
  await call('unknown','begin',room,403)
  await call('c','begin',room,403)
  const a = await call('a','begin',room)
  const b = await call('b','begin',room)
  const c = await call('c','begin',{room:'other'})
  const point = {...a,latitude:0,longitude:1}
  await call('b','publish',point,403)
  await call('a','publish',{...point,uid:'b'},400)
  await call('a','publish',{...point,latitude:91},400)
  await call('a','publish',point)
  assert.equal((await call('b','snapshot',b))[0].id,grants.get('a').id)
  assert.deepEqual(await call('c','snapshot',c),[])
  await call('c','snapshot',a,403)
  await call('a','end',a)
  await call('a','publish',point,403)
  assert.deepEqual(await call('b','snapshot',b),[])
  const next = await call('a','begin',room)
  await call('a','publish',{...point,...next})
  time += 15000
  assert.deepEqual(await call('b','snapshot',b),[])
  time += 15000
  await call('a','snapshot',next,403)
  grants.delete('b')
  await call('b','snapshot',b,403)
})

test('Firebase adapter checks revocation and rejects invalid tokens', async t => {
  let checked = false
  const server = firebaseRelay({verifyIdToken: async (_, flag) => {checked = flag; throw Error()}},new Map())
  await new Promise(resolve => server.listen(0,'127.0.0.1',resolve))
  t.after(() => server.close())
  const res = await fetch('http://127.0.0.1:'+server.address().port+'/begin',{
    method:'POST',headers:{Authorization:'Bearer invalid','Content-Type':'application/json'},body:'{}'})
  assert.equal(res.status,401)
  assert.equal(checked,true)
})
