/*
 * INTRODUCTION TO AGILE PROJECT MANAGEMENT
 *
 * PostgreSQL 15+
 *
 * Relational Agile and Scrum project management system.
 *
 * Models:
 * - Organizations and project teams
 * - Projects and team membership
 * - Product backlogs
 * - User stories
 * - Acceptance criteria
 * - Sprint planning and capacity
 * - Sprint execution
 * - Daily Scrum
 * - Definition of Done
 * - Sprint reviews
 * - Sprint retrospectives
 * - Velocity reporting
 * - Burndown information
 * - Event history
 *
 * Run using psql against a database where the executing
 * database role has schema creation privileges.
 */

BEGIN;

CREATE SCHEMA IF NOT EXISTS agile;

SET search_path TO agile, public;


-- ============================================================
-- ENUMERATED TYPES
-- ============================================================

CREATE TYPE member_role AS ENUM (
    'PRODUCT_OWNER',
    'SCRUM_MASTER',
    'DEVELOPER',
    'TESTER',
    'STAKEHOLDER'
);

CREATE TYPE priority_level AS ENUM (
    'CRITICAL',
    'HIGH',
    'MEDIUM',
    'LOW'
);

CREATE TYPE story_status AS ENUM (
    'BACKLOG',
    'READY',
    'IN_PROGRESS',
    'REVIEW',
    'DONE'
);

CREATE TYPE sprint_status AS ENUM (
    'PLANNED',
    'ACTIVE',
    'COMPLETED',
    'CANCELLED'
);


-- ============================================================
-- ORGANIZATIONAL STRUCTURE
-- ============================================================

CREATE TABLE team_members (
    member_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name VARCHAR(120) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    role member_role NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_member_name
        CHECK (length(trim(full_name)) > 0)
);


CREATE TABLE projects (
    project_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_name VARCHAR(200) NOT NULL UNIQUE,
    description TEXT NOT NULL,
    product_owner_id BIGINT NOT NULL
        REFERENCES team_members(member_id),
    scrum_master_id BIGINT NOT NULL
        REFERENCES team_members(member_id),
    start_date DATE NOT NULL DEFAULT CURRENT_DATE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_project_name
        CHECK (length(trim(project_name)) > 0),

    CONSTRAINT valid_project_description
        CHECK (length(trim(description)) > 0)
);


CREATE TABLE project_members (
    project_id BIGINT NOT NULL
        REFERENCES projects(project_id) ON DELETE CASCADE,
    member_id BIGINT NOT NULL
        REFERENCES team_members(member_id),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (project_id, member_id)
);


-- ============================================================
-- PRODUCT BACKLOG
-- ============================================================

CREATE TABLE user_stories (
    story_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL
        REFERENCES projects(project_id),
    title VARCHAR(250) NOT NULL,
    description TEXT NOT NULL,
    priority priority_level NOT NULL DEFAULT 'MEDIUM',
    business_value INTEGER NOT NULL,
    story_points INTEGER NOT NULL,
    status story_status NOT NULL DEFAULT 'BACKLOG',
    assignee_id BIGINT
        REFERENCES team_members(member_id),
    created_by BIGINT NOT NULL
        REFERENCES team_members(member_id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,

    CONSTRAINT valid_story_title
        CHECK (length(trim(title)) > 0),

    CONSTRAINT valid_story_description
        CHECK (length(trim(description)) > 0),

    CONSTRAINT valid_story_points
        CHECK (story_points BETWEEN 1 AND 100),

    CONSTRAINT valid_business_value
        CHECK (business_value BETWEEN 1 AND 100),

    CONSTRAINT valid_completion_timestamp
        CHECK (
            (status = 'DONE' AND completed_at IS NOT NULL)
            OR
            (status <> 'DONE' AND completed_at IS NULL)
        )
);


CREATE TABLE acceptance_criteria (
    criterion_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    story_id BIGINT NOT NULL
        REFERENCES user_stories(story_id) ON DELETE CASCADE,
    criterion_text TEXT NOT NULL,
    verified BOOLEAN NOT NULL DEFAULT FALSE,
    verified_by BIGINT
        REFERENCES team_members(member_id),
    verified_at TIMESTAMPTZ,

    CONSTRAINT valid_criterion_text
        CHECK (length(trim(criterion_text)) > 0),

    CONSTRAINT valid_verification_metadata
        CHECK (
            (verified = TRUE AND verified_by IS NOT NULL
                AND verified_at IS NOT NULL)
            OR
            (verified = FALSE AND verified_by IS NULL
                AND verified_at IS NULL)
        ),

    UNIQUE (story_id, criterion_text)
);


-- ============================================================
-- SPRINT MANAGEMENT
-- ============================================================

CREATE TABLE sprints (
    sprint_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL
        REFERENCES projects(project_id),
    sprint_name VARCHAR(150) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    capacity_points INTEGER NOT NULL,
    status sprint_status NOT NULL DEFAULT 'PLANNED',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_sprint_name
        CHECK (length(trim(sprint_name)) > 0),

    CONSTRAINT valid_sprint_dates
        CHECK (end_date > start_date),

    CONSTRAINT valid_sprint_capacity
        CHECK (capacity_points > 0),

    UNIQUE (project_id, sprint_name)
);


CREATE TABLE sprint_stories (
    sprint_id BIGINT NOT NULL
        REFERENCES sprints(sprint_id) ON DELETE CASCADE,
    story_id BIGINT NOT NULL
        REFERENCES user_stories(story_id),
    committed_points INTEGER NOT NULL,
    added_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (sprint_id, story_id),

    CHECK (committed_points BETWEEN 1 AND 100)
);


CREATE TABLE daily_scrum (
    daily_scrum_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sprint_id BIGINT NOT NULL
        REFERENCES sprints(sprint_id) ON DELETE CASCADE,
    meeting_date DATE NOT NULL,
    remaining_points INTEGER NOT NULL,
    blockers TEXT,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_remaining_points
        CHECK (remaining_points >= 0),

    UNIQUE (sprint_id, meeting_date)
);


-- ============================================================
-- SPRINT REVIEW AND RETROSPECTIVE
-- ============================================================

CREATE TABLE sprint_reviews (
    review_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sprint_id BIGINT NOT NULL
        REFERENCES sprints(sprint_id),
    reviewer_id BIGINT NOT NULL
        REFERENCES team_members(member_id),
    feedback TEXT NOT NULL,
    accepted BOOLEAN NOT NULL,
    reviewed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (length(trim(feedback)) > 0)
);


CREATE TABLE retrospective_actions (
    action_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sprint_id BIGINT NOT NULL
        REFERENCES sprints(sprint_id),
    observation_type VARCHAR(20) NOT NULL,
    observation TEXT NOT NULL,
    action_description TEXT NOT NULL,
    assigned_to BIGINT
        REFERENCES team_members(member_id),
    completed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (
        observation_type IN (
            'WENT_WELL',
            'IMPROVEMENT'
        )
    ),

    CHECK (length(trim(observation)) > 0),
    CHECK (length(trim(action_description)) > 0)
);


-- ============================================================
-- AUDIT EVENTS
-- ============================================================

CREATE TABLE agile_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL
        REFERENCES projects(project_id),
    entity_type VARCHAR(30) NOT NULL,
    entity_id BIGINT NOT NULL,
    event_type VARCHAR(50) NOT NULL,
    description TEXT NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (length(trim(event_type)) > 0)
);


-- ============================================================
-- INDEXES
-- ============================================================

CREATE INDEX idx_stories_project_status
    ON user_stories(project_id, status);

CREATE INDEX idx_stories_priority_value
    ON user_stories(project_id, priority, business_value DESC);

CREATE INDEX idx_stories_assignee
    ON user_stories(assignee_id)
    WHERE assignee_id IS NOT NULL;

CREATE INDEX idx_sprints_project_status
    ON sprints(project_id, status);

CREATE INDEX idx_sprints_dates
    ON sprints(start_date, end_date);

CREATE INDEX idx_sprint_stories_story
    ON sprint_stories(story_id);

CREATE INDEX idx_events_project_time
    ON agile_events(project_id, occurred_at DESC);

CREATE INDEX idx_retrospective_open_actions
    ON retrospective_actions(sprint_id)
    WHERE completed = FALSE;


-- ============================================================
-- AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE FUNCTION log_story_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO agile_events (
            project_id,
            entity_type,
            entity_id,
            event_type,
            description
        )
        VALUES (
            NEW.project_id,
            'USER_STORY',
            NEW.story_id,
            'STORY_CREATED',
            NEW.title
        );

        RETURN NEW;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF OLD.status IS DISTINCT FROM NEW.status THEN
            INSERT INTO agile_events (
                project_id,
                entity_type,
                entity_id,
                event_type,
                description
            )
            VALUES (
                NEW.project_id,
                'USER_STORY',
                NEW.story_id,
                'STATUS_CHANGED',
                OLD.status::TEXT || ' -> ' || NEW.status::TEXT
            );
        END IF;

        RETURN NEW;
    END IF;

    RETURN NULL;
END;
$$;


CREATE TRIGGER trg_story_audit
AFTER INSERT OR UPDATE OF status
ON user_stories
FOR EACH ROW
EXECUTE FUNCTION log_story_change();


-- ============================================================
-- STORY STATE VALIDATION
-- ============================================================

CREATE OR REPLACE FUNCTION validate_story_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status = NEW.status THEN
        RETURN NEW;
    END IF;

    IF NOT (
        (OLD.status = 'BACKLOG' AND NEW.status = 'READY')
        OR
        (OLD.status = 'READY' AND NEW.status = 'IN_PROGRESS')
        OR
        (OLD.status = 'IN_PROGRESS' AND NEW.status = 'REVIEW')
        OR
        (OLD.status = 'REVIEW' AND NEW.status IN ('DONE', 'IN_PROGRESS'))
    ) THEN
        RAISE EXCEPTION
            'Invalid story transition: % -> %',
            OLD.status,
            NEW.status;
    END IF;

    IF NEW.status = 'DONE' THEN
        IF NOT EXISTS (
            SELECT 1
            FROM acceptance_criteria ac
            WHERE ac.story_id = NEW.story_id
        ) THEN
            RAISE EXCEPTION
                'Cannot complete a story without acceptance criteria.';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM acceptance_criteria ac
            WHERE ac.story_id = NEW.story_id
              AND ac.verified = FALSE
        ) THEN
            RAISE EXCEPTION
                'All acceptance criteria must be verified.';
        END IF;

        NEW.completed_at := NOW();
    ELSE
        NEW.completed_at := NULL;
    END IF;

    RETURN NEW;
END;
$$;


CREATE TRIGGER trg_validate_story_transition
BEFORE UPDATE OF status
ON user_stories
FOR EACH ROW
EXECUTE FUNCTION validate_story_transition();


-- ============================================================
-- CRITERION VERIFICATION
-- ============================================================

CREATE OR REPLACE FUNCTION verify_acceptance_criterion(
    p_criterion_id BIGINT,
    p_member_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_project_id BIGINT;
BEGIN
    SELECT us.project_id
    INTO v_project_id
    FROM acceptance_criteria ac
    JOIN user_stories us
        ON us.story_id = ac.story_id
    WHERE ac.criterion_id = p_criterion_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Acceptance criterion does not exist.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM project_members pm
        JOIN team_members tm
            ON tm.member_id = pm.member_id
        WHERE pm.project_id = v_project_id
          AND pm.member_id = p_member_id
          AND tm.active = TRUE
    ) THEN
        RAISE EXCEPTION
            'Verifier must be an active project member.';
    END IF;

    UPDATE acceptance_criteria
    SET verified = TRUE,
        verified_by = p_member_id,
        verified_at = NOW()
    WHERE criterion_id = p_criterion_id
      AND verified = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Criterion is already verified or unavailable.';
    END IF;
END;
$$;


-- ============================================================
-- SPRINT PLANNING PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE plan_sprint(
    p_sprint_id BIGINT,
    p_story_ids BIGINT[]
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_project_id BIGINT;
    v_capacity INTEGER;
    v_status sprint_status;
    v_total INTEGER;
    v_count INTEGER;
    v_unique_count INTEGER;
BEGIN
    SELECT project_id, capacity_points, status
    INTO v_project_id, v_capacity, v_status
    FROM sprints
    WHERE sprint_id = p_sprint_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sprint does not exist.';
    END IF;

    IF v_status <> 'PLANNED' THEN
        RAISE EXCEPTION 'Only planned sprints can be modified.';
    END IF;

    IF p_story_ids IS NULL OR cardinality(p_story_ids) = 0 THEN
        RAISE EXCEPTION 'Sprint must contain at least one story.';
    END IF;

    SELECT COUNT(*), COUNT(DISTINCT id)
    INTO v_count, v_unique_count
    FROM unnest(p_story_ids) AS ids(id);

    IF v_count <> v_unique_count THEN
        RAISE EXCEPTION 'Duplicate story identifiers are not allowed.';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM user_stories us
        WHERE us.story_id = ANY(p_story_ids)
          AND us.project_id = v_project_id
          AND us.status = 'READY'
    ) <> v_count THEN
        RAISE EXCEPTION
            'Every story must belong to the project and be READY.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM sprint_stories ss
        JOIN sprints existing
            ON existing.sprint_id = ss.sprint_id
        WHERE ss.story_id = ANY(p_story_ids)
          AND existing.status IN ('PLANNED', 'ACTIVE')
    ) THEN
        RAISE EXCEPTION 'One or more stories are already allocated.';
    END IF;

    SELECT COALESCE(SUM(story_points), 0)
    INTO v_total
    FROM user_stories
    WHERE story_id = ANY(p_story_ids);

    IF v_total > v_capacity THEN
        RAISE EXCEPTION
            'Commitment % exceeds capacity %.',
            v_total,
            v_capacity;
    END IF;

    INSERT INTO sprint_stories (
        sprint_id,
        story_id,
        committed_points
    )
    SELECT
        p_sprint_id,
        story_id,
        story_points
    FROM user_stories
    WHERE story_id = ANY(p_story_ids);

END;
$$;


-- ============================================================
-- SPRINT START PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE start_sprint(
    p_sprint_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_project_id BIGINT;
    v_status sprint_status;
    v_start DATE;
    v_end DATE;
    v_story_count INTEGER;
BEGIN
    SELECT project_id, status, start_date, end_date
    INTO v_project_id, v_status, v_start, v_end
    FROM sprints
    WHERE sprint_id = p_sprint_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sprint does not exist.';
    END IF;

    IF v_status <> 'PLANNED' THEN
        RAISE EXCEPTION 'Sprint must be PLANNED.';
    END IF;

    IF CURRENT_DATE NOT BETWEEN v_start AND v_end THEN
        RAISE EXCEPTION 'Current date is outside sprint dates.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM sprints
        WHERE project_id = v_project_id
          AND status = 'ACTIVE'
          AND sprint_id <> p_sprint_id
    ) THEN
        RAISE EXCEPTION 'Another sprint is active.';
    END IF;

    SELECT COUNT(*)
    INTO v_story_count
    FROM sprint_stories
    WHERE sprint_id = p_sprint_id;

    IF v_story_count = 0 THEN
        RAISE EXCEPTION 'Cannot start an empty sprint.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM sprint_stories ss
        JOIN user_stories us
            ON us.story_id = ss.story_id
        WHERE ss.sprint_id = p_sprint_id
          AND us.status <> 'READY'
    ) THEN
        RAISE EXCEPTION 'Sprint contains stories that are not READY.';
    END IF;

    UPDATE user_stories
    SET status = 'IN_PROGRESS'
    WHERE story_id IN (
        SELECT story_id
        FROM sprint_stories
        WHERE sprint_id = p_sprint_id
    );

    UPDATE sprints
    SET status = 'ACTIVE'
    WHERE sprint_id = p_sprint_id;
END;
$$;


-- ============================================================
-- SPRINT COMPLETION PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE complete_sprint(
    p_sprint_id BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE sprints
    SET status = 'COMPLETED'
    WHERE sprint_id = p_sprint_id
      AND status = 'ACTIVE';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Only active sprints can be completed.';
    END IF;
END;
$$;


-- ============================================================
-- DAILY SCRUM VALIDATION
-- ============================================================

CREATE OR REPLACE FUNCTION validate_daily_scrum()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_capacity INTEGER;
    v_status sprint_status;
    v_unfinished INTEGER;
BEGIN
    SELECT s.capacity_points, s.status
    INTO v_capacity, v_status
    FROM sprints s
    WHERE s.sprint_id = NEW.sprint_id;

    IF NOT FOUND OR v_status <> 'ACTIVE' THEN
        RAISE EXCEPTION
            'Daily Scrum requires an active sprint.';
    END IF;

    SELECT COALESCE(SUM(us.story_points), 0)
    INTO v_unfinished
    FROM sprint_stories ss
    JOIN user_stories us
        ON us.story_id = ss.story_id
    WHERE ss.sprint_id = NEW.sprint_id
      AND us.status <> 'DONE';

    IF NEW.remaining_points > v_capacity
       OR NEW.remaining_points > v_unfinished THEN
        RAISE EXCEPTION
            'Remaining points exceed valid unfinished work.';
    END IF;

    RETURN NEW;
END;
$$;


CREATE TRIGGER trg_daily_scrum_validation
BEFORE INSERT OR UPDATE
ON daily_scrum
FOR EACH ROW
EXECUTE FUNCTION validate_daily_scrum();


-- ============================================================
-- VIEWS
-- ============================================================

CREATE OR REPLACE VIEW prioritized_product_backlog AS
SELECT
    p.project_name,
    us.story_id,
    us.title,
    us.priority,
    us.business_value,
    us.story_points,
    us.status,
    tm.full_name AS assignee
FROM user_stories us
JOIN projects p
    ON p.project_id = us.project_id
LEFT JOIN team_members tm
    ON tm.member_id = us.assignee_id
ORDER BY
    us.project_id,
    us.priority,
    us.business_value DESC;


CREATE OR REPLACE VIEW sprint_velocity_report AS
SELECT
    s.sprint_id,
    s.sprint_name,
    s.project_id,
    COUNT(ss.story_id) AS story_count,
    COALESCE(SUM(ss.committed_points), 0) AS committed_points,
    COALESCE(
        SUM(
            CASE
                WHEN us.status = 'DONE' THEN us.story_points
                ELSE 0
            END
        ),
        0
    ) AS completed_points,
    COALESCE(
        SUM(
            CASE
                WHEN us.status <> 'DONE' THEN us.story_points
                ELSE 0
            END
        ),
        0
    ) AS remaining_points,
    ROUND(
        100.0 * COALESCE(
            SUM(
                CASE WHEN us.status = 'DONE'
                     THEN us.story_points ELSE 0 END
            ), 0
        ) / NULLIF(SUM(ss.committed_points), 0),
        2
    ) AS completion_percentage
FROM sprints s
LEFT JOIN sprint_stories ss
    ON ss.sprint_id = s.sprint_id
LEFT JOIN user_stories us
    ON us.story_id = ss.story_id
GROUP BY s.sprint_id, s.sprint_name, s.project_id;


CREATE OR REPLACE VIEW open_retrospective_actions AS
SELECT
    ra.action_id,
    s.sprint_name,
    ra.observation,
    ra.action_description,
    tm.full_name AS assigned_to
FROM retrospective_actions ra
JOIN sprints s
    ON s.sprint_id = ra.sprint_id
LEFT JOIN team_members tm
    ON tm.member_id = ra.assigned_to
WHERE ra.completed = FALSE;


-- ============================================================
-- SAMPLE DATA
-- ============================================================

INSERT INTO team_members (
    full_name, email, role
)
VALUES
    ('Aarav Sharma', 'aarav@example.org', 'PRODUCT_OWNER'),
    ('Meera Singh', 'meera@example.org', 'SCRUM_MASTER'),
    ('Rahul Verma', 'rahul@example.org', 'DEVELOPER'),
    ('Priya Gupta', 'priya@example.org', 'DEVELOPER'),
    ('Karan Das', 'karan@example.org', 'TESTER'),
    ('Ananya Roy', 'ananya@example.org', 'STAKEHOLDER');


INSERT INTO projects (
    project_name,
    description,
    product_owner_id,
    scrum_master_id
)
VALUES (
    'Digital Banking Platform',
    'Customer authentication and account management platform.',
    1,
    2
);


INSERT INTO project_members(project_id, member_id)
VALUES
    (1, 1),
    (1, 2),
    (1, 3),
    (1, 4),
    (1, 5),
    (1, 6);


INSERT INTO user_stories (
    project_id,
    title,
    description,
    priority,
    business_value,
    story_points,
    status,
    assignee_id,
    created_by
)
VALUES
    (
        1,
        'Customer Authentication',
        'Implement secure login.',
        'CRITICAL',
        95,
        8,
        'READY',
        3,
        1
    ),
    (
        1,
        'Account Dashboard',
        'Display account balances.',
        'HIGH',
        85,
        5,
        'READY',
        4,
        1
    ),
    (
        1,
        'Transaction History',
        'Display transaction records.',
        'MEDIUM',
        70,
        8,
        'READY',
        3,
        1
    ),
    (
        1,
        'Notification Preferences',
        'Configure customer notifications.',
        'LOW',
        40,
        3,
        'BACKLOG',
        NULL,
        1
    );


INSERT INTO acceptance_criteria (
    story_id,
    criterion_text
)
VALUES
    (1, 'Valid credentials authenticate'),
    (1, 'Invalid credentials are rejected'),
    (1, 'Failed attempts are rate limited'),
    (2, 'Balances are displayed'),
    (2, 'Account access is authorized'),
    (3, 'Transactions are sorted'),
    (3, 'Pagination is supported'),
    (4, 'Notification preferences are saved');


INSERT INTO sprints (
    project_id,
    sprint_name,
    start_date,
    end_date,
    capacity_points
)
VALUES (
    1,
    'Sprint 1',
    CURRENT_DATE,
    CURRENT_DATE + 13,
    20
);


-- ============================================================
-- SPRINT PLANNING AND EXECUTION
-- ============================================================

CALL plan_sprint(1, ARRAY[1, 2]::BIGINT[]);

CALL start_sprint(1);


-- ============================================================
-- DEFINITION OF DONE
-- ============================================================

CALL verify_acceptance_criterion(1, 5);
CALL verify_acceptance_criterion(2, 5);
CALL verify_acceptance_criterion(3, 5);

UPDATE user_stories
SET status = 'REVIEW'
WHERE story_id = 1;

UPDATE user_stories
SET status = 'DONE'
WHERE story_id = 1;


CALL verify_acceptance_criterion(4, 5);
CALL verify_acceptance_criterion(5, 5);

UPDATE user_stories
SET status = 'REVIEW'
WHERE story_id = 2;

UPDATE user_stories
SET status = 'DONE'
WHERE story_id = 2;


-- ============================================================
-- DAILY SCRUM
-- ============================================================

INSERT INTO daily_scrum (
    sprint_id,
    meeting_date,
    remaining_points,
    blockers
)
VALUES
    (
        1,
        CURRENT_DATE,
        13,
        'Dashboard authorization test pending.'
    ),
    (
        1,
        CURRENT_DATE + 1,
        5,
        'No major blockers.'
    );


-- ============================================================
-- SPRINT COMPLETION
-- ============================================================

CALL complete_sprint(1);


-- ============================================================
-- SPRINT REVIEW
-- ============================================================

INSERT INTO sprint_reviews (
    sprint_id,
    reviewer_id,
    feedback,
    accepted
)
VALUES (
    1,
    6,
    'Authentication and dashboard increment accepted.',
    TRUE
);


-- ============================================================
-- RETROSPECTIVE
-- ============================================================

INSERT INTO retrospective_actions (
    sprint_id,
    observation_type,
    observation,
    action_description,
    assigned_to
)
VALUES
    (
        1,
        'WENT_WELL',
        'Team communication was effective.',
        'Continue daily coordination.',
        2
    ),
    (
        1,
        'IMPROVEMENT',
        'Integration tests were delayed.',
        'Introduce automated integration testing.',
        3
    );


-- ============================================================
-- RETRIEVAL QUERIES
-- ============================================================

-- Product backlog ordered by priority and business value.
SELECT *
FROM prioritized_product_backlog
WHERE project_name = 'Digital Banking Platform';


-- Active and completed sprint details.
SELECT
    sprint_name,
    start_date,
    end_date,
    capacity_points,
    status
FROM sprints
WHERE project_id = 1
ORDER BY start_date;


-- User stories and their acceptance criteria.
SELECT
    us.story_id,
    us.title,
    us.status,
    ac.criterion_text,
    ac.verified
FROM user_stories us
LEFT JOIN acceptance_criteria ac
    ON ac.story_id = us.story_id
WHERE us.project_id = 1
ORDER BY us.story_id, ac.criterion_id;


-- ============================================================
-- VALIDATION QUERIES
-- ============================================================

-- Stories with incomplete acceptance criteria.
SELECT
    us.story_id,
    us.title,
    COUNT(ac.criterion_id) AS total_criteria,
    COUNT(*) FILTER (
        WHERE ac.verified = FALSE
    ) AS unverified_criteria
FROM user_stories us
LEFT JOIN acceptance_criteria ac
    ON ac.story_id = us.story_id
GROUP BY us.story_id, us.title
HAVING COUNT(ac.criterion_id) = 0
    OR COUNT(*) FILTER (
        WHERE ac.verified = FALSE
    ) > 0;


-- Detect sprint commitments that exceed capacity.
SELECT
    s.sprint_id,
    s.sprint_name,
    s.capacity_points,
    COALESCE(SUM(ss.committed_points), 0) AS committed
FROM sprints s
LEFT JOIN sprint_stories ss
    ON ss.sprint_id = s.sprint_id
GROUP BY s.sprint_id, s.sprint_name, s.capacity_points
HAVING COALESCE(SUM(ss.committed_points), 0) >
       s.capacity_points;


-- ============================================================
-- AGGREGATION AND EVALUATION
-- ============================================================

-- Sprint completion and velocity.
SELECT *
FROM sprint_velocity_report
WHERE project_id = 1;


-- Average velocity of completed sprints.
SELECT
    project_id,
    ROUND(AVG(completed_points), 2) AS average_velocity
FROM sprint_velocity_report
JOIN sprints USING (sprint_id)
WHERE status = 'COMPLETED'
GROUP BY project_id;


-- Backlog distribution by priority.
SELECT
    priority,
    COUNT(*) AS story_count,
    SUM(story_points) AS total_points,
    AVG(business_value)::NUMERIC(10,2) AS average_business_value
FROM user_stories
WHERE project_id = 1
GROUP BY priority
ORDER BY priority;


-- ============================================================
-- BURNDOWN REPORTING
-- ============================================================

SELECT
    ds.meeting_date,
    ds.remaining_points AS actual_remaining_points,
    ss.committed_points,
    s.start_date,
    s.end_date,
    ROUND(
        ss.committed_points::NUMERIC *
        (
            1.0 -
            (
                (ds.meeting_date - s.start_date)::NUMERIC /
                NULLIF((s.end_date - s.start_date), 0)
            )
        ),
        2
    ) AS ideal_remaining_points
FROM daily_scrum ds
JOIN sprints s
    ON s.sprint_id = ds.sprint_id
JOIN (
    SELECT
        sprint_id,
        SUM(committed_points) AS committed_points
    FROM sprint_stories
    GROUP BY sprint_id
) ss
    ON ss.sprint_id = s.sprint_id
WHERE ds.sprint_id = 1
ORDER BY ds.meeting_date;


-- ============================================================
-- RETROSPECTIVE REPORTING
-- ============================================================

SELECT *
FROM open_retrospective_actions
ORDER BY action_id;


-- ============================================================
-- EVENT HISTORY
-- ============================================================

SELECT
    event_type,
    entity_type,
    entity_id,
    description,
    occurred_at
FROM agile_events
WHERE project_id = 1
ORDER BY occurred_at;


-- ============================================================
-- TRANSACTIONAL FAILURE DEMONSTRATION
-- ============================================================

-- This transaction intentionally exceeds sprint capacity.
-- The exception aborts the transaction and preserves prior data.

DO $$
BEGIN
    BEGIN
        CALL plan_sprint(1, ARRAY[3, 4]::BIGINT[]);
    EXCEPTION
        WHEN OTHERS THEN
            RAISE NOTICE
                'Expected planning failure: %',
                SQLERRM;
    END;
END;
$$;


COMMIT;
