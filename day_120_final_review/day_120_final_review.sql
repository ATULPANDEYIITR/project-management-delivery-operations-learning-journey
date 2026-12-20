-- Final Review, Day 120; PostgreSQL 14+.
-- Review the project management learning journey and assess whether core practices can be explained and applied consistently.
-- Fictional teaching data; validate all sources and approval rules before real use.
CREATE SCHEMA IF NOT EXISTS day_120_final_review;
SET search_path TO day_120_final_review,public;
CREATE TABLE IF NOT EXISTS assessment_items(
 item_id TEXT PRIMARY KEY,
 label TEXT NOT NULL CHECK(length(trim(label))>0),
 actual NUMERIC(14,3) NOT NULL CHECK(actual>=0),
 target NUMERIC(14,3) NOT NULL CHECK(target>=0),
 direction TEXT NOT NULL CHECK(direction IN('HIGHER','LOWER','COMPARE')),
 weight NUMERIC(10,3) NOT NULL CHECK(weight>0),
 unit TEXT NOT NULL,note TEXT NOT NULL,
 updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);
-- Upsert makes repeated execution safe for these sample identifiers.
INSERT INTO assessment_items(item_id,label,actual,target,direction,weight,unit,note)
VALUES
 ('F01','Initiation and business justification',4.2,3,'HIGHER',2,'score / 5','Business need, charter, and feasibility are understood.'),
 ('F02','Scope, schedule, and cost planning',3.8,3,'HIGHER',3,'score / 5','Baselines and estimates are documented and traceable.'),
 ('F03','Quality, team, and communication',3.4,3,'HIGHER',2,'score / 5','Roles, quality checks, and communication practices are defined.'),
 ('F04','Risk, issue, and change control',2.6,3,'HIGHER',3,'score / 5','Risk responses and controlled changes need more practice.'),
 ('F05','Agile delivery and project monitoring',3.7,3,'HIGHER',3,'score / 5','Iteration planning and progress measures are applied.'),
 ('F06','Acceptance, handover, and closure',3.1,3,'HIGHER',2,'score / 5','Evidence and ownership transfer are close to target.')
ON CONFLICT(item_id) DO UPDATE SET label=EXCLUDED.label,actual=EXCLUDED.actual,
 target=EXCLUDED.target,direction=EXCLUDED.direction,weight=EXCLUDED.weight,
 unit=EXCLUDED.unit,note=EXCLUDED.note,updated_at=CURRENT_TIMESTAMP;

-- Item-level result and gap.
WITH evaluated AS(
 SELECT *,CASE WHEN direction='HIGHER' AND actual>=target THEN TRUE
               WHEN direction='LOWER' AND actual<=target THEN TRUE
               WHEN direction='COMPARE' AND actual>target THEN TRUE ELSE FALSE END AS ok,
        CASE WHEN direction='HIGHER' THEN GREATEST(0,target-actual)
             WHEN direction='LOWER' THEN GREATEST(0,actual-target)
             ELSE GREATEST(0,target-actual) END AS gap
 FROM assessment_items
)
SELECT item_id,label,actual,target,unit,direction,weight,
       CASE WHEN ok THEN 'ON TARGET' ELSE 'ACTION REQUIRED' END AS status,gap,note
FROM evaluated ORDER BY item_id;

-- Importance-weighted overall result.
WITH evaluated AS(
 SELECT weight,CASE WHEN direction='HIGHER' AND actual>=target THEN TRUE
                    WHEN direction='LOWER' AND actual<=target THEN TRUE
                    WHEN direction='COMPARE' AND actual>target THEN TRUE ELSE FALSE END AS ok
 FROM assessment_items
)
SELECT COUNT(*) AS row_count,COUNT(*) FILTER(WHERE ok) AS passed_rows,
 ROUND(100.0*COALESCE(SUM(weight) FILTER(WHERE ok),0)/NULLIF(SUM(weight),0),1) AS weighted_pass_rate_pct
FROM evaluated;
