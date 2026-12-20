-- Lessons Learned, Day 118; PostgreSQL 14+.
-- Capture evidence-based project experience and turn it into practical recommendations that improve future work.
-- Fictional teaching data; validate all sources and approval rules before real use.
CREATE SCHEMA IF NOT EXISTS day_118_lessons_learned;
SET search_path TO day_118_lessons_learned,public;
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
 ('L01','Late stakeholder feedback',4,1,'LOWER',3,'repeat events','Repeated late feedback suggests earlier review checkpoints.'),
 ('L02','Incomplete environment documentation',3,1,'LOWER',2,'repeat events','Documentation gaps have appeared in several releases.'),
 ('L03','Early prototype reduced rework',1,2,'LOWER',2,'repeat events','Retain the useful practice and identify where it can be reused.'),
 ('L04','Vendor dependency not tracked',3,1,'LOWER',3,'repeat events','External dependencies need an owner and regular review.')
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
