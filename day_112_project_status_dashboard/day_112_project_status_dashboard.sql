-- Project Status Dashboard, Day 112; PostgreSQL 14+.
-- Combine schedule, cost, scope, and risk measures into a transparent status view for delivery teams and sponsors.
-- Fictional sample data. Confirm definitions, sources, periods and thresholds before production use.
CREATE SCHEMA IF NOT EXISTS day_112_project_status_dashboard;
SET search_path TO day_112_project_status_dashboard, public;

CREATE TABLE IF NOT EXISTS assessment_items (
    item_id TEXT PRIMARY KEY,
    label TEXT NOT NULL CHECK (length(trim(label)) > 0),
    actual NUMERIC(14,3) NOT NULL CHECK (actual >= 0),
    target NUMERIC(14,3) NOT NULL CHECK (target >= 0),
    direction TEXT NOT NULL CHECK (direction IN ('HIGHER','LOWER','COMPARE')),
    weight NUMERIC(10,3) NOT NULL CHECK (weight > 0),
    unit TEXT NOT NULL,
    note TEXT NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Upsert keeps repeated runs idempotent for the sample identifiers.
INSERT INTO assessment_items(item_id,label,actual,target,direction,weight,unit,note)
VALUES
    ('D01', 'Schedule adherence', 92, 95, 'HIGHER', 3, '%', 'Share of planned work completed by the reporting cut-off.'),
    ('D02', 'Cost variance', 7, 5, 'LOWER', 3, '%', 'Cost variance exceeds its maximum threshold.'),
    ('D03', 'Scope deliverables completed', 88, 85, 'HIGHER', 2, '%', 'Accepted scope completion is above target.'),
    ('D04', 'Open critical risks', 4, 3, 'LOWER', 3, 'risks', 'Unresolved critical risk count exceeds the threshold.'),
    ('D05', 'Milestones with clear owners', 100, 100, 'HIGHER', 1, '%', 'Every tracked milestone has an accountable owner.')
ON CONFLICT(item_id) DO UPDATE SET
 label=EXCLUDED.label, actual=EXCLUDED.actual, target=EXCLUDED.target,
 direction=EXCLUDED.direction, weight=EXCLUDED.weight, unit=EXCLUDED.unit,
 note=EXCLUDED.note, updated_at=CURRENT_TIMESTAMP;

-- Item-level report.
WITH evaluated AS (
 SELECT *,
   CASE WHEN direction='HIGHER' AND actual>=target THEN TRUE
        WHEN direction='LOWER' AND actual<=target THEN TRUE
        WHEN direction='COMPARE' AND actual>target THEN TRUE ELSE FALSE END AS is_on_target,
   CASE WHEN direction='HIGHER' THEN GREATEST(0,target-actual)
        WHEN direction='LOWER' THEN GREATEST(0,actual-target)
        ELSE GREATEST(0,target-actual) END AS gap
 FROM assessment_items
)
SELECT item_id,label,actual,target,unit,direction,weight,
       CASE WHEN is_on_target THEN 'ON TARGET' ELSE 'ACTION REQUIRED' END AS status,
       gap,note
FROM evaluated ORDER BY item_id;

-- Weighted pass rate, so important controls can carry greater weight.
WITH evaluated AS (
 SELECT weight,
   CASE WHEN direction='HIGHER' AND actual>=target THEN TRUE
        WHEN direction='LOWER' AND actual<=target THEN TRUE
        WHEN direction='COMPARE' AND actual>target THEN TRUE ELSE FALSE END AS is_on_target
 FROM assessment_items
)
SELECT COUNT(*) AS item_count,
       COUNT(*) FILTER(WHERE is_on_target) AS passing_items,
       ROUND(100.0*COALESCE(SUM(weight) FILTER(WHERE is_on_target),0)
             /NULLIF(SUM(weight),0),1) AS weighted_pass_rate_pct
FROM evaluated;

-- RAG classification for this learning exercise: Green >=80%, Amber >=60%, else Red.
WITH score AS (
 SELECT 100.0*COALESCE(SUM(weight) FILTER(WHERE
   (direction='HIGHER' AND actual>=target) OR
   (direction='LOWER' AND actual<=target) OR
   (direction='COMPARE' AND actual>target)),0)/NULLIF(SUM(weight),0) AS rate
 FROM assessment_items
)
SELECT ROUND(rate,1) AS weighted_pass_rate_pct,
       CASE WHEN rate>=80 THEN 'GREEN' WHEN rate>=60 THEN 'AMBER' ELSE 'RED' END AS status
FROM score;


