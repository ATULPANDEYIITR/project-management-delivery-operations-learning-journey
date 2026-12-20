# Day 115: Project Closure

## 1. Learning objective

Close a project by confirming deliverables, approvals, financial records, contracts, resources, and retained documentation.

## 2. Problem statement

Closure confirms that agreed work is complete or formally dispositioned. It records acceptance, outstanding items, financial reconciliation, contract completion, resource release, archive location, and authorization to close.

The folder contains five independent implementations of the same teaching model: Python, JavaScript, C++17, Java 17, and PostgreSQL. The examples use fictional sample data and have no dependency on external packages.

## 3. Operating rules

For a binary closure gate, actual = 1 means complete and actual = 0 means incomplete. A project should not close while a mandatory gate remains incomplete unless an authorized exception and transfer of ownership are recorded.

Each assessment row contains an identifier, label, actual value, target, direction, relative weight, unit, and explanatory note.

| Measure | Actual | Target | Direction | Weight | Context |
|---|---:|---:|---|---:|---|
| Final deliverables approved | 1 complete (0/1) | 1 complete (0/1) | HIGHER | 4 | Authoritative deliverable approval is recorded. |
| Financial reconciliation | 1 complete (0/1) | 1 complete (0/1) | HIGHER | 3 | Final commitments, invoices, and budget are reconciled. |
| Critical open issues | 0 issues | 0 issues | LOWER | 4 | No unresolved critical issue remains without approved disposition. |
| Contractual obligations closed | 1 complete (0/1) | 1 complete (0/1) | HIGHER | 3 | Required vendor and contract close-out actions are complete. |
| Project archive completeness | 0.9 proportion | 1 proportion | HIGHER | 2 | The archive still has records to verify. |

- `HIGHER`: the row passes when actual is greater than or equal to target.
- `LOWER`: the row passes when actual is less than or equal to target.
- `COMPARE`: the row passes when actual is strictly greater than target. This is used to compare Agile fit with Traditional fit.

The **gap** is the amount by which a failed row misses its target. The **weighted pass rate** is the weight of passing rows divided by total weight, multiplied by 100. Weights communicate relative importance in this example; they do not alter the row's pass rule.

## 4. Interpreting the result

An open non-critical item can be transferred to an operational owner only when owner, due date, funding, and acceptance of the transfer are recorded. Formal closure is a governance decision, not simply the last day of work.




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
python day_115_project_closure.py
```

JavaScript:
```bash
node day_115_project_closure.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_115_project_closure.cpp -o day_115_project_closure
./day_115_project_closure
```

Java 17:
```bash
javac day_115_project_closure.java
java Day115ProjectClosure
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_115_project_closure.sql
```

Replace `your_database` with a database where you have permission to create a schema and tables.

## 7. Validation, assumptions, and limitations

The programming examples validate required identifiers, finite non-negative values, positive weights, and supported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes that actual and target values use the same unit and reporting period. It does not connect to a project-management platform, authenticate users, enforce an organization's approval policy, maintain a complete audit trail, or prove the cause of a variance. A weighted score is a summary, not a substitute for reviewing severe exceptions.

Before using real project data, define every measure and source, confirm the baseline and reporting cut-off, obtain approval for thresholds and weights, preserve supporting evidence, and assign an accountable owner for each action.

## 8. Common mistakes

- Confusing delivery completion with formal closure.
- Leaving open risks without a receiving owner.
- Failing to retain approval and acceptance records.
- Releasing resources before handover responsibilities are clear.

## 9. Practice exercise

Build a closure checklist with an evidence source and approver for every mandatory gate.

Also add a test where actual equals target, a test with an invalid weight, and a test with an unsupported direction. Compare the five implementations and confirm that they classify the same sample rows.

## 10. Expected outcome

The project is not fully ready to close because archive completeness is below target, even though the other sample gates pass.

## 11. Key takeaway

Project Closure works best when rules are visible, data is reliable, exceptions are explained, and the report leads to a responsible next action. This folder is a learning model, not a replacement for project-specific governance or professional judgment.
