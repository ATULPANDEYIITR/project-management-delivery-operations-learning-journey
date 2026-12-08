/*
 * BUDGET CHANGE MANAGEMENT DATABASE
 *
 * PostgreSQL 15+
 *
 * Covers:
 * - Organizational budgets
 * - Financial allocations
 * - Budget line items
 * - Change requests
 * - Approval requirements
 * - Reviewer decisions
 * - Automated status checks
 * - Expenditure and commitments
 * - Budget implementation
 * - Audit history
 * - Financial reporting
 *
 * Monetary values use NUMERIC(18,2).
 *
 * Execute this script in a database where the executing
 * user has permission to create schemas, functions and triggers.
 */

BEGIN;

CREATE SCHEMA IF NOT EXISTS budget_mgmt;

SET search_path TO budget_mgmt, public;


/* =========================================================
   1. DOMAIN TYPES
   ========================================================= */

CREATE TYPE change_type AS ENUM (
    'INCREASE',
    'DECREASE',
    'REALLOCATION'
);

CREATE TYPE change_status AS ENUM (
    'DRAFT',
    'SUBMITTED',
    'APPROVED',
    'REJECTED',
    'IMPLEMENTED',
    'CANCELLED'
);

CREATE TYPE approval_role AS ENUM (
    'MANAGER',
    'FINANCE',
    'DIRECTOR'
);

CREATE TYPE check_status AS ENUM (
    'PENDING',
    'PASSED',
    'FAILED'
);

CREATE TYPE transaction_type AS ENUM (
    'ACTUAL',
    'COMMITTED'
);


/* =========================================================
   2. ORGANIZATIONAL STRUCTURE
   ========================================================= */

CREATE TABLE departments (
    department_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    department_code VARCHAR(30) NOT NULL UNIQUE,

    department_name VARCHAR(150) NOT NULL,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT department_code_nonempty
        CHECK (LENGTH(TRIM(department_code)) > 0)
);


CREATE TABLE users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    username VARCHAR(100) NOT NULL UNIQUE,

    full_name VARCHAR(150) NOT NULL,

    department_id BIGINT NOT NULL
        REFERENCES departments(department_id),

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


CREATE TABLE user_roles (
    user_id BIGINT NOT NULL
        REFERENCES users(user_id),

    role approval_role NOT NULL,

    PRIMARY KEY (user_id, role)
);


/* =========================================================
   3. BUDGET STRUCTURE
   ========================================================= */

CREATE TABLE budgets (
    budget_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    budget_code VARCHAR(40) NOT NULL UNIQUE,

    budget_name VARCHAR(200) NOT NULL,

    fiscal_year INTEGER NOT NULL,

    currency_code CHAR(3) NOT NULL DEFAULT 'INR',

    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fiscal_year_valid
        CHECK (fiscal_year BETWEEN 2000 AND 2100),

    CONSTRAINT budget_status_valid
        CHECK (status IN ('ACTIVE', 'CLOSED', 'ARCHIVED'))
);


CREATE TABLE budget_lines (
    line_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    budget_id BIGINT NOT NULL
        REFERENCES budgets(budget_id),

    department_id BIGINT NOT NULL
        REFERENCES departments(department_id),

    line_code VARCHAR(40) NOT NULL,

    line_name VARCHAR(200) NOT NULL,

    baseline NUMERIC(18,2) NOT NULL,

    actual NUMERIC(18,2) NOT NULL DEFAULT 0,

    committed NUMERIC(18,2) NOT NULL DEFAULT 0,

    contingency NUMERIC(18,2) NOT NULL DEFAULT 0,

    version BIGINT NOT NULL DEFAULT 1,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_budget_line
        UNIQUE (budget_id, line_code),

    CONSTRAINT nonnegative_budget_values
        CHECK (
            baseline >= 0
            AND actual >= 0
            AND committed >= 0
            AND contingency >= 0
        ),

    CONSTRAINT valid_budget_version
        CHECK (version > 0),

    CONSTRAINT initial_allocation_sufficient
        CHECK (
            actual + committed <= baseline + contingency
        )
);


/* =========================================================
   4. CHANGE REQUESTS
   ========================================================= */

CREATE TABLE budget_changes (
    change_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    change_reference VARCHAR(40) NOT NULL UNIQUE,

    source_line_id BIGINT NOT NULL
        REFERENCES budget_lines(line_id),

    destination_line_id BIGINT
        REFERENCES budget_lines(line_id),

    change_category change_type NOT NULL,

    amount NUMERIC(18,2) NOT NULL,

    justification TEXT NOT NULL,

    requested_by BIGINT NOT NULL
        REFERENCES users(user_id),

    status change_status NOT NULL DEFAULT 'DRAFT',

    source_version BIGINT NOT NULL,

    destination_version BIGINT,

    rejection_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    submitted_at TIMESTAMPTZ,

    implemented_at TIMESTAMPTZ,

    CONSTRAINT positive_change_amount
        CHECK (amount > 0),

    CONSTRAINT nonempty_justification
        CHECK (LENGTH(TRIM(justification)) > 0),

    CONSTRAINT valid_reallocation_destination
        CHECK (
            (
                change_category = 'REALLOCATION'
                AND destination_line_id IS NOT NULL
                AND destination_line_id <> source_line_id
            )
            OR
            (
                change_category <> 'REALLOCATION'
                AND destination_line_id IS NULL
            )
        ),

    CONSTRAINT valid_rejection_reason
        CHECK (
            status <> 'REJECTED'
            OR (
                rejection_reason IS NOT NULL
                AND LENGTH(TRIM(rejection_reason)) > 0
            )
        )
);


/* =========================================================
   5. APPROVAL REQUIREMENTS AND DECISIONS
   ========================================================= */

CREATE TABLE approval_requirements (
    requirement_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    minimum_amount NUMERIC(18,2) NOT NULL,

    maximum_amount NUMERIC(18,2),

    required_role approval_role NOT NULL,

    CONSTRAINT valid_approval_range
        CHECK (
            minimum_amount >= 0
            AND (
                maximum_amount IS NULL
                OR maximum_amount > minimum_amount
            )
        ),

    UNIQUE (
        minimum_amount,
        maximum_amount,
        required_role
    )
);


INSERT INTO approval_requirements (
    minimum_amount,
    maximum_amount,
    required_role
)
VALUES
    (0, 10000, 'MANAGER'),
    (10000, 50000, 'MANAGER'),
    (10000, 50000, 'FINANCE'),
    (50000, NULL, 'MANAGER'),
    (50000, NULL, 'FINANCE'),
    (50000, NULL, 'DIRECTOR');


CREATE TABLE approvals (
    approval_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES budget_changes(change_id),

    approver_id BIGINT NOT NULL
        REFERENCES users(user_id),

    role approval_role NOT NULL,

    approved BOOLEAN NOT NULL,

    comments TEXT NOT NULL DEFAULT '',

    decided_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_role_decision
        UNIQUE (change_id, role)
);


/* =========================================================
   6. AUTOMATED STATUS CHECKS
   ========================================================= */

CREATE TABLE status_checks (
    check_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    change_id BIGINT NOT NULL
        REFERENCES budget_changes(change_id),

    check_name VARCHAR(100) NOT NULL,

    status check_status NOT NULL DEFAULT 'PENDING',

    details TEXT NOT NULL DEFAULT '',

    checked_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (change_id, check_name)
);


/* =========================================================
   7. EXPENDITURE LEDGER
   ========================================================= */

CREATE TABLE expenditure_transactions (
    transaction_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    line_id BIGINT NOT NULL
        REFERENCES budget_lines(line_id),

    transaction_kind transaction_type NOT NULL,

    amount NUMERIC(18,2) NOT NULL,

    description TEXT NOT NULL,

    recorded_by BIGINT NOT NULL
        REFERENCES users(user_id),

    recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT positive_expenditure
        CHECK (amount > 0),

    CONSTRAINT nonempty_transaction_description
        CHECK (LENGTH(TRIM(description)) > 0)
);


/* =========================================================
   8. FINANCIAL AUDIT TRAIL
   ========================================================= */

CREATE TABLE audit_events (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    event_type VARCHAR(100) NOT NULL,

    entity_type VARCHAR(50) NOT NULL,

    entity_id BIGINT NOT NULL,

    actor_id BIGINT
        REFERENCES users(user_id),

    event_details JSONB NOT NULL DEFAULT '{}'::JSONB,

    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


/* =========================================================
   9. INDEXES
   ========================================================= */

CREATE INDEX idx_budget_lines_department
    ON budget_lines(department_id, budget_id);

CREATE INDEX idx_budget_changes_status
    ON budget_changes(status, created_at DESC);

CREATE INDEX idx_budget_changes_source
    ON budget_changes(source_line_id, status);

CREATE INDEX idx_budget_changes_requester
    ON budget_changes(requested_by, created_at DESC);

CREATE INDEX idx_approvals_change
    ON approvals(change_id, role);

CREATE INDEX idx_status_checks_change
    ON status_checks(change_id, status);

CREATE INDEX idx_expenditure_line_date
    ON expenditure_transactions(line_id, recorded_at DESC);

CREATE INDEX idx_audit_entity
    ON audit_events(entity_type, entity_id, occurred_at DESC);

CREATE INDEX idx_audit_details
    ON audit_events USING GIN(event_details);


/* =========================================================
   10. AUDIT FUNCTION AND TRIGGERS
   ========================================================= */

CREATE FUNCTION record_audit_event(
    p_event_type TEXT,
    p_entity_type TEXT,
    p_entity_id BIGINT,
    p_details JSONB
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_actor_id BIGINT;
BEGIN
    v_actor_id := NULLIF(
        current_setting('app.user_id', TRUE),
        ''
    )::BIGINT;

    INSERT INTO audit_events (
        event_type,
        entity_type,
        entity_id,
        actor_id,
        event_details
    )
    VALUES (
        p_event_type,
        p_entity_type,
        p_entity_id,
        v_actor_id,
        COALESCE(p_details, '{}'::JSONB)
    );
END;
$$;


CREATE FUNCTION audit_budget_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM record_audit_event(
        CASE
            WHEN TG_OP = 'INSERT' THEN 'BUDGET_LINE_CREATED'
            ELSE 'BUDGET_LINE_UPDATED'
        END,
        'BUDGET_LINE',
        NEW.line_id,
        jsonb_build_object(
            'baseline', NEW.baseline,
            'actual', NEW.actual,
            'committed', NEW.committed,
            'version', NEW.version
        )
    );

    RETURN NEW;
END;
$$;


CREATE TRIGGER trg_audit_budget_line
AFTER INSERT OR UPDATE ON budget_lines
FOR EACH ROW
EXECUTE FUNCTION audit_budget_change();


CREATE FUNCTION audit_change_request()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM record_audit_event(
        CASE
            WHEN TG_OP = 'INSERT' THEN 'CHANGE_CREATED'
            ELSE 'CHANGE_STATUS_UPDATED'
        END,
        'BUDGET_CHANGE',
        NEW.change_id,
        jsonb_build_object(
            'status', NEW.status,
            'category', NEW.change_category,
            'amount', NEW.amount
        )
    );

    RETURN NEW;
END;
$$;


CREATE TRIGGER trg_audit_change
AFTER INSERT OR UPDATE ON budget_changes
FOR EACH ROW
EXECUTE FUNCTION audit_change_request();


/* =========================================================
   11. CHANGE REQUEST VALIDATION
   ========================================================= */

CREATE FUNCTION validate_budget_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_source budget_lines%ROWTYPE;
    v_destination budget_lines%ROWTYPE;
    v_requester_department BIGINT;
BEGIN
    SELECT *
    INTO v_source
    FROM budget_lines
    WHERE line_id = NEW.source_line_id
    FOR UPDATE;

    IF NOT FOUND OR NOT v_source.active THEN
        RAISE EXCEPTION 'Source budget line is unavailable';
    END IF;

    SELECT department_id
    INTO v_requester_department
    FROM users
    WHERE user_id = NEW.requested_by
      AND active = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Requester is not active';
    END IF;

    IF TG_OP = 'INSERT' THEN
        NEW.source_version := v_source.version;
    END IF;

    IF NEW.change_category = 'REALLOCATION' THEN

        SELECT *
        INTO v_destination
        FROM budget_lines
        WHERE line_id = NEW.destination_line_id
        FOR UPDATE;

        IF NOT FOUND OR NOT v_destination.active THEN
            RAISE EXCEPTION 'Destination budget line unavailable';
        END IF;

        IF v_source.department_id <> v_destination.department_id THEN
            RAISE EXCEPTION
                'Cross-department transfer requires separate authorization';
        END IF;

        IF TG_OP = 'INSERT' THEN
            NEW.destination_version := v_destination.version;
        END IF;

        IF NEW.amount > (
            v_source.baseline
            + v_source.contingency
            - v_source.actual
            - v_source.committed
        ) THEN
            RAISE EXCEPTION 'Insufficient source allocation';
        END IF;

    END IF;

    IF NEW.change_category = 'DECREASE'
       AND NEW.amount > v_source.baseline THEN
        RAISE EXCEPTION 'Reduction exceeds baseline';
    END IF;

    RETURN NEW;
END;
$$;


CREATE TRIGGER trg_validate_budget_change
BEFORE INSERT ON budget_changes
FOR EACH ROW
EXECUTE FUNCTION validate_budget_change();


/* =========================================================
   12. APPROVAL POLICY FUNCTION
   ========================================================= */

CREATE FUNCTION required_approval_roles(
    p_amount NUMERIC
)
RETURNS SETOF approval_role
LANGUAGE SQL
STABLE
AS $$
    SELECT required_role
    FROM approval_requirements
    WHERE p_amount >= minimum_amount
      AND (
          maximum_amount IS NULL
          OR p_amount < maximum_amount
      )
    ORDER BY required_role;
$$;


CREATE FUNCTION evaluate_approval_eligibility(
    p_change_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_amount NUMERIC;
    v_requester BIGINT;
    v_rejected BOOLEAN;
    v_missing BOOLEAN;
BEGIN
    SELECT amount, requested_by
    INTO v_amount, v_requester
    FROM budget_changes
    WHERE change_id = p_change_id;

    IF NOT FOUND THEN
        RETURN FALSE;
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM approvals
        WHERE change_id = p_change_id
          AND approved = FALSE
    )
    INTO v_rejected;

    IF v_rejected THEN
        RETURN FALSE;
    END IF;

    -- Every required role must have an approval from
    -- a different user than the requester.
    SELECT EXISTS (
        SELECT 1
        FROM required_approval_roles(v_amount) required
        WHERE NOT EXISTS (
            SELECT 1
            FROM approvals a
            JOIN users u
              ON u.user_id = a.approver_id
            JOIN user_roles ur
              ON ur.user_id = a.approver_id
             AND ur.role = a.role
            WHERE a.change_id = p_change_id
              AND a.role = required.required_approval_roles
              AND a.approved = TRUE
              AND a.approver_id <> v_requester
              AND u.active = TRUE
        )
    )
    INTO v_missing;

    RETURN NOT v_missing;
END;
$$;


/* =========================================================
   13. STATUS CHECK ELIGIBILITY
   ========================================================= */

CREATE FUNCTION evaluate_status_checks(
    p_change_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
AS $$
    SELECT
        COUNT(*) > 0
        AND BOOL_AND(status = 'PASSED')
    FROM status_checks
    WHERE change_id = p_change_id;
$$;


/* =========================================================
   14. APPROVAL DECISION PROCEDURE
   ========================================================= */

CREATE PROCEDURE submit_approval(
    p_change_id BIGINT,
    p_approver_id BIGINT,
    p_role approval_role,
    p_approved BOOLEAN,
    p_comments TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_requester BIGINT;
    v_amount NUMERIC;
    v_status change_status;
BEGIN
    SELECT requested_by, amount, status
    INTO v_requester, v_amount, v_status
    FROM budget_changes
    WHERE change_id = p_change_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request not found';
    END IF;

    IF v_status <> 'SUBMITTED' THEN
        RAISE EXCEPTION 'Request is not awaiting approval';
    END IF;

    IF p_approver_id = v_requester THEN
        RAISE EXCEPTION 'Self-approval is prohibited';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM users
        WHERE user_id = p_approver_id
          AND active = TRUE
    ) THEN
        RAISE EXCEPTION 'Approver is inactive or unavailable';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM user_roles
        WHERE user_id = p_approver_id
          AND role = p_role
    ) THEN
        RAISE EXCEPTION 'Approver does not possess required role';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM required_approval_roles(v_amount) r
        WHERE r = p_role
    ) THEN
        RAISE EXCEPTION 'Role is not required by approval policy';
    END IF;

    IF NOT p_approved AND LENGTH(TRIM(p_comments)) = 0 THEN
        RAISE EXCEPTION 'Rejection reason is required';
    END IF;

    INSERT INTO approvals (
        change_id,
        approver_id,
        role,
        approved,
        comments
    )
    VALUES (
        p_change_id,
        p_approver_id,
        p_role,
        p_approved,
        COALESCE(p_comments, '')
    );

    IF NOT p_approved THEN

        UPDATE budget_changes
        SET status = 'REJECTED',
            rejection_reason = p_comments
        WHERE change_id = p_change_id;

    ELSIF evaluate_approval_eligibility(p_change_id) THEN

        UPDATE budget_changes
        SET status = 'APPROVED'
        WHERE change_id = p_change_id;

    END IF;
END;
$$;


/* =========================================================
   15. SUBMISSION PROCEDURE
   ========================================================= */

CREATE PROCEDURE submit_budget_change(
    p_change_id BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE budget_changes
    SET status = 'SUBMITTED',
        submitted_at = NOW()
    WHERE change_id = p_change_id
      AND status = 'DRAFT';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Only existing draft requests can be submitted';
    END IF;
END;
$$;


/* =========================================================
   16. MERGE-LIKE FINANCIAL IMPLEMENTATION GATE
   ========================================================= */

CREATE PROCEDURE implement_budget_change(
    p_change_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_change budget_changes%ROWTYPE;
    v_source budget_lines%ROWTYPE;
    v_destination budget_lines%ROWTYPE;

    v_new_source NUMERIC(18,2);
    v_new_destination NUMERIC(18,2);
BEGIN

    SELECT *
    INTO v_change
    FROM budget_changes
    WHERE change_id = p_change_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request not found';
    END IF;

    IF v_change.status <> 'APPROVED' THEN
        RAISE EXCEPTION 'Change request is not approved';
    END IF;

    IF NOT evaluate_approval_eligibility(p_change_id) THEN
        RAISE EXCEPTION 'Approval requirements are incomplete';
    END IF;

    IF NOT evaluate_status_checks(p_change_id) THEN
        RAISE EXCEPTION 'Status checks have not all passed';
    END IF;

    SELECT *
    INTO v_source
    FROM budget_lines
    WHERE line_id = v_change.source_line_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Source budget line not found';
    END IF;

    IF v_source.version <> v_change.source_version THEN
        RAISE EXCEPTION 'Source budget version conflict';
    END IF;

    v_new_source := v_source.baseline;

    IF v_change.change_category = 'REALLOCATION' THEN

        SELECT *
        INTO v_destination
        FROM budget_lines
        WHERE line_id = v_change.destination_line_id
        FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Destination budget line not found';
        END IF;

        IF v_destination.version <> v_change.destination_version THEN
            RAISE EXCEPTION 'Destination budget version conflict';
        END IF;

        IF v_change.amount > (
            v_source.baseline
            + v_source.contingency
            - v_source.actual
            - v_source.committed
        ) THEN
            RAISE EXCEPTION 'Insufficient available funds';
        END IF;

        v_new_source := v_source.baseline - v_change.amount;

        v_new_destination :=
            v_destination.baseline + v_change.amount;

    ELSIF v_change.change_category = 'INCREASE' THEN

        v_new_source := v_source.baseline + v_change.amount;

    ELSIF v_change.change_category = 'DECREASE' THEN

        v_new_source := v_source.baseline - v_change.amount;

        IF v_new_source < (
            v_source.actual + v_source.committed
        ) THEN
            RAISE EXCEPTION
                'Reduction would violate existing commitments';
        END IF;

    END IF;

    -- All checks have passed. Apply changes inside the
    -- same transaction so partial reallocations cannot occur.
    UPDATE budget_lines
    SET baseline = v_new_source,
        version = version + 1
    WHERE line_id = v_source.line_id;

    IF v_change.change_category = 'REALLOCATION' THEN

        UPDATE budget_lines
        SET baseline = v_new_destination,
            version = version + 1
        WHERE line_id = v_destination.line_id;

    END IF;

    UPDATE budget_changes
    SET status = 'IMPLEMENTED',
        implemented_at = NOW()
    WHERE change_id = p_change_id;

END;
$$;


/* =========================================================
   17. EXPENDITURE RECORDING PROCEDURE
   ========================================================= */

CREATE PROCEDURE record_expenditure(
    p_line_id BIGINT,
    p_amount NUMERIC(18,2),
    p_kind transaction_type,
    p_description TEXT,
    p_user_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_line budget_lines%ROWTYPE;
BEGIN
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Expenditure must be positive';
    END IF;

    SELECT *
    INTO v_line
    FROM budget_lines
    WHERE line_id = p_line_id
      AND active = TRUE
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Budget line is unavailable';
    END IF;

    IF p_amount > (
        v_line.baseline
        + v_line.contingency
        - v_line.actual
        - v_line.committed
    ) THEN
        RAISE EXCEPTION 'Expenditure exceeds available allocation';
    END IF;

    INSERT INTO expenditure_transactions (
        line_id,
        transaction_kind,
        amount,
        description,
        recorded_by
    )
    VALUES (
        p_line_id,
        p_kind,
        p_amount,
        p_description,
        p_user_id
    );

    IF p_kind = 'ACTUAL' THEN

        UPDATE budget_lines
        SET actual = actual + p_amount,
            version = version + 1
        WHERE line_id = p_line_id;

    ELSE

        UPDATE budget_lines
        SET committed = committed + p_amount,
            version = version + 1
        WHERE line_id = p_line_id;

    END IF;
END;
$$;


/* =========================================================
   18. FINANCIAL REPORTING VIEW
   ========================================================= */

CREATE VIEW budget_performance AS
SELECT
    b.budget_code,
    b.budget_name,
    b.fiscal_year,
    d.department_code,
    d.department_name,

    bl.line_id,
    bl.line_code,
    bl.line_name,

    bl.baseline,
    bl.actual,
    bl.committed,
    bl.contingency,

    bl.actual + bl.committed AS forecast,

    bl.baseline + bl.contingency
        - bl.actual - bl.committed AS available,

    CASE
        WHEN bl.baseline + bl.contingency = 0
        THEN 0
        ELSE ROUND(
            (
                (bl.actual + bl.committed)
                / (bl.baseline + bl.contingency)
            ) * 100,
            2
        )
    END AS utilization_percentage,

    bl.version

FROM budget_lines bl

JOIN budgets b
    ON b.budget_id = bl.budget_id

JOIN departments d
    ON d.department_id = bl.department_id;


/* =========================================================
   19. CHANGE REQUEST REPORTING VIEW
   ========================================================= */

CREATE VIEW change_request_summary AS
SELECT
    bc.change_id,
    bc.change_reference,
    bc.change_category,
    bc.amount,
    bc.status,
    bc.justification,

    source.line_code AS source_code,

    destination.line_code AS destination_code,

    requester.username AS requester,

    COUNT(DISTINCT a.approval_id) AS decisions,

    COUNT(DISTINCT sc.check_id) AS status_checks,

    BOOL_AND(
        COALESCE(a.approved, TRUE)
    ) FILTER (
        WHERE a.approval_id IS NOT NULL
    ) AS no_rejection_recorded

FROM budget_changes bc

JOIN budget_lines source
    ON source.line_id = bc.source_line_id

LEFT JOIN budget_lines destination
    ON destination.line_id = bc.destination_line_id

JOIN users requester
    ON requester.user_id = bc.requested_by

LEFT JOIN approvals a
    ON a.change_id = bc.change_id

LEFT JOIN status_checks sc
    ON sc.change_id = bc.change_id

GROUP BY
    bc.change_id,
    bc.change_reference,
    bc.change_category,
    bc.amount,
    bc.status,
    bc.justification,
    source.line_code,
    destination.line_code,
    requester.username;


/* =========================================================
   20. SAMPLE ORGANIZATIONAL DATA
   ========================================================= */

INSERT INTO departments (
    department_code,
    department_name
)
VALUES
    ('TECH', 'Technology'),
    ('FIN', 'Finance'),
    ('OPS', 'Operations');


INSERT INTO users (
    username,
    full_name,
    department_id
)
SELECT
    data.username,
    data.full_name,
    d.department_id
FROM (
    VALUES
        ('project.manager', 'Project Manager', 'TECH'),
        ('finance.manager', 'Finance Manager', 'FIN'),
        ('finance.controller', 'Finance Controller', 'FIN'),
        ('finance.director', 'Finance Director', 'FIN'),
        ('operations.manager', 'Operations Manager', 'OPS')
) AS data(username, full_name, department_code)

JOIN departments d
    ON d.department_code = data.department_code;


INSERT INTO user_roles (
    user_id,
    role
)
SELECT
    u.user_id,
    r.role::approval_role
FROM (
    VALUES
        ('project.manager', 'MANAGER'),
        ('finance.manager', 'MANAGER'),
        ('finance.manager', 'FINANCE'),
        ('finance.controller', 'FINANCE'),
        ('finance.director', 'DIRECTOR'),
        ('operations.manager', 'MANAGER')
) AS r(username, role)

JOIN users u
    ON u.username = r.username;


INSERT INTO budgets (
    budget_code,
    budget_name,
    fiscal_year
)
VALUES
    ('FY2027-TECH', 'Technology Operating Budget', 2027),
    ('FY2027-OPS', 'Operations Budget', 2027);


INSERT INTO budget_lines (
    budget_id,
    department_id,
    line_code,
    line_name,
    baseline,
    actual,
    committed,
    contingency
)
SELECT
    b.budget_id,
    d.department_id,
    x.line_code,
    x.line_name,
    x.baseline,
    x.actual,
    x.committed,
    x.contingency

FROM (
    VALUES
        (
            'FY2027-TECH',
            'TECH',
            'IT-101',
            'Cloud Infrastructure',
            500000.00,
            150000.00,
            50000.00,
            25000.00
        ),
        (
            'FY2027-TECH',
            'TECH',
            'IT-102',
            'Cybersecurity Operations',
            300000.00,
            100000.00,
            25000.00,
            0.00
        ),
        (
            'FY2027-OPS',
            'OPS',
            'OP-101',
            'Operational Support',
            200000.00,
            50000.00,
            25000.00,
            10000.00
        )
) AS x(
    budget_code,
    department_code,
    line_code,
    line_name,
    baseline,
    actual,
    committed,
    contingency
)

JOIN budgets b
    ON b.budget_code = x.budget_code

JOIN departments d
    ON d.department_code = x.department_code;


/* =========================================================
   21. CREATE REALISTIC CHANGE REQUESTS
   ========================================================= */

INSERT INTO budget_changes (
    change_reference,
    source_line_id,
    change_category,
    amount,
    justification,
    requested_by
)
SELECT
    'BC-2027-001',
    bl.line_id,
    'INCREASE',
    75000.00,
    'Additional cloud infrastructure capacity',
    u.user_id

FROM budget_lines bl

JOIN users u
    ON u.username = 'project.manager'

WHERE bl.line_code = 'IT-101';


INSERT INTO budget_changes (
    change_reference,
    source_line_id,
    destination_line_id,
    change_category,
    amount,
    justification,
    requested_by
)
SELECT
    'BC-2027-002',
    source.line_id,
    destination.line_id,
    'REALLOCATION',
    20000.00,
    'Transfer surplus to cloud infrastructure',
    u.user_id

FROM budget_lines source

JOIN budget_lines destination
    ON destination.line_code = 'IT-101'

JOIN users u
    ON u.username = 'project.manager'

WHERE source.line_code = 'IT-102';


INSERT INTO budget_changes (
    change_reference,
    source_line_id,
    change_category,
    amount,
    justification,
    requested_by
)
SELECT
    'BC-2027-003',
    bl.line_id,
    'DECREASE',
    50000.00,
    'Planned reduction of uncommitted expenditure',
    u.user_id

FROM budget_lines bl

JOIN users u
    ON u.username = 'project.manager'

WHERE bl.line_code = 'IT-101';


/* =========================================================
   22. PROCESS THE FIRST CHANGE
   ========================================================= */

DO $$
DECLARE
    v_change_id BIGINT;
    v_manager BIGINT;
    v_finance BIGINT;
BEGIN
    SELECT change_id
    INTO v_change_id
    FROM budget_changes
    WHERE change_reference = 'BC-2027-001';

    SELECT user_id INTO v_manager
    FROM users
    WHERE username = 'finance.manager';

    SELECT user_id INTO v_finance
    FROM users
    WHERE username = 'finance.controller';

    CALL submit_budget_change(v_change_id);

    INSERT INTO status_checks (
        change_id,
        check_name,
        status,
        details
    )
    VALUES
        (
            v_change_id,
            'FundingVerification',
            'PASSED',
            'Funding availability confirmed'
        ),
        (
            v_change_id,
            'CostAssessment',
            'PASSED',
            'Cost assessment completed'
        );

    CALL submit_approval(
        v_change_id,
        v_manager,
        'MANAGER',
        TRUE,
        'Operational requirement accepted'
    );

    CALL submit_approval(
        v_change_id,
        v_finance,
        'FINANCE',
        TRUE,
        'Funding confirmed'
    );

    CALL implement_budget_change(v_change_id);
END;
$$;


/* =========================================================
   23. PROCESS THE REALLOCATION
   ========================================================= */

DO $$
DECLARE
    v_change_id BIGINT;
    v_manager BIGINT;
    v_finance BIGINT;
BEGIN
    SELECT change_id
    INTO v_change_id
    FROM budget_changes
    WHERE change_reference = 'BC-2027-002';

    SELECT user_id INTO v_manager
    FROM users
    WHERE username = 'finance.manager';

    SELECT user_id INTO v_finance
    FROM users
    WHERE username = 'finance.controller';

    CALL submit_budget_change(v_change_id);

    INSERT INTO status_checks (
        change_id,
        check_name,
        status,
        details
    )
    VALUES (
        v_change_id,
        'AccountingValidation',
        'PASSED',
        'Reallocation validated'
    );

    CALL submit_approval(
        v_change_id,
        v_manager,
        'MANAGER',
        TRUE,
        'Departmental approval'
    );

    CALL submit_approval(
        v_change_id,
        v_finance,
        'FINANCE',
        TRUE,
        'Financial approval'
    );

    CALL implement_budget_change(v_change_id);
END;
$$;


/* =========================================================
   24. PROCESS A REJECTED CHANGE
   ========================================================= */

DO $$
DECLARE
    v_change_id BIGINT;
    v_manager BIGINT;
BEGIN
    SELECT change_id
    INTO v_change_id
    FROM budget_changes
    WHERE change_reference = 'BC-2027-003';

    SELECT user_id
    INTO v_manager
    FROM users
    WHERE username = 'finance.manager';

    CALL submit_budget_change(v_change_id);

    CALL submit_approval(
        v_change_id,
        v_manager,
        'MANAGER',
        FALSE,
        'Reduction conflicts with the planned service requirement'
    );
END;
$$;


/* =========================================================
   25. EXPENDITURE EXAMPLE
   ========================================================= */

DO $$
DECLARE
    v_line_id BIGINT;
    v_user_id BIGINT;
BEGIN
    SELECT line_id
    INTO v_line_id
    FROM budget_lines
    WHERE line_code = 'IT-101';

    SELECT user_id
    INTO v_user_id
    FROM users
    WHERE username = 'project.manager';

    CALL record_expenditure(
        v_line_id,
        10000.00,
        'ACTUAL',
        'Additional infrastructure service expenditure',
        v_user_id
    );
END;
$$;


/* =========================================================
   26. FINANCIAL RETRIEVAL
   ========================================================= */

SELECT *
FROM budget_performance
ORDER BY budget_code, line_code;


/* =========================================================
   27. CHANGE REQUEST RETRIEVAL
   ========================================================= */

SELECT *
FROM change_request_summary
ORDER BY change_id;


/* =========================================================
   28. APPROVAL VALIDATION REPORT
   ========================================================= */

SELECT
    bc.change_reference,
    bc.amount,
    bc.status,

    evaluate_approval_eligibility(
        bc.change_id
    ) AS approvals_complete,

    evaluate_status_checks(
        bc.change_id
    ) AS checks_complete

FROM budget_changes bc
ORDER BY bc.change_id;


/* =========================================================
   29. DEPARTMENTAL AGGREGATION
   ========================================================= */

SELECT
    department_name,

    SUM(baseline) AS total_baseline,

    SUM(actual) AS total_actual,

    SUM(committed) AS total_committed,

    SUM(forecast) AS total_forecast,

    SUM(available) AS total_available,

    ROUND(
        SUM(forecast)
        / NULLIF(SUM(baseline + contingency), 0)
        * 100,
        2
    ) AS utilization_percentage

FROM budget_performance

GROUP BY department_name

ORDER BY department_name;


/* =========================================================
   30. CHANGE STATUS AGGREGATION
   ========================================================= */

SELECT
    status,
    COUNT(*) AS request_count,
    SUM(amount) AS total_change_amount

FROM budget_changes

GROUP BY status

ORDER BY status;


/* =========================================================
   31. PENDING APPROVAL REPORT
   ========================================================= */

SELECT
    bc.change_reference,
    bc.amount,
    bc.change_category,
    required.required_role

FROM budget_changes bc

CROSS JOIN LATERAL
    required_approval_roles(bc.amount) required

WHERE bc.status = 'SUBMITTED'

AND NOT EXISTS (
    SELECT 1
    FROM approvals a
    WHERE a.change_id = bc.change_id
      AND a.role = required.required_role
      AND a.approved = TRUE
);


/* =========================================================
   32. AUDIT RETRIEVAL
   ========================================================= */

SELECT
    audit_id,
    event_type,
    entity_type,
    entity_id,
    actor_id,
    event_details,
    occurred_at

FROM audit_events

ORDER BY audit_id;


/* =========================================================
   33. VALIDATION EXAMPLES
   ========================================================= */

/*
 * The following query identifies allocations with negative
 * available balances. The CHECK constraints should prevent
 * such states under normal direct updates.
 */

SELECT
    line_code,
    baseline,
    actual,
    committed,
    contingency,
    baseline + contingency - actual - committed AS available

FROM budget_lines

WHERE actual + committed > baseline + contingency;


/*
 * Identify change requests that are approved but lack
 * successful status checks.
 */

SELECT
    bc.change_reference,
    bc.status

FROM budget_changes bc

WHERE bc.status = 'APPROVED'

AND NOT evaluate_status_checks(bc.change_id);


/* =========================================================
   34. TRANSACTION SAFETY
   ========================================================= */

/*
 * Financial implementation procedures are called inside
 * transactions. A failed procedure must be rolled back.
 *
 * Example:
 *
 * BEGIN;
 * CALL implement_budget_change(999999);
 * COMMIT;
 *
 * If implementation fails:
 *
 * ROLLBACK;
 *
 * The procedure locks the relevant records and validates
 * version numbers before changing allocations.
 */

COMMIT;
