# Day 116: Customer Acceptance

## 1. Learning objective

Demonstrate that completed deliverables satisfy agreed acceptance criteria and obtain an authorized customer decision.

## 2. Problem and concept

Acceptance criteria should be specific, observable, testable, and agreed before work is completed. Evidence can include test results, demonstrations, inspection reports, signed records, or operational validation. Failed criteria must be resolved or formally dispositioned.

The folder contains five independent implementations of the same teaching model in Python, JavaScript, C++17, Java 17, and PostgreSQL. The sample values are fictional and do not require external packages.

## 3. Assessment records

Each criterion passes when actual evidence status meets the required target. In this model, actual = 1 means passed with evidence and actual = 0 means not passed. A mandatory failed criterion blocks unconditional acceptance.

| Measure | Actual | Target | Direction | Weight | Explanation |
|---|---:|---:|---|---:|---|
| Core workflow operates as agreed | 1 pass (0/1) | 1 pass (0/1) | HIGHER | 4 | End-to-end test evidence is attached to the acceptance record. |
| Role-based access behaves correctly | 1 pass (0/1) | 1 pass (0/1) | HIGHER | 3 | Positive and negative access tests are recorded. |
| Performance target is achieved | 0 pass (0/1) | 1 pass (0/1) | HIGHER | 4 | Measured response time is outside the agreed criterion. |
| User documentation is supplied | 1 pass (0/1) | 1 pass (0/1) | HIGHER | 2 | The approved user guide is included with the release. |
| Customer representative signs acceptance | 0 pass (0/1) | 1 pass (0/1) | HIGHER | 4 | Formal customer authorization has not been recorded. |

- `HIGHER`: passes when actual is greater than or equal to target.
- `LOWER`: passes when actual is less than or equal to target.
- `COMPARE`: passes when actual is strictly greater than target.

A failed row is marked **ACTION REQUIRED**. The gap is shown in the row's unit. Weight represents relative importance in this sample and affects the weighted pass percentage, not the underlying rule.

## 4. Interpreting the result

Acceptance status should distinguish accepted, accepted with documented exceptions, and rejected or pending. Only the customer or an authorized delegate can provide the decision required by the agreement.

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
python day_116_customer_acceptance.py
```

JavaScript:
```bash
node day_116_customer_acceptance.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_116_customer_acceptance.cpp -o day_116_customer_acceptance
./day_116_customer_acceptance
```

Java 17:
```bash
javac day_116_customer_acceptance.java
java Day116CustomerAcceptance
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_116_customer_acceptance.sql
```

Replace `your_database` with a database where you have permission to create schemas and tables.

## 7. Validation and limitations

The programs reject missing identifiers and labels, negative or non-finite values, non-positive weights, and unsupported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes actual and target use the same unit and reporting period. It does not connect to a project platform, authenticate users, enforce an organization's approval policy, maintain a full audit trail, or prove the cause of a variance. A weighted score is a summary and must not hide serious exceptions.

Before using real project information, define each measure and data source, confirm the baseline and cut-off date, approve thresholds and weights, retain supporting evidence, and assign an action owner.

## 8. Common mistakes

- Writing subjective criteria without a measurement method.
- Assuming internal testing is the same as customer acceptance.
- Losing traceability between requirement, test, evidence, and decision.
- Treating silence as acceptance when the contract does not permit it.

## 9. Practice exercise

Write five measurable acceptance criteria for a reporting feature. Define the test and evidence required to demonstrate each one.

Also test a value exactly equal to target, a negative value, an invalid weight, and an unsupported direction. Compare the five implementations and confirm they classify the same rows.

## 10. Expected outcome

Unconditional acceptance is blocked because performance evidence and authorized customer sign-off are missing.

## 11. Key takeaway

Customer Acceptance requires explicit rules, reliable evidence, clear ownership, and a responsible next action. This is a learning model, not a replacement for project-specific governance or professional judgment.
