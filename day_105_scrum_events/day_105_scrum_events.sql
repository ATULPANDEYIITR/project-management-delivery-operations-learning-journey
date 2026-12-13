/*
 * PROJECT: Understanding Scrum Roles
 * DATABASE: PostgreSQL 14+
 *
 * Purpose:
 * Maintain a searchable reference of the three Scrum accountabilities.
 * Provide role lookup, comparison, and a five-question knowledge assessment.
 *
 * Run:
 * psql -U postgres -d scrum_learning -f scrum_roles.sql
 */

BEGIN;

CREATE SCHEMA IF NOT EXISTS scrum_learning;

SET search_path TO scrum_learning, public;

-- ============================================================
-- 1. ACCOUNTABILITY MASTER TABLE
-- ============================================================

CREATE TABLE IF NOT EXISTS scrum_accountabilities (
    accountability_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    accountability_code VARCHAR(30) NOT NULL UNIQUE,

    accountability_name VARCHAR(50) NOT NULL UNIQUE,

    purpose TEXT NOT NULL,

    responsibilities TEXT[] NOT NULL,

    key_decisions TEXT[] NOT NULL,

    boundaries TEXT[] NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_accountability_code CHECK (
        accountability_code IN (
            'product_owner',
            'scrum_master',
            'developers'
        )
    ),

    CONSTRAINT valid_responsibilities CHECK (
        cardinality(responsibilities) > 0
    ),

    CONSTRAINT valid_decisions CHECK (
        cardinality(key_decisions) > 0
    ),

    CONSTRAINT valid_boundaries CHECK (
        cardinality(boundaries) > 0
    ),

    CONSTRAINT valid_purpose CHECK (
        length(trim(purpose)) > 0
    )
);

-- ============================================================
-- 2. SEED SCRUM ACCOUNTABILITIES
-- ============================================================

INSERT INTO scrum_accountabilities (
    accountability_code,
    accountability_name,
    purpose,
    responsibilities,
    key_decisions,
    boundaries
)
VALUES

(
    'product_owner',
    'Product Owner',
    'Maximize the value of the product resulting from the Scrum Team work.',
    ARRAY[
        'Develop and communicate the Product Goal.',
        'Create and clearly communicate Product Backlog items.',
        'Order Product Backlog items.',
        'Ensure the Product Backlog is transparent and understood.',
        'Represent product value and stakeholder needs.'
    ],
    ARRAY[
        'Product Goal',
        'Product Backlog ordering',
        'Product priorities'
    ],
    ARRAY[
        'Does not independently assign tasks to Developers.',
        'Does not dictate how Developers implement the work.',
        'Remains accountable for Product Backlog management.'
    ]
),

(
    'scrum_master',
    'Scrum Master',
    'Establish Scrum as defined in the Scrum Guide and improve Scrum Team effectiveness.',
    ARRAY[
        'Coach team members in self-management and cross-functionality.',
        'Help establish effective Scrum practices.',
        'Remove or facilitate the removal of impediments.',
        'Ensure Scrum events are productive and effective.',
        'Support the Product Owner in Product Backlog management.',
        'Help the organization adopt Scrum.'
    ],
    ARRAY[
        'Facilitation approaches',
        'Coaching interventions',
        'Impediment removal strategies',
        'Ways to improve Scrum effectiveness'
    ],
    ARRAY[
        'Is not the traditional project manager.',
        'Does not assign tasks to Developers.',
        'Does not own the Product Backlog.',
        'Does not replace Product Owner accountability.'
    ]
),

(
    'developers',
    'Developers',
    'Create a usable Increment every Sprint.',
    ARRAY[
        'Create a plan for the Sprint through the Sprint Backlog.',
        'Ensure quality by adhering to the Definition of Done.',
        'Adapt their plan every day toward the Sprint Goal.',
        'Hold each other accountable as professionals.',
        'Create an Increment that meets the Definition of Done.',
        'Collaborate with the Product Owner when necessary.'
    ],
    ARRAY[
        'How to accomplish the Sprint work',
        'Technical implementation',
        'Sprint Backlog adjustments',
        'Work distribution within Developers'
    ],
    ARRAY[
        'Do not operate under a traditional task-assignment hierarchy.',
        'Do not compromise the Definition of Done.',
        'Do not allow changes to reduce Sprint Goal quality.',
        'Remain accountable for creating a usable Increment.'
    ]
)

ON CONFLICT (accountability_code)
DO UPDATE SET
    accountability_name = EXCLUDED.accountability_name,
    purpose = EXCLUDED.purpose,
    responsibilities = EXCLUDED.responsibilities,
    key_decisions = EXCLUDED.key_decisions,
    boundaries = EXCLUDED.boundaries;

-- ============================================================
-- 3. ROLE ALIASES
-- ============================================================

CREATE TABLE IF NOT EXISTS accountability_aliases (
    alias VARCHAR(50) PRIMARY KEY,

    accountability_code VARCHAR(30) NOT NULL
        REFERENCES scrum_accountabilities(accountability_code)
        ON DELETE CASCADE
);

INSERT INTO accountability_aliases (
    alias,
    accountability_code
)
VALUES
    ('po', 'product_owner'),
    ('product owner', 'product_owner'),
    ('product_owner', 'product_owner'),
    ('sm', 'scrum_master'),
    ('scrum master', 'scrum_master'),
    ('scrum_master', 'scrum_master'),
    ('developer', 'developers'),
    ('developers', 'developers'),
    ('dev', 'developers'),
    ('devs', 'developers')
ON CONFLICT (alias)
DO UPDATE SET
    accountability_code = EXCLUDED.accountability_code;

-- ============================================================
-- 4. KNOWLEDGE ASSESSMENT TABLES
-- ============================================================

CREATE TABLE IF NOT EXISTS scrum_quiz_questions (
    question_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    question_text TEXT NOT NULL UNIQUE,

    option_a TEXT NOT NULL,
    option_b TEXT NOT NULL,
    option_c TEXT NOT NULL,

    correct_answer CHAR(1) NOT NULL,

    explanation TEXT NOT NULL,

    CONSTRAINT valid_answer CHECK (
        correct_answer IN ('A', 'B', 'C')
    ),

    CONSTRAINT nonempty_question CHECK (
        length(trim(question_text)) > 0
    )
);

INSERT INTO scrum_quiz_questions (
    question_text,
    option_a,
    option_b,
    option_c,
    correct_answer,
    explanation
)
VALUES
(
    'Who is accountable for maximizing product value?',
    'Scrum Master',
    'Product Owner',
    'Developers',
    'B',
    'The Product Owner is accountable for maximizing product value.'
),
(
    'Who establishes Scrum as defined in the Scrum Guide?',
    'Scrum Master',
    'Product Owner',
    'Developers',
    'A',
    'The Scrum Master is accountable for establishing Scrum.'
),
(
    'Who creates the Sprint Backlog plan?',
    'Product Owner',
    'Scrum Master',
    'Developers',
    'C',
    'Developers create the Sprint Backlog plan.'
),
(
    'Who is accountable for Product Backlog management?',
    'Product Owner',
    'Scrum Master',
    'Stakeholders',
    'A',
    'The Product Owner is accountable for Product Backlog management.'
),
(
    'Who adheres to the Definition of Done?',
    'Product Owner only',
    'Scrum Master only',
    'Developers',
    'C',
    'Developers adhere to the Definition of Done.'
)
ON CONFLICT (question_text)
DO UPDATE SET
    option_a = EXCLUDED.option_a,
    option_b = EXCLUDED.option_b,
    option_c = EXCLUDED.option_c,
    correct_answer = EXCLUDED.correct_answer,
    explanation = EXCLUDED.explanation;

-- ============================================================
-- 5. ROLE LOOKUP FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION get_scrum_accountability(
    p_role TEXT
)
RETURNS TABLE (
    accountability_name VARCHAR,
    purpose TEXT,
    responsibilities TEXT[],
    key_decisions TEXT[],
    boundaries TEXT[]
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_role TEXT;
    v_code VARCHAR(30);
BEGIN
    IF p_role IS NULL OR length(trim(p_role)) = 0 THEN
        RAISE EXCEPTION 'Role name cannot be empty.'
            USING ERRCODE = '22023';
    END IF;

    v_role := lower(
        regexp_replace(
            trim(p_role),
            '[-[:space:]]+',
            ' ',
            'g'
        )
    );

    SELECT a.accountability_code
    INTO v_code
    FROM accountability_aliases a
    WHERE a.alias = v_role;

    IF v_code IS NULL THEN
        RAISE EXCEPTION
            'Invalid role. Choose Product Owner, Scrum Master, or Developers.'
            USING ERRCODE = '22023';
    END IF;

    RETURN QUERY
    SELECT
        s.accountability_name,
        s.purpose,
        s.responsibilities,
        s.key_decisions,
        s.boundaries
    FROM scrum_accountabilities s
    WHERE s.accountability_code = v_code;
END;
$$;

-- ============================================================
-- 6. ALL ACCOUNTABILITIES VIEW
-- ============================================================

CREATE OR REPLACE VIEW scrum_accountability_overview AS
SELECT
    accountability_id,
    accountability_code,
    accountability_name,
    purpose,
    responsibilities,
    key_decisions,
    boundaries,
    created_at
FROM scrum_accountabilities;

-- ============================================================
-- 7. ROLE COMPARISON VIEW
-- ============================================================

CREATE OR REPLACE VIEW scrum_role_comparison AS
SELECT
    'Primary focus'::TEXT AS comparison_area,
    'Product value'::TEXT AS product_owner,
    'Scrum effectiveness'::TEXT AS scrum_master,
    'Usable Increment'::TEXT AS developers

UNION ALL

SELECT
    'Main accountability',
    'Product Backlog',
    'Scrum framework',
    'Sprint work'

UNION ALL

SELECT
    'Product Goal',
    'Develops and communicates',
    'Coaches and supports',
    'Works toward it'

UNION ALL

SELECT
    'Sprint Backlog',
    'Collaborates',
    'Facilitates when needed',
    'Creates and adapts'

UNION ALL

SELECT
    'Definition of Done',
    'Understands',
    'Supports adherence',
    'Adheres';

-- ============================================================
-- 8. QUIZ EVALUATION FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION evaluate_scrum_answer(
    p_question_id INTEGER,
    p_answer TEXT
)
RETURNS TABLE (
    is_correct BOOLEAN,
    correct_answer CHAR(1),
    explanation TEXT
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_answer CHAR(1);
BEGIN
    IF p_question_id IS NULL OR p_question_id <= 0 THEN
        RAISE EXCEPTION 'Question ID must be a positive integer.'
            USING ERRCODE = '22023';
    END IF;

    IF p_answer IS NULL OR upper(trim(p_answer)) NOT IN ('A', 'B', 'C') THEN
        RAISE EXCEPTION 'Answer must be A, B, or C.'
            USING ERRCODE = '22023';
    END IF;

    RETURN QUERY
    SELECT
        q.correct_answer = upper(trim(p_answer))::CHAR(1),
        q.correct_answer,
        q.explanation
    FROM scrum_quiz_questions q
    WHERE q.question_id = p_question_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Question ID % does not exist.', p_question_id
            USING ERRCODE = '22023';
    END IF;
END;
$$;

COMMIT;

-- ============================================================
-- 9. EXECUTION EXAMPLES
-- ============================================================

-- Display all Scrum accountabilities:
SELECT *
FROM scrum_accountability_overview
ORDER BY accountability_id;

-- Display Product Owner information:
SELECT *
FROM get_scrum_accountability('po');

-- Display Scrum Master information:
SELECT *
FROM get_scrum_accountability('scrum master');

-- Display Developers information:
SELECT *
FROM get_scrum_accountability('developers');

-- Compare all three accountabilities:
SELECT *
FROM scrum_role_comparison;

-- Display quiz questions without exposing correct answers:
SELECT
    question_id,
    question_text,
    option_a,
    option_b,
    option_c
FROM scrum_quiz_questions
ORDER BY question_id;

-- Evaluate an answer:
SELECT *
FROM evaluate_scrum_answer(1, 'B');

-- Count registered accountabilities:
SELECT COUNT(*) AS total_accountabilities
FROM scrum_accountabilities;

-- Count quiz questions:
SELECT COUNT(*) AS total_quiz_questions
FROM scrum_quiz_questions;
