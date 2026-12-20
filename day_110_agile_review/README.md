# Day 110: Agile Review

## 1. Learning objective

Review an iteration, identify what helped or hindered delivery, and convert observations into owned improvement actions.

## 2. Problem statement

A useful retrospective examines evidence and process conditions rather than assigning blame. Start, Stop, Continue or similar structures help organize observations. Each selected action needs an owner, due date, and follow-up measure.

The folder contains five independent implementations of the same teaching model: Python, JavaScript, C++17, Java 17, and PostgreSQL. The examples use fictional sample data and have no dependency on external packages.

## 3. Operating rules

The sample compares recurrence counts with an acceptable recurrence target. Weight expresses relative impact. Recurrence is a prioritization signal, not proof of root cause.

Each assessment row contains an identifier, label, actual value, target, direction, relative weight, unit, and explanatory note.

| Measure | Actual | Target | Direction | Weight | Context |
|---|---:|---:|---|---:|---|
| Unplanned work during sprint | 4 occurrences | 1 occurrences | LOWER | 3 | Repeated interruptions suggest the intake or capacity policy needs review. |
| Delayed code reviews | 3 occurrences | 1 occurrences | LOWER | 2 | Review queues need a clear service expectation and owner. |
| Unclear acceptance criteria | 2 occurrences | 1 occurrences | LOWER | 3 | Refine examples and acceptance criteria before work starts. |
| Effective daily coordination | 1 occurrences | 2 occurrences | LOWER | 1 | Retain this useful practice and keep coordination focused. |

- `HIGHER`: the row passes when actual is greater than or equal to target.
- `LOWER`: the row passes when actual is less than or equal to target.
- `COMPARE`: the row passes when actual is strictly greater than target. This is used to compare Agile fit with Traditional fit.

The **gap** is the amount by which a failed row misses its target. The **weighted pass rate** is the weight of passing rows divided by total weight, multiplied by 100. Weights communicate relative importance in this example; they do not alter the row's pass rule.

## 4. Interpreting the result

A real retrospective should record examples, the team's interpretation, the agreed experiment, an owner, a due date, and a measure of change. Select a small number of actions that the team can actually complete.




## 5. Implementation by language

**Python:** An immutable dataclass represents each row. Validation rejects missing labels, negative or non-finite values, invalid directions, and non-positive weights. Methods apply the direction rule and calculate the gap.

**JavaScript:** A validating class keeps the sample fields together. The evaluator uses array operations to calculate the weighted result and reports exceptions with a non-zero process exit code.

**C++17:** A structure represents each row. The program validates the vector before reporting and separates pass/gap methods from output logic.

**Java 17:** An immutable record represents an assessment. Its compact constructor validates fields, while record methods implement the decision rules.

**PostgreSQL:** The SQL script creates a dedicated schema and a constrained table. An upsert makes sample insertion repeatable. Common table expressions calculate each row's status and the weighted summary.

## 6. Run the implementations

Run commands from this directory.

Python:
```bash
python day_110_agile_review.py
```

JavaScript:
```bash
node day_110_agile_review.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_110_agile_review.cpp -o day_110_agile_review
./day_110_agile_review
```

Java 17:
```bash
javac day_110_agile_review.java
java Day110AgileReview
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_110_agile_review.sql
```

Replace `your_database` with a database where you have permission to create a schema and tables.

## 7. Validation, assumptions, and limitations

The programming examples validate required identifiers, finite non-negative values, positive weights, and supported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes that actual and target values use the same unit and reporting period. It does not connect to a project-management platform, authenticate users, enforce an organization's approval policy, maintain a complete audit trail, or prove the cause of a variance. A weighted score is a summary, not a substitute for reviewing severe exceptions.

Before using real project data, define every measure and source, confirm the baseline and reporting cut-off, obtain approval for thresholds and weights, preserve supporting evidence, and assign an accountable owner for each action.

## 8. Common mistakes

- Using retrospectives to blame people.
- Creating more actions than the team can complete.
- Recording opinions without examples or data.
- Failing to review earlier action items.

## 9. Practice exercise

Create one Start, one Stop, and one Continue action. Assign owners and review the results in the next iteration.

Also add a test where actual equals target, a test with an invalid weight, and a test with an unsupported direction. Compare the five implementations and confirm that they classify the same sample rows.

## 10. Expected outcome

Unplanned work and unclear acceptance criteria need attention because they recur and affect delivery.

## 11. Key takeaway

Agile Review works best when rules are visible, data is reliable, exceptions are explained, and the report leads to a responsible next action. This folder is a learning model, not a replacement for project-specific governance or professional judgment.
