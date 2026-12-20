-- Customer Acceptance, Day 116; PostgreSQL 14+.
-- Demonstrate that completed deliverables satisfy agreed acceptance criteria and obtain an authorized customer decision.
-- Fictional teaching data; validate all sources and approval rules before real use.
CREATE SCHEMA IF NOT EXISTS day_116_customer_acceptance;
SET search_path TO day_116_customer_acceptance,public;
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
 ('AC01','Core workflow operates as agreed',1,1,'HIGHER',4,'pass (0/1)','End-to-end test evidence is attached to the acceptance record.'),
 ('AC02','Role-based access behaves correctly',1,1,'HIGHER',3,'pass (0/1)','Positive and negative access tests are recorded.'),
 ('AC03','Performance target is achieved',0,1,'HIGHER',4,'pass (0/1)','Measured response time is outside the agreed criterion.'),
 ('AC04','User documentation is supplied',1,1,'HIGHER',2,'pass (0/1)','The approved user guide is included with the release.'),
 ('AC05','Customer representative signs acceptance',0,1,'HIGHER',4,'pass (0/1)','Formal customer authorization has not been recorded.')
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
