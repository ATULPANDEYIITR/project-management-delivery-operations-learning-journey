/*
===============================================================================
SCRUM FRAMEWORK: INTRODUCTION TO SCRUM
PostgreSQL 14+

Purpose:
Create a structured and searchable Scrum knowledge catalog.

Features:
1. Scrum concept storage.
2. Category-based classification.
3. Input validation.
4. Full-text keyword searching.
5. Category statistics.
6. Data integrity constraints.
===============================================================================
*/

BEGIN;

CREATE SCHEMA IF NOT EXISTS scrum_learning;

SET search_path TO scrum_learning, public;

-- ============================================================================
-- 1. CATEGORY TABLE
-- ============================================================================

CREATE TABLE IF NOT EXISTS scrum_categories (
    category_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_name VARCHAR(50) NOT NULL UNIQUE,
    description TEXT NOT NULL,

    CONSTRAINT category_name_not_empty
        CHECK (LENGTH(TRIM(category_name)) > 0),

    CONSTRAINT category_description_not_empty
        CHECK (LENGTH(TRIM(description)) > 0)
);

-- ============================================================================
-- 2. SCRUM KNOWLEDGE TABLE
-- ============================================================================

CREATE TABLE IF NOT EXISTS scrum_concepts (
    concept_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    category_id BIGINT NOT NULL,

    concept_name VARCHAR(100) NOT NULL,

    description TEXT NOT NULL,

    details TEXT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_scrum_category
        FOREIGN KEY (category_id)
        REFERENCES scrum_categories(category_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT unique_concept_per_category
        UNIQUE (category_id, concept_name),

    CONSTRAINT concept_name_not_empty
        CHECK (LENGTH(TRIM(concept_name)) > 0),

    CONSTRAINT concept_description_not_empty
        CHECK (LENGTH(TRIM(description)) > 0),

    CONSTRAINT concept_details_not_empty
        CHECK (LENGTH(TRIM(details)) > 0)
);

-- ============================================================================
-- 3. INSERT CATEGORIES
-- ============================================================================

INSERT INTO scrum_categories (
    category_name,
    description
)
VALUES
(
    'Foundation',
    'Fundamental principles and foundations of Scrum.'
),
(
    'Accountabilities',
    'Responsibilities and accountabilities within the Scrum Team.'
),
(
    'Events',
    'Time-boxed events that structure Scrum activities.'
),
(
    'Artifacts',
    'Key work representations used by the Scrum Team.'
),
(
    'Commitments',
    'Commitments associated with Scrum artifacts.'
),
(
    'Values',
    'Five values that guide Scrum Team behavior.'
)
ON CONFLICT (category_name) DO UPDATE
SET description = EXCLUDED.description;

-- ============================================================================
-- 4. INSERT SCRUM CONCEPTS
-- ============================================================================

INSERT INTO scrum_concepts (
    category_id,
    concept_name,
    description,
    details
)
SELECT
    c.category_id,
    v.concept_name,
    v.description,
    v.details
FROM (
    VALUES

    (
        'Foundation',
        'Scrum Framework',
        'Scrum is a lightweight framework for generating value through adaptive solutions to complex problems.',
        'Scrum uses an iterative and incremental approach based on empiricism and lean thinking.'
    ),

    (
        'Foundation',
        'Empiricism',
        'Knowledge comes from experience and decisions are based on observations.',
        'Empiricism is supported by transparency, inspection, and adaptation.'
    ),

    (
        'Foundation',
        'Transparency',
        'The process and work must be visible to those performing the work and those receiving it.',
        'Common standards and shared understanding support transparency.'
    ),

    (
        'Foundation',
        'Inspection',
        'Scrum artifacts and progress toward agreed goals must be inspected frequently.',
        'Inspection helps identify undesirable deviations.'
    ),

    (
        'Foundation',
        'Adaptation',
        'Processes and work must be adjusted when inspection identifies unacceptable deviations.',
        'Adaptation should happen as quickly as possible.'
    ),

    (
        'Accountabilities',
        'Product Owner',
        'The Product Owner is accountable for maximizing the value of the product.',
        'Responsibilities include developing and communicating the Product Goal, managing Product Backlog items, and ordering the Product Backlog.'
    ),

    (
        'Accountabilities',
        'Scrum Master',
        'The Scrum Master is accountable for establishing Scrum as defined in the Scrum Guide.',
        'The Scrum Master supports Scrum Team effectiveness, coaching, impediment removal, and organizational adoption of Scrum.'
    ),

    (
        'Accountabilities',
        'Developers',
        'Developers are the people in the Scrum Team committed to creating any aspect of a usable Increment each Sprint.',
        'They create the Sprint Backlog, establish quality through the Definition of Done, and adapt their plan toward the Sprint Goal.'
    ),

    (
        'Accountabilities',
        'Scrum Team',
        'The Scrum Team consists of one Scrum Master, one Product Owner, and Developers.',
        'It is cross-functional and self-managing, with no internal sub-teams or hierarchies.'
    ),

    (
        'Events',
        'Sprint',
        'A Sprint is a fixed-length event of one month or less that contains all other Scrum events.',
        'A new Sprint starts immediately after the previous Sprint concludes.'
    ),

    (
        'Events',
        'Sprint Planning',
        'Sprint Planning initiates the Sprint by defining why the Sprint is valuable, what can be done, and how the work will be accomplished.',
        'The entire Scrum Team collaborates to establish the Sprint Goal and Sprint Backlog.'
    ),

    (
        'Events',
        'Daily Scrum',
        'A 15-minute event for Developers to inspect progress toward the Sprint Goal and adapt the Sprint Backlog.',
        'It is held every working day of the Sprint. Developers choose its structure and techniques.'
    ),

    (
        'Events',
        'Sprint Review',
        'The Scrum Team and stakeholders inspect the Sprint outcome and determine future adaptations.',
        'It is a working session, not merely a presentation.'
    ),

    (
        'Events',
        'Sprint Retrospective',
        'The Scrum Team inspects how the last Sprint went regarding individuals, interactions, processes, tools, and the Definition of Done.',
        'The team identifies improvements to increase quality and effectiveness.'
    ),

    (
        'Artifacts',
        'Product Backlog',
        'An emergent, ordered list of what is needed to improve the product.',
        'Its commitment is the Product Goal.'
    ),

    (
        'Artifacts',
        'Sprint Backlog',
        'The Sprint Goal, selected Product Backlog items, and an actionable plan for delivering the Increment.',
        'It is created by and for the Developers. Its commitment is the Sprint Goal.'
    ),

    (
        'Artifacts',
        'Increment',
        'A concrete stepping stone toward the Product Goal.',
        'An Increment must be usable and meet the Definition of Done. Multiple Increments may be created during a Sprint.'
    ),

    (
        'Commitments',
        'Product Goal',
        'Describes a future state of the product that serves as a target for the Scrum Team to plan against.',
        'It is the commitment associated with the Product Backlog.'
    ),

    (
        'Commitments',
        'Sprint Goal',
        'The single objective for the Sprint.',
        'It is the commitment associated with the Sprint Backlog and provides flexibility in the exact work needed.'
    ),

    (
        'Commitments',
        'Definition of Done',
        'A formal description of the state of the Increment when it meets the quality measures required for the product.',
        'It is the commitment associated with the Increment.'
    ),

    (
        'Values',
        'Commitment',
        'Scrum Team members commit to achieving their goals and supporting each other.',
        'One of the five Scrum values.'
    ),

    (
        'Values',
        'Focus',
        'Everyone focuses on the work of the Sprint and the goals of the Scrum Team.',
        'One of the five Scrum values.'
    ),

    (
        'Values',
        'Openness',
        'The Scrum Team and stakeholders are open about work and challenges.',
        'One of the five Scrum values.'
    ),

    (
        'Values',
        'Respect',
        'Scrum Team members respect each other as capable and independent people.',
        'One of the five Scrum values.'
    ),

    (
        'Values',
        'Courage',
        'Scrum Team members have the courage to do the right thing and work on difficult problems.',
        'One of the five Scrum values.'
    )

) AS v(category_name, concept_name, description, details)

JOIN scrum_categories c
    ON c.category_name = v.category_name

ON CONFLICT (category_id, concept_name)
DO UPDATE SET
    description = EXCLUDED.description,
    details = EXCLUDED.details;

-- ============================================================================
-- 5. PERFORMANCE INDEXES
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_scrum_concepts_category
    ON scrum_concepts(category_id);

CREATE INDEX IF NOT EXISTS idx_scrum_concepts_name
    ON scrum_concepts(LOWER(concept_name));

CREATE INDEX IF NOT EXISTS idx_scrum_concepts_search
    ON scrum_concepts
    USING GIN (
        TO_TSVECTOR(
            'english',
            concept_name || ' ' || description || ' ' || details
        )
    );

-- ============================================================================
-- 6. KNOWLEDGE CATALOG VIEW
-- ============================================================================

CREATE OR REPLACE VIEW scrum_knowledge_catalog AS
SELECT
    sc.concept_id,
    cat.category_name,
    sc.concept_name,
    sc.description,
    sc.details,
    sc.created_at
FROM scrum_concepts sc
JOIN scrum_categories cat
    ON cat.category_id = sc.category_id;

-- ============================================================================
-- 7. VALIDATED SEARCH FUNCTION
-- ============================================================================

CREATE OR REPLACE FUNCTION search_scrum_concepts(
    p_keyword TEXT DEFAULT ''
)
RETURNS TABLE (
    concept_id BIGINT,
    category_name VARCHAR(50),
    concept_name VARCHAR(100),
    description TEXT,
    details TEXT
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_keyword TEXT;
BEGIN
    IF p_keyword IS NULL THEN
        RAISE EXCEPTION 'Search keyword cannot be NULL.'
            USING ERRCODE = '22004';
    END IF;

    v_keyword := BTRIM(p_keyword);

    IF LENGTH(v_keyword) > 100 THEN
        RAISE EXCEPTION
            'Search keyword cannot exceed 100 characters.'
            USING ERRCODE = '22001';
    END IF;

    RETURN QUERY
    SELECT
        catalog.concept_id,
        catalog.category_name,
        catalog.concept_name,
        catalog.description,
        catalog.details
    FROM scrum_knowledge_catalog catalog
    WHERE
        v_keyword = ''
        OR catalog.category_name ILIKE '%' || v_keyword || '%'
        OR catalog.concept_name ILIKE '%' || v_keyword || '%'
        OR catalog.description ILIKE '%' || v_keyword || '%'
        OR catalog.details ILIKE '%' || v_keyword || '%'
    ORDER BY
        catalog.category_name,
        catalog.concept_name;
END;
$$;

-- ============================================================================
-- 8. CATEGORY STATISTICS
-- ============================================================================

CREATE OR REPLACE VIEW scrum_category_statistics AS
SELECT
    cat.category_name,
    COUNT(sc.concept_id) AS total_concepts
FROM scrum_categories cat
LEFT JOIN scrum_concepts sc
    ON sc.category_id = cat.category_id
GROUP BY
    cat.category_id,
    cat.category_name
ORDER BY
    cat.category_name;

-- ============================================================================
-- 9. EXECUTION EXAMPLES
-- ============================================================================

-- Display all Scrum concepts.
SELECT *
FROM search_scrum_concepts('');

-- Search for Scrum events.
SELECT *
FROM search_scrum_concepts('events');

-- Search for Product Owner responsibilities.
SELECT *
FROM search_scrum_concepts('Product Owner');

-- Search for Scrum values.
SELECT *
FROM search_scrum_concepts('courage');

-- Display category statistics.
SELECT *
FROM scrum_category_statistics;

-- Display all categories.
SELECT *
FROM scrum_categories
ORDER BY category_name;

COMMIT;
