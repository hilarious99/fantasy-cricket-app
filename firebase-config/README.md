## Firebase Configuration

This folder contains configuration files for the Firebase project used by the Fantasy Cricket app.

### Files

- `firebase.json` – basic Firebase CLI configuration pointing to the Firestore rules file.
- `firestore.rules` – security rules for Firestore enforcing:
  - Authenticated access
  - User ownership of `teams` documents
  - Read-only client access to scoring data (`matches`, `player_points`, `leaderboard`, `ai_insights`).

### Setup Steps (one-time)

1. **Create Firebase project**
   - Go to the Firebase console and create a project.

2. **Enable Firestore**
   - Choose "Start in production mode".

3. **Enable Authentication**
   - Turn on Email/Password sign-in.
   - (Optional) Add Google provider for social login.

4. **Deploy Firestore rules**
   - Install Firebase CLI (`npm install -g firebase-tools`).
   - In the repository root (`c:\\Sample`):
     ```bash
     firebase login
     firebase use <your-project-id>
     firebase deploy --only firestore:rules
     ```

5. **Configure the Flutter app**
   - Add the Firebase Android/iOS config files (e.g. `google-services.json`, `GoogleService-Info.plist`) using the standard FlutterFire setup.
   - Ensure the Flutter app calls `Firebase.initializeApp()` before using Auth/Firestore (already wired in `mobile/lib/main.dart`).

