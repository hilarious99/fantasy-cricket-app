# Fantasy Cricket App

This repository implements the architecture described in `Fantasy_Cricket_App_README.md`:

- **Mobile app** – Flutter (`/mobile`)
- **Compute worker** – Cloud Run Python service (`/cloud-run-worker`)
- **Scheduler** – GitHub Actions cron workflow (`/.github/workflows/score-cron.yml`)
- **Backend services** – Firestore, Firebase Authentication
- **Config** – Firebase rules and config files (`/firebase-config`)

---

## Repository Layout

- `mobile/` – Flutter app (UI, Firebase Auth, Firestore listeners)
  - `pubspec.yaml` – Flutter dependencies
  - `lib/main.dart` – main application entry point and screens
- `cloud-run-worker/` – Cloud Run scoring worker
  - `main.py` – FastAPI app that:
    - Fetches live scores from a third-party API
    - Calculates fantasy points
    - Applies captain/vice-captain multipliers
    - Updates `player_points`, `leaderboard`, `matches`, `ai_insights`
  - `requirements.txt` – Python dependencies
  - `Dockerfile` – container definition for Cloud Run
- `.github/workflows/score-cron.yml` – GitHub Actions workflow running every 3 minutes (and manually via `workflow_dispatch`) to trigger the Cloud Run worker.
- `firebase-config/`
  - `firestore.rules` – Firestore security rules
  - `firebase.json` – Firebase CLI configuration

Refer to `Fantasy_Cricket_App_README.md` for the detailed data model and architecture diagram.

---

## High-Level Setup Steps

1. **Firebase**
   - Create a Firebase project.
   - Enable Firestore and Authentication (Email/Password; Google optional).
   - Deploy the Firestore rules from `firebase-config/firestore.rules`.

2. **Flutter Mobile App (`mobile/`)**
   - Run `flutter pub get` inside `mobile/`.
   - Configure Firebase for Android/iOS using the standard FlutterFire flow (add `google-services.json`, `GoogleService-Info.plist`, etc.).
   - Run the app with `flutter run`.

3. **Cloud Run Worker (`cloud-run-worker/`)**
   - Build and deploy the Docker image to Cloud Run (Python 3.12, port `8080`).
   - Provide environment variables:
     - `LIVE_SCORE_API_URL`
     - `LIVE_SCORE_API_KEY`
   - Ensure the service account used by Cloud Run has Firestore access.

4. **GitHub Actions Scheduler**
   - In your GitHub repository settings, configure secrets:
     - `CLOUD_RUN_URL` – base URL of the deployed Cloud Run service.
     - `API_AUTH_TOKEN` – optional bearer token if you protect the endpoint.
   - (Optional) Configure repository variable:
     - `DEFAULT_MATCH_ID` – match ID to score by default.

Once wired, the flow matches the documentation: users create teams in the mobile app, GitHub Actions periodically triggers the Cloud Run worker, scores are computed and written to Firestore, and the app updates in realtime via Firestore listeners.

