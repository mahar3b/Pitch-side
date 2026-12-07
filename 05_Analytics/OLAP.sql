-- ============================================================================
-- Pitch-side (PL Insights) DWBI Final Project
-- Script: 05_Analytics/OLAP.sql
-- Description: Multi-dimensional OLAP queries using ROLLUP, CUBE, & GROUPING()
-- Deliverable: OLAP SQL (5 marks)
-- ============================================================================

SET search_path = project_dw;

-- ----------------------------------------------------------------------------
-- 1. ROLLUP (3-Level Hierarchy: Season > Team > Month)
--    Produces Team-Month detail, Team subtotals, Season subtotals, & Grand Total
-- ----------------------------------------------------------------------------
SELECT
  COALESCE(s.season_code, 'ALL SEASONS') AS season_code,
  COALESCE(t.team_name, 'ALL TEAMS') AS team_name,
  COALESCE(d.month_name, 'ALL MONTHS') AS month_name,
  GROUPING(s.season_code, t.team_name, d.month_name) AS grouping_bitmask,
  CASE GROUPING(s.season_code, t.team_name, d.month_name)
    WHEN 0 THEN 'Team-Month Detail'
    WHEN 1 THEN 'Team Season Subtotal'
    WHEN 3 THEN 'Season Subtotal'
    WHEN 7 THEN 'Grand Total (All 16 Seasons)'
  END AS aggregation_level,
  COUNT(*) AS matches_played,
  SUM(f.points) AS total_points,
  SUM(f.goals_for) AS total_goals_for,
  SUM(f.goals_against) AS total_goals_against,
  ROUND(AVG(f.points), 2) AS avg_points_per_match
FROM fact_match_team f
JOIN dim_season s ON s.season_sk = f.season_sk
JOIN dim_team   t ON t.team_sk   = f.team_sk
JOIN dim_date   d ON d.date_sk   = f.date_sk
WHERE s.season_code IN ('2023/24', '2024/25', '2025/26')
GROUP BY ROLLUP (s.season_code, t.team_name, d.month_name)
ORDER BY
  GROUPING(s.season_code), s.season_code,
  GROUPING(t.team_name), t.team_name,
  GROUPING(d.month_name), MIN(d.month);

-- ----------------------------------------------------------------------------
-- 2. CUBE (2-Dimension Cross-Tab: Season x Venue Type [Home / Away])
--    Produces Season x Venue cells, Season subtotals, Venue subtotals, & Grand Total
-- ----------------------------------------------------------------------------
SELECT
  COALESCE(s.season_code, 'ALL SEASONS') AS season_code,
  CASE
    WHEN GROUPING(f.is_home) = 1 THEN 'ALL VENUES'
    WHEN f.is_home = 1 THEN 'Home'
    ELSE 'Away'
  END AS venue_type,
  GROUPING(s.season_code, f.is_home) AS grouping_bitmask,
  CASE GROUPING(s.season_code, f.is_home)
    WHEN 0 THEN 'Season x Venue'
    WHEN 1 THEN 'Season Subtotal'
    WHEN 2 THEN 'Venue Subtotal'
    WHEN 3 THEN 'Grand Total'
  END AS cube_level,
  COUNT(*) AS team_match_rows,
  SUM(f.goals_for) AS total_goals,
  SUM(f.points) AS total_points,
  ROUND(AVG(f.goals_for), 3) AS avg_goals_per_team_match,
  ROUND(AVG(f.is_win) * 100.0, 2) AS win_pct
FROM fact_match_team f
JOIN dim_season s ON s.season_sk = f.season_sk
GROUP BY CUBE (s.season_code, f.is_home)
ORDER BY
  GROUPING(s.season_code), s.season_code,
  GROUPING(f.is_home), f.is_home DESC;

-- ----------------------------------------------------------------------------
-- 3. GROUPING SETS (Side-by-side summary slices for Executive Reporting)
-- ----------------------------------------------------------------------------
SELECT
  COALESCE(s.season_code, 'ALL SEASONS') AS season_code,
  CASE
    WHEN GROUPING(f.is_home) = 1 THEN 'ALL VENUES'
    WHEN f.is_home = 1 THEN 'Home'
    ELSE 'Away'
  END AS venue_type,
  COUNT(*) AS matches_observed,
  SUM(f.goals_for) AS goals_scored,
  ROUND(AVG(f.yellow_cards + f.red_cards), 3) AS cards_per_team_match
FROM fact_match_team f
JOIN dim_season s ON s.season_sk = f.season_sk
GROUP BY GROUPING SETS (
  (s.season_code),
  (f.is_home),
  ()
)
ORDER BY GROUPING(s.season_code), s.season_code, GROUPING(f.is_home), f.is_home DESC;
