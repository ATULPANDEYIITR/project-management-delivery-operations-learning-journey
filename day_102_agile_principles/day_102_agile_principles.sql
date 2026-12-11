/*
 * AGILE PRINCIPLES
 *
 * PostgreSQL 15+
 *
 * Relational implementation of an Agile delivery management system.
 *
 * Includes:
 * - Agile projects and team members
 * - Product backlogs and user stories
 * - Story prioritization
 * - Sprint planning and execution
 * - Capacity validation
 * - Story state transitions
 * - Acceptance criteria and Definition of Done
 * - Customer feedback
 * - Sprint reviews
 * - Retrospective improvement actions
 * - Event history
 * - Velocity and delivery reporting
 * - Transaction-safe sprint processing
 * - Referential integrity
 */

BEGIN;

CREATE SCHEMA IF NOT EXISTS agile;

SET search_path TO agile, public;

-- ============================================================
-- ENUMERATED DOMAIN TYPES
-- ============================================================

CREATE TYPE story_priority AS ENUM (
    'critical',
    'high',
    'medium',
    'low'
);

CREATE TYPE story_status AS ENUM (
    'backlog',
    'selected',
    'in_progress',
    'review',
    'done',
    'blocked'
);

CREATE TYPE sprint_status AS ENUM (
    'planned',
    'active',
    'completed',
    'cancelled'
);

CREATE TYPE event_type AS ENUM (
    'story_created',
    'story_selected',
    'story_started',
    'story_completed',
    'story_blocked',
    'customer_feedback',
    'sprint_started',
    'sprint_completed',
    'improvement_created'
);

-- ============================================================
-- PROJECTS
-- ============================================================

CREATE TABLE projects (
    project_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_name VARCHAR(150) NOT NULL,
    customer_name VARCHAR(150) NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    active BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT project_name_not_empty
        CHECK (LENGTH(BTRIM(project_name)) > 0),

    CONSTRAINT customer_name_not_empty
        CHECK (LENGTH(BTRIM(customer_name)) > 0),

    CONSTRAINT unique_project_customer
        UNIQUE (project_name, customer_name)
);

-- ============================================================
-- TEAM MEMBERS
-- ============================================================

CREATE TABLE team_members (
    member_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    member_name VARCHAR(120) NOT NULL,
    role_name VARCHAR(80) NOT NULL,
    capacity_points INTEGER NOT NULL DEFAULT 0,
    active BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT member_capacity_valid
        CHECK (capacity_points >= 0),

    CONSTRAINT member_name_not_empty
        CHECK (LENGTH(BTRIM(member_name)) > 0),

    CONSTRAINT unique_project_member
        UNIQUE (project_id, member_name),

    CONSTRAINT unique_project_member_id
        UNIQUE (project_id, member_id)
);

CREATE INDEX idx_team_members_project
    ON team_members(project_id, active);

-- ============================================================
-- PRODUCT BACKLOG AND USER STORIES
-- ============================================================

CREATE TABLE user_stories (
    story_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    story_key VARCHAR(30) NOT NULL,
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    business_value INTEGER NOT NULL,
    effort_points INTEGER NOT NULL,
    priority story_priority NOT NULL DEFAULT 'medium',
    status story_status NOT NULL DEFAULT 'backlog',
    assignee_id BIGINT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,

    CONSTRAINT story_value_valid
        CHECK (business_value BETWEEN 1 AND 100),

    CONSTRAINT story_effort_valid
        CHECK (effort_points BETWEEN 1 AND 100),

    CONSTRAINT story_title_not_empty
        CHECK (LENGTH(BTRIM(title)) > 0),

    CONSTRAINT story_description_not_empty
        CHECK (LENGTH(BTRIM(description)) > 0),

    CONSTRAINT unique_story_key
        UNIQUE (project_id, story_key),

    CONSTRAINT story_member_fk
        FOREIGN KEY (project_id, assignee_id)
        REFERENCES team_members(project_id, member_id),

    CONSTRAINT completed_story_has_timestamp
        CHECK (
            status <> 'done'
            OR completed_at IS NOT NULL
        )
);

CREATE INDEX idx_stories_backlog_priority
    ON user_stories(
        project_id,
        priority,
        business_value DESC,
        effort_points
    )
    WHERE status = 'backlog';

CREATE INDEX idx_stories_assignee
    ON user_stories(assignee_id, status);

-- ============================================================
-- ACCEPTANCE CRITERIA
-- ============================================================

CREATE TABLE acceptance_criteria (
    criterion_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    story_id BIGINT NOT NULL
        REFERENCES user_stories(story_id) ON DELETE CASCADE,
    criterion_text TEXT NOT NULL,
    satisfied BOOLEAN NOT NULL DEFAULT FALSE,
    verified_at TIMESTAMPTZ,

    CONSTRAINT criterion_text_not_empty
        CHECK (LENGTH(BTRIM(criterion_text)) > 0),

    CONSTRAINT unique_story_criterion
        UNIQUE (story_id, criterion_text),

    CONSTRAINT verified_criterion_timestamp
        CHECK (
            NOT satisfied
            OR verified_at IS NOT NULL
        )
);

CREATE INDEX idx_criteria_story
    ON acceptance_criteria(story_id, satisfied);

-- ============================================================
-- SPRINTS
-- ============================================================

CREATE TABLE sprints (
    sprint_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    sprint_name VARCHAR(120) NOT NULL,
    sprint_goal TEXT NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    status sprint_status NOT NULL DEFAULT 'planned',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT sprint_dates_valid
        CHECK (end_date > start_date),

    CONSTRAINT sprint_duration_valid
        CHECK (end_date - start_date <= 30),

    CONSTRAINT sprint_name_not_empty
        CHECK (LENGTH(BTRIM(sprint_name)) > 0),

    CONSTRAINT unique_project_sprint
        UNIQUE (project_id, sprint_name),

    CONSTRAINT unique_project_sprint_id
        UNIQUE (project_id, sprint_id)
);

CREATE INDEX idx_sprints_project_status
    ON sprints(project_id, status, start_date);

-- ============================================================
-- SPRINT BACKLOG
-- ============================================================

CREATE TABLE sprint_stories (
    sprint_id BIGINT NOT NULL
        REFERENCES sprints(sprint_id) ON DELETE CASCADE,
    story_id BIGINT NOT NULL
        REFERENCES user_stories(story_id),
    committed_points INTEGER NOT NULL,
    selected_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (sprint_id, story_id),

    CONSTRAINT committed_points_positive
        CHECK (committed_points > 0)
);

CREATE INDEX idx_sprint_stories_story
    ON sprint_stories(story_id);

-- ============================================================
-- CUSTOMER FEEDBACK
-- ============================================================

CREATE TABLE customer_feedback (
    feedback_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    sprint_id BIGINT NOT NULL REFERENCES sprints(sprint_id),
    feedback_text TEXT NOT NULL,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT feedback_not_empty
        CHECK (LENGTH(BTRIM(feedback_text)) > 0)
);

CREATE INDEX idx_customer_feedback_sprint
    ON customer_feedback(sprint_id, recorded_at DESC);

-- ============================================================
-- RETROSPECTIVES AND IMPROVEMENT ACTIONS
-- ============================================================

CREATE TABLE improvement_actions (
    action_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    sprint_id BIGINT NOT NULL REFERENCES sprints(sprint_id),
    owner_id BIGINT NOT NULL REFERENCES team_members(member_id),
    description TEXT NOT NULL,
    completed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,

    CONSTRAINT improvement_description_not_empty
        CHECK (LENGTH(BTRIM(description)) > 0),

    CONSTRAINT improvement_completion_timestamp
        CHECK (
            NOT completed
            OR completed_at IS NOT NULL
        )
);

CREATE INDEX idx_improvement_pending
    ON improvement_actions(project_id, completed);

-- ============================================================
-- EVENT HISTORY
-- ============================================================

CREATE TABLE agile_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    event_type event_type NOT NULL,
    entity_type VARCHAR(50) NOT NULL,
    entity_id BIGINT NOT NULL,
    description TEXT NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT event_description_not_empty
        CHECK (LENGTH(BTRIM(description)) > 0)
);

CREATE INDEX idx_agile_events_project_time
    ON agile_events(project_id, occurred_at DESC);

CREATE INDEX idx_agile_events_entity
    ON agile_events(entity_type, entity_id);

-- ============================================================
-- EVENT RECORDING FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION record_agile_event(
    p_project_id BIGINT,
    p_event_type event_type,
    p_entity_type VARCHAR,
    p_entity_id BIGINT,
    p_description TEXT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_event_id BIGINT;
BEGIN
    INSERT INTO agile_events (
        project_id,
        event_type,
        entity_type,
        entity_id,
        description
    )
    VALUES (
        p_project_id,
        p_event_type,
        p_entity_type,
        p_entity_id,
        p_description
    )
    RETURNING event_id INTO v_event_id;

    RETURN v_event_id;
END;
$$;

-- ============================================================
-- STORY CREATION AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE FUNCTION audit_story_creation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM record_agile_event(
        NEW.project_id,
        'story_created',
        'user_story',
        NEW.story_id,
        'Created story: ' || NEW.title
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_story_creation
AFTER INSERT ON user_stories
FOR EACH ROW
EXECUTE FUNCTION audit_story_creation();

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
        (OLD.status = 'backlog'
            AND NEW.status = 'selected')
        OR
        (OLD.status = 'selected'
            AND NEW.status IN ('in_progress', 'backlog'))
        OR
        (OLD.status = 'in_progress'
            AND NEW.status IN ('review', 'done', 'blocked', 'backlog'))
        OR
        (OLD.status = 'review'
            AND NEW.status IN ('done', 'in_progress', 'blocked', 'backlog'))
        OR
        (OLD.status = 'blocked'
            AND NEW.status IN ('in_progress', 'backlog'))
        OR
        (OLD.status = 'done'
            AND NEW.status = 'backlog')
    ) THEN
        RAISE EXCEPTION
            'Invalid story transition: % -> %',
            OLD.status,
            NEW.status;
    END IF;

    IF NEW.status = 'in_progress'
       AND NEW.started_at IS NULL THEN
        NEW.started_at := NOW();
    END IF;

    IF NEW.status = 'done' THEN
        IF EXISTS (
            SELECT 1
            FROM acceptance_criteria ac
            WHERE ac.story_id = NEW.story_id
              AND ac.satisfied = FALSE
        ) THEN
            RAISE EXCEPTION
                'Story cannot be completed: acceptance criteria remain unsatisfied.';
        END IF;

        IF NOT EXISTS (
            SELECT 1
            FROM acceptance_criteria ac
            WHERE ac.story_id = NEW.story_id
        ) THEN
            RAISE EXCEPTION
                'Story requires acceptance criteria.';
        END IF;

        NEW.completed_at := COALESCE(NEW.completed_at, NOW());
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_story_transition
BEFORE UPDATE OF status ON user_stories
FOR EACH ROW
EXECUTE FUNCTION validate_story_transition();

-- ============================================================
-- SPRINT CAPACITY AND PROJECT CONSISTENCY
-- ============================================================

CREATE OR REPLACE FUNCTION validate_sprint_selection()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_sprint_project BIGINT;
    v_story_project BIGINT;
    v_sprint_status sprint_status;
    v_story_status story_status;
    v_total INTEGER;
    v_capacity INTEGER;
BEGIN
    SELECT project_id, status
    INTO v_sprint_project, v_sprint_status
    FROM sprints
    WHERE sprint_id = NEW.sprint_id
    FOR UPDATE;

    SELECT project_id, status
    INTO v_story_project, v_story_status
    FROM user_stories
    WHERE story_id = NEW.story_id
    FOR UPDATE;

    IF v_sprint_project IS NULL OR v_story_project IS NULL THEN
        RAISE EXCEPTION 'Sprint or story does not exist.';
    END IF;

    IF v_sprint_project <> v_story_project THEN
        RAISE EXCEPTION
            'Sprint and story must belong to the same project.';
    END IF;

    IF v_sprint_status <> 'planned' THEN
        RAISE EXCEPTION
            'Stories can only be selected for planned sprints.';
    END IF;

    IF v_story_status <> 'backlog' THEN
        RAISE EXCEPTION
            'Only backlog stories can be selected.';
    END IF;

    SELECT COALESCE(SUM(ss.committed_points), 0)
    INTO v_total
    FROM sprint_stories ss
    WHERE ss.sprint_id = NEW.sprint_id;

    SELECT COALESCE(SUM(tm.capacity_points), 0)
    INTO v_capacity
    FROM team_members tm
    WHERE tm.project_id = v_sprint_project
      AND tm.active = TRUE;

    IF v_total + NEW.committed_points > v_capacity THEN
        RAISE EXCEPTION
            'Sprint capacity exceeded: selected %, new %, available %',
            v_total,
            NEW.committed_points,
            v_capacity;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_sprint_selection
BEFORE INSERT ON sprint_stories
FOR EACH ROW
EXECUTE FUNCTION validate_sprint_selection();

-- ============================================================
-- SPRINT SELECTION STATE SYNCHRONIZATION
-- ============================================================

CREATE OR REPLACE FUNCTION synchronize_sprint_selection()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE user_stories
    SET status = 'selected'
    WHERE story_id = NEW.story_id;

    PERFORM record_agile_event(
        (
            SELECT project_id
            FROM sprints
            WHERE sprint_id = NEW.sprint_id
        ),
        'story_selected',
        'user_story',
        NEW.story_id,
        'Story selected for sprint'
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_sprint_story_selected
AFTER INSERT ON sprint_stories
FOR EACH ROW
EXECUTE FUNCTION synchronize_sprint_selection();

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
    v_count INTEGER;
BEGIN
    SELECT project_id, status
    INTO v_project_id, v_status
    FROM sprints
    WHERE sprint_id = p_sprint_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sprint does not exist.';
    END IF;

    IF v_status <> 'planned' THEN
        RAISE EXCEPTION 'Only planned sprints can start.';
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM sprint_stories
    WHERE sprint_id = p_sprint_id;

    IF v_count = 0 THEN
        RAISE EXCEPTION 'Cannot start an empty sprint.';
    END IF;

    UPDATE sprints
    SET status = 'active'
    WHERE sprint_id = p_sprint_id;

    PERFORM record_agile_event(
        v_project_id,
        'sprint_started',
        'sprint',
        p_sprint_id,
        'Sprint started'
    );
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
DECLARE
    v_project_id BIGINT;
    v_status sprint_status;
BEGIN
    SELECT project_id, status
    INTO v_project_id, v_status
    FROM sprints
    WHERE sprint_id = p_sprint_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sprint does not exist.';
    END IF;

    IF v_status <> 'active' THEN
        RAISE EXCEPTION 'Only active sprints can be completed.';
    END IF;

    -- Preserve completed work; return unfinished work to backlog.
    UPDATE user_stories us
    SET status = 'backlog',
        assignee_id = NULL,
        started_at = NULL
    FROM sprint_stories ss
    WHERE ss.sprint_id = p_sprint_id
      AND ss.story_id = us.story_id
      AND us.status <> 'done';

    UPDATE sprints
    SET status = 'completed'
    WHERE sprint_id = p_sprint_id;

    PERFORM record_agile_event(
        v_project_id,
        'sprint_completed',
        'sprint',
        p_sprint_id,
        'Sprint completed'
    );
END;
$$;

-- ============================================================
-- CUSTOMER FEEDBACK FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION add_customer_feedback(
    p_sprint_id BIGINT,
    p_feedback TEXT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_project_id BIGINT;
    v_feedback_id BIGINT;
BEGIN
    IF LENGTH(BTRIM(p_feedback)) = 0 THEN
        RAISE EXCEPTION 'Feedback cannot be empty.';
    END IF;

    SELECT project_id
    INTO v_project_id
    FROM sprints
    WHERE sprint_id = p_sprint_id
      AND status = 'active'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Feedback requires an existing active sprint.';
    END IF;

    INSERT INTO customer_feedback (
        project_id,
        sprint_id,
        feedback_text
    )
    VALUES (
        v_project_id,
        p_sprint_id,
        p_feedback
    )
    RETURNING feedback_id INTO v_feedback_id;

    PERFORM record_agile_event(
        v_project_id,
        'customer_feedback',
        'sprint',
        p_sprint_id,
        p_feedback
    );

    RETURN v_feedback_id;
END;
$$;

-- ============================================================
-- BACKLOG PRIORITIZATION VIEW
-- ============================================================

CREATE OR REPLACE VIEW prioritized_backlog AS
SELECT
    story_id,
    project_id,
    story_key,
    title,
    business_value,
    effort_points,
    priority,
    ROUND(
        business_value::NUMERIC / effort_points,
        2
    ) AS value_ratio,
    ROW_NUMBER() OVER (
        PARTITION BY project_id
        ORDER BY
            CASE priority
                WHEN 'critical' THEN 1
                WHEN 'high' THEN 2
                WHEN 'medium' THEN 3
                WHEN 'low' THEN 4
            END,
            business_value::NUMERIC / effort_points DESC,
            effort_points ASC
    ) AS priority_position
FROM user_stories
WHERE status = 'backlog';

-- ============================================================
-- SPRINT DELIVERY REPORT
-- ============================================================

CREATE OR REPLACE VIEW sprint_delivery_report AS
SELECT
    s.sprint_id,
    s.project_id,
    s.sprint_name,
    s.status,
    COUNT(ss.story_id) AS committed_stories,
    COALESCE(SUM(ss.committed_points), 0) AS committed_points,
    COALESCE(
        SUM(
            CASE
                WHEN us.status = 'done'
                THEN us.effort_points
                ELSE 0
            END
        ),
        0
    ) AS completed_points,
    COUNT(*) FILTER (
        WHERE us.status = 'done'
    ) AS completed_stories,
    COUNT(*) FILTER (
        WHERE us.status <> 'done'
    ) AS incomplete_stories
FROM sprints s
LEFT JOIN sprint_stories ss
    ON ss.sprint_id = s.sprint_id
LEFT JOIN user_stories us
    ON us.story_id = ss.story_id
GROUP BY
    s.sprint_id,
    s.project_id,
    s.sprint_name,
    s.status;

-- ============================================================
-- PROJECT VELOCITY VIEW
-- ============================================================

CREATE OR REPLACE VIEW project_velocity AS
SELECT
    s.project_id,
    s.sprint_id,
    s.sprint_name,
    COALESCE(
        SUM(
            CASE
                WHEN us.status = 'done'
                THEN us.effort_points
                ELSE 0
            END
        ),
        0
    ) AS delivered_points
FROM sprints s
LEFT JOIN sprint_stories ss
    ON ss.sprint_id = s.sprint_id
LEFT JOIN user_stories us
    ON us.story_id = ss.story_id
WHERE s.status = 'completed'
GROUP BY
    s.project_id,
    s.sprint_id,
    s.sprint_name;

-- ============================================================
-- SAMPLE PROJECT AND TEAM
-- ============================================================

INSERT INTO projects (
    project_name,
    customer_name,
    description
)
VALUES (
    'Digital Banking Platform',
    'Banking Customer',
    'Agile development of a customer-facing banking application.'
);

INSERT INTO team_members (
    project_id,
    member_name,
    role_name,
    capacity_points
)
SELECT
    p.project_id,
    v.member_name,
    v.role_name,
    v.capacity
FROM projects p
CROSS JOIN (
    VALUES
        ('Asha', 'Developer', 12),
        ('Rahul', 'Tester', 8),
        ('Meera', 'Designer', 5)
) AS v(member_name, role_name, capacity)
WHERE p.project_name = 'Digital Banking Platform';

-- ============================================================
-- SAMPLE BACKLOG
-- ============================================================

INSERT INTO user_stories (
    project_id,
    story_key,
    title,
    description,
    business_value,
    effort_points,
    priority
)
SELECT
    project_id,
    v.story_key,
    v.title,
    v.description,
    v.business_value,
    v.effort,
    v.priority::story_priority
FROM projects p
CROSS JOIN (
    VALUES
    (
        'US-001',
        'Secure Login',
        'Implement secure customer authentication.',
        95,
        5,
        'critical'
    ),
    (
        'US-002',
        'Account Dashboard',
        'Display customer balances and transactions.',
        85,
        8,
        'high'
    ),
    (
        'US-003',
        'Transaction Export',
        'Allow transaction history export.',
        65,
        5,
        'medium'
    ),
    (
        'US-004',
        'Notification Preferences',
        'Allow customers to configure notifications.',
        50,
        3,
        'low'
    )
) AS v(
    story_key,
    title,
    description,
    business_value,
    effort,
    priority
)
WHERE p.project_name = 'Digital Banking Platform';

-- ============================================================
-- ACCEPTANCE CRITERIA
-- ============================================================

INSERT INTO acceptance_criteria (
    story_id,
    criterion_text
)
SELECT
    us.story_id,
    criteria.criterion
FROM user_stories us
JOIN (
    VALUES
        ('US-001', 'Login succeeds'),
        ('US-001', 'Invalid credentials rejected'),
        ('US-002', 'Balances displayed'),
        ('US-002', 'Transactions displayed'),
        ('US-003', 'CSV export available'),
        ('US-004', 'Preferences saved')
) AS criteria(story_key, criterion)
    ON criteria.story_key = us.story_key;

-- ============================================================
-- SPRINT CREATION
-- ============================================================

INSERT INTO sprints (
    project_id,
    sprint_name,
    sprint_goal,
    start_date,
    end_date
)
SELECT
    project_id,
    'Sprint 1',
    'Deliver secure authentication and account visibility.',
    CURRENT_DATE,
    CURRENT_DATE + 14
FROM projects
WHERE project_name = 'Digital Banking Platform';

-- ============================================================
-- TRANSACTIONAL SPRINT PLANNING
-- ============================================================

DO $$
DECLARE
    v_sprint BIGINT;
    v_login BIGINT;
    v_dashboard BIGINT;
BEGIN
    SELECT sprint_id
    INTO v_sprint
    FROM sprints
    WHERE sprint_name = 'Sprint 1';

    SELECT story_id
    INTO v_login
    FROM user_stories
    WHERE story_key = 'US-001';

    SELECT story_id
    INTO v_dashboard
    FROM user_stories
    WHERE story_key = 'US-002';

    INSERT INTO sprint_stories (
        sprint_id,
        story_id,
        committed_points
    )
    VALUES
        (v_sprint, v_login, 5),
        (v_sprint, v_dashboard, 8);

    CALL start_sprint(v_sprint);
END;
$$;

-- ============================================================
-- STORY EXECUTION
-- ============================================================

DO $$
DECLARE
    v_login BIGINT;
    v_dashboard BIGINT;
    v_developer BIGINT;
    v_designer BIGINT;
BEGIN
    SELECT story_id INTO v_login
    FROM user_stories
    WHERE story_key = 'US-001';

    SELECT story_id INTO v_dashboard
    FROM user_stories
    WHERE story_key = 'US-002';

    SELECT member_id INTO v_developer
    FROM team_members
    WHERE member_name = 'Asha';

    SELECT member_id INTO v_designer
    FROM team_members
    WHERE member_name = 'Meera';

    UPDATE user_stories
    SET status = 'in_progress',
        assignee_id = v_developer
    WHERE story_id = v_login;

    UPDATE user_stories
    SET status = 'review'
    WHERE story_id = v_login;

    UPDATE acceptance_criteria
    SET satisfied = TRUE,
        verified_at = NOW()
    WHERE story_id = v_login;

    UPDATE user_stories
    SET status = 'done'
    WHERE story_id = v_login;

    UPDATE user_stories
    SET status = 'in_progress',
        assignee_id = v_designer
    WHERE story_id = v_dashboard;

    UPDATE acceptance_criteria
    SET satisfied = TRUE,
        verified_at = NOW()
    WHERE story_id = v_dashboard;

    UPDATE user_stories
    SET status = 'done'
    WHERE story_id = v_dashboard;
END;
$$;

-- ============================================================
-- CUSTOMER FEEDBACK
-- ============================================================

SELECT add_customer_feedback(
    (
        SELECT sprint_id
        FROM sprints
        WHERE sprint_name = 'Sprint 1'
    ),
    'Customers requested clearer transaction descriptions.'
);

-- ============================================================
-- RETROSPECTIVE ACTION
-- ============================================================

INSERT INTO improvement_actions (
    project_id,
    sprint_id,
    owner_id,
    description
)
SELECT
    p.project_id,
    s.sprint_id,
    tm.member_id,
    'Improve acceptance criteria during backlog refinement.'
FROM projects p
JOIN sprints s
    ON s.project_id = p.project_id
JOIN team_members tm
    ON tm.project_id = p.project_id
WHERE p.project_name = 'Digital Banking Platform'
  AND s.sprint_name = 'Sprint 1'
  AND tm.member_name = 'Rahul';

-- ============================================================
-- COMPLETE SPRINT
-- ============================================================

CALL complete_sprint(
    (
        SELECT sprint_id
        FROM sprints
        WHERE sprint_name = 'Sprint 1'
    )
);

-- ============================================================
-- RETRIEVAL: PRIORITIZED BACKLOG
-- ============================================================

SELECT
    story_key,
    title,
    priority,
    business_value,
    effort_points,
    value_ratio,
    priority_position
FROM prioritized_backlog
ORDER BY priority_position;

-- ============================================================
-- VALIDATION: UNSATISFIED ACCEPTANCE CRITERIA
-- ============================================================

SELECT
    us.story_key,
    us.title,
    ac.criterion_text,
    ac.satisfied
FROM user_stories us
JOIN acceptance_criteria ac
    ON ac.story_id = us.story_id
WHERE ac.satisfied = FALSE
ORDER BY us.story_key;

-- ============================================================
-- AGGREGATION: PROJECT BACKLOG STATUS
-- ============================================================

SELECT
    p.project_name,
    us.status,
    COUNT(*) AS story_count,
    SUM(us.effort_points) AS total_effort
FROM projects p
JOIN user_stories us
    ON us.project_id = p.project_id
GROUP BY
    p.project_name,
    us.status
ORDER BY
    p.project_name,
    us.status;

-- ============================================================
-- EVALUATION: SPRINT DELIVERY
-- ============================================================

SELECT
    sprint_name,
    status,
    committed_stories,
    committed_points,
    completed_points,
    incomplete_stories,
    ROUND(
        100.0 * completed_points
        / NULLIF(committed_points, 0),
        2
    ) AS delivery_percentage
FROM sprint_delivery_report;

-- ============================================================
-- REPORTING: RECENT VELOCITY
-- ============================================================

WITH recent_sprints AS (
    SELECT
        project_id,
        delivered_points,
        ROW_NUMBER() OVER (
            PARTITION BY project_id
            ORDER BY sprint_id DESC
        ) AS sprint_number
    FROM project_velocity
)
SELECT
    project_id,
    ROUND(AVG(delivered_points), 2) AS average_velocity
FROM recent_sprints
WHERE sprint_number <= 3
GROUP BY project_id;

-- ============================================================
-- REPORTING: CUSTOMER FEEDBACK
-- ============================================================

SELECT
    s.sprint_name,
    COUNT(cf.feedback_id) AS feedback_count,
    STRING_AGG(
        cf.feedback_text,
        ' | '
        ORDER BY cf.recorded_at
    ) AS feedback
FROM sprints s
LEFT JOIN customer_feedback cf
    ON cf.sprint_id = s.sprint_id
GROUP BY s.sprint_id, s.sprint_name;

-- ============================================================
-- REPORTING: IMPROVEMENT ACTIONS
-- ============================================================

SELECT
    ia.description,
    tm.member_name AS owner,
    ia.completed,
    ia.created_at
FROM improvement_actions ia
JOIN team_members tm
    ON tm.member_id = ia.owner_id
ORDER BY ia.created_at DESC;

-- ============================================================
-- REPORTING: CYCLE TIME
-- ============================================================

SELECT
    story_key,
    title,
    ROUND(
        EXTRACT(
            EPOCH FROM (completed_at - started_at)
        ) / 3600,
        2
    ) AS cycle_time_hours
FROM user_stories
WHERE completed_at IS NOT NULL
  AND started_at IS NOT NULL
ORDER BY completed_at DESC;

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
ORDER BY occurred_at, event_id;

-- ============================================================
-- DEMONSTRATE INVALID TRANSITION
-- ============================================================

DO $$
DECLARE
    v_story BIGINT;
BEGIN
    SELECT story_id INTO v_story
    FROM user_stories
    WHERE story_key = 'US-003';

    BEGIN
        UPDATE user_stories
        SET status = 'done'
        WHERE story_id = v_story;

    EXCEPTION
        WHEN OTHERS THEN
            RAISE NOTICE
                'Expected workflow rejection: %',
                SQLERRM;
    END;
END;
$$;

COMMIT;
