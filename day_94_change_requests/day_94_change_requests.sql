-- =========================================================
-- CHANGE REQUEST MANAGEMENT DATABASE
-- PostgreSQL 14+
--
-- Models:
-- 1. Change request documentation
-- 2. Documentation version history
-- 3. Repository-independent change workflow
-- 4. Review decisions
-- 5. Approval policies
-- 6. Implementation evidence
-- 7. Audit records
-- 8. Eligibility determination
-- =========================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS change_management;

SET search_path TO change_management, public;

-- ---------------------------------------------------------
-- ENUMERATIONS
-- ---------------------------------------------------------

CREATE TYPE change_type AS ENUM (
    'standard',
    'normal',
    'emergency'
);

CREATE TYPE priority_level AS ENUM (
    'low',
    'medium',
    'high',
    'critical'
);

CREATE TYPE change_status AS ENUM (
    'draft',
    'submitted',
    'under_review',
    'approved',
    'rejected',
    'scheduled',
    'implementing',
    'completed',
    'failed',
    'cancelled'
);

CREATE TYPE review_decision AS ENUM (
    'approved',
    'rejected',
    'needs_information'
);

CREATE TYPE user_role AS ENUM (
    'requester',
    'reviewer',
    'change_manager',
    'implementer',
    'administrator'
);

-- ---------------------------------------------------------
-- USERS
-- ---------------------------------------------------------

CREATE TABLE users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username VARCHAR(100) NOT NULL UNIQUE,
    full_name VARCHAR(200) NOT NULL,
    role user_role NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_username
        CHECK (length(trim(username)) > 0)
);

-- ---------------------------------------------------------
-- CHANGE REQUESTS
-- ---------------------------------------------------------

CREATE TABLE change_requests (
    change_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    reference_number VARCHAR(30) NOT NULL UNIQUE,

    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    justification TEXT NOT NULL,

    change_category change_type NOT NULL,
    priority priority_level NOT NULL,

    requester_id BIGINT NOT NULL
        REFERENCES users(user_id),

    implementation_plan TEXT NOT NULL,
    rollback_plan TEXT NOT NULL,
    risk_assessment TEXT NOT NULL,

    status change_status NOT NULL DEFAULT 'draft',

    planned_start TIMESTAMPTZ,

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_title
        CHECK (length(trim(title)) > 0),

    CONSTRAINT valid_description
        CHECK (length(trim(description)) > 0),

    CONSTRAINT valid_justification
        CHECK (length(trim(justification)) > 0),

    CONSTRAINT valid_implementation_plan
        CHECK (length(trim(implementation_plan)) > 0),

    CONSTRAINT valid_rollback_plan
        CHECK (length(trim(rollback_plan)) > 0),

    CONSTRAINT valid_risk_assessment
        CHECK (length(trim(risk_assessment)) > 0),

    CONSTRAINT positive_version
        CHECK (version >= 1),

    CONSTRAINT emergency_priority
        CHECK (
            change_category <> 'emergency'
            OR priority IN ('high', 'critical')
        )
);

-- ---------------------------------------------------------
-- AFFECTED SYSTEMS
-- ---------------------------------------------------------

CREATE TABLE affected_systems (
    system_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id)
        ON DELETE CASCADE,

    system_name VARCHAR(200) NOT NULL,

    impact_description TEXT NOT NULL,

    UNIQUE(change_id, system_name),

    CONSTRAINT valid_system_name
        CHECK (length(trim(system_name)) > 0)
);

CREATE INDEX idx_affected_system_name
    ON affected_systems(system_name);

CREATE INDEX idx_affected_change
    ON affected_systems(change_id);

-- ---------------------------------------------------------
-- DOCUMENTATION HISTORY
-- ---------------------------------------------------------

CREATE TABLE documentation_history (
    documentation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),

    field_name VARCHAR(100) NOT NULL,

    previous_value TEXT,
    new_value TEXT NOT NULL,

    editor_id BIGINT NOT NULL
        REFERENCES users(user_id),

    document_version INTEGER NOT NULL,

    changed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_documentation_field
        CHECK (
            field_name IN (
                'title',
                'description',
                'justification',
                'implementation_plan',
                'rollback_plan',
                'risk_assessment'
            )
        ),

    CONSTRAINT valid_document_version
        CHECK (document_version >= 1),

    CONSTRAINT nonempty_new_value
        CHECK (length(trim(new_value)) > 0)
);

CREATE INDEX idx_documentation_change
    ON documentation_history(change_id, changed_at DESC);

-- ---------------------------------------------------------
-- REVIEW ASSIGNMENTS
-- ---------------------------------------------------------

CREATE TABLE review_assignments (
    assignment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),

    reviewer_id BIGINT NOT NULL
        REFERENCES users(user_id),

    assigned_by BIGINT NOT NULL
        REFERENCES users(user_id),

    assigned_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE(change_id, reviewer_id)
);

-- ---------------------------------------------------------
-- REVIEW DECISIONS
-- ---------------------------------------------------------

CREATE TABLE reviews (
    review_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),

    reviewer_id BIGINT NOT NULL
        REFERENCES users(user_id),

    decision review_decision NOT NULL,

    comments TEXT NOT NULL,

    submitted_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    UNIQUE(change_id, reviewer_id),

    CONSTRAINT valid_review_comments
        CHECK (length(trim(comments)) > 0)
);

CREATE INDEX idx_reviews_change_decision
    ON reviews(change_id, decision)
    WHERE is_active = TRUE;

-- ---------------------------------------------------------
-- REVIEW DISCUSSIONS
-- ---------------------------------------------------------

CREATE TABLE review_discussions (
    discussion_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    review_id BIGINT NOT NULL
        REFERENCES reviews(review_id)
        ON DELETE CASCADE,

    author_id BIGINT NOT NULL
        REFERENCES users(user_id),

    comment_text TEXT NOT NULL,

    resolved BOOLEAN NOT NULL DEFAULT FALSE,

    resolved_by BIGINT
        REFERENCES users(user_id),

    resolved_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_comment
        CHECK (length(trim(comment_text)) > 0),

    CONSTRAINT valid_resolution
        CHECK (
            (resolved = FALSE AND resolved_at IS NULL)
            OR
            (resolved = TRUE AND resolved_at IS NOT NULL)
        )
);

CREATE INDEX idx_open_discussions
    ON review_discussions(review_id)
    WHERE resolved = FALSE;

-- ---------------------------------------------------------
-- APPROVAL POLICIES
-- ---------------------------------------------------------

CREATE TABLE approval_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    policy_name VARCHAR(150) NOT NULL UNIQUE,

    change_category change_type NOT NULL,

    priority priority_level,

    required_approvals INTEGER NOT NULL,

    prohibit_self_review BOOLEAN NOT NULL DEFAULT TRUE,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT positive_approvals
        CHECK (required_approvals >= 1)
);

-- ---------------------------------------------------------
-- STATUS CHECKS
-- ---------------------------------------------------------

CREATE TABLE status_checks (
    check_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),

    check_name VARCHAR(150) NOT NULL,

    check_result VARCHAR(20) NOT NULL,

    details TEXT NOT NULL DEFAULT '',

    executed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_check_result
        CHECK (
            check_result IN ('passed', 'failed', 'pending', 'skipped')
        ),

    UNIQUE(change_id, check_name)
);

CREATE INDEX idx_status_checks_change
    ON status_checks(change_id, check_result);

-- ---------------------------------------------------------
-- IMPLEMENTATION EVIDENCE
-- ---------------------------------------------------------

CREATE TABLE implementation_evidence (
    evidence_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),

    implementer_id BIGINT NOT NULL
        REFERENCES users(user_id),

    evidence_type VARCHAR(100) NOT NULL,

    description TEXT NOT NULL,

    successful BOOLEAN NOT NULL,

    recorded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_evidence
        CHECK (length(trim(description)) > 0)
);

-- ---------------------------------------------------------
-- AUDIT LOG
-- ---------------------------------------------------------

CREATE TABLE audit_log (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),

    actor_id BIGINT
        REFERENCES users(user_id),

    action VARCHAR(100) NOT NULL,

    previous_status change_status,
    new_status change_status,

    details TEXT NOT NULL DEFAULT '',

    document_version INTEGER,

    occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_audit_change_time
    ON audit_log(change_id, occurred_at DESC);

-- ---------------------------------------------------------
-- APPROVAL DECISION HISTORY
-- ---------------------------------------------------------

CREATE TABLE approval_decisions (
    approval_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id),

    policy_id BIGINT NOT NULL
        REFERENCES approval_policies(policy_id),

    decided_by BIGINT NOT NULL
        REFERENCES users(user_id),

    approval_count INTEGER NOT NULL,

    approved BOOLEAN NOT NULL,

    decision_reason TEXT NOT NULL,

    decided_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_approval_count
        CHECK (approval_count >= 0)
);

-- ---------------------------------------------------------
-- UPDATED_AT TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION update_change_timestamp()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_change_timestamp
BEFORE UPDATE ON change_requests
FOR EACH ROW
EXECUTE FUNCTION update_change_timestamp();

-- ---------------------------------------------------------
-- CHANGE REQUEST AUDIT TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION audit_change_status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO audit_log (
            change_id,
            action,
            previous_status,
            new_status,
            details,
            document_version
        )
        VALUES (
            NEW.change_id,
            'STATUS_CHANGED',
            OLD.status,
            NEW.status,
            'Workflow status changed.',
            NEW.version
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_audit_change_status
AFTER UPDATE ON change_requests
FOR EACH ROW
EXECUTE FUNCTION audit_change_status();

-- ---------------------------------------------------------
-- REVIEW ELIGIBILITY TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_review_submission()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_role user_role;
    v_requester BIGINT;
    v_status change_status;
BEGIN
    SELECT role
    INTO v_role
    FROM users
    WHERE user_id = NEW.reviewer_id
      AND is_active = TRUE;

    IF NOT FOUND OR v_role NOT IN ('reviewer', 'change_manager') THEN
        RAISE EXCEPTION 'Reviewer is not eligible.';
    END IF;

    SELECT requester_id, status
    INTO v_requester, v_status
    FROM change_requests
    WHERE change_id = NEW.change_id;

    IF v_requester = NEW.reviewer_id THEN
        RAISE EXCEPTION 'Self-review is prohibited.';
    END IF;

    IF v_status <> 'under_review' THEN
        RAISE EXCEPTION 'Change request is not under review.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_review
BEFORE INSERT ON reviews
FOR EACH ROW
EXECUTE FUNCTION validate_review_submission();

-- ---------------------------------------------------------
-- DOCUMENTATION VERSION TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_documentation_update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status <> 'draft' THEN
        RAISE EXCEPTION 'Only draft requests can be edited.';
    END IF;

    IF NEW.version <= OLD.version THEN
        RAISE EXCEPTION 'Documentation version must increase.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_documentation_update
BEFORE UPDATE OF
    title,
    description,
    justification,
    implementation_plan,
    rollback_plan,
    risk_assessment
ON change_requests
FOR EACH ROW
EXECUTE FUNCTION validate_documentation_update();

-- ---------------------------------------------------------
-- WORKFLOW TRANSITION FUNCTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION transition_change(
    p_change_id BIGINT,
    p_target change_status,
    p_actor BIGINT,
    p_details TEXT DEFAULT ''
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_current change_status;
    v_role user_role;
    v_requester BIGINT;
    v_allowed BOOLEAN := FALSE;
BEGIN
    SELECT role
    INTO v_role
    FROM users
    WHERE user_id = p_actor
      AND is_active = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Actor is inactive or unavailable.';
    END IF;

    SELECT status, requester_id
    INTO v_current, v_requester
    FROM change_requests
    WHERE change_id = p_change_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request does not exist.';
    END IF;

    IF p_target = 'submitted' THEN
        v_allowed :=
            v_current = 'draft'
            AND (
                v_role = 'requester'
                OR v_role = 'administrator'
            )
            AND (
                p_actor = v_requester
                OR v_role = 'administrator'
            );

    ELSIF p_target = 'under_review' THEN
        v_allowed :=
            v_current = 'submitted'
            AND v_role IN ('reviewer', 'change_manager');

    ELSIF p_target = 'approved' THEN
        v_allowed :=
            v_current = 'under_review'
            AND v_role IN ('change_manager', 'administrator');

    ELSIF p_target = 'rejected' THEN
        v_allowed :=
            v_current = 'under_review'
            AND v_role IN ('reviewer', 'change_manager');

    ELSIF p_target = 'scheduled' THEN
        v_allowed :=
            v_current IN ('approved', 'failed')
            AND v_role IN ('change_manager', 'administrator');

    ELSIF p_target = 'implementing' THEN
        v_allowed :=
            v_current = 'scheduled'
            AND v_role = 'implementer';

    ELSIF p_target = 'completed' OR p_target = 'failed' THEN
        v_allowed :=
            v_current = 'implementing'
            AND v_role = 'implementer';

    ELSIF p_target = 'cancelled' THEN
        v_allowed :=
            v_current IN (
                'draft',
                'submitted',
                'under_review',
                'approved',
                'scheduled',
                'failed'
            )
            AND (
                v_role IN ('change_manager', 'administrator')
                OR (
                    v_role = 'requester'
                    AND p_actor = v_requester
                    AND v_current IN ('draft', 'submitted')
                )
            );
    END IF;

    IF NOT v_allowed THEN
        RAISE EXCEPTION
            'Unauthorized or invalid transition: % -> %',
            v_current,
            p_target;
    END IF;

    UPDATE change_requests
    SET status = p_target,
        version = version + 1
    WHERE change_id = p_change_id;

    INSERT INTO audit_log (
        change_id,
        actor_id,
        action,
        previous_status,
        new_status,
        details
    )
    VALUES (
        p_change_id,
        p_actor,
        'WORKFLOW_TRANSITION',
        v_current,
        p_target,
        p_details
    );
END;
$$;

-- ---------------------------------------------------------
-- APPROVAL ELIGIBILITY FUNCTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION evaluate_approval(
    p_change_id BIGINT,
    p_policy_id BIGINT,
    p_manager BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
DECLARE
    v_required INTEGER;
    v_approved INTEGER;
    v_prohibit_self BOOLEAN;
    v_requester BIGINT;
    v_status change_status;
    v_policy_active BOOLEAN;
    v_category change_type;
    v_priority priority_level;
    v_manager_role user_role;
    v_eligible BOOLEAN;
BEGIN
    SELECT role
    INTO v_manager_role
    FROM users
    WHERE user_id = p_manager
      AND is_active = TRUE;

    IF v_manager_role NOT IN ('change_manager', 'administrator') THEN
        RAISE EXCEPTION 'Approval requires a change manager.';
    END IF;

    SELECT
        c.status,
        c.requester_id,
        c.change_category,
        c.priority,
        p.required_approvals,
        p.prohibit_self_review,
        p.is_active
    INTO
        v_status,
        v_requester,
        v_category,
        v_priority,
        v_required,
        v_prohibit_self,
        v_policy_active
    FROM change_requests c
    CROSS JOIN approval_policies p
    WHERE c.change_id = p_change_id
      AND p.policy_id = p_policy_id
    FOR UPDATE OF c;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Request or policy not found.';
    END IF;

    IF v_status <> 'under_review' THEN
        RAISE EXCEPTION 'Request is not under review.';
    END IF;

    IF NOT v_policy_active THEN
        RAISE EXCEPTION 'Approval policy is inactive.';
    END IF;

    IF v_category <> (
        SELECT change_category
        FROM approval_policies
        WHERE policy_id = p_policy_id
    ) THEN
        RAISE EXCEPTION 'Approval policy category mismatch.';
    END IF;

    IF (
        SELECT priority
        FROM approval_policies
        WHERE policy_id = p_policy_id
    ) IS NOT NULL
    AND v_priority <> (
        SELECT priority
        FROM approval_policies
        WHERE policy_id = p_policy_id
    ) THEN
        RAISE EXCEPTION 'Approval policy priority mismatch.';
    END IF;

    SELECT COUNT(DISTINCT r.reviewer_id)
    INTO v_approved
    FROM reviews r
    JOIN users u
      ON u.user_id = r.reviewer_id
    WHERE r.change_id = p_change_id
      AND r.decision = 'approved'
      AND r.is_active = TRUE
      AND u.is_active = TRUE
      AND u.role IN ('reviewer', 'change_manager')
      AND (
          NOT v_prohibit_self
          OR r.reviewer_id <> v_requester
      );

    v_eligible := v_approved >= v_required;

    INSERT INTO approval_decisions (
        change_id,
        policy_id,
        decided_by,
        approval_count,
        approved,
        decision_reason
    )
    VALUES (
        p_change_id,
        p_policy_id,
        p_manager,
        v_approved,
        v_eligible,
        CASE
            WHEN v_eligible THEN 'Approval threshold satisfied.'
            ELSE 'Insufficient eligible approvals.'
        END
    );

    RETURN v_eligible;
END;
$$;

-- ---------------------------------------------------------
-- REPORTING VIEWS
-- ---------------------------------------------------------

CREATE VIEW change_request_overview AS
SELECT
    c.change_id,
    c.reference_number,
    c.title,
    c.change_category,
    c.priority,
    c.status,
    u.username AS requester,
    c.version,
    c.created_at,
    c.updated_at,
    COUNT(DISTINCT a.system_id) AS affected_system_count,
    COUNT(DISTINCT r.review_id)
        FILTER (
            WHERE r.decision = 'approved'
              AND r.is_active = TRUE
        ) AS approval_count,
    COUNT(DISTINCT d.discussion_id)
        FILTER (
            WHERE d.resolved = FALSE
        ) AS open_discussion_count
FROM change_requests c
JOIN users u
    ON u.user_id = c.requester_id
LEFT JOIN affected_systems a
    ON a.change_id = c.change_id
LEFT JOIN reviews r
    ON r.change_id = c.change_id
LEFT JOIN review_discussions d
    ON d.review_id = r.review_id
GROUP BY
    c.change_id,
    u.username;

CREATE VIEW change_request_documentation_report AS
SELECT
    c.reference_number,
    c.title,
    c.version,
    h.field_name,
    h.previous_value,
    h.new_value,
    u.username AS editor,
    h.changed_at
FROM documentation_history h
JOIN change_requests c
    ON c.change_id = h.change_id
JOIN users u
    ON u.user_id = h.editor_id;

CREATE VIEW change_implementation_report AS
SELECT
    c.reference_number,
    c.title,
    c.status,
    COUNT(e.evidence_id) AS evidence_count,
    COUNT(e.evidence_id)
        FILTER (WHERE e.successful = TRUE) AS successful_evidence_count,
    COUNT(e.evidence_id)
        FILTER (WHERE e.successful = FALSE) AS failed_evidence_count
FROM change_requests c
LEFT JOIN implementation_evidence e
    ON e.change_id = c.change_id
GROUP BY
    c.change_id,
    c.reference_number,
    c.title,
    c.status;

-- ---------------------------------------------------------
-- SAMPLE DATA
-- ---------------------------------------------------------

INSERT INTO users (
    username,
    full_name,
    role
)
VALUES
    ('alice', 'Alice Requester', 'requester'),
    ('bob', 'Bob Reviewer', 'reviewer'),
    ('carol', 'Carol Reviewer', 'reviewer'),
    ('david', 'David Change Manager', 'change_manager'),
    ('eric', 'Eric Implementer', 'implementer'),
    ('admin', 'System Administrator', 'administrator');

INSERT INTO approval_policies (
    policy_name,
    change_category,
    priority,
    required_approvals,
    prohibit_self_review
)
VALUES
    ('Normal Change Policy', 'normal', NULL, 2, TRUE),
    ('Emergency Change Policy', 'emergency', NULL, 1, TRUE),
    ('Standard Change Policy', 'standard', NULL, 1, TRUE);

INSERT INTO change_requests (
    reference_number,
    title,
    description,
    justification,
    change_category,
    priority,
    requester_id,
    implementation_plan,
    rollback_plan,
    risk_assessment,
    status
)
VALUES
(
    'CR-2026-001',
    'Production PostgreSQL security patch',
    'Apply the approved security patch to the production database.',
    'Reduce exposure to a documented vulnerability.',
    'normal',
    'high',
    (SELECT user_id FROM users WHERE username = 'alice'),
    'Verify backups, install patch and run database health checks.',
    'Restore the verified backup and previous package version.',
    'Temporary database service interruption.',
    'draft'
),
(
    'CR-2026-002',
    'Emergency firewall rule correction',
    'Correct an incorrectly configured production firewall rule.',
    'Restore secure connectivity and reduce exposure.',
    'emergency',
    'critical',
    (SELECT user_id FROM users WHERE username = 'alice'),
    'Validate and deploy the corrected firewall rule.',
    'Restore the previous firewall configuration.',
    'Temporary network connectivity disruption.',
    'draft'
);

INSERT INTO affected_systems (
    change_id,
    system_name,
    impact_description
)
SELECT
    c.change_id,
    data.system_name,
    data.impact
FROM change_requests c
CROSS JOIN (
    VALUES
        (
            'CR-2026-001',
            'PostgreSQL Production',
            'Database maintenance required.'
        ),
        (
            'CR-2026-001',
            'Application API',
            'Temporary connection interruption.'
        ),
        (
            'CR-2026-002',
            'Production Firewall',
            'Network rule modification.'
        )
) AS data(reference_number, system_name, impact)
WHERE c.reference_number = data.reference_number;

-- ---------------------------------------------------------
-- SAMPLE DOCUMENTATION UPDATE
-- ---------------------------------------------------------

UPDATE change_requests
SET description =
    'Apply the validated PostgreSQL patch after backup verification.',
    version = version + 1
WHERE reference_number = 'CR-2026-001';

INSERT INTO documentation_history (
    change_id,
    field_name,
    previous_value,
    new_value,
    editor_id,
    document_version
)
SELECT
    c.change_id,
    'description',
    'Apply the approved security patch to the production database.',
    c.description,
    u.user_id,
    c.version
FROM change_requests c
JOIN users u ON u.username = 'alice'
WHERE c.reference_number = 'CR-2026-001';

-- ---------------------------------------------------------
-- REVIEW AND WORKFLOW PROCESSING
-- ---------------------------------------------------------

DO $$
DECLARE
    v_change BIGINT;
    v_alice BIGINT;
    v_bob BIGINT;
    v_carol BIGINT;
    v_david BIGINT;
    v_eric BIGINT;
    v_normal_policy BIGINT;
BEGIN
    SELECT change_id
    INTO v_change
    FROM change_requests
    WHERE reference_number = 'CR-2026-001';

    SELECT user_id INTO v_alice FROM users WHERE username = 'alice';
    SELECT user_id INTO v_bob FROM users WHERE username = 'bob';
    SELECT user_id INTO v_carol FROM users WHERE username = 'carol';
    SELECT user_id INTO v_david FROM users WHERE username = 'david';
    SELECT user_id INTO v_eric FROM users WHERE username = 'eric';

    SELECT policy_id
    INTO v_normal_policy
    FROM approval_policies
    WHERE policy_name = 'Normal Change Policy';

    -- Submit the documented request.
    PERFORM transition_change(
        v_change,
        'submitted',
        v_alice,
        'Documentation submitted.'
    );

    -- Start review.
    PERFORM transition_change(
        v_change,
        'under_review',
        v_bob,
        'Formal review started.'
    );

    -- Record independent review decisions.
    INSERT INTO reviews (
        change_id,
        reviewer_id,
        decision,
        comments
    )
    VALUES
    (
        v_change,
        v_bob,
        'approved',
        'Implementation plan is adequate.'
    ),
    (
        v_change,
        v_carol,
        'approved',
        'Rollback plan and risk controls are acceptable.'
    );

    -- Record review discussion.
    INSERT INTO review_discussions (
        review_id,
        author_id,
        comment_text
    )
    SELECT
        review_id,
        v_bob,
        'Backup verification evidence must be retained.'
    FROM reviews
    WHERE change_id = v_change
      AND reviewer_id = v_bob;

    -- Resolve discussion.
    UPDATE review_discussions
    SET resolved = TRUE,
        resolved_by = v_alice,
        resolved_at = CURRENT_TIMESTAMP
    WHERE review_id IN (
        SELECT review_id
        FROM reviews
        WHERE change_id = v_change
          AND reviewer_id = v_bob
    );

    -- Verify approval threshold.
    IF evaluate_approval(
        v_change,
        v_normal_policy,
        v_david
    ) THEN

        PERFORM transition_change(
            v_change,
            'approved',
            v_david,
            'Two eligible approvals recorded.'
        );

        PERFORM transition_change(
            v_change,
            'scheduled',
            v_david,
            'Maintenance window assigned.'
        );

        PERFORM transition_change(
            v_change,
            'implementing',
            v_eric,
            'Implementation started.'
        );

        INSERT INTO status_checks (
            change_id,
            check_name,
            check_result,
            details
        )
        VALUES
        (
            v_change,
            'Backup Verification',
            'passed',
            'Backup integrity confirmed.'
        ),
        (
            v_change,
            'Patch Validation',
            'passed',
            'Patch installation verified.'
        ),
        (
            v_change,
            'Application Health',
            'passed',
            'Application connectivity verified.'
        );

        INSERT INTO implementation_evidence (
            change_id,
            implementer_id,
            evidence_type,
            description,
            successful
        )
        VALUES (
            v_change,
            v_eric,
            'deployment_report',
            'Patch installed and database health checks passed.',
            TRUE
        );

        PERFORM transition_change(
            v_change,
            'completed',
            v_eric,
            'Implementation and validation successful.'
        );
    ELSE
        RAISE EXCEPTION 'Approval requirements not satisfied.';
    END IF;
END;
$$;

-- ---------------------------------------------------------
-- EMERGENCY CHANGE REVIEW EXAMPLE
-- ---------------------------------------------------------

DO $$
DECLARE
    v_change BIGINT;
    v_alice BIGINT;
    v_bob BIGINT;
BEGIN
    SELECT change_id INTO v_change
    FROM change_requests
    WHERE reference_number = 'CR-2026-002';

    SELECT user_id INTO v_alice
    FROM users WHERE username = 'alice';

    SELECT user_id INTO v_bob
    FROM users WHERE username = 'bob';

    PERFORM transition_change(
        v_change,
        'submitted',
        v_alice,
        'Emergency request submitted.'
    );

    PERFORM transition_change(
        v_change,
        'under_review',
        v_bob,
        'Emergency assessment started.'
    );

    INSERT INTO reviews (
        change_id,
        reviewer_id,
        decision,
        comments
    )
    VALUES (
        v_change,
        v_bob,
        'needs_information',
        'Provide confirmation of the affected firewall rule.'
    );

    PERFORM transition_change(
        v_change,
        'submitted',
        v_bob,
        'Additional evidence requested.'
    );
END;
$$;

-- ---------------------------------------------------------
-- RETRIEVAL QUERIES
-- ---------------------------------------------------------

SELECT *
FROM change_request_overview
ORDER BY created_at DESC;

SELECT
    reference_number,
    title,
    status,
    priority
FROM change_requests
WHERE status IN ('submitted', 'under_review')
ORDER BY priority DESC, created_at;

-- ---------------------------------------------------------
-- DOCUMENTATION HISTORY RETRIEVAL
-- ---------------------------------------------------------

SELECT *
FROM change_request_documentation_report
ORDER BY changed_at DESC;

-- ---------------------------------------------------------
-- APPROVAL EVALUATION REPORT
-- ---------------------------------------------------------

SELECT
    c.reference_number,
    c.title,
    p.policy_name,
    a.approval_count,
    p.required_approvals,
    a.approved,
    a.decision_reason
FROM approval_decisions a
JOIN change_requests c
    ON c.change_id = a.change_id
JOIN approval_policies p
    ON p.policy_id = a.policy_id;

-- ---------------------------------------------------------
-- VALIDATION: MISSING REQUIRED DOCUMENTATION
-- ---------------------------------------------------------

SELECT
    reference_number,
    title
FROM change_requests
WHERE
    length(trim(description)) = 0
    OR length(trim(justification)) = 0
    OR length(trim(implementation_plan)) = 0
    OR length(trim(rollback_plan)) = 0
    OR length(trim(risk_assessment)) = 0;

-- ---------------------------------------------------------
-- VALIDATION: OPEN REVIEW DISCUSSIONS
-- ---------------------------------------------------------

SELECT
    c.reference_number,
    c.title,
    u.username AS reviewer,
    d.comment_text,
    d.created_at
FROM review_discussions d
JOIN reviews r
    ON r.review_id = d.review_id
JOIN change_requests c
    ON c.change_id = r.change_id
JOIN users u
    ON u.user_id = r.reviewer_id
WHERE d.resolved = FALSE;

-- ---------------------------------------------------------
-- STATUS CHECK EVALUATION
-- ---------------------------------------------------------

SELECT
    c.reference_number,
    c.title,
    COUNT(s.check_id) AS total_checks,
    COUNT(s.check_id)
        FILTER (WHERE s.check_result = 'passed') AS passed_checks,
    COUNT(s.check_id)
        FILTER (WHERE s.check_result = 'failed') AS failed_checks,
    COUNT(s.check_id)
        FILTER (WHERE s.check_result = 'pending') AS pending_checks
FROM change_requests c
LEFT JOIN status_checks s
    ON s.change_id = c.change_id
GROUP BY c.change_id;

-- ---------------------------------------------------------
-- PRIORITY AGGREGATION
-- ---------------------------------------------------------

SELECT
    priority,
    COUNT(*) AS total_requests,
    COUNT(*) FILTER (
        WHERE status = 'completed'
    ) AS completed_requests,
    COUNT(*) FILTER (
        WHERE status = 'failed'
    ) AS failed_requests,
    COUNT(*) FILTER (
        WHERE status IN ('submitted', 'under_review')
    ) AS pending_requests
FROM change_requests
GROUP BY priority
ORDER BY priority;

-- ---------------------------------------------------------
-- IMPLEMENTATION REPORT
-- ---------------------------------------------------------

SELECT *
FROM change_implementation_report
ORDER BY reference_number;

-- ---------------------------------------------------------
-- WORKFLOW AUDIT RETRIEVAL
-- ---------------------------------------------------------

SELECT
    c.reference_number,
    u.username,
    a.action,
    a.previous_status,
    a.new_status,
    a.details,
    a.occurred_at
FROM audit_log a
JOIN change_requests c
    ON c.change_id = a.change_id
LEFT JOIN users u
    ON u.user_id = a.actor_id
ORDER BY a.occurred_at DESC;

-- ---------------------------------------------------------
-- FAILURE CASE: TRANSACTION ROLLBACK
-- ---------------------------------------------------------

-- Demonstrates atomic failure handling without leaving
-- a partially updated request.

DO $$
DECLARE
    v_change BIGINT;
    v_actor BIGINT;
BEGIN
    SELECT change_id
    INTO v_change
    FROM change_requests
    WHERE reference_number = 'CR-2026-001';

    SELECT user_id
    INTO v_actor
    FROM users
    WHERE username = 'david';

    BEGIN
        -- Completed requests cannot return to implementation.
        PERFORM transition_change(
            v_change,
            'implementing',
            v_actor,
            'Intentional invalid transition test.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            RAISE NOTICE
                'Expected workflow rejection: %',
                SQLERRM;
    END;
END;
$$;

-- ---------------------------------------------------------
-- CONCURRENT UPDATE EXAMPLE
-- ---------------------------------------------------------

-- Applications should use optimistic concurrency control:
-- UPDATE change_requests
-- SET title = :new_title,
--     version = version + 1
-- WHERE change_id = :change_id
--   AND version = :expected_version
--   AND status = 'draft';
--
-- A row count of zero means the version changed or editing
-- is no longer permitted.

COMMIT;
