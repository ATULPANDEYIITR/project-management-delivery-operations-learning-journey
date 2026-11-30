CREATE SCHEMA IF NOT EXISTS issue_management;

SET search_path TO issue_management, public;

-- =========================================================
-- 1. DOMAIN TYPES
-- =========================================================

CREATE TYPE issue_status AS ENUM (
    'OPEN',
    'IN_PROGRESS',
    'BLOCKED',
    'RESOLVED',
    'CLOSED',
    'REOPENED'
);

CREATE TYPE issue_priority AS ENUM (
    'CRITICAL',
    'HIGH',
    'MEDIUM',
    'LOW'
);

CREATE TYPE issue_type AS ENUM (
    'BUG',
    'TASK',
    'RISK',
    'INCIDENT',
    'CHANGE',
    'DEPENDENCY'
);

CREATE TYPE user_role AS ENUM (
    'REPORTER',
    'DEVELOPER',
    'MANAGER',
    'ADMIN'
);

-- =========================================================
-- 2. USERS AND PROJECTS
-- =========================================================

CREATE TABLE IF NOT EXISTS users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username VARCHAR(100) NOT NULL UNIQUE,
    email VARCHAR(255) NOT NULL UNIQUE,
    role user_role NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS projects (
    project_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_key VARCHAR(20) NOT NULL UNIQUE,
    project_name VARCHAR(200) NOT NULL,
    description TEXT,
    project_manager_id BIGINT REFERENCES users(user_id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (length(trim(project_name)) > 0)
);

-- =========================================================
-- 3. PROJECT ISSUES
-- =========================================================

CREATE TABLE IF NOT EXISTS issues (
    issue_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    project_id BIGINT NOT NULL
        REFERENCES projects(project_id),

    issue_key VARCHAR(40) NOT NULL UNIQUE,
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,

    issue_type issue_type NOT NULL,
    priority issue_priority NOT NULL DEFAULT 'MEDIUM',
    status issue_status NOT NULL DEFAULT 'OPEN',

    reporter_id BIGINT NOT NULL REFERENCES users(user_id),
    assignee_id BIGINT REFERENCES users(user_id),

    due_date TIMESTAMPTZ,
    resolved_at TIMESTAMPTZ,
    closed_at TIMESTAMPTZ,

    version BIGINT NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (length(trim(title)) > 0),
    CHECK (length(trim(description)) > 0),
    CHECK (version > 0),
    CHECK (
        status <> 'RESOLVED' OR resolved_at IS NOT NULL
    ),
    CHECK (
        status <> 'CLOSED' OR closed_at IS NOT NULL
    )
);

CREATE INDEX IF NOT EXISTS idx_issues_project_status
ON issues(project_id, status);

CREATE INDEX IF NOT EXISTS idx_issues_priority_status
ON issues(priority, status);

CREATE INDEX IF NOT EXISTS idx_issues_assignee_status
ON issues(assignee_id, status);

CREATE INDEX IF NOT EXISTS idx_issues_due_date
ON issues(due_date)
WHERE due_date IS NOT NULL
AND status NOT IN ('RESOLVED', 'CLOSED');

CREATE INDEX IF NOT EXISTS idx_issues_created_at
ON issues(created_at DESC);

-- =========================================================
-- 4. ISSUE DEPENDENCIES
-- =========================================================

CREATE TABLE IF NOT EXISTS issue_dependencies (
    issue_id BIGINT NOT NULL
        REFERENCES issues(issue_id) ON DELETE CASCADE,

    dependency_id BIGINT NOT NULL
        REFERENCES issues(issue_id) ON DELETE RESTRICT,

    created_by BIGINT NOT NULL REFERENCES users(user_id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (issue_id, dependency_id),

    CHECK (issue_id <> dependency_id)
);

CREATE INDEX IF NOT EXISTS idx_dependencies_reverse
ON issue_dependencies(dependency_id);

-- =========================================================
-- 5. COMMENTS
-- =========================================================

CREATE TABLE IF NOT EXISTS issue_comments (
    comment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    issue_id BIGINT NOT NULL
        REFERENCES issues(issue_id) ON DELETE CASCADE,

    author_id BIGINT NOT NULL REFERENCES users(user_id),
    message TEXT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (length(trim(message)) > 0),
    CHECK (length(message) <= 5000)
);

CREATE INDEX IF NOT EXISTS idx_comments_issue_time
ON issue_comments(issue_id, created_at DESC);

-- =========================================================
-- 6. ISSUE AUDIT HISTORY
-- =========================================================

CREATE TABLE IF NOT EXISTS issue_history (
    history_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    issue_id BIGINT NOT NULL
        REFERENCES issues(issue_id) ON DELETE RESTRICT,

    actor_id BIGINT REFERENCES users(user_id),

    action VARCHAR(50) NOT NULL,
    old_status issue_status,
    new_status issue_status,

    details JSONB NOT NULL DEFAULT '{}'::jsonb,

    occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_history_issue_time
ON issue_history(issue_id, occurred_at DESC);

CREATE INDEX IF NOT EXISTS idx_history_action
ON issue_history(action, occurred_at DESC);

-- =========================================================
-- 7. PROJECT ISSUE TRANSITION POLICY
-- =========================================================

CREATE TABLE IF NOT EXISTS allowed_transitions (
    current_status issue_status NOT NULL,
    next_status issue_status NOT NULL,
    PRIMARY KEY (current_status, next_status)
);

INSERT INTO allowed_transitions VALUES
('OPEN', 'IN_PROGRESS'),
('OPEN', 'BLOCKED'),
('OPEN', 'CLOSED'),
('IN_PROGRESS', 'BLOCKED'),
('IN_PROGRESS', 'RESOLVED'),
('IN_PROGRESS', 'OPEN'),
('BLOCKED', 'IN_PROGRESS'),
('BLOCKED', 'OPEN'),
('BLOCKED', 'CLOSED'),
('RESOLVED', 'CLOSED'),
('RESOLVED', 'REOPENED'),
('CLOSED', 'REOPENED'),
('REOPENED', 'IN_PROGRESS'),
('REOPENED', 'BLOCKED'),
('REOPENED', 'CLOSED')
ON CONFLICT DO NOTHING;

-- =========================================================
-- 8. STATUS VALIDATION AND AUDIT TRIGGER
-- =========================================================

CREATE OR REPLACE FUNCTION validate_issue_update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.version <> OLD.version THEN
        RAISE EXCEPTION
            'Version is managed by the database';
    END IF;

    IF NEW.issue_id <> OLD.issue_id
       OR NEW.project_id <> OLD.project_id
       OR NEW.issue_key <> OLD.issue_key
       OR NEW.reporter_id <> OLD.reporter_id
       OR NEW.created_at <> OLD.created_at THEN

        RAISE EXCEPTION 'Immutable issue identity fields cannot change';
    END IF;

    IF NEW.status IS DISTINCT FROM OLD.status THEN
        IF NOT EXISTS (
            SELECT 1
            FROM allowed_transitions
            WHERE current_status = OLD.status
              AND next_status = NEW.status
        ) THEN
            RAISE EXCEPTION
                'Invalid issue transition: % -> %',
                OLD.status, NEW.status;
        END IF;

        IF NEW.status = 'IN_PROGRESS' THEN

            IF NEW.assignee_id IS NULL THEN
                RAISE EXCEPTION
                    'An issue must be assigned before work starts';
            END IF;

            IF EXISTS (
                SELECT 1
                FROM issue_dependencies d
                JOIN issues dependency
                  ON dependency.issue_id = d.dependency_id
                WHERE d.issue_id = OLD.issue_id
                  AND dependency.status NOT IN ('RESOLVED', 'CLOSED')
            ) THEN
                RAISE EXCEPTION
                    'Unresolved dependencies prevent issue execution';
            END IF;
        END IF;

        IF NEW.status = 'RESOLVED' THEN
            NEW.resolved_at = CURRENT_TIMESTAMP;
        END IF;

        IF NEW.status = 'REOPENED' THEN
            NEW.resolved_at = NULL;
            NEW.closed_at = NULL;
        END IF;

        IF NEW.status = 'CLOSED' THEN
            NEW.closed_at = CURRENT_TIMESTAMP;
        END IF;
    END IF;

    NEW.version := OLD.version + 1;
    NEW.updated_at := CURRENT_TIMESTAMP;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_issue_update ON issues;

CREATE TRIGGER trg_validate_issue_update
BEFORE UPDATE ON issues
FOR EACH ROW
EXECUTE FUNCTION validate_issue_update();

CREATE OR REPLACE FUNCTION audit_issue_update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_actor BIGINT;
BEGIN
    v_actor := NULLIF(
        current_setting('issue_management.actor_id', TRUE),
        ''
    )::BIGINT;

    INSERT INTO issue_history (
        issue_id,
        actor_id,
        action,
        old_status,
        new_status,
        details
    )
    VALUES (
        NEW.issue_id,
        v_actor,
        CASE
            WHEN NEW.status IS DISTINCT FROM OLD.status
            THEN 'STATUS_CHANGED'
            ELSE 'ISSUE_UPDATED'
        END,
        OLD.status,
        NEW.status,
        jsonb_build_object(
            'old_version', OLD.version,
            'new_version', NEW.version,
            'old_assignee', OLD.assignee_id,
            'new_assignee', NEW.assignee_id,
            'title', NEW.title
        )
    );

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_issue_update ON issues;

CREATE TRIGGER trg_audit_issue_update
AFTER UPDATE ON issues
FOR EACH ROW
EXECUTE FUNCTION audit_issue_update();

CREATE OR REPLACE FUNCTION audit_issue_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_actor BIGINT;
BEGIN
    v_actor := NULLIF(
        current_setting('issue_management.actor_id', TRUE),
        ''
    )::BIGINT;

    INSERT INTO issue_history (
        issue_id,
        actor_id,
        action,
        new_status,
        details
    )
    VALUES (
        NEW.issue_id,
        v_actor,
        'ISSUE_CREATED',
        NEW.status,
        jsonb_build_object(
            'issue_key', NEW.issue_key,
            'priority', NEW.priority
        )
    );

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_issue_insert ON issues;

CREATE TRIGGER trg_audit_issue_insert
AFTER INSERT ON issues
FOR EACH ROW
EXECUTE FUNCTION audit_issue_insert();

-- =========================================================
-- 9. DEPENDENCY CYCLE PREVENTION
-- =========================================================

CREATE OR REPLACE FUNCTION prevent_dependency_cycle()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    cycle_found BOOLEAN;
BEGIN
    WITH RECURSIVE dependency_path(issue_id) AS (
        SELECT NEW.dependency_id

        UNION

        SELECT d.dependency_id
        FROM issue_dependencies d
        JOIN dependency_path p
          ON d.issue_id = p.issue_id
    )
    SELECT EXISTS (
        SELECT 1
        FROM dependency_path
        WHERE issue_id = NEW.issue_id
    )
    INTO cycle_found;

    IF cycle_found THEN
        RAISE EXCEPTION
            'Circular issue dependency detected';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dependency_cycle
ON issue_dependencies;

CREATE TRIGGER trg_dependency_cycle
BEFORE INSERT ON issue_dependencies
FOR EACH ROW
EXECUTE FUNCTION prevent_dependency_cycle();

-- =========================================================
-- 10. ISSUE ASSIGNMENT VALIDATION
-- =========================================================

CREATE OR REPLACE FUNCTION validate_issue_assignee()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    assignee_role user_role;
    assignee_active BOOLEAN;
BEGIN
    IF NEW.assignee_id IS NULL THEN
        RETURN NEW;
    END IF;

    SELECT role, is_active
    INTO assignee_role, assignee_active
    FROM users
    WHERE user_id = NEW.assignee_id;

    IF NOT FOUND OR NOT assignee_active THEN
        RAISE EXCEPTION 'Assignee is unavailable';
    END IF;

    IF assignee_role NOT IN ('DEVELOPER', 'MANAGER') THEN
        RAISE EXCEPTION 'User is not eligible for assignment';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_assignee ON issues;

CREATE TRIGGER trg_validate_assignee
BEFORE INSERT OR UPDATE OF assignee_id ON issues
FOR EACH ROW
EXECUTE FUNCTION validate_issue_assignee();

-- =========================================================
-- 11. ISSUE DEPENDENCY PROCEDURE
-- =========================================================

CREATE OR REPLACE PROCEDURE add_issue_dependency(
    p_issue_id BIGINT,
    p_dependency_id BIGINT,
    p_actor_id BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM users
        WHERE user_id = p_actor_id
          AND is_active
          AND role IN ('MANAGER', 'ADMIN')
    ) THEN
        RAISE EXCEPTION 'Dependency management permission denied';
    END IF;

    INSERT INTO issue_dependencies (
        issue_id,
        dependency_id,
        created_by
    )
    VALUES (
        p_issue_id,
        p_dependency_id,
        p_actor_id
    );
END;
$$;

-- =========================================================
-- 12. COMMENT PROCEDURE
-- =========================================================

CREATE OR REPLACE PROCEDURE add_issue_comment(
    p_issue_id BIGINT,
    p_author_id BIGINT,
    p_message TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM users
        WHERE user_id = p_author_id
          AND is_active
    ) THEN
        RAISE EXCEPTION 'Invalid comment author';
    END IF;

    IF length(trim(p_message)) = 0
       OR length(p_message) > 5000 THEN
        RAISE EXCEPTION 'Invalid comment message';
    END IF;

    IF EXISTS (
        SELECT 1 FROM issues
        WHERE issue_id = p_issue_id
          AND status = 'CLOSED'
    ) THEN
        RAISE EXCEPTION 'Cannot comment on a closed issue';
    END IF;

    INSERT INTO issue_comments (
        issue_id,
        author_id,
        message
    )
    VALUES (
        p_issue_id,
        p_author_id,
        trim(p_message)
    );

    INSERT INTO issue_history (
        issue_id,
        actor_id,
        action,
        details
    )
    VALUES (
        p_issue_id,
        p_author_id,
        'COMMENT_ADDED',
        jsonb_build_object('message_length', length(p_message))
    );
END;
$$;

-- =========================================================
-- 13. REPORTING VIEW
-- =========================================================

CREATE OR REPLACE VIEW issue_management_report AS
SELECT
    p.project_key,
    p.project_name,
    i.issue_id,
    i.issue_key,
    i.title,
    i.issue_type,
    i.priority,
    i.status,
    reporter.username AS reporter,
    assignee.username AS assignee,
    i.due_date,
    i.created_at,
    i.updated_at,
    CASE
        WHEN i.due_date < CURRENT_TIMESTAMP
         AND i.status NOT IN ('RESOLVED', 'CLOSED')
        THEN TRUE
        ELSE FALSE
    END AS is_overdue
FROM issues i
JOIN projects p
  ON p.project_id = i.project_id
JOIN users reporter
  ON reporter.user_id = i.reporter_id
LEFT JOIN users assignee
  ON assignee.user_id = i.assignee_id;

-- =========================================================
-- 14. ELIGIBILITY FUNCTION
-- =========================================================

CREATE OR REPLACE FUNCTION is_issue_eligible(
    p_issue_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_status issue_status;
    v_assignee BIGINT;
    v_unresolved BIGINT;
BEGIN
    SELECT status, assignee_id
    INTO v_status, v_assignee
    FROM issues
    WHERE issue_id = p_issue_id;

    IF NOT FOUND THEN
        RETURN FALSE;
    END IF;

    IF v_status NOT IN ('OPEN', 'REOPENED', 'BLOCKED') THEN
        RETURN FALSE;
    END IF;

    IF v_assignee IS NULL THEN
        RETURN FALSE;
    END IF;

    SELECT COUNT(*)
    INTO v_unresolved
    FROM issue_dependencies d
    JOIN issues dependency
      ON dependency.issue_id = d.dependency_id
    WHERE d.issue_id = p_issue_id
      AND dependency.status NOT IN ('RESOLVED', 'CLOSED');

    RETURN v_unresolved = 0;
END;
$$;

-- =========================================================
-- 15. SAMPLE DATA
-- =========================================================

INSERT INTO users (username, email, role)
VALUES
('project_manager', 'manager@example.org', 'MANAGER'),
('developer_one', 'developer@example.org', 'DEVELOPER'),
('reporter_one', 'reporter@example.org', 'REPORTER'),
('developer_two', 'developer2@example.org', 'DEVELOPER')
ON CONFLICT DO NOTHING;

INSERT INTO projects (
    project_key,
    project_name,
    description,
    project_manager_id
)
SELECT
    'OPS',
    'Operations Platform',
    'Enterprise operations and incident management.',
    user_id
FROM users
WHERE username = 'project_manager'
ON CONFLICT DO NOTHING;

-- =========================================================
-- 16. SAMPLE ISSUE TRANSACTION
-- =========================================================

BEGIN;

SELECT set_config(
    'issue_management.actor_id',
    user_id::TEXT,
    TRUE
)
FROM users
WHERE username = 'reporter_one';

INSERT INTO issues (
    project_id,
    issue_key,
    title,
    description,
    issue_type,
    priority,
    reporter_id,
    due_date
)
SELECT
    p.project_id,
    'OPS-001',
    'Production database outage',
    'Application cannot connect to PostgreSQL.',
    'INCIDENT',
    'CRITICAL',
    u.user_id,
    CURRENT_TIMESTAMP + INTERVAL '1 day'
FROM projects p
CROSS JOIN users u
WHERE p.project_key = 'OPS'
  AND u.username = 'reporter_one';

INSERT INTO issues (
    project_id,
    issue_key,
    title,
    description,
    issue_type,
    priority,
    reporter_id
)
SELECT
    p.project_id,
    'OPS-002',
    'Implement database monitoring',
    'Introduce database health checks and alerting.',
    'TASK',
    'HIGH',
    u.user_id
FROM projects p
CROSS JOIN users u
WHERE p.project_key = 'OPS'
  AND u.username = 'reporter_one';

INSERT INTO issues (
    project_id,
    issue_key,
    title,
    description,
    issue_type,
    priority,
    reporter_id,
    assignee_id,
    due_date
)
SELECT
    p.project_id,
    'OPS-003',
    'Improve deployment documentation',
    'Document deployment and recovery procedures.',
    'TASK',
    'MEDIUM',
    reporter.user_id,
    developer.user_id,
    CURRENT_TIMESTAMP - INTERVAL '2 days'
FROM projects p
CROSS JOIN users reporter
CROSS JOIN users developer
WHERE p.project_key = 'OPS'
  AND reporter.username = 'reporter_one'
  AND developer.username = 'developer_two';

UPDATE issues
SET assignee_id = (
    SELECT user_id
    FROM users
    WHERE username = 'developer_one'
)
WHERE issue_key IN ('OPS-001', 'OPS-002');

COMMIT;

-- =========================================================
-- 17. DEPENDENCY RELATIONSHIP
-- =========================================================

BEGIN;

CALL add_issue_dependency(
    (SELECT issue_id FROM issues WHERE issue_key = 'OPS-002'),
    (SELECT issue_id FROM issues WHERE issue_key = 'OPS-001'),
    (SELECT user_id FROM users WHERE username = 'project_manager')
);

COMMIT;

-- =========================================================
-- 18. STATUS WORKFLOW PROCESSING
-- =========================================================

BEGIN;

SELECT set_config(
    'issue_management.actor_id',
    user_id::TEXT,
    TRUE
)
FROM users
WHERE username = 'developer_one';

UPDATE issues
SET status = 'IN_PROGRESS'
WHERE issue_key = 'OPS-001';

UPDATE issues
SET status = 'RESOLVED'
WHERE issue_key = 'OPS-001';

UPDATE issues
SET status = 'CLOSED'
WHERE issue_key = 'OPS-001';

-- The dependency is now resolved, so OPS-002 can start.
UPDATE issues
SET status = 'IN_PROGRESS'
WHERE issue_key = 'OPS-002';

COMMIT;

-- =========================================================
-- 19. COMMENT PROCESSING
-- =========================================================

BEGIN;

CALL add_issue_comment(
    (SELECT issue_id FROM issues WHERE issue_key = 'OPS-001'),
    (SELECT user_id FROM users WHERE username = 'developer_one'),
    'Database connectivity has been restored and verified.'
);

COMMIT;

-- =========================================================
-- 20. RETRIEVAL QUERIES
-- =========================================================

-- Retrieve every issue with its project and assignee.
SELECT *
FROM issue_management_report
ORDER BY created_at DESC;

-- Retrieve critical unresolved issues.
SELECT
    issue_key,
    title,
    priority,
    status,
    assignee
FROM issue_management_report
WHERE priority = 'CRITICAL'
  AND status NOT IN ('RESOLVED', 'CLOSED');

-- Retrieve all comments for an issue.
SELECT
    c.comment_id,
    i.issue_key,
    u.username,
    c.message,
    c.created_at
FROM issue_comments c
JOIN issues i ON i.issue_id = c.issue_id
JOIN users u ON u.user_id = c.author_id
WHERE i.issue_key = 'OPS-001'
ORDER BY c.created_at;

-- =========================================================
-- 21. VALIDATION QUERIES
-- =========================================================

-- Detect overdue unresolved issues.
SELECT
    issue_key,
    title,
    due_date,
    status
FROM issue_management_report
WHERE is_overdue = TRUE;

-- Find unresolved dependencies.
SELECT
    parent.issue_key AS issue,
    dependency.issue_key AS dependency,
    dependency.status AS dependency_status
FROM issue_dependencies d
JOIN issues parent
  ON parent.issue_id = d.issue_id
JOIN issues dependency
  ON dependency.issue_id = d.dependency_id
WHERE dependency.status NOT IN ('RESOLVED', 'CLOSED');

-- Determine execution eligibility.
SELECT
    issue_key,
    status,
    assignee_id,
    is_issue_eligible(issue_id) AS eligible_for_execution
FROM issues
ORDER BY issue_id;

-- =========================================================
-- 22. AGGREGATION AND PERFORMANCE REPORTING
-- =========================================================

-- Status distribution.
SELECT
    project_id,
    status,
    COUNT(*) AS issue_count
FROM issues
GROUP BY project_id, status
ORDER BY project_id, status;

-- Priority distribution.
SELECT
    priority,
    COUNT(*) AS issue_count
FROM issues
GROUP BY priority
ORDER BY COUNT(*) DESC;

-- Assignee workload.
SELECT
    u.username,
    COUNT(i.issue_id) AS active_issues,
    COUNT(*) FILTER (
        WHERE i.priority = 'CRITICAL'
    ) AS critical_issues
FROM users u
LEFT JOIN issues i
  ON i.assignee_id = u.user_id
 AND i.status NOT IN ('RESOLVED', 'CLOSED')
GROUP BY u.user_id, u.username
ORDER BY active_issues DESC;

-- Average resolution time in hours.
SELECT
    issue_type,
    COUNT(*) AS resolved_count,
    ROUND(
        AVG(
            EXTRACT(EPOCH FROM (resolved_at - created_at)) / 3600
        )::NUMERIC,
        2
    ) AS average_resolution_hours
FROM issues
WHERE resolved_at IS NOT NULL
GROUP BY issue_type;

-- =========================================================
-- 23. CTE-BASED ISSUE PRIORITIZATION
-- =========================================================

WITH priority_weights AS (
    SELECT *
    FROM (
        VALUES
            ('CRITICAL'::issue_priority, 100),
            ('HIGH'::issue_priority, 75),
            ('MEDIUM'::issue_priority, 50),
            ('LOW'::issue_priority, 25)
    ) AS weights(priority, score)
),
issue_scores AS (
    SELECT
        i.issue_id,
        i.issue_key,
        i.title,
        i.status,
        i.priority,
        p.score,
        CASE
            WHEN i.due_date < CURRENT_TIMESTAMP
             AND i.status NOT IN ('RESOLVED', 'CLOSED')
            THEN 30
            ELSE 0
        END AS overdue_score
    FROM issues i
    JOIN priority_weights p
      ON p.priority = i.priority
)
SELECT
    issue_key,
    title,
    status,
    priority,
    score + overdue_score AS total_priority_score
FROM issue_scores
WHERE status NOT IN ('RESOLVED', 'CLOSED')
ORDER BY total_priority_score DESC, issue_id;

-- =========================================================
-- 24. AUDIT REPORT
-- =========================================================

SELECT
    i.issue_key,
    h.action,
    h.old_status,
    h.new_status,
    u.username AS actor,
    h.details,
    h.occurred_at
FROM issue_history h
JOIN issues i
  ON i.issue_id = h.issue_id
LEFT JOIN users u
  ON u.user_id = h.actor_id
ORDER BY h.occurred_at DESC;

-- =========================================================
-- 25. VALIDATION FAILURE EXAMPLES
-- Execute separately when testing exception behavior.
-- =========================================================

-- Invalid transition:
-- UPDATE issues
-- SET status = 'OPEN'
-- WHERE issue_key = 'OPS-001';

-- Invalid assignment:
-- UPDATE issues
-- SET assignee_id = (
--     SELECT user_id FROM users
--     WHERE username = 'reporter_one'
-- )
-- WHERE issue_key = 'OPS-002';

-- Circular dependency:
-- CALL add_issue_dependency(
--     (SELECT issue_id FROM issues WHERE issue_key = 'OPS-001'),
--     (SELECT issue_id FROM issues WHERE issue_key = 'OPS-002'),
--     (SELECT user_id FROM users WHERE username = 'project_manager')
-- );

-- Stale version update:
-- UPDATE issues
-- SET status = 'REOPENED'
-- WHERE issue_key = 'OPS-001'
--   AND version = 1;

-- =========================================================
-- 26. TRANSACTIONAL FAILURE HANDLING
-- =========================================================

-- This transaction demonstrates atomic rollback.
-- The exception aborts the transaction, preventing partial updates.

-- BEGIN;
-- UPDATE issues
-- SET priority = 'HIGH'
-- WHERE issue_key = 'OPS-003';
--
-- UPDATE issues
-- SET status = 'RESOLVED'
-- WHERE issue_key = 'OPS-003';
--
-- ROLLBACK;

-- =========================================================
-- 27. FINAL PROJECT DASHBOARD
-- =========================================================

SELECT
    p.project_key,
    p.project_name,
    COUNT(i.issue_id) AS total_issues,

    COUNT(*) FILTER (
        WHERE i.status = 'OPEN'
    ) AS open_issues,

    COUNT(*) FILTER (
        WHERE i.status = 'IN_PROGRESS'
    ) AS in_progress_issues,

    COUNT(*) FILTER (
        WHERE i.status = 'BLOCKED'
    ) AS blocked_issues,

    COUNT(*) FILTER (
        WHERE i.status = 'RESOLVED'
    ) AS resolved_issues,

    COUNT(*) FILTER (
        WHERE i.status = 'CLOSED'
    ) AS closed_issues,

    COUNT(*) FILTER (
        WHERE i.priority = 'CRITICAL'
          AND i.status NOT IN ('RESOLVED', 'CLOSED')
    ) AS active_critical_issues,

    COUNT(*) FILTER (
        WHERE i.due_date < CURRENT_TIMESTAMP
          AND i.status NOT IN ('RESOLVED', 'CLOSED')
    ) AS overdue_issues

FROM projects p
LEFT JOIN issues i
  ON i.project_id = p.project_id
GROUP BY p.project_id, p.project_key, p.project_name
ORDER BY p.project_key;
