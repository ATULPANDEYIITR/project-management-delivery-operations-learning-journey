/*
 * PRODUCT BACKLOG MANAGEMENT SYSTEM
 * PostgreSQL 14+
 *
 * Features:
 * 1. Backlog item creation
 * 2. Priority management
 * 3. Workflow status management
 * 4. Story point estimation
 * 5. Assignment
 * 6. Sprint planning
 * 7. Reporting
 */

CREATE SCHEMA IF NOT EXISTS project_management;

SET search_path TO project_management, public;


-- =====================================================
-- 1. ENUM TYPES
-- =====================================================

CREATE TYPE backlog_priority AS ENUM (
    'critical',
    'high',
    'medium',
    'low'
);

CREATE TYPE backlog_status AS ENUM (
    'new',
    'refined',
    'ready',
    'in_progress',
    'done'
);


-- =====================================================
-- 2. TEAM MEMBERS
-- =====================================================

CREATE TABLE IF NOT EXISTS team_members (
    member_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    full_name VARCHAR(100) NOT NULL,

    email VARCHAR(255) NOT NULL UNIQUE,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_member_name
        CHECK (length(trim(full_name)) BETWEEN 1 AND 100),

    CONSTRAINT valid_member_email
        CHECK (email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$')
);


-- =====================================================
-- 3. SPRINTS
-- =====================================================

CREATE TABLE IF NOT EXISTS sprints (
    sprint_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    sprint_name VARCHAR(100) NOT NULL UNIQUE,

    start_date DATE NOT NULL,

    end_date DATE NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_sprint_dates
        CHECK (end_date >= start_date),

    CONSTRAINT valid_sprint_name
        CHECK (length(trim(sprint_name)) BETWEEN 1 AND 100)
);


-- =====================================================
-- 4. PRODUCT BACKLOG
-- =====================================================

CREATE TABLE IF NOT EXISTS product_backlog (
    item_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    title VARCHAR(150) NOT NULL,

    description TEXT NOT NULL,

    priority backlog_priority NOT NULL DEFAULT 'medium',

    status backlog_status NOT NULL DEFAULT 'new',

    story_points INTEGER NOT NULL DEFAULT 0,

    assignee_id BIGINT REFERENCES team_members(member_id)
        ON DELETE SET NULL,

    sprint_id BIGINT REFERENCES sprints(sprint_id)
        ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    completed_at TIMESTAMPTZ,

    version INTEGER NOT NULL DEFAULT 1,

    CONSTRAINT valid_title
        CHECK (length(trim(title)) BETWEEN 1 AND 150),

    CONSTRAINT valid_description
        CHECK (length(trim(description)) BETWEEN 1 AND 2000),

    CONSTRAINT valid_story_points
        CHECK (story_points BETWEEN 0 AND 1000),

    CONSTRAINT valid_version
        CHECK (version > 0),

    CONSTRAINT valid_completion_time
        CHECK (
            (status = 'done' AND completed_at IS NOT NULL)
            OR
            (status <> 'done' AND completed_at IS NULL)
        ),

    CONSTRAINT sprint_requires_ready_item
        CHECK (
            sprint_id IS NULL
            OR status IN ('ready', 'in_progress', 'done')
        )
);


-- =====================================================
-- 5. BACKLOG HISTORY
-- =====================================================

CREATE TABLE IF NOT EXISTS backlog_history (
    history_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    item_id BIGINT NOT NULL,

    action VARCHAR(50) NOT NULL,

    old_status backlog_status,

    new_status backlog_status,

    old_priority backlog_priority,

    new_priority backlog_priority,

    changed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    changed_by TEXT NOT NULL DEFAULT current_user,

    CONSTRAINT valid_history_action
        CHECK (length(trim(action)) BETWEEN 1 AND 50)
);


-- =====================================================
-- 6. WORKFLOW VALIDATION
-- =====================================================

CREATE OR REPLACE FUNCTION validate_backlog_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF TG_OP = 'UPDATE' THEN

        IF NEW.status IS DISTINCT FROM OLD.status THEN

            IF NOT (
                (OLD.status = 'new' AND NEW.status = 'refined')
                OR
                (OLD.status = 'refined' AND NEW.status IN ('ready', 'new'))
                OR
                (OLD.status = 'ready' AND NEW.status IN ('in_progress', 'new'))
                OR
                (OLD.status = 'in_progress' AND NEW.status IN ('done', 'ready'))
            ) THEN

                RAISE EXCEPTION
                    'Invalid status transition: % -> %',
                    OLD.status,
                    NEW.status;

            END IF;

        END IF;

    END IF;

    IF NEW.status = 'done' THEN
        NEW.completed_at := COALESCE(
            NEW.completed_at,
            CURRENT_TIMESTAMP
        );
    ELSE
        NEW.completed_at := NULL;
    END IF;

    NEW.updated_at := CURRENT_TIMESTAMP;

    IF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
    END IF;

    RETURN NEW;
END;
$$;


CREATE TRIGGER backlog_transition_trigger
BEFORE INSERT OR UPDATE
ON product_backlog
FOR EACH ROW
EXECUTE FUNCTION validate_backlog_transition();


-- =====================================================
-- 7. HISTORY TRACKING
-- =====================================================

CREATE OR REPLACE FUNCTION record_backlog_history()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    action_name TEXT;
BEGIN

    IF TG_OP = 'INSERT' THEN

        INSERT INTO backlog_history (
            item_id,
            action,
            new_status,
            new_priority
        )
        VALUES (
            NEW.item_id,
            'created',
            NEW.status,
            NEW.priority
        );

        RETURN NEW;

    END IF;

    IF OLD.status IS DISTINCT FROM NEW.status THEN
        action_name := 'status_changed';

    ELSIF OLD.priority IS DISTINCT FROM NEW.priority THEN
        action_name := 'priority_changed';

    ELSIF OLD.assignee_id IS DISTINCT FROM NEW.assignee_id THEN
        action_name := 'assignment_changed';

    ELSIF OLD.sprint_id IS DISTINCT FROM NEW.sprint_id THEN
        action_name := 'sprint_changed';

    ELSE
        action_name := 'item_updated';
    END IF;

    INSERT INTO backlog_history (
        item_id,
        action,
        old_status,
        new_status,
        old_priority,
        new_priority
    )
    VALUES (
        NEW.item_id,
        action_name,
        OLD.status,
        NEW.status,
        OLD.priority,
        NEW.priority
    );

    RETURN NEW;
END;
$$;


CREATE TRIGGER backlog_history_trigger
AFTER INSERT OR UPDATE
ON product_backlog
FOR EACH ROW
EXECUTE FUNCTION record_backlog_history();


-- =====================================================
-- 8. INDEXES
-- =====================================================

CREATE INDEX IF NOT EXISTS idx_backlog_priority
ON product_backlog(priority);

CREATE INDEX IF NOT EXISTS idx_backlog_status
ON product_backlog(status);

CREATE INDEX IF NOT EXISTS idx_backlog_assignee
ON product_backlog(assignee_id);

CREATE INDEX IF NOT EXISTS idx_backlog_sprint
ON product_backlog(sprint_id);

CREATE INDEX IF NOT EXISTS idx_backlog_created
ON product_backlog(created_at DESC);

CREATE INDEX IF NOT EXISTS idx_history_item
ON backlog_history(item_id, changed_at DESC);


-- =====================================================
-- 9. CREATE BACKLOG ITEM
-- =====================================================

CREATE OR REPLACE FUNCTION create_backlog_item(
    p_title VARCHAR(150),
    p_description TEXT,
    p_priority backlog_priority,
    p_story_points INTEGER
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    new_item_id BIGINT;
BEGIN

    IF p_title IS NULL OR length(trim(p_title)) NOT BETWEEN 1 AND 150 THEN
        RAISE EXCEPTION 'Invalid title.';
    END IF;

    IF p_description IS NULL OR
       length(trim(p_description)) NOT BETWEEN 1 AND 2000 THEN
        RAISE EXCEPTION 'Invalid description.';
    END IF;

    IF p_story_points IS NULL OR
       p_story_points NOT BETWEEN 0 AND 1000 THEN
        RAISE EXCEPTION 'Invalid story points.';
    END IF;

    INSERT INTO product_backlog (
        title,
        description,
        priority,
        story_points
    )
    VALUES (
        trim(p_title),
        trim(p_description),
        p_priority,
        p_story_points
    )
    RETURNING item_id INTO new_item_id;

    RETURN new_item_id;
END;
$$;


-- =====================================================
-- 10. UPDATE ITEM STATUS
-- =====================================================

CREATE OR REPLACE FUNCTION update_backlog_status(
    p_item_id BIGINT,
    p_status backlog_status,
    p_expected_version INTEGER DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN

    UPDATE product_backlog
    SET status = p_status
    WHERE item_id = p_item_id
      AND (
          p_expected_version IS NULL
          OR version = p_expected_version
      );

    IF NOT FOUND THEN
        IF NOT EXISTS (
            SELECT 1
            FROM product_backlog
            WHERE item_id = p_item_id
        ) THEN
            RAISE EXCEPTION 'Backlog item % not found.', p_item_id;
        END IF;

        RAISE EXCEPTION
            'Version conflict for backlog item %.',
            p_item_id;
    END IF;

END;
$$;


-- =====================================================
-- 11. UPDATE PRIORITY
-- =====================================================

CREATE OR REPLACE FUNCTION update_backlog_priority(
    p_item_id BIGINT,
    p_priority backlog_priority
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN

    UPDATE product_backlog
    SET priority = p_priority
    WHERE item_id = p_item_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Backlog item not found.';
    END IF;

END;
$$;


-- =====================================================
-- 12. ASSIGN TEAM MEMBER
-- =====================================================

CREATE OR REPLACE FUNCTION assign_backlog_item(
    p_item_id BIGINT,
    p_member_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM team_members
        WHERE member_id = p_member_id
          AND active = TRUE
    ) THEN
        RAISE EXCEPTION 'Active team member not found.';
    END IF;

    UPDATE product_backlog
    SET assignee_id = p_member_id
    WHERE item_id = p_item_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Backlog item not found.';
    END IF;

END;
$$;


-- =====================================================
-- 13. ADD ITEM TO SPRINT
-- =====================================================

CREATE OR REPLACE FUNCTION add_item_to_sprint(
    p_item_id BIGINT,
    p_sprint_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN

    UPDATE product_backlog
    SET sprint_id = p_sprint_id
    WHERE item_id = p_item_id
      AND status IN ('ready', 'in_progress', 'done');

    IF NOT FOUND THEN
        IF NOT EXISTS (
            SELECT 1 FROM sprints WHERE sprint_id = p_sprint_id
        ) THEN
            RAISE EXCEPTION 'Sprint not found.';
        END IF;

        IF NOT EXISTS (
            SELECT 1 FROM product_backlog WHERE item_id = p_item_id
        ) THEN
            RAISE EXCEPTION 'Backlog item not found.';
        END IF;

        RAISE EXCEPTION
            'Backlog item must be ready or already in progress.';
    END IF;

END;
$$;


-- =====================================================
-- 14. REMOVE BACKLOG ITEM
-- =====================================================

CREATE OR REPLACE FUNCTION remove_backlog_item(
    p_item_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN

    DELETE FROM product_backlog
    WHERE item_id = p_item_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Backlog item not found.';
    END IF;

END;
$$;


-- =====================================================
-- 15. PRIORITIZED BACKLOG VIEW
-- =====================================================

CREATE OR REPLACE VIEW prioritized_backlog AS
SELECT
    b.item_id,
    b.title,
    b.description,
    b.priority,
    b.status,
    b.story_points,
    tm.full_name AS assignee,
    s.sprint_name,
    b.created_at,
    b.updated_at,
    b.version
FROM product_backlog b
LEFT JOIN team_members tm
    ON b.assignee_id = tm.member_id
LEFT JOIN sprints s
    ON b.sprint_id = s.sprint_id
ORDER BY
    CASE b.priority
        WHEN 'critical' THEN 1
        WHEN 'high' THEN 2
        WHEN 'medium' THEN 3
        WHEN 'low' THEN 4
    END,
    b.created_at;


-- =====================================================
-- 16. BACKLOG REPORT
-- =====================================================

CREATE OR REPLACE VIEW backlog_report AS
SELECT
    COUNT(*) AS total_items,

    COUNT(*) FILTER (
        WHERE status = 'done'
    ) AS completed_items,

    COUNT(*) FILTER (
        WHERE status = 'in_progress'
    ) AS active_items,

    COUNT(*) FILTER (
        WHERE status IN ('new', 'refined', 'ready')
    ) AS pending_items,

    COALESCE(SUM(story_points), 0) AS total_story_points,

    COALESCE(
        SUM(story_points) FILTER (
            WHERE status = 'done'
        ), 0
    ) AS completed_story_points,

    COALESCE(
        SUM(story_points) FILTER (
            WHERE status <> 'done'
        ), 0
    ) AS remaining_story_points

FROM product_backlog;


-- =====================================================
-- 17. SPRINT CAPACITY REPORT
-- =====================================================

CREATE OR REPLACE VIEW sprint_capacity_report AS
SELECT
    s.sprint_id,
    s.sprint_name,
    s.start_date,
    s.end_date,

    COUNT(b.item_id) AS total_items,

    COALESCE(SUM(b.story_points), 0) AS total_points,

    COALESCE(
        SUM(b.story_points) FILTER (
            WHERE b.status = 'done'
        ), 0
    ) AS completed_points

FROM sprints s
LEFT JOIN product_backlog b
    ON s.sprint_id = b.sprint_id

GROUP BY
    s.sprint_id,
    s.sprint_name,
    s.start_date,
    s.end_date;


-- =====================================================
-- 18. SAMPLE DATA
-- =====================================================

INSERT INTO team_members (full_name, email)
VALUES
    ('Project Manager', 'manager@example.com'),
    ('Software Developer', 'developer@example.com')
ON CONFLICT (email) DO NOTHING;


INSERT INTO sprints (
    sprint_name,
    start_date,
    end_date
)
VALUES (
    'Sprint 1',
    CURRENT_DATE,
    CURRENT_DATE + 13
)
ON CONFLICT (sprint_name) DO NOTHING;


-- =====================================================
-- 19. EXECUTION EXAMPLES
-- =====================================================

-- Create a backlog item:
-- SELECT create_backlog_item(
--     'Implement user authentication',
--     'Develop secure user login and registration.',
--     'critical',
--     8
-- );

-- Update status:
-- SELECT update_backlog_status(1, 'refined');

-- Advance item to ready:
-- SELECT update_backlog_status(1, 'ready');

-- Assign a team member:
-- SELECT assign_backlog_item(1, 1);

-- Add to sprint:
-- SELECT add_item_to_sprint(1, 1);

-- View prioritized backlog:
-- SELECT * FROM prioritized_backlog;

-- View overall report:
-- SELECT * FROM backlog_report;

-- View sprint capacity:
-- SELECT * FROM sprint_capacity_report;

-- View item history:
-- SELECT * FROM backlog_history
-- WHERE item_id = 1
-- ORDER BY changed_at DESC;

-- Remove backlog item:
-- SELECT remove_backlog_item(1);
