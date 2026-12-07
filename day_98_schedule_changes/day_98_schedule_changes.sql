-- ============================================================
-- PROJECT SCHEDULE CHANGE MANAGEMENT
-- PostgreSQL 15+
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS schedule_mgmt;

SET search_path TO schedule_mgmt, public;

-- ------------------------------------------------------------
-- 1. ENUMERATED DOMAIN TYPES
-- ------------------------------------------------------------

CREATE TYPE change_status AS ENUM (
    'DRAFT',
    'SUBMITTED',
    'UNDER_REVIEW',
    'APPROVED',
    'REJECTED',
    'IMPLEMENTED',
    'CANCELLED'
);

CREATE TYPE change_priority AS ENUM (
    'LOW',
    'MEDIUM',
    'HIGH',
    'CRITICAL'
);

CREATE TYPE review_decision AS ENUM (
    'APPROVE',
    'REJECT'
);

CREATE TYPE task_status AS ENUM (
    'NOT_STARTED',
    'IN_PROGRESS',
    'COMPLETED',
    'ON_HOLD'
);

CREATE TYPE reviewer_role AS ENUM (
    'PROJECT_MANAGER',
    'TECHNICAL_DIRECTOR',
    'PROJECT_SPONSOR',
    'FINANCE_CONTROLLER',
    'DEPARTMENT_HEAD'
);

-- ------------------------------------------------------------
-- 2. PROJECTS
-- ------------------------------------------------------------

CREATE TABLE projects (
    project_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_code VARCHAR(30) NOT NULL UNIQUE,
    project_name VARCHAR(200) NOT NULL,
    project_manager VARCHAR(120) NOT NULL,
    approved_budget NUMERIC(14,2) NOT NULL
        CHECK (approved_budget > 0),
    current_cost NUMERIC(14,2) NOT NULL DEFAULT 0
        CHECK (current_cost >= 0),
    project_start DATE NOT NULL,
    planned_finish DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (planned_finish >= project_start),
    CHECK (current_cost <= approved_budget)
);

-- ------------------------------------------------------------
-- 3. USERS AND REVIEWER ELIGIBILITY
-- ------------------------------------------------------------

CREATE TABLE reviewers (
    reviewer_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_code VARCHAR(30) NOT NULL UNIQUE,
    reviewer_name VARCHAR(120) NOT NULL,
    role reviewer_role NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE
);

-- ------------------------------------------------------------
-- 4. PROJECT TASKS
-- ------------------------------------------------------------

CREATE TABLE tasks (
    task_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL
        REFERENCES projects(project_id) ON DELETE RESTRICT,
    task_code VARCHAR(30) NOT NULL,
    task_name VARCHAR(200) NOT NULL,
    planned_start DATE NOT NULL,
    planned_finish DATE NOT NULL,
    duration_days INTEGER NOT NULL CHECK (duration_days > 0),
    progress NUMERIC(5,2) NOT NULL DEFAULT 0
        CHECK (progress BETWEEN 0 AND 100),
    status task_status NOT NULL DEFAULT 'NOT_STARTED',
    assigned_resource VARCHAR(120),
    UNIQUE(project_id, task_code),
    UNIQUE(project_id, task_id),
    CHECK (planned_finish >= planned_start),
    CHECK (
        duration_days =
        planned_finish - planned_start + 1
    ),
    CHECK (
        (status = 'COMPLETED' AND progress = 100)
        OR
        (status <> 'COMPLETED' AND progress < 100)
    )
);

-- ------------------------------------------------------------
-- 5. TASK DEPENDENCIES
-- ------------------------------------------------------------

CREATE TABLE task_dependencies (
    dependency_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL,
    predecessor_task_id BIGINT NOT NULL,
    successor_task_id BIGINT NOT NULL,
    dependency_type VARCHAR(20) NOT NULL DEFAULT 'FINISH_START'
        CHECK (dependency_type IN ('FINISH_START')),
    FOREIGN KEY (project_id, predecessor_task_id)
        REFERENCES tasks(project_id, task_id),
    FOREIGN KEY (project_id, successor_task_id)
        REFERENCES tasks(project_id, task_id),
    UNIQUE(predecessor_task_id, successor_task_id),
    CHECK (predecessor_task_id <> successor_task_id)
);

-- ------------------------------------------------------------
-- 6. BASELINE VERSIONS
-- ------------------------------------------------------------

CREATE TABLE schedule_baselines (
    baseline_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL
        REFERENCES projects(project_id),
    version_number INTEGER NOT NULL CHECK (version_number > 0),
    description TEXT NOT NULL,
    approved_by BIGINT REFERENCES reviewers(reviewer_id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    baseline_cost NUMERIC(14,2) NOT NULL CHECK (baseline_cost >= 0),
    UNIQUE(project_id, version_number)
);

CREATE TABLE baseline_task_dates (
    baseline_task_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    baseline_id BIGINT NOT NULL
        REFERENCES schedule_baselines(baseline_id) ON DELETE RESTRICT,
    task_id BIGINT NOT NULL REFERENCES tasks(task_id),
    planned_start DATE NOT NULL,
    planned_finish DATE NOT NULL,
    duration_days INTEGER NOT NULL CHECK (duration_days > 0),
    UNIQUE(baseline_id, task_id),
    CHECK (planned_finish >= planned_start),
    CHECK (
        duration_days = planned_finish - planned_start + 1
    )
);

-- ------------------------------------------------------------
-- 7. CHANGE REQUESTS
-- ------------------------------------------------------------

CREATE TABLE change_requests (
    change_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL
        REFERENCES projects(project_id),
    change_code VARCHAR(40) NOT NULL,
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    reason TEXT NOT NULL,
    requested_by VARCHAR(120) NOT NULL,
    priority change_priority NOT NULL DEFAULT 'MEDIUM',
    status change_status NOT NULL DEFAULT 'DRAFT',
    estimated_cost_change NUMERIC(14,2) NOT NULL DEFAULT 0,
    impact_days INTEGER NOT NULL DEFAULT 0,
    risk_score INTEGER NOT NULL DEFAULT 0
        CHECK (risk_score BETWEEN 0 AND 100),
    submitted_at TIMESTAMPTZ,
    decided_at TIMESTAMPTZ,
    implemented_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(project_id, change_code)
);

-- ------------------------------------------------------------
-- 8. PROPOSED TASK DATE CHANGES
-- ------------------------------------------------------------

CREATE TABLE proposed_task_changes (
    proposal_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE RESTRICT,
    task_id BIGINT NOT NULL REFERENCES tasks(task_id),
    old_start DATE NOT NULL,
    old_finish DATE NOT NULL,
    proposed_start DATE NOT NULL,
    proposed_finish DATE NOT NULL,
    start_shift_days INTEGER GENERATED ALWAYS AS (
        proposed_start - old_start
    ) STORED,
    finish_shift_days INTEGER GENERATED ALWAYS AS (
        proposed_finish - old_finish
    ) STORED,
    UNIQUE(change_id, task_id),
    CHECK (old_finish >= old_start),
    CHECK (proposed_finish >= proposed_start)
);

-- ------------------------------------------------------------
-- 9. REVIEW DECISIONS
-- ------------------------------------------------------------

CREATE TABLE change_reviews (
    review_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE RESTRICT,
    reviewer_id BIGINT NOT NULL
        REFERENCES reviewers(reviewer_id),
    decision review_decision NOT NULL,
    comments TEXT NOT NULL DEFAULT '',
    reviewed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(change_id, reviewer_id)
);

-- ------------------------------------------------------------
-- 10. REVIEW CONVERSATIONS
-- ------------------------------------------------------------

CREATE TABLE review_comments (
    comment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    review_id BIGINT NOT NULL
        REFERENCES change_reviews(review_id),
    parent_comment_id BIGINT
        REFERENCES review_comments(comment_id),
    comment_text TEXT NOT NULL,
    resolved BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (LENGTH(TRIM(comment_text)) > 0)
);

-- ------------------------------------------------------------
-- 11. APPROVAL AND GOVERNANCE POLICIES
-- ------------------------------------------------------------

CREATE TABLE project_change_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL UNIQUE
        REFERENCES projects(project_id),
    required_approvals INTEGER NOT NULL DEFAULT 2
        CHECK (required_approvals >= 1),
    maximum_delay_days INTEGER NOT NULL DEFAULT 30
        CHECK (maximum_delay_days >= 0),
    maximum_budget_increase NUMERIC(5,2) NOT NULL DEFAULT 10
        CHECK (maximum_budget_increase BETWEEN 0 AND 100),
    require_budget_availability BOOLEAN NOT NULL DEFAULT TRUE,
    require_resolved_comments BOOLEAN NOT NULL DEFAULT TRUE,
    allow_direct_schedule_changes BOOLEAN NOT NULL DEFAULT FALSE,
    require_dependency_validation BOOLEAN NOT NULL DEFAULT TRUE,
    allow_administrator_bypass BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE policy_eligible_roles (
    policy_id BIGINT NOT NULL
        REFERENCES project_change_policies(policy_id),
    role reviewer_role NOT NULL,
    PRIMARY KEY(policy_id, role)
);

-- ------------------------------------------------------------
-- 12. AUTOMATED STATUS CHECKS
-- ------------------------------------------------------------

CREATE TABLE change_status_checks (
    check_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE RESTRICT,
    check_name VARCHAR(100) NOT NULL,
    passed BOOLEAN NOT NULL,
    result_details TEXT NOT NULL,
    executed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(change_id, check_name)
);

-- ------------------------------------------------------------
-- 13. CHANGE AUDIT LOG
-- ------------------------------------------------------------

CREATE TABLE schedule_audit_log (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    change_id BIGINT REFERENCES change_requests(change_id),
    event_type VARCHAR(80) NOT NULL,
    actor VARCHAR(120) NOT NULL,
    old_state TEXT,
    new_state TEXT,
    event_details JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ------------------------------------------------------------
-- 14. INDEXES
-- ------------------------------------------------------------

CREATE INDEX idx_tasks_project_dates
    ON tasks(project_id, planned_start, planned_finish);

CREATE INDEX idx_dependencies_successor
    ON task_dependencies(successor_task_id);

CREATE INDEX idx_changes_project_status
    ON change_requests(project_id, status, created_at DESC);

CREATE INDEX idx_reviews_change_decision
    ON change_reviews(change_id, decision);

CREATE INDEX idx_proposals_change
    ON proposed_task_changes(change_id);

CREATE INDEX idx_status_checks_change
    ON change_status_checks(change_id, passed);

CREATE INDEX idx_audit_project_created
    ON schedule_audit_log(project_id, created_at DESC);

CREATE INDEX idx_review_comments_unresolved
    ON review_comments(review_id)
    WHERE resolved = FALSE;

-- ------------------------------------------------------------
-- 15. VALIDATE CHANGE-STATE TRANSITIONS
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_change_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status = NEW.status THEN
        RETURN NEW;
    END IF;

    IF NOT (
        (OLD.status = 'DRAFT'
            AND NEW.status IN ('SUBMITTED', 'CANCELLED'))
        OR
        (OLD.status = 'SUBMITTED'
            AND NEW.status IN ('UNDER_REVIEW', 'CANCELLED'))
        OR
        (OLD.status = 'UNDER_REVIEW'
            AND NEW.status IN ('APPROVED', 'REJECTED'))
        OR
        (OLD.status = 'APPROVED'
            AND NEW.status IN ('IMPLEMENTED', 'CANCELLED'))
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
EXECUTE FUNCTION validate_change_transition();

-- ------------------------------------------------------------
-- 16. AUDIT STATUS CHANGES
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION audit_change_status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO schedule_audit_log (
            project_id,
            change_id,
            event_type,
            actor,
            old_state,
            new_state
        )
        VALUES (
            NEW.project_id,
            NEW.change_id,
            'STATUS_CHANGE',
            CURRENT_USER,
            OLD.status::TEXT,
            NEW.status::TEXT
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_change_audit
AFTER UPDATE OF status ON change_requests
FOR EACH ROW
EXECUTE FUNCTION audit_change_status();

-- ------------------------------------------------------------
-- 17. DEPENDENCY CYCLE VALIDATION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_task_dependency()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    cycle_found BOOLEAN;
BEGIN
    WITH RECURSIVE dependency_path(task_id) AS (
        SELECT NEW.successor_task_id

        UNION

        SELECT d.successor_task_id
        FROM task_dependencies d
        JOIN dependency_path p
          ON d.predecessor_task_id = p.task_id
        WHERE d.project_id = NEW.project_id
    )
    SELECT EXISTS (
        SELECT 1
        FROM dependency_path
        WHERE task_id = NEW.predecessor_task_id
    )
    INTO cycle_found;

    IF cycle_found THEN
        RAISE EXCEPTION 'Circular task dependency detected.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_dependency_cycle
BEFORE INSERT OR UPDATE ON task_dependencies
FOR EACH ROW
EXECUTE FUNCTION validate_task_dependency();

-- ------------------------------------------------------------
-- 18. AUTOMATIC CHANGE IMPACT ASSESSMENT
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION calculate_change_impact(
    p_change_id BIGINT
)
RETURNS TABLE (
    affected_tasks BIGINT,
    maximum_delay INTEGER,
    cost_impact NUMERIC,
    risk_score INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_budget NUMERIC;
    v_cost NUMERIC;
    v_delay INTEGER;
    v_risk INTEGER;
    v_count BIGINT;
BEGIN
    SELECT p.approved_budget,
           c.estimated_cost_change
    INTO v_budget, v_cost
    FROM change_requests c
    JOIN projects p ON p.project_id = c.project_id
    WHERE c.change_id = p_change_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request % not found', p_change_id;
    END IF;

    SELECT COUNT(*),
           COALESCE(MAX(finish_shift_days), 0)
    INTO v_count, v_delay
    FROM proposed_task_changes
    WHERE change_id = p_change_id;

    v_risk := LEAST(
        100,
        ABS(v_delay) * 2 +
        ABS(v_cost) / NULLIF(v_budget, 0) * 100
    )::INTEGER;

    UPDATE change_requests
    SET impact_days = v_delay,
        risk_score = v_risk
    WHERE change_id = p_change_id;

    RETURN QUERY
    SELECT v_count, v_delay, v_cost, v_risk;
END;
$$;

-- ------------------------------------------------------------
-- 19. MERGE-ELIGIBILITY EQUIVALENT: CHANGE ELIGIBILITY
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION evaluate_change_eligibility(
    p_change_id BIGINT
)
RETURNS TABLE (
    eligible BOOLEAN,
    failure_reasons TEXT[]
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_change change_requests%ROWTYPE;
    v_project projects%ROWTYPE;
    v_policy project_change_policies%ROWTYPE;
    v_approvals INTEGER;
    v_unresolved INTEGER;
    v_failed_checks INTEGER;
    v_eligible_roles INTEGER;
    v_reasons TEXT[] := ARRAY[]::TEXT[];
BEGIN
    SELECT * INTO v_change
    FROM change_requests
    WHERE change_id = p_change_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request not found.';
    END IF;

    SELECT * INTO v_project
    FROM projects
    WHERE project_id = v_change.project_id;

    SELECT * INTO v_policy
    FROM project_change_policies
    WHERE project_id = v_change.project_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Project policy is not configured.';
    END IF;

    IF v_change.status <> 'APPROVED' THEN
        v_reasons := array_append(
            v_reasons,
            'Change has not been approved.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_approvals
    FROM change_reviews r
    JOIN reviewers u ON u.reviewer_id = r.reviewer_id
    JOIN policy_eligible_roles e
      ON e.policy_id = v_policy.policy_id
     AND e.role = u.role
    WHERE r.change_id = p_change_id
      AND r.decision = 'APPROVE'
      AND u.active = TRUE;

    IF v_approvals < v_policy.required_approvals THEN
        v_reasons := array_append(
            v_reasons,
            'Required eligible approvals are missing.'
        );
    END IF;

    IF EXISTS (
        SELECT 1
        FROM change_reviews
        WHERE change_id = p_change_id
          AND decision = 'REJECT'
    ) THEN
        v_reasons := array_append(
            v_reasons,
            'A reviewer has rejected the change.'
        );
    END IF;

    IF v_change.impact_days > v_policy.maximum_delay_days THEN
        v_reasons := array_append(
            v_reasons,
            'Maximum schedule delay exceeded.'
        );
    END IF;

    IF v_change.estimated_cost_change >
       v_project.approved_budget *
       v_policy.maximum_budget_increase / 100 THEN
        v_reasons := array_append(
            v_reasons,
            'Budget increase policy exceeded.'
        );
    END IF;

    IF v_policy.require_budget_availability
       AND v_project.current_cost +
           v_change.estimated_cost_change >
           v_project.approved_budget THEN
        v_reasons := array_append(
            v_reasons,
            'Insufficient available budget.'
        );
    END IF;

    IF v_project.current_cost +
       v_change.estimated_cost_change < 0 THEN
        v_reasons := array_append(
            v_reasons,
            'Project cost cannot become negative.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_unresolved
    FROM review_comments rc
    JOIN change_reviews cr ON cr.review_id = rc.review_id
    WHERE cr.change_id = p_change_id
      AND rc.resolved = FALSE;

    IF v_policy.require_resolved_comments AND v_unresolved > 0 THEN
        v_reasons := array_append(
            v_reasons,
            'Unresolved review conversations exist.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_failed_checks
    FROM change_status_checks
    WHERE change_id = p_change_id
      AND passed = FALSE;

    IF v_failed_checks > 0 THEN
        v_reasons := array_append(
            v_reasons,
            'One or more automated checks failed.'
        );
    END IF;

    RETURN QUERY
    SELECT cardinality(v_reasons) = 0, v_reasons;
END;
$$;

-- ------------------------------------------------------------
-- 20. CREATE A NEW IMMUTABLE BASELINE
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION create_schedule_baseline(
    p_project_id BIGINT,
    p_description TEXT,
    p_approved_by BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_version INTEGER;
    v_baseline_id BIGINT;
    v_cost NUMERIC;
BEGIN
    SELECT COALESCE(MAX(version_number), 0) + 1
    INTO v_version
    FROM schedule_baselines
    WHERE project_id = p_project_id;

    SELECT current_cost
    INTO v_cost
    FROM projects
    WHERE project_id = p_project_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Project does not exist.';
    END IF;

    INSERT INTO schedule_baselines (
        project_id,
        version_number,
        description,
        approved_by,
        baseline_cost
    )
    VALUES (
        p_project_id,
        v_version,
        p_description,
        p_approved_by,
        v_cost
    )
    RETURNING baseline_id INTO v_baseline_id;

    INSERT INTO baseline_task_dates (
        baseline_id,
        task_id,
        planned_start,
        planned_finish,
        duration_days
    )
    SELECT
        v_baseline_id,
        task_id,
        planned_start,
        planned_finish,
        duration_days
    FROM tasks
    WHERE project_id = p_project_id;

    RETURN v_baseline_id;
END;
$$;

-- ------------------------------------------------------------
-- 21. IMPLEMENT AN APPROVED CHANGE TRANSACTIONALLY
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE implement_schedule_change(
    p_change_id BIGINT,
    p_approved_by BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_change change_requests%ROWTYPE;
    v_project projects%ROWTYPE;
    v_policy project_change_policies%ROWTYPE;
    v_eligible BOOLEAN;
    v_reasons TEXT[];
    v_baseline_id BIGINT;
BEGIN
    SELECT * INTO v_change
    FROM change_requests
    WHERE change_id = p_change_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request not found.';
    END IF;

    IF v_change.status <> 'APPROVED' THEN
        RAISE EXCEPTION 'Only approved changes can be implemented.';
    END IF;

    SELECT * INTO v_project
    FROM projects
    WHERE project_id = v_change.project_id
    FOR UPDATE;

    SELECT * INTO v_policy
    FROM project_change_policies
    WHERE project_id = v_change.project_id;

    SELECT eligible, failure_reasons
    INTO v_eligible, v_reasons
    FROM evaluate_change_eligibility(p_change_id);

    IF NOT v_eligible THEN
        RAISE EXCEPTION 'Implementation blocked: %',
            array_to_string(v_reasons, '; ');
    END IF;

    -- Revalidate the latest task state under row locks.
    PERFORM 1
    FROM tasks t
    JOIN proposed_task_changes p ON p.task_id = t.task_id
    WHERE p.change_id = p_change_id
    FOR UPDATE OF t;

    IF EXISTS (
        SELECT 1
        FROM proposed_task_changes p
        JOIN tasks t ON t.task_id = p.task_id
        WHERE p.change_id = p_change_id
          AND (
              t.progress = 100
              OR t.planned_start <> p.old_start
              OR t.planned_finish <> p.old_finish
          )
    ) THEN
        RAISE EXCEPTION
            'Task state changed after impact assessment.';
    END IF;

    -- Validate proposed finish-to-start dependencies.
    IF v_policy.require_dependency_validation AND EXISTS (
        SELECT 1
        FROM proposed_task_changes p
        JOIN task_dependencies d
          ON d.successor_task_id = p.task_id
        JOIN tasks predecessor
          ON predecessor.task_id = d.predecessor_task_id
        LEFT JOIN proposed_task_changes predecessor_change
          ON predecessor_change.change_id = p_change_id
         AND predecessor_change.task_id = predecessor.task_id
        WHERE p.change_id = p_change_id
          AND p.proposed_start <= COALESCE(
              predecessor_change.proposed_finish,
              predecessor.planned_finish
          )
    ) THEN
        RAISE EXCEPTION 'Task dependency conflict.';
    END IF;

    UPDATE tasks t
    SET planned_start = p.proposed_start,
        planned_finish = p.proposed_finish,
        duration_days =
            p.proposed_finish - p.proposed_start + 1
    FROM proposed_task_changes p
    WHERE p.change_id = p_change_id
      AND p.task_id = t.task_id;

    UPDATE projects
    SET current_cost =
        current_cost + v_change.estimated_cost_change
    WHERE project_id = v_change.project_id;

    SELECT create_schedule_baseline(
        v_change.project_id,
        'Approved change: ' || v_change.change_code,
        p_approved_by
    )
    INTO v_baseline_id;

    UPDATE change_requests
    SET status = 'IMPLEMENTED',
        implemented_at = NOW()
    WHERE change_id = p_change_id;

    INSERT INTO schedule_audit_log (
        project_id,
        change_id,
        event_type,
        actor,
        new_state,
        event_details
    )
    VALUES (
        v_change.project_id,
        p_change_id,
        'CHANGE_IMPLEMENTED',
        CURRENT_USER,
        'IMPLEMENTED',
        jsonb_build_object(
            'baseline_id', v_baseline_id,
            'cost_impact', v_change.estimated_cost_change
        )
    );
END;
$$;

-- ------------------------------------------------------------
-- 22. REPORTING VIEW
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW project_schedule_summary AS
SELECT
    p.project_id,
    p.project_code,
    p.project_name,
    COUNT(t.task_id) AS total_tasks,
    COUNT(t.task_id) FILTER (
        WHERE t.status = 'COMPLETED'
    ) AS completed_tasks,
    ROUND(
        AVG(t.progress), 2
    ) AS average_progress,
    MIN(t.planned_start) AS schedule_start,
    MAX(t.planned_finish) AS schedule_finish,
    p.approved_budget,
    p.current_cost,
    p.approved_budget - p.current_cost AS remaining_budget
FROM projects p
LEFT JOIN tasks t ON t.project_id = p.project_id
GROUP BY p.project_id;

-- ------------------------------------------------------------
-- 23. SAMPLE PROJECT AND TASKS
-- ------------------------------------------------------------

INSERT INTO projects (
    project_code,
    project_name,
    project_manager,
    approved_budget,
    current_cost,
    project_start,
    planned_finish
)
VALUES (
    'PRJ-2026-001',
    'Enterprise Infrastructure Modernisation',
    'Project Manager',
    500000,
    250000,
    DATE '2026-12-01',
    DATE '2027-02-28'
);

INSERT INTO reviewers (
    employee_code,
    reviewer_name,
    role
)
VALUES
    ('EMP-001', 'Technical Director', 'TECHNICAL_DIRECTOR'),
    ('EMP-002', 'Project Sponsor', 'PROJECT_SPONSOR'),
    ('EMP-003', 'Finance Controller', 'FINANCE_CONTROLLER'),
    ('EMP-004', 'Engineering Manager', 'PROJECT_MANAGER');

INSERT INTO tasks (
    project_id,
    task_code,
    task_name,
    planned_start,
    planned_finish,
    duration_days,
    progress,
    status,
    assigned_resource
)
SELECT
    project_id,
    task_code,
    task_name,
    start_date,
    finish_date,
    finish_date - start_date + 1,
    progress,
    status,
    resource
FROM projects
CROSS JOIN (
    VALUES
    (
        'T1', 'Requirements',
        DATE '2026-12-01', DATE '2026-12-05',
        100::NUMERIC, 'COMPLETED'::task_status, 'Planning'
    ),
    (
        'T2', 'System Architecture',
        DATE '2026-12-06', DATE '2026-12-10',
        100::NUMERIC, 'COMPLETED'::task_status, 'Architecture'
    ),
    (
        'T3', 'Development',
        DATE '2026-12-11', DATE '2026-12-20',
        40::NUMERIC, 'IN_PROGRESS'::task_status, 'Engineering'
    ),
    (
        'T4', 'Integration Testing',
        DATE '2026-12-21', DATE '2026-12-25',
        0::NUMERIC, 'NOT_STARTED'::task_status, 'QA'
    )
) AS sample(
    task_code,
    task_name,
    start_date,
    finish_date,
    progress,
    status,
    resource
)
WHERE project_code = 'PRJ-2026-001';

INSERT INTO task_dependencies (
    project_id,
    predecessor_task_id,
    successor_task_id
)
SELECT project_id, predecessor.task_id, successor.task_id
FROM projects p
JOIN tasks predecessor
  ON predecessor.project_id = p.project_id
JOIN tasks successor
  ON successor.project_id = p.project_id
WHERE p.project_code = 'PRJ-2026-001'
AND (
    (predecessor.task_code = 'T1' AND successor.task_code = 'T2')
    OR
    (predecessor.task_code = 'T2' AND successor.task_code = 'T3')
    OR
    (predecessor.task_code = 'T3' AND successor.task_code = 'T4')
);

-- ------------------------------------------------------------
-- 24. CONFIGURE PROJECT GOVERNANCE
-- ------------------------------------------------------------

INSERT INTO project_change_policies (
    project_id,
    required_approvals,
    maximum_delay_days,
    maximum_budget_increase,
    require_budget_availability,
    require_resolved_comments,
    require_dependency_validation
)
SELECT
    project_id,
    2,
    30,
    10,
    TRUE,
    TRUE,
    TRUE
FROM projects
WHERE project_code = 'PRJ-2026-001';

INSERT INTO policy_eligible_roles (policy_id, role)
SELECT policy_id, role
FROM project_change_policies
CROSS JOIN (
    VALUES
        ('TECHNICAL_DIRECTOR'::reviewer_role),
        ('PROJECT_SPONSOR'::reviewer_role),
        ('FINANCE_CONTROLLER'::reviewer_role),
        ('DEPARTMENT_HEAD'::reviewer_role)
) AS eligible(role);

-- ------------------------------------------------------------
-- 25. CREATE INITIAL BASELINE
-- ------------------------------------------------------------

SELECT create_schedule_baseline(
    p.project_id,
    'Initial approved project schedule',
    r.reviewer_id
)
FROM projects p
CROSS JOIN reviewers r
WHERE p.project_code = 'PRJ-2026-001'
AND r.employee_code = 'EMP-001';

-- ------------------------------------------------------------
-- 26. CREATE A CHANGE REQUEST
-- ------------------------------------------------------------

INSERT INTO change_requests (
    project_id,
    change_code,
    title,
    description,
    reason,
    requested_by,
    priority,
    estimated_cost_change
)
SELECT
    project_id,
    'CR-2026-001',
    'Extend development timeline',
    'Additional integration testing is required.',
    'Technical complexity discovered during development.',
    'Engineering Manager',
    'HIGH',
    15000
FROM projects
WHERE project_code = 'PRJ-2026-001';

-- ------------------------------------------------------------
-- 27. SUBMIT THE REQUEST AND REGISTER PROPOSED DATES
-- ------------------------------------------------------------

UPDATE change_requests
SET status = 'SUBMITTED',
    submitted_at = NOW()
WHERE change_code = 'CR-2026-001';

INSERT INTO proposed_task_changes (
    change_id,
    task_id,
    old_start,
    old_finish,
    proposed_start,
    proposed_finish
)
SELECT
    c.change_id,
    t.task_id,
    t.planned_start,
    t.planned_finish,
    proposed.new_start,
    proposed.new_finish
FROM change_requests c
JOIN projects p ON p.project_id = c.project_id
JOIN tasks t ON t.project_id = p.project_id
JOIN (
    VALUES
        ('T3', DATE '2026-12-11', DATE '2026-12-23'),
        ('T4', DATE '2026-12-24', DATE '2026-12-28')
) AS proposed(
    task_code,
    new_start,
    new_finish
)
ON proposed.task_code = t.task_code
WHERE c.change_code = 'CR-2026-001';

-- ------------------------------------------------------------
-- 28. ASSESS IMPACT
-- ------------------------------------------------------------

SELECT *
FROM calculate_change_impact(
    (SELECT change_id
     FROM change_requests
     WHERE change_code = 'CR-2026-001')
);

-- ------------------------------------------------------------
-- 29. RECORD REVIEW DECISIONS
-- ------------------------------------------------------------

UPDATE change_requests
SET status = 'UNDER_REVIEW'
WHERE change_code = 'CR-2026-001';

INSERT INTO change_reviews (
    change_id,
    reviewer_id,
    decision,
    comments
)
SELECT
    c.change_id,
    r.reviewer_id,
    'APPROVE',
    'Technical and business impact reviewed.'
FROM change_requests c
CROSS JOIN reviewers r
WHERE c.change_code = 'CR-2026-001'
AND r.employee_code = 'EMP-001';

INSERT INTO change_reviews (
    change_id,
    reviewer_id,
    decision,
    comments
)
SELECT
    c.change_id,
    r.reviewer_id,
    'APPROVE',
    'Funding and schedule impact accepted.'
FROM change_requests c
CROSS JOIN reviewers r
WHERE c.change_code = 'CR-2026-001'
AND r.employee_code = 'EMP-002';

-- ------------------------------------------------------------
-- 30. APPROVAL DECISION
-- ------------------------------------------------------------

UPDATE change_requests c
SET status = 'APPROVED',
    decided_at = NOW()
WHERE c.change_code = 'CR-2026-001'
AND (
    SELECT COUNT(*)
    FROM change_reviews cr
    JOIN reviewers r ON r.reviewer_id = cr.reviewer_id
    JOIN project_change_policies pcp
      ON pcp.project_id = c.project_id
    JOIN policy_eligible_roles er
      ON er.policy_id = pcp.policy_id
     AND er.role = r.role
    WHERE cr.change_id = c.change_id
      AND cr.decision = 'APPROVE'
      AND r.active = TRUE
) >= (
    SELECT required_approvals
    FROM project_change_policies
    WHERE project_id = c.project_id
);

-- ------------------------------------------------------------
-- 31. REGISTER AN AUTOMATED VALIDATION RESULT
-- ------------------------------------------------------------

INSERT INTO change_status_checks (
    change_id,
    check_name,
    passed,
    result_details
)
SELECT
    change_id,
    'SCHEDULE_DEPENDENCY_VALIDATION',
    TRUE,
    'Proposed task dependencies evaluated.'
FROM change_requests
WHERE change_code = 'CR-2026-001';

INSERT INTO change_status_checks (
    change_id,
    check_name,
    passed,
    result_details
)
SELECT
    change_id,
    'BUDGET_VALIDATION',
    TRUE,
    'Proposed cost is within approved budget.'
FROM change_requests
WHERE change_code = 'CR-2026-001';

-- ------------------------------------------------------------
-- 32. IMPLEMENT CHANGE IN A TRANSACTION
-- ------------------------------------------------------------

DO $$
DECLARE
    v_change_id BIGINT;
    v_reviewer_id BIGINT;
BEGIN
    SELECT change_id
    INTO v_change_id
    FROM change_requests
    WHERE change_code = 'CR-2026-001';

    SELECT reviewer_id
    INTO v_reviewer_id
    FROM reviewers
    WHERE employee_code = 'EMP-001';

    CALL implement_schedule_change(
        v_change_id,
        v_reviewer_id
    );
END;
$$;

COMMIT;

-- ------------------------------------------------------------
-- 33. RETRIEVAL: CURRENT PROJECT SCHEDULE
-- ------------------------------------------------------------

SELECT
    p.project_code,
    t.task_code,
    t.task_name,
    t.planned_start,
    t.planned_finish,
    t.duration_days,
    t.progress,
    t.status,
    t.assigned_resource
FROM projects p
JOIN tasks t ON t.project_id = p.project_id
WHERE p.project_code = 'PRJ-2026-001'
ORDER BY t.planned_start;

-- ------------------------------------------------------------
-- 34. REPORTING: PROJECT SUMMARY
-- ------------------------------------------------------------

SELECT *
FROM project_schedule_summary
WHERE project_code = 'PRJ-2026-001';

-- ------------------------------------------------------------
-- 35. REPORTING: CHANGE HISTORY
-- ------------------------------------------------------------

SELECT
    change_code,
    title,
    priority,
    status,
    impact_days,
    risk_score,
    estimated_cost_change,
    submitted_at,
    decided_at,
    implemented_at
FROM change_requests
ORDER BY created_at DESC;

-- ------------------------------------------------------------
-- 36. REPORTING: BASELINE COMPARISON
-- ------------------------------------------------------------

SELECT
    b.version_number,
    t.task_code,
    t.task_name,
    bt.planned_start AS baseline_start,
    t.planned_start AS current_start,
    bt.planned_finish AS baseline_finish,
    t.planned_finish AS current_finish,
    t.planned_finish - bt.planned_finish AS finish_variance_days
FROM schedule_baselines b
JOIN baseline_task_dates bt
  ON bt.baseline_id = b.baseline_id
JOIN tasks t
  ON t.task_id = bt.task_id
WHERE b.project_id = (
    SELECT project_id
    FROM projects
    WHERE project_code = 'PRJ-2026-001'
)
ORDER BY b.version_number, t.task_code;

-- ------------------------------------------------------------
-- 37. AGGREGATION: CHANGE STATUS COUNTS
-- ------------------------------------------------------------

SELECT
    status,
    COUNT(*) AS total_changes,
    SUM(estimated_cost_change) AS total_cost_impact,
    AVG(risk_score)::NUMERIC(8,2) AS average_risk
FROM change_requests
GROUP BY status
ORDER BY status;

-- ------------------------------------------------------------
-- 38. VALIDATION: UNRESOLVED REVIEW DISCUSSIONS
-- ------------------------------------------------------------

SELECT
    c.change_code,
    COUNT(rc.comment_id) AS unresolved_comments
FROM change_requests c
JOIN change_reviews cr ON cr.change_id = c.change_id
JOIN review_comments rc ON rc.review_id = cr.review_id
WHERE rc.resolved = FALSE
GROUP BY c.change_code;

-- ------------------------------------------------------------
-- 39. VALIDATION: TASK DEPENDENCY CONSISTENCY
-- ------------------------------------------------------------

SELECT
    predecessor.task_code AS predecessor,
    successor.task_code AS successor,
    predecessor.planned_finish,
    successor.planned_start,
    CASE
        WHEN successor.planned_start > predecessor.planned_finish
        THEN 'VALID'
        ELSE 'CONFLICT'
    END AS dependency_result
FROM task_dependencies d
JOIN tasks predecessor
  ON predecessor.task_id = d.predecessor_task_id
JOIN tasks successor
  ON successor.task_id = d.successor_task_id;

-- ------------------------------------------------------------
-- 40. VALIDATION: CHANGES BLOCKED BY FAILED CHECKS
-- ------------------------------------------------------------

SELECT
    c.change_code,
    sc.check_name,
    sc.result_details
FROM change_requests c
JOIN change_status_checks sc
  ON sc.change_id = c.change_id
WHERE sc.passed = FALSE;

-- ------------------------------------------------------------
-- 41. AUDIT REPORT
-- ------------------------------------------------------------

SELECT
    event_type,
    actor,
    old_state,
    new_state,
    event_details,
    created_at
FROM schedule_audit_log
ORDER BY created_at DESC;

-- ------------------------------------------------------------
-- 42. FAILED CHANGE SCENARIO
-- Demonstrates a rejected change without changing live dates.
-- ------------------------------------------------------------

INSERT INTO change_requests (
    project_id,
    change_code,
    title,
    description,
    reason,
    requested_by,
    priority,
    status
)
SELECT
    project_id,
    'CR-2026-002',
    'Unfunded project expansion',
    'Additional work without approved funding.',
    'Proposed scope expansion.',
    'Department Manager',
    'CRITICAL',
    'SUBMITTED'
FROM projects
WHERE project_code = 'PRJ-2026-001';

UPDATE change_requests
SET status = 'UNDER_REVIEW'
WHERE change_code = 'CR-2026-002';

INSERT INTO change_reviews (
    change_id,
    reviewer_id,
    decision,
    comments
)
SELECT
    c.change_id,
    r.reviewer_id,
    'REJECT',
    'Funding and schedule justification are insufficient.'
FROM change_requests c
CROSS JOIN reviewers r
WHERE c.change_code = 'CR-2026-002'
AND r.employee_code = 'EMP-002';

UPDATE change_requests
SET status = 'REJECTED',
    decided_at = NOW()
WHERE change_code = 'CR-2026-002';

SELECT
    change_code,
    status,
    reason
FROM change_requests
WHERE change_code = 'CR-2026-002';

-- ------------------------------------------------------------
-- 43. FINAL GOVERNANCE REPORT
-- ------------------------------------------------------------

SELECT
    p.project_code,
    p.project_name,
    p.approved_budget,
    p.current_cost,
    p.approved_budget - p.current_cost AS available_budget,
    COUNT(DISTINCT t.task_id) AS task_count,
    COUNT(DISTINCT c.change_id) AS change_count,
    COUNT(DISTINCT c.change_id) FILTER (
        WHERE c.status = 'IMPLEMENTED'
    ) AS implemented_changes,
    COUNT(DISTINCT c.change_id) FILTER (
        WHERE c.status = 'REJECTED'
    ) AS rejected_changes
FROM projects p
LEFT JOIN tasks t ON t.project_id = p.project_id
LEFT JOIN change_requests c ON c.project_id = p.project_id
WHERE p.project_code = 'PRJ-2026-001'
GROUP BY
    p.project_id,
    p.project_code,
    p.project_name,
    p.approved_budget,
    p.current_cost;
