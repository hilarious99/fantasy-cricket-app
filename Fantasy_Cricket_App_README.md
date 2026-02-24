
# Fantasy Cricket App — Cloud‑Run Compute Architecture

## Overview
This project implements a small-scale fantasy cricket mobile application (≤10 users) using fully managed, free-tier cloud services.

The system:
- Fetches live cricket scores from a third-party API
- Computes fantasy points server-side
- Generates optional AI insights
- Stores results in Firestore
- Syncs updates to the mobile app in realtime

No computation is performed on the mobile device.

---

## Tech Stack

| Component        | Service |
|------------------|---------|
| Compute Worker   | Google Cloud Run |
| Scheduler        | GitHub Actions |
| Database         | Firestore |
| Authentication   | Firebase Authentication |
| Storage          | Google Drive / GCS |
| Mobile App       | Flutter |

---

## High-Level Architecture

Mobile App → Firebase Auth → Firestore → Cloud Run Worker → Live Score API → Firestore → Realtime Mobile Sync

---

## System Responsibilities

### Mobile App (Flutter)
- User login/signup
- Team creation
- View live points
- Leaderboard display
- AI insights display
- Firestore realtime listeners

### Firebase Authentication
- Google / Email login
- Provides UID identity
- Secures app access

### Firestore Database

**Collections**

users
- uid
- name
- email

teams
- team_id
- user_id
- match_id
- players[]
- captain
- vice_captain

matches
- match_id
- status
- live_stats

player_points
- player_id
- match_id
- fantasy_points
- breakdown

leaderboard
- user_id
- match_id
- total_points
- rank

ai_insights
- player_id
- match_id
- predicted_points
- form_index
- captain_probability

---

## Cloud Run Compute Worker

Responsibilities:
- Fetch live scores
- Calculate fantasy points
- Apply multipliers
- Aggregate team totals
- Update leaderboard
- Generate AI insights
- Write results to Firestore

---

## GitHub Actions Scheduler

Runs cron jobs to trigger scoring.

Example:
*/3 * * * *

Flow:
GitHub Cron → Cloud Run API → Scoring Execution

---

## Storage Usage

Google Drive / GCS stores:
- Historical datasets
- ML models
- Feature data
- Logs

---

## Data Flow

1. User creates team → Firestore
2. Cron triggers worker
3. Worker fetches live scores
4. Points calculated
5. Leaderboards updated
6. Insights generated
7. Firestore updated
8. Mobile syncs realtime

---

## Fantasy Scoring Rules (Example)

- Run → +1
- Boundary → +1
- Six → +2
- Wicket → +25
- Catch → +8
- Captain → 2×
- Vice Captain → 1.5×

---

## AI Insights (Optional)

- Performance prediction
- Form index
- Captain recommendation
- Venue advantage
- Risk score

---

## Deployment Steps

1. Create Firebase project
2. Enable Firestore + Auth
3. Deploy Cloud Run worker
4. Add API keys as secrets
5. Configure GitHub cron
6. Connect mobile app

---

## Security

- Firestore rules restrict writes
- API keys stored in secrets
- Client read-only scoring data

---

## Free Tier Usage

- Cloud Run → Free quota
- Firestore → Free reads/writes
- Auth → Free tier
- GitHub Actions → Free minutes

---

## Scalability

Future upgrades:
- Pub/Sub triggers
- Redis caching
- Postgres DB
- Dedicated ML pipelines

---

## Repository Structure

/mobile
/cloud-run-worker
/.github/workflows
/firebase-config
/README.md

---

End of Documentation
