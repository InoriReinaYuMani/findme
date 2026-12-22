import { stagingServer } from './staging-server.mjs'

const port = Number(process.env.PORT)
if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('PORT required')
const server = stagingServer(process.env)
server.listen(port, process.env.RENDER === 'true' ? '0.0.0.0' : '127.0.0.1')
process.once('SIGTERM', () => server.close())
