-- Project Monitoring, Day 111; PostgreSQL 14+.
-- Compare actual project performance with approved plans, detect deviation early, and trigger evidence-based corrective action.
-- Fictional sample data. Confirm definitions, sources, periods and thresholds before production use.
CREATE SCHEMA IF NOT EXISTS day_111_project_monitoring;
SET search_path TO day_111_project_monitoring, public;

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
    ('M01', 'Milestones completed', 78, 80, 'HIGHER', 3, '%', 'Completion is below the planned percentage.'),
    ('M02', 'Budget variance', 3.5, 5, 'LOWER', 3, '%', 'Cost variance is within the maximum tolerance.'),
    ('M03', 'Schedule slippage', 4, 2, 'LOWER', 3, 'days', 'Slippage exceeds the agreed limit.'),
    ('M04', 'Risk responses completed', 90, 85, 'HIGHER', 2, '%', 'Mitigation completion is above target.'),
    ('M05', 'Deliverables accepted', 82, 80, 'HIGHER', 2, '%', 'Accepted deliverables are slightly ahead of plan.')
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


