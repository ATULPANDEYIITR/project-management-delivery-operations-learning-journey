# Day 118: Lessons Learned

## 1. Learning objective

Capture evidence-based project experience and turn it into practical recommendations that improve future work.

## 2. Problem and concept

A useful lesson describes context, event, cause, effect, response, and recommendation. Lessons should be searchable, categorized, reviewed for relevance, and linked to an action or organizational practice where appropriate.

The folder contains five independent implementations of the same teaching model in Python, JavaScript, C++17, Java 17, and PostgreSQL. The sample values are fictional and do not require external packages.

## 3. Assessment records

The example compares recurring events with an acceptable recurrence target. Weight represents relative delivery impact. Recurrence helps prioritize review but does not prove causation.

| Measure | Actual | Target | Direction | Weight | Explanation |
|---|---:|---:|---|---:|---|
| Late stakeholder feedback | 4 repeat events | 1 repeat events | LOWER | 3 | Repeated late feedback suggests earlier review checkpoints. |
| Incomplete environment documentation | 3 repeat events | 1 repeat events | LOWER | 2 | Documentation gaps have appeared in several releases. |
| Early prototype reduced rework | 1 repeat events | 2 repeat events | LOWER | 2 | Retain the useful practice and identify where it can be reused. |
| Vendor dependency not tracked | 3 repeat events | 1 repeat events | LOWER | 3 | External dependencies need an owner and regular review. |

- `HIGHER`: passes when actual is greater than or equal to target.
- `LOWER`: passes when actual is less than or equal to target.
- `COMPARE`: passes when actual is strictly greater than target.

A failed row is marked **ACTION REQUIRED**. The gap is shown in the row's unit. Weight represents relative importance in this sample and affects the weighted pass percentage, not the underlying rule.

## 4. Interpreting the result

A lesson becomes reusable when its recommendation is clear enough for another team to apply. Preserve the conditions under which it worked, limits to transfer, and evidence supporting the claim.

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
python day_118_lessons_learned.py
```

JavaScript:
```bash
node day_118_lessons_learned.js
```

C++17:
```bash
g++ -std=c++17 -Wall -Wextra -pedantic day_118_lessons_learned.cpp -o day_118_lessons_learned
./day_118_lessons_learned
```

Java 17:
```bash
javac day_118_lessons_learned.java
java Day118LessonsLearned
```

PostgreSQL 14+:
```bash
psql -d your_database -f day_118_lessons_learned.sql
```

Replace `your_database` with a database where you have permission to create schemas and tables.

## 7. Validation and limitations

The programs reject missing identifiers and labels, negative or non-finite values, non-positive weights, and unsupported directions. PostgreSQL applies primary-key, not-null, range, and direction constraints.

The model assumes actual and target use the same unit and reporting period. It does not connect to a project platform, authenticate users, enforce an organization's approval policy, maintain a full audit trail, or prove the cause of a variance. A weighted score is a summary and must not hide serious exceptions.

Before using real project information, define each measure and data source, confirm the baseline and cut-off date, approve thresholds and weights, retain supporting evidence, and assign an action owner.

## 8. Common mistakes

- Recording blame rather than process conditions.
- Writing vague lessons such as 'communicate better'.
- Treating one anecdote as universal evidence.
- Capturing lessons without a route for reuse.

## 9. Practice exercise

Write one lesson with context, event, cause, effect, response, recommendation, owner, and measurable follow-up action.

Also test a value exactly equal to target, a negative value, an invalid weight, and an unsupported direction. Compare the five implementations and confirm they classify the same rows.

## 10. Expected outcome

Late feedback and untracked vendor dependencies receive the most attention because they recur and affect delivery.

## 11. Key takeaway

Lessons Learned requires explicit rules, reliable evidence, clear ownership, and a responsible next action. This is a learning model, not a replacement for project-specific governance or professional judgment.
