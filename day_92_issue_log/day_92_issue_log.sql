-- =========================================================
-- ISSUE LOG MANAGEMENT DATABASE
-- PostgreSQL 15+
--
-- Domain:
-- Repositories / Projects
--     -> Users
--     -> Issues
--     -> Assignments
--     -> Comments
--     -> Status History
--     -> Audit Events
--     -> SLA Policies
--     -> Notifications
--     -> Reporting
--
-- All timestamps use TIMESTAMPTZ.
-- =========================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS issue_management;

SET search_path TO issue_management, public;

-- ---------------------------------------------------------
-- ENUM TYPES
-- ---------------------------------------------------------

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

CREATE TYPE issue_severity AS ENUM (
    'CRITICAL',
    'MAJOR',
    'MINOR',
    'TRIVIAL'
);

CREATE TYPE issue_category AS ENUM (
    'BUG',
    'SECURITY',
    'PERFORMANCE',
    'INFRASTRUCTURE',
    'REQUIREMENT',
    'DOCUMENTATION',
    'OTHER'
);

CREATE TYPE user_role AS ENUM (
    'REPORTER',
    'DEVELOPER',
    'PROJECT_MANAGER',
    'SECURITY_AUDITOR',
    'ADMINISTRATOR'
);

CREATE TYPE audit_action AS ENUM (
    'CREATED',
    'ASSIGNED',
    'STATUS_CHANGED',
    'PRIORITY_CHANGED',
    'COMMENT_ADDED',
    'TAG_ADDED',
    'UPDATED'
);

-- ---------------------------------------------------------
-- USERS
-- ---------------------------------------------------------

CREATE TABLE users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    email VARCHAR(254) NOT NULL UNIQUE,
    full_name VARCHAR(150) NOT NULL,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT users_email_valid
        CHECK (
            email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$'
        ),

    CONSTRAINT users_name_nonempty
        CHECK (LENGTH(TRIM(full_name)) > 0)
);

CREATE TABLE user_roles (
    user_id BIGINT NOT NULL
        REFERENCES users(user_id),

    role user_role NOT NULL,

    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (user_id, role)
);

-- ---------------------------------------------------------
-- PROJECTS
-- ---------------------------------------------------------

CREATE TABLE projects (
    project_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    project_key VARCHAR(30) NOT NULL UNIQUE,

    project_name VARCHAR(150) NOT NULL,

    description TEXT,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT project_key_valid
        CHECK (project_key ~ '^[A-Z][A-Z0-9_-]{1,29}$')
);

-- ---------------------------------------------------------
-- ISSUE RECORDS
-- ---------------------------------------------------------

CREATE TABLE issues (
    issue_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    issue_key VARCHAR(40) NOT NULL UNIQUE,

    project_id BIGINT NOT NULL
        REFERENCES projects(project_id),

    title VARCHAR(200) NOT NULL,

    description TEXT NOT NULL,

    category issue_category NOT NULL,

    priority issue_priority NOT NULL DEFAULT 'MEDIUM',

    severity issue_severity NOT NULL DEFAULT 'MINOR',

    status issue_status NOT NULL DEFAULT 'OPEN',

    reporter_id BIGINT NOT NULL
        REFERENCES users(user_id),

    assignee_id BIGINT
        REFERENCES users(user_id),

    due_at TIMESTAMPTZ,

    resolved_at TIMESTAMPTZ,

    closed_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    version BIGINT NOT NULL DEFAULT 1,

    CONSTRAINT issue_title_nonempty
        CHECK (LENGTH(TRIM(title)) > 0),

    CONSTRAINT issue_description_nonempty
        CHECK (LENGTH(TRIM(description)) > 0),

    CONSTRAINT issue_version_positive
        CHECK (version > 0),

    CONSTRAINT issue_due_date_valid
        CHECK (due_at IS NULL OR due_at >= created_at),

    CONSTRAINT issue_resolved_date_valid
        CHECK (
            resolved_at IS NULL
            OR resolved_at >= created_at
        ),

    CONSTRAINT issue_closed_date_valid
        CHECK (
            closed_at IS NULL
            OR closed_at >= created_at
        )
);

-- ---------------------------------------------------------
-- ISSUE TAGS
-- ---------------------------------------------------------

CREATE TABLE issue_tags (
    issue_id BIGINT NOT NULL
        REFERENCES issues(issue_id) ON DELETE CASCADE,

    tag VARCHAR(50) NOT NULL,

    PRIMARY KEY (issue_id, tag),

    CONSTRAINT issue_tag_nonempty
        CHECK (LENGTH(TRIM(tag)) > 0)
);

-- ---------------------------------------------------------
-- COMMENTS AND DISCUSSIONS
-- ---------------------------------------------------------

CREATE TABLE issue_comments (
    comment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    issue_id BIGINT NOT NULL
        REFERENCES issues(issue_id),

    author_id BIGINT NOT NULL
        REFERENCES users(user_id),

    message TEXT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    edited_at TIMESTAMPTZ,

    CONSTRAINT comment_nonempty
        CHECK (LENGTH(TRIM(message)) > 0)
);

-- ---------------------------------------------------------
-- STATUS HISTORY
-- ---------------------------------------------------------

CREATE TABLE issue_status_history (
    history_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    issue_id BIGINT NOT NULL
        REFERENCES issues(issue_id),

    previous_status issue_status,

    new_status issue_status NOT NULL,

    changed_by BIGINT NOT NULL
        REFERENCES users(user_id),

    reason TEXT,

    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ---------------------------------------------------------
-- GENERAL AUDIT LOG
-- ---------------------------------------------------------

CREATE TABLE issue_audit_log (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    issue_id BIGINT NOT NULL
        REFERENCES issues(issue_id),

    actor_id BIGINT NOT NULL
        REFERENCES users(user_id),

    action audit_action NOT NULL,

    field_name VARCHAR(100),

    old_value TEXT,

    new_value TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ---------------------------------------------------------
-- SLA POLICY
-- ---------------------------------------------------------

CREATE TABLE sla_policies (
    sla_policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    project_id BIGINT
        REFERENCES projects(project_id),

    priority issue_priority NOT NULL,

    response_hours INTEGER NOT NULL,

    resolution_hours INTEGER NOT NULL,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT sla_response_positive
        CHECK (response_hours > 0),

    CONSTRAINT sla_resolution_valid
        CHECK (resolution_hours >= response_hours)
);

CREATE UNIQUE INDEX uq_active_project_sla
ON sla_policies(project_id, priority)
WHERE active AND project_id IS NOT NULL;

CREATE UNIQUE INDEX uq_active_global_sla
ON sla_policies(priority)
WHERE active AND project_id IS NULL;

-- ---------------------------------------------------------
-- NOTIFICATIONS
-- ---------------------------------------------------------

CREATE TABLE issue_notifications (
    notification_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    issue_id BIGINT NOT NULL
        REFERENCES issues(issue_id),

    recipient_id BIGINT NOT NULL
        REFERENCES users(user_id),

    event_type VARCHAR(50) NOT NULL,

    message TEXT NOT NULL,

    delivered_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (
        issue_id,
        recipient_id,
        event_type,
        created_at
    )
);

-- ---------------------------------------------------------
-- INDEXES
-- ---------------------------------------------------------

CREATE INDEX idx_issues_project
ON issues(project_id);

CREATE INDEX idx_issues_status
ON issues(status);

CREATE INDEX idx_issues_priority
ON issues(priority);

CREATE INDEX idx_issues_category
ON issues(category);

CREATE INDEX idx_issues_assignee
ON issues(assignee_id);

CREATE INDEX idx_issues_reporter
ON issues(reporter_id);

CREATE INDEX idx_issues_created
ON issues(created_at DESC);

CREATE INDEX idx_issues_due
ON issues(due_at)
WHERE due_at IS NOT NULL;

CREATE INDEX idx_issues_active
ON issues(priority, created_at)
WHERE status NOT IN ('RESOLVED', 'CLOSED');

CREATE INDEX idx_comments_issue_time
ON issue_comments(issue_id, created_at DESC);

CREATE INDEX idx_history_issue_time
ON issue_status_history(issue_id, changed_at DESC);

CREATE INDEX idx_audit_issue_time
ON issue_audit_log(issue_id, created_at DESC);

-- ---------------------------------------------------------
-- LIFECYCLE VALIDATION FUNCTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_issue_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF NOT (
        (OLD.status = 'OPEN'
            AND NEW.status IN (
                'IN_PROGRESS', 'BLOCKED', 'CLOSED'
            ))
        OR
        (OLD.status = 'IN_PROGRESS'
            AND NEW.status IN (
                'BLOCKED', 'RESOLVED', 'OPEN'
            ))
        OR
        (OLD.status = 'BLOCKED'
            AND NEW.status IN (
                'IN_PROGRESS', 'OPEN', 'CLOSED'
            ))
        OR
        (OLD.status = 'RESOLVED'
            AND NEW.status IN (
                'CLOSED', 'REOPENED'
            ))
        OR
        (OLD.status = 'CLOSED'
            AND NEW.status = 'REOPENED')
        OR
        (OLD.status = 'REOPENED'
            AND NEW.status IN (
                'IN_PROGRESS', 'BLOCKED', 'CLOSED'
            ))
    ) THEN
        RAISE EXCEPTION
            'Invalid issue transition: % -> %',
            OLD.status,
            NEW.status;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_issue_transition
BEFORE UPDATE OF status ON issues
FOR EACH ROW
EXECUTE FUNCTION validate_issue_transition();

-- ---------------------------------------------------------
-- ISSUE AUDIT AND VERSION TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION audit_issue_update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = NOW();
    NEW.version = OLD.version + 1;

    IF NEW.status = 'RESOLVED'
       AND OLD.status <> 'RESOLVED' THEN

        NEW.resolved_at = NOW();
    END IF;

    IF NEW.status = 'CLOSED'
       AND OLD.status <> 'CLOSED' THEN

        NEW.closed_at = NOW();
    END IF;

    IF NEW.status = 'REOPENED'
       AND OLD.status <> 'REOPENED' THEN

        NEW.resolved_at = NULL;
        NEW.closed_at = NULL;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_issue_audit_update
BEFORE UPDATE ON issues
FOR EACH ROW
EXECUTE FUNCTION audit_issue_update();

-- ---------------------------------------------------------
-- STATUS HISTORY TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION record_status_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    actor BIGINT;
BEGIN
    IF NEW.status IS DISTINCT FROM OLD.status THEN

        actor := COALESCE(
            NULLIF(
                current_setting(
                    'issue_management.actor_id',
                    TRUE
                ),
                ''
            )::BIGINT,
            NEW.reporter_id
        );

        INSERT INTO issue_status_history (
            issue_id,
            previous_status,
            new_status,
            changed_by,
            reason
        )
        VALUES (
            NEW.issue_id,
            OLD.status,
            NEW.status,
            actor,
            'Status updated'
        );

        INSERT INTO issue_audit_log (
            issue_id,
            actor_id,
            action,
            field_name,
            old_value,
            new_value
        )
        VALUES (
            NEW.issue_id,
            actor,
            'STATUS_CHANGED',
            'status',
            OLD.status::TEXT,
            NEW.status::TEXT
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_record_status_change
AFTER UPDATE OF status ON issues
FOR EACH ROW
EXECUTE FUNCTION record_status_change();

-- ---------------------------------------------------------
-- ISSUE CREATION AUDIT TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION record_issue_creation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO issue_audit_log (
        issue_id,
        actor_id,
        action,
        field_name,
        old_value,
        new_value
    )
    VALUES (
        NEW.issue_id,
        NEW.reporter_id,
        'CREATED',
        'status',
        NULL,
        NEW.status::TEXT
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_record_issue_creation
AFTER INSERT ON issues
FOR EACH ROW
EXECUTE FUNCTION record_issue_creation();

-- ---------------------------------------------------------
-- ASSIGNMENT VALIDATION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_issue_assignee()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.assignee_id IS NOT NULL THEN

        IF NOT EXISTS (
            SELECT 1
            FROM users
            WHERE user_id = NEW.assignee_id
              AND active = TRUE
        ) THEN
            RAISE EXCEPTION
                'Assignee must be an active user';
        END IF;

        IF NOT EXISTS (
            SELECT 1
            FROM user_roles
            WHERE user_id = NEW.assignee_id
              AND role IN (
                  'DEVELOPER',
                  'PROJECT_MANAGER',
                  'SECURITY_AUDITOR',
                  'ADMINISTRATOR'
              )
        ) THEN
            RAISE EXCEPTION
                'User does not have an eligible assignment role';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_issue_assignee
BEFORE INSERT OR UPDATE OF assignee_id ON issues
FOR EACH ROW
EXECUTE FUNCTION validate_issue_assignee();

-- ---------------------------------------------------------
-- COMMENT AUDIT TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION record_comment_audit()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO issue_audit_log (
        issue_id,
        actor_id,
        action,
        field_name,
        new_value
    )
    VALUES (
        NEW.issue_id,
        NEW.author_id,
        'COMMENT_ADDED',
        'comment_id',
        NEW.comment_id::TEXT
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_comment_audit
AFTER INSERT ON issue_comments
FOR EACH ROW
EXECUTE FUNCTION record_comment_audit();

-- ---------------------------------------------------------
-- ISSUE CREATION PROCEDURE
-- ---------------------------------------------------------

CREATE OR REPLACE PROCEDURE create_issue(
    p_project_id BIGINT,
    p_title VARCHAR,
    p_description TEXT,
    p_category issue_category,
    p_priority issue_priority,
    p_severity issue_severity,
    p_reporter_id BIGINT,
    p_assignee_id BIGINT,
    p_due_at TIMESTAMPTZ,
    INOUT p_created_issue_id BIGINT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    generated_id BIGINT;
    generated_key VARCHAR(40);
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM projects
        WHERE project_id = p_project_id
          AND active = TRUE
    ) THEN
        RAISE EXCEPTION 'Project is inactive or does not exist';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM users
        WHERE user_id = p_reporter_id
          AND active = TRUE
    ) THEN
        RAISE EXCEPTION 'Invalid or inactive reporter';
    END IF;

    IF p_title IS NULL OR LENGTH(TRIM(p_title)) = 0 THEN
        RAISE EXCEPTION 'Issue title cannot be empty';
    END IF;

    generated_key :=
        'ISS-' ||
        TO_CHAR(CURRENT_DATE, 'YYYYMMDD') ||
        '-' ||
        NEXTVAL(
            'issue_management.issue_key_sequence'
        )::TEXT;

    INSERT INTO issues (
        issue_key,
        project_id,
        title,
        description,
        category,
        priority,
        severity,
        reporter_id,
        assignee_id,
        due_at
    )
    VALUES (
        generated_key,
        p_project_id,
        p_title,
        p_description,
        p_category,
        p_priority,
        p_severity,
        p_reporter_id,
        p_assignee_id,
        p_due_at
    )
    RETURNING issue_id INTO generated_id;

    p_created_issue_id := generated_id;
END;
$$;

-- The sequence is created after the function definition.
CREATE SEQUENCE issue_key_sequence START WITH 1;

-- ---------------------------------------------------------
-- SLA EVALUATION FUNCTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION evaluate_issue_sla(
    p_issue_id BIGINT
)
RETURNS TABLE (
    issue_id BIGINT,
    issue_key VARCHAR,
    priority issue_priority,
    response_deadline TIMESTAMPTZ,
    breached BOOLEAN
)
LANGUAGE sql
STABLE
AS $$
    SELECT
        i.issue_id,
        i.issue_key,
        i.priority,
        i.created_at
            + MAKE_INTERVAL(
                hours => COALESCE(
                    project_sla.response_hours,
                    global_sla.response_hours,
                    72
                )
            ),
        (
            i.status NOT IN ('RESOLVED', 'CLOSED')
            AND NOW() >
                i.created_at
                + MAKE_INTERVAL(
                    hours => COALESCE(
                        project_sla.response_hours,
                        global_sla.response_hours,
                        72
                    )
                )
        )
    FROM issues i

    LEFT JOIN sla_policies project_sla
        ON project_sla.project_id = i.project_id
       AND project_sla.priority = i.priority
       AND project_sla.active = TRUE

    LEFT JOIN sla_policies global_sla
        ON global_sla.project_id IS NULL
       AND global_sla.priority = i.priority
       AND global_sla.active = TRUE

    WHERE i.issue_id = p_issue_id;
$$;

-- ---------------------------------------------------------
-- REPORTING VIEW
-- ---------------------------------------------------------

CREATE OR REPLACE VIEW issue_overview AS
SELECT
    i.issue_id,
    i.issue_key,
    p.project_key,
    p.project_name,
    i.title,
    i.category,
    i.priority,
    i.severity,
    i.status,

    reporter.full_name AS reporter_name,
    assignee.full_name AS assignee_name,

    i.created_at,
    i.updated_at,
    i.due_at,

    CASE
        WHEN i.due_at IS NOT NULL
         AND i.due_at < NOW()
         AND i.status NOT IN ('RESOLVED', 'CLOSED')
        THEN TRUE
        ELSE FALSE
    END AS overdue,

    EXTRACT(
        EPOCH FROM (NOW() - i.created_at)
    ) / 86400 AS age_days,

    i.version

FROM issues i

JOIN projects p
    ON p.project_id = i.project_id

JOIN users reporter
    ON reporter.user_id = i.reporter_id

LEFT JOIN users assignee
    ON assignee.user_id = i.assignee_id;

-- ---------------------------------------------------------
-- SAMPLE USERS
-- ---------------------------------------------------------

INSERT INTO users (email, full_name)
VALUES
    ('manager@example.com', 'Project Manager'),
    ('developer@example.com', 'Application Developer'),
    ('auditor@example.com', 'Security Auditor'),
    ('reporter@example.com', 'Business Reporter'),
    ('inactive@example.com', 'Inactive Employee');

UPDATE users
SET active = FALSE
WHERE email = 'inactive@example.com';

INSERT INTO user_roles (user_id, role)
SELECT user_id, 'PROJECT_MANAGER'
FROM users
WHERE email = 'manager@example.com';

INSERT INTO user_roles (user_id, role)
SELECT user_id, 'REPORTER'
FROM users
WHERE email = 'manager@example.com';

INSERT INTO user_roles (user_id, role)
SELECT user_id, 'DEVELOPER'
FROM users
WHERE email = 'developer@example.com';

INSERT INTO user_roles (user_id, role)
SELECT user_id, 'SECURITY_AUDITOR'
FROM users
WHERE email = 'auditor@example.com';

INSERT INTO user_roles (user_id, role)
SELECT user_id, 'REPORTER'
FROM users
WHERE email = 'reporter@example.com';

-- ---------------------------------------------------------
-- SAMPLE PROJECTS
-- ---------------------------------------------------------

INSERT INTO projects (
    project_key,
    project_name,
    description
)
VALUES
    (
        'IDENTITY',
        'Identity Management Platform',
        'Authentication and authorization services'
    ),
    (
        'ANALYTICS',
        'Analytics Platform',
        'Business reporting and data processing'
    ),
    (
        'INFRA',
        'Infrastructure Operations',
        'Infrastructure and service availability'
    );

-- ---------------------------------------------------------
-- SAMPLE SLA POLICIES
-- ---------------------------------------------------------

INSERT INTO sla_policies (
    project_id,
    priority,
    response_hours,
    resolution_hours
)
SELECT
    p.project_id,
    v.priority::issue_priority,
    v.response_hours,
    v.resolution_hours
FROM projects p
CROSS JOIN (
    VALUES
        ('CRITICAL', 1, 4),
        ('HIGH', 4, 24),
        ('MEDIUM', 24, 72),
        ('LOW', 72, 168)
) AS v(priority, response_hours, resolution_hours)
WHERE p.project_key = 'IDENTITY';

INSERT INTO sla_policies (
    project_id,
    priority,
    response_hours,
    resolution_hours
)
VALUES
    (NULL, 'CRITICAL', 1, 4),
    (NULL, 'HIGH', 4, 24),
    (NULL, 'MEDIUM', 24, 72),
    (NULL, 'LOW', 72, 168);

-- ---------------------------------------------------------
-- SAMPLE ISSUES
-- ---------------------------------------------------------

INSERT INTO issues (
    issue_key,
    project_id,
    title,
    description,
    category,
    priority,
    severity,
    status,
    reporter_id,
    assignee_id,
    due_at
)
SELECT
    'IDENTITY-001',
    p.project_id,
    'Unauthorized administration endpoint',
    'An endpoint does not correctly enforce authorization.',
    'SECURITY',
    'CRITICAL',
    'CRITICAL',
    'OPEN',
    manager.user_id,
    developer.user_id,
    NOW() + INTERVAL '2 days'
FROM projects p
CROSS JOIN users manager
CROSS JOIN users developer
WHERE p.project_key = 'IDENTITY'
  AND manager.email = 'manager@example.com'
  AND developer.email = 'developer@example.com';

INSERT INTO issues (
    issue_key,
    project_id,
    title,
    description,
    category,
    priority,
    severity,
    status,
    reporter_id,
    assignee_id,
    due_at
)
SELECT
    'ANALYTICS-001',
    p.project_id,
    'Slow dashboard rendering',
    'Dashboard rendering exceeds expected response time.',
    'PERFORMANCE',
    'HIGH',
    'MAJOR',
    'IN_PROGRESS',
    manager.user_id,
    developer.user_id,
    NOW() - INTERVAL '1 day'
FROM projects p
CROSS JOIN users manager
CROSS JOIN users developer
WHERE p.project_key = 'ANALYTICS'
  AND manager.email = 'manager@example.com'
  AND developer.email = 'developer@example.com';

INSERT INTO issues (
    issue_key,
    project_id,
    title,
    description,
    category,
    priority,
    severity,
    status,
    reporter_id
)
SELECT
    'INFRA-001',
    p.project_id,
    'Infrastructure documentation incomplete',
    'Operational documentation needs correction.',
    'DOCUMENTATION',
    'LOW',
    'MINOR',
    'OPEN',
    reporter.user_id
FROM projects p
CROSS JOIN users reporter
WHERE p.project_key = 'INFRA'
  AND reporter.email = 'reporter@example.com';

-- ---------------------------------------------------------
-- SAMPLE TAGS
-- ---------------------------------------------------------

INSERT INTO issue_tags (issue_id, tag)
SELECT issue_id, 'security'
FROM issues
WHERE issue_key = 'IDENTITY-001';

INSERT INTO issue_tags (issue_id, tag)
SELECT issue_id, 'authentication'
FROM issues
WHERE issue_key = 'IDENTITY-001';

INSERT INTO issue_tags (issue_id, tag)
SELECT issue_id, 'performance'
FROM issues
WHERE issue_key = 'ANALYTICS-001';

-- ---------------------------------------------------------
-- SAMPLE COMMENTS
-- ---------------------------------------------------------

INSERT INTO issue_comments (
    issue_id,
    author_id,
    message
)
SELECT
    i.issue_id,
    u.user_id,
    'The authorization failure has been reproduced.'
FROM issues i
CROSS JOIN users u
WHERE i.issue_key = 'IDENTITY-001'
  AND u.email = 'auditor@example.com';

-- ---------------------------------------------------------
-- WORKFLOW TRANSACTION
-- ---------------------------------------------------------

DO $$
DECLARE
    target_issue BIGINT;
    engineer BIGINT;
BEGIN
    SELECT issue_id
    INTO target_issue
    FROM issues
    WHERE issue_key = 'IDENTITY-001';

    SELECT user_id
    INTO engineer
    FROM users
    WHERE email = 'developer@example.com';

    PERFORM SET_CONFIG(
        'issue_management.actor_id',
        engineer::TEXT,
        TRUE
    );

    UPDATE issues
    SET status = 'IN_PROGRESS'
    WHERE issue_id = target_issue;

    UPDATE issues
    SET priority = 'HIGH'
    WHERE issue_id = target_issue;

END;
$$;

-- ---------------------------------------------------------
-- ISSUE RETRIEVAL
-- ---------------------------------------------------------

SELECT *
FROM issue_overview
ORDER BY
    CASE priority
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END,
    created_at DESC;

-- ---------------------------------------------------------
-- PROJECT-BASED RETRIEVAL
-- ---------------------------------------------------------

SELECT
    issue_key,
    title,
    status,
    priority,
    assignee_name
FROM issue_overview
WHERE project_key = 'IDENTITY';

-- ---------------------------------------------------------
-- FILTERING UNRESOLVED ISSUES
-- ---------------------------------------------------------

SELECT
    issue_key,
    title,
    priority,
    status
FROM issues
WHERE status NOT IN ('RESOLVED', 'CLOSED')
ORDER BY
    CASE priority
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END;

-- ---------------------------------------------------------
-- OVERDUE ISSUE RETRIEVAL
-- ---------------------------------------------------------

SELECT
    issue_key,
    title,
    due_at,
    NOW() - due_at AS overdue_duration
FROM issues
WHERE due_at < NOW()
  AND status NOT IN ('RESOLVED', 'CLOSED');

-- ---------------------------------------------------------
-- AGGREGATION REPORT
-- ---------------------------------------------------------

SELECT
    p.project_key,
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
        WHERE i.priority = 'CRITICAL'
    ) AS critical_issues,

    COUNT(*) FILTER (
        WHERE i.due_at < NOW()
          AND i.status NOT IN ('RESOLVED', 'CLOSED')
    ) AS overdue_issues

FROM projects p

LEFT JOIN issues i
    ON i.project_id = p.project_id

GROUP BY p.project_id, p.project_key
ORDER BY total_issues DESC;

-- ---------------------------------------------------------
-- ASSIGNEE WORKLOAD REPORT
-- ---------------------------------------------------------

SELECT
    u.email,
    u.full_name,

    COUNT(i.issue_id) AS total_assigned,

    COUNT(i.issue_id) FILTER (
        WHERE i.status NOT IN ('RESOLVED', 'CLOSED')
    ) AS active_assignments,

    COUNT(i.issue_id) FILTER (
        WHERE i.priority = 'CRITICAL'
          AND i.status NOT IN ('RESOLVED', 'CLOSED')
    ) AS critical_assignments

FROM users u

LEFT JOIN issues i
    ON i.assignee_id = u.user_id

GROUP BY u.user_id, u.email, u.full_name

ORDER BY active_assignments DESC;

-- ---------------------------------------------------------
-- ISSUE HISTORY REPORT
-- ---------------------------------------------------------

SELECT
    i.issue_key,
    h.previous_status,
    h.new_status,
    u.full_name AS changed_by,
    h.changed_at,
    h.reason

FROM issue_status_history h

JOIN issues i
    ON i.issue_id = h.issue_id

JOIN users u
    ON u.user_id = h.changed_by

ORDER BY h.changed_at DESC;

-- ---------------------------------------------------------
-- AUDIT REPORT
-- ---------------------------------------------------------

SELECT
    i.issue_key,
    a.action,
    a.field_name,
    a.old_value,
    a.new_value,
    u.email AS actor,
    a.created_at

FROM issue_audit_log a

JOIN issues i
    ON i.issue_id = a.issue_id

JOIN users u
    ON u.user_id = a.actor_id

ORDER BY a.created_at DESC;

-- ---------------------------------------------------------
-- SLA EVALUATION
-- ---------------------------------------------------------

SELECT
    i.issue_key,
    sla.priority,
    sla.response_deadline,
    sla.breached

FROM issues i

CROSS JOIN LATERAL
    evaluate_issue_sla(i.issue_id) sla

ORDER BY sla.breached DESC, sla.response_deadline;

-- ---------------------------------------------------------
-- COMMON TABLE EXPRESSION: PROJECT ISSUE HEALTH
-- ---------------------------------------------------------

WITH project_metrics AS (
    SELECT
        p.project_id,
        p.project_key,

        COUNT(i.issue_id) AS total,

        COUNT(*) FILTER (
            WHERE i.status IN (
                'OPEN',
                'IN_PROGRESS',
                'BLOCKED',
                'REOPENED'
            )
        ) AS active,

        COUNT(*) FILTER (
            WHERE i.status = 'BLOCKED'
        ) AS blocked,

        COUNT(*) FILTER (
            WHERE i.status = 'RESOLVED'
        ) AS resolved

    FROM projects p

    LEFT JOIN issues i
        ON i.project_id = p.project_id

    GROUP BY p.project_id, p.project_key
)

SELECT
    project_key,
    total,
    active,
    blocked,
    resolved,

    CASE
        WHEN total = 0 THEN 0
        ELSE ROUND(
            100.0 * resolved / total,
            2
        )
    END AS resolution_percentage

FROM project_metrics
ORDER BY resolution_percentage DESC;

-- ---------------------------------------------------------
-- ISSUE ELIGIBILITY DETERMINATION
-- ---------------------------------------------------------

WITH issue_eligibility AS (
    SELECT
        i.issue_id,
        i.issue_key,
        i.status,

        CASE
            WHEN i.status IN ('RESOLVED', 'CLOSED')
                THEN FALSE

            WHEN i.assignee_id IS NULL
                THEN FALSE

            WHEN NOT EXISTS (
                SELECT 1
                FROM users u
                WHERE u.user_id = i.assignee_id
                  AND u.active = TRUE
            )
                THEN FALSE

            ELSE TRUE
        END AS eligible_for_processing

    FROM issues i
)

SELECT *
FROM issue_eligibility
ORDER BY issue_key;

-- ---------------------------------------------------------
-- ISSUE UPDATE WITH OPTIMISTIC CONCURRENCY
-- ---------------------------------------------------------

-- The update succeeds only when the expected version matches.
-- A zero-row result indicates a stale client snapshot.

UPDATE issues
SET title = title
WHERE issue_key = 'IDENTITY-001'
  AND version = (
      SELECT version
      FROM issues
      WHERE issue_key = 'IDENTITY-001'
  );

-- ---------------------------------------------------------
-- INVALID TRANSITION TEST
-- ---------------------------------------------------------

-- The following transaction is expected to fail because
-- OPEN -> RESOLVED is not an allowed transition.
--
-- Execute separately when testing exception handling:
--
-- UPDATE issues
-- SET status = 'RESOLVED'
-- WHERE issue_key = 'INFRA-001';
--
-- The lifecycle trigger rejects this operation.

-- ---------------------------------------------------------
-- CONSTRAINT FAILURE TESTS
-- ---------------------------------------------------------

-- These examples are intentionally not executed:
--
-- INSERT INTO issues (
--     issue_key, project_id, title, description,
--     category, priority, severity, reporter_id
-- )
-- VALUES (
--     'INVALID-001', 1, '', 'Description',
--     'BUG', 'HIGH', 'MAJOR', 1
-- );
--
-- Empty titles violate issue_title_nonempty.
--
-- Assigning an inactive or ineligible user violates
-- trg_validate_issue_assignee.
--
-- Duplicate issue keys violate the UNIQUE constraint.

COMMIT;

-- ---------------------------------------------------------
-- OPERATIONAL SECURITY NOTES
-- ---------------------------------------------------------

-- Application database roles should receive only the
-- permissions required for their responsibilities.
--
-- Do not grant application users unrestricted DELETE,
-- TRUNCATE, schema modification, or trigger modification.
--
-- Use parameterized SQL statements in application code.
-- Use a separate privileged database role for migrations.
-- Protect database backups and audit records.
-- Restrict access to sensitive issue descriptions.
--
-- For production systems, set actor identity through a
-- trusted authenticated application transaction.
-- Do not trust an unrestricted client-controlled session
-- variable as proof of user identity.
