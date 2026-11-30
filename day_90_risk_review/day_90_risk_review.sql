-- ============================================================
-- RISK REVIEW AND RISK MANAGEMENT DATABASE
-- PostgreSQL 15+
--
-- Domain coverage:
-- Risk identification, assessment, controls, treatment,
-- independent review, approval, escalation, audit and reporting.
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS risk_management;

SET search_path TO risk_management, public;

-- ------------------------------------------------------------
-- 1. ORGANIZATIONAL STRUCTURE
-- ------------------------------------------------------------

CREATE TABLE departments (
    department_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    department_name VARCHAR(120) NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_code VARCHAR(30) NOT NULL UNIQUE,
    full_name VARCHAR(150) NOT NULL,
    email VARCHAR(254) NOT NULL UNIQUE,
    department_id BIGINT REFERENCES departments(department_id),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE user_roles (
    user_id BIGINT NOT NULL REFERENCES users(user_id),
    role_name VARCHAR(40) NOT NULL CHECK (
        role_name IN (
            'RISK_OWNER',
            'RISK_MANAGER',
            'RISK_REVIEWER',
            'RISK_APPROVER',
            'AUDITOR',
            'ADMINISTRATOR'
        )
    ),
    PRIMARY KEY (user_id, role_name)
);

-- ------------------------------------------------------------
-- 2. RISK TAXONOMY AND POLICY
-- ------------------------------------------------------------

CREATE TABLE risk_categories (
    category_id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_name VARCHAR(80) NOT NULL UNIQUE,
    description TEXT NOT NULL
);

CREATE TABLE risk_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    policy_name VARCHAR(150) NOT NULL,
    version VARCHAR(30) NOT NULL,
    low_max SMALLINT NOT NULL DEFAULT 4,
    medium_max SMALLINT NOT NULL DEFAULT 9,
    high_max SMALLINT NOT NULL DEFAULT 16,
    critical_max SMALLINT NOT NULL DEFAULT 25,
    maximum_acceptable_score SMALLINT NOT NULL DEFAULT 9,
    minimum_reviewers SMALLINT NOT NULL DEFAULT 1,
    require_independent_reviewer BOOLEAN NOT NULL DEFAULT TRUE,
    require_control_evidence BOOLEAN NOT NULL DEFAULT TRUE,
    require_closed_discussions BOOLEAN NOT NULL DEFAULT TRUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    effective_from DATE NOT NULL DEFAULT CURRENT_DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (policy_name, version),

    CHECK (
        1 <= low_max
        AND low_max < medium_max
        AND medium_max < high_max
        AND high_max < critical_max
        AND critical_max = 25
    ),

    CHECK (
        maximum_acceptable_score BETWEEN 1 AND 25
    ),

    CHECK (minimum_reviewers >= 1)
);

CREATE UNIQUE INDEX one_active_risk_policy
ON risk_policies(active)
WHERE active = TRUE;

-- ------------------------------------------------------------
-- 3. RISK REGISTER
-- ------------------------------------------------------------

CREATE TABLE risks (
    risk_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    risk_reference VARCHAR(40) NOT NULL UNIQUE,
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,

    category_id SMALLINT NOT NULL
        REFERENCES risk_categories(category_id),

    owner_id BIGINT NOT NULL REFERENCES users(user_id),

    likelihood SMALLINT NOT NULL CHECK (
        likelihood BETWEEN 1 AND 5
    ),

    impact SMALLINT NOT NULL CHECK (
        impact BETWEEN 1 AND 5
    ),

    inherent_score SMALLINT GENERATED ALWAYS AS
        (likelihood * impact) STORED,

    residual_score SMALLINT NOT NULL,

    status VARCHAR(30) NOT NULL DEFAULT 'IDENTIFIED'
        CHECK (
            status IN (
                'IDENTIFIED',
                'ASSESSED',
                'UNDER_REVIEW',
                'TREATMENT_PLANNED',
                'MITIGATING',
                'ACCEPTED',
                'CLOSED',
                'ESCALATED'
            )
        ),

    treatment_strategy VARCHAR(20)
        CHECK (
            treatment_strategy IS NULL OR
            treatment_strategy IN (
                'AVOID',
                'MITIGATE',
                'TRANSFER',
                'ACCEPT'
            )
        ),

    mitigation_plan TEXT,
    treatment_due_date DATE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    version BIGINT NOT NULL DEFAULT 1,

    CHECK (
        residual_score BETWEEN 1 AND inherent_score
    ),

    CHECK (
        status NOT IN (
            'TREATMENT_PLANNED',
            'MITIGATING',
            'ACCEPTED'
        )
        OR treatment_strategy IS NOT NULL
    )
);

CREATE INDEX idx_risks_status
ON risks(status);

CREATE INDEX idx_risks_owner
ON risks(owner_id);

CREATE INDEX idx_risks_category
ON risks(category_id);

CREATE INDEX idx_risks_residual_score
ON risks(residual_score DESC);

CREATE INDEX idx_risks_open_due_date
ON risks(treatment_due_date)
WHERE status NOT IN ('CLOSED', 'ACCEPTED');

-- ------------------------------------------------------------
-- 4. CONTROL REGISTER
-- ------------------------------------------------------------

CREATE TABLE controls (
    control_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    control_reference VARCHAR(40) NOT NULL UNIQUE,
    control_name VARCHAR(150) NOT NULL,
    description TEXT NOT NULL,

    control_type VARCHAR(20) NOT NULL CHECK (
        control_type IN (
            'PREVENTIVE',
            'DETECTIVE',
            'CORRECTIVE'
        )
    ),

    effectiveness NUMERIC(5,4) NOT NULL CHECK (
        effectiveness BETWEEN 0 AND 1
    ),

    implemented BOOLEAN NOT NULL DEFAULT FALSE,
    evidence_reference TEXT,
    control_owner_id BIGINT REFERENCES users(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE risk_controls (
    risk_id BIGINT NOT NULL REFERENCES risks(risk_id),
    control_id BIGINT NOT NULL REFERENCES controls(control_id),

    implementation_status VARCHAR(20) NOT NULL DEFAULT 'PROPOSED'
        CHECK (
            implementation_status IN (
                'PROPOSED',
                'IMPLEMENTED',
                'FAILED',
                'UNDER_REVIEW'
            )
        ),

    effectiveness_verified BOOLEAN NOT NULL DEFAULT FALSE,
    last_tested_at TIMESTAMPTZ,
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (risk_id, control_id)
);

CREATE INDEX idx_risk_controls_control
ON risk_controls(control_id);

-- ------------------------------------------------------------
-- 5. REVIEW WORKFLOW
-- ------------------------------------------------------------

CREATE TABLE risk_reviews (
    review_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    risk_id BIGINT NOT NULL REFERENCES risks(risk_id),
    reviewer_id BIGINT NOT NULL REFERENCES users(user_id),

    review_decision VARCHAR(20) NOT NULL
        CHECK (
            review_decision IN (
                'PENDING',
                'APPROVE',
                'REASSESS',
                'ESCALATE',
                'REJECT'
            )
        ),

    review_comments TEXT,
    reviewed_risk_version BIGINT NOT NULL,

    reviewed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (risk_id, reviewer_id, reviewed_risk_version)
);

CREATE INDEX idx_reviews_risk
ON risk_reviews(risk_id, reviewed_at DESC);

CREATE INDEX idx_reviews_reviewer
ON risk_reviews(reviewer_id);

CREATE TABLE review_comments (
    comment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    review_id BIGINT NOT NULL
        REFERENCES risk_reviews(review_id),

    author_id BIGINT NOT NULL
        REFERENCES users(user_id),

    comment_text TEXT NOT NULL,

    comment_type VARCHAR(20) NOT NULL DEFAULT 'GENERAL'
        CHECK (
            comment_type IN (
                'GENERAL',
                'FINDING',
                'RECOMMENDATION',
                'EVIDENCE_REQUEST'
            )
        ),

    resolved BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    resolved_at TIMESTAMPTZ,

    CHECK (
        (resolved = FALSE AND resolved_at IS NULL)
        OR
        (resolved = TRUE AND resolved_at IS NOT NULL)
    )
);

CREATE INDEX idx_unresolved_review_comments
ON review_comments(review_id)
WHERE resolved = FALSE;

-- ------------------------------------------------------------
-- 6. TREATMENT AND MITIGATION TRACKING
-- ------------------------------------------------------------

CREATE TABLE risk_treatments (
    treatment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    risk_id BIGINT NOT NULL REFERENCES risks(risk_id),

    strategy VARCHAR(20) NOT NULL CHECK (
        strategy IN ('AVOID', 'MITIGATE', 'TRANSFER', 'ACCEPT')
    ),

    action_description TEXT NOT NULL,

    responsible_user_id BIGINT NOT NULL
        REFERENCES users(user_id),

    due_date DATE,
    completion_date DATE,

    status VARCHAR(20) NOT NULL DEFAULT 'PLANNED'
        CHECK (
            status IN (
                'PLANNED',
                'IN_PROGRESS',
                'COMPLETED',
                'CANCELLED'
            )
        ),

    evidence_reference TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (
        completion_date IS NULL
        OR completion_date >= created_at::DATE
    ),

    CHECK (
        status <> 'COMPLETED'
        OR completion_date IS NOT NULL
    )
);

CREATE INDEX idx_treatments_status_due
ON risk_treatments(status, due_date);

-- ------------------------------------------------------------
-- 7. APPROVAL REQUIREMENTS
-- ------------------------------------------------------------

CREATE TABLE approval_requirements (
    requirement_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    policy_id BIGINT NOT NULL REFERENCES risk_policies(policy_id),

    minimum_residual_score SMALLINT NOT NULL DEFAULT 1,
    maximum_residual_score SMALLINT NOT NULL DEFAULT 25,

    required_approvals SMALLINT NOT NULL DEFAULT 1,

    approver_role VARCHAR(40) NOT NULL CHECK (
        approver_role IN (
            'RISK_MANAGER',
            'RISK_APPROVER',
            'AUDITOR',
            'ADMINISTRATOR'
        )
    ),

    CHECK (
        minimum_residual_score BETWEEN 1 AND 25
        AND maximum_residual_score BETWEEN minimum_residual_score AND 25
    ),

    CHECK (required_approvals >= 1)
);

CREATE TABLE risk_approvals (
    approval_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    risk_id BIGINT NOT NULL REFERENCES risks(risk_id),
    approver_id BIGINT NOT NULL REFERENCES users(user_id),

    decision VARCHAR(20) NOT NULL CHECK (
        decision IN ('APPROVED', 'REJECTED', 'REVOKED')
    ),

    approved_risk_version BIGINT NOT NULL,
    comments TEXT NOT NULL,

    decided_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (risk_id, approver_id, approved_risk_version)
);

-- ------------------------------------------------------------
-- 8. AUDIT LOG
-- ------------------------------------------------------------

CREATE TABLE risk_audit_log (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    risk_id BIGINT NOT NULL REFERENCES risks(risk_id),
    actor_id BIGINT REFERENCES users(user_id),

    action VARCHAR(60) NOT NULL,
    old_status VARCHAR(30),
    new_status VARCHAR(30),
    details JSONB NOT NULL DEFAULT '{}'::JSONB,

    event_timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_audit_risk_timestamp
ON risk_audit_log(risk_id, event_timestamp DESC);

CREATE INDEX idx_audit_action
ON risk_audit_log(action);

-- ------------------------------------------------------------
-- 9. UPDATED TIMESTAMP AND VERSION TRIGGER
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION update_risk_metadata()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := NOW();
    NEW.version := OLD.version + 1;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_update_risk_metadata
BEFORE UPDATE ON risks
FOR EACH ROW
EXECUTE FUNCTION update_risk_metadata();

-- ------------------------------------------------------------
-- 10. AUDIT TRIGGER
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION audit_risk_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO risk_audit_log (
        risk_id,
        action,
        old_status,
        new_status,
        details
    )
    VALUES (
        NEW.risk_id,
        CASE
            WHEN TG_OP = 'INSERT' THEN 'RISK_CREATED'
            WHEN OLD.status IS DISTINCT FROM NEW.status
                THEN 'STATUS_CHANGED'
            ELSE 'RISK_UPDATED'
        END,
        CASE WHEN TG_OP = 'UPDATE' THEN OLD.status ELSE NULL END,
        NEW.status,
        jsonb_build_object(
            'likelihood', NEW.likelihood,
            'impact', NEW.impact,
            'inherent_score', NEW.inherent_score,
            'residual_score', NEW.residual_score,
            'version', NEW.version
        )
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_audit_risk_change
AFTER INSERT OR UPDATE ON risks
FOR EACH ROW
EXECUTE FUNCTION audit_risk_change();

-- ------------------------------------------------------------
-- 11. RISK CLASSIFICATION FUNCTION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION classify_risk(
    p_score SMALLINT,
    p_policy_id BIGINT DEFAULT NULL
)
RETURNS TEXT
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_policy risk_policies%ROWTYPE;
BEGIN
    IF p_score < 1 OR p_score > 25 THEN
        RAISE EXCEPTION 'Risk score must be between 1 and 25';
    END IF;

    IF p_policy_id IS NULL THEN
        SELECT *
        INTO v_policy
        FROM risk_policies
        WHERE active = TRUE
        LIMIT 1;
    ELSE
        SELECT *
        INTO v_policy
        FROM risk_policies
        WHERE policy_id = p_policy_id;
    END IF;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Risk policy not found';
    END IF;

    RETURN CASE
        WHEN p_score <= v_policy.low_max THEN 'LOW'
        WHEN p_score <= v_policy.medium_max THEN 'MEDIUM'
        WHEN p_score <= v_policy.high_max THEN 'HIGH'
        ELSE 'CRITICAL'
    END;
END;
$$;

-- ------------------------------------------------------------
-- 12. RESIDUAL RISK CALCULATION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION calculate_residual_risk(
    p_risk_id BIGINT
)
RETURNS SMALLINT
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_inherent NUMERIC;
    v_remaining NUMERIC;
BEGIN
    SELECT inherent_score
    INTO v_inherent
    FROM risks
    WHERE risk_id = p_risk_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Risk does not exist';
    END IF;

    /*
     * Sequential control reduction is an illustrative model.
     * Production assessments must validate control independence
     * and avoid double-counting overlapping controls.
     */

    SELECT COALESCE(
        EXP(SUM(LN(1.0 - c.effectiveness))),
        1.0
    )
    INTO v_remaining
    FROM risk_controls rc
    JOIN controls c
      ON c.control_id = rc.control_id
    WHERE rc.risk_id = p_risk_id
      AND rc.implementation_status = 'IMPLEMENTED'
      AND rc.effectiveness_verified = TRUE
      AND c.implemented = TRUE
      AND c.effectiveness < 1.0
      AND c.evidence_reference IS NOT NULL
      AND btrim(c.evidence_reference) <> '';

    /*
     * Fully effective verified controls reduce the modeled
     * exposure to the minimum score of one.
     */

    IF EXISTS (
        SELECT 1
        FROM risk_controls rc
        JOIN controls c ON c.control_id = rc.control_id
        WHERE rc.risk_id = p_risk_id
          AND rc.implementation_status = 'IMPLEMENTED'
          AND rc.effectiveness_verified = TRUE
          AND c.implemented = TRUE
          AND c.effectiveness = 1.0
          AND c.evidence_reference IS NOT NULL
          AND btrim(c.evidence_reference) <> ''
    ) THEN
        RETURN 1;
    END IF;

    RETURN GREATEST(
        1,
        ROUND(v_inherent * v_remaining)::SMALLINT
    );
END;
$$;

-- ------------------------------------------------------------
-- 13. CONTROL EVIDENCE VALIDATION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_control_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.effectiveness_verified = TRUE THEN
        IF NEW.implementation_status <> 'IMPLEMENTED' THEN
            RAISE EXCEPTION
                'Only implemented controls can be verified';
        END IF;

        IF NEW.last_tested_at IS NULL THEN
            RAISE EXCEPTION
                'Verified controls require a test timestamp';
        END IF;

        IF NOT EXISTS (
            SELECT 1
            FROM controls c
            WHERE c.control_id = NEW.control_id
              AND c.implemented = TRUE
              AND c.evidence_reference IS NOT NULL
              AND btrim(c.evidence_reference) <> ''
        ) THEN
            RAISE EXCEPTION
                'Verified control requires implementation evidence';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_control_assignment
BEFORE INSERT OR UPDATE ON risk_controls
FOR EACH ROW
EXECUTE FUNCTION validate_control_assignment();

-- ------------------------------------------------------------
-- 14. ELIGIBILITY FUNCTION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION risk_review_eligibility(
    p_risk_id BIGINT
)
RETURNS TABLE (
    risk_reference VARCHAR,
    current_status VARCHAR,
    residual_score SMALLINT,
    risk_level TEXT,
    eligible BOOLEAN,
    reason TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_risk risks%ROWTYPE;
    v_policy risk_policies%ROWTYPE;
    v_reviewers BIGINT;
    v_approvals BIGINT;
    v_open_comments BIGINT;
BEGIN
    SELECT *
    INTO v_risk
    FROM risks
    WHERE risk_id = p_risk_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Risk does not exist';
    END IF;

    SELECT *
    INTO v_policy
    FROM risk_policies
    WHERE active = TRUE
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No active risk policy';
    END IF;

    SELECT COUNT(DISTINCT reviewer_id)
    INTO v_reviewers
    FROM risk_reviews rr
    JOIN users u ON u.user_id = rr.reviewer_id
    WHERE rr.risk_id = p_risk_id
      AND rr.review_decision = 'APPROVE'
      AND rr.reviewed_risk_version = v_risk.version
      AND u.is_active = TRUE
      AND rr.reviewer_id <> v_risk.owner_id;

    SELECT COUNT(DISTINCT ra.approver_id)
    INTO v_approvals
    FROM risk_approvals ra
    JOIN users u ON u.user_id = ra.approver_id
    JOIN user_roles ur ON ur.user_id = ra.approver_id
    WHERE ra.risk_id = p_risk_id
      AND ra.decision = 'APPROVED'
      AND ra.approved_risk_version = v_risk.version
      AND ur.role_name = 'RISK_APPROVER'
      AND u.is_active = TRUE;

    SELECT COUNT(*)
    INTO v_open_comments
    FROM review_comments rc
    JOIN risk_reviews rr ON rr.review_id = rc.review_id
    WHERE rr.risk_id = p_risk_id
      AND rc.resolved = FALSE;

    risk_reference := v_risk.risk_reference;
    current_status := v_risk.status;
    residual_score := v_risk.residual_score;

    risk_level := classify_risk(
        v_risk.residual_score,
        v_policy.policy_id
    );

    eligible :=
        v_risk.status = 'UNDER_REVIEW'
        AND v_reviewers >= v_policy.minimum_reviewers
        AND v_approvals >= 1
        AND v_risk.residual_score <=
            v_policy.maximum_acceptable_score
        AND (
            NOT v_policy.require_closed_discussions
            OR v_open_comments = 0
        );

    reason := CASE
        WHEN v_risk.status <> 'UNDER_REVIEW'
            THEN 'Risk is not under review'
        WHEN v_reviewers < v_policy.minimum_reviewers
            THEN 'Insufficient independent review decisions'
        WHEN v_approvals < 1
            THEN 'Required approval is missing'
        WHEN v_risk.residual_score >
             v_policy.maximum_acceptable_score
            THEN 'Residual risk exceeds acceptance threshold'
        WHEN v_policy.require_closed_discussions
             AND v_open_comments > 0
            THEN 'Unresolved review comments exist'
        ELSE 'All configured review conditions are satisfied'
    END;

    RETURN NEXT;
END;
$$;

-- ------------------------------------------------------------
-- 15. REVIEW PROCESSING PROCEDURE
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE process_risk_review(
    p_risk_id BIGINT,
    p_reviewer_id BIGINT,
    p_decision VARCHAR,
    p_comments TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_risk risks%ROWTYPE;
BEGIN
    SELECT *
    INTO v_risk
    FROM risks
    WHERE risk_id = p_risk_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Risk not found';
    END IF;

    IF v_risk.status <> 'UNDER_REVIEW' THEN
        RAISE EXCEPTION 'Risk is not under review';
    END IF;

    IF p_reviewer_id = v_risk.owner_id THEN
        RAISE EXCEPTION
            'Risk owner cannot independently review this risk';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM users u
        JOIN user_roles ur ON ur.user_id = u.user_id
        WHERE u.user_id = p_reviewer_id
          AND u.is_active = TRUE
          AND ur.role_name IN (
              'RISK_REVIEWER',
              'AUDITOR',
              'RISK_MANAGER'
          )
    ) THEN
        RAISE EXCEPTION 'Reviewer is not eligible';
    END IF;

    IF p_comments IS NULL OR btrim(p_comments) = '' THEN
        RAISE EXCEPTION 'Review comments are required';
    END IF;

    IF p_decision NOT IN (
        'APPROVE',
        'REASSESS',
        'ESCALATE',
        'REJECT'
    ) THEN
        RAISE EXCEPTION 'Invalid review decision';
    END IF;

    INSERT INTO risk_reviews (
        risk_id,
        reviewer_id,
        review_decision,
        review_comments,
        reviewed_risk_version
    )
    VALUES (
        p_risk_id,
        p_reviewer_id,
        p_decision,
        p_comments,
        v_risk.version
    );

    UPDATE risks
    SET status = CASE
        WHEN p_decision = 'ESCALATE'
            THEN 'ESCALATED'

        WHEN p_decision IN ('REASSESS', 'REJECT')
            THEN 'ASSESSED'

        WHEN p_decision = 'APPROVE'
             AND residual_score >
                 (
                    SELECT maximum_acceptable_score
                    FROM risk_policies
                    WHERE active = TRUE
                    LIMIT 1
                 )
            THEN 'ESCALATED'

        WHEN p_decision = 'APPROVE'
             AND treatment_strategy = 'ACCEPT'
            THEN 'ACCEPTED'

        WHEN p_decision = 'APPROVE'
             AND treatment_strategy IS NOT NULL
            THEN 'TREATMENT_PLANNED'

        ELSE 'ASSESSED'
    END
    WHERE risk_id = p_risk_id;

END;
$$;

-- ------------------------------------------------------------
-- 16. REPORTING VIEWS
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW risk_register_report AS
SELECT
    r.risk_id,
    r.risk_reference,
    r.title,
    rc.category_name,
    u.full_name AS risk_owner,
    r.likelihood,
    r.impact,
    r.inherent_score,
    r.residual_score,
    classify_risk(r.inherent_score::SMALLINT) AS inherent_level,
    classify_risk(r.residual_score) AS residual_level,
    r.status,
    r.treatment_strategy,
    r.treatment_due_date,
    r.version,
    r.created_at,
    r.updated_at
FROM risks r
JOIN risk_categories rc
    ON rc.category_id = r.category_id
JOIN users u
    ON u.user_id = r.owner_id;

CREATE OR REPLACE VIEW risk_control_effectiveness_report AS
SELECT
    r.risk_reference,
    r.title,
    COUNT(rc.control_id) AS total_controls,
    COUNT(*) FILTER (
        WHERE rc.implementation_status = 'IMPLEMENTED'
    ) AS implemented_controls,
    COUNT(*) FILTER (
        WHERE rc.effectiveness_verified = TRUE
    ) AS verified_controls,
    ROUND(
        AVG(c.effectiveness) FILTER (
            WHERE rc.effectiveness_verified = TRUE
        ),
        4
    ) AS average_verified_effectiveness
FROM risks r
LEFT JOIN risk_controls rc
    ON rc.risk_id = r.risk_id
LEFT JOIN controls c
    ON c.control_id = rc.control_id
GROUP BY r.risk_id, r.risk_reference, r.title;

CREATE OR REPLACE VIEW overdue_risk_report AS
SELECT
    risk_reference,
    title,
    status,
    treatment_due_date,
    residual_score
FROM risks
WHERE treatment_due_date < CURRENT_DATE
  AND status NOT IN ('CLOSED', 'ACCEPTED');

-- ------------------------------------------------------------
-- 17. INITIAL DATA
-- ------------------------------------------------------------

INSERT INTO departments (department_name)
VALUES
    ('Information Security'),
    ('Operations'),
    ('Finance'),
    ('Compliance'),
    ('Technology');

INSERT INTO users (
    employee_code,
    full_name,
    email,
    department_id
)
VALUES
    (
        'EMP001',
        'Arun Sharma',
        'arun.sharma@example.org',
        1
    ),
    (
        'EMP002',
        'Meera Verma',
        'meera.verma@example.org',
        1
    ),
    (
        'EMP003',
        'Rahul Singh',
        'rahul.singh@example.org',
        2
    ),
    (
        'EMP004',
        'Priya Gupta',
        'priya.gupta@example.org',
        4
    ),
    (
        'EMP005',
        'Amit Kumar',
        'amit.kumar@example.org',
        5
    );

INSERT INTO user_roles (user_id, role_name)
VALUES
    (1, 'RISK_OWNER'),
    (1, 'RISK_MANAGER'),
    (2, 'RISK_REVIEWER'),
    (2, 'RISK_APPROVER'),
    (3, 'RISK_OWNER'),
    (4, 'AUDITOR'),
    (5, 'RISK_REVIEWER'),
    (5, 'RISK_APPROVER');

INSERT INTO risk_categories (
    category_name,
    description
)
VALUES
    ('CYBERSECURITY', 'Information security and cyber threats'),
    ('OPERATIONAL', 'Operational disruption and process failures'),
    ('FINANCIAL', 'Financial losses and liquidity exposure'),
    ('COMPLIANCE', 'Regulatory and legal non-compliance'),
    ('STRATEGIC', 'Strategic planning and execution risks'),
    ('REPUTATIONAL', 'Reputation and stakeholder confidence'),
    ('TECHNOLOGICAL', 'Technology and infrastructure failures');

INSERT INTO risk_policies (
    policy_name,
    version,
    maximum_acceptable_score,
    minimum_reviewers
)
VALUES (
    'Enterprise Risk Review Policy',
    '1.0',
    9,
    1
);

INSERT INTO approval_requirements (
    policy_id,
    minimum_residual_score,
    maximum_residual_score,
    required_approvals,
    approver_role
)
VALUES
    (1, 1, 9, 1, 'RISK_APPROVER'),
    (1, 10, 16, 2, 'RISK_APPROVER'),
    (1, 17, 25, 2, 'RISK_APPROVER');

-- ------------------------------------------------------------
-- 18. SAMPLE RISKS
-- ------------------------------------------------------------

INSERT INTO risks (
    risk_reference,
    title,
    description,
    category_id,
    owner_id,
    likelihood,
    impact,
    residual_score,
    status
)
VALUES
    (
        'RISK-2026-001',
        'Unauthorized infrastructure access',
        'Compromised credentials may expose critical systems.',
        1,
        1,
        4,
        5,
        20,
        'ASSESSED'
    ),
    (
        'RISK-2026-002',
        'Operational service interruption',
        'Infrastructure failure may interrupt essential services.',
        2,
        3,
        3,
        4,
        12,
        'ASSESSED'
    ),
    (
        'RISK-2026-003',
        'Regulatory reporting failure',
        'Delayed reporting may result in regulatory penalties.',
        4,
        3,
        2,
        3,
        6,
        'ASSESSED'
    );

-- ------------------------------------------------------------
-- 19. SAMPLE CONTROLS
-- ------------------------------------------------------------

INSERT INTO controls (
    control_reference,
    control_name,
    description,
    control_type,
    effectiveness,
    implemented,
    evidence_reference,
    control_owner_id
)
VALUES
    (
        'CTRL-001',
        'Multi-factor authentication',
        'Enforces multiple authentication factors.',
        'PREVENTIVE',
        0.60,
        TRUE,
        'MFA-AUDIT-2026',
        1
    ),
    (
        'CTRL-002',
        'Privileged access monitoring',
        'Monitors privileged access activities.',
        'DETECTIVE',
        0.50,
        TRUE,
        'PAM-AUDIT-2026',
        2
    ),
    (
        'CTRL-003',
        'Service continuity testing',
        'Tests service recovery and continuity procedures.',
        'CORRECTIVE',
        0.40,
        TRUE,
        'BCP-TEST-2026',
        3
    );

INSERT INTO risk_controls (
    risk_id,
    control_id,
    implementation_status,
    effectiveness_verified,
    last_tested_at
)
VALUES
    (1, 1, 'IMPLEMENTED', TRUE, NOW()),
    (1, 2, 'IMPLEMENTED', TRUE, NOW()),
    (2, 3, 'IMPLEMENTED', TRUE, NOW());

-- Recalculate residual scores from verified controls.
UPDATE risks
SET residual_score = calculate_residual_risk(risk_id)
WHERE risk_id IN (1, 2);

-- ------------------------------------------------------------
-- 20. SAMPLE TREATMENT PLANS
-- ------------------------------------------------------------

INSERT INTO risk_treatments (
    risk_id,
    strategy,
    action_description,
    responsible_user_id,
    due_date,
    status
)
VALUES
    (
        1,
        'MITIGATE',
        'Strengthen privileged access certification.',
        1,
        CURRENT_DATE + 30,
        'IN_PROGRESS'
    ),
    (
        2,
        'MITIGATE',
        'Conduct infrastructure recovery exercises.',
        3,
        CURRENT_DATE + 45,
        'PLANNED'
    ),
    (
        3,
        'ACCEPT',
        'Maintain existing compliance monitoring.',
        3,
        CURRENT_DATE + 15,
        'PLANNED'
    );

UPDATE risks
SET
    treatment_strategy = 'MITIGATE',
    mitigation_plan = 'Strengthen access certification.',
    treatment_due_date = CURRENT_DATE + 30,
    status = 'TREATMENT_PLANNED'
WHERE risk_id = 1;

UPDATE risks
SET
    treatment_strategy = 'MITIGATE',
    mitigation_plan = 'Conduct infrastructure recovery exercises.',
    treatment_due_date = CURRENT_DATE + 45,
    status = 'TREATMENT_PLANNED'
WHERE risk_id = 2;

-- ------------------------------------------------------------
-- 21. REVIEW EXAMPLE
-- ------------------------------------------------------------

UPDATE risks
SET status = 'UNDER_REVIEW'
WHERE risk_id = 1;

INSERT INTO risk_reviews (
    risk_id,
    reviewer_id,
    review_decision,
    review_comments,
    reviewed_risk_version
)
SELECT
    1,
    2,
    'APPROVE',
    'Control evidence and treatment plan reviewed.',
    version
FROM risks
WHERE risk_id = 1;

INSERT INTO review_comments (
    review_id,
    author_id,
    comment_text,
    comment_type,
    resolved,
    resolved_at
)
VALUES (
    1,
    2,
    'Verify privileged account certification evidence.',
    'EVIDENCE_REQUEST',
    TRUE,
    NOW()
);

INSERT INTO risk_approvals (
    risk_id,
    approver_id,
    decision,
    approved_risk_version,
    comments
)
SELECT
    1,
    2,
    'APPROVED',
    version,
    'Governance review completed.'
FROM risks
WHERE risk_id = 1;

-- ------------------------------------------------------------
-- 22. RETRIEVAL QUERIES
-- ------------------------------------------------------------

-- Complete risk register.
SELECT *
FROM risk_register_report
ORDER BY residual_score DESC;

-- Critical and high risks.
SELECT
    risk_reference,
    title,
    residual_score,
    residual_level,
    risk_owner
FROM risk_register_report
WHERE residual_level IN ('HIGH', 'CRITICAL')
ORDER BY residual_score DESC;

-- Risks grouped by category.
SELECT
    category_name,
    COUNT(*) AS total_risks,
    ROUND(AVG(residual_score), 2) AS average_residual_score
FROM risk_register_report
GROUP BY category_name
ORDER BY total_risks DESC;

-- ------------------------------------------------------------
-- 23. VALIDATION QUERIES
-- ------------------------------------------------------------

-- Detect invalid residual scores.
SELECT
    risk_reference,
    inherent_score,
    residual_score
FROM risks
WHERE residual_score < 1
   OR residual_score > inherent_score;

-- Detect risks without treatment plans.
SELECT
    risk_reference,
    title,
    status
FROM risks
WHERE status IN ('TREATMENT_PLANNED', 'MITIGATING')
  AND (
      mitigation_plan IS NULL
      OR btrim(mitigation_plan) = ''
  );

-- Detect control assignments without verified evidence.
SELECT
    r.risk_reference,
    c.control_reference,
    c.control_name
FROM risk_controls rc
JOIN risks r ON r.risk_id = rc.risk_id
JOIN controls c ON c.control_id = rc.control_id
WHERE rc.effectiveness_verified = TRUE
  AND (
      c.evidence_reference IS NULL
      OR btrim(c.evidence_reference) = ''
  );

-- ------------------------------------------------------------
-- 24. AGGREGATION AND PERFORMANCE REPORTING
-- ------------------------------------------------------------

SELECT
    status,
    COUNT(*) AS total_risks,
    ROUND(AVG(inherent_score), 2) AS average_inherent_score,
    ROUND(AVG(residual_score), 2) AS average_residual_score,
    MAX(residual_score) AS highest_residual_score
FROM risks
GROUP BY status
ORDER BY total_risks DESC;

SELECT
    category_name,
    COUNT(*) AS risk_count,
    COUNT(*) FILTER (
        WHERE classify_risk(residual_score) = 'CRITICAL'
    ) AS critical_count,
    COUNT(*) FILTER (
        WHERE classify_risk(residual_score) = 'HIGH'
    ) AS high_count
FROM risk_register_report
GROUP BY category_name;

-- ------------------------------------------------------------
-- 25. REVIEW ELIGIBILITY REPORT
-- ------------------------------------------------------------

SELECT *
FROM risk_review_eligibility(1);

-- ------------------------------------------------------------
-- 26. REVIEW AND AUDIT HISTORY
-- ------------------------------------------------------------

SELECT
    r.risk_reference,
    u.full_name AS reviewer,
    rr.review_decision,
    rr.review_comments,
    rr.reviewed_at
FROM risk_reviews rr
JOIN risks r ON r.risk_id = rr.risk_id
JOIN users u ON u.user_id = rr.reviewer_id
ORDER BY rr.reviewed_at DESC;

SELECT
    r.risk_reference,
    a.action,
    a.old_status,
    a.new_status,
    a.details,
    a.event_timestamp
FROM risk_audit_log a
JOIN risks r ON r.risk_id = a.risk_id
ORDER BY a.event_timestamp DESC;

-- ------------------------------------------------------------
-- 27. OVERDUE RISK REPORT
-- ------------------------------------------------------------

SELECT *
FROM overdue_risk_report
ORDER BY treatment_due_date;

-- ------------------------------------------------------------
-- 28. CONTROL EFFECTIVENESS REPORT
-- ------------------------------------------------------------

SELECT *
FROM risk_control_effectiveness_report
ORDER BY verified_controls DESC;

-- ------------------------------------------------------------
-- 29. ATOMIC WORKFLOW TRANSACTION EXAMPLE
-- ------------------------------------------------------------

-- Lock the selected risk, verify its state and record a treatment
-- update as one transaction. A failed validation rolls back changes.

DO $$
DECLARE
    v_risk_id BIGINT := 2;
    v_current_status VARCHAR(30);
BEGIN
    SELECT status
    INTO v_current_status
    FROM risks
    WHERE risk_id = v_risk_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Risk does not exist';
    END IF;

    IF v_current_status NOT IN (
        'ASSESSED',
        'TREATMENT_PLANNED'
    ) THEN
        RAISE EXCEPTION 'Invalid treatment workflow state';
    END IF;

    UPDATE risks
    SET
        treatment_strategy = 'MITIGATE',
        mitigation_plan =
            'Perform a documented infrastructure recovery exercise.',
        treatment_due_date = CURRENT_DATE + 30,
        status = 'TREATMENT_PLANNED'
    WHERE risk_id = v_risk_id;
END;
$$;

COMMIT;

-- ============================================================
-- END OF RISK REVIEW DATABASE
-- ============================================================
