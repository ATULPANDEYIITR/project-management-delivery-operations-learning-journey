-- Project Simulation, Day 119; PostgreSQL 14+.
-- Use a simplified project model to explore how uncertain duration, cost, and contingency assumptions may affect delivery outcomes.
-- Fictional teaching data; validate all sources and approval rules before real use.
CREATE SCHEMA IF NOT EXISTS day_119_project_simulation;
SET search_path TO day_119_project_simulation,public;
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
 ('S01','PERT expected duration',24.2,25,'LOWER',4,'days','Expected duration based on three-point estimates.'),
 ('S02','Risk-adjusted duration',28.5,30,'LOWER',4,'days','Expected duration after identified schedule exposure.'),
 ('S03','Contingency reserve',6,7,'HIGHER',3,'days','Available reserve is below the planned contingency target.'),
 ('S04','Forecast final cost',118,125,'LOWER',3,'thousand currency units','Expected cost remains within the planning limit.')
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
