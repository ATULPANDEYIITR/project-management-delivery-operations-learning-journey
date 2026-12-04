-- ============================================================
-- CHANGE IMPACT ANALYSIS DATABASE
-- PostgreSQL 15+
--
-- Models:
--   Repositories and business systems
--   Components and dependency relationships
--   Proposed changes and change scopes
--   Impact assessments and risk classifications
--   Validation tasks and execution results
--   Change ownership and analysis reporting
--
-- Execute as a database user authorized to create schemas.
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS change_impact;

SET search_path TO change_impact, public;

-- ------------------------------------------------------------
-- 1. Domain types
-- ------------------------------------------------------------

CREATE TYPE criticality_level AS ENUM (
    'LOW',
    'MEDIUM',
    'HIGH',
    'CRITICAL'
);

CREATE TYPE change_type AS ENUM (
    'CODE',
    'DATABASE',
    'API',
    'INFRASTRUCTURE',
    'SECURITY',
    'CONFIGURATION'
);

CREATE TYPE impact_level AS ENUM (
    'LOW',
    'MEDIUM',
    'HIGH',
    'CRITICAL'
);

CREATE TYPE change_status AS ENUM (
    'SUBMITTED',
    'ANALYZING',
    'ANALYZED',
    'REJECTED',
    'COMPLETED'
);

CREATE TYPE validation_status AS ENUM (
    'PENDING',
    'PASSED',
    'FAILED',
    'ERROR'
);

-- ------------------------------------------------------------
-- 2. Repository and system inventory
-- ------------------------------------------------------------

CREATE TABLE repositories (
    repository_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    repository_name VARCHAR(150) NOT NULL UNIQUE,
    description TEXT NOT NULL,
    owner_team VARCHAR(120) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT repository_name_not_blank
        CHECK (length(trim(repository_name)) > 0)
);

CREATE TABLE components (
    component_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    repository_id BIGINT NOT NULL
        REFERENCES repositories(repository_id),
    component_key VARCHAR(100) NOT NULL,
    component_name VARCHAR(180) NOT NULL,
    category VARCHAR(80) NOT NULL,
    criticality criticality_level NOT NULL,
    owner_team VARCHAR(120) NOT NULL,
    recovery_hours NUMERIC(8,2) NOT NULL DEFAULT 1,

    UNIQUE (repository_id, component_key),

    CONSTRAINT valid_recovery_hours
        CHECK (recovery_hours >= 0),

    CONSTRAINT valid_component_name
        CHECK (length(trim(component_name)) > 0)
);

-- A row A -> B means component A depends on component B.
CREATE TABLE component_dependencies (
    component_id BIGINT NOT NULL
        REFERENCES components(component_id) ON DELETE CASCADE,
    dependency_id BIGINT NOT NULL
        REFERENCES components(component_id) ON DELETE CASCADE,

    PRIMARY KEY (component_id, dependency_id),

    CONSTRAINT no_self_dependency
        CHECK (component_id <> dependency_id)
);

CREATE INDEX idx_component_repository
    ON components(repository_id);

CREATE INDEX idx_dependency_target
    ON component_dependencies(dependency_id);

-- ------------------------------------------------------------
-- 3. Change requests
-- ------------------------------------------------------------

CREATE TABLE change_requests (
    change_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    external_reference VARCHAR(100) NOT NULL UNIQUE,
    repository_id BIGINT NOT NULL
        REFERENCES repositories(repository_id),
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    type change_type NOT NULL,
    severity INTEGER NOT NULL,
    probability NUMERIC(5,4) NOT NULL,
    breaking_change BOOLEAN NOT NULL DEFAULT FALSE,
    status change_status NOT NULL DEFAULT 'SUBMITTED',
    requested_by VARCHAR(120) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    analyzed_at TIMESTAMPTZ,

    CONSTRAINT valid_severity
        CHECK (severity BETWEEN 1 AND 10),

    CONSTRAINT valid_probability
        CHECK (probability BETWEEN 0 AND 1),

    CONSTRAINT valid_change_title
        CHECK (length(trim(title)) > 0)
);

CREATE INDEX idx_changes_status
    ON change_requests(status, created_at DESC);

CREATE INDEX idx_changes_repository
    ON change_requests(repository_id, created_at DESC);

CREATE TABLE change_scope (
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE CASCADE,
    component_id BIGINT NOT NULL
        REFERENCES components(component_id),

    PRIMARY KEY (change_id, component_id)
);

CREATE INDEX idx_scope_component
    ON change_scope(component_id);

-- ------------------------------------------------------------
-- 4. Analysis runs and impact assessments
-- ------------------------------------------------------------

CREATE TABLE analysis_runs (
    analysis_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),
    started_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMPTZ,
    algorithm_version VARCHAR(40) NOT NULL DEFAULT '1.0',
    total_affected INTEGER NOT NULL DEFAULT 0,
    critical_count INTEGER NOT NULL DEFAULT 0,
    high_count INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT valid_analysis_counts
        CHECK (
            total_affected >= 0
            AND critical_count >= 0
            AND high_count >= 0
            AND critical_count + high_count <= total_affected
        ),

    CONSTRAINT valid_analysis_time
        CHECK (
            completed_at IS NULL
            OR completed_at >= started_at
        )
);

CREATE INDEX idx_analysis_change
    ON analysis_runs(change_id, started_at DESC);

CREATE TABLE impact_assessments (
    assessment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    analysis_id BIGINT NOT NULL
        REFERENCES analysis_runs(analysis_id) ON DELETE CASCADE,
    component_id BIGINT NOT NULL
        REFERENCES components(component_id),
    dependency_distance INTEGER NOT NULL,
    risk_score NUMERIC(7,2) NOT NULL,
    level impact_level NOT NULL,
    explanation JSONB NOT NULL DEFAULT '[]'::jsonb,

    UNIQUE (analysis_id, component_id),

    CONSTRAINT valid_distance
        CHECK (dependency_distance >= 0),

    CONSTRAINT valid_risk_score
        CHECK (risk_score BETWEEN 0 AND 100),

    CONSTRAINT explanation_is_array
        CHECK (jsonb_typeof(explanation) = 'array')
);

CREATE INDEX idx_assessment_risk
    ON impact_assessments(analysis_id, risk_score DESC);

CREATE INDEX idx_assessment_component
    ON impact_assessments(component_id);

-- ------------------------------------------------------------
-- 5. Validation task definitions and results
-- ------------------------------------------------------------

CREATE TABLE validation_tasks (
    task_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    repository_id BIGINT NOT NULL
        REFERENCES repositories(repository_id),
    task_name VARCHAR(160) NOT NULL,
    description TEXT NOT NULL,
    enabled BOOLEAN NOT NULL DEFAULT TRUE,

    UNIQUE (repository_id, task_name)
);

CREATE TABLE task_component_scope (
    task_id BIGINT NOT NULL
        REFERENCES validation_tasks(task_id) ON DELETE CASCADE,
    component_id BIGINT NOT NULL
        REFERENCES components(component_id),

    PRIMARY KEY (task_id, component_id)
);

CREATE TABLE validation_results (
    validation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    analysis_id BIGINT NOT NULL
        REFERENCES analysis_runs(analysis_id) ON DELETE CASCADE,
    task_id BIGINT NOT NULL
        REFERENCES validation_tasks(task_id),
    status validation_status NOT NULL DEFAULT 'PENDING',
    execution_message TEXT,
    executed_at TIMESTAMPTZ,

    UNIQUE (analysis_id, task_id)
);

CREATE INDEX idx_validation_status
    ON validation_results(analysis_id, status);

-- ------------------------------------------------------------
-- 6. Referential and business-integrity enforcement
-- ------------------------------------------------------------

-- Ensure changed components belong to the change repository.
CREATE OR REPLACE FUNCTION validate_change_scope_repository()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    change_repository BIGINT;
    component_repository BIGINT;
BEGIN
    SELECT repository_id
    INTO change_repository
    FROM change_requests
    WHERE change_id = NEW.change_id;

    SELECT repository_id
    INTO component_repository
    FROM components
    WHERE component_id = NEW.component_id;

    IF change_repository IS DISTINCT FROM component_repository THEN
        RAISE EXCEPTION
            'Change scope component must belong to the change repository';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_change_scope
BEFORE INSERT OR UPDATE ON change_scope
FOR EACH ROW
EXECUTE FUNCTION validate_change_scope_repository();

-- Enforce valid state transitions.
CREATE OR REPLACE FUNCTION enforce_change_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF NOT (
        (OLD.status = 'SUBMITTED'
            AND NEW.status IN ('ANALYZING', 'REJECTED'))
        OR
        (OLD.status = 'ANALYZING'
            AND NEW.status IN ('ANALYZED', 'REJECTED'))
        OR
        (OLD.status = 'ANALYZED'
            AND NEW.status IN ('COMPLETED', 'REJECTED'))
    ) THEN
        RAISE EXCEPTION
            'Invalid change transition: % -> %',
            OLD.status, NEW.status;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_change_transition
BEFORE UPDATE OF status ON change_requests
FOR EACH ROW
EXECUTE FUNCTION enforce_change_transition();

-- ------------------------------------------------------------
-- 7. Dependency cycle detection
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_dependency_graph()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    has_cycle BOOLEAN;
BEGIN
    IF EXISTS (
        SELECT 1
        FROM component_dependencies
        WHERE component_id = NEW.dependency_id
          AND dependency_id = NEW.component_id
    ) THEN
        RAISE EXCEPTION
            'Direct reverse dependency detected';
    END IF;

    WITH RECURSIVE paths(node, visited) AS (
        SELECT
            NEW.dependency_id,
            ARRAY[NEW.dependency_id]::BIGINT[]

        UNION ALL

        SELECT
            d.dependency_id,
            p.visited || d.dependency_id
        FROM paths p
        JOIN component_dependencies d
            ON d.component_id = p.node
        WHERE NOT d.dependency_id = ANY(p.visited)
    )
    SELECT EXISTS (
        SELECT 1
        FROM paths
        WHERE node = NEW.component_id
    )
    INTO has_cycle;

    IF has_cycle THEN
        RAISE EXCEPTION
            'Dependency insertion creates a circular dependency';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_dependency_cycle
BEFORE INSERT OR UPDATE ON component_dependencies
FOR EACH ROW
EXECUTE FUNCTION validate_dependency_graph();

-- ------------------------------------------------------------
-- 8. Risk calculation function
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION calculate_risk_score(
    p_severity INTEGER,
    p_probability NUMERIC,
    p_criticality criticality_level,
    p_distance INTEGER,
    p_change_type change_type,
    p_breaking BOOLEAN
)
RETURNS NUMERIC
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    criticality_weight NUMERIC;
    category_factor NUMERIC := 1;
    breaking_factor NUMERIC := 1;
    score NUMERIC;
BEGIN
    IF p_severity NOT BETWEEN 1 AND 10 THEN
        RAISE EXCEPTION 'Invalid severity';
    END IF;

    IF p_probability NOT BETWEEN 0 AND 1 THEN
        RAISE EXCEPTION 'Invalid probability';
    END IF;

    IF p_distance < 0 THEN
        RAISE EXCEPTION 'Invalid dependency distance';
    END IF;

    criticality_weight :=
        CASE p_criticality
            WHEN 'LOW' THEN 1.0
            WHEN 'MEDIUM' THEN 1.5
            WHEN 'HIGH' THEN 2.0
            WHEN 'CRITICAL' THEN 3.0
        END;

    IF p_change_type IN ('DATABASE', 'SECURITY') THEN
        category_factor := 1.2;
    END IF;

    IF p_breaking THEN
        breaking_factor := 1.25;
    END IF;

    score :=
        p_severity
        * 10
        * p_probability
        * criticality_weight
        * category_factor
        * breaking_factor
        / (1 + p_distance);

    RETURN ROUND(LEAST(100, score), 2);
END;
$$;

-- ------------------------------------------------------------
-- 9. Impact analysis procedure
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE execute_impact_analysis(
    p_change_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    change_record RECORD;
    current_analysis_id BIGINT;
BEGIN
    -- Serialize analysis attempts for a specific change.
    SELECT *
    INTO change_record
    FROM change_requests
    WHERE change_id = p_change_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request % does not exist',
            p_change_id;
    END IF;

    IF change_record.status <> 'SUBMITTED' THEN
        RAISE EXCEPTION
            'Only submitted changes can start analysis';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM change_scope
        WHERE change_id = p_change_id
    ) THEN
        RAISE EXCEPTION
            'Change request has no affected components';
    END IF;

    UPDATE change_requests
    SET status = 'ANALYZING'
    WHERE change_id = p_change_id;

    INSERT INTO analysis_runs(change_id)
    VALUES (p_change_id)
    RETURNING analysis_id INTO current_analysis_id;

    -- Reverse dependency traversal discovers all components
    -- that directly or indirectly depend on changed components.
    WITH RECURSIVE impact_tree(component_id, distance) AS (
        SELECT component_id, 0
        FROM change_scope
        WHERE change_id = p_change_id

        UNION

        SELECT
            d.component_id,
            t.distance + 1
        FROM impact_tree t
        JOIN component_dependencies d
            ON d.dependency_id = t.component_id
        WHERE t.distance < 100
    ),
    shortest_distances AS (
        SELECT
            component_id,
            MIN(distance) AS distance
        FROM impact_tree
        GROUP BY component_id
    ),
    scored AS (
        SELECT
            c.component_id,
            sd.distance,
            calculate_risk_score(
                change_record.severity,
                change_record.probability,
                c.criticality,
                sd.distance,
                change_record.type,
                change_record.breaking_change
            ) AS score
        FROM shortest_distances sd
        JOIN components c
            ON c.component_id = sd.component_id
    )
    INSERT INTO impact_assessments(
        analysis_id,
        component_id,
        dependency_distance,
        risk_score,
        level,
        explanation
    )
    SELECT
        current_analysis_id,
        s.component_id,
        s.distance,
        s.score,
        CASE
            WHEN s.score >= 70 THEN 'CRITICAL'::impact_level
            WHEN s.score >= 45 THEN 'HIGH'::impact_level
            WHEN s.score >= 25 THEN 'MEDIUM'::impact_level
            ELSE 'LOW'::impact_level
        END,
        jsonb_build_array(
            CASE
                WHEN s.distance = 0
                    THEN 'Directly changed component'
                ELSE 'Indirect dependency'
            END,
            CASE
                WHEN change_record.breaking_change
                    THEN 'Breaking change'
                ELSE 'Non-breaking change'
            END
        )
    FROM scored s;

    -- Associate validation tasks with impacted components.
    INSERT INTO validation_results(
        analysis_id,
        task_id,
        status
    )
    SELECT DISTINCT
        current_analysis_id,
        t.task_id,
        'PENDING'
    FROM validation_tasks t
    JOIN task_component_scope ts
        ON ts.task_id = t.task_id
    JOIN impact_assessments ia
        ON ia.component_id = ts.component_id
       AND ia.analysis_id = current_analysis_id
    WHERE t.repository_id = change_record.repository_id
      AND t.enabled = TRUE
    ON CONFLICT (analysis_id, task_id) DO NOTHING;

    UPDATE analysis_runs ar
    SET
        completed_at = CURRENT_TIMESTAMP,
        total_affected = (
            SELECT COUNT(*)
            FROM impact_assessments
            WHERE analysis_id = current_analysis_id
        ),
        critical_count = (
            SELECT COUNT(*)
            FROM impact_assessments
            WHERE analysis_id = current_analysis_id
              AND level = 'CRITICAL'
        ),
        high_count = (
            SELECT COUNT(*)
            FROM impact_assessments
            WHERE analysis_id = current_analysis_id
              AND level = 'HIGH'
        )
    WHERE ar.analysis_id = current_analysis_id;

    UPDATE change_requests
    SET
        status = 'ANALYZED',
        analyzed_at = CURRENT_TIMESTAMP
    WHERE change_id = p_change_id;
END;
$$;

-- ------------------------------------------------------------
-- 10. Reporting views
-- ------------------------------------------------------------

CREATE VIEW latest_change_impact AS
SELECT DISTINCT ON (ar.change_id)
    cr.external_reference,
    cr.title,
    cr.type,
    cr.status,
    ar.analysis_id,
    ar.started_at,
    ar.completed_at,
    ar.total_affected,
    ar.critical_count,
    ar.high_count
FROM analysis_runs ar
JOIN change_requests cr
    ON cr.change_id = ar.change_id
ORDER BY ar.change_id, ar.started_at DESC;

CREATE VIEW component_impact_summary AS
SELECT
    c.component_key,
    c.component_name,
    c.owner_team,
    c.criticality,
    COUNT(ia.assessment_id) AS assessment_count,
    ROUND(AVG(ia.risk_score), 2) AS average_risk,
    MAX(ia.risk_score) AS maximum_risk,
    COUNT(*) FILTER (
        WHERE ia.level = 'CRITICAL'
    ) AS critical_assessments
FROM components c
LEFT JOIN impact_assessments ia
    ON ia.component_id = c.component_id
GROUP BY
    c.component_id,
    c.component_key,
    c.component_name,
    c.owner_team,
    c.criticality;

-- ------------------------------------------------------------
-- 11. Sample repositories and components
-- ------------------------------------------------------------

INSERT INTO repositories(
    repository_name, description, owner_team
)
VALUES (
    'customer-platform',
    'Customer account and billing platform',
    'Platform Engineering'
);

INSERT INTO components(
    repository_id,
    component_key,
    component_name,
    category,
    criticality,
    owner_team,
    recovery_hours
)
SELECT
    repository_id,
    data.component_key,
    data.component_name,
    data.category,
    data.criticality::criticality_level,
    data.owner_team,
    data.recovery_hours
FROM repositories r
CROSS JOIN (
    VALUES
        ('database', 'Customer Database', 'database',
         'CRITICAL', 'Database Team', 8.0),
        ('auth', 'Authentication Service', 'service',
         'CRITICAL', 'Security Team', 6.0),
        ('api', 'Customer API', 'api',
         'HIGH', 'Backend Team', 4.0),
        ('billing', 'Billing Service', 'service',
         'HIGH', 'Finance Technology', 5.0),
        ('web', 'Customer Web Application', 'frontend',
         'MEDIUM', 'Frontend Team', 2.0),
        ('analytics', 'Analytics Platform', 'data',
         'MEDIUM', 'Data Team', 3.0),
        ('notifications', 'Notification Service', 'service',
         'LOW', 'Platform Team', 1.0)
) AS data(
    component_key,
    component_name,
    category,
    criticality,
    owner_team,
    recovery_hours
)
WHERE r.repository_name = 'customer-platform';

-- ------------------------------------------------------------
-- 12. Sample dependency relationships
-- ------------------------------------------------------------

INSERT INTO component_dependencies(
    component_id,
    dependency_id
)
SELECT dependent.component_id, dependency.component_id
FROM (
    VALUES
        ('auth', 'database'),
        ('api', 'auth'),
        ('api', 'database'),
        ('billing', 'api'),
        ('web', 'api'),
        ('web', 'auth'),
        ('analytics', 'database'),
        ('analytics', 'billing'),
        ('notifications', 'api')
) AS relations(dependent_key, dependency_key)
JOIN components dependent
    ON dependent.component_key = relations.dependent_key
JOIN components dependency
    ON dependency.component_key = relations.dependency_key;

-- ------------------------------------------------------------
-- 13. Sample change requests
-- ------------------------------------------------------------

INSERT INTO change_requests(
    external_reference,
    repository_id,
    title,
    description,
    type,
    severity,
    probability,
    breaking_change,
    requested_by
)
SELECT
    'CHG-2026-401',
    repository_id,
    'Customer database schema modification',
    'Introduce a breaking change to customer account storage',
    'DATABASE',
    9,
    0.85,
    TRUE,
    'Database Administrator'
FROM repositories
WHERE repository_name = 'customer-platform';

INSERT INTO change_requests(
    external_reference,
    repository_id,
    title,
    description,
    type,
    severity,
    probability,
    breaking_change,
    requested_by
)
SELECT
    'CHG-2026-402',
    repository_id,
    'Notification configuration adjustment',
    'Change notification retry configuration',
    'CONFIGURATION',
    3,
    0.30,
    FALSE,
    'Platform Engineer'
FROM repositories
WHERE repository_name = 'customer-platform';

INSERT INTO change_scope(change_id, component_id)
SELECT cr.change_id, c.component_id
FROM change_requests cr
JOIN components c
    ON c.repository_id = cr.repository_id
WHERE cr.external_reference = 'CHG-2026-401'
  AND c.component_key = 'database';

INSERT INTO change_scope(change_id, component_id)
SELECT cr.change_id, c.component_id
FROM change_requests cr
JOIN components c
    ON c.repository_id = cr.repository_id
WHERE cr.external_reference = 'CHG-2026-402'
  AND c.component_key = 'notifications';

-- ------------------------------------------------------------
-- 14. Validation task configuration
-- ------------------------------------------------------------

INSERT INTO validation_tasks(
    repository_id, task_name, description
)
SELECT
    repository_id,
    task_name,
    description
FROM repositories
CROSS JOIN (
    VALUES
        (
            'Database Migration Validation',
            'Verify schema migration compatibility'
        ),
        (
            'API Contract Validation',
            'Verify API compatibility with dependent services'
        ),
        (
            'Security Regression Testing',
            'Verify authentication and authorization behavior'
        ),
        (
            'Integration Regression Testing',
            'Verify cross-component integration behavior'
        )
) AS tasks(task_name, description)
WHERE repository_name = 'customer-platform';

INSERT INTO task_component_scope(task_id, component_id)
SELECT t.task_id, c.component_id
FROM validation_tasks t
JOIN repositories r
    ON r.repository_id = t.repository_id
JOIN components c
    ON c.repository_id = r.repository_id
WHERE
    (
        t.task_name = 'Database Migration Validation'
        AND c.component_key = 'database'
    )
    OR
    (
        t.task_name = 'API Contract Validation'
        AND c.component_key = 'api'
    )
    OR
    (
        t.task_name = 'Security Regression Testing'
        AND c.component_key = 'auth'
    )
    OR
    (
        t.task_name = 'Integration Regression Testing'
        AND c.component_key IN ('billing', 'web')
    );

COMMIT;

-- ------------------------------------------------------------
-- 15. Execute analysis transaction
-- ------------------------------------------------------------

BEGIN;

CALL execute_impact_analysis(
    (
        SELECT change_id
        FROM change_requests
        WHERE external_reference = 'CHG-2026-401'
    )
);

COMMIT;

-- ------------------------------------------------------------
-- 16. Retrieval and detailed reporting
-- ------------------------------------------------------------

-- A. Latest analysis of each change.
SELECT *
FROM latest_change_impact
ORDER BY started_at DESC;

-- B. Component-level impact details.
SELECT
    cr.external_reference,
    c.component_name,
    c.owner_team,
    c.criticality,
    ia.dependency_distance,
    ia.risk_score,
    ia.level,
    ia.explanation
FROM impact_assessments ia
JOIN analysis_runs ar
    ON ar.analysis_id = ia.analysis_id
JOIN change_requests cr
    ON cr.change_id = ar.change_id
JOIN components c
    ON c.component_id = ia.component_id
WHERE cr.external_reference = 'CHG-2026-401'
ORDER BY ia.risk_score DESC;

-- C. Business-owner workload.
SELECT
    c.owner_team,
    COUNT(*) AS impacted_components,
    COUNT(*) FILTER (
        WHERE ia.level = 'CRITICAL'
    ) AS critical_components,
    COUNT(*) FILTER (
        WHERE ia.level = 'HIGH'
    ) AS high_components
FROM impact_assessments ia
JOIN components c
    ON c.component_id = ia.component_id
JOIN analysis_runs ar
    ON ar.analysis_id = ia.analysis_id
WHERE ar.change_id = (
    SELECT change_id
    FROM change_requests
    WHERE external_reference = 'CHG-2026-401'
)
GROUP BY c.owner_team
ORDER BY critical_components DESC, high_components DESC;

-- D. Risk distribution.
SELECT
    level,
    COUNT(*) AS component_count,
    ROUND(AVG(risk_score), 2) AS average_risk,
    MAX(risk_score) AS highest_risk
FROM impact_assessments
GROUP BY level
ORDER BY highest_risk DESC;

-- E. Validation tasks required for affected components.
SELECT
    cr.external_reference,
    vt.task_name,
    vr.status,
    vr.execution_message
FROM validation_results vr
JOIN analysis_runs ar
    ON ar.analysis_id = vr.analysis_id
JOIN change_requests cr
    ON cr.change_id = ar.change_id
JOIN validation_tasks vt
    ON vt.task_id = vr.task_id
WHERE cr.external_reference = 'CHG-2026-401'
ORDER BY vt.task_name;

-- ------------------------------------------------------------
-- 17. CTE-based dependency exploration
-- ------------------------------------------------------------

WITH RECURSIVE dependency_tree AS (
    SELECT
        c.component_id,
        c.component_key,
        c.component_name,
        0 AS distance,
        ARRAY[c.component_id] AS visited
    FROM components c
    WHERE c.component_key = 'database'

    UNION ALL

    SELECT
        dependent.component_id,
        dependent.component_key,
        dependent.component_name,
        dt.distance + 1,
        dt.visited || dependent.component_id
    FROM dependency_tree dt
    JOIN component_dependencies d
        ON d.dependency_id = dt.component_id
    JOIN components dependent
        ON dependent.component_id = d.component_id
    WHERE NOT dependent.component_id = ANY(dt.visited)
)
SELECT
    component_key,
    component_name,
    MIN(distance) AS shortest_distance
FROM dependency_tree
GROUP BY component_key, component_name
ORDER BY shortest_distance, component_key;

-- ------------------------------------------------------------
-- 18. Validation and integrity queries
-- ------------------------------------------------------------

-- Changes without defined scope.
SELECT cr.external_reference
FROM change_requests cr
LEFT JOIN change_scope cs
    ON cs.change_id = cr.change_id
GROUP BY cr.change_id, cr.external_reference
HAVING COUNT(cs.component_id) = 0;

-- Pending validation tasks.
SELECT
    cr.external_reference,
    vt.task_name,
    vr.status
FROM validation_results vr
JOIN analysis_runs ar
    ON ar.analysis_id = vr.analysis_id
JOIN change_requests cr
    ON cr.change_id = ar.change_id
JOIN validation_tasks vt
    ON vt.task_id = vr.task_id
WHERE vr.status IN ('PENDING', 'FAILED', 'ERROR');

-- Components with the highest historical risk.
SELECT *
FROM component_impact_summary
ORDER BY maximum_risk DESC NULLS LAST;

-- ------------------------------------------------------------
-- 19. Complete a successfully analyzed change
-- ------------------------------------------------------------

-- A real deployment should require all applicable validation
-- tasks to pass before this transition.

UPDATE change_requests cr
SET status = 'COMPLETED'
WHERE cr.external_reference = 'CHG-2026-401'
  AND cr.status = 'ANALYZED'
  AND EXISTS (
      SELECT 1
      FROM analysis_runs ar
      WHERE ar.change_id = cr.change_id
        AND NOT EXISTS (
            SELECT 1
            FROM validation_results vr
            WHERE vr.analysis_id = ar.analysis_id
              AND vr.status <> 'PASSED'
        )
  );

-- The sample validation tasks remain PENDING, so the preceding
-- update intentionally leaves the change in ANALYZED state.

-- Final status inspection.
SELECT
    external_reference,
    title,
    status,
    analyzed_at
FROM change_requests
ORDER BY change_id;

-- ============================================================
-- OPERATIONAL NOTES
--
-- 1. Dependency direction is dependent component -> dependency.
-- 2. Impact propagation traverses the reverse dependency graph.
-- 3. Recursive analysis has a maximum traversal depth of 100.
-- 4. Risk scores are prioritization indicators, not probabilities.
-- 5. The procedure runs within the caller's transaction.
-- 6. Analysis history is retained through separate analysis_runs.
-- 7. Production deployment should add role-based access controls,
--    audit retention, and an approved validation execution service.
-- ============================================================
