# Change Approval Management System

## 1. Introduction

Change approval is a controlled decision-making process used to determine whether a proposed modification to an information system, application, infrastructure component, security configuration, or business service can proceed.

The process evaluates the justification, technical impact, operational consequences, security implications, implementation method, recovery arrangements, and authorization requirements of a change.

A change request is a formal record describing a proposed modification. Approval is a decision made by an authorized person after evaluating the request against established policies.

Approval does not mean that implementation has already occurred. It establishes permission to proceed under specified conditions.

This project implements a change approval workflow through five independent technical perspectives:

| File | Engineering perspective |
|---|---|
| Python | Repository-style workflow simulation and change lifecycle management |
| JavaScript | Event-driven approval processing and asynchronous validation |
| C++17 | Governance engine and merge-style eligibility evaluation |
| Java 17 | Enterprise domain model and policy-driven authorization |
| PostgreSQL | Relational workflow, integrity enforcement, reporting, and audit records |

The implementations use a common business scenario: a production database security upgrade that affects transaction processing and customer-facing services.

## 2. Understanding Change Approval

Change approval establishes whether a proposed modification satisfies the conditions necessary for implementation.

A change may introduce:

- New functionality.
- Software upgrades.
- Infrastructure modifications.
- Network configuration changes.
- Security control modifications.
- Database schema changes.
- Application configuration updates.
- Operational process changes.

A change should be evaluated before implementation because an apparently minor modification can affect service availability, confidentiality, integrity, performance, regulatory compliance, or operational continuity.

### 2.1 Change request information

A properly documented request contains the following information:

| Attribute | Purpose |
|---|---|
| Change identifier | Unique request identification |
| Title | Short description |
| Description | Business and technical justification |
| Requester | Person responsible for initiating the request |
| Change category | Standard, normal, or emergency |
| Risk classification | Estimated exposure and potential consequences |
| Impact assessment | Identification of affected services and users |
| Implementation plan | Ordered implementation activities |
| Testing evidence | Verification that the proposed modification has been tested |
| Rollback plan | Recovery procedure if implementation fails |
| Maintenance window | Authorized implementation period |
| Approvals | Formal decisions by authorized reviewers |

The quality of the request directly affects the quality of the approval decision.

An incomplete implementation plan or missing rollback procedure can prevent authorization even when the technical change appears reasonable.

## 3. Change Categories

The implementations distinguish three categories.

### Standard change

A standard change is a repeatable, documented, low-risk activity performed under an established procedure.

Examples include routine maintenance operations that have already been assessed and authorized through an approved standard process.

Standard changes may use predefined authorization arrangements. Their execution must still follow the applicable procedure and monitoring requirements.

### Normal change

A normal change requires assessment before authorization.

Examples include:

- Database upgrades.
- Application infrastructure modifications.
- Security configuration changes.
- Network architecture modifications.

The request undergoes risk assessment, technical validation, review, and approval before implementation.

### Emergency change

An emergency change addresses an urgent situation, such as an active security incident or critical service failure.

Emergency processing may use an expedited authorization procedure. It should not eliminate accountability, documentation, or retrospective review.

The emergency procedure must identify the authorized decision-makers, permitted actions, evidence requirements, and post-implementation assessment.

## 4. Risk Assessment

Risk classification determines the level of scrutiny required before a change can proceed.

The implementations use four risk levels.

| Risk | Typical characteristics | Approval intensity |
|---|---|---|
| LOW | Limited impact and predictable execution | Lower |
| MEDIUM | Moderate service or operational impact | Moderate |
| HIGH | Significant security, service, or business consequences | High |
| CRITICAL | Potentially severe organizational consequences | Highest |

Risk should be assessed using both likelihood and impact.

A basic conceptual model is:

Risk score = Likelihood × Impact

A numerical risk score is an assessment aid, not an automatic authorization decision.

A complete assessment should consider:

- Service criticality.
- Number of affected users.
- Data sensitivity.
- Security exposure.
- Availability requirements.
- Dependency relationships.
- Recovery time.
- Financial and operational consequences.
- Regulatory obligations.

The Python, JavaScript, C++, and Java programs implement risk-specific approval policies. PostgreSQL stores these policies in relational tables.

## 5. Change Approval Lifecycle

The implemented workflow separates preparation, authorization, execution, and completion.

### 5.1 Lifecycle states

| State | Meaning |
|---|---|
| DRAFT | Request is being prepared |
| SUBMITTED | Request has been formally submitted |
| UNDER_REVIEW | Assessment and approval decisions are being collected |
| APPROVED | Authorization requirements have been satisfied |
| REJECTED | An authorized reviewer rejected the request |
| SCHEDULED | Approved implementation has been scheduled |
| IMPLEMENTING | Implementation is in progress |
| COMPLETED | Implementation finished successfully |
| FAILED | Implementation failed |
| ROLLED_BACK | Recovery procedure was executed |
| CANCELLED | Request was withdrawn or cancelled |

The lifecycle is represented as follows:

    DRAFT
      |
      v
    SUBMITTED
      |
      v
    UNDER_REVIEW
      |
      +------> REJECTED
      |
      +------> DRAFT (changes requested)
      |
      v
    APPROVED
      |
      v
    SCHEDULED
      |
      v
    IMPLEMENTING
      |
      +------> FAILED
      |           |
      |           v
      |       ROLLED_BACK
      |
      v
    COMPLETED

Not every state can transition directly into every other state.

For example, an unapproved request cannot move directly into implementation.

The implementations validate state transitions to prevent unauthorized progression.

### 5.2 Submission

Submission establishes that the requester considers the documentation ready for assessment.

The requester is responsible for supplying accurate information.

The system checks that mandatory information exists before allowing submission.

### 5.3 Assessment

The assessment examines the proposed modification and its operational consequences.

The assessment should establish:

- Whether the proposed modification is justified.
- Which services and dependencies are affected.
- Whether security controls are adequate.
- Whether testing is sufficient.
- Whether implementation risks are understood.
- Whether a recovery procedure exists.
- Whether the proposed maintenance window is appropriate.

### 5.4 Authorization

Authorization is the formal decision that permits a change to proceed.

The decision must satisfy the configured approval policy.

A change manager or other authorized governance role verifies that the required conditions have been fulfilled.

### 5.5 Implementation

Implementation is performed by an authorized implementer.

The implementer should follow the approved implementation plan and remain within the approved scope.

A materially different implementation may require reassessment and renewed authorization.

### 5.6 Completion and recovery

A completed change should have implementation evidence and an outcome record.

If implementation fails, the responsible team records the failure and executes the approved recovery procedure where necessary.

Rollback is not simply a change of status. It represents an operational recovery activity that should be documented and verified.

## 6. Approval Semantics and Separation of Duties

An approval is a formal decision made by an authorized person.

It is distinct from:

- Submission of the request.
- Technical review.
- A comment or recommendation.
- Automated test results.
- Implementation authorization.
- Actual deployment.

An approval decision should include:

1. The identity of the decision-maker.
2. The request being evaluated.
3. The decision.
4. The rationale.
5. The decision timestamp.

The implementations support three decision types.

| Decision | Meaning |
|---|---|
| APPROVE | Reviewer accepts the proposed change |
| REJECT | Reviewer does not authorize the proposed change |
| REQUEST_CHANGES | Additional work or documentation is required |

An approval represents an individual review decision. It does not independently guarantee that the entire request is eligible for implementation.

### 6.1 Eligible approvers

An eligible approver must satisfy the policy associated with the request.

For example, a high-risk database security modification requires service ownership and security expertise.

The demonstration policies use the following requirements:

| Risk | Minimum approvals | Required roles |
|---|---:|---|
| LOW | 1 | TEAM_LEAD |
| MEDIUM | 2 | TEAM_LEAD, SERVICE_OWNER |
| HIGH | 2 | SERVICE_OWNER, SECURITY_OFFICER |
| CRITICAL | 3 | SERVICE_OWNER, SECURITY_OFFICER, CHANGE_MANAGER |

These are illustrative organizational policies. Real organizations should configure their requirements according to their governance structure.

### 6.2 Separation of duties

Separation of duties prevents one individual from exercising incompatible responsibilities.

The implementations prevent a requester from approving their own change.

Other useful organizational restrictions include:

- Reviewers should have appropriate technical or operational competence.
- Approvers should not be permitted to modify their own approval evidence.
- Implementation access should be controlled separately from authorization.
- Emergency exceptions should be documented.
- Conflicting organizational responsibilities should be evaluated.

The database enforces unique approval decisions per reviewer and request. The application implementations also validate reviewer eligibility.

### 6.3 Approval count versus approval coverage

An approval count alone is insufficient when an organization requires approval from different functional areas.

For example, two approvals from two team leaders may not satisfy a policy requiring one service owner and one security officer.

The eligibility engines therefore evaluate both:

- The minimum number of approvals.
- The presence of all required approval roles.

This prevents the approval threshold from being treated as the only authorization condition.

## 7. Automated Validation and Status Checks

Automated checks provide objective evidence that specified conditions have been evaluated.

Examples include:

| Check | Purpose |
|---|---|
| Security test | Validates relevant security controls |
| Integration test | Checks interaction with dependent systems |
| Backup verification | Confirms recovery preparation |
| Configuration validation | Checks deployment configuration |
| Performance test | Evaluates expected performance |
| Access-control test | Verifies authorization behavior |

A check can be pending, passed, or failed.

An approval should not override a mandatory failed validation check unless an explicitly authorized exception policy permits it.

The JavaScript implementation uses asynchronous operations and Promises to represent independent checks.

The PostgreSQL implementation records check names, outcomes, execution identities, and timestamps.

The C++ and Java implementations evaluate recorded check results before authorizing the change.

## 8. Change Approval Versus Technical Review and Repository Governance

Change approval is related to software development governance, but it is not identical to pull request approval or branch protection.

These concepts operate at different levels.

| Mechanism | Primary purpose |
|---|---|
| Change Request | Proposes a modification to a controlled system |
| Pull Request | Proposes source-code changes between repository branches |
| Code Review | Evaluates the technical quality of proposed source-code changes |
| Approval | Records an authorized decision |
| Status Checks | Provide automated validation results |
| Branch Protection | Enforces repository-level merge conditions |
| Change Authorization | Determines whether a controlled operational change may proceed |

A pull request can form part of the technical implementation workflow for a change request.

For example, a database security upgrade may require:

1. A formal operational change request.
2. A source-code pull request containing configuration changes.
3. Technical code review.
4. Repository approval and branch-protection compliance.
5. Operational change approval.
6. Scheduled deployment.
7. Post-deployment validation.

The two approval processes may share evidence, but they are not interchangeable.

A source-code pull request can be approved while the corresponding production change remains unauthorized.

Likewise, operational change approval does not automatically satisfy source-code review or repository merge restrictions.

## 9. Repository Development and Operational Change Workflow

A controlled software modification can be represented through two connected workflows.

### Software development workflow

    Source Branch
         |
         v
    Pull Request
         |
         v
    Code Review
         |
         v
    Review Decisions
         |
         v
    Automated Checks
         |
         v
    Branch Protection
         |
         v
    Merge

### Operational change workflow

    Change Request
         |
         v
    Risk and Impact Assessment
         |
         v
    Technical and Operational Review
         |
         v
    Approval Decisions
         |
         v
    Eligibility Evaluation
         |
         v
    Change Authorization
         |
         v
    Scheduled Implementation
         |
         v
    Verification
         |
         v
    Completion or Rollback

The development workflow controls the integration of source-code changes.

The operational workflow controls authorization to modify a production or otherwise governed environment.

## 10. Implementation Architecture

### 10.1 Python implementation

The Python program models the workflow through object-oriented domain entities.

Important structures include:

- `User`: organizational identity and roles.
- `ChangeRequest`: proposed modification and current state.
- `Approval`: individual decision and rationale.
- `ApprovalPolicy`: approval requirements.
- `ChangeManagementSystem`: workflow orchestration.

Python dictionaries provide direct access to users and change requests through unique identifiers.

Sets are used to track required and passed status checks.

Enums prevent arbitrary status and decision values.

Dataclasses provide structured representations of domain objects.

The exception hierarchy distinguishes validation errors, authorization failures, and invalid state transitions.

The demonstration processes a high-risk production database modification.

It records independent service-owner and security-officer approvals before authorization.

The audit export uses JSON to preserve the recorded decision history.

### 10.2 JavaScript implementation

The JavaScript implementation emphasizes asynchronous operations and event-driven architecture.

The `ApprovalEngine` extends Node.js `EventEmitter`.

Important mechanisms include:

- `Map` for indexed user and change storage.
- `Set` for unique role and service information.
- Promises for asynchronous validation.
- Event listeners for audit notifications.
- Private repository storage.
- Immutable event and approval records.

The `runCheck()` method executes validation operations asynchronously.

Multiple independent checks can be executed concurrently with `Promise.all()`.

The event system records significant state changes and approval decisions.

This design is useful when approval processing depends on independent external validation services.

The file export uses the Node.js filesystem API and restrictive file permissions.

A production deployment should also use authenticated event consumers, durable event storage, and explicit access controls.

### 10.3 C++17 implementation

The C++ program provides a governance engine based on explicit domain structures and policy evaluation.

Important structures include:

- `User`
- `ChangeRequest`
- `Approval`
- `StatusCheck`
- `ApprovalPolicy`
- `Evaluation`

The `GovernanceEngine` class maintains the workflow and evaluates authorization conditions.

The `evaluate()` method examines:

1. Current request status.
2. Approval count.
3. Required approval roles.
4. Testing completion.
5. Rollback availability.
6. Maintenance window.
7. Validation check outcomes.

The method returns an `Evaluation` containing an eligibility result and explanations.

The engine separates evaluation from authorization.

This distinction is important because identifying eligibility and performing an authorized state transition are different operations.

The standard library provides maps, sets, vectors, and algorithms without third-party dependencies.

### 10.4 Java 17 implementation

The Java program provides an enterprise-oriented domain model.

Java records represent immutable organizational and decision information.

The `ChangeRequest` class maintains controlled mutable workflow state.

The `Policy` record defines risk-based approval requirements.

The `ChangeService` coordinates the domain operations.

Custom exceptions represent:

- Authorization failures.
- Validation failures.
- Invalid state transitions.

The `Evaluation` record returns a structured eligibility result.

The implementation uses `EnumMap` for risk and status-oriented data, ordinary maps for indexed records, and streams for reporting.

This design separates business rules from the execution of the workflow.

The audit collection provides a structured record of important events.

A production system would normally persist these records transactionally rather than relying on in-memory collections.

### 10.5 PostgreSQL implementation

The database provides persistent relational storage.

Its schema separates organizational identity, policy configuration, change records, approval decisions, validation checks, deployment records, and audit events.

The principal tables are:

| Table | Responsibility |
|---|---|
| `app_users` | User identities |
| `roles` | Organizational roles |
| `user_roles` | User-role assignments |
| `services` | Managed services |
| `approval_policies` | Risk-specific authorization requirements |
| `policy_required_roles` | Required reviewer roles |
| `change_requests` | Change request records |
| `change_services` | Affected service relationships |
| `approval_decisions` | Individual approval decisions |
| `status_checks` | Validation outcomes |
| `audit_events` | Workflow history |
| `deployments` | Implementation outcomes |

The database uses primary keys, foreign keys, unique constraints, check constraints, indexes, functions, procedures, and triggers.

The `evaluate_change_eligibility()` function evaluates the conditions associated with a request.

The `authorize_change()` procedure verifies the change manager's role and checks eligibility before changing the request status.

The approval trigger prevents requesters from approving their own requests.

The immutable-decision trigger prevents the direct modification or deletion of recorded approval decisions.

The audit trigger records change request insertions and updates.

## 11. PostgreSQL Integrity and Transaction Management

Relational constraints protect the consistency of stored information.

### Primary keys

Primary keys uniquely identify records.

For example, `change_id` identifies a change request independently of its human-readable reference number.

### Foreign keys

Foreign keys prevent invalid references.

An approval cannot reference an approver who does not exist in the user table.

A service association cannot reference a nonexistent service.

### Unique constraints

The combination of `change_id` and `approver_id` prevents multiple decisions from the same approver for the same approval cycle.

The current schema uses one approval decision per reviewer per request. Organizations requiring multiple formal review cycles should introduce an explicit review-cycle entity.

### Check constraints

Check constraints enforce conditions such as:

- Positive approval thresholds.
- Nonempty descriptions.
- Valid maintenance-window ordering.
- Mandatory rollback information for high-risk requests.

### Indexes

Indexes improve retrieval performance.

The implementation indexes status, risk, requester, approval decisions, validation checks, and audit timestamps.

The GIN index on audit JSON supports queries involving structured audit details.

### Transactions

The authorization operation is executed within a transaction.

This prevents a partially completed authorization operation from being committed.

For concurrent production approval workflows, row locking and transaction isolation must be selected according to the application's concurrency requirements.

## 12. Merge Eligibility and Operational Change Eligibility

Eligibility is the result of evaluating all mandatory conditions.

The distinction between approval and eligibility is fundamental.

A request may contain two valid approvals but still be ineligible because:

- The maintenance window is missing.
- Testing has not been completed.
- A required reviewer role is absent.
- A mandatory security check has failed.
- The rollback plan is missing.
- The request is no longer in the review state.

The implemented engines use a policy evaluation approach.

Conceptually:

    Eligible =
        Valid State
        AND Required Approval Count
        AND Required Approval Roles
        AND Completed Testing
        AND Required Recovery Plan
        AND Valid Maintenance Window
        AND Successful Mandatory Checks

The exact conditions depend on the applicable risk policy.

The word merge in source-code governance describes integration of changes into a target branch. Operational change eligibility instead determines whether an authorized production modification may proceed.

The two processes can be connected, but they must retain separate authorization rules.

## 13. Failure Conditions and Edge Cases

The implementations account for several failure conditions.

| Failure | Expected behavior |
|---|---|
| Unknown requester | Reject request creation |
| Inactive user | Deny access |
| Empty title | Reject validation |
| Missing description | Reject validation |
| Missing affected service | Reject request |
| Missing rollback plan | Reject high-risk request |
| Self-approval | Deny decision |
| Ineligible reviewer | Deny decision |
| Duplicate approval | Reject duplicate |
| Missing approval roles | Mark ineligible |
| Failed status check | Prevent authorization |
| Missing maintenance window | Prevent authorization |
| Invalid transition | Raise an error |
| Failed implementation | Record failure |
| Missing recovery procedure | Prevent rollback |
| Incomplete request | Prevent submission or authorization |

### 13.1 Stale approvals

An approval should not automatically remain valid after material changes to the proposal.

For example, if a database upgrade changes its implementation scope, risk profile, or affected services, earlier approval decisions may no longer represent informed acceptance of the revised proposal.

A production implementation should associate approvals with a request version or approval cycle.

When a material modification occurs, the system should invalidate or supersede affected approvals and require reassessment.

The example programs use a simplified single-cycle approval model. PostgreSQL includes a request version field, but the demonstration does not implement full version-bound approval invalidation.

### 13.2 Concurrent approval decisions

Two reviewers may attempt to submit decisions at nearly the same time.

Database uniqueness constraints prevent duplicate decisions by the same reviewer.

Row locking in the approval trigger serializes decisions against the relevant change request.

A production service should also use transaction boundaries and retry handling for serialization failures and deadlocks.

### 13.3 Reviewer deactivation

An inactive reviewer must not provide a new approval.

The evaluation implementations also check reviewer activity when counting approvals.

For production audit requirements, an organization may choose to preserve the validity of a decision made while the reviewer was active. This requires recording eligibility and organizational status at decision time rather than relying only on the current account state.

### 13.4 Approval withdrawal and dismissal

Approval withdrawal should be represented as an explicit, auditable action rather than deletion of the original decision.

The sample implementations preserve recorded decisions and do not provide a full withdrawal or dismissal workflow.

A production implementation should use superseding events and approval-cycle identifiers.

## 14. Security and Governance Considerations

Change approval systems can authorize modifications to sensitive production environments. Their security controls should therefore be treated as part of the operational governance architecture.

Important controls include:

- Role-based access control.
- Separation of duties.
- Strong user authentication.
- Least-privilege database permissions.
- Immutable audit retention.
- Controlled emergency authorization.
- Protected deployment credentials.
- Approval versioning.
- Monitoring of unauthorized transitions.
- Independent verification of implementation.
- Secure handling of sensitive operational information.

### Audit integrity

An audit event should identify:

- The affected request.
- The responsible actor.
- The action.
- The decision or state transition.
- The timestamp.
- Relevant supporting evidence.

The database trigger records change-request modifications. A production environment should extend audit coverage to decisions, checks, deployments, policy changes, and user-role modifications.

For stronger protection, audit records should be written through controlled database procedures and replicated to a separately protected audit store.

### Authorization boundaries

Application-level validation alone is insufficient when users can directly modify database records.

Database roles and grants should restrict access to sensitive tables and procedures.

The deployment service should independently verify authorization before executing a production change.

### Emergency changes

Emergency procedures should specify:

- Who can declare an emergency.
- Who can authorize the change.
- Which controls can be expedited.
- What evidence must be retained.
- When retrospective review is required.

Emergency classification should not become a mechanism for avoiding ordinary approval requirements.

## 15. Performance and Scalability

The implementations use indexed in-memory collections or relational indexes to avoid unnecessary linear searches.

For the in-memory implementations:

- Dictionary and map lookups are expected to take approximately O(1) time.
- Set membership is expected to take approximately O(1) time.
- Approval evaluation is approximately O(A + R + C), where A is the number of approvals, R is the number of required roles, and C is the number of checks.

For PostgreSQL:

- B-tree indexes support common equality and ordering queries.
- The GIN index supports structured JSONB searches.
- Foreign-key relationships preserve referential integrity.
- Aggregation queries provide approval and status reports.

Large deployments should consider:

- Pagination for audit reports.
- Archival of historical records.
- Partitioning high-volume audit tables.
- Caching stable policy configuration.
- Durable asynchronous event processing.
- Monitoring slow database queries.
- Concurrency control for approval decisions.
- Retention and deletion policies.

## 16. Practical Scenario: Production Database Security Upgrade

The five implementations use a common scenario.

An organization intends to upgrade database encryption and access controls for a production transaction database.

The request has the following characteristics:

| Attribute | Value |
|---|---|
| Change category | NORMAL |
| Risk | HIGH |
| Requester | Ananya |
| Service owner | Priya |
| Security officer | Arjun |
| Change manager | Meera |
| Implementer | Dev |
| Testing | Completed |
| Rollback plan | Available |
| Maintenance window | Defined |
| Required approvals | Two |
| Required roles | SERVICE_OWNER and SECURITY_OFFICER |

The process is:

1. Ananya creates and submits the request.
2. Meera starts the review process.
3. Security, backup, and integration checks are recorded.
4. Priya approves the operational impact.
5. Arjun approves the security assessment.
6. The eligibility engine evaluates all conditions.
7. Meera authorizes the change.
8. The change is scheduled.
9. Dev executes the implementation.
10. The system records successful completion.

If the security check fails, the eligibility engine prevents authorization.

If the implementation fails after authorization, the failure is recorded and the recovery plan can be executed.

This scenario demonstrates that approval, eligibility, scheduling, implementation, and completion are separate workflow operations.

## 17. Limitations of the Implementations

The programs are educational workflow models rather than complete enterprise change-management platforms.

| Area | Current implementation | Production consideration |
|---|---|---|
| Authentication | Predefined user identities | Enterprise identity provider |
| Authorization | Role-based validation | Fine-grained policy enforcement |
| Approval | One decision per reviewer | Versioned approval cycles |
| Risk | Predefined classifications | Formal risk assessment |
| Checks | Simulated validation | Integrated testing services |
| Audit | In-memory or relational events | Protected, durable audit storage |
| Scheduling | Recorded maintenance window | Calendar and conflict management |
| Deployment | Simulated state transition | Controlled deployment orchestration |
| Rollback | Recorded recovery plan | Verified recovery execution |
| Notifications | Console output or events | Durable notification service |
| Concurrency | Basic collection and database controls | Distributed coordination |
| Emergency changes | Category support | Dedicated emergency governance |

The Python, JavaScript, C++, and Java implementations maintain state in memory. Restarting those applications loses their records.

The PostgreSQL implementation provides persistence, but a production deployment still requires carefully managed permissions, migrations, backups, monitoring, and transaction boundaries.

The sample approval policies are illustrative. They should not be interpreted as universally applicable organizational requirements.
