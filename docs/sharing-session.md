# Position sharing (local demo)

Joining never starts Core Location. Start requests permission. Stop, leave and permission loss clear the map and invalidate pending responses. Each start uses a new manager and ignores cached measurements from before authorization. LocalSharingStore holds only the latest point per session. Two clients in tests share one actor. Separate installations cannot communicate.

SharingStore is a transport contract, not authorization. Before enabling a network implementation require authenticated membership, server-bound identity and expiry, revocation independent of pending writes, retries and offline stop status. Never use the room ID alone for access. No Firebase configuration or rules changed.

Manual checks: join with permission already granted and verify no marker until Start. Stop while permission is pending, then grant it and verify no restart. Leave and rejoin, checking that the previous point is absent.
