const el = id => document.getElementById(id)
const token = Array.from(crypto.getRandomValues(new Uint8Array(32)), n => n.toString(16).padStart(2,'0')).join('')
let state = {state:'outside'}
let live = null
let pending = false
const show = (id, visible) => { el(id).hidden = !visible }
const say = text => { el('message').textContent = text }

async function post(path, data) {
  const result = await fetch('/' + path, {
    method:'POST', redirect:'error', credentials:'omit', cache:'no-store',
    headers:{'Content-Type':'application/json', Authorization:'Bearer ' + token,
      'X-FindMe-Stage':el('key').value.trim()},
    body:JSON.stringify(data), signal:AbortSignal.timeout(10000)
  })
  if (!result.ok) throw new Error('request failed')
  return result.json()
}

function row(parent, text, actions = []) {
  const line = document.createElement('div')
  line.className = 'row'
  const label = document.createElement('span')
  label.textContent = text
  line.append(label)
  for (const [title, action] of actions) {
    const button = document.createElement('button')
    button.textContent = title
    button.onclick = action
    line.append(button)
  }
  el(parent).append(line)
}

function render(next) {
  if (next.room !== state.room) stop()
  state = next
  show('entry', next.state === 'outside')
  show('waiting', next.state === 'waiting')
  show('host', next.host)
  show('room', next.state === 'inside')
  show('exit', next.state !== 'outside')
  el('exit').textContent = next.host ? '全員のルームを終了' : '退出'
  el('check').textContent = next.id?.slice(0,8) ?? ''
  el('requests').replaceChildren()
  el('code').textContent = ''
  el('expires').textContent = ''
  if (!next.host) return
  const code = next.tickets.find(t => t.kind === 'code')
  el('code').textContent = code?.value ?? '期限切れ'
  el('expires').textContent = code ? new Date(code.until).toLocaleTimeString('ja-JP') + ' まで' : ''
  for (const person of next.people) {
    if (person.id === next.id) continue
    const remove = () => lobby('remove',{target:person.id})
    const approve = () => lobby('approve',{target:person.id})
    row('requests', person.name + ' · ' + person.id.slice(0,8),
      person.pending ? [['承認',approve],['拒否',remove]] : [['退出させる',remove]])
  }
}

async function lobby(action, args = {}) {
  if (pending) return
  pending = true
  try {
    const next = await post('lobby',{action,...args})
    if (action !== 'status') say('')
    if (action === 'status' && next.state === 'outside') say('ルームまたは申請が終了しました。')
    if (next.state !== 'outside') el('number').value = ''
    render(next)
  } catch {
    stop()
    say('接続できません。検証用キー、番号、通信状態を確認してください。')
  } finally { pending = false }
}

for (const action of ['join','create']) el(action).onclick = () => {
  const name = el('name').value.trim()
  const value = el('number').value.trim()
  if (!name || !el('key').value.trim()) return say('検証用キーと名前を入力してください。')
  if (action === 'join' && !/^\d{6}$/.test(value)) return say('6桁の参加番号を入力してください。')
  lobby(action,{name,value})
}
el('renew').onclick = () => lobby('code')
el('exit').onclick = () => {
  if (state.host && !confirm('全員の共有を終了しますか？')) return
  stop()
  lobby('leave',{target:state.id})
}
setInterval(() => {
  if (state.id && !document.hidden) lobby('status')
},5000)

function stop() {
  const old = live
  live = null
  clearTimeout(old?.timer)
  if (old?.watch != null) navigator.geolocation.clearWatch(old.watch)
  if (old?.session) post('end',{session:old.session}).catch(() => {})
  el('points').replaceChildren()
  show('choices',true)
  show('stop',false)
  el('status').textContent = '共有はオフです'
}

function fail(run) {
  if (live !== run) return
  stop()
  say('共有を停止しました。位置情報の許可や通信状態を確認してください。')
}

async function tick(run) {
  if (live !== run) return
  try {
    const {session,point} = run
    if (point && Date.now() - point.time < 15000) {
      await post('publish',{session,latitude:point.latitude,longitude:point.longitude})
    }
    if (live !== run) return
    const points = await post('snapshot',{session})
    if (live !== run) return
    el('points').replaceChildren()
    for (const p of points) row('points', p.displayName + ' ｜ ' + p.latitude.toFixed(5) + ', ' + p.longitude.toFixed(5))
    run.timer = setTimeout(() => tick(run),5000)
  } catch { fail(run) }
}

async function start(mock) {
  if (live || document.hidden || !state.room) return
  if (!mock && !confirm('現在地をこのルームの参加者全員に共有しますか？')) return
  const run = {}
  live = run
  say('')
  show('choices',false)
  show('stop',true)
  el('status').textContent = mock ? '模擬位置を共有中' : '位置情報の許可を確認中'
  try {
    if (mock) {
      run.point = {latitude:0, longitude:state.host ? 1 : 2, time:Infinity}
    } else {
      run.watch = navigator.geolocation.watchPosition(pos => {
        if (live !== run) return
        run.point = {latitude:pos.coords.latitude,longitude:pos.coords.longitude,time:pos.timestamp}
        el('status').textContent = '現在地を共有中'
      }, () => fail(run), {timeout:15000, maximumAge:0})
    }
    const {session} = await post('begin',{room:state.room})
    if (live !== run) return await post('end',{session})
    run.session = session
    tick(run)
  } catch { fail(run) }
}
el('simulate').onclick = () => start(true)
el('real').onclick = () => start(false)
el('stop').onclick = stop
document.addEventListener('visibilitychange', () => { if (document.hidden) stop() })
window.addEventListener('pagehide',stop)
