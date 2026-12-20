-- Project Controls, Day 114; PostgreSQL 14+.
-- Apply control thresholds, approval points, and corrective actions to keep project changes and performance within authorized limits.
-- Fictional sample data. Confirm definitions, sources, periods and thresholds before production use.
CREATE SCHEMA IF NOT EXISTS day_114_project_controls;
SET search_path TO day_114_project_controls, public;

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
    ('C01', 'Unapproved scope changes', 3, 0, 'LOWER', 4, 'changes', 'Any unapproved scope change breaches the governance rule.'),
    ('C02', 'Budget variance', 8, 5, 'LOWER', 3, '%', 'Cost variance is beyond the authorized tolerance.'),
    ('C03', 'Schedule slippage', 2, 2, 'LOWER', 2, 'days', 'The schedule is exactly at the allowed limit.'),
    ('C04', 'Open high-severity defects', 3, 3, 'LOWER', 3, 'defects', 'The defect count is at the quality control limit.')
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


