# Day 108: Kanban

## 1. Learning objective

Visualize work, limit work in progress (WIP), make blocked work visible, and improve the flow of value from readiness to completion.

## 2. Problem statement

A Kanban board represents the team's workflow as explicit columns. Cards move only when the next stage has capacity. WIP limits constrain active queues, expose bottlenecks, and encourage finishing work before starting more.

The folder contains five independent implementations of the same teaching model: Python, JavaScript, C++17, Java 17, and PostgreSQL. The examples use fictional sample data and have no dependency on external packages.

## 3. Operating rules

For every limited column, current WIP must be less than or equal to its WIP limit. A breach is a signal to stop starting work and investigate the constraint, not a reason to pressure individuals.

Each assessment row contains an identifier, label, actual value, target, direction, relative weight, unit, and explanatory note.

| Measure | Actual | Target | Direction | Weight | Context |
|---|---:|---:|---|---:|---|
| Ready queue WIP | 5 cards | 6 cards | LOWER | 1 | Ready work is limited to prevent an excessive queue. |
| In progress WIP | 4 cards | 4 cards | LOWER | 3 | The active-work limit is fully used. |
| Code review WIP | 3 cards | 2 cards | LOWER | 3 | Review is over its limit; clear existing work before adding more. |
| Validation WIP | 2 cards | 3 cards | LOWER | 2 | Validation has spare capacity for eligible work. |

- `HIGHER`: the row passes when actual is greater than or equal to target.
- `LOWER`: the row passes when actual is less than or equal to target.
- `COMPARE`: the row passes when actual is strictly greater than target. This is used to compare Agile fit with Traditional fit.

The **gap** is the amount by which a failed row misses its target. The **weighted pass rate** is the weight of passing rows divided by total weight, multiplied by 100. Weights communicate relative importance in this example; they do not alter the row's pass rule.

## 4. Interpreting the result

The report highlights the review bottleneck. A real team should inspect blocked cards, work age, review policies, and hand-offs. WIP limits improve the system; they are not individual productivity targets.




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
python day_108_kanban.py
```

JavaScript:
```bash
node day_108_kanban.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_108_kanban.cpp -o day_108_kanban
./day_108_kanban
```

Java 17:
```bash
javac day_108_kanban.java
java Day108Kanban
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_108_kanban.sql
```

Replace `your_database` with a database where you have permission to create a schema and tables.

## 7. Validation, assumptions, and limitations

The programming examples validate required identifiers, finite non-negative values, positive weights, and supported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes that actual and target values use the same unit and reporting period. It does not connect to a project-management platform, authenticate users, enforce an organization's approval policy, maintain a complete audit trail, or prove the cause of a variance. A weighted score is a summary, not a substitute for reviewing severe exceptions.

Before using real project data, define every measure and source, confirm the baseline and reporting cut-off, obtain approval for thresholds and weights, preserve supporting evidence, and assign an accountable owner for each action.

## 8. Common mistakes

- Treating the board as a task list without workflow policies.
- Setting limits so high that they never constrain work.
- Moving cards to Done before the definition of done is met.
- Using WIP limits to rank individual employees.

## 9. Practice exercise

Add blocked-card age, define an explicit pull policy, and test how the board changes when review WIP is reduced.

Also add a test where actual equals target, a test with an invalid weight, and a test with an unsupported direction. Compare the five implementations and confirm that they classify the same sample rows.

## 10. Expected outcome

The code review column is over its WIP limit, while the other sample queues remain within their limits.

## 11. Key takeaway

Kanban works best when rules are visible, data is reliable, exceptions are explained, and the report leads to a responsible next action. This folder is a learning model, not a replacement for project-specific governance or professional judgment.
