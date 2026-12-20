# Day 117: Project Handover

## 1. Learning objective

Transfer deliverables, knowledge, documentation, access, support responsibilities, and operational ownership to the receiving team.

## 2. Problem and concept

Handover is a controlled transfer from delivery to the receiving owner. A package should include the deliverable inventory, architecture and configuration records, operating procedures, known issues, access responsibilities, training evidence, support arrangements, and a signed transfer record.

The folder contains five independent implementations of the same teaching model in Python, JavaScript, C++17, Java 17, and PostgreSQL. The sample values are fictional and do not require external packages.

## 3. Assessment records

Handover completeness is measured against required package components. A component is complete only when evidence is current and the receiving owner has verified usability and accepted responsibility.

| Measure | Actual | Target | Direction | Weight | Explanation |
|---|---:|---:|---|---:|---|
| Operations runbook | 1 complete (0/1) | 1 complete (0/1) | HIGHER | 4 | The receiving team can follow operating and recovery steps. |
| Architecture and configuration records | 1 complete (0/1) | 1 complete (0/1) | HIGHER | 3 | Current architecture and environment information is transferred. |
| Support owner and escalation contacts | 0 complete (0/1) | 1 complete (0/1) | HIGHER | 4 | Named operational owners and escalation routes are not confirmed. |
| Training and knowledge transfer | 0.8 proportion | 1 proportion | HIGHER | 3 | Training is partly complete and needs remaining evidence. |
| Access and permissions transferred | 1 complete (0/1) | 1 complete (0/1) | HIGHER | 4 | Access is transferred through the approved identity process. |

- `HIGHER`: passes when actual is greater than or equal to target.
- `LOWER`: passes when actual is less than or equal to target.
- `COMPARE`: passes when actual is strictly greater than target.

A failed row is marked **ACTION REQUIRED**. The gap is shown in the row's unit. Weight represents relative importance in this sample and affects the weighted pass percentage, not the underlying rule.

## 4. Interpreting the result

A complete handover includes receiver verification. Do not copy credentials into documents; use approved identity and secrets-management processes. Record every open item, receiving owner, due date, and transfer approval.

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
python day_117_project_handover.py
```

JavaScript:
```bash
node day_117_project_handover.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_117_project_handover.cpp -o day_117_project_handover
./day_117_project_handover
```

Java 17:
```bash
javac day_117_project_handover.java
java Day117ProjectHandover
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_117_project_handover.sql
```

Replace `your_database` with a database where you have permission to create schemas and tables.

## 7. Validation and limitations

The programs reject missing identifiers and labels, negative or non-finite values, non-positive weights, and unsupported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes actual and target use the same unit and reporting period. It does not connect to a project platform, authenticate users, enforce an organization's approval policy, maintain a full audit trail, or prove the cause of a variance. A weighted score is a summary and must not hide serious exceptions.

Before using real project information, define each measure and data source, confirm the baseline and cut-off date, approve thresholds and weights, retain supporting evidence, and assign an action owner.

## 8. Common mistakes

- Transferring files without confirming they are current and usable.
- Sharing passwords or secrets in plain text.
- Leaving support ownership or service hours unclear.
- Closing the project before the receiving team accepts the transfer.

## 9. Practice exercise

Create a handover register with artifact, version, location, sender, receiver, verification date, and status columns.

Also test a value exactly equal to target, a negative value, an invalid weight, and an unsupported direction. Compare the five implementations and confirm they classify the same rows.

## 10. Expected outcome

Handover is incomplete because support ownership and some training evidence remain unconfirmed.

## 11. Key takeaway

Project Handover requires explicit rules, reliable evidence, clear ownership, and a responsible next action. This is a learning model, not a replacement for project-specific governance or professional judgment.
