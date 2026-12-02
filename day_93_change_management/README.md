# Project Change Management System

## 1. Project Overview

Project Change Management is a structured process for identifying, evaluating, approving, implementing, and controlling modifications to an approved project baseline.

Changes may originate from stakeholders, project teams, customers, regulators, operational incidents, or technical requirements.

A change can affect several project dimensions:

- Scope and deliverables
- Budget and expenditure
- Schedule and milestones
- Technical architecture
- Quality requirements
- Security controls
- Resource allocation

The system implements a controlled change lifecycle using Python, JavaScript, C++17, Java 17, and PostgreSQL.

The five implementations model the same central business problem through different engineering approaches.

## 2. Change Management Fundamentals

### 2.1 Change Request

A Change Request (CR) is a formally documented proposal to modify an approved project condition.

A request contains:

- Unique request identifier
- Project reference
- Request title
- Business justification
- Description of the proposed modification
- Change category
- Priority
- Requesting stakeholder
- Existing project baseline

A submitted request represents a proposed modification. It does not mean that the project baseline has already changed.

### 2.2 Project Baseline

A baseline is the formally approved reference against which project performance is measured.

The system maintains two distinct concepts:

| Concept | Meaning |
|---|---|
| Baseline | Previously approved project scope, cost, or schedule |
| Proposed change | Requested modification to the baseline |
| Impact assessment | Estimated consequences of accepting the proposal |
| Approved change | Proposal authorized through governance |
| Implemented change | Approved modification executed |
| Updated baseline | Newly authorized reference after controlled incorporation |

For example, a project may have a budget baseline of ₹50 lakh. A proposed modification requiring another ₹3 lakh does not automatically increase the approved project budget.

The additional expenditure must first be assessed and authorized.

### 2.3 Change Categories

| Category | Description | Example |
|---|---|---|
| Scope | Modification of project deliverables | Adding a reporting module |
| Cost | Modification of project expenditure | Additional infrastructure expenditure |
| Schedule | Modification of project timelines | Extending a delivery milestone |
| Technical | Modification of technical implementation | Database migration |
| Security | Modification of security requirements | Introducing stronger authentication |
| Quality | Modification of acceptance criteria | Additional testing requirements |
| Resource | Modification of resource allocation | Assigning additional engineers |

Different categories may require different assessment expertise and approval authorities.

## 3. Change Management Lifecycle

The implementations use an explicit state-transition model.

### 3.1 Lifecycle Diagram

    Change Identification
            |
            v
      Change Submission
            |
            v
      Impact Assessment
            |
            v
        Evaluation
            |
            v
        Review Process
            |
       +----+----+
       |         |
       v         v
    Rejected   Approved
                 |
                 v
              Scheduling
                 |
                 v
             Implementation
                 |
                 v
              Verification
                 |
            +----+----+
            |         |
            v         v
         Failure   Success
            |         |
            v         v
         Rollback   Closure

A request can also return to the submitted state when reviewers request modifications.

### 3.2 Submission

The requester creates a change request containing the business justification, description, category, priority, and baseline information.

Validation prevents incomplete requests and invalid financial or schedule values.

The submission stage does not grant implementation permission.

### 3.3 Impact Assessment

The assessment determines the potential consequences of accepting the proposal.

The implementations model four principal assessment dimensions:

| Dimension | Assessment |
|---|---|
| Financial | Additional project expenditure |
| Schedule | Expected delay in project delivery |
| Risk | Risk score from 1 to 10 |
| Technical | Affected systems, dependencies, and mitigation |

Affected teams are also recorded.

The assessment should consider dependencies, operational interruption, resource availability, regulatory obligations, security exposure, and acceptance criteria.

An impact assessment is an analytical input to a decision. It is not an approval.

### 3.4 Review and Approval

Reviewers examine the proposed change and its impact assessment.

Possible decisions are:

- APPROVE: Accept the proposal subject to the applicable governance policy.
- REJECT: Refuse the proposal.
- REQUEST_CHANGES: Return the proposal for modification and reassessment.

Approval requirements are determined by the governance policy.

### 3.5 Scheduling

An approved change is assigned an implementation window.

Scheduling considers:

- Project dependencies
- Resource availability
- Operational constraints
- Deployment windows
- Maintenance periods
- Risk mitigation arrangements

Approval and scheduling are separate activities. Authorization does not mean that implementation has started.

### 3.6 Implementation

The implementation team executes the approved modification.

The implementation record captures the responsible engineer, implementation plan, result, and execution status.

A successful implementation requires evidence of execution rather than merely an assignment or scheduling record.

### 3.7 Verification

Verification checks whether the implemented change satisfies its acceptance criteria.

Examples include:

- Functional testing
- Integration testing
- Security testing
- Performance testing
- Recovery testing
- User acceptance testing

Verification should be independent of the original requester where required by governance.

A failed verification initiates rollback or corrective action.

### 3.8 Closure

A change can be closed only after successful verification.

Closure records the final status and completes the controlled workflow.

The organization should also reconcile the approved project baseline, implementation evidence, actual expenditure, and revised schedule.

## 4. Impact Assessment and Risk Evaluation

### 4.1 Financial Impact

Financial impact measures the additional expenditure associated with the proposal.

The basic calculation is:

\[
\text{Additional Cost}
=
\text{Proposed Cost}
-
\text{Baseline Cost}
\]

The implementations record additional cost separately from the original baseline.

This avoids incorrectly treating an unapproved expenditure estimate as an actual project expense.

### 4.2 Schedule Impact

Schedule impact measures the expected delay introduced by the proposed change.

\[
\text{Revised Duration}
=
\text{Baseline Duration}
+
\text{Estimated Delay}
\]

This simplified calculation assumes that the delay is additive. Real project schedules may require critical-path analysis because parallel activities and dependencies affect the actual completion date.

### 4.3 Risk Scoring

Risk is represented by an integer between 1 and 10.

| Score | Interpretation |
|---|---|
| 1–3 | Low |
| 4–6 | Moderate |
| 7–8 | High |
| 9–10 | Critical |

A risk score is a governance input, not a complete quantitative risk model.

The assessment should also document the nature of the risk, potential consequences, probability, controls, and mitigation strategy.

### 4.4 Mitigation Planning

Mitigation identifies actions that reduce the probability or impact of adverse outcomes.

Examples include:

- Database backups
- Staged deployments
- Rollback procedures
- Additional testing
- Security reviews
- Resource contingency
- Monitoring and incident escalation

The assessment records both the technical impact and mitigation plan.

## 5. Approval Policy and Governance

### 5.1 Approval Semantics

An approval is an explicit review decision submitted by an eligible reviewer.

It records:

- Reviewer identity
- Decision
- Comments
- Timestamp
- Associated change request

An approval represents acceptance of the proposal under the reviewer's assigned authority.

It does not independently execute the modification.

### 5.2 Dynamic Approval Requirements

The implementations use a configurable approval policy.

The default policy requires two approvals.

Additional approvals are required when:

- Additional expenditure exceeds the financial threshold.
- Risk reaches or exceeds the configured high-risk threshold.
- The change belongs to the security category.

The requirement can be expressed as:

\[
A_{\text{required}}
=
A_{\text{minimum}}
+
I_{\text{financial}}
+
I_{\text{risk}}
+
I_{\text{security}}
\]

Here, each indicator contributes either zero or one according to the configured policy.

A request is approval-eligible when:

\[
A_{\text{approved}} \geq A_{\text{required}}
\]

This is a simplified approval policy. Production systems may require named approval groups, quorum rules, financial delegations, segregation of duties, and approval limits.

### 5.3 Reviewer Eligibility

The requester cannot approve their own change.

The system also prevents duplicate reviewer decisions.

Role-based authorization separates:

- Requesters
- Assessors
- Reviewers
- Project managers
- Engineers
- Verifiers
- Rollback operators

These responsibilities support segregation of duties.

### 5.4 Approval Versus Implementation Authorization

Approval and implementation are distinct controls.

| Approval | Implementation |
|---|---|
| Records a governance decision | Executes the approved modification |
| Evaluates the proposal | Changes the operational environment |
| Requires reviewer authority | Requires implementation authority |
| Does not establish successful execution | Requires implementation evidence |

## 6. Implementation Architecture

### 6.1 Python: Repository-Independent Workflow Simulation

The Python implementation uses object-oriented domain modeling and dataclasses.

Principal components:

| Component | Responsibility |
|---|---|
| `User` | Stores identity, role, and permissions |
| `ChangeRequest` | Stores proposed change and lifecycle state |
| `ImpactAssessment` | Validates impact information |
| `Approval` | Stores review decisions |
| `ChangeManagementSystem` | Coordinates workflow operations |

The `ChangeStatus` and `Decision` enums prevent inconsistent status and decision values.

The `ALLOWED_TRANSITIONS` dictionary defines permitted state transitions.

The authorization mechanism checks permissions before sensitive operations.

The JSON export records request details and audit history without exporting user credentials.

The implementation uses in-memory dictionaries. Its state is lost when the process terminates unless the audit snapshot is persisted.

### 6.2 JavaScript: Event-Driven Change Management

The JavaScript implementation uses Node.js and the standard `EventEmitter` class.

Its architecture separates:

- Domain state
- Approval policy
- Workflow orchestration
- Event notification
- Asynchronous implementation

The `PolicyEngine` evaluates dynamic approval requirements.

The `ChangeManagementEngine` manages requests and emits lifecycle events.

Listeners receive immutable event snapshots instead of direct references to mutable domain objects.

The implementation operation uses asynchronous execution with `async` and `await`.

An implementation failure is recorded in the audit history and propagated to the caller.

The event mechanism supports integration with notification services, monitoring systems, and external workflow consumers.

The example does not implement a durable event queue. Production deployments would require persistent event storage, retry handling, idempotency, and reliable event delivery.

### 6.3 C++17: Governance and State-Transition Engine

The C++ implementation emphasizes explicit domain structures and efficient lookup.

Principal structures include:

- `User`
- `ImpactAssessment`
- `Review`
- `AuditEntry`
- `ChangeRequest`

The `GovernancePolicy` evaluates approval requirements.

The `ChangeManagementEngine` coordinates authorization, assessment, review, scheduling, implementation, verification, rollback, and reporting.

STL containers support the domain model:

| Container | Purpose |
|---|---|
| `map` | Request and user lookup |
| `set` | Roles and unique values |
| `vector` | Audit records and affected teams |

The transition table prevents invalid lifecycle operations.

The use of ordered maps provides logarithmic lookup and insertion complexity.

The implementation uses in-memory state and does not provide concurrent transaction management or persistent storage.

### 6.4 Java 17: Enterprise Service Architecture

The Java implementation uses records, enums, collections, and service classes.

The domain layer includes:

- `User`
- `ImpactAssessment`
- `Review`
- `AuditEntry`
- `ApprovalPolicy`
- `ChangeRequest`

The `ApprovalService` evaluates approval eligibility independently of workflow orchestration.

The `ChangeManagementService` provides the main application operations.

Java records provide immutable representations of users, reviews, assessments, policies, and audit events.

Collections use defensive copying to reduce unintended modifications.

The implementation also separates custom exceptions into validation, authorization, and state-transition failures.

This design provides a foundation for integration with enterprise service layers, authentication systems, transaction management, and persistent repositories.

### 6.5 PostgreSQL: Relational Change Governance

The SQL implementation uses the `change_management` schema.

Its relational structure separates project information, requests, assessment records, approval decisions, execution records, verification results, rollback information, and audit events.

The principal relationships are:

    Projects
       |
       v
    Change Requests
       |
       +---- Impact Assessments
       |          |
       |          +---- Affected Teams
       |
       +---- Change Reviews
       |
       +---- Implementation Records
       |
       +---- Verification Records
       |
       +---- Rollback Records
       |
       +---- Audit History

Governance relationships:

    Users
       |
       +---- User Roles
       |
       +---- Review Decisions
       |
       +---- Implementation Records
       |
       +---- Verification Records

    Approval Policies
       |
       +---- Project Policy Assignments

The SQL schema uses foreign keys to enforce referential integrity and check constraints to reject invalid values.

Unique constraints prevent duplicate request identifiers and duplicate reviewer decisions for a request.

The approval functions evaluate policy requirements from the assessment, project configuration, and change category.

Stored procedures implement important lifecycle operations.

The status trigger creates audit events when request states change.

The audit table has a trigger preventing ordinary updates and deletions.

The reporting view combines project, request, assessment, and approval information.

## 7. State Management and Transition Rules

The lifecycle is implemented as a finite-state machine.

| Current State | Permitted Next State |
|---|---|
| SUBMITTED | UNDER_REVIEW |
| UNDER_REVIEW | APPROVED, REJECTED, SUBMITTED |
| APPROVED | SCHEDULED, ROLLED_BACK |
| REJECTED | None |
| SCHEDULED | IMPLEMENTING, ROLLED_BACK |
| IMPLEMENTING | IMPLEMENTED, ROLLED_BACK |
| IMPLEMENTED | VERIFIED, ROLLED_BACK |
| VERIFIED | CLOSED, ROLLED_BACK |
| CLOSED | None |
| ROLLED_BACK | None |

Returning to SUBMITTED after a request for changes allows the proposal to be revised and reassessed.

Rejected, closed, and rolled-back requests are terminal in the implemented model.

A new proposal should be created when a materially different change is required after a terminal decision.

The state machine prevents operations such as:

- Implementing an unapproved change.
- Scheduling a rejected request.
- Closing an unverified request.
- Verifying an implementation that has not completed.

These restrictions reduce the possibility of uncontrolled project modifications.

## 8. Rollback and Failure Management

Rollback restores an earlier operational condition when an implemented change cannot be safely retained.

Common rollback triggers include:

- Failed integration tests
- Unexpected service interruption
- Security vulnerabilities
- Data corruption
- Performance degradation
- Failed acceptance criteria

The system records a rollback reason and the responsible operator.

Rollback is not equivalent to rejection.

| Rejection | Rollback |
|---|---|
| Occurs during proposal evaluation | Occurs after authorization or during execution |
| Prevents implementation | Reverses or abandons an authorized implementation |
| Does not imply deployment | Indicates an operational recovery action |

The demonstration implementations record rollback as a workflow outcome. They do not actually restore infrastructure, databases, application binaries, or configuration files.

A production rollback system must integrate with deployment automation, backup recovery, infrastructure management, and operational monitoring.

## 9. Auditability and Security

Change management requires a traceable record of decisions and actions.

The implementations maintain audit information covering:

- Request submission
- Impact assessment
- Review decisions
- Status transitions
- Implementation results
- Verification evidence
- Rollback reasons

Security controls include:

- Role-based authorization
- Requester and reviewer separation
- Independent verification
- Input validation
- Duplicate decision prevention
- Controlled lifecycle transitions
- Audit history

The Python and JavaScript examples use application-level permission checks.

The C++ implementation uses explicit role checks.

The Java implementation separates domain objects and authorization services.

The PostgreSQL implementation models user roles and database-side authorization checks.

The PostgreSQL audit trigger provides protection against ordinary update and delete operations. It does not make audit data tamper-proof against database owners or sufficiently privileged administrators.

Production environments should use database privileges, restricted administrative access, protected backups, centralized identity management, encryption, and independently retained audit records.

## 10. Database Design and Performance

### 10.1 Referential Integrity

Foreign keys maintain relationships between projects, users, requests, reviews, assessments, and execution records.

For example, a review cannot reference a nonexistent change request.

### 10.2 Indexing

The SQL implementation includes indexes for:

- Project and status retrieval
- Priority-based request reporting
- Review decisions
- Risk assessment
- Audit history
- JSONB audit details

These indexes support common reporting and workflow queries.

Additional indexes should be selected from actual query plans and observed workload patterns.

### 10.3 Transactions

Workflow operations that modify multiple related records should execute within a transaction.

For example, an implementation completion operation updates the implementation record and the change request status.

If either operation fails, the transaction should roll back to avoid inconsistent state.

The SQL procedures use row-level locking where important workflow transitions require serialized access.

### 10.4 Concurrency

Concurrent reviewers or project managers may attempt to process the same request.

The database implementation uses `SELECT ... FOR UPDATE` in critical operations to prevent conflicting transitions.

A production service should also consider idempotency keys, transaction retry policies, optimistic version checks, and consistent lock ordering.

## 11. Validation and Failure Conditions

The implementations explicitly validate:

| Condition | Expected Handling |
|---|---|
| Missing request title | Reject submission |
| Negative cost | Reject input |
| Negative schedule delay | Reject assessment |
| Risk outside 1–10 | Reject assessment |
| Missing mitigation plan | Reject assessment |
| Unknown user | Reject operation |
| Unauthorized role | Authorization failure |
| Duplicate reviewer | Reject review |
| Self-approval | Reject review |
| Invalid state transition | Reject transition |
| Missing implementation evidence | Reject completion |
| Failed verification | Initiate rollback |
| Missing verification evidence | Reject verification |
| Invalid closure attempt | Reject closure |

These controls prevent invalid business operations before they affect the workflow.

## 12. Running the Implementations

### Python

Requirements: Python 3.10 or later.

Save the first implementation as `change_management.py`.

Run:

`python change_management.py`

The demonstration produces a project report and an audit JSON file.

### JavaScript

Requirements: Node.js 18 or later.

Save the second implementation as `change_management.js`.

Run:

`node change_management.js`

The demonstration uses asynchronous implementation and lifecycle event notifications.

The audit export uses exclusive file creation to avoid accidental overwriting.

### C++17

Requirements: A C++17-compatible compiler.

Save the third implementation as `change_management.cpp`.

Compile:

`g++ -std=c++17 -O2 -Wall -Wextra -pedantic change_management.cpp -o change_management`

Run:

`./change_management`

On Windows:

`change_management.exe`

### Java 17

Requirements: JDK 17 or later.

Save the fourth implementation as `ChangeManagementSystem.java`.

Compile:

`javac ChangeManagementSystem.java`

Run:

`java ChangeManagementSystem`

### PostgreSQL

Requirements: PostgreSQL 15 or later.

Save the SQL implementation as `change_management.sql`.

Execute:

`psql -U postgres -d postgres -f change_management.sql`

The script creates the schema, domain types, tables, constraints, indexes, functions, procedures, triggers, sample records, and reporting queries.

It should be executed using an account authorized to create schemas, tables, functions, procedures, and triggers.

## 13. Testing Scenarios

The following scenarios represent important workflow and governance conditions.

| Scenario | Expected Result |
|---|---|
| Valid low-risk change | Normal approval workflow |
| High financial impact | Additional approval required |
| High-risk change | Additional approval required |
| Security change | Security-specific approval requirement |
| Requester attempts approval | Authorization failure |
| Reviewer submits duplicate decision | Validation failure |
| Reviewer rejects a change | REJECTED |
| Reviewer requests modification | Return to SUBMITTED |
| Engineer implements unapproved request | State-transition failure |
| Implementation succeeds | IMPLEMENTED |
| Verification succeeds | VERIFIED |
| Verification fails | Rollback workflow |
| Manager closes unverified change | State-transition failure |
| Unauthorized rollback | Authorization failure |

## 14. Limitations and Production Considerations

The implementations are educational workflow models rather than complete enterprise project-management platforms.

Important limitations include:

- Python, JavaScript, C++, and Java store workflow state in memory.
- The demonstrations do not provide distributed transaction management.
- Approval policies are simplified and use fixed configurable thresholds.
- Reviewers are not mapped to detailed organizational approval hierarchies.
- Schedule calculations do not implement full critical-path analysis.
- Financial assessments do not integrate with accounting systems.
- Implementation operations do not deploy actual infrastructure changes.
- Rollback records do not execute infrastructure recovery.
- Audit history requires additional controls for tamper resistance.
- The SQL sample does not provide a complete production identity-management system.

A production implementation should introduce persistent identity management, granular authorization, configurable governance policies, durable workflow events, concurrency controls, encrypted storage, operational monitoring, backup procedures, and formal audit retention.

The essential distinction remains that a proposed project change, its assessment, its approval, its implementation, and its verification are separate controlled activities. Each requires its own evidence and authorization.
