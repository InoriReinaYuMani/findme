import {guestRelay} from './relay.mjs'

const server = guestRelay()
server.listen(Number(process.env.PORT ?? 0), '127.0.0.1', () => {
  process.stdout.write(String(server.address().port))
})
