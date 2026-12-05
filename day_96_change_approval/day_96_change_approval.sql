-- ================================================================
-- CHANGE APPROVAL MANAGEMENT DATABASE
-- PostgreSQL 15+
--
-- Models:
-- Users, roles, services, change requests, risk classifications,
-- approval policies, approval decisions, checks, audit events,
-- deployment execution, rollback and eligibility evaluation.
-- ================================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS change_management;

SET search_path TO change_management, public;

-- ------------------------------------------------
-- 1. Domain types
-- ------------------------------------------------

CREATE TYPE change_type AS ENUM (
    'STANDARD',
    'NORMAL',
    'EMERGENCY'
);

CREATE TYPE risk_level AS ENUM (
    'LOW',
    'MEDIUM',
    'HIGH',
    'CRITICAL'
);

CREATE TYPE change_status AS ENUM (
    'DRAFT',
    'SUBMITTED',
    'UNDER_REVIEW',
    'APPROVED',
    'REJECTED',
    'SCHEDULED',
    'IMPLEMENTING',
    'COMPLETED',
    'FAILED',
    'ROLLED_BACK',
    'CANCELLED'
);

CREATE TYPE approval_decision AS ENUM (
    'APPROVE',
    'REJECT',
    'REQUEST_CHANGES'
);

CREATE TYPE check_status AS ENUM (
    'PENDING',
    'PASSED',
    'FAILED'
);

-- ------------------------------------------------
-- 2. Organizational identity
-- ------------------------------------------------

CREATE TABLE app_users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username VARCHAR(100) NOT NULL UNIQUE,
    full_name VARCHAR(200) NOT NULL,
    email VARCHAR(254) NOT NULL UNIQUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (username <> ''),
    CHECK (full_name <> '')
);

CREATE TABLE roles (
    role_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    role_name VARCHAR(80) NOT NULL UNIQUE,
    description TEXT NOT NULL
);

CREATE TABLE user_roles (
    user_id BIGINT NOT NULL REFERENCES app_users(user_id),
    role_id BIGINT NOT NULL REFERENCES roles(role_id),
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, role_id)
);

CREATE TABLE services (
    service_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    service_name VARCHAR(150) NOT NULL UNIQUE,
    owner_id BIGINT NOT NULL REFERENCES app_users(user_id),
    criticality VARCHAR(20) NOT NULL
        CHECK (criticality IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    active BOOLEAN NOT NULL DEFAULT TRUE
);

-- ------------------------------------------------
-- 3. Approval policies
-- ------------------------------------------------

CREATE TABLE approval_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    risk risk_level NOT NULL UNIQUE,
    minimum_approvals INTEGER NOT NULL,
    require_testing BOOLEAN NOT NULL DEFAULT TRUE,
    require_rollback BOOLEAN NOT NULL DEFAULT TRUE,
    require_maintenance_window BOOLEAN NOT NULL DEFAULT TRUE,
    require_all_roles BOOLEAN NOT NULL DEFAULT TRUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,

    CHECK (minimum_approvals >= 1)
);

CREATE TABLE policy_required_roles (
    policy_id BIGINT NOT NULL
        REFERENCES approval_policies(policy_id) ON DELETE CASCADE,
    role_id BIGINT NOT NULL REFERENCES roles(role_id),
    PRIMARY KEY (policy_id, role_id)
);

-- ------------------------------------------------
-- 4. Change requests
-- ------------------------------------------------

CREATE TABLE change_requests (
    change_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    reference_number VARCHAR(40) NOT NULL UNIQUE,
    title VARCHAR(250) NOT NULL,
    description TEXT NOT NULL,
    change_category change_type NOT NULL,
    risk risk_level NOT NULL,
    requester_id BIGINT NOT NULL REFERENCES app_users(user_id),
    implementation_plan TEXT NOT NULL,
    rollback_plan TEXT,
    impact_assessment TEXT NOT NULL,
    testing_completed BOOLEAN NOT NULL DEFAULT FALSE,
    maintenance_start TIMESTAMPTZ,
    maintenance_end TIMESTAMPTZ,
    status change_status NOT NULL DEFAULT 'DRAFT',
    version INTEGER NOT NULL DEFAULT 1,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (title <> ''),
    CHECK (length(description) >= 10),
    CHECK (implementation_plan <> ''),
    CHECK (impact_assessment <> ''),
    CHECK (version >= 1),
    CHECK (
        maintenance_end IS NULL
        OR maintenance_start IS NULL
        OR maintenance_end > maintenance_start
    ),
    CHECK (
        risk NOT IN ('HIGH', 'CRITICAL')
        OR rollback_plan IS NOT NULL
    )
);

CREATE TABLE change_services (
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE CASCADE,
    service_id BIGINT NOT NULL REFERENCES services(service_id),
    PRIMARY KEY (change_id, service_id)
);

-- ------------------------------------------------
-- 5. Approval decisions
-- ------------------------------------------------

CREATE TABLE approval_decisions (
    approval_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE CASCADE,
    approver_id BIGINT NOT NULL REFERENCES app_users(user_id),
    decision approval_decision NOT NULL,
    comment TEXT NOT NULL,
    decided_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (change_id, approver_id),
    CHECK (comment <> '')
);

-- ------------------------------------------------
-- 6. Automated and manual validation checks
-- ------------------------------------------------

CREATE TABLE status_checks (
    check_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE CASCADE,
    check_name VARCHAR(150) NOT NULL,
    status check_status NOT NULL DEFAULT 'PENDING',
    executed_by BIGINT REFERENCES app_users(user_id),
    result_details TEXT,
    executed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (change_id, check_name)
);

-- ------------------------------------------------
-- 7. Audit trail
-- ------------------------------------------------

CREATE TABLE audit_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    change_id BIGINT NOT NULL REFERENCES change_requests(change_id),
    actor_id BIGINT REFERENCES app_users(user_id),
    event_type VARCHAR(100) NOT NULL,
    event_details JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ------------------------------------------------
-- 8. Deployment records
-- ------------------------------------------------

CREATE TABLE deployments (
    deployment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    change_id BIGINT NOT NULL UNIQUE
        REFERENCES change_requests(change_id),
    implementer_id BIGINT NOT NULL REFERENCES app_users(user_id),
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    outcome VARCHAR(20) NOT NULL DEFAULT 'PENDING'
        CHECK (outcome IN ('PENDING', 'SUCCESS', 'FAILED', 'ROLLED_BACK')),
    failure_reason TEXT,

    CHECK (
        completed_at IS NULL
        OR started_at IS NULL
        OR completed_at >= started_at
    )
);

-- ------------------------------------------------
-- 9. Indexes
-- ------------------------------------------------

CREATE INDEX idx_changes_status
    ON change_requests(status);

CREATE INDEX idx_changes_risk_status
    ON change_requests(risk, status);

CREATE INDEX idx_changes_requester
    ON change_requests(requester_id, created_at DESC);

CREATE INDEX idx_approval_change
    ON approval_decisions(change_id, decision);

CREATE INDEX idx_approval_approver
    ON approval_decisions(approver_id);

CREATE INDEX idx_checks_change_status
    ON status_checks(change_id, status);

CREATE INDEX idx_audit_change_time
    ON audit_events(change_id, created_at DESC);

CREATE INDEX idx_audit_details
    ON audit_events USING GIN(event_details);

-- ------------------------------------------------
-- 10. Audit trigger
-- ------------------------------------------------

CREATE OR REPLACE FUNCTION log_change_event()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO audit_events (
        change_id,
        actor_id,
        event_type,
        event_details
    )
    VALUES (
        NEW.change_id,
        NULL,
        TG_OP,
        jsonb_build_object(
            'old_status',
            CASE WHEN TG_OP = 'UPDATE'
                THEN OLD.status::TEXT ELSE NULL END,
            'new_status',
            NEW.status::TEXT,
            'version',
            NEW.version
        )
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_change_audit
AFTER INSERT OR UPDATE ON change_requests
FOR EACH ROW
EXECUTE FUNCTION log_change_event();

-- ------------------------------------------------
-- 11. Approval decision validation
-- ------------------------------------------------

CREATE OR REPLACE FUNCTION validate_approval_decision()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_requester BIGINT;
    v_status change_status;
    v_active BOOLEAN;
BEGIN
    SELECT requester_id, status
    INTO v_requester, v_status
    FROM change_requests
    WHERE change_id = NEW.change_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request does not exist';
    END IF;

    IF v_status <> 'UNDER_REVIEW' THEN
        RAISE EXCEPTION 'Change must be under review';
    END IF;

    IF NEW.approver_id = v_requester THEN
        RAISE EXCEPTION 'Self-approval is prohibited';
    END IF;

    SELECT active INTO v_active
    FROM app_users
    WHERE user_id = NEW.approver_id;

    IF NOT COALESCE(v_active, FALSE) THEN
        RAISE EXCEPTION 'Approver is inactive or unknown';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_approval
BEFORE INSERT ON approval_decisions
FOR EACH ROW
EXECUTE FUNCTION validate_approval_decision();

-- ------------------------------------------------
-- 12. Prevent modification of existing decisions
-- ------------------------------------------------

CREATE OR REPLACE FUNCTION prevent_decision_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION
        'Approval decisions are immutable; record a new review cycle';
END;
$$;

CREATE TRIGGER trg_immutable_decision
BEFORE UPDATE OR DELETE ON approval_decisions
FOR EACH ROW
EXECUTE FUNCTION prevent_decision_mutation();

-- ------------------------------------------------
-- 13. Eligibility evaluation
-- ------------------------------------------------

CREATE OR REPLACE FUNCTION evaluate_change_eligibility(
    p_change_id BIGINT
)
RETURNS TABLE (
    eligible BOOLEAN,
    reason TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_change change_requests%ROWTYPE;
    v_policy approval_policies%ROWTYPE;
    v_approval_count INTEGER;
    v_missing_roles INTEGER;
    v_failed_checks INTEGER;
    v_total_checks INTEGER;
BEGIN
    SELECT *
    INTO v_change
    FROM change_requests
    WHERE change_id = p_change_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Unknown change ID: %', p_change_id;
    END IF;

    SELECT *
    INTO v_policy
    FROM approval_policies
    WHERE risk = v_change.risk
      AND active = TRUE;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'No active approval policy';
        RETURN;
    END IF;

    IF v_change.status <> 'UNDER_REVIEW' THEN
        RETURN QUERY SELECT FALSE, 'Change is not under review';
    END IF;

    SELECT COUNT(*)
    INTO v_approval_count
    FROM approval_decisions ad
    JOIN app_users u ON u.user_id = ad.approver_id
    WHERE ad.change_id = p_change_id
      AND ad.decision = 'APPROVE'
      AND u.active = TRUE;

    IF v_approval_count < v_policy.minimum_approvals THEN
        RETURN QUERY SELECT FALSE, 'Approval threshold not reached';
    END IF;

    SELECT COUNT(*)
    INTO v_missing_roles
    FROM policy_required_roles pr
    WHERE pr.policy_id = v_policy.policy_id
      AND NOT EXISTS (
          SELECT 1
          FROM approval_decisions ad
          JOIN app_users u ON u.user_id = ad.approver_id
          JOIN user_roles ur ON ur.user_id = u.user_id
          WHERE ad.change_id = p_change_id
            AND ad.decision = 'APPROVE'
            AND u.active = TRUE
            AND ur.role_id = pr.role_id
      );

    IF v_policy.require_all_roles AND v_missing_roles > 0 THEN
        RETURN QUERY SELECT FALSE, 'Required approval roles are missing';
    END IF;

    IF v_policy.require_testing AND NOT v_change.testing_completed THEN
        RETURN QUERY SELECT FALSE, 'Testing has not been completed';
    END IF;

    IF v_policy.require_rollback
       AND COALESCE(v_change.rollback_plan, '') = '' THEN
        RETURN QUERY SELECT FALSE, 'Rollback plan is missing';
    END IF;

    IF v_policy.require_maintenance_window
       AND (
           v_change.maintenance_start IS NULL
           OR v_change.maintenance_end IS NULL
       ) THEN
        RETURN QUERY SELECT FALSE, 'Maintenance window is missing';
    END IF;

    SELECT
        COUNT(*),
        COUNT(*) FILTER (WHERE status = 'PASSED')
    INTO v_total_checks, v_failed_checks
    FROM status_checks
    WHERE change_id = p_change_id;

    IF v_total_checks = 0 THEN
        RETURN QUERY SELECT FALSE, 'No validation checks recorded';
    ELSIF v_total_checks <> v_failed_checks THEN
        RETURN QUERY SELECT FALSE, 'One or more checks did not pass';
    END IF;

    RETURN QUERY SELECT TRUE, 'All approval conditions satisfied';
END;
$$;

-- ------------------------------------------------
-- 14. Approval authorization procedure
-- ------------------------------------------------

CREATE OR REPLACE PROCEDURE authorize_change(
    p_change_id BIGINT,
    p_manager_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_role_exists BOOLEAN;
    v_eligible BOOLEAN;
    v_reason TEXT;
BEGIN
    SELECT EXISTS (
        SELECT 1
        FROM user_roles ur
        JOIN roles r ON r.role_id = ur.role_id
        JOIN app_users u ON u.user_id = ur.user_id
        WHERE ur.user_id = p_manager_id
          AND r.role_name = 'CHANGE_MANAGER'
          AND u.active = TRUE
    )
    INTO v_role_exists;

    IF NOT v_role_exists THEN
        RAISE EXCEPTION 'Change manager authorization required';
    END IF;

    SELECT e.eligible, e.reason
    INTO v_eligible, v_reason
    FROM evaluate_change_eligibility(p_change_id) e
    WHERE e.eligible = FALSE
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'Approval denied: %', v_reason;
    END IF;

    UPDATE change_requests
    SET status = 'APPROVED',
        version = version + 1,
        updated_at = NOW()
    WHERE change_id = p_change_id
      AND status = 'UNDER_REVIEW';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid change state';
    END IF;
END;
$$;

-- ------------------------------------------------
-- 15. Deployment eligibility
-- ------------------------------------------------

CREATE OR REPLACE FUNCTION can_deploy_change(
    p_change_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM change_requests c
        WHERE c.change_id = p_change_id
          AND c.status IN ('APPROVED', 'SCHEDULED')
    );
$$;

-- ------------------------------------------------
-- 16. Demonstration records
-- ------------------------------------------------

INSERT INTO roles (role_name, description)
VALUES
    ('REQUESTER', 'Creates change requests'),
    ('TEAM_LEAD', 'Reviews operational changes'),
    ('SERVICE_OWNER', 'Owns affected services'),
    ('SECURITY_OFFICER', 'Reviews security implications'),
    ('CHANGE_MANAGER', 'Controls change authorization'),
    ('IMPLEMENTER', 'Executes approved changes');

INSERT INTO app_users (username, full_name, email)
VALUES
    ('ananya', 'Ananya Sharma', 'ananya@example.com'),
    ('priya', 'Priya Singh', 'priya@example.com'),
    ('arjun', 'Arjun Kumar', 'arjun@example.com'),
    ('meera', 'Meera Verma', 'meera@example.com'),
    ('dev', 'Dev Patel', 'dev@example.com'),
    ('rahul', 'Rahul Das', 'rahul@example.com');

INSERT INTO user_roles (user_id, role_id)
SELECT u.user_id, r.role_id
FROM (
    VALUES
        ('ananya', 'REQUESTER'),
        ('priya', 'SERVICE_OWNER'),
        ('arjun', 'SECURITY_OFFICER'),
        ('meera', 'CHANGE_MANAGER'),
        ('dev', 'IMPLEMENTER'),
        ('rahul', 'TEAM_LEAD')
) AS assignments(username, role_name)
JOIN app_users u ON u.username = assignments.username
JOIN roles r ON r.role_name = assignments.role_name;

INSERT INTO approval_policies (
    risk,
    minimum_approvals,
    require_testing,
    require_rollback,
    require_maintenance_window
)
VALUES
    ('LOW', 1, TRUE, FALSE, TRUE),
    ('MEDIUM', 2, TRUE, TRUE, TRUE),
    ('HIGH', 2, TRUE, TRUE, TRUE),
    ('CRITICAL', 3, TRUE, TRUE, TRUE);

INSERT INTO policy_required_roles (policy_id, role_id)
SELECT p.policy_id, r.role_id
FROM (
    VALUES
        ('LOW', 'TEAM_LEAD'),
        ('MEDIUM', 'TEAM_LEAD'),
        ('MEDIUM', 'SERVICE_OWNER'),
        ('HIGH', 'SERVICE_OWNER'),
        ('HIGH', 'SECURITY_OFFICER'),
        ('CRITICAL', 'SERVICE_OWNER'),
        ('CRITICAL', 'SECURITY_OFFICER'),
        ('CRITICAL', 'CHANGE_MANAGER')
) AS requirements(risk, role_name)
JOIN approval_policies p ON p.risk::TEXT = requirements.risk
JOIN roles r ON r.role_name = requirements.role_name;

INSERT INTO services (
    service_name, owner_id, criticality
)
SELECT
    'transaction-db',
    user_id,
    'CRITICAL'
FROM app_users
WHERE username = 'priya';

INSERT INTO change_requests (
    reference_number,
    title,
    description,
    change_category,
    risk,
    requester_id,
    implementation_plan,
    rollback_plan,
    impact_assessment,
    testing_completed,
    maintenance_start,
    maintenance_end
)
SELECT
    'CHG-2026-001',
    'Production database encryption upgrade',
    'Upgrade production encryption and database access controls.',
    'NORMAL',
    'HIGH',
    requester.user_id,
    'Apply new encryption settings and validate database access.',
    'Restore previous encryption configuration.',
    'Temporary maintenance affecting database connectivity.',
    TRUE,
    '2026-12-08 01:00:00+00',
    '2026-12-08 03:00:00+00'
FROM app_users requester
WHERE requester.username = 'ananya';

INSERT INTO change_services (change_id, service_id)
SELECT c.change_id, s.service_id
FROM change_requests c
CROSS JOIN services s
WHERE c.reference_number = 'CHG-2026-001';

-- Move the request into review.
UPDATE change_requests
SET status = 'SUBMITTED',
    version = version + 1,
    updated_at = NOW()
WHERE reference_number = 'CHG-2026-001';

UPDATE change_requests
SET status = 'UNDER_REVIEW',
    version = version + 1,
    updated_at = NOW()
WHERE reference_number = 'CHG-2026-001';

-- Record independent approval decisions.
INSERT INTO approval_decisions (
    change_id, approver_id, decision, comment
)
SELECT c.change_id, u.user_id, 'APPROVE',
       'Service impact and operational plan reviewed.'
FROM change_requests c
CROSS JOIN app_users u
WHERE c.reference_number = 'CHG-2026-001'
  AND u.username = 'priya';

INSERT INTO approval_decisions (
    change_id, approver_id, decision, comment
)
SELECT c.change_id, u.user_id, 'APPROVE',
       'Security assessment and controls validated.'
FROM change_requests c
CROSS JOIN app_users u
WHERE c.reference_number = 'CHG-2026-001'
  AND u.username = 'arjun';

-- Register successful validation checks.
INSERT INTO status_checks (
    change_id, check_name, status, executed_by
)
SELECT
    c.change_id,
    checks.check_name,
    'PASSED',
    manager.user_id
FROM change_requests c
CROSS JOIN (
    VALUES
        ('security-test'),
        ('backup-verification'),
        ('integration-test')
) AS checks(check_name)
CROSS JOIN app_users manager
WHERE c.reference_number = 'CHG-2026-001'
  AND manager.username = 'meera';

COMMIT;

-- ------------------------------------------------
-- 17. Retrieval
-- ------------------------------------------------

SELECT
    c.reference_number,
    c.title,
    c.change_category,
    c.risk,
    c.status,
    u.full_name AS requester
FROM change_requests c
JOIN app_users u ON u.user_id = c.requester_id
ORDER BY c.created_at DESC;

-- ------------------------------------------------
-- 18. Approval report
-- ------------------------------------------------

SELECT
    c.reference_number,
    u.full_name AS approver,
    ad.decision,
    ad.comment,
    ad.decided_at
FROM approval_decisions ad
JOIN change_requests c ON c.change_id = ad.change_id
JOIN app_users u ON u.user_id = ad.approver_id
ORDER BY ad.decided_at;

-- ------------------------------------------------
-- 19. Eligibility evaluation
-- ------------------------------------------------

SELECT
    c.reference_number,
    e.eligible,
    e.reason
FROM change_requests c
CROSS JOIN LATERAL evaluate_change_eligibility(c.change_id) e
WHERE c.reference_number = 'CHG-2026-001';

-- ------------------------------------------------
-- 20. Approval aggregation
-- ------------------------------------------------

SELECT
    c.reference_number,
    COUNT(ad.approval_id) FILTER (
        WHERE ad.decision = 'APPROVE'
    ) AS approvals,
    COUNT(ad.approval_id) FILTER (
        WHERE ad.decision = 'REJECT'
    ) AS rejections,
    COUNT(ad.approval_id) FILTER (
        WHERE ad.decision = 'REQUEST_CHANGES'
    ) AS change_requests
FROM change_requests c
LEFT JOIN approval_decisions ad
    ON ad.change_id = c.change_id
GROUP BY c.change_id, c.reference_number;

-- ------------------------------------------------
-- 21. Status check reporting
-- ------------------------------------------------

SELECT
    c.reference_number,
    sc.check_name,
    sc.status,
    sc.executed_at
FROM status_checks sc
JOIN change_requests c ON c.change_id = sc.change_id
ORDER BY c.reference_number, sc.check_name;

-- ------------------------------------------------
-- 22. Workflow authorization
-- ------------------------------------------------

-- The following transaction authorizes the demonstration request.
BEGIN;

CALL authorize_change(
    (SELECT change_id FROM change_requests
     WHERE reference_number = 'CHG-2026-001'),
    (SELECT user_id FROM app_users WHERE username = 'meera')
);

COMMIT;

-- ------------------------------------------------
-- 23. Schedule and deployment eligibility
-- ------------------------------------------------

UPDATE change_requests
SET status = 'SCHEDULED',
    version = version + 1,
    updated_at = NOW()
WHERE reference_number = 'CHG-2026-001'
  AND status = 'APPROVED';

SELECT
    reference_number,
    can_deploy_change(change_id) AS deployment_authorized
FROM change_requests
WHERE reference_number = 'CHG-2026-001';

-- ------------------------------------------------
-- 24. Audit report
-- ------------------------------------------------

SELECT
    c.reference_number,
    a.event_type,
    a.event_details,
    a.created_at
FROM audit_events a
JOIN change_requests c ON c.change_id = a.change_id
WHERE c.reference_number = 'CHG-2026-001'
ORDER BY a.created_at;

-- ------------------------------------------------
-- 25. Operational dashboard
-- ------------------------------------------------

SELECT
    status,
    COUNT(*) AS total_changes
FROM change_requests
GROUP BY status
ORDER BY status;

-- ------------------------------------------------
-- 26. Failed validation example
-- ------------------------------------------------

-- This query illustrates an incomplete or failed validation result.
-- It does not alter the demonstration request.

SELECT
    c.reference_number,
    e.eligible,
    e.reason
FROM change_requests c
CROSS JOIN LATERAL evaluate_change_eligibility(c.change_id) e;

-- ------------------------------------------------
-- 27. Deployment record
-- ------------------------------------------------

INSERT INTO deployments (
    change_id,
    implementer_id,
    started_at,
    outcome
)
SELECT
    c.change_id,
    u.user_id,
    NOW(),
    'PENDING'
FROM change_requests c
CROSS JOIN app_users u
WHERE c.reference_number = 'CHG-2026-001'
  AND c.status = 'SCHEDULED'
  AND u.username = 'dev'
ON CONFLICT (change_id) DO NOTHING;

-- Mark implementation complete.
UPDATE deployments
SET outcome = 'SUCCESS',
    completed_at = NOW()
WHERE change_id = (
    SELECT change_id
    FROM change_requests
    WHERE reference_number = 'CHG-2026-001'
);

UPDATE change_requests
SET status = 'COMPLETED',
    version = version + 1,
    updated_at = NOW()
WHERE reference_number = 'CHG-2026-001'
  AND status = 'SCHEDULED';

-- ------------------------------------------------
-- 28. Final reporting
-- ------------------------------------------------

SELECT
    c.reference_number,
    c.status,
    d.outcome,
    d.started_at,
    d.completed_at
FROM change_requests c
LEFT JOIN deployments d ON d.change_id = c.change_id
WHERE c.reference_number = 'CHG-2026-001';

SELECT
    risk,
    COUNT(*) AS total
FROM change_requests
GROUP BY risk
ORDER BY risk;

-- ------------------------------------------------
-- Production security notes:
-- - Restrict table access using database roles and grants.
-- - Use a dedicated application database account.
-- - Do not expose unrestricted audit table modification.
-- - Use SERIALIZABLE or explicit row locking for concurrent
--   approval workflows where required.
-- - Apply database-level authorization to deployment procedures.
-- - Keep credentials and sensitive operational data outside SQL.
-- - Use migrations and backups before schema changes.
-- ================================================================
