-- ============================================================
-- SCOPE CHANGE MANAGEMENT AND PROJECT GOVERNANCE
-- PostgreSQL 15+
--
-- Covers:
-- 1. Project scope and approved baselines
-- 2. Scope items and dependencies
-- 3. Change request lifecycle
-- 4. Impact assessments
-- 5. Approval policies and reviewer decisions
-- 6. Audit events
-- 7. Transaction-safe baseline publication
-- 8. Reporting and eligibility evaluation
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS scope_mgmt;

SET search_path TO scope_mgmt, public;

-- ------------------------------------------------------------
-- DOMAIN TYPES
-- ------------------------------------------------------------

CREATE TYPE change_type AS ENUM (
    'ADDITION',
    'MODIFICATION',
    'REMOVAL'
);

CREATE TYPE change_status AS ENUM (
    'SUBMITTED',
    'UNDER_REVIEW',
    'APPROVED',
    'REJECTED',
    'IMPLEMENTING',
    'COMPLETED',
    'WITHDRAWN'
);

CREATE TYPE risk_level AS ENUM (
    'LOW',
    'MEDIUM',
    'HIGH',
    'CRITICAL'
);

CREATE TYPE approval_decision AS ENUM (
    'APPROVE',
    'REJECT'
);

CREATE TYPE user_role AS ENUM (
    'PROJECT_MANAGER',
    'TECHNICAL_LEAD',
    'SPONSOR',
    'FINANCE_MANAGER',
    'RISK_OFFICER'
);

-- ------------------------------------------------------------
-- PROJECTS
-- ------------------------------------------------------------

CREATE TABLE projects (
    project_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_code VARCHAR(40) NOT NULL UNIQUE,
    project_name VARCHAR(200) NOT NULL,
    approved_budget NUMERIC(14,2) NOT NULL,
    maximum_schedule_days INTEGER NOT NULL,
    current_baseline_version INTEGER NOT NULL DEFAULT 1,
    project_status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT positive_budget
        CHECK (approved_budget > 0),

    CONSTRAINT positive_schedule
        CHECK (maximum_schedule_days > 0),

    CONSTRAINT valid_baseline_version
        CHECK (current_baseline_version > 0),

    CONSTRAINT valid_project_status
        CHECK (project_status IN ('ACTIVE', 'ON_HOLD', 'CLOSED'))
);

-- ------------------------------------------------------------
-- USERS AND RESPONSIBILITIES
-- ------------------------------------------------------------

CREATE TABLE project_users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username VARCHAR(80) NOT NULL UNIQUE,
    full_name VARCHAR(150) NOT NULL,
    role user_role NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE project_members (
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    user_id BIGINT NOT NULL REFERENCES project_users(user_id),
    membership_role user_role NOT NULL,
    PRIMARY KEY (project_id, user_id)
);

-- ------------------------------------------------------------
-- BASELINE HISTORY
-- ------------------------------------------------------------

CREATE TABLE scope_baselines (
    baseline_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    version_number INTEGER NOT NULL,
    approved_by BIGINT NOT NULL REFERENCES project_users(user_id),
    approved_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    baseline_description TEXT NOT NULL,

    UNIQUE (project_id, version_number),

    CHECK (version_number > 0)
);

-- ------------------------------------------------------------
-- APPROVED SCOPE ITEMS
-- ------------------------------------------------------------

CREATE TABLE scope_items (
    scope_item_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    item_code VARCHAR(50) NOT NULL,
    item_name VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    deliverable TEXT NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,

    UNIQUE (project_id, item_code)
);

CREATE TABLE baseline_items (
    baseline_id BIGINT NOT NULL REFERENCES scope_baselines(baseline_id),
    scope_item_id BIGINT NOT NULL REFERENCES scope_items(scope_item_id),
    item_version INTEGER NOT NULL DEFAULT 1,
    acceptance_criteria JSONB NOT NULL,
    PRIMARY KEY (baseline_id, scope_item_id),

    CHECK (item_version > 0),
    CHECK (jsonb_typeof(acceptance_criteria) = 'array'),
    CHECK (jsonb_array_length(acceptance_criteria) > 0)
);

CREATE TABLE scope_dependencies (
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    dependent_item_id BIGINT NOT NULL REFERENCES scope_items(scope_item_id),
    prerequisite_item_id BIGINT NOT NULL REFERENCES scope_items(scope_item_id),

    PRIMARY KEY (
        project_id,
        dependent_item_id,
        prerequisite_item_id
    ),

    CHECK (dependent_item_id <> prerequisite_item_id)
);

-- ------------------------------------------------------------
-- CHANGE REQUESTS
-- ------------------------------------------------------------

CREATE TABLE change_requests (
    request_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    request_number VARCHAR(40) NOT NULL,
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    change_type change_type NOT NULL,
    status change_status NOT NULL DEFAULT 'SUBMITTED',
    priority risk_level NOT NULL DEFAULT 'MEDIUM',
    affected_item_id BIGINT REFERENCES scope_items(scope_item_id),
    proposed_item_code VARCHAR(50),
    proposed_item_name VARCHAR(200),
    proposed_description TEXT,
    proposed_deliverable TEXT,
    proposed_acceptance_criteria JSONB,
    requester_id BIGINT NOT NULL REFERENCES project_users(user_id),
    base_version INTEGER NOT NULL,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    closed_at TIMESTAMPTZ,

    UNIQUE (project_id, request_number),

    CHECK (base_version > 0),

    CHECK (
        change_type <> 'ADDITION'
        OR (
            proposed_item_code IS NOT NULL
            AND proposed_item_name IS NOT NULL
            AND proposed_deliverable IS NOT NULL
            AND proposed_acceptance_criteria IS NOT NULL
            AND jsonb_typeof(proposed_acceptance_criteria) = 'array'
            AND jsonb_array_length(proposed_acceptance_criteria) > 0
        )
    ),

    CHECK (
        change_type <> 'MODIFICATION'
        OR (
            affected_item_id IS NOT NULL
            AND proposed_item_name IS NOT NULL
            AND proposed_deliverable IS NOT NULL
            AND proposed_acceptance_criteria IS NOT NULL
            AND jsonb_typeof(proposed_acceptance_criteria) = 'array'
            AND jsonb_array_length(proposed_acceptance_criteria) > 0
        )
    ),

    CHECK (
        change_type <> 'REMOVAL'
        OR affected_item_id IS NOT NULL
    )
);

CREATE TABLE change_impact_assessments (
    assessment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id BIGINT NOT NULL REFERENCES change_requests(request_id),
    assessor_id BIGINT NOT NULL REFERENCES project_users(user_id),
    cost_change NUMERIC(14,2) NOT NULL,
    schedule_change_days INTEGER NOT NULL,
    resource_change INTEGER NOT NULL DEFAULT 0,
    risk risk_level NOT NULL,
    technical_impact TEXT NOT NULL,
    operational_impact TEXT NOT NULL,
    dependencies JSONB NOT NULL DEFAULT '[]',
    assessed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (cost_change >= 0),
    CHECK (schedule_change_days >= 0),
    CHECK (resource_change >= 0),
    CHECK (jsonb_typeof(dependencies) = 'array')
);

-- One current assessment per request.
CREATE UNIQUE INDEX one_current_assessment
ON change_impact_assessments(request_id);

-- ------------------------------------------------------------
-- APPROVAL POLICIES
-- ------------------------------------------------------------

CREATE TABLE approval_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    minimum_approvals INTEGER NOT NULL DEFAULT 1,
    maximum_change_cost NUMERIC(14,2) NOT NULL,
    maximum_schedule_extension INTEGER NOT NULL,
    critical_risk_requires_risk_officer BOOLEAN NOT NULL DEFAULT TRUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (minimum_approvals > 0),
    CHECK (maximum_change_cost >= 0),
    CHECK (maximum_schedule_extension >= 0)
);

CREATE UNIQUE INDEX one_active_approval_policy
ON approval_policies(project_id)
WHERE active = TRUE;

CREATE TABLE change_approvals (
    approval_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id BIGINT NOT NULL REFERENCES change_requests(request_id),
    approver_id BIGINT NOT NULL REFERENCES project_users(user_id),
    decision approval_decision NOT NULL,
    decision_reason TEXT NOT NULL,
    decided_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (request_id, approver_id)
);

-- ------------------------------------------------------------
-- REQUEST HISTORY AND AUDIT
-- ------------------------------------------------------------

CREATE TABLE change_request_history (
    history_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id BIGINT NOT NULL REFERENCES change_requests(request_id),
    previous_status change_status,
    new_status change_status NOT NULL,
    changed_by BIGINT NOT NULL REFERENCES project_users(user_id),
    reason TEXT NOT NULL,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE audit_events (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    actor_id BIGINT REFERENCES project_users(user_id),
    event_type VARCHAR(80) NOT NULL,
    entity_type VARCHAR(80) NOT NULL,
    entity_id BIGINT,
    event_details JSONB NOT NULL DEFAULT '{}',
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ------------------------------------------------------------
-- INDEXES
-- ------------------------------------------------------------

CREATE INDEX change_requests_project_status_idx
ON change_requests(project_id, status);

CREATE INDEX change_requests_requester_idx
ON change_requests(requester_id, submitted_at DESC);

CREATE INDEX change_approvals_request_idx
ON change_approvals(request_id, decision);

CREATE INDEX audit_project_time_idx
ON audit_events(project_id, occurred_at DESC);

CREATE INDEX baseline_items_scope_idx
ON baseline_items(scope_item_id);

CREATE INDEX active_scope_items_idx
ON scope_items(project_id, item_code)
WHERE active = TRUE;

-- ------------------------------------------------------------
-- STATUS TRANSITION ENFORCEMENT
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_change_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    valid_transition BOOLEAN := FALSE;
BEGIN
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    valid_transition := CASE OLD.status
        WHEN 'SUBMITTED' THEN
            NEW.status IN ('UNDER_REVIEW', 'WITHDRAWN')
        WHEN 'UNDER_REVIEW' THEN
            NEW.status IN ('APPROVED', 'REJECTED', 'WITHDRAWN')
        WHEN 'APPROVED' THEN
            NEW.status = 'IMPLEMENTING'
        WHEN 'IMPLEMENTING' THEN
            NEW.status = 'COMPLETED'
        ELSE FALSE
    END;

    IF NOT valid_transition THEN
        RAISE EXCEPTION
            'Invalid change request transition: % -> %',
            OLD.status,
            NEW.status;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER change_status_guard
BEFORE UPDATE OF status ON change_requests
FOR EACH ROW
EXECUTE FUNCTION validate_change_transition();

-- ------------------------------------------------------------
-- AUTOMATIC STATUS HISTORY
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION record_status_history()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status IS DISTINCT FROM OLD.status THEN
        INSERT INTO change_request_history (
            request_id,
            previous_status,
            new_status,
            changed_by,
            reason
        )
        VALUES (
            NEW.request_id,
            OLD.status,
            NEW.status,
            NEW.requester_id,
            'Status changed through controlled workflow'
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER change_status_history
AFTER UPDATE OF status ON change_requests
FOR EACH ROW
EXECUTE FUNCTION record_status_history();

-- ------------------------------------------------------------
-- APPROVAL VALIDATION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_approval()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    current_status change_status;
    assessor_id BIGINT;
    project_id_value BIGINT;
    role_value user_role;
BEGIN
    SELECT cr.status, cr.project_id
    INTO current_status, project_id_value
    FROM change_requests cr
    WHERE cr.request_id = NEW.request_id
    FOR UPDATE;

    IF current_status <> 'UNDER_REVIEW' THEN
        RAISE EXCEPTION 'Request must be under review';
    END IF;

    SELECT role
    INTO role_value
    FROM project_users
    WHERE user_id = NEW.approver_id
      AND active = TRUE;

    IF role_value IS NULL OR role_value NOT IN (
        'SPONSOR',
        'FINANCE_MANAGER',
        'RISK_OFFICER'
    ) THEN
        RAISE EXCEPTION 'User is not an eligible approver';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM project_members
        WHERE project_id = project_id_value
          AND user_id = NEW.approver_id
    ) THEN
        RAISE EXCEPTION 'Approver is not a project member';
    END IF;

    SELECT assessor_id
    INTO assessor_id
    FROM change_impact_assessments
    WHERE request_id = NEW.request_id;

    IF assessor_id = NEW.approver_id THEN
        RAISE EXCEPTION 'Assessor cannot approve the same request';
    END IF;

    IF NEW.decision_reason IS NULL
       OR length(trim(NEW.decision_reason)) = 0 THEN
        RAISE EXCEPTION 'Decision reason is required';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER approval_guard
BEFORE INSERT ON change_approvals
FOR EACH ROW
EXECUTE FUNCTION validate_approval();

-- ------------------------------------------------------------
-- APPROVAL POLICY EVALUATION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION evaluate_change_request(
    p_request_id BIGINT
)
RETURNS TABLE (
    eligible BOOLEAN,
    failure_reason TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    request_record RECORD;
    assessment RECORD;
    policy_record RECORD;
    approval_count INTEGER;
    risk_approval_count INTEGER;
BEGIN
    SELECT cr.*, p.current_baseline_version
    INTO request_record
    FROM change_requests cr
    JOIN projects p ON p.project_id = cr.project_id
    WHERE cr.request_id = p_request_id;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'Request not found';
        RETURN;
    END IF;

    IF request_record.status <> 'UNDER_REVIEW' THEN
        RETURN QUERY SELECT FALSE, 'Request is not under review';
        RETURN;
    END IF;

    SELECT *
    INTO assessment
    FROM change_impact_assessments
    WHERE request_id = p_request_id;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'Impact assessment missing';
        RETURN;
    END IF;

    SELECT *
    INTO policy_record
    FROM approval_policies
    WHERE project_id = request_record.project_id
      AND active = TRUE;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'Active approval policy missing';
        RETURN;
    END IF;

    IF assessment.cost_change > policy_record.maximum_change_cost THEN
        RETURN QUERY SELECT FALSE, 'Change cost exceeds approval policy';
        RETURN;
    END IF;

    IF assessment.cost_change > (
        SELECT approved_budget
        FROM projects
        WHERE project_id = request_record.project_id
    ) THEN
        RETURN QUERY SELECT FALSE, 'Project budget exceeded';
        RETURN;
    END IF;

    IF assessment.schedule_change_days >
       policy_record.maximum_schedule_extension THEN
        RETURN QUERY SELECT FALSE, 'Schedule extension exceeds policy';
        RETURN;
    END IF;

    IF assessment.risk = 'CRITICAL'
       AND policy_record.critical_risk_requires_risk_officer THEN

        SELECT COUNT(*)
        INTO risk_approval_count
        FROM change_approvals ca
        JOIN project_users pu ON pu.user_id = ca.approver_id
        WHERE ca.request_id = p_request_id
          AND ca.decision = 'APPROVE'
          AND pu.role = 'RISK_OFFICER';

        IF risk_approval_count = 0 THEN
            RETURN QUERY SELECT FALSE, 'Risk officer approval required';
            RETURN;
        END IF;
    END IF;

    IF request_record.base_version <> request_record.current_baseline_version THEN
        RETURN QUERY SELECT FALSE, 'Baseline changed; reassessment required';
        RETURN;
    END IF;

    IF request_record.change_type = 'REMOVAL' THEN
        IF EXISTS (
            SELECT 1
            FROM scope_dependencies sd
            WHERE sd.project_id = request_record.project_id
              AND sd.prerequisite_item_id = request_record.affected_item_id
        ) THEN
            RETURN QUERY SELECT FALSE, 'Scope item has dependent deliverables';
            RETURN;
        END IF;
    END IF;

    SELECT COUNT(*)
    INTO approval_count
    FROM change_approvals
    WHERE request_id = p_request_id
      AND decision = 'APPROVE';

    IF approval_count < policy_record.minimum_approvals THEN
        RETURN QUERY SELECT FALSE, 'Required approvals not satisfied';
        RETURN;
    END IF;

    RETURN QUERY SELECT TRUE, 'All approval and policy conditions satisfied';
END;
$$;

-- ------------------------------------------------------------
-- APPROVAL DECISION PROCESSING
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE record_approval(
    p_request_id BIGINT,
    p_approver_id BIGINT,
    p_decision approval_decision,
    p_reason TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    project_id_value BIGINT;
    result RECORD;
BEGIN
    SELECT project_id
    INTO project_id_value
    FROM change_requests
    WHERE request_id = p_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request not found';
    END IF;

    INSERT INTO change_approvals (
        request_id,
        approver_id,
        decision,
        decision_reason
    )
    VALUES (
        p_request_id,
        p_approver_id,
        p_decision,
        p_reason
    );

    IF p_decision = 'REJECT' THEN
        UPDATE change_requests
        SET status = 'REJECTED',
            closed_at = CURRENT_TIMESTAMP
        WHERE request_id = p_request_id;

        RETURN;
    END IF;

    SELECT *
    INTO result
    FROM evaluate_change_request(p_request_id);

    IF NOT result.eligible THEN
        RAISE EXCEPTION 'Approval conditions failed: %',
            result.failure_reason;
    END IF;

    UPDATE change_requests
    SET status = 'APPROVED'
    WHERE request_id = p_request_id;
END;
$$;

-- ------------------------------------------------------------
-- TRANSACTION-SAFE IMPLEMENTATION
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE implement_scope_change(
    p_request_id BIGINT,
    p_actor_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    request_record RECORD;
    new_version INTEGER;
    new_baseline_id BIGINT;
    existing_item_id BIGINT;
    new_item_id BIGINT;
BEGIN
    SELECT cr.*, p.current_baseline_version
    INTO request_record
    FROM change_requests cr
    JOIN projects p ON p.project_id = cr.project_id
    WHERE cr.request_id = p_request_id
    FOR UPDATE OF cr;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request not found';
    END IF;

    IF request_record.status <> 'APPROVED' THEN
        RAISE EXCEPTION 'Only approved requests can be implemented';
    END IF;

    IF request_record.base_version <> request_record.current_baseline_version THEN
        RAISE EXCEPTION 'Baseline version mismatch; reassessment required';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM project_members pm
        JOIN project_users pu ON pu.user_id = pm.user_id
        WHERE pm.project_id = request_record.project_id
          AND pm.user_id = p_actor_id
          AND pm.membership_role IN (
              'PROJECT_MANAGER',
              'TECHNICAL_LEAD'
          )
          AND pu.active = TRUE
    ) THEN
        RAISE EXCEPTION 'Implementation actor is not authorized';
    END IF;

    UPDATE change_requests
    SET status = 'IMPLEMENTING'
    WHERE request_id = p_request_id;

    new_version := request_record.current_baseline_version + 1;

    INSERT INTO scope_baselines (
        project_id,
        version_number,
        approved_by,
        baseline_description
    )
    VALUES (
        request_record.project_id,
        new_version,
        p_actor_id,
        'Baseline published after approved change request '
            || p_request_id
    )
    RETURNING baseline_id INTO new_baseline_id;

    -- Copy the complete previous baseline before applying the change.
    INSERT INTO baseline_items (
        baseline_id,
        scope_item_id,
        item_version,
        acceptance_criteria
    )
    SELECT
        new_baseline_id,
        bi.scope_item_id,
        bi.item_version,
        bi.acceptance_criteria
    FROM baseline_items bi
    JOIN scope_baselines sb ON sb.baseline_id = bi.baseline_id
    WHERE sb.project_id = request_record.project_id
      AND sb.version_number = request_record.current_baseline_version;

    IF request_record.change_type = 'ADDITION' THEN

        INSERT INTO scope_items (
            project_id,
            item_code,
            item_name,
            description,
            deliverable
        )
        VALUES (
            request_record.project_id,
            request_record.proposed_item_code,
            request_record.proposed_item_name,
            COALESCE(request_record.proposed_description, ''),
            request_record.proposed_deliverable
        )
        RETURNING scope_item_id INTO new_item_id;

        INSERT INTO baseline_items (
            baseline_id,
            scope_item_id,
            acceptance_criteria
        )
        VALUES (
            new_baseline_id,
            new_item_id,
            request_record.proposed_acceptance_criteria
        );

    ELSIF request_record.change_type = 'MODIFICATION' THEN

        UPDATE scope_items
        SET item_name = request_record.proposed_item_name,
            description = COALESCE(
                request_record.proposed_description,
                description
            ),
            deliverable = request_record.proposed_deliverable
        WHERE scope_item_id = request_record.affected_item_id;

        UPDATE baseline_items
        SET item_version = item_version + 1,
            acceptance_criteria =
                request_record.proposed_acceptance_criteria
        WHERE baseline_id = new_baseline_id
          AND scope_item_id = request_record.affected_item_id;

    ELSIF request_record.change_type = 'REMOVAL' THEN

        IF EXISTS (
            SELECT 1
            FROM scope_dependencies
            WHERE project_id = request_record.project_id
              AND prerequisite_item_id = request_record.affected_item_id
        ) THEN
            RAISE EXCEPTION 'Cannot remove a required scope dependency';
        END IF;

        DELETE FROM baseline_items
        WHERE baseline_id = new_baseline_id
          AND scope_item_id = request_record.affected_item_id;

        UPDATE scope_items
        SET active = FALSE
        WHERE scope_item_id = request_record.affected_item_id;

    END IF;

    UPDATE projects
    SET current_baseline_version = new_version
    WHERE project_id = request_record.project_id;

    UPDATE change_requests
    SET status = 'COMPLETED',
        closed_at = CURRENT_TIMESTAMP
    WHERE request_id = p_request_id;

    INSERT INTO audit_events (
        project_id,
        actor_id,
        event_type,
        entity_type,
        entity_id,
        event_details
    )
    VALUES (
        request_record.project_id,
        p_actor_id,
        'BASELINE_PUBLISHED',
        'CHANGE_REQUEST',
        p_request_id,
        jsonb_build_object(
            'baseline_version', new_version,
            'baseline_id', new_baseline_id
        )
    );
END;
$$;

-- ------------------------------------------------------------
-- MERGE-INDEPENDENT SCOPE ELIGIBILITY VIEW
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW change_eligibility AS
SELECT
    cr.request_id,
    cr.project_id,
    cr.request_number,
    cr.title,
    cr.status,
    cr.base_version,
    p.current_baseline_version,
    COALESCE(a.cost_change, 0) AS cost_change,
    COALESCE(a.schedule_change_days, 0) AS schedule_change_days,
    a.risk,
    COALESCE(
        (
            SELECT COUNT(*)
            FROM change_approvals ca
            WHERE ca.request_id = cr.request_id
              AND ca.decision = 'APPROVE'
        ),
        0
    ) AS approval_count,
    CASE
        WHEN cr.status <> 'UNDER_REVIEW'
            THEN 'NOT_UNDER_REVIEW'
        WHEN a.assessment_id IS NULL
            THEN 'IMPACT_ASSESSMENT_MISSING'
        WHEN cr.base_version <> p.current_baseline_version
            THEN 'BASELINE_OUTDATED'
        WHEN a.cost_change > ap.maximum_change_cost
            THEN 'COST_LIMIT_EXCEEDED'
        WHEN a.schedule_change_days > ap.maximum_schedule_extension
            THEN 'SCHEDULE_LIMIT_EXCEEDED'
        ELSE 'REQUIRES_APPROVAL_EVALUATION'
    END AS eligibility_status
FROM change_requests cr
JOIN projects p ON p.project_id = cr.project_id
LEFT JOIN change_impact_assessments a
    ON a.request_id = cr.request_id
LEFT JOIN approval_policies ap
    ON ap.project_id = cr.project_id
   AND ap.active = TRUE;

-- ------------------------------------------------------------
-- REPORTING VIEW
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW project_scope_dashboard AS
SELECT
    p.project_id,
    p.project_code,
    p.project_name,
    p.approved_budget,
    p.current_baseline_version,
    COUNT(cr.request_id) AS total_requests,
    COUNT(cr.request_id) FILTER (
        WHERE cr.status = 'SUBMITTED'
    ) AS submitted_requests,
    COUNT(cr.request_id) FILTER (
        WHERE cr.status = 'UNDER_REVIEW'
    ) AS under_review_requests,
    COUNT(cr.request_id) FILTER (
        WHERE cr.status = 'APPROVED'
    ) AS approved_requests,
    COUNT(cr.request_id) FILTER (
        WHERE cr.status = 'COMPLETED'
    ) AS completed_requests,
    COUNT(cr.request_id) FILTER (
        WHERE cr.status = 'REJECTED'
    ) AS rejected_requests
FROM projects p
LEFT JOIN change_requests cr
    ON cr.project_id = p.project_id
GROUP BY
    p.project_id,
    p.project_code,
    p.project_name,
    p.approved_budget,
    p.current_baseline_version;

COMMIT;

-- ============================================================
-- SAMPLE DATA
-- ============================================================

BEGIN;

SET search_path TO scope_mgmt, public;

INSERT INTO projects (
    project_code,
    project_name,
    approved_budget,
    maximum_schedule_days
)
VALUES (
    'SEC-2026',
    'Enterprise Security Platform',
    100000,
    60
);

INSERT INTO project_users (username, full_name, role)
VALUES
    ('pm', 'Project Manager', 'PROJECT_MANAGER'),
    ('engineer', 'Technical Lead', 'TECHNICAL_LEAD'),
    ('sponsor', 'Project Sponsor', 'SPONSOR'),
    ('finance', 'Finance Manager', 'FINANCE_MANAGER'),
    ('risk', 'Risk Officer', 'RISK_OFFICER'),
    ('analyst', 'Business Analyst', 'TECHNICAL_LEAD');

INSERT INTO project_members (
    project_id,
    user_id,
    membership_role
)
SELECT
    1,
    user_id,
    role
FROM project_users;

INSERT INTO scope_baselines (
    project_id,
    version_number,
    approved_by,
    baseline_description
)
VALUES (
    1,
    1,
    (SELECT user_id FROM project_users WHERE username = 'sponsor'),
    'Initial approved project scope'
);

INSERT INTO scope_items (
    project_id,
    item_code,
    item_name,
    description,
    deliverable
)
VALUES
    (
        1,
        'DEL-001',
        'Authentication',
        'Secure authentication functionality',
        'Authentication service'
    ),
    (
        1,
        'DEL-002',
        'Reporting',
        'Management reporting functionality',
        'Reporting dashboard'
    ),
    (
        1,
        'DEL-004',
        'Security Logging',
        'Centralized security logging',
        'Logging service'
    );

INSERT INTO baseline_items (
    baseline_id,
    scope_item_id,
    acceptance_criteria
)
SELECT
    1,
    scope_item_id,
    CASE item_code
        WHEN 'DEL-001' THEN
            '["MFA enabled", "Audit logging enabled"]'::jsonb
        WHEN 'DEL-002' THEN
            '["Export supported", "Reports validated"]'::jsonb
        ELSE
            '["Events captured", "Retention configured"]'::jsonb
    END
FROM scope_items
WHERE project_id = 1;

INSERT INTO scope_dependencies (
    project_id,
    dependent_item_id,
    prerequisite_item_id
)
SELECT
    1,
    dependent.scope_item_id,
    prerequisite.scope_item_id
FROM scope_items dependent
JOIN scope_items prerequisite
    ON prerequisite.project_id = dependent.project_id
WHERE dependent.item_code = 'DEL-002'
  AND prerequisite.item_code = 'DEL-001';

INSERT INTO approval_policies (
    project_id,
    minimum_approvals,
    maximum_change_cost,
    maximum_schedule_extension,
    critical_risk_requires_risk_officer
)
VALUES (1, 1, 15000, 30, TRUE);

-- ------------------------------------------------------------
-- REQUEST 1: VALID ADDITION
-- ------------------------------------------------------------

INSERT INTO change_requests (
    project_id,
    request_number,
    title,
    description,
    change_type,
    priority,
    proposed_item_code,
    proposed_item_name,
    proposed_description,
    proposed_deliverable,
    proposed_acceptance_criteria,
    requester_id,
    base_version
)
VALUES (
    1,
    'CR-001',
    'Add audit analytics',
    'Introduce analytics for centralized audit events.',
    'ADDITION',
    'MEDIUM',
    'DEL-003',
    'Audit Analytics',
    'Analytics for security audit events.',
    'Audit analytics dashboard',
    '["Searchable events", "Export support"]'::jsonb,
    (SELECT user_id FROM project_users WHERE username = 'pm'),
    1
);

INSERT INTO change_impact_assessments (
    request_id,
    assessor_id,
    cost_change,
    schedule_change_days,
    resource_change,
    risk,
    technical_impact,
    operational_impact
)
VALUES (
    1,
    (SELECT user_id FROM project_users WHERE username = 'engineer'),
    8000,
    12,
    2,
    'MEDIUM',
    'New analytics service required.',
    'Additional dashboard maintenance.'
);

UPDATE change_requests
SET status = 'UNDER_REVIEW'
WHERE request_id = 1;

-- ------------------------------------------------------------
-- REQUEST 2: COST POLICY FAILURE
-- ------------------------------------------------------------

INSERT INTO change_requests (
    project_id,
    request_number,
    title,
    description,
    change_type,
    priority,
    proposed_item_code,
    proposed_item_name,
    proposed_deliverable,
    proposed_acceptance_criteria,
    requester_id,
    base_version
)
VALUES (
    1,
    'CR-002',
    'Add advanced reporting infrastructure',
    'Introduce an additional reporting platform.',
    'ADDITION',
    'HIGH',
    'DEL-005',
    'Advanced Reporting',
    'Advanced reporting infrastructure',
    '["Validated analytics"]'::jsonb,
    (SELECT user_id FROM project_users WHERE username = 'pm'),
    1
);

INSERT INTO change_impact_assessments (
    request_id,
    assessor_id,
    cost_change,
    schedule_change_days,
    resource_change,
    risk,
    technical_impact,
    operational_impact
)
VALUES (
    2,
    (SELECT user_id FROM project_users WHERE username = 'engineer'),
    25000,
    20,
    4,
    'HIGH',
    'New reporting infrastructure required.',
    'Additional support personnel required.'
);

UPDATE change_requests
SET status = 'UNDER_REVIEW'
WHERE request_id = 2;

-- ------------------------------------------------------------
-- REQUEST 3: CRITICAL RISK FAILURE
-- ------------------------------------------------------------

INSERT INTO change_requests (
    project_id,
    request_number,
    title,
    description,
    change_type,
    priority,
    proposed_item_code,
    proposed_item_name,
    proposed_deliverable,
    proposed_acceptance_criteria,
    requester_id,
    base_version
)
VALUES (
    1,
    'CR-003',
    'Introduce external security integration',
    'Integrate an external security service.',
    'ADDITION',
    'CRITICAL',
    'DEL-006',
    'External Security Integration',
    'External security integration service',
    '["Secure integration verified"]'::jsonb,
    (SELECT user_id FROM project_users WHERE username = 'pm'),
    1
);

INSERT INTO change_impact_assessments (
    request_id,
    assessor_id,
    cost_change,
    schedule_change_days,
    resource_change,
    risk,
    technical_impact,
    operational_impact
)
VALUES (
    3,
    (SELECT user_id FROM project_users WHERE username = 'engineer'),
    5000,
    10,
    2,
    'CRITICAL',
    'External integration increases security exposure.',
    'Additional monitoring and incident response required.'
);

UPDATE change_requests
SET status = 'UNDER_REVIEW'
WHERE request_id = 3;

-- ------------------------------------------------------------
-- SAMPLE APPROVAL
-- ------------------------------------------------------------

CALL record_approval(
    1,
    (SELECT user_id FROM project_users WHERE username = 'sponsor'),
    'APPROVE',
    'Approved within financial and schedule limits.'
);

-- ------------------------------------------------------------
-- SAMPLE REJECTION
-- ------------------------------------------------------------

INSERT INTO change_requests (
    project_id,
    request_number,
    title,
    description,
    change_type,
    priority,
    affected_item_id,
    requester_id,
    base_version
)
VALUES (
    1,
    'CR-004',
    'Remove reporting module',
    'Propose removing reporting from project deliverables.',
    'REMOVAL',
    'MEDIUM',
    (SELECT scope_item_id FROM scope_items WHERE item_code = 'DEL-002'),
    (SELECT user_id FROM project_users WHERE username = 'pm'),
    1
);

INSERT INTO change_impact_assessments (
    request_id,
    assessor_id,
    cost_change,
    schedule_change_days,
    resource_change,
    risk,
    technical_impact,
    operational_impact
)
VALUES (
    4,
    (SELECT user_id FROM project_users WHERE username = 'engineer'),
    1000,
    3,
    1,
    'HIGH',
    'Reporting functionality will be removed.',
    'Existing reporting users will require an alternative.'
);

UPDATE change_requests
SET status = 'UNDER_REVIEW'
WHERE request_id = 4;

CALL record_approval(
    4,
    (SELECT user_id FROM project_users WHERE username = 'sponsor'),
    'REJECT',
    'Reporting is an approved contractual deliverable.'
);

COMMIT;

-- ============================================================
-- REPORTING AND EVALUATION QUERIES
-- ============================================================

SET search_path TO scope_mgmt, public;

-- 1. Retrieve all project change requests.
SELECT
    request_number,
    title,
    change_type,
    status,
    priority,
    base_version,
    submitted_at
FROM change_requests
WHERE project_id = 1
ORDER BY submitted_at;

-- 2. Retrieve complete impact assessments.
SELECT
    cr.request_number,
    cr.title,
    ia.cost_change,
    ia.schedule_change_days,
    ia.resource_change,
    ia.risk,
    ia.technical_impact,
    ia.operational_impact
FROM change_requests cr
JOIN change_impact_assessments ia
    ON ia.request_id = cr.request_id
WHERE cr.project_id = 1;

-- 3. Evaluate request eligibility.
SELECT *
FROM evaluate_change_request(1);

-- 4. Identify requests exceeding approval limits.
SELECT
    cr.request_number,
    ia.cost_change,
    ap.maximum_change_cost,
    ia.schedule_change_days,
    ap.maximum_schedule_extension
FROM change_requests cr
JOIN change_impact_assessments ia
    ON ia.request_id = cr.request_id
JOIN approval_policies ap
    ON ap.project_id = cr.project_id
   AND ap.active = TRUE
WHERE ia.cost_change > ap.maximum_change_cost
   OR ia.schedule_change_days > ap.maximum_schedule_extension;

-- 5. Aggregate request status.
SELECT
    status,
    COUNT(*) AS request_count
FROM change_requests
WHERE project_id = 1
GROUP BY status
ORDER BY status;

-- 6. Calculate cumulative estimated change costs.
SELECT
    cr.project_id,
    SUM(ia.cost_change) AS total_proposed_cost,
    COUNT(*) AS assessed_changes
FROM change_requests cr
JOIN change_impact_assessments ia
    ON ia.request_id = cr.request_id
WHERE cr.project_id = 1
GROUP BY cr.project_id;

-- 7. Display approval decisions and reviewers.
SELECT
    cr.request_number,
    pu.username,
    pu.role,
    ca.decision,
    ca.decision_reason,
    ca.decided_at
FROM change_approvals ca
JOIN change_requests cr ON cr.request_id = ca.request_id
JOIN project_users pu ON pu.user_id = ca.approver_id
ORDER BY ca.decided_at;

-- 8. Display the project dashboard.
SELECT *
FROM project_scope_dashboard
WHERE project_id = 1;

-- 9. Find changes submitted against outdated baselines.
SELECT
    request_number,
    title,
    base_version,
    current_baseline_version
FROM change_eligibility
WHERE base_version <> current_baseline_version;

-- 10. Display complete request history.
SELECT
    cr.request_number,
    h.previous_status,
    h.new_status,
    pu.username AS changed_by,
    h.reason,
    h.changed_at
FROM change_request_history h
JOIN change_requests cr ON cr.request_id = h.request_id
JOIN project_users pu ON pu.user_id = h.changed_by
ORDER BY h.changed_at;

-- 11. Identify dependent deliverables.
SELECT
    dependent.item_code AS dependent_item,
    prerequisite.item_code AS prerequisite_item
FROM scope_dependencies sd
JOIN scope_items dependent
    ON dependent.scope_item_id = sd.dependent_item_id
JOIN scope_items prerequisite
    ON prerequisite.scope_item_id = sd.prerequisite_item_id
WHERE sd.project_id = 1;

-- 12. Inspect audit events.
SELECT
    audit_id,
    event_type,
    entity_type,
    entity_id,
    event_details,
    occurred_at
FROM audit_events
WHERE project_id = 1
ORDER BY occurred_at DESC;

-- ============================================================
-- IMPLEMENT APPROVED REQUEST
--
-- Run this section as a separate transaction.
-- The project manager or technical lead must be authorized.
-- ============================================================

BEGIN;

CALL implement_scope_change(
    1,
    (SELECT user_id FROM project_users WHERE username = 'pm')
);

COMMIT;

-- Verify the new baseline.
SELECT
    p.project_name,
    p.current_baseline_version,
    sb.baseline_id,
    sb.baseline_description
FROM projects p
JOIN scope_baselines sb
    ON sb.project_id = p.project_id
   AND sb.version_number = p.current_baseline_version
WHERE p.project_id = 1;

-- Verify active items in the current baseline.
SELECT
    si.item_code,
    si.item_name,
    bi.item_version,
    bi.acceptance_criteria
FROM projects p
JOIN scope_baselines sb
    ON sb.project_id = p.project_id
   AND sb.version_number = p.current_baseline_version
JOIN baseline_items bi
    ON bi.baseline_id = sb.baseline_id
JOIN scope_items si
    ON si.scope_item_id = bi.scope_item_id
WHERE p.project_id = 1
ORDER BY si.item_code;
