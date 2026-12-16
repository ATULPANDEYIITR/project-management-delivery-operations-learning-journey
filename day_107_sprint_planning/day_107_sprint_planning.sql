-- Sprint Planning System
-- PostgreSQL 14+
-- Stores sprint details, team capacity, tasks and dependencies.
-- Provides a transactional sprint planning procedure.

CREATE SCHEMA IF NOT EXISTS sprint_management;

SET search_path TO sprint_management, public;

CREATE TABLE IF NOT EXISTS sprints (
    sprint_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sprint_name VARCHAR(150) NOT NULL,
    working_days INTEGER NOT NULL
        CHECK (working_days BETWEEN 1 AND 30),
    start_date DATE,
    end_date DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (
        start_date IS NULL
        OR end_date IS NULL
        OR end_date >= start_date
    )
);

CREATE TABLE IF NOT EXISTS team_members (
    member_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sprint_id BIGINT NOT NULL
        REFERENCES sprints(sprint_id) ON DELETE CASCADE,
    member_name VARCHAR(100) NOT NULL,
    daily_capacity NUMERIC(10, 2) NOT NULL
        CHECK (daily_capacity > 0),
    UNIQUE (sprint_id, member_name),
    UNIQUE (sprint_id, member_id)
);

CREATE TABLE IF NOT EXISTS sprint_tasks (
    task_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sprint_id BIGINT NOT NULL
        REFERENCES sprints(sprint_id) ON DELETE CASCADE,
    task_code VARCHAR(30) NOT NULL,
    title VARCHAR(250) NOT NULL,
    estimate NUMERIC(10, 2) NOT NULL
        CHECK (estimate > 0),
    priority SMALLINT NOT NULL
        CHECK (priority BETWEEN 1 AND 5),
    assignee_id BIGINT NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'BACKLOG'
        CHECK (status IN ('BACKLOG', 'PLANNED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (sprint_id, task_code),

    FOREIGN KEY (sprint_id, assignee_id)
        REFERENCES team_members(sprint_id, member_id)
        ON DELETE RESTRICT,

    UNIQUE (sprint_id, task_id)
);

CREATE TABLE IF NOT EXISTS task_dependencies (
    sprint_id BIGINT NOT NULL,
    task_id BIGINT NOT NULL,
    dependency_task_id BIGINT NOT NULL,

    PRIMARY KEY (sprint_id, task_id, dependency_task_id),

    CHECK (task_id <> dependency_task_id),

    FOREIGN KEY (sprint_id, task_id)
        REFERENCES sprint_tasks(sprint_id, task_id)
        ON DELETE CASCADE,

    FOREIGN KEY (sprint_id, dependency_task_id)
        REFERENCES sprint_tasks(sprint_id, task_id)
        ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_tasks_sprint_priority
    ON sprint_tasks(sprint_id, priority DESC, estimate ASC);

CREATE INDEX IF NOT EXISTS idx_dependencies_task
    ON task_dependencies(sprint_id, task_id);

CREATE INDEX IF NOT EXISTS idx_dependencies_parent
    ON task_dependencies(sprint_id, dependency_task_id);


-- Detect dependency cycles using a recursive query.

CREATE OR REPLACE FUNCTION validate_sprint_dependencies(
    p_sprint_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    has_cycle BOOLEAN;
BEGIN
    WITH RECURSIVE dependency_path AS (
        SELECT
            task_id AS origin,
            dependency_task_id AS current_task,
            ARRAY[task_id, dependency_task_id]::BIGINT[] AS path,
            dependency_task_id = task_id AS cycle
        FROM task_dependencies
        WHERE sprint_id = p_sprint_id

        UNION ALL

        SELECT
            dp.origin,
            td.dependency_task_id,
            dp.path || td.dependency_task_id,
            td.dependency_task_id = ANY(dp.path)
        FROM dependency_path dp
        JOIN task_dependencies td
          ON td.sprint_id = p_sprint_id
         AND td.task_id = dp.current_task
        WHERE NOT dp.cycle
    )
    SELECT EXISTS (
        SELECT 1
        FROM dependency_path
        WHERE cycle
    )
    INTO has_cycle;

    IF has_cycle THEN
        RAISE EXCEPTION
            'Circular dependency detected in sprint %',
            p_sprint_id;
    END IF;
END;
$$;


-- Add a task dependency with cycle validation.

CREATE OR REPLACE FUNCTION add_task_dependency(
    p_sprint_id BIGINT,
    p_task_id BIGINT,
    p_dependency_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_task_id = p_dependency_id THEN
        RAISE EXCEPTION 'A task cannot depend on itself.';
    END IF;

    PERFORM 1
    FROM sprint_tasks
    WHERE sprint_id = p_sprint_id
      AND task_id IN (p_task_id, p_dependency_id);

    IF (
        SELECT COUNT(*)
        FROM sprint_tasks
        WHERE sprint_id = p_sprint_id
          AND task_id IN (p_task_id, p_dependency_id)
    ) <> 2 THEN
        RAISE EXCEPTION 'Invalid task or dependency ID.';
    END IF;

    INSERT INTO task_dependencies (
        sprint_id,
        task_id,
        dependency_task_id
    )
    VALUES (
        p_sprint_id,
        p_task_id,
        p_dependency_id
    );

    PERFORM validate_sprint_dependencies(p_sprint_id);
END;
$$;


-- Plan sprint tasks.
-- The procedure prioritizes higher-priority tasks.
-- Dependencies must already be planned.
-- Capacity is maintained separately for each assignee.

CREATE OR REPLACE PROCEDURE plan_sprint(
    p_sprint_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    task_record RECORD;
    remaining_capacity NUMERIC(12, 2);
    progress_made BOOLEAN;
    pending_count INTEGER;
BEGIN
    PERFORM 1
    FROM sprints
    WHERE sprint_id = p_sprint_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sprint does not exist: %', p_sprint_id;
    END IF;

    PERFORM validate_sprint_dependencies(p_sprint_id);

    -- Verify that the sprint has team members.
    IF NOT EXISTS (
        SELECT 1
        FROM team_members
        WHERE sprint_id = p_sprint_id
    ) THEN
        RAISE EXCEPTION 'Sprint has no team members.';
    END IF;

    -- Verify that all tasks have valid assignments.
    IF EXISTS (
        SELECT 1
        FROM sprint_tasks
        WHERE sprint_id = p_sprint_id
          AND status NOT IN ('BACKLOG', 'PLANNED')
    ) THEN
        RAISE EXCEPTION 'Invalid task status.';
    END IF;

    -- Reset previous planning results.
    UPDATE sprint_tasks
    SET status = 'BACKLOG'
    WHERE sprint_id = p_sprint_id;

    CREATE TEMP TABLE IF NOT EXISTS sprint_capacity (
        member_id BIGINT PRIMARY KEY,
        remaining NUMERIC(12, 2) NOT NULL
    ) ON COMMIT DROP;

    TRUNCATE TABLE sprint_capacity;

    INSERT INTO sprint_capacity(member_id, remaining)
    SELECT
        member_id,
        daily_capacity * s.working_days
    FROM team_members tm
    JOIN sprints s
      ON s.sprint_id = tm.sprint_id
    WHERE tm.sprint_id = p_sprint_id;

    LOOP
        progress_made := FALSE;

        FOR task_record IN
            SELECT
                t.task_id,
                t.estimate,
                t.assignee_id
            FROM sprint_tasks t
            JOIN sprint_capacity c
              ON c.member_id = t.assignee_id
            WHERE t.sprint_id = p_sprint_id
              AND t.status = 'BACKLOG'
              AND t.estimate <= c.remaining
              AND NOT EXISTS (
                  SELECT 1
                  FROM task_dependencies d
                  JOIN sprint_tasks dependency
                    ON dependency.sprint_id = d.sprint_id
                   AND dependency.task_id = d.dependency_task_id
                  WHERE d.sprint_id = p_sprint_id
                    AND d.task_id = t.task_id
                    AND dependency.status <> 'PLANNED'
              )
            ORDER BY
                t.priority DESC,
                t.estimate ASC,
                t.task_id ASC
        LOOP
            UPDATE sprint_tasks
            SET status = 'PLANNED'
            WHERE sprint_id = p_sprint_id
              AND task_id = task_record.task_id
              AND status = 'BACKLOG';

            IF FOUND THEN
                UPDATE sprint_capacity
                SET remaining = remaining - task_record.estimate
                WHERE member_id = task_record.assignee_id;

                progress_made := TRUE;
            END IF;
        END LOOP;

        SELECT COUNT(*)
        INTO pending_count
        FROM sprint_tasks
        WHERE sprint_id = p_sprint_id
          AND status = 'BACKLOG';

        EXIT WHEN pending_count = 0 OR NOT progress_made;
    END LOOP;
END;
$$;


-- Create example sprint.

INSERT INTO sprints (
    sprint_name,
    working_days,
    start_date,
    end_date
)
VALUES (
    'Sprint 01',
    10,
    CURRENT_DATE,
    CURRENT_DATE + 13
)
ON CONFLICT DO NOTHING;

-- Retrieve the example sprint ID.
-- This example assumes the first sprint is used.

DO $$
DECLARE
    v_sprint_id BIGINT;
    v_alice BIGINT;
    v_bob BIGINT;
    v_charlie BIGINT;
    v_existing_tasks INTEGER;
BEGIN
    SELECT sprint_id
    INTO v_sprint_id
    FROM sprints
    WHERE sprint_name = 'Sprint 01'
    ORDER BY sprint_id
    LIMIT 1;

    INSERT INTO team_members (
        sprint_id, member_name, daily_capacity
    )
    VALUES
        (v_sprint_id, 'Alice', 6),
        (v_sprint_id, 'Bob', 5),
        (v_sprint_id, 'Charlie', 4)
    ON CONFLICT (sprint_id, member_name) DO NOTHING;

    SELECT member_id INTO v_alice
    FROM team_members
    WHERE sprint_id = v_sprint_id
      AND member_name = 'Alice';

    SELECT member_id INTO v_bob
    FROM team_members
    WHERE sprint_id = v_sprint_id
      AND member_name = 'Bob';

    SELECT member_id INTO v_charlie
    FROM team_members
    WHERE sprint_id = v_sprint_id
      AND member_name = 'Charlie';

    INSERT INTO sprint_tasks (
        sprint_id,
        task_code,
        title,
        estimate,
        priority,
        assignee_id
    )
    VALUES
        (v_sprint_id, 'T001', 'Design API', 8, 5, v_alice),
        (v_sprint_id, 'T002', 'Implement API', 12, 5, v_bob),
        (v_sprint_id, 'T003', 'Create database schema', 10, 4, v_charlie),
        (v_sprint_id, 'T004', 'Write API tests', 6, 3, v_alice),
        (v_sprint_id, 'T005', 'Update documentation', 5, 2, v_bob)
    ON CONFLICT (sprint_id, task_code) DO NOTHING;

    SELECT task_id INTO v_existing_tasks
    FROM sprint_tasks
    WHERE sprint_id = v_sprint_id
      AND task_code = 'T001';

    PERFORM add_task_dependency(
        v_sprint_id,
        (SELECT task_id FROM sprint_tasks
         WHERE sprint_id = v_sprint_id AND task_code = 'T002'),
        v_existing_tasks
    );

    PERFORM add_task_dependency(
        v_sprint_id,
        (SELECT task_id FROM sprint_tasks
         WHERE sprint_id = v_sprint_id AND task_code = 'T004'),
        (SELECT task_id FROM sprint_tasks
         WHERE sprint_id = v_sprint_id AND task_code = 'T002')
    );
END;
$$;

-- Execute sprint planning.

CALL plan_sprint(
    (
        SELECT sprint_id
        FROM sprints
        WHERE sprint_name = 'Sprint 01'
        ORDER BY sprint_id
        LIMIT 1
    )
);

-- Sprint task report.

SELECT
    s.sprint_name,
    t.task_code,
    t.title,
    tm.member_name AS assignee,
    t.estimate,
    t.priority,
    t.status
FROM sprint_tasks t
JOIN sprints s
  ON s.sprint_id = t.sprint_id
JOIN team_members tm
  ON tm.member_id = t.assignee_id
WHERE s.sprint_name = 'Sprint 01'
ORDER BY
    t.status DESC,
    t.priority DESC,
    t.task_code;

-- Capacity report.

SELECT
    tm.member_name,
    tm.daily_capacity * s.working_days AS total_capacity,
    COALESCE(
        SUM(t.estimate) FILTER (WHERE t.status = 'PLANNED'),
        0
    ) AS planned_effort,
    tm.daily_capacity * s.working_days -
    COALESCE(
        SUM(t.estimate) FILTER (WHERE t.status = 'PLANNED'),
        0
    ) AS remaining_capacity
FROM team_members tm
JOIN sprints s
  ON s.sprint_id = tm.sprint_id
LEFT JOIN sprint_tasks t
  ON t.assignee_id = tm.member_id
 AND t.sprint_id = tm.sprint_id
WHERE s.sprint_name = 'Sprint 01'
GROUP BY
    tm.member_id,
    tm.member_name,
    tm.daily_capacity,
    s.working_days
ORDER BY tm.member_name;

-- Sprint summary.

SELECT
    s.sprint_name,
    COUNT(t.task_id) AS total_tasks,
    COUNT(t.task_id) FILTER (
        WHERE t.status = 'PLANNED'
    ) AS planned_tasks,
    COUNT(t.task_id) FILTER (
        WHERE t.status = 'BACKLOG'
    ) AS backlog_tasks,
    COALESCE(
        SUM(t.estimate) FILTER (
            WHERE t.status = 'PLANNED'
        ),
        0
    ) AS planned_effort
FROM sprints s
LEFT JOIN sprint_tasks t
  ON t.sprint_id = s.sprint_id
WHERE s.sprint_name = 'Sprint 01'
GROUP BY s.sprint_id, s.sprint_name;
