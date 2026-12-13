# Scrum Events Learning Toolkit

## 1. Project Overview

The Scrum Events Learning Toolkit is an educational application designed to help learners understand Scrum meetings, their purposes, participants, timeboxes, and expected outcomes.

The project implements the same learning functionality independently in five technologies:

1. Python 3
2. JavaScript (Node.js)
3. C++17
4. Java 17
5. PostgreSQL

The application combines a reference guide with an interactive knowledge assessment.

## 2. Problem Statement

Scrum is an Agile framework used to develop, deliver, and sustain complex products.

Learners often confuse Scrum events because they have different objectives, participants, and expected outcomes.

Examples include:

- Sprint Planning versus Sprint Review.
- Daily Scrum versus Sprint Retrospective.
- Product Backlog Refinement versus formal Scrum events.
- Sprint Goal versus Sprint Backlog.

This project provides a structured way to understand these distinctions.

## 3. Understanding Scrum Events

Scrum defines five formal events, including the Sprint itself.

### 3.1 Sprint

Purpose:
Create a valuable, usable product Increment.

Participants:
The entire Scrum Team.

Duration:
One month or less.

Key characteristics:
- Contains all other Scrum events.
- Provides a consistent container for Scrum activities.
- Maintains the Sprint Goal.
- Produces at least one usable Increment.
- New Sprints start immediately after the previous Sprint concludes.

### 3.2 Sprint Planning

Purpose:
Plan the work to be performed during the Sprint.

Participants:
Entire Scrum Team.

Maximum timebox:
Eight hours for a one-month Sprint.

Three key topics:

1. Why is this Sprint valuable?
2. What can be done this Sprint?
3. How will the chosen work get done?

Expected outcomes:
- Sprint Goal.
- Selected Product Backlog items.
- Initial plan for delivering the work.

### 3.3 Daily Scrum

Purpose:
Inspect progress toward the Sprint Goal and adapt the Sprint Backlog.

Participants:
Developers.

Timebox:
15 minutes.

Frequency:
Every working day of the Sprint.

Key characteristics:
- Helps Developers inspect progress.
- Identifies obstacles and coordination needs.
- Supports adaptation of the plan.
- Does not require a fixed three-question format.
- Is not intended as a status-reporting meeting for management.

Expected outcome:
An actionable plan for the next working day.

### 3.4 Sprint Review

Purpose:
Inspect the outcome of the Sprint and determine future adaptations.

Participants:
Scrum Team and key stakeholders.

Maximum timebox:
Four hours for a one-month Sprint.

Key characteristics:
- Reviews the product outcome.
- Examines progress toward the Product Goal.
- Discusses changes in the business environment.
- Encourages stakeholder collaboration.
- Considers future opportunities and priorities.

Expected outcome:
An adapted Product Backlog and updated future direction.

### 3.5 Sprint Retrospective

Purpose:
Plan ways to increase quality and effectiveness.

Participants:
Scrum Team.

Maximum timebox:
Three hours for a one-month Sprint.

Key characteristics:
- Examines people, interactions, processes, and tools.
- Identifies problems and their causes.
- Discusses improvements.
- Develops actionable improvement plans.

Expected outcome:
Improvement actions that can be implemented during subsequent work.

## 4. Scrum Events Comparison

| Event | Main Purpose | Participants | Timebox |
|---|---|---|---|
| Sprint | Create value | Scrum Team | One month or less |
| Sprint Planning | Plan the Sprint | Scrum Team | 8 hours maximum |
| Daily Scrum | Inspect daily progress | Developers | 15 minutes |
| Sprint Review | Inspect product outcome | Scrum Team and stakeholders | 4 hours maximum |
| Sprint Retrospective | Improve effectiveness | Scrum Team | 3 hours maximum |

The Planning, Review, and Retrospective timeboxes are maximums for a one-month Sprint. Shorter Sprints generally have shorter events.

## 5. Product Backlog Refinement

Product Backlog Refinement is an ongoing activity, not one of the five formal Scrum events.

It involves breaking down and further defining Product Backlog items.

Typical activities include:

- Clarifying requirements.
- Adding details.
- Estimating work.
- Ordering Product Backlog items.
- Improving understanding of upcoming work.

## 6. Application Features

### Reference Guide

Displays:
- Scrum event name.
- Purpose.
- Participants.
- Timebox.
- Key questions.
- Expected outcome.

### Interactive Quiz

Provides seven assessment questions covering:
- Sprint Planning.
- Daily Scrum.
- Sprint Review.
- Sprint Retrospective.
- Sprint duration.
- Product Backlog Refinement.

### Assessment Results

Calculates:
- Correct answers.
- Incorrect answers.
- Percentage score.
- Performance classification.

Assessment classification:

| Score | Classification |
|---|---|
| 80% or higher | Excellent understanding |
| 60% to below 80% | Good understanding |
| Below 60% | Review Scrum events |

### Input Validation

The implementations validate:
- Menu selections.
- Numeric quiz responses.
- Permitted answer ranges.
- End-of-input conditions.
- Invalid application states.

The PostgreSQL implementation also uses:
- Primary keys.
- Foreign keys.
- Unique constraints.
- Check constraints.
- Transactions.
- Database triggers.
- Stored functions.

## 7. Project Structure

Recommended file organization:

    scrum-events-learning/
    |
    |-- scrum_events.py
    |-- scrum_events.js
    |-- scrum_events.cpp
    |-- ScrumEvents.java
    |-- scrum_events.sql
    |-- README.md

Each implementation operates independently.

The Python, JavaScript, C++, and Java versions are terminal applications.

The PostgreSQL version provides a relational database implementation with assessment storage and reporting.

## 8. Execution Instructions

### 8.1 Python 3

Requirements:
- Python 3.9 or later.

Execution:

    python scrum_events.py

No third-party dependencies are required.

### 8.2 JavaScript

Requirements:
- Node.js 18 or later.

Execution:

    node scrum_events.js

No external npm packages are required.

### 8.3 C++17

Requirements:
- GCC 8+ or another C++17-compatible compiler.

Compile:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic scrum_events.cpp -o scrum_events

Execute:

    .\scrum_events.exe

On Linux:

    ./scrum_events

### 8.4 Java 17

Requirements:
- JDK 17.

Compile:

    javac ScrumEvents.java

Execute:

    java ScrumEvents

### 8.5 PostgreSQL

Requirements:
- PostgreSQL 14 or later.

Create database:

    psql -U postgres

    CREATE DATABASE scrum_learning;

Execute the SQL file:

    psql -U postgres -d scrum_learning -f scrum_events.sql

Display the reference guide:

    SELECT * FROM scrum_learning.v_scrum_event_guide;

Display formal Scrum events:

    SELECT event_name, purpose, timebox
    FROM scrum_learning.scrum_events
    WHERE is_formal_event = TRUE;

## 9. PostgreSQL Assessment Workflow

The database implementation supports persistent quiz attempts.

### Step 1: Start an assessment

    SELECT scrum_learning.start_quiz('Learner One');

The function returns an attempt ID.

### Step 2: Retrieve questions

    SELECT
        question_id,
        question_text,
        option_a,
        option_b,
        option_c,
        option_d
    FROM scrum_learning.quiz_questions
    ORDER BY question_id;

### Step 3: Submit answers

Use the returned attempt ID and question IDs.

Example:

    SELECT scrum_learning.submit_answer(1, 1, 'B');

The function validates the selected option and calculates correctness.

### Step 4: Complete assessment

After answering every question:

    SELECT *
    FROM scrum_learning.complete_quiz(1);

The result contains:
- Attempt ID.
- Correct answers.
- Total questions.
- Percentage.
- Assessment classification.

The attempt cannot be completed until every question has been answered.

## 10. Technical Architecture

### Application Layer

Python, JavaScript, C++, and Java provide independent command-line interfaces.

Each application uses:
- Structured event data.
- A question bank.
- Input validation.
- Quiz evaluation.
- Score calculation.

### Database Layer

PostgreSQL provides:

- Event reference storage.
- Question bank management.
- Quiz attempt tracking.
- Individual response storage.
- Automated answer validation.
- Assessment reporting.

### Data Relationships

    scrum_events

    quiz_questions
          |
          |
    quiz_responses
          |
          |
    quiz_attempts

The response table connects quiz attempts with individual questions.

## 11. Complexity Analysis

Let:

- E = Number of Scrum events.
- Q = Number of quiz questions.
- R = Number of recorded quiz responses.

### Event Display

Time complexity:

    O(E)

Every event is displayed once.

Space complexity:

    O(E)

The event collection is stored in memory.

### Quiz Execution

Time complexity:

    O(Q)

Each question is presented and evaluated once.

Space complexity:

    O(Q)

The question bank is stored in memory.

### Score Calculation

Time complexity:

    O(1)

After collecting the answers, the score is calculated using constant-time arithmetic.

### PostgreSQL Reporting

Indexed lookups provide efficient access to individual attempts and responses.

Question-performance aggregation requires processing the relevant response records.

Typical aggregation complexity:

    O(R)

The database query planner may use indexes and other execution strategies depending on table size and query conditions.

## 12. Security and Reliability Considerations

The implementations incorporate basic defensive programming practices.

Python:
- Immutable event and question structures.
- Numeric validation.
- Exception handling.
- Safe termination.

JavaScript:
- Strict mode.
- Readline-based input handling.
- Numeric input validation.
- Promise rejection handling.
- Controlled process termination.

C++:
- Strongly typed structures.
- Standard library containers.
- Input validation.
- Exception handling.
- Compiler warnings.

Java:
- Encapsulated data structures.
- Immutable collections.
- Input validation.
- Exception handling.
- Java 17 switch expressions.

PostgreSQL:
- Referential integrity.
- Database constraints.
- Transactional initialization.
- Parameterized stored-function inputs.
- Trigger-based answer validation.
- Indexes for common queries.

For a production deployment, additional controls would be necessary, including database role separation, authentication, authorization, audit logging, backup procedures, and protection against unauthorized changes to completed assessments.

## 13. Testing and Validation

Recommended test cases:

| Test Case | Expected Result |
|---|---|
| Display all events | Five formal events displayed |
| Display refinement information | Identified as an ongoing activity |
| Select valid menu option | Requested functionality executes |
| Enter alphabetic menu input | Input rejected |
| Enter quiz answer outside 1-4 | Input rejected |
| Answer all questions correctly | 100% score |
| Answer no questions correctly | 0% score |
| Submit incomplete database assessment | Completion rejected |
| Submit duplicate database answer | Unique constraint violation |
| Submit invalid database option | Input rejected |
| Modify completed assessment | Modification rejected |

## 14. Important Scrum Concepts

Remember these distinctions:

- Sprint Planning determines the Sprint Goal and plans the work.
- Daily Scrum helps Developers inspect progress and adapt their plan.
- Sprint Review inspects the product outcome and future direction.
- Sprint Retrospective improves quality and team effectiveness.
- The Sprint is the container for all other Scrum events.
- Product Backlog Refinement is ongoing, not a formal Scrum event.
- Scrum events are opportunities for inspection and adaptation.
- The Scrum Master is accountable for establishing Scrum as defined in the Scrum Guide, not for acting as a compulsory meeting chair.

## 15. Official Learning Resource

Primary reference:

The Scrum Guide 2020

https://scrumguides.org/scrum-guide.html

This project follows the Scrum framework terminology and event definitions described in the official Scrum Guide.

## 16. Learning Outcomes

After completing this project, learners should be able to:

1. Identify all five formal Scrum events.
2. Explain the purpose of each event.
3. Distinguish event participants and timeboxes.
4. Understand the difference between Sprint Review and Sprint Retrospective.
5. Explain the relationship between Sprint Planning and the Sprint Goal.
6. Understand Product Backlog Refinement.
7. Implement structured educational applications in five technologies.
8. Apply input validation, data modeling, database constraints, and assessment logic.

---

**Project:** Scrum Events Learning Toolkit

**Category:** Agile, Scrum, Software Engineering, Learning Applications

**Languages:** Python, JavaScript, C++17, Java 17, PostgreSQL

**Application Type:** Command-Line Learning and Assessment System
