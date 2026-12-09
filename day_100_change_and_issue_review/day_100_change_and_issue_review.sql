-- ============================================================
-- CHANGE AND ISSUE REVIEW MANAGEMENT
-- PostgreSQL 15+
--
-- Models:
-- Repositories, branches, commits, changes, issues, reviews,
-- review discussions, status checks, approval policies,
-- branch protection, merge eligibility and audit history.
--
-- Execute using a PostgreSQL role authorized to create schemas.
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS change_review;

SET search_path TO change_review, public;

-- ------------------------------------------------------------
-- DOMAIN TYPES
-- ------------------------------------------------------------

CREATE TYPE user_role AS ENUM (
    'contributor',
    'reviewer',
    'maintainer',
    'administrator'
);

CREATE TYPE change_state AS ENUM (
    'draft',
    'open',
    'under_review',
    'changes_requested',
    'approved',
    'merged',
    'closed'
);

CREATE TYPE issue_state AS ENUM (
    'open',
    'triaged',
    'in_progress',
    'under_review',
    'resolved',
    'closed'
);

CREATE TYPE review_decision AS ENUM (
    'comment',
    'approve',
    'request_changes'
);

CREATE TYPE check_state AS ENUM (
    'pending',
    'passed',
    'failed'
);

CREATE TYPE issue_severity AS ENUM (
    'low',
    'medium',
    'high',
    'critical'
);

-- ------------------------------------------------------------
-- USERS AND REPOSITORIES
-- ------------------------------------------------------------

CREATE TABLE users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username VARCHAR(100) NOT NULL UNIQUE,
    display_name VARCHAR(200) NOT NULL,
    role user_role NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT username_not_blank
        CHECK (LENGTH(TRIM(username)) > 0)
);

CREATE TABLE repositories (
    repository_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    repository_name VARCHAR(200) NOT NULL UNIQUE,
    owner_id BIGINT NOT NULL REFERENCES users(user_id),
    default_branch VARCHAR(255) NOT NULL DEFAULT 'main',
    private BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT repository_name_not_blank
        CHECK (LENGTH(TRIM(repository_name)) > 0)
);

CREATE TABLE branches (
    branch_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    repository_id BIGINT NOT NULL
        REFERENCES repositories(repository_id) ON DELETE CASCADE,
    branch_name VARCHAR(255) NOT NULL,
    head_commit_id VARCHAR(128),
    protected BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    UNIQUE(repository_id, branch_name),

    CHECK (LENGTH(TRIM(branch_name)) > 0)
);

CREATE TABLE commits (
    commit_id VARCHAR(128) PRIMARY KEY,
    repository_id BIGINT NOT NULL
        REFERENCES repositories(repository_id) ON DELETE CASCADE,
    branch_id BIGINT REFERENCES branches(branch_id),
    author_id BIGINT NOT NULL REFERENCES users(user_id),
    message TEXT NOT NULL,
    parent_commit_id VARCHAR(128) REFERENCES commits(commit_id),
    committed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (LENGTH(TRIM(message)) > 0)
);

ALTER TABLE branches
ADD CONSTRAINT branch_head_commit_fk
FOREIGN KEY (head_commit_id)
REFERENCES commits(commit_id)
DEFERRABLE INITIALLY DEFERRED;

-- ------------------------------------------------------------
-- CHANGE REQUESTS
-- ------------------------------------------------------------

CREATE TABLE change_requests (
    change_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    repository_id BIGINT NOT NULL
        REFERENCES repositories(repository_id),
    author_id BIGINT NOT NULL REFERENCES users(user_id),
    source_branch_id BIGINT NOT NULL REFERENCES branches(branch_id),
    target_branch_id BIGINT NOT NULL REFERENCES branches(branch_id),
    title VARCHAR(500) NOT NULL,
    description TEXT NOT NULL,
    state change_state NOT NULL DEFAULT 'draft',
    is_draft BOOLEAN NOT NULL DEFAULT TRUE,
    current_commit_id VARCHAR(128) REFERENCES commits(commit_id),
    version BIGINT NOT NULL DEFAULT 1,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    merged_at TIMESTAMPTZ,

    CHECK (source_branch_id <> target_branch_id),
    CHECK (LENGTH(TRIM(title)) > 0),
    CHECK (LENGTH(TRIM(description)) > 0),
    CHECK (version > 0),
    CHECK (
        (state = 'draft' AND is_draft)
        OR (state <> 'draft' AND NOT is_draft)
    )
);

CREATE TABLE change_commits (
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE CASCADE,
    commit_id VARCHAR(128) NOT NULL REFERENCES commits(commit_id),
    sequence_number INTEGER NOT NULL,
    PRIMARY KEY(change_id, commit_id),
    UNIQUE(change_id, sequence_number),
    CHECK (sequence_number > 0)
);

CREATE TABLE reviewer_assignments (
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE CASCADE,
    reviewer_id BIGINT NOT NULL REFERENCES users(user_id),
    assigned_by BIGINT NOT NULL REFERENCES users(user_id),
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY(change_id, reviewer_id)
);

-- ------------------------------------------------------------
-- REVIEWS AND DECISIONS
-- ------------------------------------------------------------

CREATE TABLE reviews (
    review_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE CASCADE,
    reviewer_id BIGINT NOT NULL REFERENCES users(user_id),
    decision review_decision NOT NULL,
    commit_id VARCHAR(128) NOT NULL REFERENCES commits(commit_id),
    dismissed BOOLEAN NOT NULL DEFAULT FALSE,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE(review_id, change_id)
);

CREATE INDEX reviews_change_commit_idx
ON reviews(change_id, commit_id, decision)
WHERE dismissed = FALSE;

CREATE INDEX reviews_reviewer_date_idx
ON reviews(reviewer_id, submitted_at DESC);

-- ------------------------------------------------------------
-- REVIEW COMMENTS AND DISCUSSIONS
-- ------------------------------------------------------------

CREATE TABLE review_comments (
    comment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    review_id BIGINT NOT NULL REFERENCES reviews(review_id),
    author_id BIGINT NOT NULL REFERENCES users(user_id),
    file_path VARCHAR(1000),
    line_number INTEGER,
    body TEXT NOT NULL,
    resolved BOOLEAN NOT NULL DEFAULT FALSE,
    resolved_by BIGINT REFERENCES users(user_id),
    resolved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (LENGTH(TRIM(body)) > 0),
    CHECK (line_number IS NULL OR line_number > 0),
    CHECK (
        (resolved = FALSE AND resolved_by IS NULL AND resolved_at IS NULL)
        OR
        (resolved = TRUE AND resolved_by IS NOT NULL AND resolved_at IS NOT NULL)
    )
);

CREATE INDEX unresolved_review_comments_idx
ON review_comments(review_id)
WHERE resolved = FALSE;

-- ------------------------------------------------------------
-- AUTOMATED STATUS CHECKS
-- ------------------------------------------------------------

CREATE TABLE status_checks (
    check_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    change_id BIGINT NOT NULL
        REFERENCES change_requests(change_id) ON DELETE CASCADE,
    check_name VARCHAR(100) NOT NULL,
    commit_id VARCHAR(128) NOT NULL REFERENCES commits(commit_id),
    state check_state NOT NULL DEFAULT 'pending',
    details TEXT NOT NULL DEFAULT '',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE(change_id, check_name, commit_id),
    CHECK (LENGTH(TRIM(check_name)) > 0)
);

CREATE INDEX status_checks_change_commit_idx
ON status_checks(change_id, commit_id, state);

-- ------------------------------------------------------------
-- ISSUES
-- ------------------------------------------------------------

CREATE TABLE issues (
    issue_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    repository_id BIGINT NOT NULL
        REFERENCES repositories(repository_id),
    reporter_id BIGINT NOT NULL REFERENCES users(user_id),
    assignee_id BIGINT REFERENCES users(user_id),
    linked_change_id BIGINT REFERENCES change_requests(change_id),
    title VARCHAR(500) NOT NULL,
    description TEXT NOT NULL,
    severity issue_severity NOT NULL,
    state issue_state NOT NULL DEFAULT 'open',
    resolution TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    resolved_at TIMESTAMPTZ,

    CHECK (LENGTH(TRIM(title)) > 0),
    CHECK (LENGTH(TRIM(description)) > 0),
    CHECK (
        (state IN ('resolved', 'closed') AND resolution IS NOT NULL)
        OR state NOT IN ('resolved', 'closed')
    )
);

CREATE INDEX issues_repository_state_idx
ON issues(repository_id, state, severity);

CREATE INDEX issues_assignee_idx
ON issues(assignee_id, state);

-- ------------------------------------------------------------
-- BRANCH PROTECTION AND APPROVAL POLICIES
-- ------------------------------------------------------------

CREATE TABLE branch_protection_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    branch_id BIGINT NOT NULL UNIQUE
        REFERENCES branches(branch_id) ON DELETE CASCADE,
    require_reviews BOOLEAN NOT NULL DEFAULT TRUE,
    required_approvals INTEGER NOT NULL DEFAULT 2,
    require_maintainer_approval BOOLEAN NOT NULL DEFAULT TRUE,
    require_resolved_discussions BOOLEAN NOT NULL DEFAULT TRUE,
    prohibit_direct_push BOOLEAN NOT NULL DEFAULT TRUE,
    prohibit_force_push BOOLEAN NOT NULL DEFAULT TRUE,
    prohibit_deletion BOOLEAN NOT NULL DEFAULT TRUE,
    require_linear_history BOOLEAN NOT NULL DEFAULT TRUE,
    allow_administrator_bypass BOOLEAN NOT NULL DEFAULT FALSE,
    enabled BOOLEAN NOT NULL DEFAULT TRUE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (required_approvals >= 0)
);

CREATE TABLE required_status_checks (
    policy_id BIGINT NOT NULL
        REFERENCES branch_protection_policies(policy_id) ON DELETE CASCADE,
    check_name VARCHAR(100) NOT NULL,
    PRIMARY KEY(policy_id, check_name)
);

-- ------------------------------------------------------------
-- AUDIT LOG
-- ------------------------------------------------------------

CREATE TABLE audit_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    actor_id BIGINT REFERENCES users(user_id),
    entity_type VARCHAR(50) NOT NULL,
    entity_id BIGINT NOT NULL,
    action VARCHAR(100) NOT NULL,
    details JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX audit_entity_time_idx
ON audit_events(entity_type, entity_id, created_at DESC);

CREATE INDEX audit_recent_idx
ON audit_events(created_at DESC);

-- ------------------------------------------------------------
-- INTEGRITY TRIGGERS
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_change_relationship()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    source_repository BIGINT;
    target_repository BIGINT;
BEGIN
    SELECT repository_id
    INTO source_repository
    FROM branches
    WHERE branch_id = NEW.source_branch_id
      AND deleted_at IS NULL;

    SELECT repository_id
    INTO target_repository
    FROM branches
    WHERE branch_id = NEW.target_branch_id
      AND deleted_at IS NULL;

    IF source_repository IS NULL OR target_repository IS NULL THEN
        RAISE EXCEPTION 'Source or target branch is unavailable';
    END IF;

    IF source_repository <> NEW.repository_id
       OR target_repository <> NEW.repository_id THEN
        RAISE EXCEPTION 'Branches must belong to the same repository';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER change_relationship_trigger
BEFORE INSERT OR UPDATE OF
    repository_id, source_branch_id, target_branch_id
ON change_requests
FOR EACH ROW
EXECUTE FUNCTION validate_change_relationship();


CREATE OR REPLACE FUNCTION validate_review_submission()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    author BIGINT;
    current_state change_state;
    is_draft BOOLEAN;
    current_commit VARCHAR(128);
    reviewer_role user_role;
    reviewer_active BOOLEAN;
    assigned BOOLEAN;
BEGIN
    SELECT author_id, state, is_draft, current_commit_id
    INTO author, current_state, is_draft, current_commit
    FROM change_requests
    WHERE change_id = NEW.change_id
    FOR UPDATE;

    SELECT role, active
    INTO reviewer_role, reviewer_active
    FROM users
    WHERE user_id = NEW.reviewer_id;

    IF NOT reviewer_active OR reviewer_role NOT IN (
        'reviewer', 'maintainer', 'administrator'
    ) THEN
        RAISE EXCEPTION 'Reviewer is not eligible';
    END IF;

    IF author = NEW.reviewer_id THEN
        RAISE EXCEPTION 'Self-review is prohibited';
    END IF;

    IF is_draft OR current_state IN ('merged', 'closed') THEN
        RAISE EXCEPTION 'Change is not reviewable';
    END IF;

    IF current_commit IS DISTINCT FROM NEW.commit_id THEN
        RAISE EXCEPTION 'Review must reference current commit';
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM reviewer_assignments
        WHERE change_id = NEW.change_id
    ) INTO assigned;

    IF assigned AND NOT EXISTS (
        SELECT 1
        FROM reviewer_assignments
        WHERE change_id = NEW.change_id
          AND reviewer_id = NEW.reviewer_id
    ) THEN
        RAISE EXCEPTION 'Reviewer has not been assigned';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER review_submission_trigger
BEFORE INSERT ON reviews
FOR EACH ROW
EXECUTE FUNCTION validate_review_submission();


CREATE OR REPLACE FUNCTION validate_comment_resolution()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    resolver_role user_role;
    resolver_active BOOLEAN;
BEGIN
    IF NEW.resolved AND NOT OLD.resolved THEN
        IF NEW.resolved_by IS NULL THEN
            RAISE EXCEPTION 'Resolver identity is required';
        END IF;

        SELECT role, active
        INTO resolver_role, resolver_active
        FROM users
        WHERE user_id = NEW.resolved_by;

        IF NOT resolver_active OR resolver_role NOT IN (
            'reviewer', 'maintainer', 'administrator'
        ) THEN
            RAISE EXCEPTION 'Resolver is not authorized';
        END IF;

        NEW.resolved_at := NOW();
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER comment_resolution_trigger
BEFORE UPDATE OF resolved ON review_comments
FOR EACH ROW
EXECUTE FUNCTION validate_comment_resolution();


CREATE OR REPLACE FUNCTION prevent_invalid_issue_resolution()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    linked_state change_state;
BEGIN
    IF NEW.state IN ('resolved', 'closed')
       AND NEW.linked_change_id IS NOT NULL THEN

        SELECT state
        INTO linked_state
        FROM change_requests
        WHERE change_id = NEW.linked_change_id;

        IF linked_state <> 'merged' THEN
            RAISE EXCEPTION 'Linked change must be merged first';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER issue_resolution_trigger
BEFORE INSERT OR UPDATE OF state, linked_change_id
ON issues
FOR EACH ROW
EXECUTE FUNCTION prevent_invalid_issue_resolution();


CREATE OR REPLACE FUNCTION record_change_update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := NOW();
    NEW.version := OLD.version + 1;
    RETURN NEW;
END;
$$;

CREATE TRIGGER change_update_trigger
BEFORE UPDATE ON change_requests
FOR EACH ROW
EXECUTE FUNCTION record_change_update();

-- ------------------------------------------------------------
-- MERGE ELIGIBILITY FUNCTION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION evaluate_merge_eligibility(
    p_change_id BIGINT
)
RETURNS TABLE (
    eligible BOOLEAN,
    failure_reason TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    change_record change_requests%ROWTYPE;
    policy_record branch_protection_policies%ROWTYPE;
    approval_count INTEGER;
    maintainer_approved BOOLEAN;
    unresolved_count INTEGER;
    missing_checks TEXT;
    active_change_requests INTEGER;
BEGIN
    SELECT *
    INTO change_record
    FROM change_requests
    WHERE change_id = p_change_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change request % not found', p_change_id;
    END IF;

    SELECT bp.*
    INTO policy_record
    FROM branch_protection_policies bp
    JOIN branches b ON b.branch_id = bp.branch_id
    WHERE b.branch_id = change_record.target_branch_id
      AND bp.enabled = TRUE;

    IF NOT FOUND THEN
        eligible := TRUE;
        failure_reason := NULL;
        RETURN NEXT;
        RETURN;
    END IF;

    IF change_record.is_draft THEN
        eligible := FALSE;
        failure_reason := 'Draft changes cannot be merged';
        RETURN NEXT;
    END IF;

    IF change_record.state IN ('merged', 'closed') THEN
        eligible := FALSE;
        failure_reason := 'Change is terminal';
        RETURN NEXT;
    END IF;

    IF change_record.current_commit_id IS NULL THEN
        eligible := FALSE;
        failure_reason := 'Current commit is missing';
        RETURN NEXT;
        RETURN;
    END IF;

    SELECT COUNT(DISTINCT r.reviewer_id)
    INTO approval_count
    FROM reviews r
    JOIN users u ON u.user_id = r.reviewer_id
    WHERE r.change_id = p_change_id
      AND r.commit_id = change_record.current_commit_id
      AND r.decision = 'approve'
      AND r.dismissed = FALSE
      AND u.active = TRUE
      AND u.role IN ('reviewer', 'maintainer', 'administrator');

    IF policy_record.require_reviews
       AND approval_count < policy_record.required_approvals THEN
        eligible := FALSE;
        failure_reason := 'Insufficient current approvals';
        RETURN NEXT;
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM reviews r
        JOIN users u ON u.user_id = r.reviewer_id
        WHERE r.change_id = p_change_id
          AND r.commit_id = change_record.current_commit_id
          AND r.decision = 'approve'
          AND r.dismissed = FALSE
          AND u.active = TRUE
          AND u.role IN ('maintainer', 'administrator')
    ) INTO maintainer_approved;

    IF policy_record.require_maintainer_approval
       AND NOT maintainer_approved THEN
        eligible := FALSE;
        failure_reason := 'Maintainer approval required';
        RETURN NEXT;
    END IF;

    SELECT COUNT(*)
    INTO active_change_requests
    FROM reviews r
    WHERE r.change_id = p_change_id
      AND r.commit_id = change_record.current_commit_id
      AND r.decision = 'request_changes'
      AND r.dismissed = FALSE;

    IF active_change_requests > 0 THEN
        eligible := FALSE;
        failure_reason := 'Active change request exists';
        RETURN NEXT;
    END IF;

    SELECT COUNT(*)
    INTO unresolved_count
    FROM review_comments rc
    JOIN reviews r ON r.review_id = rc.review_id
    WHERE r.change_id = p_change_id
      AND rc.resolved = FALSE;

    IF policy_record.require_resolved_discussions
       AND unresolved_count > 0 THEN
        eligible := FALSE;
        failure_reason := 'Unresolved review discussions';
        RETURN NEXT;
    END IF;

    SELECT STRING_AGG(required.check_name, ', ')
    INTO missing_checks
    FROM required_status_checks required
    LEFT JOIN status_checks actual
      ON actual.check_name = required.check_name
     AND actual.change_id = p_change_id
     AND actual.commit_id = change_record.current_commit_id
     AND actual.state = 'passed'
    WHERE required.policy_id = policy_record.policy_id
      AND actual.check_id IS NULL;

    IF missing_checks IS NOT NULL THEN
        eligible := FALSE;
        failure_reason := 'Required checks missing or failed: '
                          || missing_checks;
        RETURN NEXT;
    END IF;

    eligible := TRUE;
    failure_reason := NULL;
    RETURN NEXT;
END;
$$;

-- ------------------------------------------------------------
-- SAFE MERGE PROCEDURE
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE merge_change_request(
    p_change_id BIGINT,
    p_actor_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    actor_role user_role;
    current_state change_state;
    check_result RECORD;
BEGIN
    SELECT role
    INTO actor_role
    FROM users
    WHERE user_id = p_actor_id
      AND active = TRUE;

    IF actor_role NOT IN ('maintainer', 'administrator') THEN
        RAISE EXCEPTION 'Merge permission denied';
    END IF;

    SELECT state
    INTO current_state
    FROM change_requests
    WHERE change_id = p_change_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Change not found';
    END IF;

    FOR check_result IN
        SELECT * FROM evaluate_merge_eligibility(p_change_id)
    LOOP
        IF NOT check_result.eligible THEN
            RAISE EXCEPTION 'Merge blocked: %',
                check_result.failure_reason;
        END IF;
    END LOOP;

    UPDATE change_requests
    SET state = 'merged',
        merged_at = NOW(),
        is_draft = FALSE
    WHERE change_id = p_change_id;

    INSERT INTO audit_events (
        actor_id, entity_type, entity_id, action
    )
    VALUES (
        p_actor_id, 'change', p_change_id, 'merged'
    );
END;
$$;

-- ------------------------------------------------------------
-- REVIEW REPORTING VIEW
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW change_review_summary AS
SELECT
    cr.change_id,
    cr.title,
    cr.state,
    cr.is_draft,
    cr.author_id,
    cr.target_branch_id,
    cr.current_commit_id,

    COUNT(DISTINCT CASE
        WHEN r.decision = 'approve'
         AND r.dismissed = FALSE
         AND r.commit_id = cr.current_commit_id
         AND u.active = TRUE
        THEN r.reviewer_id
    END) AS current_approvals,

    COUNT(DISTINCT CASE
        WHEN r.decision = 'request_changes'
         AND r.dismissed = FALSE
         AND r.commit_id = cr.current_commit_id
        THEN r.review_id
    END) AS active_change_requests,

    COUNT(DISTINCT CASE
        WHEN rc.resolved = FALSE THEN rc.comment_id
    END) AS unresolved_comments,

    COUNT(DISTINCT CASE
        WHEN sc.state = 'passed'
         AND sc.commit_id = cr.current_commit_id
        THEN sc.check_id
    END) AS passed_current_checks

FROM change_requests cr

LEFT JOIN reviews r
    ON r.change_id = cr.change_id

LEFT JOIN users u
    ON u.user_id = r.reviewer_id

LEFT JOIN review_comments rc
    ON rc.review_id = r.review_id

LEFT JOIN status_checks sc
    ON sc.change_id = cr.change_id

GROUP BY cr.change_id;

-- ------------------------------------------------------------
-- SAMPLE DATA
-- ------------------------------------------------------------

INSERT INTO users (
    username, display_name, role
)
VALUES
    ('alice', 'Alice Contributor', 'contributor'),
    ('bob', 'Bob Reviewer', 'reviewer'),
    ('carol', 'Carol Reviewer', 'reviewer'),
    ('dave', 'Dave Maintainer', 'maintainer'),
    ('admin', 'Repository Administrator', 'administrator');

INSERT INTO repositories (
    repository_name, owner_id, default_branch
)
SELECT 'secure-platform', user_id, 'main'
FROM users
WHERE username = 'dave';

INSERT INTO branches (
    repository_id, branch_name, protected
)
SELECT repository_id, 'main', TRUE
FROM repositories
WHERE repository_name = 'secure-platform';

INSERT INTO branches (
    repository_id, branch_name, protected
)
SELECT repository_id, 'feature/audit', FALSE
FROM repositories
WHERE repository_name = 'secure-platform';

INSERT INTO commits (
    commit_id, repository_id, branch_id, author_id, message
)
SELECT
    'commit-001',
    r.repository_id,
    b.branch_id,
    u.user_id,
    'Introduce audit event model'
FROM repositories r
JOIN branches b
    ON b.repository_id = r.repository_id
   AND b.branch_name = 'feature/audit'
JOIN users u ON u.username = 'alice';

INSERT INTO commits (
    commit_id, repository_id, branch_id, author_id, message,
    parent_commit_id
)
SELECT
    'commit-002',
    r.repository_id,
    b.branch_id,
    u.user_id,
    'Add audit payload validation',
    'commit-001'
FROM repositories r
JOIN branches b
    ON b.repository_id = r.repository_id
   AND b.branch_name = 'feature/audit'
JOIN users u ON u.username = 'alice';

UPDATE branches
SET head_commit_id = 'commit-002'
WHERE branch_name = 'feature/audit';

INSERT INTO change_requests (
    repository_id,
    author_id,
    source_branch_id,
    target_branch_id,
    title,
    description,
    state,
    is_draft,
    current_commit_id
)
SELECT
    r.repository_id,
    author.user_id,
    source.branch_id,
    target.branch_id,
    'Introduce security audit logging',
    'Add structured audit events and input validation.',
    'under_review',
    FALSE,
    'commit-002'
FROM repositories r
JOIN users author ON author.username = 'alice'
JOIN branches source
    ON source.repository_id = r.repository_id
   AND source.branch_name = 'feature/audit'
JOIN branches target
    ON target.repository_id = r.repository_id
   AND target.branch_name = 'main';

INSERT INTO change_commits (
    change_id, commit_id, sequence_number
)
SELECT change_id, 'commit-001', 1
FROM change_requests
WHERE title = 'Introduce security audit logging';

INSERT INTO change_commits (
    change_id, commit_id, sequence_number
)
SELECT change_id, 'commit-002', 2
FROM change_requests
WHERE title = 'Introduce security audit logging';

INSERT INTO reviewer_assignments (
    change_id, reviewer_id, assigned_by
)
SELECT cr.change_id, reviewer.user_id, maintainer.user_id
FROM change_requests cr
CROSS JOIN users reviewer
CROSS JOIN users maintainer
WHERE reviewer.username IN ('bob', 'carol')
  AND maintainer.username = 'dave';

INSERT INTO branch_protection_policies (
    branch_id,
    required_approvals,
    require_maintainer_approval,
    require_resolved_discussions
)
SELECT branch_id, 2, TRUE, TRUE
FROM branches
WHERE branch_name = 'main';

INSERT INTO required_status_checks (
    policy_id, check_name
)
SELECT policy_id, check_name
FROM branch_protection_policies
CROSS JOIN (
    VALUES ('tests'), ('security'), ('lint')
) AS required(check_name);

INSERT INTO reviews (
    change_id, reviewer_id, decision, commit_id
)
SELECT
    cr.change_id,
    u.user_id,
    'approve',
    'commit-002'
FROM change_requests cr
JOIN users u ON u.username = 'bob';

INSERT INTO reviews (
    change_id, reviewer_id, decision, commit_id
)
SELECT
    cr.change_id,
    u.user_id,
    'approve',
    'commit-002'
FROM change_requests cr
JOIN users u ON u.username = 'dave';

INSERT INTO review_comments (
    review_id, author_id, file_path, line_number, body
)
SELECT
    r.review_id,
    u.user_id,
    'src/audit.py',
    42,
    'Confirm that authentication tokens are excluded.'
FROM reviews r
JOIN users u ON u.username = 'bob'
WHERE r.decision = 'approve'
LIMIT 1;

-- Resolve the sample discussion.
UPDATE review_comments
SET resolved = TRUE,
    resolved_by = (
        SELECT user_id FROM users WHERE username = 'dave'
    )
WHERE file_path = 'src/audit.py';

INSERT INTO status_checks (
    change_id, check_name, commit_id, state, details
)
SELECT
    cr.change_id,
    required.check_name,
    'commit-002',
    'passed',
    'Validation completed successfully'
FROM change_requests cr
CROSS JOIN (
    VALUES ('tests'), ('security'), ('lint')
) AS required(check_name);

INSERT INTO issues (
    repository_id,
    reporter_id,
    title,
    description,
    severity,
    state
)
SELECT
    r.repository_id,
    u.user_id,
    'Missing audit correlation identifier',
    'Some audit records lack request correlation identifiers.',
    'high',
    'open'
FROM repositories r
JOIN users u ON u.username = 'alice';

-- ------------------------------------------------------------
-- ELIGIBILITY QUERIES
-- ------------------------------------------------------------

-- Inspect all changes and their review status.
SELECT *
FROM change_review_summary
ORDER BY change_id;

-- Evaluate the sample change.
SELECT
    cr.change_id,
    cr.title,
    eligibility.eligible,
    eligibility.failure_reason
FROM change_requests cr
CROSS JOIN LATERAL
    evaluate_merge_eligibility(cr.change_id) eligibility;

-- Retrieve outstanding review discussions.
SELECT
    cr.change_id,
    cr.title,
    rc.comment_id,
    rc.file_path,
    rc.line_number,
    rc.body
FROM review_comments rc
JOIN reviews r ON r.review_id = rc.review_id
JOIN change_requests cr ON cr.change_id = r.change_id
WHERE rc.resolved = FALSE
ORDER BY rc.created_at;

-- Find issues grouped by severity and workflow state.
SELECT
    severity,
    state,
    COUNT(*) AS issue_count
FROM issues
GROUP BY severity, state
ORDER BY severity, state;

-- Identify current approvals per change.
SELECT
    cr.change_id,
    cr.title,
    COUNT(DISTINCT r.reviewer_id) AS approvals
FROM change_requests cr
LEFT JOIN reviews r
    ON r.change_id = cr.change_id
   AND r.commit_id = cr.current_commit_id
   AND r.decision = 'approve'
   AND r.dismissed = FALSE
GROUP BY cr.change_id, cr.title;

-- Identify required checks that have not passed.
SELECT
    cr.change_id,
    cr.title,
    required.check_name
FROM change_requests cr
JOIN branch_protection_policies bp
    ON bp.branch_id = cr.target_branch_id
JOIN required_status_checks required
    ON required.policy_id = bp.policy_id
LEFT JOIN status_checks actual
    ON actual.change_id = cr.change_id
   AND actual.check_name = required.check_name
   AND actual.commit_id = cr.current_commit_id
   AND actual.state = 'passed'
WHERE actual.check_id IS NULL;

-- ------------------------------------------------------------
-- WORKFLOW PROCESSING
-- ------------------------------------------------------------

-- Link the sample issue to the sample change.
UPDATE issues
SET linked_change_id = (
    SELECT change_id
    FROM change_requests
    WHERE title = 'Introduce security audit logging'
    LIMIT 1
)
WHERE title = 'Missing audit correlation identifier';

-- ------------------------------------------------------------
-- TRANSACTIONAL MERGE
-- ------------------------------------------------------------

-- The procedure locks the change and checks governance rules.
-- The entire merge operation is atomic.
DO $$
DECLARE
    target_change BIGINT;
    maintainer BIGINT;
BEGIN
    SELECT change_id
    INTO target_change
    FROM change_requests
    WHERE title = 'Introduce security audit logging';

    SELECT user_id
    INTO maintainer
    FROM users
    WHERE username = 'dave';

    CALL merge_change_request(target_change, maintainer);
END;
$$;

-- Resolve the issue after its linked change has merged.
UPDATE issues
SET state = 'resolved',
    resolution = 'Correlation identifier support was merged.',
    resolved_at = NOW()
WHERE title = 'Missing audit correlation identifier';

-- ------------------------------------------------------------
-- GOVERNANCE REPORT
-- ------------------------------------------------------------

SELECT
    state,
    COUNT(*) AS total_changes
FROM change_requests
GROUP BY state
ORDER BY state;

SELECT
    state,
    severity,
    COUNT(*) AS total_issues
FROM issues
GROUP BY state, severity
ORDER BY severity, state;

SELECT
    entity_type,
    action,
    COUNT(*) AS event_count
FROM audit_events
GROUP BY entity_type, action
ORDER BY entity_type, action;

SELECT
    event_id,
    entity_type,
    entity_id,
    action,
    created_at
FROM audit_events
ORDER BY created_at DESC
LIMIT 50;

COMMIT;
