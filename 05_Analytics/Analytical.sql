-- ============================================================================
-- Pitch-side (PL Insights) DWBI Final Project
-- Script: 05_Analytics/Analytical.sql
-- Description: Analytical SQL queries answering all 10+ Business Questions
-- Deliverable: Analytical SQL (10 marks)
-- ============================================================================

SET search_path = project_dw;

-- ----------------------------------------------------------------------------
-- 1. MONTHLY SCORING & MONTH-OVER-MONTH GROWTH (Rubric Req: SUM/AVG/COUNT + LAG)
--    Answers Q3 & Q8 (monthly trend and % growth vs previous active month)
-- ----------------------------------------------------------------------------
WITH monthly_stats AS (
  SELECT
    d.year,
    d.month,
    d.month_name,
    TO_CHAR(MAKE_DATE(d.year, d.month, 1), 'YYYY-MM') AS year_month,
    COUNT(*) / 2 AS matches_played,
    SUM(f.goals_for) AS total_goals,
    ROUND(SUM(f.goals_for)::numeric / NULLIF(COUNT(*) / 2.0, 0), 3) AS avg_goals_per_match,
    ROUND(AVG(f.yellow_cards + f.red_cards) * 2, 2) AS avg_cards_per_match
  FROM fact_match_team f
  JOIN dim_date d ON d.date_sk = f.date_sk
  WHERE d.date_sk <> -1
  GROUP BY d.year, d.month, d.month_name
)
SELECT
  year_month,
  month_name,
  matches_played,
  total_goals,
  avg_goals_per_match,
  LAG(avg_goals_per_match) OVER (ORDER BY year, month) AS prev_month_avg_goals,
  ROUND(
    ((avg_goals_per_match - LAG(avg_goals_per_match) OVER (ORDER BY year, month))
     / NULLIF(LAG(avg_goals_per_match) OVER (ORDER BY year, month), 0)) * 100.0,
    2
  ) AS mom_goals_growth_pct,
  avg_cards_per_match
FROM monthly_stats
ORDER BY year, month;

-- ----------------------------------------------------------------------------
-- 2. HOME ADVANTAGE & SEASON SCORING TRENDS (Answers Q2 & Q3)
-- ----------------------------------------------------------------------------
SELECT
  s.season_code,
  COUNT(*) / 2 AS matches_played,
  SUM(f.goals_for) AS total_goals,
  ROUND(SUM(f.goals_for)::numeric / NULLIF(COUNT(*) / 2.0, 0), 2) AS avg_goals_per_match,
  ROUND(AVG(CASE WHEN f.is_home = 1 THEN f.is_win END) * 100.0, 2) AS home_win_pct,
  ROUND(AVG(CASE WHEN f.is_home = 0 THEN f.is_win END) * 100.0, 2) AS away_win_pct,
  ROUND(AVG(CASE WHEN f.is_home = 1 THEN f.is_draw END) * 100.0, 2) AS draw_pct,
  ROUND(AVG(CASE WHEN f.is_home = 1 THEN f.goals_for END), 2) AS avg_home_goals,
  ROUND(AVG(CASE WHEN f.is_home = 0 THEN f.goals_for END), 2) AS avg_away_goals
FROM fact_match_team f
JOIN dim_season s ON s.season_sk = f.season_sk
GROUP BY s.season_code
ORDER BY s.season_code;

-- ----------------------------------------------------------------------------
-- 3. LEAGUE TABLE FOR ANY SEASON (Answers Q1: e.g. latest season 2025/26)
-- ----------------------------------------------------------------------------
WITH final_mw AS (
  SELECT season_sk, MAX(matchweek) AS max_mw
  FROM fact_team_matchweek_snapshot
  GROUP BY season_sk
)
SELECT
  s.season_code,
  snap.league_position AS pos,
  t.team_name,
  snap.matches_played AS mp,
  snap.cum_goals_for AS gf,
  snap.cum_goals_against AS ga,
  snap.cum_goal_difference AS gd,
  snap.cum_points AS pts,
  snap.points_last5 AS form_last5_pts
FROM fact_team_matchweek_snapshot snap
JOIN final_mw fm ON fm.season_sk = snap.season_sk AND fm.max_mw = snap.matchweek
JOIN dim_season s ON s.season_sk = snap.season_sk
JOIN dim_team t ON t.team_sk = snap.team_sk
WHERE s.season_code = '2025/26'
ORDER BY snap.league_position, t.team_name;

-- ----------------------------------------------------------------------------
-- 4. SHOT CONVERSION EFFICIENCY BY TEAM (Answers Q4: >= 100 matches played)
-- ----------------------------------------------------------------------------
SELECT
  t.team_name,
  COUNT(*) AS matches_played,
  SUM(f.goals_for) AS total_goals,
  SUM(f.shots) AS total_shots,
  SUM(f.shots_on_target) AS total_sot,
  ROUND((SUM(f.goals_for)::numeric / NULLIF(SUM(f.shots), 0)) * 100.0, 2) AS shot_conversion_pct,
  ROUND((SUM(f.goals_for)::numeric / NULLIF(SUM(f.shots_on_target), 0)) * 100.0, 2) AS sot_conversion_pct,
  ROUND((SUM(f.shots_on_target)::numeric / NULLIF(SUM(f.shots), 0)) * 100.0, 2) AS shot_accuracy_pct
FROM fact_match_team f
JOIN dim_team t ON t.team_sk = f.team_sk
GROUP BY t.team_name
HAVING COUNT(*) >= 100
ORDER BY shot_conversion_pct DESC;

-- ----------------------------------------------------------------------------
-- 5. TEAM DISCIPLINE RANKINGS (Answers Q5: cards & fouls per match)
-- ----------------------------------------------------------------------------
SELECT
  t.team_name,
  COUNT(*) AS matches_played,
  SUM(f.yellow_cards) AS total_yellows,
  SUM(f.red_cards) AS total_reds,
  SUM(f.fouls_committed) AS total_fouls,
  ROUND(AVG(f.yellow_cards + f.red_cards), 3) AS avg_cards_per_match,
  ROUND(AVG(f.fouls_committed), 2) AS avg_fouls_per_match
FROM fact_match_team f
JOIN dim_team t ON t.team_sk = f.team_sk
GROUP BY t.team_name
HAVING COUNT(*) >= 76
ORDER BY avg_cards_per_match DESC;

-- ----------------------------------------------------------------------------
-- 6. REFEREE STRICTNESS & HOME BIAS (Answers Q6 & Q7: >= 50 matches)
-- ----------------------------------------------------------------------------
SELECT
  r.referee_name,
  COUNT(*) / 2 AS matches_officiated,
  SUM(f.yellow_cards) AS total_yellows,
  SUM(f.red_cards) AS total_reds,
  ROUND(SUM(f.yellow_cards + f.red_cards)::numeric / NULLIF(COUNT(*) / 2.0, 0), 2) AS cards_per_match,
  ROUND(SUM(f.fouls_committed)::numeric / NULLIF(COUNT(*) / 2.0, 0), 2) AS fouls_per_match,
  ROUND(AVG(CASE WHEN f.is_home = 1 THEN f.is_win END) * 100.0, 2) AS home_win_pct,
  ROUND(AVG(CASE WHEN f.is_home = 0 THEN f.yellow_cards + f.red_cards END)
        - AVG(CASE WHEN f.is_home = 1 THEN f.yellow_cards + f.red_cards END), 3) AS away_minus_home_cards
FROM fact_match_team f
JOIN dim_referee r ON r.referee_sk = f.referee_sk
WHERE r.referee_sk <> -1
GROUP BY r.referee_name
HAVING COUNT(*) / 2 >= 50
ORDER BY cards_per_match DESC;

-- ----------------------------------------------------------------------------
-- 7. DAY-OF-WEEK & CALENDAR MONTH SCORING PATTERNS (Answers Q8)
-- ----------------------------------------------------------------------------
SELECT
  d.day_of_week,
  d.day_name,
  d.is_weekend,
  COUNT(*) / 2 AS matches_played,
  ROUND(SUM(f.goals_for)::numeric / NULLIF(COUNT(*) / 2.0, 0), 3) AS avg_goals_per_match,
  ROUND(AVG(CASE WHEN f.is_home = 1 THEN f.is_win END) * 100.0, 2) AS home_win_pct
FROM fact_match_team f
JOIN dim_date d ON d.date_sk = f.date_sk
WHERE d.date_sk <> -1
GROUP BY d.day_of_week, d.day_name, d.is_weekend
ORDER BY d.day_of_week;

-- ----------------------------------------------------------------------------
-- 8. TEAM PERFORMANCE TIER SEGMENTATION (Answers Q9)
-- ----------------------------------------------------------------------------
WITH team_season_ppg AS (
  SELECT
    s.season_code,
    t.team_name,
    COUNT(*) AS matches_played,
    SUM(f.points) AS total_points,
    ROUND(AVG(f.points), 3) AS points_per_game,
    SUM(f.goal_diff) AS goal_difference
  FROM fact_match_team f
  JOIN dim_season s ON s.season_sk = f.season_sk
  JOIN dim_team t ON t.team_sk = f.team_sk
  GROUP BY s.season_code, t.team_name
)
SELECT
  CASE
    WHEN points_per_game >= 2.00 THEN '1. Title Contender (>=2.00 PPG)'
    WHEN points_per_game >= 1.40 THEN '2. European / Top-Half (1.40-1.99 PPG)'
    WHEN points_per_game >= 1.10 THEN '3. Mid-Table (1.10-1.39 PPG)'
    ELSE '4. Relegation Battler (<1.10 PPG)'
  END AS performance_tier,
  COUNT(*) AS team_seasons,
  ROUND(AVG(total_points), 1) AS avg_season_points,
  ROUND(AVG(goal_difference), 1) AS avg_goal_diff
FROM team_season_ppg
GROUP BY 1
ORDER BY 1;

-- ----------------------------------------------------------------------------
-- 9. FORM TRAJECTORY: RISING vs FALLING CLUBS IN 2025/26 (Answers Q10)
-- ----------------------------------------------------------------------------
WITH form_compare AS (
  SELECT
    t.team_name,
    MAX(CASE WHEN snap.matchweek = 38 THEN snap.points_last5 END) AS end_form_last5,
    MAX(CASE WHEN snap.matchweek = 33 THEN snap.points_last5 END) AS prev_window_last5,
    MAX(CASE WHEN snap.matchweek = 38 THEN snap.cum_points END) AS final_points,
    MAX(CASE WHEN snap.matchweek = 38 THEN snap.league_position END) AS final_pos
  FROM fact_team_matchweek_snapshot snap
  JOIN dim_season s ON s.season_sk = snap.season_sk
  JOIN dim_team t ON t.team_sk = snap.team_sk
  WHERE s.season_code = '2025/26'
  GROUP BY t.team_name
)
SELECT
  final_pos,
  team_name,
  final_points,
  prev_window_last5,
  end_form_last5,
  (end_form_last5 - prev_window_last5) AS form_delta,
  CASE
    WHEN (end_form_last5 - prev_window_last5) >= 3 THEN 'Rising Strongly'
    WHEN (end_form_last5 - prev_window_last5) <= -3 THEN 'Falling Sharply'
    ELSE 'Steady'
  END AS form_trend
FROM form_compare
ORDER BY form_delta DESC, final_pos;

-- ----------------------------------------------------------------------------
-- 10. BONUS: HEAD-TO-HEAD RECORD (Answers Q11: Arsenal vs Chelsea 2010-2026)
-- ----------------------------------------------------------------------------
SELECT
  t.team_name AS club,
  o.team_name AS opponent,
  COUNT(*) AS meetings,
  SUM(f.is_win) AS wins,
  SUM(f.is_draw) AS draws,
  SUM(f.is_loss) AS losses,
  SUM(f.goals_for) AS goals_scored,
  SUM(f.goals_against) AS goals_conceded,
  SUM(f.points) AS total_points
FROM fact_match_team f
JOIN dim_team t ON t.team_sk = f.team_sk
JOIN dim_team o ON o.team_sk = f.opponent_team_sk
WHERE t.team_name = 'Arsenal' AND o.team_name = 'Chelsea'
GROUP BY t.team_name, o.team_name;
