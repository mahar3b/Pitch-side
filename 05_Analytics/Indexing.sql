-- ============================================================================
-- Pitch-side (PL Insights) DWBI Final Project
-- Script: 05_Analytics/Indexing.sql
-- Description: Star-schema B-Tree Indexing & EXPLAIN (ANALYZE, BUFFERS) proof
-- Deliverable: Query Optimisation & Indexing Report Source
-- ============================================================================

SET search_path = project_dw;

-- ----------------------------------------------------------------------------
-- 1. DROP CUSTOM INDEXES (Baseline state before optimization)
-- ----------------------------------------------------------------------------
DROP INDEX IF EXISTS idx_fact_match_team_team_season;
DROP INDEX IF EXISTS idx_fact_match_team_referee;
DROP INDEX IF EXISTS idx_fact_match_team_date;
DROP INDEX IF EXISTS idx_fact_match_team_opponent;
DROP INDEX IF EXISTS idx_fact_snapshot_season_mw;

ANALYZE fact_match_team;
ANALYZE fact_team_matchweek_snapshot;

-- ----------------------------------------------------------------------------
-- 2. BEFORE INDEXING: Baseline Execution Plans (Seq Scans on Fact Tables)
-- ----------------------------------------------------------------------------

-- Benchmark Q1: Single Club & Single Season Match Log
EXPLAIN (ANALYZE, BUFFERS)
SELECT f.match_id, d.full_date, o.team_name AS opponent, f.goals_for, f.goals_against, f.points
FROM fact_match_team f
JOIN dim_date d ON d.date_sk = f.date_sk
JOIN dim_team o ON o.team_sk = f.opponent_team_sk
WHERE f.team_sk = 1 AND f.season_sk = 16
ORDER BY d.full_date;

-- Benchmark Q2: Referee Disciplinary Summary
EXPLAIN (ANALYZE, BUFFERS)
SELECT r.referee_name, COUNT(*) / 2 AS matches, SUM(f.yellow_cards + f.red_cards) AS total_cards
FROM fact_match_team f
JOIN dim_referee r ON r.referee_sk = f.referee_sk
WHERE f.referee_sk = 15
GROUP BY r.referee_name;

-- Benchmark Q3: Festive Fixture Window Filter (December 2025)
EXPLAIN (ANALYZE, BUFFERS)
SELECT f.match_id, t.team_name, f.goals_for, f.points
FROM fact_match_team f
JOIN dim_team t ON t.team_sk = f.team_sk
WHERE f.date_sk BETWEEN 20251201 AND 20251231;

-- ----------------------------------------------------------------------------
-- 3. CREATE INDEXES ON HIGH-SELECTIVITY FOREIGN KEYS & COMPOSITE FILTERS
-- ----------------------------------------------------------------------------
CREATE INDEX idx_fact_match_team_team_season
  ON fact_match_team (team_sk, season_sk);

CREATE INDEX idx_fact_match_team_referee
  ON fact_match_team (referee_sk);

CREATE INDEX idx_fact_match_team_date
  ON fact_match_team (date_sk);

CREATE INDEX idx_fact_match_team_opponent
  ON fact_match_team (opponent_team_sk);

CREATE INDEX idx_fact_snapshot_season_mw
  ON fact_team_matchweek_snapshot (season_sk, matchweek);

ANALYZE fact_match_team;
ANALYZE fact_team_matchweek_snapshot;

-- ----------------------------------------------------------------------------
-- 4. AFTER INDEXING: Optimized Execution Plans (Index / Bitmap Index Scans)
-- ----------------------------------------------------------------------------

EXPLAIN (ANALYZE, BUFFERS)
SELECT f.match_id, d.full_date, o.team_name AS opponent, f.goals_for, f.goals_against, f.points
FROM fact_match_team f
JOIN dim_date d ON d.date_sk = f.date_sk
JOIN dim_team o ON o.team_sk = f.opponent_team_sk
WHERE f.team_sk = 1 AND f.season_sk = 16
ORDER BY d.full_date;

EXPLAIN (ANALYZE, BUFFERS)
SELECT r.referee_name, COUNT(*) / 2 AS matches, SUM(f.yellow_cards + f.red_cards) AS total_cards
FROM fact_match_team f
JOIN dim_referee r ON r.referee_sk = f.referee_sk
WHERE f.referee_sk = 15
GROUP BY r.referee_name;

EXPLAIN (ANALYZE, BUFFERS)
SELECT f.match_id, t.team_name, f.goals_for, f.points
FROM fact_match_team f
JOIN dim_team t ON t.team_sk = f.team_sk
WHERE f.date_sk BETWEEN 20251201 AND 20251231;
