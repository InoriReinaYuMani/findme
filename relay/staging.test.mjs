import test from 'node:test'
import assert from 'node:assert/strict'
import {randomBytes} from 'node:crypto'
import {stagingServer} from './staging-server.mjs'

test('staging fails closed, separates public health from authenticated APIs', async t => {
  const key = randomBytes(32).toString('base64')
  assert.throws(() => stagingServer({FINDME_STAGE_KEY:key}))
  assert.throws(() => stagingServer({FINDME_MODE:'staging'}))
  const server = stagingServer({FINDME_MODE:'staging', FINDME_STAGE_KEY:key})
  await new Promise(resolve => server.listen(0,'127.0.0.1',resolve))
  t.after(() => server.close())
  const url = 'http://127.0.0.1:' + server.address().port
  for (const path of ['/','/app.js','/style.css','/healthz']) {
    const response = await fetch(url + path)
    assert.equal(response.status,200)
    assert.equal(response.headers.get('cache-control'),'no-store')
    assert.ok(!(await response.text()).includes(key))
  }
  const headers = {'Content-Type':'application/json',Authorization:'Bearer ' + randomBytes(32).toString('hex')}
  const request = {method:'POST',headers,body:JSON.stringify({action:'create',name:'Host'})}
  for (const path of ['/lobby','/begin','/snapshot','/publish','/end']) {
    assert.equal((await fetch(url + path,request)).status,401)
  }
  headers['X-FindMe-Stage'] = randomBytes(32).toString('base64')
  assert.equal((await fetch(url + '/lobby',request)).status,401)
  headers['X-FindMe-Stage'] = key
  assert.equal((await fetch(url + '/lobby',request)).status,200)
})
