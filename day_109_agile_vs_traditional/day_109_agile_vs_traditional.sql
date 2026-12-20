-- Agile vs Traditional, Day 109; PostgreSQL 14+.
-- Compare adaptive Agile delivery and predictive traditional delivery against project conditions instead of assuming one approach is always better.
-- Fictional sample data. Confirm definitions, sources, periods and thresholds before production use.
CREATE SCHEMA IF NOT EXISTS day_109_agile_vs_traditional;
SET search_path TO day_109_agile_vs_traditional, public;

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
    ('A01', 'Requirements change frequently', 5, 2, 'COMPARE', 3, 'fit points', 'Frequent discovery supports iterative delivery.'),
    ('A02', 'Scope is contractually fixed', 2, 5, 'COMPARE', 3, 'fit points', 'A stable contractual baseline may favor predictive controls.'),
    ('A03', 'Stakeholders give regular feedback', 5, 3, 'COMPARE', 2, 'fit points', 'Frequent access to users supports iteration.'),
    ('A04', 'Formal stage-gate approvals required', 3, 5, 'COMPARE', 2, 'fit points', 'Mandatory approval gates may need predictive governance.'),
    ('A05', 'Early incremental value is important', 5, 3, 'COMPARE', 2, 'fit points', 'Incremental releases can deliver value earlier.')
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


-- Weighted Agile-versus-Traditional fit comparison.
SELECT ROUND(SUM(actual*weight)/NULLIF(SUM(weight),0),2) AS agile_fit,
       ROUND(SUM(target*weight)/NULLIF(SUM(weight),0),2) AS traditional_fit,
       CASE WHEN SUM(actual*weight)>SUM(target*weight) THEN 'AGILE HAS HIGHER FIT'
            WHEN SUM(actual*weight)<SUM(target*weight) THEN 'TRADITIONAL HAS HIGHER FIT'
            ELSE 'WEIGHTED FIT IS EQUAL' END AS decision_signal
FROM assessment_items;

