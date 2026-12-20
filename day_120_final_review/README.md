# Day 120: Final Review

## 1. Learning objective

Review the project management learning journey and assess whether core practices can be explained and applied consistently.

## 2. Problem and concept

A maturity review assesses capabilities against a stated rubric, collects evidence, identifies gaps, and defines the next improvement step. It is a structured self-assessment, not a formal certification or external audit.

The folder contains five independent implementations of the same teaching model in Python, JavaScript, C++17, Java 17, and PostgreSQL. The sample values are fictional and do not require external packages.

## 3. Assessment records

Weighted maturity score = sum(score x weight) / sum(weight). Each domain is scored from 0 to 5 and compared with its target. Use evidence to prioritize the largest weighted gaps.

| Measure | Actual | Target | Direction | Weight | Explanation |
|---|---:|---:|---|---:|---|
| Initiation and business justification | 4.2 score / 5 | 3 score / 5 | HIGHER | 2 | Business need, charter, and feasibility are understood. |
| Scope, schedule, and cost planning | 3.8 score / 5 | 3 score / 5 | HIGHER | 3 | Baselines and estimates are documented and traceable. |
| Quality, team, and communication | 3.4 score / 5 | 3 score / 5 | HIGHER | 2 | Roles, quality checks, and communication practices are defined. |
| Risk, issue, and change control | 2.6 score / 5 | 3 score / 5 | HIGHER | 3 | Risk responses and controlled changes need more practice. |
| Agile delivery and project monitoring | 3.7 score / 5 | 3 score / 5 | HIGHER | 3 | Iteration planning and progress measures are applied. |
| Acceptance, handover, and closure | 3.1 score / 5 | 3 score / 5 | HIGHER | 2 | Evidence and ownership transfer are close to target. |

- `HIGHER`: passes when actual is greater than or equal to target.
- `LOWER`: passes when actual is less than or equal to target.
- `COMPARE`: passes when actual is strictly greater than target.

A failed row is marked **ACTION REQUIRED**. The gap is shown in the row's unit. Weight represents relative importance in this sample and affects the weighted pass percentage, not the underlying rule.

## 4. Interpreting the result

Use evidence for each score: a charter, approved plan, risk register, dashboard, acceptance record, retrospective action, or handover checklist. A low score should lead to a practical exercise and review date.

## 5. Implementation details

**Python:** An immutable dataclass validates each record. Methods apply the direction rule and calculate the gap. The report calculates the weight of passing rows divided by total weight.

**JavaScript:** A validating class keeps each assessment together. Array operations calculate the summary, and error handling returns a non-zero process exit code.

**C++17:** A structure represents the records. The program validates the values and direction before printing the report.

**Java 17:** An immutable record validates its fields in the compact constructor. Record methods implement the pass and gap calculations.

**PostgreSQL:** The script creates a dedicated schema and a constrained table. Sample data is upserted so repeated execution does not duplicate the sample identifiers. Queries return item-level results and the weighted summary.

## 6. Run the implementations

Run each command from this folder.

Python:
```bash
python day_120_final_review.py
```

JavaScript:
```bash
node day_120_final_review.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_120_final_review.cpp -o day_120_final_review
./day_120_final_review
```

Java 17:
```bash
javac day_120_final_review.java
java Day120FinalReview
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_120_final_review.sql
```

Replace `your_database` with a database where you have permission to create schemas and tables.

## 7. Validation and limitations

The programs reject missing identifiers and labels, negative or non-finite values, non-positive weights, and unsupported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes actual and target use the same unit and reporting period. It does not connect to a project platform, authenticate users, enforce an organization's approval policy, maintain a full audit trail, or prove the cause of a variance. A weighted score is a summary and must not hide serious exceptions.

Before using real project information, define each measure and data source, confirm the baseline and cut-off date, approve thresholds and weights, retain supporting evidence, and assign an action owner.

## 8. Common mistakes

- Giving scores from confidence rather than evidence.
- Changing the rubric between domains.
- Treating a weighted average as proof of certification.
- Failing to turn gaps into a practical learning plan.

## 9. Practice exercise

Choose the lowest-scoring domain, build a realistic case study, produce supporting artifacts, and reassess using the same rubric.

Also test a value exactly equal to target, a negative value, an invalid weight, and an unsupported direction. Compare the five implementations and confirm they classify the same rows.

## 10. Expected outcome

Risk, issue, and change control is the weakest sample domain and becomes the priority for further practice.

## 11. Key takeaway

Final Review requires explicit rules, reliable evidence, clear ownership, and a responsible next action. This is a learning model, not a replacement for project-specific governance or professional judgment.
