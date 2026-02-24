import os
from typing import Dict, Any, List, Tuple

import httpx
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from google.cloud import firestore


app = FastAPI(title="Fantasy Cricket Scoring Worker")


# Firestore client will use the service account provided to Cloud Run
db = firestore.Client()


SCORING_RULES = {
    "run": 1,
    "boundary": 1,
    "six": 2,
    "wicket": 25,
    "catch": 8,
    "captain_multiplier": 2.0,
    "vice_captain_multiplier": 1.5,
}


class RunScoringRequest(BaseModel):
    match_id: str


async def fetch_live_scores(match_id: str) -> Dict[str, Any]:
    """
    Fetch live scores from a third-party API.

    This is intentionally generic – configure your provider via env vars:
    - LIVE_SCORE_API_URL
    - LIVE_SCORE_API_KEY

    Expected response shape (example / adaptable):
    {
      "match_id": "...",
      "players": {
        "<player_id>": {
          "runs": 0,
          "fours": 0,
          "sixes": 0,
          "wickets": 0,
          "catches": 0
        },
        ...
      }
    }
    """
    base_url = os.environ.get("LIVE_SCORE_API_URL")
    api_key = os.environ.get("LIVE_SCORE_API_KEY")

    if not base_url or not api_key:
        raise RuntimeError("LIVE_SCORE_API_URL and LIVE_SCORE_API_KEY must be set")

    params = {"match_id": match_id, "apikey": api_key}

    async with httpx.AsyncClient(timeout=10) as client:
        resp = await client.get(base_url, params=params)
        if resp.status_code != 200:
            raise HTTPException(
                status_code=502,
                detail=f"Failed to fetch live scores: {resp.status_code} {resp.text}",
            )
        data = resp.json()

    if "players" not in data:
        raise HTTPException(status_code=500, detail="Live score payload missing 'players'")

    return data


def calculate_fantasy_points_for_player(stats: Dict[str, Any]) -> Tuple[float, Dict[str, float]]:
    """Apply fantasy scoring rules to a single player's raw stats."""
    runs = stats.get("runs", 0)
    fours = stats.get("fours", 0)
    sixes = stats.get("sixes", 0)
    wickets = stats.get("wickets", 0)
    catches = stats.get("catches", 0)

    breakdown = {
        "runs": runs * SCORING_RULES["run"],
        "boundaries": fours * SCORING_RULES["boundary"],
        "sixes": sixes * SCORING_RULES["six"],
        "wickets": wickets * SCORING_RULES["wicket"],
        "catches": catches * SCORING_RULES["catch"],
    }
    total = sum(breakdown.values())
    return float(total), breakdown


def generate_ai_insights_for_player(points: float, stats: Dict[str, Any]) -> Dict[str, Any]:
    """
    Simple heuristic-based AI insights placeholder.
    Replace with a real ML model hosted in GCS if desired.
    """
    runs = stats.get("runs", 0)
    wickets = stats.get("wickets", 0)

    form_index = min(1.0, (runs / 50.0) + (wickets * 0.2))
    predicted_points = points * (1.0 + form_index * 0.3)
    captain_probability = min(1.0, 0.3 + form_index * 0.5)
    venue_advantage = 0.1 if stats.get("is_home", False) else 0.0
    risk_score = max(0.0, 1.0 - form_index)

    return {
        "predicted_points": predicted_points,
        "form_index": form_index,
        "captain_probability": captain_probability,
        "venue_advantage": venue_advantage,
        "risk_score": risk_score,
    }


def get_match_teams(match_id: str) -> List[Dict[str, Any]]:
    """Fetch all fantasy teams participating in a given match."""
    teams_ref = (
        db.collection("teams")
        .where("match_id", "==", match_id)
        .stream()
    )
    return [t.to_dict() | {"_id": t.id} for t in teams_ref]


def update_player_points_collection(
    match_id: str,
    live_players: Dict[str, Any],
) -> Dict[str, float]:
    """
    Upsert `player_points` and `ai_insights` for all players we have live stats for.

    Returns a map of player_id → fantasy_points.
    """
    batch = db.batch()
    player_points_map: Dict[str, float] = {}

    for player_id, stats in live_players.items():
        points, breakdown = calculate_fantasy_points_for_player(stats)
        player_points_map[player_id] = points

        player_doc = (
            db.collection("player_points")
            .document(f"{match_id}_{player_id}")
        )
        batch.set(
            player_doc,
            {
                "player_id": player_id,
                "match_id": match_id,
                "fantasy_points": points,
                "breakdown": breakdown,
            },
            merge=True,
        )

        insights = generate_ai_insights_for_player(points, stats)
        ai_doc = (
            db.collection("ai_insights")
            .document(f"{match_id}_{player_id}")
        )
        batch.set(
            ai_doc,
            {
                "player_id": player_id,
                "match_id": match_id,
                **insights,
            },
            merge=True,
        )

    batch.commit()
    return player_points_map


def update_leaderboard_and_teams(
    match_id: str,
    teams: List[Dict[str, Any]],
    player_points_map: Dict[str, float],
) -> None:
    """Aggregate team totals, apply captain/vice-captain multipliers, and update leaderboard."""
    leaderboard_entries: List[Tuple[str, float]] = []  # (user_id, total_points)
    batch = db.batch()

    for team in teams:
        players: List[str] = team.get("players", [])
        captain = team.get("captain")
        vice_captain = team.get("vice_captain")
        user_id = team.get("user_id")

        base_points = 0.0
        for pid in players:
            base_points += player_points_map.get(pid, 0.0)

        # Apply multipliers
        total_points = base_points
        if captain and captain in player_points_map:
            total_points += player_points_map[captain] * (SCORING_RULES["captain_multiplier"] - 1)
        if vice_captain and vice_captain in player_points_map:
            total_points += player_points_map[vice_captain] * (SCORING_RULES["vice_captain_multiplier"] - 1)

        leaderboard_entries.append((user_id, total_points))

        # Optionally write per-team summary back onto team doc
        team_doc = db.collection("teams").document(team["_id"])
        batch.set(
            team_doc,
            {
                "match_id": match_id,
                "total_points": total_points,
            },
            merge=True,
        )

    # Rank users and write leaderboard collection
    leaderboard_entries.sort(key=lambda x: x[1], reverse=True)

    for rank, (user_id, total_points) in enumerate(leaderboard_entries, start=1):
        lb_doc = (
            db.collection("leaderboard")
            .document(f"{match_id}_{user_id}")
        )
        batch.set(
            lb_doc,
            {
                "user_id": user_id,
                "match_id": match_id,
                "total_points": total_points,
                "rank": rank,
            },
            merge=True,
        )

    batch.commit()


def update_match_status_and_stats(match_id: str, live_data: Dict[str, Any]) -> None:
    """
    Store raw live stats snapshot on the `matches` document.
    """
    match_doc = db.collection("matches").document(match_id)
    match_doc.set(
        {
            "match_id": match_id,
            "status": live_data.get("status", "LIVE"),
            "live_stats": live_data,
        },
        merge=True,
    )


@app.post("/run-scoring")
async def run_scoring(payload: RunScoringRequest):
    """
    Main entry point invoked by GitHub Actions / scheduler.

    1. Fetch live scores
    2. Update player_points + ai_insights
    3. Aggregate team totals
    4. Update leaderboard
    5. Update matches document
    """
    match_id = payload.match_id

    live_data = await fetch_live_scores(match_id)
    live_players = live_data.get("players", {})

    if not isinstance(live_players, dict) or not live_players:
        raise HTTPException(status_code=500, detail="No live player stats found")

    teams = get_match_teams(match_id)
    if not teams:
        # Still allow live stats + player points to be written
        # even if no fantasy teams exist yet.
        player_points_map = update_player_points_collection(match_id, live_players)
        update_match_status_and_stats(match_id, live_data)
        return {
            "status": "ok",
            "message": "Updated player points and match stats, no teams for this match",
        }

    player_points_map = update_player_points_collection(match_id, live_players)
    update_leaderboard_and_teams(match_id, teams, player_points_map)
    update_match_status_and_stats(match_id, live_data)

    return {
        "status": "ok",
        "match_id": match_id,
        "updated_players": len(player_points_map),
        "teams": len(teams),
    }


@app.get("/healthz")
async def health_check():
    return {"status": "healthy"}

