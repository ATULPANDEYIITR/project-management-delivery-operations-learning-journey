# Budget Change Management System

## 1. Domain and Scope

Budget change management is the controlled process of modifying an approved financial allocation when project requirements, operating costs, procurement prices, resource requirements, or organizational priorities change.

A budget change is not simply an update to a financial number. It is a governed financial transaction involving a documented justification, an existing budget baseline, authorization, financial validation, implementation, and an auditable record.

The system models three principal types of changes:

| Change type | Meaning | Financial effect |
|---|---|---|
| Increase | Additional funds are allocated to an existing budget line | Increases the baseline |
| Decrease | An existing allocation is reduced | Decreases the baseline |
| Reallocation | Funds are transferred between budget lines | Reduces one baseline and increases another |

The implementations use an enterprise technology department as the operating scenario, with separate allocations for cloud infrastructure, cybersecurity operations, and operational support.

The system distinguishes budget authorization from actual expenditure and outstanding financial commitments.

## 2. Financial Terminology

### 2.1 Budget baseline

The budget baseline is the approved financial allocation against which financial performance is measured.

It represents the currently authorized amount before considering contingency funds.

An approved change request does not modify the baseline until the implementation operation succeeds.

This distinction preserves the original financial record and prevents proposed changes from being mistaken for authorized expenditure.

### 2.2 Actual expenditure

Actual expenditure represents costs already incurred and recorded.

Examples include:

- Cloud infrastructure invoices.
- Software licensing payments.
- Equipment purchases.
- Consulting expenditure.
- Operational service charges.

Actual expenditure reduces the amount of funds available for further commitments.

### 2.3 Committed expenditure

Committed expenditure represents obligations that have been contractually or operationally committed but have not yet been recorded as actual expenditure.

Examples include:

- Approved purchase orders.
- Signed service contracts.
- Confirmed procurement commitments.
- Contractual payment obligations.

Actual and committed expenditure must be tracked separately to prevent the same obligation from being counted incorrectly.

### 2.4 Contingency

Contingency is an authorized reserve for uncertain or unexpected costs.

It is separate from the original budget baseline.

A contingency balance does not automatically authorize expenditure. Its use must comply with the organization's financial control policy.

### 2.5 Forecast

The implementations calculate the basic expenditure forecast as:

`Forecast = Actual Expenditure + Committed Expenditure`

A more comprehensive organizational forecast may include estimated future costs, remaining contractual obligations, expected cost overruns, and revised completion estimates.

### 2.6 Available allocation

The available allocation is calculated as:

`Available = Baseline + Contingency - Actual - Committed`

A change that reduces the baseline must not leave the revised allocation below existing actual and committed expenditure.

## 3. Budget Change Lifecycle

The workflow is represented by the following state transitions:

`DRAFT → SUBMITTED → APPROVED → IMPLEMENTED`

Alternative transitions include:

- `SUBMITTED → REJECTED`
- `DRAFT → CANCELLED`
- `SUBMITTED → CANCELLED`

Each transition has a specific operational meaning.

| State | Meaning |
|---|---|
| DRAFT | Request is being prepared |
| SUBMITTED | Request is formally awaiting financial authorization |
| APPROVED | All required approval decisions have been received |
| REJECTED | An authorized reviewer has rejected the request |
| IMPLEMENTED | The approved allocation change has been applied |
| CANCELLED | The request has been withdrawn before implementation |

Approval and implementation are deliberately separate operations.

A request may be approved while the financial system still needs to perform implementation checks.

For example, a budget line may have changed after the original request was created. The approval remains a recorded decision, but implementation must detect the outdated allocation state and prevent an unsafe update.

## 4. Change Request Mechanics

A change request contains:

| Attribute | Purpose |
|---|---|
| Change identifier | Unique reference for tracking |
| Source budget line | Allocation affected by the request |
| Destination budget line | Receiving allocation for a reallocation |
| Change category | Increase, decrease, or reallocation |
| Amount | Requested financial adjustment |
| Justification | Explanation of the business requirement |
| Requester | Person responsible for submitting the request |
| Status | Current lifecycle state |
| Approvals | Recorded authorization decisions |
| Version information | Original budget state used for validation |
| Creation timestamp | Request creation record |
| Implementation timestamp | Successful application record |

A reallocation requires both a source and a destination.

An increase and decrease require only a source budget line.

The source and destination must be different. The implementation also restricts reallocations to the same department. Cross-department transfers require a separate authorization policy.

## 5. Approval Governance

Approval represents a formal financial decision by an eligible organizational reviewer.

The decision is different from the request itself and different from the final application of the financial adjustment.

### 5.1 Approval thresholds

The demonstration implementations use the following illustrative policy.

| Change amount | Required roles |
|---|---|
| Up to INR 10,000 | Manager |
| Above INR 10,000 and up to INR 50,000 | Manager and Finance |
| Above INR 50,000 | Manager, Finance, and Director |

The Python, JavaScript, C++17, and Java 17 implementations represent monetary amounts using integer thresholds in minor currency units.

The PostgreSQL implementation uses INR-denominated decimal amounts and stores approval thresholds in a relational table.

These thresholds are demonstration policies, not statutory or universal financial authorization requirements.

### 5.2 Separation of duties

The requester cannot approve their own change.

This prevents one person from creating and authorizing an adjustment without independent review.

The approval mechanism also validates that:

- The approver is an eligible reviewer.
- The reviewer has the required role.
- The role is required by the applicable policy.
- The same role cannot submit multiple decisions for one request.
- A rejection includes a reason.
- A rejected request cannot proceed to implementation.

### 5.3 Approval completion

Approval completion is determined by comparing the required roles against the recorded positive decisions.

For example, a change requiring Manager and Finance approval is incomplete when only the Manager has approved it.

An approval is a decision record. It does not independently modify the budget baseline.

The implementations do not provide automatic approval expiry or stale-approval invalidation. They use version checks to prevent implementation against a changed financial allocation.

A production policy may also require approval expiration, reassessment after material request changes, and formal approval dismissal.

## 6. Financial Validation and Implementation

Implementation is the operation that changes the authorized financial allocation.

### 6.1 Increase

For an approved increase:

`Revised Baseline = Existing Baseline + Approved Amount`

The increase is applied only after the required approval and implementation validations succeed.

### 6.2 Decrease

For a decrease:

`Revised Baseline = Existing Baseline - Approved Amount`

The revised allocation must remain sufficient to cover actual and committed expenditure.

For example, a baseline of INR 500,000 with INR 200,000 in actual expenditure and INR 250,000 in commitments cannot safely be reduced by INR 100,000.

The revised allocation would be INR 400,000, which is below existing obligations of INR 450,000.

The decrease must therefore be rejected at implementation.

### 6.3 Reallocation

For a transfer:

`Source Revised Baseline = Source Baseline - Transfer`

`Destination Revised Baseline = Destination Baseline + Transfer`

Both modifications form one financial operation.

A partial transfer is unacceptable because it would create an inconsistent organizational allocation.

The implementations validate both budget lines before applying the adjustment.

### 6.4 Optimistic concurrency control

A budget line has a version number.

The version is captured when a change request is created.

Implementation compares the stored version with the current version.

If the values differ, the operation is rejected.

This protects against changes made by another process between request creation and implementation.

The database implementation supplements version validation with row-level locks and transactional execution.

## 7. Automated Financial Checks

Approval decisions and automated checks represent different control mechanisms.

Approvals are human authorization decisions.

Status checks are operational or financial validation results.

Examples include:

| Check | Purpose |
|---|---|
| Funding verification | Confirms the funding source |
| Cost assessment | Confirms the financial estimate |
| Accounting validation | Checks accounting treatment |
| Procurement validation | Checks procurement requirements |
| Departmental validation | Checks allocation ownership |

A request cannot be implemented unless all recorded checks have passed.

A failed or pending check prevents implementation.

The C++ and Java implementations model these checks explicitly. JavaScript focuses on asynchronous event-driven processing, while Python demonstrates the core financial workflow.

The PostgreSQL implementation stores check results in a separate relational table.

## 8. Python Implementation

The Python file provides an object-oriented financial workflow simulator.

### Main components

- `BudgetLine` models an individual financial allocation.
- `BudgetChange` represents a requested adjustment.
- `Approval` records a financial decision.
- `ApprovalPolicy` determines required approval roles.
- `BudgetManager` coordinates the complete workflow.

### Python-specific mechanisms

Dataclasses provide structured domain objects.

Enums constrain change categories, approval roles, and lifecycle states.

Dictionaries provide constant-time average lookup for budget lines and requests.

Decimal arithmetic avoids binary floating-point errors in financial calculations.

Custom exceptions distinguish validation failures, authorization failures, and invalid state transitions.

The audit mechanism records financial events with timestamps and unique identifiers.

Optional file-based audit output uses JSON Lines.

The demonstration processes an increase and a departmental reallocation, then records expenditure and produces a financial report.

## 9. JavaScript Implementation

The JavaScript implementation focuses on event-driven budget operations.

### Main components

- `BudgetEngine` coordinates budget changes.
- `ApprovalPolicy` evaluates authorization requirements.
- `AsyncMutex` serializes concurrent modifications.
- `EventEmitter` publishes audit and budget-change events.

### Event-driven processing

The engine emits events when financial records change.

The audit listener receives events without requiring the financial workflow to depend on reporting code.

The `budgetChanged` event can support downstream notification, reporting, and reconciliation services.

### Asynchronous execution

The public change-processing methods return Promises.

The asynchronous mutex prevents simultaneous operations from modifying the same in-memory financial state without serialization.

### Financial representation

JavaScript uses safe integer minor currency units instead of floating-point currency calculations.

For example, INR 75,000.00 is represented as 7,500,000 paise.

This avoids common precision errors associated with JavaScript floating-point arithmetic.

### Audit export

The audit export uses the Node.js filesystem API.

The exclusive file-creation flag prevents accidental overwriting of an existing export.

The exported audit file uses JSON Lines, with one event per line.

## 10. C++17 Implementation

The C++ implementation emphasizes financial governance and merge eligibility.

### Domain structures

- `BudgetLine` stores financial allocation information.
- `BudgetChange` represents a proposed adjustment.
- `Approval` records reviewer decisions.
- `StatusCheck` represents automated validation.
- `AuditEvent` records workflow operations.

### Governance engine

`GovernanceEngine` maintains the budget state and evaluates whether a request can be implemented.

The `eligibleToImplement` operation requires:

1. An approved request.
2. Complete positive approvals.
3. Successful automated checks.

The implementation also validates the current versions of the source and destination allocations.

### STL usage

The implementation uses:

- `std::map` for deterministic budget and request lookup.
- `std::vector` for approvals, status checks, and audit records.
- `std::set` for required and completed approval roles.
- `std::optional` for destination allocation references.
- `std::all_of` for governance evaluation.
- `std::find_if` for updating existing status checks.

The map-based lookup has logarithmic complexity, while sequential approval evaluation depends on the number of recorded decisions.

Integer monetary values avoid floating-point precision problems.

Overflow-sensitive arithmetic is checked before financial updates.

## 11. Java 17 Implementation

The Java implementation models an enterprise financial governance service.

### Domain architecture

| Component | Responsibility |
|---|---|
| `BudgetLine` | Financial allocation |
| `ChangeRequest` | Change lifecycle and state |
| `Approval` | Authorization decision |
| `StatusCheck` | Automated validation result |
| `ApprovalRule` | Approval policy interface |
| `ThresholdApprovalRule` | Threshold-based policy |
| `ApprovalService` | Approval processing |
| `BudgetService` | Financial workflow orchestration |

### Java 17 features

Records represent immutable approval decisions, audit events, and validation results.

Enums constrain lifecycle states and organizational roles.

The `ApprovalRule` interface separates policy definition from approval processing.

`ThresholdApprovalRule` provides a concrete implementation.

Collections represent financial records and workflow history.

Streams support approval evaluation and status aggregation.

`Math.addExact` and explicit validation detect arithmetic overflow.

The enterprise service keeps financial implementation separate from approval decisions.

The implementation demonstrates how an organization can replace a threshold policy with another policy implementation without redesigning the complete budget domain.

## 12. PostgreSQL Database Architecture

The PostgreSQL implementation provides the relational foundation for budget change management.

### 12.1 Schema organization

All application tables and database routines are placed in the `budget_mgmt` schema.

The schema separates the financial workflow from unrelated database objects.

### 12.2 Core relational entities

| Table | Purpose |
|---|---|
| `departments` | Organizational departments |
| `users` | Employees and financial actors |
| `user_roles` | Authorization roles |
| `budgets` | Fiscal-year budget records |
| `budget_lines` | Individual financial allocations |
| `budget_changes` | Proposed financial adjustments |
| `approval_requirements` | Configured approval thresholds |
| `approvals` | Human financial decisions |
| `status_checks` | Automated validation results |
| `expenditure_transactions` | Actual and committed expenditure |
| `audit_events` | Financial audit history |

### 12.3 Referential integrity

Primary keys uniquely identify financial records.

Foreign keys maintain relationships between budgets, departments, users, approvals, and transactions.

Unique constraints prevent duplicate budget codes within the same budget and duplicate approval decisions for the same role and request.

Check constraints prevent negative financial amounts and invalid lifecycle data.

### 12.4 Stored functions and procedures

`required_approval_roles` retrieves the required authorization roles for a financial amount.

`evaluate_approval_eligibility` determines whether all required positive decisions exist.

`evaluate_status_checks` determines whether every recorded automated check has passed.

`submit_budget_change` performs the draft-to-submitted transition.

`submit_approval` records and evaluates reviewer decisions.

`implement_budget_change` applies approved financial modifications.

`record_expenditure` records actual or committed expenditure and updates the corresponding allocation totals.

### 12.5 Triggers

The audit triggers capture budget-line creation, budget-line updates, change-request creation, and change-request state modifications.

The audit records contain JSONB event details to support structured inspection.

### 12.6 Indexing

Indexes support frequent queries involving:

- Budget line ownership.
- Change request status.
- Requester history.
- Approval lookup.
- Automated check results.
- Expenditure history.
- Audit entity retrieval.

The GIN index on audit JSONB details supports searches within structured event information.

### 12.7 Transaction processing

Financial implementation must be executed within a transaction.

The implementation procedure locks the change request and the affected budget lines.

It validates approval completion, status checks, and allocation versions before modifying the financial records.

A failure causes the transaction to be rolled back, preventing a partially completed reallocation.

## 13. Financial Reporting

The implementations calculate financial indicators at the budget-line and organizational levels.

### 13.1 Budget utilization

`Utilization % = (Actual + Committed) / (Baseline + Contingency) × 100`

A utilization value above 100% indicates that forecast expenditure exceeds the available allocation.

Such a condition requires financial investigation and must not be treated as an automatically authorized budget increase.

### 13.2 Budget availability

Available funds indicate the remaining allocation after accounting for actual and committed costs.

### 13.3 Change request aggregation

Change request reporting groups requests by lifecycle state.

This makes it possible to identify:

- Pending approvals.
- Approved but unimplemented changes.
- Rejected financial requests.
- Implemented increases.
- Implemented reductions.
- Reallocations awaiting processing.

### 13.4 Departmental reporting

Departmental aggregation consolidates budget lines to identify allocation distribution, expenditure, commitments, forecasts, and available balances.

The PostgreSQL `budget_performance` view provides the basis for these reports.

## 14. Security and Financial Controls

Budget management involves sensitive organizational and financial information.

The implementations demonstrate several important controls.

### Authorization

Only eligible roles may provide required approval decisions.

The requester cannot authorize their own request.

### Input validation

Budget identifiers, financial values, justifications, change categories, and approval roles are validated.

### Financial precision

Decimal or integer minor-unit representations avoid floating-point currency errors.

### Concurrency protection

The JavaScript mutex serializes in-memory modifications.

The C++ and Java implementations use version checks.

PostgreSQL uses row-level locking, transactions, and version comparisons.

### Auditability

Financial operations produce identifiable audit events.

An audit record should contain the operation, affected entity, responsible actor, timestamp, and relevant financial details.

### Database security limitations

The SQL script demonstrates application-level role validation and database integrity controls. It does not implement a complete production identity and access management system.

A production deployment should use database roles, least-privilege grants, authenticated database sessions, restricted procedure execution, and independently protected audit storage.

The PostgreSQL audit actor is obtained from the session setting `app.user_id`. An application must set this value using a trusted authentication context. A user-controlled session variable alone is not a secure identity mechanism.

## 15. Important Edge Cases

| Condition | Expected behavior |
|---|---|
| Unknown budget line | Reject the request |
| Zero or negative adjustment | Reject the request |
| Missing justification | Reject the request |
| Duplicate budget identifier | Reject insertion |
| Missing reallocation destination | Reject the request |
| Same source and destination | Reject the request |
| Cross-department reallocation | Require separate authorization |
| Insufficient available funds | Reject the request |
| Requester attempts self-approval | Reject the decision |
| Duplicate approval role | Reject the decision |
| Rejected request | Prevent implementation |
| Missing approval | Prevent implementation |
| Pending status check | Prevent implementation |
| Failed status check | Prevent implementation |
| Stale allocation version | Reject implementation |
| Reduction below obligations | Reject implementation |
| Monetary overflow | Reject the operation |
| Concurrent financial update | Serialize or reject conflicting operations |

## 16. Limitations and Production Considerations

These five implementations are executable educational models, not complete financial management platforms.

Several production capabilities require additional controls.

**Budget periods:** A production system should enforce fiscal-year boundaries, period-specific allocations, and carry-forward rules.

**Approval delegation:** Temporary delegation must specify authority, duration, scope, and audit requirements.

**Approval expiration:** Approval decisions may need to become invalid after a defined period or material change in the request.

**Currency conversion:** Multi-currency organizations require exchange-rate sources, conversion dates, and foreign-exchange adjustment policies.

**Tax and accounting:** Tax treatment, accruals, capitalization, depreciation, and accounting-period rules are outside the demonstration scope.

**Procurement integration:** Purchase orders, invoices, contracts, and vendor commitments should be reconciled against the budget ledger.

**Audit immutability:** Production audit records should be protected against unauthorized modification and deletion, preferably through independently controlled storage.

**Database isolation:** High-volume financial workloads require an explicitly selected isolation strategy, retry handling, and concurrency testing.

**Reconciliation:** Actual expenditure and committed expenditure should be reconciled against authoritative accounting and procurement records.

**Approval policy governance:** Thresholds should be configurable, versioned, effective-dated, and approved through a separate policy-management process.

**Financial authorization:** An approved change must not be confused with authorization to make a payment or incur an expense. Those operations may have separate controls.

## 17. Cross-Language Design Comparison

| Engineering concern | Python | JavaScript | C++17 | Java 17 | PostgreSQL |
|---|---|---|---|---|---|
| Domain modeling | Dataclasses | Classes and objects | Structs and classes | Classes and records | Relational tables |
| Financial values | Decimal | Integer minor units | Integer minor units | Integer minor units | NUMERIC |
| Workflow state | Enums | Frozen constants | Enums | Enums | PostgreSQL enums |
| Approval policy | Policy class | Policy evaluator | Policy class | Strategy interface | Stored functions |
| Event processing | Audit methods | EventEmitter | Explicit event records | Audit service | Triggers |
| Concurrency | Sequential simulation | Async mutex | Version checks | Version checks | Row locks and transactions |
| Persistence | Optional JSONL audit | JSONL export | In-memory | In-memory | Relational database |
| Reporting | Dictionary output | Structured objects | Console reports | Console reports | Views and aggregate queries |

## 18. Execution Requirements

| Implementation | Runtime | Dependencies |
|---|---|---|
| Python | Python 3.10 or later | Standard library |
| JavaScript | Node.js 18 or later | Node.js standard library |
| C++17 | C++17-compatible compiler | Standard library |
| Java | Java 17 | Java standard library |
| PostgreSQL | PostgreSQL 15 or later | Database server |

The Python and JavaScript implementations execute as standalone programs.

The C++ implementation uses the C++17 standard library.

The Java implementation uses Java 17 language features.

The SQL script creates its schema, database objects, sample data, workflow operations, and reports in one transaction.

## 19. Integrated Business Scenario

The demonstration follows a technology department managing two financial allocations.

Initial allocations:

| Budget line | Baseline | Actual | Committed | Contingency |
|---|---:|---:|---:|---:|
| Cloud Infrastructure | ₹500,000 | ₹150,000 | ₹50,000 | ₹25,000 |
| Cybersecurity Operations | ₹300,000 | ₹100,000 | ₹25,000 | ₹0 |

The workflow processes three different financial situations.

**Scenario A: Additional allocation**

Cloud infrastructure requires another ₹75,000.

The request is submitted, reviewed by the Manager and Finance roles, approved, and implemented.

The cloud baseline becomes ₹575,000.

**Scenario B: Internal reallocation**

The department transfers ₹20,000 from cybersecurity operations to cloud infrastructure.

The source baseline decreases while the destination baseline increases by the same amount.

The total departmental baseline remains unchanged.

**Scenario C: Rejected reduction**

A proposed ₹50,000 reduction is rejected because the financial reviewer determines that the change conflicts with a planned service requirement.

The rejected request remains in the financial history and does not alter the allocation.

The scenarios demonstrate the separation of financial planning, approval decisions, automated checks, implementation, expenditure recording, and audit reporting.
