-- ============================================================
-- PROJECT CHANGE MANAGEMENT SYSTEM
-- PostgreSQL 15+
--
-- Lifecycle:
-- Submission -> Assessment -> Review -> Approval
-- -> Scheduling -> Implementation -> Verification -> Closure
--
-- Separate rollback workflow and immutable audit history.
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS change_management;

SET search_path TO change_management, public;

-- ============================================================
-- 1. DOMAIN TYPES
-- ============================================================

CREATE TYPE change_type AS ENUM (
    'SCOPE',
    'COST',
    'SCHEDULE',
    'TECHNICAL',
    'SECURITY',
    'QUALITY',
    'RESOURCE'
);

CREATE TYPE change_priority AS ENUM (
    'LOW',
    'MEDIUM',
    'HIGH',
    'CRITICAL'
);

CREATE TYPE change_status AS ENUM (
    'SUBMITTED',
    'UNDER_REVIEW',
    'APPROVED',
    'REJECTED',
    'SCHEDULED',
    'IMPLEMENTING',
    'IMPLEMENTED',
    'VERIFIED',
    'CLOSED',
    'ROLLED_BACK'
);

CREATE TYPE review_decision AS ENUM (
    'APPROVE',
    'REJECT',
    'REQUEST_CHANGES'
);

CREATE TYPE execution_result AS ENUM (
    'SUCCESS',
    'FAILURE',
    'PARTIAL'
);

-- ============================================================
-- 2. USERS AND PROJECTS
-- ============================================================

CREATE TABLE app_users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    email VARCHAR(254) NOT NULL UNIQUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (length(trim(full_name)) > 0)
);

CREATE TABLE user_roles (
    user_id BIGINT NOT NULL REFERENCES app_users(user_id),
    role_name VARCHAR(40) NOT NULL,

    PRIMARY KEY (user_id, role_name),

    CHECK (role_name IN (
        'REQUESTER',
        'ASSESSOR',
        'REVIEWER',
        'PROJECT_MANAGER',
        'ENGINEER',
        'VERIFIER',
        'ROLLBACK_OPERATOR'
    ))
);

CREATE TABLE projects (
    project_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_code VARCHAR(40) NOT NULL UNIQUE,
    project_name VARCHAR(200) NOT NULL,
    baseline_budget NUMERIC(15,2) NOT NULL,
    baseline_duration_days INTEGER NOT NULL,
    project_manager_id BIGINT REFERENCES app_users(user_id),
    project_status VARCHAR(30) NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (baseline_budget >= 0),
    CHECK (baseline_duration_days >= 0),
    CHECK (project_status IN ('ACTIVE', 'ON_HOLD', 'COMPLETED', 'CANCELLED'))
);

-- ============================================================
-- 3. GOVERNANCE POLICIES
-- ============================================================

CREATE TABLE approval_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    policy_name VARCHAR(150) NOT NULL,
    minimum_approvals INTEGER NOT NULL DEFAULT 2,
    financial_threshold NUMERIC(15,2) NOT NULL DEFAULT 10000,
    high_risk_threshold INTEGER NOT NULL DEFAULT 8,
    security_extra_approval BOOLEAN NOT NULL DEFAULT TRUE,
    independent_verification BOOLEAN NOT NULL DEFAULT TRUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,

    CHECK (minimum_approvals >= 1),
    CHECK (financial_threshold >= 0),
    CHECK (high_risk_threshold BETWEEN 1 AND 10)
);

CREATE TABLE project_policy_assignments (
    project_id BIGINT PRIMARY KEY REFERENCES projects(project_id),
    policy_id BIGINT NOT NULL REFERENCES approval_policies(policy_id)
);

-- ============================================================
-- 4. CHANGE REQUESTS
-- ============================================================

CREATE TABLE change_requests (
    change_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    project_id BIGINT NOT NULL REFERENCES projects(project_id),

    request_number VARCHAR(50) NOT NULL UNIQUE,
    title VARCHAR(250) NOT NULL,
    description TEXT NOT NULL,

    change_category change_type NOT NULL,
    priority change_priority NOT NULL,

    requester_id BIGINT NOT NULL REFERENCES app_users(user_id),

    baseline_cost NUMERIC(15,2) NOT NULL,
    baseline_duration_days INTEGER NOT NULL,

    status change_status NOT NULL DEFAULT 'SUBMITTED',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (length(trim(title)) > 0),
    CHECK (length(trim(description)) > 0),
    CHECK (baseline_cost >= 0),
    CHECK (baseline_duration_days >= 0)
);

-- ============================================================
-- 5. IMPACT ASSESSMENTS
-- ============================================================

CREATE TABLE impact_assessments (
    assessment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL UNIQUE
        REFERENCES change_requests(change_id),

    assessor_id BIGINT NOT NULL REFERENCES app_users(user_id),

    cost_increase NUMERIC(15,2) NOT NULL,
    schedule_delay_days INTEGER NOT NULL,
    risk_score INTEGER NOT NULL,

    technical_impact TEXT NOT NULL,
    mitigation_plan TEXT NOT NULL,

    assessed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (cost_increase >= 0),
    CHECK (schedule_delay_days >= 0),
    CHECK (risk_score BETWEEN 1 AND 10),
    CHECK (length(trim(technical_impact)) > 0),
    CHECK (length(trim(mitigation_plan)) > 0)
);

CREATE TABLE affected_teams (
    assessment_id BIGINT NOT NULL
        REFERENCES impact_assessments(assessment_id),

    team_name VARCHAR(120) NOT NULL,

    PRIMARY KEY (assessment_id, team_name)
);

-- ============================================================
-- 6. REVIEW DECISIONS AND APPROVALS
-- ============================================================

CREATE TABLE change_reviews (
    review_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),

    reviewer_id BIGINT NOT NULL
        REFERENCES app_users(user_id),

    decision review_decision NOT NULL,
    comments TEXT NOT NULL,

    reviewed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (change_id, reviewer_id),

    CHECK (length(trim(comments)) > 0)
);

-- ============================================================
-- 7. IMPLEMENTATION AND VERIFICATION
-- ============================================================

CREATE TABLE implementation_records (
    implementation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL UNIQUE
        REFERENCES change_requests(change_id),

    engineer_id BIGINT NOT NULL REFERENCES app_users(user_id),

    implementation_plan TEXT NOT NULL,
    implementation_result TEXT,

    execution_state execution_result NOT NULL DEFAULT 'PARTIAL',

    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,

    CHECK (length(trim(implementation_plan)) > 0),
    CHECK (
        completed_at IS NULL
        OR completed_at >= started_at
    )
);

CREATE TABLE verification_records (
    verification_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),

    verifier_id BIGINT NOT NULL REFERENCES app_users(user_id),

    passed BOOLEAN NOT NULL,
    evidence TEXT NOT NULL,

    verified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (length(trim(evidence)) > 0)
);

CREATE TABLE rollback_records (
    rollback_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL UNIQUE
        REFERENCES change_requests(change_id),

    operator_id BIGINT NOT NULL REFERENCES app_users(user_id),

    rollback_reason TEXT NOT NULL,
    recovery_details TEXT,

    rolled_back_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (length(trim(rollback_reason)) > 0)
);

-- ============================================================
-- 8. CHANGE HISTORY AND AUDIT
-- ============================================================

CREATE TABLE change_audit (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),

    actor_id BIGINT REFERENCES app_users(user_id),

    event_type VARCHAR(80) NOT NULL,
    previous_status change_status,
    new_status change_status,

    event_details JSONB NOT NULL DEFAULT '{}'::JSONB,

    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_changes_project_status
    ON change_requests(project_id, status);

CREATE INDEX idx_changes_priority
    ON change_requests(priority, created_at DESC);

CREATE INDEX idx_reviews_change_decision
    ON change_reviews(change_id, decision);

CREATE INDEX idx_assessment_risk
    ON impact_assessments(risk_score DESC);

CREATE INDEX idx_audit_change_time
    ON change_audit(change_id, occurred_at DESC);

CREATE INDEX idx_audit_details
    ON change_audit USING GIN(event_details);

-- ============================================================
-- 9. ROLE VALIDATION
-- ============================================================

CREATE OR REPLACE FUNCTION has_role(
    p_user_id BIGINT,
    p_role VARCHAR
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM app_users u
        JOIN user_roles r ON r.user_id = u.user_id
        WHERE u.user_id = p_user_id
          AND u.active
          AND r.role_name = p_role
    );
$$;

-- ============================================================
-- 10. AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE FUNCTION audit_change_status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := NOW();

    IF OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO change_audit (
            change_id,
            event_type,
            previous_status,
            new_status,
            event_details
        )
        VALUES (
            NEW.change_id,
            'STATUS_TRANSITION',
            OLD.status,
            NEW.status,
            jsonb_build_object(
                'request_number', NEW.request_number
            )
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_change_status_audit
BEFORE UPDATE OF status ON change_requests
FOR EACH ROW
EXECUTE FUNCTION audit_change_status();

-- Prevent modifications to audit history through ordinary DML.
CREATE OR REPLACE FUNCTION prevent_audit_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'Audit records cannot be modified or deleted.';
END;
$$;

CREATE TRIGGER trg_immutable_audit_update
BEFORE UPDATE OR DELETE ON change_audit
FOR EACH ROW
EXECUTE FUNCTION prevent_audit_mutation();

-- ============================================================
-- 11. APPROVAL REQUIREMENT FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION required_approvals(
    p_change_id BIGINT
)
RETURNS INTEGER
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_required INTEGER;
    v_threshold NUMERIC(15,2);
    v_risk_threshold INTEGER;
    v_security_extra BOOLEAN;
    v_cost NUMERIC(15,2);
    v_risk INTEGER;
    v_category change_type;
    v_policy_active BOOLEAN;
BEGIN
    SELECT
        p.minimum_approvals,
        p.financial_threshold,
        p.high_risk_threshold,
        p.security_extra_approval,
        p.active,
        a.cost_increase,
        a.risk_score,
        c.change_category
    INTO
        v_required,
        v_threshold,
        v_risk_threshold,
        v_security_extra,
        v_policy_active,
        v_cost,
        v_risk,
        v_category
    FROM change_requests c
    JOIN project_policy_assignments x
        ON x.project_id = c.project_id
    JOIN approval_policies p
        ON p.policy_id = x.policy_id
    JOIN impact_assessments a
        ON a.change_id = c.change_id
    WHERE c.change_id = p_change_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Request or active policy assessment missing for %',
            p_change_id;
    END IF;

    IF NOT v_policy_active THEN
        RAISE EXCEPTION 'Assigned approval policy is inactive.';
    END IF;

    IF v_cost > v_threshold THEN
        v_required := v_required + 1;
    END IF;

    IF v_risk >= v_risk_threshold THEN
        v_required := v_required + 1;
    END IF;

    IF v_category = 'SECURITY' AND v_security_extra THEN
        v_required := v_required + 1;
    END IF;

    RETURN v_required;
END;
$$;

-- ============================================================
-- 12. APPROVAL ELIGIBILITY FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION approval_eligibility(
    p_change_id BIGINT
)
RETURNS TABLE (
    approved_count BIGINT,
    required_count INTEGER,
    remaining_count BIGINT,
    eligible BOOLEAN
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_required INTEGER;
    v_approved BIGINT;
BEGIN
    v_required := required_approvals(p_change_id);

    SELECT COUNT(*)
    INTO v_approved
    FROM change_reviews
    WHERE change_id = p_change_id
      AND decision = 'APPROVE';

    RETURN QUERY
    SELECT
        v_approved,
        v_required,
        GREATEST(0, v_required - v_approved),
        v_approved >= v_required;
END;
$$;

-- ============================================================
-- 13. CENTRALIZED STATE TRANSITION FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION transition_change(
    p_change_id BIGINT,
    p_actor_id BIGINT,
    p_new_status change_status,
    p_details JSONB DEFAULT '{}'::JSONB
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_old_status change_status;
    v_allowed BOOLEAN := FALSE;
BEGIN
    SELECT status
    INTO v_old_status
    FROM change_requests
    WHERE change_id = p_change_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request does not exist.';
    END IF;

    v_allowed := CASE v_old_status
        WHEN 'SUBMITTED' THEN
            p_new_status = 'UNDER_REVIEW'

        WHEN 'UNDER_REVIEW' THEN
            p_new_status IN (
                'APPROVED', 'REJECTED', 'SUBMITTED'
            )

        WHEN 'APPROVED' THEN
            p_new_status IN ('SCHEDULED', 'ROLLED_BACK')

        WHEN 'SCHEDULED' THEN
            p_new_status IN ('IMPLEMENTING', 'ROLLED_BACK')

        WHEN 'IMPLEMENTING' THEN
            p_new_status IN ('IMPLEMENTED', 'ROLLED_BACK')

        WHEN 'IMPLEMENTED' THEN
            p_new_status IN ('VERIFIED', 'ROLLED_BACK')

        WHEN 'VERIFIED' THEN
            p_new_status IN ('CLOSED', 'ROLLED_BACK')

        ELSE FALSE
    END;

    IF NOT v_allowed THEN
        RAISE EXCEPTION
            'Invalid transition: % -> %',
            v_old_status,
            p_new_status;
    END IF;

    UPDATE change_requests
    SET status = p_new_status
    WHERE change_id = p_change_id;

    INSERT INTO change_audit (
        change_id,
        actor_id,
        event_type,
        previous_status,
        new_status,
        event_details
    )
    VALUES (
        p_change_id,
        p_actor_id,
        'WORKFLOW_TRANSITION',
        v_old_status,
        p_new_status,
        p_details
    );
END;
$$;

-- ============================================================
-- 14. APPROVAL PROCESSING PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE record_review(
    p_change_id BIGINT,
    p_reviewer_id BIGINT,
    p_decision review_decision,
    p_comments TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status change_status;
    v_requester BIGINT;
    v_eligible BOOLEAN;
BEGIN
    SELECT status, requester_id
    INTO v_status, v_requester
    FROM change_requests
    WHERE change_id = p_change_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request not found.';
    END IF;

    IF v_status <> 'UNDER_REVIEW' THEN
        RAISE EXCEPTION 'Request is not under review.';
    END IF;

    IF NOT has_role(p_reviewer_id, 'REVIEWER') THEN
        RAISE EXCEPTION 'Reviewer role required.';
    END IF;

    IF p_reviewer_id = v_requester THEN
        RAISE EXCEPTION 'Self-approval is prohibited.';
    END IF;

    IF p_comments IS NULL OR length(trim(p_comments)) = 0 THEN
        RAISE EXCEPTION 'Review comments are required.';
    END IF;

    INSERT INTO change_reviews (
        change_id,
        reviewer_id,
        decision,
        comments
    )
    VALUES (
        p_change_id,
        p_reviewer_id,
        p_decision,
        p_comments
    );

    INSERT INTO change_audit (
        change_id,
        actor_id,
        event_type,
        event_details
    )
    VALUES (
        p_change_id,
        p_reviewer_id,
        'REVIEW_RECORDED',
        jsonb_build_object(
            'decision', p_decision,
            'comments', p_comments
        )
    );

    IF p_decision = 'REJECT' THEN
        CALL transition_change(
            p_change_id,
            p_reviewer_id,
            'REJECTED',
            jsonb_build_object('reason', p_comments)
        );

    ELSIF p_decision = 'REQUEST_CHANGES' THEN
        CALL transition_change(
            p_change_id,
            p_reviewer_id,
            'SUBMITTED',
            jsonb_build_object('reason', p_comments)
        );

    ELSE
        SELECT e.eligible
        INTO v_eligible
        FROM approval_eligibility(p_change_id) e;

        IF v_eligible THEN
            CALL transition_change(
                p_change_id,
                p_reviewer_id,
                'APPROVED',
                jsonb_build_object('approval_policy_satisfied', TRUE)
            );
        END IF;
    END IF;
END;
$$;

-- ============================================================
-- 15. IMPLEMENTATION PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE start_implementation(
    p_change_id BIGINT,
    p_engineer_id BIGINT,
    p_plan TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT has_role(p_engineer_id, 'ENGINEER') THEN
        RAISE EXCEPTION 'Engineer role required.';
    END IF;

    IF p_plan IS NULL OR length(trim(p_plan)) = 0 THEN
        RAISE EXCEPTION 'Implementation plan required.';
    END IF;

    CALL transition_change(
        p_change_id,
        p_engineer_id,
        'IMPLEMENTING'
    );

    INSERT INTO implementation_records (
        change_id,
        engineer_id,
        implementation_plan
    )
    VALUES (
        p_change_id,
        p_engineer_id,
        p_plan
    );
END;
$$;

CREATE OR REPLACE PROCEDURE complete_implementation(
    p_change_id BIGINT,
    p_engineer_id BIGINT,
    p_result TEXT,
    p_execution_state execution_result
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT has_role(p_engineer_id, 'ENGINEER') THEN
        RAISE EXCEPTION 'Engineer role required.';
    END IF;

    IF p_result IS NULL OR length(trim(p_result)) = 0 THEN
        RAISE EXCEPTION 'Implementation result required.';
    END IF;

    IF p_execution_state <> 'SUCCESS' THEN
        RAISE EXCEPTION
            'Only successful implementations may advance to verification.';
    END IF;

    UPDATE implementation_records
    SET implementation_result = p_result,
        execution_state = p_execution_state,
        completed_at = NOW()
    WHERE change_id = p_change_id
      AND engineer_id = p_engineer_id
      AND completed_at IS NULL;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Active implementation record not found.';
    END IF;

    CALL transition_change(
        p_change_id,
        p_engineer_id,
        'IMPLEMENTED',
        jsonb_build_object('result', p_result)
    );
END;
$$;

-- ============================================================
-- 16. VERIFICATION PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE verify_implementation(
    p_change_id BIGINT,
    p_verifier_id BIGINT,
    p_passed BOOLEAN,
    p_evidence TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_requester BIGINT;
BEGIN
    IF NOT has_role(p_verifier_id, 'VERIFIER') THEN
        RAISE EXCEPTION 'Verifier role required.';
    END IF;

    SELECT requester_id
    INTO v_requester
    FROM change_requests
    WHERE change_id = p_change_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Request not found.';
    END IF;

    IF p_verifier_id = v_requester THEN
        RAISE EXCEPTION 'Independent verification required.';
    END IF;

    IF p_evidence IS NULL OR length(trim(p_evidence)) = 0 THEN
        RAISE EXCEPTION 'Verification evidence required.';
    END IF;

    INSERT INTO verification_records (
        change_id,
        verifier_id,
        passed,
        evidence
    )
    VALUES (
        p_change_id,
        p_verifier_id,
        p_passed,
        p_evidence
    );

    IF p_passed THEN
        CALL transition_change(
            p_change_id,
            p_verifier_id,
            'VERIFIED'
        );
    ELSE
        INSERT INTO rollback_records (
            change_id,
            operator_id,
            rollback_reason
        )
        SELECT
            p_change_id,
            p_verifier_id,
            'Verification failed: ' || p_evidence
        WHERE has_role(p_verifier_id, 'ROLLBACK_OPERATOR');

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Verification failed. Authorized rollback operator required.';
        END IF;

        CALL transition_change(
            p_change_id,
            p_verifier_id,
            'ROLLED_BACK',
            jsonb_build_object('reason', p_evidence)
        );
    END IF;
END;
$$;

-- ============================================================
-- 17. ROLLBACK PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE rollback_change(
    p_change_id BIGINT,
    p_operator_id BIGINT,
    p_reason TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT has_role(p_operator_id, 'ROLLBACK_OPERATOR') THEN
        RAISE EXCEPTION 'Rollback operator role required.';
    END IF;

    IF p_reason IS NULL OR length(trim(p_reason)) = 0 THEN
        RAISE EXCEPTION 'Rollback reason required.';
    END IF;

    INSERT INTO rollback_records (
        change_id,
        operator_id,
        rollback_reason
    )
    VALUES (
        p_change_id,
        p_operator_id,
        p_reason
    );

    CALL transition_change(
        p_change_id,
        p_operator_id,
        'ROLLED_BACK',
        jsonb_build_object('reason', p_reason)
    );
END;
$$;

-- ============================================================
-- 18. CLOSURE PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE close_change(
    p_change_id BIGINT,
    p_manager_id BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT has_role(p_manager_id, 'PROJECT_MANAGER') THEN
        RAISE EXCEPTION 'Project manager role required.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM project_policy_assignments x
        JOIN approval_policies p ON p.policy_id = x.policy_id
        JOIN change_requests c ON c.project_id = x.project_id
        WHERE c.change_id = p_change_id
          AND p.active
          AND p.independent_verification
    ) THEN
        RAISE EXCEPTION 'Active verification policy required.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM verification_records
        WHERE change_id = p_change_id
          AND passed
    ) THEN
        RAISE EXCEPTION 'Successful verification is required.';
    END IF;

    CALL transition_change(
        p_change_id,
        p_manager_id,
        'CLOSED'
    );
END;
$$;

-- ============================================================
-- 19. REPORTING VIEW
-- ============================================================

CREATE VIEW change_management_report AS
SELECT
    c.change_id,
    c.request_number,
    p.project_code,
    p.project_name,
    c.title,
    c.change_category,
    c.priority,
    c.status,
    u.full_name AS requester,

    c.baseline_cost,
    c.baseline_duration_days,

    COALESCE(a.cost_increase, 0) AS additional_cost,
    COALESCE(a.schedule_delay_days, 0) AS schedule_delay_days,
    a.risk_score,

    COALESCE(r.approved_count, 0) AS approved_count,
    r.required_count,
    r.eligible AS approval_eligible,

    c.created_at,
    c.updated_at

FROM change_requests c

JOIN projects p
    ON p.project_id = c.project_id

JOIN app_users u
    ON u.user_id = c.requester_id

LEFT JOIN impact_assessments a
    ON a.change_id = c.change_id

LEFT JOIN LATERAL approval_eligibility(c.change_id) r
    ON a.assessment_id IS NOT NULL;

-- ============================================================
-- 20. SAMPLE USERS AND ROLES
-- ============================================================

INSERT INTO app_users (full_name, email)
VALUES
    ('Project Owner', 'owner@example.org'),
    ('Technical Assessor', 'assessor@example.org'),
    ('Finance Manager', 'finance@example.org'),
    ('Security Reviewer', 'security@example.org'),
    ('Implementation Engineer', 'engineer@example.org'),
    ('Operations Controller', 'operations@example.org'),
    ('Independent Verifier', 'verifier@example.org');

INSERT INTO user_roles (user_id, role_name)
SELECT user_id, 'REQUESTER'
FROM app_users
WHERE email = 'owner@example.org';

INSERT INTO user_roles (user_id, role_name)
SELECT user_id, 'ASSESSOR'
FROM app_users
WHERE email = 'assessor@example.org';

INSERT INTO user_roles (user_id, role_name)
SELECT user_id, 'REVIEWER'
FROM app_users
WHERE email IN (
    'finance@example.org',
    'security@example.org'
);

INSERT INTO user_roles (user_id, role_name)
SELECT user_id, 'PROJECT_MANAGER'
FROM app_users
WHERE email = 'finance@example.org';

INSERT INTO user_roles (user_id, role_name)
SELECT user_id, 'ENGINEER'
FROM app_users
WHERE email = 'engineer@example.org';

INSERT INTO user_roles (user_id, role_name)
SELECT user_id, 'ROLLBACK_OPERATOR'
FROM app_users
WHERE email = 'operations@example.org';

INSERT INTO user_roles (user_id, role_name)
SELECT user_id, 'VERIFIER'
FROM app_users
WHERE email = 'verifier@example.org';

-- ============================================================
-- 21. SAMPLE PROJECT AND POLICY
-- ============================================================

INSERT INTO projects (
    project_code,
    project_name,
    baseline_budget,
    baseline_duration_days,
    project_manager_id
)
SELECT
    'PRJ-2026-001',
    'Enterprise Infrastructure Modernization',
    500000,
    180,
    user_id
FROM app_users
WHERE email = 'finance@example.org';

INSERT INTO approval_policies (
    policy_name,
    minimum_approvals,
    financial_threshold,
    high_risk_threshold,
    security_extra_approval,
    independent_verification
)
VALUES (
    'Enterprise Change Control Policy',
    2,
    10000,
    8,
    TRUE,
    TRUE
);

INSERT INTO project_policy_assignments (
    project_id,
    policy_id
)
SELECT p.project_id, a.policy_id
FROM projects p
CROSS JOIN approval_policies a
WHERE p.project_code = 'PRJ-2026-001'
  AND a.policy_name = 'Enterprise Change Control Policy';

-- ============================================================
-- 22. SAMPLE CHANGE REQUESTS
-- ============================================================

INSERT INTO change_requests (
    project_id,
    request_number,
    title,
    description,
    change_category,
    priority,
    requester_id,
    baseline_cost,
    baseline_duration_days
)
SELECT
    p.project_id,
    'CR-2026-001',
    'Enterprise database upgrade',
    'Upgrade the database infrastructure.',
    'TECHNICAL',
    'HIGH',
    u.user_id,
    75000,
    30
FROM projects p
CROSS JOIN app_users u
WHERE p.project_code = 'PRJ-2026-001'
  AND u.email = 'owner@example.org';

INSERT INTO change_requests (
    project_id,
    request_number,
    title,
    description,
    change_category,
    priority,
    requester_id,
    baseline_cost,
    baseline_duration_days
)
SELECT
    p.project_id,
    'CR-2026-002',
    'Security architecture enhancement',
    'Introduce additional network security controls.',
    'SECURITY',
    'CRITICAL',
    u.user_id,
    25000,
    20
FROM projects p
CROSS JOIN app_users u
WHERE p.project_code = 'PRJ-2026-001'
  AND u.email = 'owner@example.org';

INSERT INTO change_requests (
    project_id,
    request_number,
    title,
    description,
    change_category,
    priority,
    requester_id,
    baseline_cost,
    baseline_duration_days,
    status
)
SELECT
    p.project_id,
    'CR-2026-003',
    'Rejected reporting modification',
    'A proposed reporting modification.',
    'SCOPE',
    'LOW',
    u.user_id,
    10000,
    5,
    'REJECTED'
FROM projects p
CROSS JOIN app_users u
WHERE p.project_code = 'PRJ-2026-001'
  AND u.email = 'owner@example.org';

-- ============================================================
-- 23. SAMPLE ASSESSMENTS
-- ============================================================

INSERT INTO impact_assessments (
    change_id,
    assessor_id,
    cost_increase,
    schedule_delay_days,
    risk_score,
    technical_impact,
    mitigation_plan
)
SELECT
    c.change_id,
    u.user_id,
    15000,
    4,
    7,
    'Temporary database service interruption.',
    'Phased migration and verified backups.'
FROM change_requests c
CROSS JOIN app_users u
WHERE c.request_number = 'CR-2026-001'
  AND u.email = 'assessor@example.org';

INSERT INTO impact_assessments (
    change_id,
    assessor_id,
    cost_increase,
    schedule_delay_days,
    risk_score,
    technical_impact,
    mitigation_plan
)
SELECT
    c.change_id,
    u.user_id,
    5000,
    3,
    9,
    'Changes to access control and network boundaries.',
    'Security testing and controlled deployment.'
FROM change_requests c
CROSS JOIN app_users u
WHERE c.request_number = 'CR-2026-002'
  AND u.email = 'assessor@example.org';

INSERT INTO affected_teams (assessment_id, team_name)
SELECT assessment_id, 'Infrastructure'
FROM impact_assessments
UNION ALL
SELECT assessment_id, 'Security'
FROM impact_assessments;

-- ============================================================
-- 24. SAMPLE REVIEWS
-- ============================================================

INSERT INTO change_reviews (
    change_id,
    reviewer_id,
    decision,
    comments
)
SELECT
    c.change_id,
    u.user_id,
    'APPROVE',
    'Financial impact reviewed and accepted.'
FROM change_requests c
CROSS JOIN app_users u
WHERE c.request_number = 'CR-2026-001'
  AND u.email = 'finance@example.org';

INSERT INTO change_reviews (
    change_id,
    reviewer_id,
    decision,
    comments
)
SELECT
    c.change_id,
    u.user_id,
    'APPROVE',
    'Security impact reviewed and accepted.'
FROM change_requests c
CROSS JOIN app_users u
WHERE c.request_number = 'CR-2026-001'
  AND u.email = 'security@example.org';

-- ============================================================
-- 25. SAMPLE WORKFLOW TRANSACTION
-- ============================================================

DO $$
DECLARE
    v_change BIGINT;
    v_manager BIGINT;
    v_engineer BIGINT;
    v_verifier BIGINT;
BEGIN
    SELECT change_id
    INTO v_change
    FROM change_requests
    WHERE request_number = 'CR-2026-001';

    SELECT user_id INTO v_manager
    FROM app_users
    WHERE email = 'finance@example.org';

    SELECT user_id INTO v_engineer
    FROM app_users
    WHERE email = 'engineer@example.org';

    SELECT user_id INTO v_verifier
    FROM app_users
    WHERE email = 'verifier@example.org';

    -- The request is under review after impact assessment.
    CALL transition_change(
        v_change,
        v_manager,
        'UNDER_REVIEW'
    );

    -- Two valid approvals satisfy the configured requirement.
    CALL transition_change(
        v_change,
        v_manager,
        'APPROVED'
    );

    CALL transition_change(
        v_change,
        v_manager,
        'SCHEDULED'
    );

    CALL start_implementation(
        v_change,
        v_engineer,
        'Perform phased database migration.'
    );

    CALL complete_implementation(
        v_change,
        v_engineer,
        'Database migration completed successfully.',
        'SUCCESS'
    );

    CALL verify_implementation(
        v_change,
        v_verifier,
        TRUE,
        'Performance, integration and recovery tests passed.'
    );

    CALL close_change(
        v_change,
        v_manager
    );
END;
$$;

COMMIT;

-- ============================================================
-- 26. RETRIEVAL QUERIES
-- ============================================================

SELECT *
FROM change_management_report
ORDER BY created_at DESC;

SELECT
    request_number,
    title,
    status,
    priority
FROM change_requests
WHERE status IN ('SUBMITTED', 'UNDER_REVIEW', 'APPROVED');

-- ============================================================
-- 27. VALIDATION QUERIES
-- ============================================================

-- Detect requests missing impact assessments.
SELECT c.request_number
FROM change_requests c
LEFT JOIN impact_assessments a
    ON a.change_id = c.change_id
WHERE c.status <> 'REJECTED'
  AND a.assessment_id IS NULL;

-- Detect approved requests with insufficient approvals.
SELECT
    c.request_number,
    e.approved_count,
    e.required_count
FROM change_requests c
CROSS JOIN LATERAL approval_eligibility(c.change_id) e
WHERE c.status IN (
    'APPROVED',
    'SCHEDULED',
    'IMPLEMENTING',
    'IMPLEMENTED',
    'VERIFIED',
    'CLOSED'
)
AND NOT e.eligible;

-- ============================================================
-- 28. AGGREGATION AND FINANCIAL REPORTING
-- ============================================================

SELECT
    p.project_code,
    COUNT(c.change_id) AS total_changes,
    SUM(COALESCE(a.cost_increase, 0)) AS total_additional_cost,
    AVG(a.risk_score) AS average_risk,
    SUM(COALESCE(a.schedule_delay_days, 0)) AS total_delay_days
FROM projects p
LEFT JOIN change_requests c
    ON c.project_id = p.project_id
LEFT JOIN impact_assessments a
    ON a.change_id = c.change_id
GROUP BY p.project_code;

-- Cost impact by category.
SELECT
    c.change_category,
    COUNT(*) AS request_count,
    SUM(a.cost_increase) AS additional_cost
FROM change_requests c
JOIN impact_assessments a
    ON a.change_id = c.change_id
GROUP BY c.change_category
ORDER BY additional_cost DESC;

-- ============================================================
-- 29. APPROVAL ELIGIBILITY REPORT
-- ============================================================

SELECT
    c.request_number,
    c.change_category,
    c.status,
    e.approved_count,
    e.required_count,
    e.remaining_count,
    e.eligible
FROM change_requests c
CROSS JOIN LATERAL approval_eligibility(c.change_id) e
ORDER BY c.change_id;

-- ============================================================
-- 30. AUDIT REPORT
-- ============================================================

SELECT
    c.request_number,
    a.event_type,
    a.previous_status,
    a.new_status,
    a.event_details,
    a.occurred_at
FROM change_audit a
JOIN change_requests c
    ON c.change_id = a.change_id
ORDER BY a.occurred_at DESC;

-- ============================================================
-- 31. HIGH-RISK CHANGE REPORT
-- ============================================================

SELECT
    c.request_number,
    c.title,
    c.priority,
    a.risk_score,
    a.cost_increase,
    a.schedule_delay_days,
    c.status
FROM change_requests c
JOIN impact_assessments a
    ON a.change_id = c.change_id
WHERE a.risk_score >= 8
ORDER BY a.risk_score DESC, a.cost_increase DESC;

-- ============================================================
-- 32. WORKFLOW FAILURE CASE
-- Run separately when testing transaction rollback.
-- This transaction must fail because a submitted request
-- cannot move directly to CLOSED.
--
-- BEGIN;
-- SELECT transition_change(
--     (SELECT change_id
--      FROM change_requests
--      WHERE request_number = 'CR-2026-002'),
--     (SELECT user_id
--      FROM app_users
--      WHERE email = 'finance@example.org'),
--     'CLOSED'
-- );
-- ROLLBACK;
-- ============================================================
