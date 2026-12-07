# PL Insights: Project Progress & Implementation Log

## Current Status
- **Phase 1 (Design, 30 Marks):** COMPLETED & COMMITTED.
- **Phase 2 (Implementation, 40 Marks):** COMPLETED & COMMITTED.
- **Phase 3 (Analytics & BI, 30 Marks):** COMPLETED (Final Presentation PPT optional/pending if needed).
  - `05_Analytics/Analytical.sql`: 10 queries answering all 10+ business questions (including monthly goals/match + `LAG()` MoM % growth).
  - `05_Analytics/OLAP.sql`: 3-level `ROLLUP` (`Season > Team > Month`), 2-dim `CUBE` (`Season x Venue`), and `GROUPING SETS` with `GROUPING()` labels.
  - `05_Analytics/Views.sql`: 6 reporting views in `project_reporting` (`vw_monthly_performance`, `vw_team_segmentation`, `vw_referee_performance`, `vw_league_table`, `vw_team_form_last5`, `vw_season_home_away`).
  - `05_Analytics/Indexing.sql`: 5 B-tree indexes verified via `EXPLAIN (ANALYZE, BUFFERS)`.
  - `project_documentation/Phase3_Reports/Indexing_Report.pdf` & `Business_Insights_Report.pdf` generated.
  - `06_Dashboard/Premier league_Insights.pbix` & `06_Dashboard/pitch side report.pdf` built and exported.

---

## Phase 3 Deliverables Checklist
- [x] Analytical SQL (`05_Analytics/Analytical.sql`)
- [x] OLAP SQL (`05_Analytics/OLAP.sql`)
- [x] Reporting Views SQL (`05_Analytics/Views.sql`)
- [x] Query Optimization & Indexing SQL (`05_Analytics/Indexing.sql`)
- [x] Indexing Report PDF (`project_documentation/Phase3_Reports/Indexing_Report.pdf`)
- [x] Business Insights Report PDF (`project_documentation/Phase3_Reports/Business_Insights_Report.pdf`)
- [x] Power BI Dashboard (`06_Dashboard/Premier league_Insights.pbix`)
- [x] Dashboard Report / Screenshots PDF (`06_Dashboard/pitch side report.pdf`)
- [ ] Final Presentation PPT (`07_Presentation/Final_Presentation.pptx`)
