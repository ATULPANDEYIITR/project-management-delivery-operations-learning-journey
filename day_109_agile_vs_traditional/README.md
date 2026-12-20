# Day 109: Agile vs Traditional

## 1. Learning objective

Compare adaptive Agile delivery and predictive traditional delivery against project conditions instead of assuming one approach is always better.

## 2. Problem statement

Traditional delivery emphasizes upfront definition, phased work, baselines, and formal control. Agile delivery uses short feedback cycles, prioritization, and adaptation. Hybrid delivery may combine fixed governance with iterative solution development.

The folder contains five independent implementations of the same teaching model: Python, JavaScript, C++17, Java 17, and PostgreSQL. The examples use fictional sample data and have no dependency on external packages.

## 3. Operating rules

Score Agile and Traditional fit from 1 to 5 for each criterion. Multiply each score by its weight and compare the weighted totals. The scores are explicit assumptions for discussion, not universal facts.

Each assessment row contains an identifier, label, actual value, target, direction, relative weight, unit, and explanatory note.

| Measure | Actual | Target | Direction | Weight | Context |
|---|---:|---:|---|---:|---|
| Requirements change frequently | 5 fit points | 2 fit points | COMPARE | 3 | Frequent discovery supports iterative delivery. |
| Scope is contractually fixed | 2 fit points | 5 fit points | COMPARE | 3 | A stable contractual baseline may favor predictive controls. |
| Stakeholders give regular feedback | 5 fit points | 3 fit points | COMPARE | 2 | Frequent access to users supports iteration. |
| Formal stage-gate approvals required | 3 fit points | 5 fit points | COMPARE | 2 | Mandatory approval gates may need predictive governance. |
| Early incremental value is important | 5 fit points | 3 fit points | COMPARE | 2 | Incremental releases can deliver value earlier. |

- `HIGHER`: the row passes when actual is greater than or equal to target.
- `LOWER`: the row passes when actual is less than or equal to target.
- `COMPARE`: the row passes when actual is strictly greater than target. This is used to compare Agile fit with Traditional fit.

The **gap** is the amount by which a failed row misses its target. The **weighted pass rate** is the weight of passing rows divided by total weight, multiplied by 100. Weights communicate relative importance in this example; they do not alter the row's pass rule.

## 4. Interpreting the result

The sample weights favor Agile for a changing product context, while fixed scope and formal gates support predictive practices. Record evidence and stakeholder assumptions, then consider whether a hybrid model is more suitable.


The code also compares weighted fit scores for Agile and Traditional delivery. Scores and weights are assumptions that must be supported by project evidence and stakeholder input. Consider a hybrid approach when governance and solution uncertainty point in different directions.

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
python day_109_agile_vs_traditional.py
```

JavaScript:
```bash
node day_109_agile_vs_traditional.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_109_agile_vs_traditional.cpp -o day_109_agile_vs_traditional
./day_109_agile_vs_traditional
```

Java 17:
```bash
javac day_109_agile_vs_traditional.java
java Day109AgilevsTraditional
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_109_agile_vs_traditional.sql
```

Replace `your_database` with a database where you have permission to create a schema and tables.

## 7. Validation, assumptions, and limitations

The programming examples validate required identifiers, finite non-negative values, positive weights, and supported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes that actual and target values use the same unit and reporting period. It does not connect to a project-management platform, authenticate users, enforce an organization's approval policy, maintain a complete audit trail, or prove the cause of a variance. A weighted score is a summary, not a substitute for reviewing severe exceptions.

Before using real project data, define every measure and source, confirm the baseline and reporting cut-off, obtain approval for thresholds and weights, preserve supporting evidence, and assign an accountable owner for each action.

## 8. Common mistakes

- Claiming Agile has no planning or documentation.
- Assuming traditional delivery cannot incorporate feedback.
- Comparing approaches without describing project context.
- Treating a weighted score as an automatic decision.

## 9. Practice exercise

Change the weights for a regulated project and a discovery-led product. Compare the outputs and explain why the recommendation changes.

Also add a test where actual equals target, a test with an invalid weight, and a test with an unsupported direction. Compare the five implementations and confirm that they classify the same sample rows.

## 10. Expected outcome

The weighted scenario comparison favors Agile, while retaining the predictive strengths associated with fixed scope and stage-gate approvals.

## 11. Key takeaway

Agile vs Traditional works best when rules are visible, data is reliable, exceptions are explained, and the report leads to a responsible next action. This folder is a learning model, not a replacement for project-specific governance or professional judgment.
