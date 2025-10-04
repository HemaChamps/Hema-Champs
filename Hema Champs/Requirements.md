# Hema Champs — Requirements (Simplified)

- Single active tournament per database file. Tournament metadata (date and name) come from the filename: `YYYY-MM-DD_TournamentName.db`.
- Database: SQLite with two tables:
  - `fencers(name TEXT PRIMARY KEY, elo REAL NOT NULL, matches_played INTEGER NOT NULL DEFAULT 0, penalties INTEGER NOT NULL DEFAULT 0, touches_for INTEGER NOT NULL DEFAULT 0, touches_against INTEGER NOT NULL DEFAULT 0)`
  - `matches(fencer_a TEXT NOT NULL, fencer_b TEXT NOT NULL, score_a INTEGER NOT NULL, score_b INTEGER NOT NULL, penalties_a INTEGER NOT NULL DEFAULT 0, penalties_b INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(fencer_a, fencer_b), FOREIGN KEY(fencer_a) REFERENCES fencers(name) ON DELETE CASCADE, FOREIGN KEY(fencer_b) REFERENCES fencers(name) ON DELETE CASCADE, CHECK(fencer_a <> fencer_b), CHECK(fencer_a < fencer_b))`
- Save on every user input (add fencer, start/finish match).
- Elo:
  - K = 24.
  - Draw counts as 1/3 of a win (0.333…).
- Ranking (sorted by):
  1) Current Elo (highest)
  2) Points (Win=3, Draw=1, Loss=0; highest)
  3) Touch differential (highest)
  4) Penalties (fewest)
  5) Head-to-head: if tied and A beat B in their single confrontation, A ranks higher
- Matchmaking:
  - Buckets are dynamic from current leaderboard: 1 bucket (<10 fencers), 2 buckets (10–15), 3 buckets (>15).
  - Prioritize fencers with lowest matchesPlayed.
  - Prefer cross-bucket pairings; no rematches.
  - Fairness: max matchesPlayed difference is 2.
  - Suggest top 3 pairs among available fencers.
- Registration:
  - All fencers must be registered before pairing suggestions appear or matches can start.
  - Fencer name must be unique (primary key).
  - Elo is a positive integer (stored as REAL). No advanced/novice auto-assignment in this simplified version.
- UI (macOS first):
  - Startup: list DB files in Documents; create or load DB.
  - Registration: add fencers; finalize registration.
  - Main: leaderboard, suggested pairs (Start), ongoing matches (Conclude with signed scores, unsigned penalties), export CSV.
  - Notifications: fairness warnings and “no pairs available”.
- No piste tracking.
