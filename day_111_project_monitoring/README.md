# Day 111: Project Monitoring

## 1. Learning objective

Compare actual project performance with approved plans, detect deviation early, and trigger evidence-based corrective action.

## 2. Problem statement

Monitoring is repeated collection and interpretation of project data. Schedule, cost, scope, quality, risk, and milestone signals should be reviewed together. A variance triggers analysis; it does not explain its own cause.

The folder contains five independent implementations of the same teaching model: Python, JavaScript, C++17, Java 17, and PostgreSQL. The examples use fictional sample data and have no dependency on external packages.

## 3. Operating rules

HIGHER measures pass when actual is at least the target. LOWER measures pass when actual is no greater than target. Every value must use the same unit, definition, baseline, and reporting cut-off as its target.

Each assessment row contains an identifier, label, actual value, target, direction, relative weight, unit, and explanatory note.

| Measure | Actual | Target | Direction | Weight | Context |
|---|---:|---:|---|---:|---|
| Milestones completed | 78 % | 80 % | HIGHER | 3 | Completion is below the planned percentage. |
| Budget variance | 3.5 % | 5 % | LOWER | 3 | Cost variance is within the maximum tolerance. |
| Schedule slippage | 4 days | 2 days | LOWER | 3 | Slippage exceeds the agreed limit. |
| Risk responses completed | 90 % | 85 % | HIGHER | 2 | Mitigation completion is above target. |
| Deliverables accepted | 82 % | 80 % | HIGHER | 2 | Accepted deliverables are slightly ahead of plan. |

- `HIGHER`: the row passes when actual is greater than or equal to target.
- `LOWER`: the row passes when actual is less than or equal to target.
- `COMPARE`: the row passes when actual is strictly greater than target. This is used to compare Agile fit with Traditional fit.

The **gap** is the amount by which a failed row misses its target. The **weighted pass rate** is the weight of passing rows divided by total weight, multiplied by 100. Weights communicate relative importance in this example; they do not alter the row's pass rule.

## 4. Interpreting the result

Use an approved baseline and consistent reporting date. Check data quality, explain major variances, identify root causes, assign actions, and forecast effects on upcoming milestones.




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
python day_111_project_monitoring.py
```

JavaScript:
```bash
node day_111_project_monitoring.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_111_project_monitoring.cpp -o day_111_project_monitoring
./day_111_project_monitoring
```

Java 17:
```bash
javac day_111_project_monitoring.java
java Day111ProjectMonitoring
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_111_project_monitoring.sql
```

Replace `your_database` with a database where you have permission to create a schema and tables.

## 7. Validation, assumptions, and limitations

The programming examples validate required identifiers, finite non-negative values, positive weights, and supported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes that actual and target values use the same unit and reporting period. It does not connect to a project-management platform, authenticate users, enforce an organization's approval policy, maintain a complete audit trail, or prove the cause of a variance. A weighted score is a summary, not a substitute for reviewing severe exceptions.

Before using real project data, define every measure and source, confirm the baseline and reporting cut-off, obtain approval for thresholds and weights, preserve supporting evidence, and assign an accountable owner for each action.

## 8. Common mistakes

- Reporting percentages without a denominator.
- Changing the baseline to hide variance.
- Treating an indicator as proof of its cause.
- Collecting data too late to act.

## 9. Practice exercise

Add baseline and reporting dates, create a weekly trend, and distinguish a one-period variance from a persistent adverse trend.

Also add a test where actual equals target, a test with an invalid weight, and a test with an unsupported direction. Compare the five implementations and confirm that they classify the same sample rows.

## 10. Expected outcome

Milestone completion and schedule slippage need action; budget variance, risk response completion, and acceptance progress meet target.

## 11. Key takeaway

Project Monitoring works best when rules are visible, data is reliable, exceptions are explained, and the report leads to a responsible next action. This folder is a learning model, not a replacement for project-specific governance or professional judgment.
