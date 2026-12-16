# Sprint Planning System

## 1. Problem Statement

Sprint planning is the process of selecting and organizing development work for a defined iteration.

A software development team must determine:

- Which tasks should be included in a sprint.
- How much work each team member can complete.
- Which tasks have the highest priority.
- Which tasks depend on other tasks.
- Whether the selected work fits within available capacity.
- Which tasks should remain in the backlog.

This project implements a sprint planning system using Python, JavaScript, C++17, Java 17, and PostgreSQL.

All five implementations solve the same underlying problem independently.

## 2. Core Objectives

The system provides:

1. Sprint creation.
2. Working-day configuration.
3. Team member registration.
4. Individual capacity calculation.
5. Task creation.
6. Task estimation.
7. Priority-based task selection.
8. Dependency validation.
9. Circular dependency detection.
10. Capacity-aware task allocation.
11. Backlog management.
12. Sprint planning reports.

## 3. Planning Model

### Sprint Capacity

Each team member has a daily work capacity.

Total individual capacity is:

    Member Capacity = Daily Capacity × Working Days

Total sprint capacity is:

    Sprint Capacity = Sum of Individual Capacities

For example:

| Member | Daily Capacity | Working Days | Total Capacity |
|---|---:|---:|---:|
| Alice | 6 | 10 | 60 |
| Bob | 5 | 10 | 50 |
| Charlie | 4 | 10 | 40 |

Total team capacity:

    60 + 50 + 40 = 150 units

Capacity represents estimated productive effort, not guaranteed delivery.

### Task Priority

Tasks use a priority scale:

| Priority | Meaning |
|---|---|
| 5 | Critical |
| 4 | High |
| 3 | Medium |
| 2 | Low |
| 1 | Very Low |

The planner considers higher-priority tasks first.

Tasks with equal priority are ordered by smaller estimates and then task ID.

### Task Dependencies

A task can depend on another task.

For example:

    T001: Design API
    T002: Implement API
    T004: Write API tests

Dependencies:

    T002 depends on T001
    T004 depends on T002

A dependent task can only be planned after its prerequisite has been planned.

Circular dependencies are rejected.

### Task Allocation

The allocation algorithm:

1. Validates all team members and tasks.
2. Checks that every dependency exists.
3. Detects dependency cycles.
4. Calculates individual team capacities.
5. Sorts tasks by priority, estimate, and ID.
6. Checks whether task dependencies are satisfied.
7. Checks the assigned member's remaining capacity.
8. Allocates eligible tasks.
9. Repeats until no further tasks can be allocated.
10. Reports unplanned tasks.

Tasks that cannot be allocated remain in the backlog.

## 4. Project Structure

Suggested project structure:

    sprint-planning/
    |
    |-- python/
    |   |-- sprint_planning.py
    |
    |-- javascript/
    |   |-- sprint_planning.js
    |
    |-- cpp/
    |   |-- sprint_planning.cpp
    |
    |-- java/
    |   |-- SprintPlanning.java
    |
    |-- sql/
    |   |-- sprint_planning.sql
    |
    |-- README.md

## 5. Implementation Details

### Python

Technologies:

- Python 3
- Dataclasses
- Type annotations
- Dictionaries and sets
- JSON serialization

Key components:

- Task
- TeamMember
- SprintPlanner

The implementation uses dictionaries for task and member lookup and sets for tracking planned tasks and dependencies.

### JavaScript

Technologies:

- Node.js
- ES6 classes
- Map
- Set
- Array sorting
- JSON serialization

The implementation uses Map for efficient entity lookup and Set for tracking dependency completion.

### C++17

Technologies:

- C++17
- STL maps
- STL sets
- Vectors
- Lambda expressions
- Recursive dependency validation

The implementation uses standard library containers and avoids unnecessary dynamic memory management.

### Java 17

Technologies:

- Java 17
- Object-oriented programming
- Collections Framework
- HashSet
- TreeMap
- Comparator
- Immutable dependency lists

The implementation separates task validation, dependency checking, and allocation logic.

### PostgreSQL

Technologies:

- PostgreSQL
- Relational database design
- Primary keys
- Foreign keys
- Check constraints
- Recursive common table expressions
- PL/pgSQL
- Stored procedures
- Indexes

Database entities:

| Table | Purpose |
|---|---|
| sprints | Stores sprint information |
| team_members | Stores team capacity |
| sprint_tasks | Stores development tasks |
| task_dependencies | Stores task relationships |

The database implementation supports persistent sprint records and transactional planning.

## 6. Execution Instructions

### Python

Requirements:

- Python 3.9 or later.

Execute:

    python sprint_planning.py

### JavaScript

Requirements:

- Node.js 18 or later.

Execute:

    node sprint_planning.js

### C++17

Requirements:

- GCC or Clang supporting C++17.

Compile:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic sprint_planning.cpp -o sprint_planning

Execute:

    ./sprint_planning

On Windows:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic sprint_planning.cpp -o sprint_planning.exe

    .\sprint_planning.exe

### Java 17

Requirements:

- JDK 17.

Compile:

    javac SprintPlanning.java

Execute:

    java SprintPlanning

### PostgreSQL

Requirements:

- PostgreSQL 14 or later.
- A database user with permission to create schemas, tables, functions, and procedures.

Create a database:

    createdb sprint_planning_db

Execute the SQL file:

    psql -d sprint_planning_db -v ON_ERROR_STOP=1 -f sprint_planning.sql

The SQL script creates the schema, tables, indexes, functions, procedures, and example sprint records.

## 7. Validation and Error Handling

The implementations validate:

- Empty sprint names.
- Invalid working-day values.
- Empty task identifiers.
- Empty task descriptions.
- Invalid task estimates.
- Invalid priorities.
- Missing assignees.
- Duplicate task identifiers.
- Duplicate team members.
- Unknown dependencies.
- Duplicate dependencies.
- Self-dependencies.
- Circular dependencies.
- Insufficient individual capacity.

Invalid inputs produce errors instead of silently creating an incorrect sprint plan.

The PostgreSQL implementation also uses relational constraints to protect stored data.

## 8. Security Considerations

The system applies basic data integrity controls.

Important considerations for production deployment:

- Use parameterized SQL queries.
- Avoid dynamically constructed SQL from untrusted input.
- Apply database role-based access control.
- Restrict sprint modification permissions.
- Validate API request payloads.
- Authenticate sprint administrators.
- Authorize team member access.
- Record planning and modification history.
- Protect sensitive project information.
- Back up sprint data regularly.

The SQL script should be executed by a trusted database administrator or deployment account.

## 9. Complexity Analysis

Let:

- N = Number of tasks.
- M = Number of team members.
- D = Number of dependency relationships.

### Task Sorting

Sorting tasks by priority and estimate:

    O(N log N)

### Dependency Validation

Depth-first dependency traversal:

    O(N + D)

### Capacity Initialization

Initializing member capacities:

    O(M)

### Task Allocation

The planner repeatedly scans the ordered task list.

In the worst case, it performs up to N allocation passes, with each pass examining N tasks and their dependencies.

Approximate complexity:

    O(N² + ND)

### Total Time Complexity

    O(N log N + N + D + M + N² + ND)

Simplified:

    O(N² + ND + M)

### Space Complexity

The task structures, dependency relationships, member capacities, and planning results require:

    O(N + M + D)

These bounds describe the in-memory implementations. Database execution also depends on query planning, indexes, and data distribution.

## 10. Limitations and Technical Considerations

This project implements a deterministic, priority-based planning heuristic.

It does not guarantee a globally optimal allocation.

Important limitations:

- Estimates are treated as fixed values.
- Each task has one assigned team member.
- Team members cannot share individual tasks.
- Capacity is not distributed across calendar days.
- Holidays and leave are not modeled.
- Skills and task-specific eligibility are not modeled.
- Dependencies represent prerequisite relationships, not scheduling dates.
- Task duration and effort are treated separately only conceptually.
- No automatic velocity forecasting is included.

A production sprint management platform should also support:

- Historical velocity analysis.
- Team availability calendars.
- Skill-based assignment.
- Story point estimation.
- Sprint goals.
- Risk tracking.
- Burndown charts.
- Work-in-progress limits.
- Scope change tracking.
- Sprint review and retrospective records.

## 11. Testing Recommendations

Test the following scenarios:

| Test | Expected Result |
|---|---|
| Valid sprint | Sprint created |
| Empty sprint name | Validation error |
| Zero working days | Validation error |
| Duplicate task ID | Validation error |
| Unknown assignee | Validation error |
| Unknown dependency | Validation error |
| Circular dependency | Validation error |
| Task within capacity | Task planned |
| Task exceeding capacity | Task remains in backlog |
| Dependency not planned | Dependent task remains in backlog |
| Empty task collection | Empty planning result |
| Multiple team members | Independent capacity allocation |

Additional integration tests should verify that the five implementations produce equivalent planning decisions for the same inputs.

## 12. Future Enhancements

Potential improvements include:

1. REST API using FastAPI.
2. PostgreSQL-backed persistence.
3. React sprint planning dashboard.
4. Jira integration.
5. GitHub Issues integration.
6. Automated velocity calculation.
7. AI-assisted story point estimation.
8. Resource utilization analytics.
9. Sprint burndown visualization.
10. Automated sprint reports.
11. Role-based access control.
12. CI/CD deployment.

## 13. Expected Outcome

The project provides five independent implementations of a sprint planning system.

It demonstrates:

- Object-oriented design.
- Data structures and algorithms.
- Dependency graph validation.
- Resource capacity management.
- Priority-based scheduling.
- Relational database design.
- PostgreSQL stored procedures.
- Input validation and error handling.
- Cross-language implementation consistency.

The result is a foundation for developing a larger Agile project management and sprint coordination platform.
