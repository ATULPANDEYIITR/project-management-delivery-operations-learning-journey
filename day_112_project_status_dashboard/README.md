# Day 112: Project Status Dashboard

## 1. Learning objective

Combine schedule, cost, scope, and risk measures into a transparent status view for delivery teams and sponsors.

## 2. Problem statement

A useful dashboard has a reporting date, defined measures, thresholds, trends, owners, and escalation routes. RAG status should follow published rules. A critical issue must remain visible even when an overall average looks favorable.

The folder contains five independent implementations of the same teaching model: Python, JavaScript, C++17, Java 17, and PostgreSQL. The examples use fictional sample data and have no dependency on external packages.

## 3. Operating rules

The weighted pass rate is the share of assessed weight meeting target. In this example Green is 80% or more, Amber is 60% to below 80%, and Red is below 60%.

Each assessment row contains an identifier, label, actual value, target, direction, relative weight, unit, and explanatory note.

| Measure | Actual | Target | Direction | Weight | Context |
|---|---:|---:|---|---:|---|
| Schedule adherence | 92 % | 95 % | HIGHER | 3 | Share of planned work completed by the reporting cut-off. |
| Cost variance | 7 % | 5 % | LOWER | 3 | Cost variance exceeds its maximum threshold. |
| Scope deliverables completed | 88 % | 85 % | HIGHER | 2 | Accepted scope completion is above target. |
| Open critical risks | 4 risks | 3 risks | LOWER | 3 | Unresolved critical risk count exceeds the threshold. |
| Milestones with clear owners | 100 % | 100 % | HIGHER | 1 | Every tracked milestone has an accountable owner. |

- `HIGHER`: the row passes when actual is greater than or equal to target.
- `LOWER`: the row passes when actual is less than or equal to target.
- `COMPARE`: the row passes when actual is strictly greater than target. This is used to compare Agile fit with Traditional fit.

The **gap** is the amount by which a failed row misses its target. The **weighted pass rate** is the weight of passing rows divided by total weight, multiplied by 100. Weights communicate relative importance in this example; they do not alter the row's pass rule.

## 4. Interpreting the result

The sample status is an aggregate summary, not a substitute for individual indicators. Show red items, trends, reporting date, data owners, and escalation notes. A single serious compliance or safety issue can justify Red regardless of the average.

This exercise maps weighted pass rate to Green (80% or more), Amber (60% to below 80%), or Red (below 60%). Keep each indicator visible and escalate a critical issue even when the aggregate score appears healthy.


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
python day_112_project_status_dashboard.py
```

JavaScript:
```bash
node day_112_project_status_dashboard.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_112_project_status_dashboard.cpp -o day_112_project_status_dashboard
./day_112_project_status_dashboard
```

Java 17:
```bash
javac day_112_project_status_dashboard.java
java Day112ProjectStatusDashboard
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_112_project_status_dashboard.sql
```

Replace `your_database` with a database where you have permission to create a schema and tables.

## 7. Validation, assumptions, and limitations

The programming examples validate required identifiers, finite non-negative values, positive weights, and supported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes that actual and target values use the same unit and reporting period. It does not connect to a project-management platform, authenticate users, enforce an organization's approval policy, maintain a complete audit trail, or prove the cause of a variance. A weighted score is a summary, not a substitute for reviewing severe exceptions.

Before using real project data, define every measure and source, confirm the baseline and reporting cut-off, obtain approval for thresholds and weights, preserve supporting evidence, and assign an accountable owner for each action.

## 8. Common mistakes

- Using colors without published thresholds.
- Hiding critical issues inside an average.
- Mixing measures from different reporting dates.
- Showing metrics without owners or sources.

## 9. Practice exercise

Add previous-period values and show whether each indicator is improving, stable, or deteriorating.

Also add a test where actual equals target, a test with an invalid weight, and a test with an unsupported direction. Compare the five implementations and confirm that they classify the same sample rows.

## 10. Expected outcome

The sample dashboard is Red because schedule, cost, and critical-risk indicators miss their targets despite healthy scope and ownership measures.

## 11. Key takeaway

Project Status Dashboard works best when rules are visible, data is reliable, exceptions are explained, and the report leads to a responsible next action. This folder is a learning model, not a replacement for project-specific governance or professional judgment.
