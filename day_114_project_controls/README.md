# Day 114: Project Controls

## 1. Learning objective

Apply control thresholds, approval points, and corrective actions to keep project changes and performance within authorized limits.

## 2. Problem statement

Project controls define how performance is measured, changes are approved, baselines are maintained, and exceptions are escalated. Controls should match risk and clearly identify decision rights.

The folder contains five independent implementations of the same teaching model: Python, JavaScript, C++17, Java 17, and PostgreSQL. The examples use fictional sample data and have no dependency on external packages.

## 3. Operating rules

A LOWER control is within tolerance when actual <= threshold. A HIGHER control meets its target when actual >= target. A breach needs investigation, a documented response, and the appropriate approval route.

Each assessment row contains an identifier, label, actual value, target, direction, relative weight, unit, and explanatory note.

| Measure | Actual | Target | Direction | Weight | Context |
|---|---:|---:|---|---:|---|
| Unapproved scope changes | 3 changes | 0 changes | LOWER | 4 | Any unapproved scope change breaches the governance rule. |
| Budget variance | 8 % | 5 % | LOWER | 3 | Cost variance is beyond the authorized tolerance. |
| Schedule slippage | 2 days | 2 days | LOWER | 2 | The schedule is exactly at the allowed limit. |
| Open high-severity defects | 3 defects | 3 defects | LOWER | 3 | The defect count is at the quality control limit. |

- `HIGHER`: the row passes when actual is greater than or equal to target.
- `LOWER`: the row passes when actual is less than or equal to target.
- `COMPARE`: the row passes when actual is strictly greater than target. This is used to compare Agile fit with Traditional fit.

The **gap** is the amount by which a failed row misses its target. The **weighted pass rate** is the weight of passing rows divided by total weight, multiplied by 100. Weights communicate relative importance in this example; they do not alter the row's pass rule.

## 4. Interpreting the result

A control breach should produce a traceable record: observation, impact, cause, response, authority, decision, owner, and verification. Do not alter a baseline until the approved change process is complete.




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
python day_114_project_controls.py
```

JavaScript:
```bash
node day_114_project_controls.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_114_project_controls.cpp -o day_114_project_controls
./day_114_project_controls
```

Java 17:
```bash
javac day_114_project_controls.java
java Day114ProjectControls
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_114_project_controls.sql
```

Replace `your_database` with a database where you have permission to create a schema and tables.

## 7. Validation, assumptions, and limitations

The programming examples validate required identifiers, finite non-negative values, positive weights, and supported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes that actual and target values use the same unit and reporting period. It does not connect to a project-management platform, authenticate users, enforce an organization's approval policy, maintain a complete audit trail, or prove the cause of a variance. A weighted score is a summary, not a substitute for reviewing severe exceptions.

Before using real project data, define every measure and source, confirm the baseline and reporting cut-off, obtain approval for thresholds and weights, preserve supporting evidence, and assign an accountable owner for each action.

## 8. Common mistakes

- Treating every small variation as a formal change request.
- Changing baselines without approval.
- Applying controls without owners or evidence.
- Creating so many approvals that urgent risks cannot be handled.

## 9. Practice exercise

Design a change-control path from request and impact analysis through decision, baseline update, implementation, and verification.

Also add a test where actual equals target, a test with an invalid weight, and a test with an unsupported direction. Compare the five implementations and confirm that they classify the same sample rows.

## 10. Expected outcome

Unapproved scope changes and budget variance breach control limits. Schedule slippage and defect counts are at their limits and need monitoring.

## 11. Key takeaway

Project Controls works best when rules are visible, data is reliable, exceptions are explained, and the report leads to a responsible next action. This folder is a learning model, not a replacement for project-specific governance or professional judgment.
