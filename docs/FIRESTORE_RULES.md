# Firestore security rules (sketch for go-live)

Apply in Firebase Console → Firestore → Rules when the project is created.
Also enable TTL policies: `presence.expiresAt`, `bleIds.expiresAt`,
`waves.expiresAt` (Firestore → TTL).

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    function signedIn() { return request.auth != null; }
    function isSelf(uid) { return signedIn() && request.auth.uid == uid; }

    // Profiles: readable by signed-in users (discovery stubs), writable by owner.
    match /users/{uid} {
      allow read: if signedIn();
      allow write: if isSelf(uid);
    }

    // Presence: owner writes own doc; signed-in users query nearby cells.
    // Only geohash + modes + expiry are stored — never coordinates.
    match /presence/{uid} {
      allow read: if signedIn();
      allow write: if isSelf(uid);
    }

    // Rotating BLE ids: anyone signed in may resolve; owner registers.
    match /bleIds/{id} {
      allow read: if signedIn();
      allow create: if signedIn() && request.resource.data.uid == request.auth.uid;
      allow update, delete: if false;
    }

    // Waves: sender creates; recipient reads.
    match /waves/{id} {
      allow create: if signedIn()
        && request.resource.data.from == request.auth.uid;
      allow read: if signedIn()
        && (resource.data.from == request.auth.uid
            || resource.data.to == request.auth.uid);
      allow update, delete: if false;
    }

    // Matches + chat: participants only.
    match /matches/{matchId} {
      allow read: if signedIn() && request.auth.uid in resource.data.users;
      allow create: if signedIn() && request.auth.uid in request.resource.data.users;
      allow delete: if signedIn() && request.auth.uid in resource.data.users;
      match /messages/{msgId} {
        allow read: if signedIn()
          && request.auth.uid in get(/databases/$(database)/documents/matches/$(matchId)).data.users;
        allow create: if signedIn()
          && request.resource.data.from == request.auth.uid;
        allow update, delete: if false;
      }
    }

    // Events: readable for join-by-code; organizer creates.
    match /events/{id} {
      allow read: if signedIn();
      allow create: if signedIn()
        && request.resource.data.organizer == request.auth.uid;
      allow update, delete: if signedIn()
        && resource.data.organizer == request.auth.uid;
    }

    // Blocks/reports: write-only for the actor.
    match /blocks/{id} {
      allow create: if signedIn() && request.resource.data.uid == request.auth.uid;
      allow read: if signedIn() && resource.data.uid == request.auth.uid;
      allow update, delete: if false;
    }
    match /reports/{id} {
      allow create: if signedIn()
        && request.resource.data.reporter == request.auth.uid;
      allow read, update, delete: if false;
    }
  }
}
```

Notes:
- Match creation should move to a Cloud Function (server-authoritative,
  §13.3) when the Blaze plan is enabled; the client API does not change.
- Block enforcement in discovery queries is client-filtered at launch;
  server-side exclusion joins the Cloud Functions step.
