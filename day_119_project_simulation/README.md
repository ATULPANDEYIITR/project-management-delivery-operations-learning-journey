# Day 119: Project Simulation

## 1. Learning objective

Use a simplified project model to explore how uncertain duration, cost, and contingency assumptions may affect delivery outcomes.

## 2. Problem and concept

Three-point estimation records optimistic, most likely, and pessimistic estimates. PERT expected value is (O + 4M + P) / 6. Scenario analysis compares assumptions and informs contingency planning; it does not guarantee an outcome.

The folder contains five independent implementations of the same teaching model in Python, JavaScript, C++17, Java 17, and PostgreSQL. The sample values are fictional and do not require external packages.

## 3. Assessment records

PERT expected estimate = (optimistic + 4 x most likely + pessimistic) / 6. The sample compares expected schedule and budget values with planning limits and checks whether contingency reserve meets its target.

| Measure | Actual | Target | Direction | Weight | Explanation |
|---|---:|---:|---|---:|---|
| PERT expected duration | 24.2 days | 25 days | LOWER | 4 | Expected duration based on three-point estimates. |
| Risk-adjusted duration | 28.5 days | 30 days | LOWER | 4 | Expected duration after identified schedule exposure. |
| Contingency reserve | 6 days | 7 days | HIGHER | 3 | Available reserve is below the planned contingency target. |
| Forecast final cost | 118 thousand currency units | 125 thousand currency units | LOWER | 3 | Expected cost remains within the planning limit. |

- `HIGHER`: passes when actual is greater than or equal to target.
- `LOWER`: passes when actual is less than or equal to target.
- `COMPARE`: passes when actual is strictly greater than target.

A failed row is marked **ACTION REQUIRED**. The gap is shown in the row's unit. Weight represents relative importance in this sample and affects the weighted pass percentage, not the underlying rule.

## 4. Interpreting the result

State assumptions, units, and confidence limits. Do not present one PERT value as a guaranteed date. A fuller simulation can sample uncertain task durations and correlated risks across many trials.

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
python day_119_project_simulation.py
```

JavaScript:
```bash
node day_119_project_simulation.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_119_project_simulation.cpp -o day_119_project_simulation
./day_119_project_simulation
```

Java 17:
```bash
javac day_119_project_simulation.java
java Day119ProjectSimulation
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_119_project_simulation.sql
```

Replace `your_database` with a database where you have permission to create schemas and tables.

## 7. Validation and limitations

The programs reject missing identifiers and labels, negative or non-finite values, non-positive weights, and unsupported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes actual and target use the same unit and reporting period. It does not connect to a project platform, authenticate users, enforce an organization's approval policy, maintain a full audit trail, or prove the cause of a variance. A weighted score is a summary and must not hide serious exceptions.

Before using real project information, define each measure and data source, confirm the baseline and cut-off date, approve thresholds and weights, retain supporting evidence, and assign an action owner.

## 8. Common mistakes

- Using estimates without explaining assumptions.
- Double-counting contingency and risk exposure.
- Assuming task durations are independent when risks are linked.
- Reporting more precision than the estimates justify.

## 9. Practice exercise

For a work package, collect optimistic, most likely, and pessimistic durations. Calculate PERT and compare it with the arithmetic average.

Also test a value exactly equal to target, a negative value, an invalid weight, and an unsupported direction. Compare the five implementations and confirm they classify the same rows.

## 10. Expected outcome

Schedule estimates and forecast cost are within their limits; contingency reserve is below target and needs review.

## 11. Key takeaway

Project Simulation requires explicit rules, reliable evidence, clear ownership, and a responsible next action. This is a learning model, not a replacement for project-specific governance or professional judgment.
