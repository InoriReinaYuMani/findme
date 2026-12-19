# Firebase SDK bootstrap

The app links FirebaseCore, FirebaseAuth and FirebaseFirestore. CI builds without GoogleService-Info.plist. In that case startup skips Firebase configuration. A valid bundled configuration enables SDK initialization only. Keep the plist out of Git.

Room data still uses the in-memory store. This change adds no sign-in, remote writes or location sharing. Verify an unsigned simulator build without the plist and check that launch reaches ContentView without Firebase setup. Live configuration and distribution require separate approval.
