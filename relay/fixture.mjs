import {randomUUID} from 'node:crypto'
import {relay} from './relay.mjs'
const room = process.env.FIXTURE_ROOM
if (!room) throw Error('test room required')
const members = new Map(['alpha','beta'].map(name => [name, {room,name,id:randomUUID(),until:Date.now()+60000}]))
const server = relay(token => token, members)
server.listen(0,'127.0.0.1', () => process.stdout.write(String(server.address().port)))
setTimeout(() => server.close(),60000)
