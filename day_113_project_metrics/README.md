# Day 113: Project Metrics

## 1. Learning objective

Select and interpret quantitative measures for delivery flow, predictability, quality, and customer outcomes.

## 2. Problem statement

Throughput measures completed work per period. Cycle time measures work-start to completion. Lead time measures request to delivery. Predictability compares delivered work with committed work. Escaped defects are defects found after release.

The folder contains five independent implementations of the same teaching model: Python, JavaScript, C++17, Java 17, and PostgreSQL. The examples use fictional sample data and have no dependency on external packages.

## 3. Operating rules

Each metric has its own unit and direction. Throughput and predictability may be higher-is-better; cycle time, lead time, and escaped defects are usually lower-is-better. Do not combine unrelated measures into one unexplained average.

Each assessment row contains an identifier, label, actual value, target, direction, relative weight, unit, and explanatory note.

| Measure | Actual | Target | Direction | Weight | Context |
|---|---:|---:|---|---:|---|
| Weekly throughput | 34 items per week | 30 items per week | HIGHER | 2 | Completed items exceed the operating target. |
| Average cycle time | 4.2 days | 5 days | LOWER | 3 | Work completes within the maximum cycle-time target. |
| Average lead time | 7 days | 8 days | LOWER | 2 | Request-to-delivery time meets target. |
| Escaped defects | 2 defects | 1 defects | LOWER | 3 | More defects reached users than permitted. |
| Sprint predictability | 85 % | 80 % | HIGHER | 2 | Delivered work meets the expected proportion. |

- `HIGHER`: the row passes when actual is greater than or equal to target.
- `LOWER`: the row passes when actual is less than or equal to target.
- `COMPARE`: the row passes when actual is strictly greater than target. This is used to compare Agile fit with Traditional fit.

The **gap** is the amount by which a failed row misses its target. The **weighted pass rate** is the weight of passing rows divided by total weight, multiplied by 100. Weights communicate relative importance in this example; they do not alter the row's pass rule.

## 4. Interpreting the result

Use stable definitions and comparable periods. Segment cycle time by work type where needed. Metrics should support improvement, not reward artificial task splitting or avoidance of complex work.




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
python day_113_project_metrics.py
```

JavaScript:
```bash
node day_113_project_metrics.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_113_project_metrics.cpp -o day_113_project_metrics
./day_113_project_metrics
```

Java 17:
```bash
javac day_113_project_metrics.java
java Day113ProjectMetrics
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_113_project_metrics.sql
```

Replace `your_database` with a database where you have permission to create a schema and tables.

## 7. Validation, assumptions, and limitations

The programming examples validate required identifiers, finite non-negative values, positive weights, and supported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes that actual and target values use the same unit and reporting period. It does not connect to a project-management platform, authenticate users, enforce an organization's approval policy, maintain a complete audit trail, or prove the cause of a variance. A weighted score is a summary, not a substitute for reviewing severe exceptions.

Before using real project data, define every measure and source, confirm the baseline and reporting cut-off, obtain approval for thresholds and weights, preserve supporting evidence, and assign an accountable owner for each action.

## 8. Common mistakes

- Comparing teams with different work definitions.
- Treating story points as a universal productivity measure.
- Optimizing speed while quality declines.
- Using delivery metrics to rank individuals.

## 9. Practice exercise

Collect four periods of throughput and cycle-time data. Compare the trend and explain whether a process change is associated with a measurable difference.

Also add a test where actual equals target, a test with an invalid weight, and a test with an unsupported direction. Compare the five implementations and confirm that they classify the same sample rows.

## 10. Expected outcome

Throughput, cycle time, lead time, and predictability meet target; escaped defects require quality investigation.

## 11. Key takeaway

Project Metrics works best when rules are visible, data is reliable, exceptions are explained, and the report leads to a responsible next action. This folder is a learning model, not a replacement for project-specific governance or professional judgment.
