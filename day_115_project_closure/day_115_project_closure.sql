-- Project Closure, Day 115; PostgreSQL 14+.
-- Close a project by confirming deliverables, approvals, financial records, contracts, resources, and retained documentation.
-- Fictional sample data. Confirm definitions, sources, periods and thresholds before production use.
CREATE SCHEMA IF NOT EXISTS day_115_project_closure;
SET search_path TO day_115_project_closure, public;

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
    ('CL01', 'Final deliverables approved', 1, 1, 'HIGHER', 4, 'complete (0/1)', 'Authoritative deliverable approval is recorded.'),
    ('CL02', 'Financial reconciliation', 1, 1, 'HIGHER', 3, 'complete (0/1)', 'Final commitments, invoices, and budget are reconciled.'),
    ('CL03', 'Critical open issues', 0, 0, 'LOWER', 4, 'issues', 'No unresolved critical issue remains without approved disposition.'),
    ('CL04', 'Contractual obligations closed', 1, 1, 'HIGHER', 3, 'complete (0/1)', 'Required vendor and contract close-out actions are complete.'),
    ('CL05', 'Project archive completeness', 0.9, 1, 'HIGHER', 2, 'proportion', 'The archive still has records to verify.')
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


