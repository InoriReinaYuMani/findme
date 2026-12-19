# HTTP sharing prototype

Stacked on #15. Run node --test relay/relay.test.mjs (Node 20+) and swift test on macOS with Node in PATH. The Swift integration test uses two independent HTTP clients and a loopback-only child process with synthetic identities. Never expose fixture.mjs or use it with real data.

The default app uses LocalSharingStore. For staging, inject RemoteSharingStore into RoomViewModel with a trusted HTTPS endpoint and a fresh Firebase ID token provider. A trusted host must initialize Firebase Admin Auth and call firebaseRelay(auth, members) behind TLS. Each members Map entry is keyed by verified UID, with a server-issued room string, UUID id, name and until (epoch milliseconds). Replace entries on grant changes. No self-enrollment. Coordinate the approved room ID with the join service before enabling. Never log request bodies or tokens.

One active session per UID. Snapshot renews a 30-second lease. Points expire after 15 seconds. Stop removes the session when received. Offline stop cannot guarantee immediate removal. In-memory single-process prototype only. No Firestore writes. Before rollout add a trusted invitation issuer, rate limits, durable multi-instance coordination, foreground lifecycle cleanup and real Firebase staging and device tests. No production setup is included.
