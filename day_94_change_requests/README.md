# Change Request Management: Documenting Requested Changes

## 1. Introduction

Change Request Management is the structured process of recording, evaluating, authorizing, implementing, and documenting modifications to an existing system, service, infrastructure component, or business process.

A change request provides a formal record of a proposed modification. It establishes what must change, why the modification is necessary, which systems are affected, how implementation will occur, and how the system can be restored if implementation fails.

The documentation must be sufficiently detailed to support technical evaluation, risk assessment, authorization, implementation, and subsequent auditing.

The five implementations in this project demonstrate a common change management workflow through Python, JavaScript, C++17, Java 17, and PostgreSQL.

## 2. Change Request Fundamentals

### 2.1 Definition

A change request is a documented proposal to modify an existing system or operational environment.

Examples include:

- Installing a database security patch.
- Modifying firewall configurations.
- Changing application authentication rules.
- Updating a production API.
- Migrating a database.
- Modifying infrastructure capacity.
- Replacing an application dependency.
- Changing an operational procedure.

A change request is not evidence that a modification has been implemented. It records the proposed modification and its subsequent lifecycle.

### 2.2 Core Documentation Fields

| Field | Purpose |
|---|---|
| Change ID | Unique request identification |
| Title | Short description of the requested modification |
| Description | Detailed explanation of the proposed change |
| Justification | Reason for requesting the modification |
| Requester | Person responsible for submitting the request |
| Change type | Standard, normal, or emergency |
| Priority | Operational importance |
| Affected systems | Systems and components influenced by the change |
| Implementation plan | Activities required to implement the change |
| Rollback plan | Procedure for restoring the previous state |
| Risk assessment | Potential operational and technical consequences |
| Planned start | Intended implementation date |
| Status | Current workflow position |
| Version | Documentation revision number |
| Audit history | Record of important actions and decisions |

These fields provide the information needed to distinguish the requested modification from its eventual implementation.

### 2.3 Change Type Classification

Three categories are represented.

| Type | Characteristics | Typical handling |
|---|---|---|
| Standard | Pre-authorized, repeatable, low-risk procedure | Established procedure |
| Normal | Requires assessment and authorization | Formal review and approval |
| Emergency | Urgent modification addressing an immediate operational need | Accelerated assessment and authorization |

Emergency classification does not eliminate documentation or accountability requirements.

The implementations require emergency changes to have high or critical priority.

### 2.4 Priority Classification

| Priority | Meaning |
|---|---|
| Low | Limited operational impact |
| Medium | Moderate operational importance |
| High | Significant operational or security impact |
| Critical | Urgent or severe operational consequences |

Priority describes urgency and impact. Change type describes the management process applicable to the modification. These classifications should not be treated as interchangeable.

## 3. Change Request Documentation Workflow

The lifecycle implemented in the project is:

Draft → Submitted → Under Review → Approved → Scheduled → Implementing → Completed

Alternative outcomes include:

- Rejected: The proposal is not accepted.
- Needs Information: The request requires additional documentation.
- Failed: Implementation did not succeed.
- Cancelled: The request is withdrawn or discontinued.

### 3.1 Draft Creation

The requester prepares the initial documentation.

The system validates mandatory fields, classification, affected systems, and implementation information.

A draft should contain enough information to explain the proposed modification without assuming that reviewers already understand the underlying operational problem.

### 3.2 Documentation Updates

Changes to the request must be recorded.

The project tracks:

- Modified field.
- Previous value.
- New value.
- Editor identity.
- Modification timestamp.
- Document version.

For example:

| Version | Description |
|---|---|
| 1 | Initial database patch description |
| 2 | Revised description specifying backup verification |

Version history provides evidence of how the proposal evolved.

The source implementations restrict ordinary documentation editing to the draft stage. This prevents changes to a submitted proposal from silently invalidating previous review decisions.

A production workflow that permits post-submission revisions should explicitly invalidate affected reviews and require renewed evaluation.

### 3.3 Submission

Submission marks the transition from preparation to formal processing.

The system validates the documentation again because the request must satisfy the required fields before entering the review process.

A submitted request is no longer an editable draft.

### 3.4 Review

Reviewers evaluate the documented proposal.

The review considers:

- Technical feasibility.
- Business justification.
- Affected infrastructure.
- Security implications.
- Operational risks.
- Implementation dependencies.
- Rollback feasibility.
- Testing and validation requirements.

A reviewer records a decision and supporting comments.

### 3.5 Approval

Approval establishes that the required decision-making conditions have been satisfied.

The approval decision is separate from the technical review record and from the subsequent implementation.

A change manager evaluates the eligible approval count against the applicable policy.

### 3.6 Scheduling

An approved request can be assigned an implementation window.

Scheduling establishes when the authorized modification is expected to occur.

Approval does not itself indicate that implementation has started.

### 3.7 Implementation

The implementer performs the authorized modification.

Implementation evidence records the actual work and its results.

Examples include:

- Deployment reports.
- Configuration validation.
- Database health checks.
- Test execution results.
- Operational monitoring evidence.

### 3.8 Completion or Failure

A successful implementation transitions the request to Completed.

An unsuccessful implementation transitions it to Failed.

A failed request may be scheduled again after corrective action. The original implementation evidence should remain available.

## 4. Documentation Quality and Validation

### 4.1 Mandatory Documentation

A complete request should explain:

1. What is being modified?
2. Why is the modification necessary?
3. Which systems are affected?
4. What risks exist?
5. How will implementation occur?
6. How will the previous state be restored?
7. How will success be verified?

Incomplete documentation increases the possibility of incorrect implementation decisions.

### 4.2 Validation Rules

The five implementations apply several integrity rules:

- Required text fields cannot be empty.
- Request titles have a maximum length.
- Affected systems must be specified.
- Duplicate affected systems are rejected.
- Unsupported change categories are rejected.
- Emergency changes require high or critical priority.
- Invalid workflow transitions are rejected.
- Documentation updates require the expected version.
- Review comments must contain meaningful information.
- Implementation requires recorded evidence.

### 4.3 Documentation Version Conflicts

Consider two users reading version 4 of a change request.

User A updates the rollback plan and saves version 5.

User B subsequently attempts to save a modification based on version 4.

The system must reject User B's stale update rather than overwrite User A's modification.

This is optimistic concurrency control.

The Python, JavaScript, C++, and Java implementations use an expected-version comparison. PostgreSQL demonstrates the equivalent conditional update using a version column.

## 5. Risk and Impact Documentation

A change request should describe its operational consequences before authorization.

### 5.1 Impact Assessment

Impact assessment identifies the components and services that may be affected.

For a database patch, affected systems may include:

- Database cluster.
- Application API.
- Authentication service.
- Reporting service.
- Database replication.
- Monitoring infrastructure.

The affected-system list should be explicit because an apparently isolated modification may have dependencies across multiple components.

### 5.2 Risk Assessment

Risk assessment identifies possible negative outcomes.

A database modification may introduce:

- Service interruption.
- Data inconsistency.
- Application compatibility problems.
- Replication failures.
- Performance degradation.
- Incomplete rollback.

The assessment should describe both the likelihood and consequences of relevant risks in a production implementation.

### 5.3 Implementation Plan

An implementation plan describes the sequence of operational activities.

For a database security patch:

1. Verify the maintenance authorization.
2. Confirm backup integrity.
3. Check database compatibility.
4. Apply the patch.
5. Restart affected services if required.
6. Validate database availability.
7. Test application connectivity.
8. Record deployment evidence.

### 5.4 Rollback Plan

The rollback plan describes how to recover if implementation fails.

It should specify:

- Recovery prerequisites.
- Previous configuration or software version.
- Backup location and verification.
- Restoration procedure.
- Validation criteria.
- Responsible personnel.

A rollback plan should be technically executable, not merely state that the previous version will be restored.

## 6. Python Implementation

**File:** `change_request_management.py`

The Python implementation provides a repository-independent workflow simulation using standard-library features.

### 6.1 Domain Model

The `ChangeRequest` dataclass represents a documented change.

It contains:

- Request identification.
- Description and justification.
- Classification and priority.
- Affected systems.
- Implementation and rollback plans.
- Workflow status.
- Version information.
- Review decisions.
- Documentation history.
- Audit history.

The `User` dataclass represents authenticated actors and their roles.

### 6.2 Enumeration-Based Classification

The implementation uses enumerations for:

- `ChangeType`
- `Priority`
- `ChangeStatus`
- `Decision`

This prevents inconsistent string-based classification and makes workflow conditions easier to maintain.

### 6.3 Validation and Exceptions

`ChangeValidator` checks mandatory fields and document constraints.

Custom exceptions distinguish:

- Invalid documentation.
- Invalid workflow transitions.
- Authorization failures.
- Duplicate records.
- Other management errors.

This separation helps identify the source of a failure.

### 6.4 Service Architecture

`ChangeManagementService` manages:

- User registration.
- Request creation.
- Documentation updates.
- Submission.
- Review.
- Approval.
- Scheduling.
- Implementation.
- Reporting.
- JSON export.

The service maintains request objects in dictionaries keyed by request identifiers.

Average dictionary lookup is approximately O(1).

### 6.5 Documentation History

Each documentation update records the old and new values.

The implementation also checks the expected document version before allowing a modification.

This provides a simple optimistic concurrency mechanism.

### 6.6 Reporting and Export

The application generates a workflow report containing status, review decisions, documentation modifications, and audit entries.

JSON export makes the request suitable for exchanging structured reporting information.

The JSON file is a reporting artifact, not a replacement for a protected authoritative database.

## 7. JavaScript Implementation

**File:** `change_request_management.js`

The JavaScript implementation uses an event-driven architecture.

It complements the Python implementation by emphasizing event notifications, encapsulation, and asynchronous file handling.

### 7.1 EventEmitter

`ChangeRequestManager` extends Node.js `EventEmitter`.

It emits events when:

- A request is created.
- A workflow status changes.

This allows monitoring or notification services to subscribe to workflow events without embedding their behavior directly into every management operation.

### 7.2 Private State

The class uses private fields:

- `#requests`
- `#users`
- `#processing`

These fields prevent external code from directly modifying the manager's internal collections.

`Map` provides request and user lookup. `Set` supports unique reviewer and affected-system validation.

### 7.3 Asynchronous Operations

JSON export uses the Node.js filesystem promises API.

The `executeExclusive` method illustrates serialized asynchronous operations within a single manager instance.

This is not a distributed transaction mechanism. A production system needs database transactions and concurrency controls across multiple application instances.

### 7.4 Defensive State Access

`structuredClone()` creates a separate snapshot of stored request data.

This reduces accidental modification of internal objects through returned references.

### 7.5 Failure Handling

The implementation distinguishes validation, authorization, transition, and version-conflict errors.

It also handles filesystem export failures without treating a failed export as a successful operation.

## 8. C++17 Implementation

**File:** `change_request_management.cpp`

The C++17 implementation emphasizes explicit domain modeling and a centralized governance engine.

### 8.1 Domain Structures

The principal structures are:

| Structure | Responsibility |
|---|---|
| `User` | Identity and role |
| `ChangeRequest` | Requested modification |
| `Review` | Reviewer decision |
| `DocumentationEntry` | Documentation revision |
| `AuditEvent` | Workflow activity |
| `GovernanceEngine` | Workflow and authorization management |

### 8.2 STL Data Structures

The implementation uses:

- `map` for user and request lookup.
- `set` for unique values and permitted transitions.
- `vector` for documentation, reviews, and evidence.
- `algorithm` for normalization and sorting.

The ordered `map` provides O(log n) lookup, while vector iteration is O(n).

The use of value-based structures provides a straightforward approach to copying and reporting request information.

### 8.3 Governance Engine

The `GovernanceEngine` centralizes:

- Request validation.
- Role authorization.
- Documentation modification.
- Workflow transitions.
- Review decisions.
- Approval threshold evaluation.
- Implementation evidence.
- Reporting.

This design avoids distributing workflow rules across unrelated application functions.

### 8.4 State Transition Enforcement

The transition table defines valid status changes.

For example:

`APPROVED -> SCHEDULED`

is valid, while:

`COMPLETED -> IMPLEMENTING`

is invalid.

Centralizing these rules prevents individual workflow operations from inventing their own transition behavior.

### 8.5 Error Handling

The program uses custom exceptions derived from `runtime_error`.

Invalid documentation and unauthorized operations are rejected explicitly.

Documentation changes are restored if subsequent validation fails.

## 9. Java 17 Implementation

**File:** `ChangeRequestManagement.java`

The Java implementation adopts an enterprise service-layer architecture with explicit domain types and policy objects.

### 9.1 Records and Immutable Data

Java records represent:

- Users.
- Review decisions.
- Documentation modifications.
- Audit events.
- Implementation evidence.

These records provide concise immutable data structures.

`List.copyOf()` prevents consumers from directly modifying exposed collections.

### 9.2 ChangeRequest Aggregate

`ChangeRequest` is the central domain object.

It owns the request's documentation, status, review history, and implementation evidence.

The object validates its own data and controls its state transitions.

### 9.3 Service Layer

`ChangeManagementService` separates application operations from the domain model.

It handles:

- Identity and role checks.
- Request registration.
- Documentation modification.
- Review submission.
- Approval evaluation.
- Scheduling.
- Implementation.
- Reporting searches.

### 9.4 Approval Policy

`ApprovalPolicy` is an immutable policy object containing:

- Required approval count.
- Self-review restrictions.

The service evaluates the actual review decisions against this policy.

This separates the approval rule from the underlying review record.

### 9.5 Java Collections and Streams

Streams are used for:

- Counting approvals.
- Filtering requests.
- Searching workflow states.
- Producing sorted reports.

The implementation favors explicit validation and domain-specific exceptions over unrestricted data modification.

## 10. PostgreSQL Implementation

**File:** `change_request_management.sql`

The PostgreSQL implementation provides a relational model for persistent change management.

It uses a dedicated `change_management` schema.

### 10.1 Relational Model

| Table | Responsibility |
|---|---|
| `users` | Requester, reviewer, manager, and implementer identities |
| `change_requests` | Main change documentation |
| `affected_systems` | Systems affected by each request |
| `documentation_history` | Previous and updated documentation values |
| `review_assignments` | Reviewer assignment records |
| `reviews` | Formal review decisions |
| `review_discussions` | Review-related conversations |
| `approval_policies` | Approval requirements |
| `status_checks` | Automated validation results |
| `implementation_evidence` | Implementation outcomes |
| `audit_log` | Workflow activity |
| `approval_decisions` | Recorded approval evaluations |

### 10.2 Primary and Foreign Keys

Primary keys identify records uniquely.

Foreign keys preserve relationships between requests, users, reviews, policies, and implementation evidence.

For example, each review references an existing change request and an existing reviewer.

This prevents orphaned review records.

### 10.3 Constraints

The database applies:

- Unique request references.
- Unique usernames.
- Valid priority values.
- Mandatory documentation.
- Positive document versions.
- Valid emergency priorities.
- Unique reviewer decisions per request.
- Valid review comments.
- Referential integrity.

These constraints enforce important rules even when records are inserted outside the main application.

### 10.4 Triggers

Three important triggers are implemented.

**Timestamp trigger**

Updates `updated_at` when a change request is modified.

**Status audit trigger**

Records status changes in `audit_log`.

**Review eligibility trigger**

Rejects review submissions by inactive or ineligible users and prohibits self-review.

A documentation trigger prevents ordinary documentation modifications after the request leaves the draft state.

### 10.5 Workflow Function

`transition_change()` provides centralized status transition validation.

It checks:

- Current status.
- Requested destination status.
- Actor identity.
- Actor role.
- Request ownership where relevant.

The function uses `SELECT ... FOR UPDATE` to lock the relevant request during the transition.

This reduces the risk of concurrent transactions making conflicting state changes.

### 10.6 Approval Evaluation

`evaluate_approval()` evaluates an approval policy against recorded reviews.

It considers:

- Policy activation.
- Change category.
- Priority compatibility.
- Required approval count.
- Active reviewer accounts.
- Reviewer eligibility.
- Self-review restrictions.

It records the result in `approval_decisions`.

The approval evaluation and the subsequent status transition are separate operations.

### 10.7 Reporting

The SQL script includes views and queries for:

- Change request overview.
- Documentation history.
- Review discussions.
- Approval results.
- Status check outcomes.
- Priority aggregation.
- Implementation evidence.
- Audit history.

The indexes support common searches by request, system, reviewer decision, and event timestamp.

### 10.8 Transaction Management

The demonstration uses a transaction to process sample change requests.

If an operation raises an error inside a transaction block, PostgreSQL can roll back the affected transaction or savepoint.

The SQL also demonstrates exception handling within a PL/pgSQL block.

For a production application, related approval and transition operations should be performed within a carefully defined transaction boundary.

## 11. Distinguishing Important Workflow Records

Several records exist within a change management system, but they represent different kinds of information.

| Record | What it establishes |
|---|---|
| Change request | What modification is proposed |
| Documentation history | How the proposal's description changed |
| Review | How a reviewer evaluated the proposal |
| Approval decision | Whether authorization requirements were satisfied |
| Status check | Whether an automated condition passed |
| Audit event | Who performed an action and when |
| Implementation evidence | What happened during execution |

A review is not an approval policy.

An approval decision is not implementation evidence.

A successful status check does not independently authorize a change.

A completed change request indicates a recorded implementation outcome, not necessarily that every operational consequence has been permanently eliminated.

## 12. Security and Governance Considerations

### 12.1 Role-Based Access Control

The implementations distinguish five roles.

| Role | Main responsibilities |
|---|---|
| Requester | Create, document, and submit requests |
| Reviewer | Evaluate proposed changes |
| Change Manager | Evaluate approval requirements and schedule work |
| Implementer | Execute authorized modifications |
| Administrator | Perform permitted administrative operations |

A user should receive only the permissions required for their responsibilities.

### 12.2 Separation of Duties

The requester is not permitted to review their own change.

Review decisions and approval authorization are represented separately.

This reduces conflicts of interest and improves accountability.

### 12.3 Audit Integrity

An audit record should identify:

- Actor.
- Action.
- Timestamp.
- Related request.
- Relevant document version.
- Previous and resulting state where applicable.

The example implementations maintain application-level audit histories.

The PostgreSQL audit table provides persistent records, but a production system should also restrict modification and deletion of historical audit records.

### 12.4 Sensitive Documentation

Change requests may contain infrastructure information, security findings, system identifiers, and operational procedures.

Production deployments should apply:

- Authentication.
- Authorization.
- Encryption in transit.
- Encryption at rest.
- Access-controlled exports.
- Input validation.
- Audit retention policies.
- Secure backups.
- Appropriate data retention periods.

The source examples are educational workflow engines and do not provide a complete enterprise identity or security infrastructure.

## 13. Edge Cases and Failure Conditions

| Condition | Expected behavior |
|---|---|
| Empty title | Reject documentation |
| Missing rollback plan | Reject submission |
| Duplicate affected system | Reject request |
| Invalid emergency priority | Reject classification |
| Unknown requester | Reject authorization |
| Inactive reviewer | Reject review |
| Self-review | Reject decision |
| Duplicate review | Reject duplicate decision |
| Insufficient approvals | Prevent approval |
| Stale documentation version | Reject update |
| Invalid transition | Preserve existing status |
| Failed implementation | Record failure evidence |
| Export failure | Report file operation error |

These conditions prevent invalid records from silently progressing through the workflow.

## 14. Performance and Scalability

The in-memory implementations are suitable for controlled simulations and small workflow demonstrations.

Their principal performance characteristics are:

| Operation | Python | JavaScript | C++17 | Java 17 |
|---|---|---|---|---|
| Request lookup | Average O(1) | Average O(1) | O(log n) | Average O(1) |
| User lookup | Average O(1) | Average O(1) | O(log n) | Average O(1) |
| Request filtering | O(n) | O(n) | O(n) | O(n) |
| Reviewer counting | O(r) | O(r) | O(r) | O(r) |
| Documentation history | O(d) traversal | O(d) traversal | O(d) traversal | O(d) traversal |

Here, n represents requests, r represents reviews, and d represents documentation-history entries.

For larger systems:

- Store workflow records in a transactional database.
- Index request identifiers and status fields.
- Paginate reporting queries.
- Archive old documentation according to retention requirements.
- Avoid loading complete audit histories for routine list operations.
- Use optimistic locking or database row locking for concurrent updates.
- Separate notification processing from transactional workflow operations.
- Use structured logs and monitoring.

## 15. Limitations of the Implementations

The implementations demonstrate the core documentation and workflow mechanisms, but several production capabilities require additional infrastructure.

| Area | Current implementation | Production requirement |
|---|---|---|
| Identity | Local user registration | Central identity provider |
| Persistence | In-memory storage or relational database | Durable managed storage |
| Concurrency | Version checks and basic serialization | Database transactions and distributed concurrency controls |
| Notifications | Event output | Reliable notification service |
| Attachments | Structured documentation and JSON export | Secure document storage |
| Audit | Application audit events and SQL records | Tamper-resistant audit infrastructure |
| Scheduling | Status transition | Calendar and maintenance-window integration |
| Risk assessment | Recorded risk description | Formal risk scoring and dependency analysis |
| Rollback | Documented recovery plan | Tested recovery automation |
| Deployment | Simulated workflow | Controlled deployment infrastructure |

The PostgreSQL implementation provides persistent relational storage, but its example permissions and operational configuration must be hardened before production use.

## 16. Execution and File Organization

The six deliverables are designed as independent technical implementations.

| File | Runtime |
|---|---|
| `change_request_management.py` | Python 3.10+ |
| `change_request_management.js` | Node.js 18+ |
| `change_request_management.cpp` | C++17 compiler |
| `ChangeRequestManagement.java` | Java 17 |
| `change_request_management.sql` | PostgreSQL 14+ |
| `README.md` | Markdown |

The Python and JavaScript programs create a JSON report when executed.

The C++17 program prints the workflow report to standard output.

The Java 17 program prints the enterprise workflow and audit report.

The PostgreSQL script creates the schema, tables, constraints, functions, triggers, views, sample data, workflow records, and reporting queries within a transaction.

All five implementations use the same fundamental business scenario: documenting and managing a production database security patch.

This provides a consistent basis for comparing domain modeling, validation, workflow enforcement, documentation versioning, review decisions, approval evaluation, implementation evidence, and auditability across the five technologies.
