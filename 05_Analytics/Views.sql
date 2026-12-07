-- ============================================================================
-- Pitch-side (PL Insights) DWBI Final Project
-- Script: 05_Analytics/Views.sql
-- Description: Reporting views in project_reporting schema (Power BI source)
-- Deliverable: Reporting Views SQL (Part of Analytical SQL / Dashboard)
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS project_reporting;

-- ----------------------------------------------------------------------------
-- 1. vw_monthly_performance (Rubric analog: vw_monthly_sales)
--    Monthly match volume, goals per match, MoM % growth, and discipline
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW project_reporting.vw_monthly_performance AS
WITH monthly AS (
  SELECT
    s.season_code,
    d.year,
    d.month,
    d.month_name,
    MAKE_DATE(d.year, d.month, 1) AS month_start_date,
    TO_CHAR(MAKE_DATE(d.year, d.month, 1), 'YYYY-MM') AS year_month,
    COUNT(*) / 2 AS matches_played,
    SUM(f.goals_for) AS total_goals,
    ROUND(SUM(f.goals_for)::numeric / NULLIF(COUNT(*) / 2.0, 0), 3) AS avg_goals_per_match,
    ROUND(AVG(CASE WHEN f.is_home = 1 THEN f.is_win END) * 100.0, 2) AS home_win_pct,
    ROUND(SUM(f.yellow_cards + f.red_cards)::numeric / NULLIF(COUNT(*) / 2.0, 0), 2) AS avg_cards_per_match
  FROM project_dw.fact_match_team f
  JOIN project_dw.dim_date   d ON d.date_sk = f.date_sk
  JOIN project_dw.dim_season s ON s.season_sk = f.season_sk
  WHERE d.date_sk <> -1
  GROUP BY s.season_code, d.year, d.month, d.month_name
)
SELECT
  season_code,
  year,
  month,
  month_name,
  month_start_date,
  year_month,
  matches_played,
  total_goals,
  avg_goals_per_match,
  LAG(avg_goals_per_match) OVER (ORDER BY year, month) AS prev_month_avg_goals,
  ROUND(
    ((avg_goals_per_match - LAG(avg_goals_per_match) OVER (ORDER BY year, month))
     / NULLIF(LAG(avg_goals_per_match) OVER (ORDER BY year, month), 0)) * 100.0,
    2
  ) AS mom_goals_growth_pct,
  home_win_pct,
  avg_cards_per_match
FROM monthly
ORDER BY year, month;

-- ----------------------------------------------------------------------------
-- 2. vw_team_segmentation (Rubric analog: vw_customer_analysis)
--    Classifies clubs by season into tiers based on Points Per Game (PPG)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW project_reporting.vw_team_segmentation AS
WITH base AS (
  SELECT
    s.season_code,
    s.start_year,
    t.team_name,
    t.city,
    t.stadium,
    t.capacity,
    COUNT(*) AS matches_played,
    SUM(f.is_win) AS wins,
    SUM(f.is_draw) AS draws,
    SUM(f.is_loss) AS losses,
    SUM(f.points) AS total_points,
    ROUND(AVG(f.points), 3) AS points_per_game,
    SUM(f.goals_for) AS goals_for,
    SUM(f.goals_against) AS goals_against,
    SUM(f.goal_diff) AS goal_diff,
    SUM(f.shots) AS total_shots,
    SUM(f.shots_on_target) AS total_sot,
    ROUND((SUM(f.goals_for)::numeric / NULLIF(SUM(f.shots), 0)) * 100.0, 2) AS shot_conversion_pct,
    ROUND((SUM(f.goals_for)::numeric / NULLIF(SUM(f.shots_on_target), 0)) * 100.0, 2) AS sot_conversion_pct,
    SUM(f.yellow_cards) AS yellow_cards,
    SUM(f.red_cards) AS red_cards,
    ROUND(AVG(f.yellow_cards + f.red_cards), 2) AS cards_per_match
  FROM project_dw.fact_match_team f
  JOIN project_dw.dim_season s ON s.season_sk = f.season_sk
  JOIN project_dw.dim_team   t ON t.team_sk = f.team_sk
  GROUP BY s.season_code, s.start_year, t.team_name, t.city, t.stadium, t.capacity
)
SELECT
  *,
  CASE
    WHEN points_per_game >= 2.00 THEN 'Title Contender'
    WHEN points_per_game >= 1.40 THEN 'European / Top-Half'
    WHEN points_per_game >= 1.10 THEN 'Mid-Table'
    ELSE 'Relegation Battler'
  END AS team_tier
FROM base;

-- ----------------------------------------------------------------------------
-- 3. vw_referee_performance (Rubric analog: vw_product_performance)
--    Disciplinary strictness & home advantage metrics per referee
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW project_reporting.vw_referee_performance AS
SELECT
  r.referee_name,
  COUNT(*) / 2 AS matches_officiated,
  SUM(f.yellow_cards) AS total_yellow_cards,
  SUM(f.red_cards) AS total_red_cards,
  SUM(f.fouls_committed) AS total_fouls,
  ROUND(SUM(f.yellow_cards)::numeric / NULLIF(COUNT(*) / 2.0, 0), 2) AS yellows_per_match,
  ROUND(SUM(f.red_cards)::numeric / NULLIF(COUNT(*) / 2.0, 0), 3) AS reds_per_match,
  ROUND(SUM(f.yellow_cards + f.red_cards)::numeric / NULLIF(COUNT(*) / 2.0, 0), 2) AS cards_per_match,
  ROUND(SUM(f.fouls_committed)::numeric / NULLIF(COUNT(*) / 2.0, 0), 2) AS fouls_per_match,
  ROUND(AVG(CASE WHEN f.is_home = 1 THEN f.is_win END) * 100.0, 2) AS home_win_pct,
  ROUND(AVG(CASE WHEN f.is_home = 0 THEN f.is_win END) * 100.0, 2) AS away_win_pct,
  ROUND(
    AVG(CASE WHEN f.is_home = 0 THEN f.yellow_cards + f.red_cards END)
    - AVG(CASE WHEN f.is_home = 1 THEN f.yellow_cards + f.red_cards END),
    3
  ) AS away_minus_home_cards
FROM project_dw.fact_match_team f
JOIN project_dw.dim_referee r ON r.referee_sk = f.referee_sk
WHERE r.referee_sk <> -1
GROUP BY r.referee_name;

-- ----------------------------------------------------------------------------
-- 4. vw_league_table (Bonus view: complete season standings)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW project_reporting.vw_league_table AS
WITH agg AS (
  SELECT
    f.season_sk,
    f.team_sk,
    COUNT(*) AS matches_played,
    SUM(f.is_win) AS wins,
    SUM(f.is_draw) AS draws,
    SUM(f.is_loss) AS losses,
    SUM(f.goals_for) AS goals_for,
    SUM(f.goals_against) AS goals_against,
    SUM(f.goal_diff) AS goal_difference,
    SUM(f.points) AS points
  FROM project_dw.fact_match_team f
  GROUP BY f.season_sk, f.team_sk
)
SELECT
  s.season_code,
  s.start_year,
  RANK() OVER (
    PARTITION BY a.season_sk
    ORDER BY a.points DESC, a.goal_difference DESC, a.goals_for DESC
  ) AS league_position,
  t.team_name,
  a.matches_played,
  a.wins,
  a.draws,
  a.losses,
  a.goals_for,
  a.goals_against,
  a.goal_difference,
  a.points
FROM agg a
JOIN project_dw.dim_season s ON s.season_sk = a.season_sk
JOIN project_dw.dim_team   t ON t.team_sk = a.team_sk;

-- ----------------------------------------------------------------------------
-- 5. vw_team_form_last5 (Bonus view: matchweek progression & rolling form)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW project_reporting.vw_team_form_last5 AS
SELECT
  s.season_code,
  s.start_year,
  t.team_name,
  snap.matchweek,
  snap.matches_played,
  snap.cum_points,
  snap.cum_goals_for,
  snap.cum_goals_against,
  snap.cum_goal_difference,
  snap.league_position,
  snap.points_last5
FROM project_dw.fact_team_matchweek_snapshot snap
JOIN project_dw.dim_season s ON s.season_sk = snap.season_sk
JOIN project_dw.dim_team   t ON t.team_sk = snap.team_sk;

-- ----------------------------------------------------------------------------
-- 6. vw_season_home_away (Bonus view: Home vs Away splits for Power BI)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW project_reporting.vw_season_home_away AS
SELECT
  s.season_code,
  s.start_year,
  CASE WHEN f.is_home = 1 THEN 'Home' ELSE 'Away' END AS venue_type,
  COUNT(*) AS team_matches,
  SUM(f.goals_for) AS total_goals,
  ROUND(AVG(f.goals_for), 3) AS avg_goals_per_match,
  SUM(f.is_win) AS wins,
  SUM(f.is_draw) AS draws,
  SUM(f.is_loss) AS losses,
  ROUND(AVG(f.is_win) * 100.0, 2) AS win_pct,
  ROUND(AVG(f.points), 3) AS avg_points_per_match,
  ROUND(AVG(f.yellow_cards + f.red_cards), 3) AS avg_cards_per_team_match
FROM project_dw.fact_match_team f
JOIN project_dw.dim_season s ON s.season_sk = f.season_sk
GROUP BY s.season_code, s.start_year, f.is_home;
