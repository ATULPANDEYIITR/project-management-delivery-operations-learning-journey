===============================================================================
SCRUM FRAMEWORK: INTRODUCTION TO SCRUM
JavaScript | Python | C++17 | Java 17 | PostgreSQL
===============================================================================

1. PROJECT OVERVIEW

This project introduces the Scrum framework through a searchable knowledge
catalog implemented independently in five programming languages.

Scrum is a lightweight framework that helps individuals and teams generate
value through adaptive solutions to complex problems.

It is based on empiricism and lean thinking.

The project provides a structured reference for understanding Scrum concepts,
accountabilities, events, artifacts, commitments, and values.

2. LEARNING OBJECTIVES

After studying this project, learners should understand:

- What Scrum is and why organizations use it.
- The foundations of empiricism.
- The three pillars of Scrum.
- The five Scrum values.
- Scrum Team accountabilities.
- Scrum events and their purposes.
- Scrum artifacts and their commitments.
- Keyword-based knowledge retrieval.
- How the same problem can be implemented in multiple languages.
- How relational databases organize and retrieve structured information.

3. SCRUM FRAMEWORK FUNDAMENTALS

3.1 What is Scrum?

Scrum is a lightweight framework that helps people and teams address complex
problems and deliver value through iterative and incremental work.

It provides a framework for:

- Transparency.
- Inspection.
- Adaptation.
- Collaboration.
- Continuous improvement.
- Incremental product delivery.

Scrum is not a complete project management methodology. It is a framework
within which different processes, techniques, and practices can be used.

3.2 Empiricism

Empiricism means that knowledge comes from experience and decisions are based
on observations.

It has three pillars:

A. Transparency

Work, progress, and important information should be visible and understood.

B. Inspection

Scrum artifacts and progress toward agreed goals should be inspected
frequently.

C. Adaptation

Processes and work should be adjusted when inspection identifies unacceptable
deviations.

3.3 Scrum Values

Scrum has five fundamental values:

1. Commitment
   Team members commit to achieving their goals and supporting each other.

2. Focus
   Team members focus on the work of the Sprint and Scrum Team goals.

3. Openness
   Team members and stakeholders are open about work and challenges.

4. Respect
   Team members respect each other as capable and independent individuals.

5. Courage
   Team members have the courage to do the right thing and address difficult
   problems.

4. SCRUM TEAM ACCOUNTABILITIES

The Scrum Team consists of three accountabilities.

4.1 Product Owner

Primary accountability:
Maximizing the value of the product.

Responsibilities:

- Developing and communicating the Product Goal.
- Creating and communicating Product Backlog items.
- Ordering Product Backlog items.
- Ensuring the Product Backlog is transparent and understood.

The Product Owner may delegate work but remains accountable.

4.2 Scrum Master

Primary accountability:
Establishing Scrum as defined in the Scrum Guide.

Responsibilities:

- Coaching team members.
- Supporting Scrum Team effectiveness.
- Helping remove impediments.
- Ensuring Scrum events take place and are productive.
- Supporting organizational adoption of Scrum.

4.3 Developers

Primary accountability:
Creating a usable Increment during each Sprint.

Responsibilities:

- Creating the Sprint Backlog.
- Maintaining quality through the Definition of Done.
- Adapting the plan toward the Sprint Goal.
- Holding each other accountable as professionals.

The Scrum Team is cross-functional and self-managing.

5. SCRUM EVENTS

Scrum defines five events.

5.1 Sprint

A Sprint is a fixed-length event of one month or less.

It contains all other Scrum events.

A new Sprint begins immediately after the previous Sprint concludes.

5.2 Sprint Planning

Purpose:
Initiates the Sprint by establishing the work to be performed.

Three topics:

- Why is this Sprint valuable?
- What can be done this Sprint?
- How will the chosen work get done?

Output:
Sprint Goal and Sprint Backlog.

5.3 Daily Scrum

Duration:
15 minutes.

Purpose:
Inspect progress toward the Sprint Goal and adapt the Sprint Backlog.

Participants:
Developers.

Frequency:
Every working day of the Sprint.

5.4 Sprint Review

Purpose:
Inspect the Sprint outcome and determine future adaptations.

Participants:
Scrum Team and stakeholders.

It is a working session, not simply a demonstration.

5.5 Sprint Retrospective

Purpose:
Plan ways to increase quality and effectiveness.

The Scrum Team examines:

- Individuals and interactions.
- Processes.
- Tools.
- Definition of Done.
- Opportunities for improvement.

6. SCRUM ARTIFACTS AND COMMITMENTS

Scrum has three artifacts and three corresponding commitments.

Artifact              Commitment
----------------------------------------------
Product Backlog       Product Goal
Sprint Backlog        Sprint Goal
Increment             Definition of Done

6.1 Product Backlog

An emergent, ordered list of what is needed to improve the product.

Its commitment is the Product Goal.

6.2 Sprint Backlog

Contains:

- Sprint Goal.
- Selected Product Backlog items.
- Actionable delivery plan.

Its commitment is the Sprint Goal.

6.3 Increment

A concrete stepping stone toward the Product Goal.

An Increment must be usable and meet the Definition of Done.

Its commitment is the Definition of Done.

7. SPRINT WORKFLOW

A simplified Scrum workflow:

Product Goal
    |
    v
Product Backlog
    |
    v
Sprint Planning
    |
    v
Sprint Goal and Sprint Backlog
    |
    v
Sprint Execution
    |
    +------ Daily Scrum
    |
    v
Usable Increment
    |
    v
Sprint Review
    |
    v
Sprint Retrospective
    |
    v
Next Sprint

This cycle supports continuous inspection, adaptation, and improvement.

8. PROJECT ARCHITECTURE

The project contains six independent deliverables.

A. Python

File: scrum.py

Features:
- Dataclasses for structured Scrum concepts.
- Case-insensitive keyword search.
- Interactive terminal interface.
- Command-line search.
- Input validation.
- Exception handling.

B. JavaScript

File: scrum.js

Features:
- Native JavaScript objects.
- Array filtering.
- Readline-based interactive interface.
- Command-line arguments.
- Input validation.
- Error handling.

C. C++17

File: scrum.cpp

Features:
- Struct-based data modeling.
- STL vector for knowledge storage.
- Map for category statistics.
- String-based searching.
- Exception handling.
- Command-line execution.

D. Java 17

File: ScrumIntroduction.java

Features:
- Java records for immutable concepts.
- List-based knowledge storage.
- Stream-compatible collection design.
- LinkedHashMap for category statistics.
- Scanner-based interactive interface.
- Exception handling.

E. PostgreSQL

File: scrum.sql

Features:
- Dedicated database schema.
- Relational category and concept tables.
- Primary and foreign keys.
- Unique constraints.
- Check constraints.
- Search function.
- Knowledge catalog view.
- Category statistics view.
- GIN full-text search index.
- Transaction-based initialization.

F. README

File: README.md

Provides project documentation, execution instructions, architecture,
validation, and complexity analysis.

9. EXECUTION INSTRUCTIONS

9.1 Python

Requirements:
Python 3.10 or later.

Run:

    python scrum.py

Search directly:

    python scrum.py --search events

Other examples:

    python scrum.py --search "Product Owner"

    python scrum.py --search courage

9.2 JavaScript

Requirements:
Node.js 18 or later.

Run:

    node scrum.js

Search directly:

    node scrum.js --search events

Other examples:

    node scrum.js --search "Product Owner"

    node scrum.js --search courage

9.3 C++17

Requirements:
A compiler supporting C++17, such as GCC or Clang.

Compile:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic scrum.cpp -o scrum

Run:

    ./scrum

Search directly:

    ./scrum --search events

Windows execution:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic scrum.cpp -o scrum.exe

    .\scrum.exe --search events

9.4 Java 17

Requirements:
Java Development Kit 17 or later.

Compile:

    javac ScrumIntroduction.java

Run:

    java ScrumIntroduction

Search directly:

    java ScrumIntroduction --search events

Other examples:

    java ScrumIntroduction --search "Product Owner"

9.5 PostgreSQL

Requirements:
PostgreSQL 14 or later.

Create a database:

    createdb scrum_learning_db

Execute the SQL script:

    psql -d scrum_learning_db -v ON_ERROR_STOP=1 -f scrum.sql

Open the PostgreSQL terminal:

    psql -d scrum_learning_db

Search concepts:

    SELECT * FROM scrum_learning.search_scrum_concepts('events');

Display all concepts:

    SELECT * FROM scrum_learning.scrum_knowledge_catalog;

Display category statistics:

    SELECT * FROM scrum_learning.scrum_category_statistics;

10. INPUT VALIDATION

All implementations enforce the following rules:

- Search input must be a string.
- Search input cannot exceed 100 characters.
- Leading and trailing whitespace is removed.
- Empty search input returns all concepts.
- Searches are case-insensitive.
- Missing search results are handled without crashing.
- Invalid command-line arguments are rejected.

The PostgreSQL implementation additionally enforces:

- Non-null category relationships.
- Unique category names.
- Unique concept names within each category.
- Non-empty concept names.
- Non-empty descriptions.
- Non-empty details.
- Foreign key integrity.
- Transaction-based initialization.

11. ERROR HANDLING

Python:
- ValueError handling.
- KeyboardInterrupt handling.
- EOF handling.
- Non-zero exit codes for errors and missing results.

JavaScript:
- TypeError and RangeError validation.
- Readline interface handling.
- Command-line argument validation.
- Process exit codes.

C++17:
- std::invalid_argument.
- Standard exception handling.
- Input stream failure handling.
- Command-line validation.

Java 17:
- IllegalArgumentException.
- Scanner input validation.
- Command-line argument validation.
- Controlled process termination.

PostgreSQL:
- SQL constraints.
- Foreign key validation.
- Explicit exceptions in the search function.
- Transaction rollback on execution failure.

12. SECURITY CONSIDERATIONS

- The implementations do not execute user-supplied code.
- Search input is treated strictly as text.
- No dynamic SQL is constructed from user input.
- PostgreSQL search uses a parameterized function interface.
- Database constraints protect data integrity.
- No external network connection is required.
- No third-party dependencies are required for the four application programs.

For production database deployments, use a dedicated database role with
least-privilege permissions rather than running the application as a
database superuser.

13. COMPLEXITY ANALYSIS

Let:

N = Total number of Scrum concepts.
L = Average searchable text length per concept.
K = Number of matching concepts.

13.1 Search Complexity

Python:
Time: O(N × L)
Additional space: O(K)

JavaScript:
Time: O(N × L)
Additional space: O(K)

C++17:
Time: O(N × L)
Additional space: O(K)

Java 17:
Time: O(N × L)
Additional space: O(K)

The implementations perform case-insensitive linear searches over the
knowledge catalog.

13.2 Category Statistics

Time: O(N)
Space: O(C)

Where C is the number of categories.

13.3 PostgreSQL

The concept and category tables use indexed relational lookups.

The GIN index supports PostgreSQL full-text search expressions.

The supplied search function uses case-insensitive substring matching for
consistency with the application implementations. Its substring predicates
do not automatically use the full-text GIN index.

For larger datasets, full-text search can be implemented using the indexed
to_tsvector expression and plainto_tsquery or websearch_to_tsquery.

14. TESTING SCENARIOS

Test the following inputs in each implementation:

Test 1:
Input: events
Expected: Sprint, Sprint Planning, Daily Scrum, Sprint Review, Sprint Retrospective.

Test 2:
Input: Product Owner
Expected: Product Owner-related concept.

Test 3:
Input: courage
Expected: Courage.

Test 4:
Input: VALUES
Expected: All concepts belonging to the Values category.

Test 5:
Input: unknownconcept
Expected: No matching concepts found.

Test 6:
Input: empty string
Expected: All 25 concepts.

Test 7:
Input: 101-character search term
Expected: Validation error.

Test 8:
Input: whitespace-only search term
Expected: All 25 concepts.

15. IMPORTANT SCRUM DISTINCTIONS

- Scrum Master is an accountability, not simply a project manager.
- Product Owner is accountable for maximizing product value.
- Developers are accountable for creating a usable Increment.
- Daily Scrum is primarily for Developers.
- Sprint Review is a collaborative inspection of the outcome.
- Sprint Retrospective focuses on improving team effectiveness.
- Product Backlog and Sprint Backlog are different artifacts.
- Definition of Done is a commitment, not a Scrum event.
- Sprint Goal provides a shared objective for the Sprint.
- Scrum does not prescribe a specific task estimation technique.
- Scrum does not require a particular software development methodology.

16. OFFICIAL REFERENCE

The Scrum Guide:

https://scrumguides.org/scrum-guide.html

The Scrum Guide should be treated as the primary reference for understanding
the framework and its formal terminology.

17. EXPECTED PROJECT OUTCOME

After executing this project, learners should be able to:

- Explain the Scrum framework.
- Identify the three Scrum pillars.
- Describe the five Scrum values.
- Differentiate the three Scrum Team accountabilities.
- Explain all five Scrum events.
- Identify the three Scrum artifacts.
- Associate each artifact with its commitment.
- Search and retrieve Scrum knowledge.
- Compare native implementations across five technologies.
- Understand basic data modeling and relational database design.

===============================================================================
END OF PROJECT DOCUMENTATION
===============================================================================
