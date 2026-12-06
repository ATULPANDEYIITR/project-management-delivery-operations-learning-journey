# Scope Change Management

## 1. Project Scope and Change Control

Project scope defines the work required to deliver an approved project outcome. It identifies the deliverables, boundaries, requirements, exclusions, and acceptance conditions.

Scope change management is the controlled process of evaluating, authorizing, implementing, and documenting changes to that approved scope.

A change is not automatically accepted because a stakeholder requests it. Every proposed change must be evaluated against the project's objectives, cost, schedule, resources, dependencies, risks, and contractual obligations.

The central principle is that the approved scope remains the governing reference until an authorized change is implemented and incorporated into a new baseline.

### Scope management terminology

| Term | Meaning |
|---|---|
| Project scope | Approved work and deliverables |
| Scope baseline | Formally approved reference for project scope |
| Scope item | Individual deliverable or component |
| Scope change | Proposed addition, modification, or removal |
| Change request | Formal record of a proposed change |
| Impact assessment | Evaluation of the consequences of a change |
| Change authority | Person or group authorized to decide on changes |
| Acceptance criteria | Conditions that a deliverable must satisfy |
| Scope creep | Uncontrolled expansion of project scope |
| Gold plating | Adding unrequested features or functionality |
| Change log | Historical record of change requests and decisions |
| Rebaselining | Publishing an updated approved baseline |

## 2. Scope Baseline Management

A baseline provides a controlled reference against which proposed changes can be evaluated.

For example, an enterprise security platform might initially contain:

| Item | Approved deliverable |
|---|---|
| DEL-001 | Authentication service |
| DEL-002 | Reporting dashboard |
| DEL-004 | Security logging service |

Each scope item has an identifier, description, deliverable, and acceptance criteria.

A baseline should be versioned. Version 1 represents the initial approved scope. If an authorized addition is implemented, version 2 represents the revised scope.

The historical baseline must remain available because project managers need to identify what was originally approved and what changed.

### Baseline versioning

The baseline is a complete snapshot, not simply a list of newly submitted requests.

A typical sequence is:

Initial approval
→ Baseline version 1
→ Change request submitted
→ Impact assessment
→ Approval decision
→ Implementation
→ Baseline version 2

The proposed changes and the approved scope are separate records. A submitted change must not modify the existing baseline.

This separation prevents unauthorized requests from becoming part of the contractual or operational scope.

## 3. Scope Change Categories

Three principal change categories are implemented.

### Addition

An addition introduces a deliverable that does not exist in the current baseline.

Example:

An enterprise security project initially includes authentication, reporting, and logging. A stakeholder requests an additional audit analytics dashboard.

The proposed item must contain its own identifier, deliverable, description, and acceptance criteria.

### Modification

A modification changes an existing approved deliverable.

Example:

The authentication service must support an additional authentication method.

The existing scope item retains its identity while its approved definition and version are updated.

### Removal

A removal eliminates an existing deliverable from the approved scope.

Example:

A reporting component is proposed for removal because another approved system provides the required functionality.

Removal requires dependency analysis. A deliverable cannot be removed without examining other deliverables that depend on it.

## 4. Change Request Lifecycle

The lifecycle separates submission, evaluation, authorization, and implementation.

| State | Meaning |
|---|---|
| SUBMITTED | Request formally recorded |
| UNDER_REVIEW | Impact assessment and evaluation in progress |
| APPROVED | Authorized for implementation |
| REJECTED | Change request declined |
| IMPLEMENTING | Approved change is being applied |
| COMPLETED | Implementation and baseline update completed |
| WITHDRAWN | Request withdrawn before a final decision |

### State transitions

The permitted transitions are:

SUBMITTED → UNDER_REVIEW

SUBMITTED → WITHDRAWN

UNDER_REVIEW → APPROVED

UNDER_REVIEW → REJECTED

UNDER_REVIEW → WITHDRAWN

APPROVED → IMPLEMENTING

IMPLEMENTING → COMPLETED

Rejected, completed, and withdrawn requests are terminal states in this model.

An invalid transition is rejected rather than silently changing the request status.

For example, a rejected request cannot move directly to implementation. A new proposal or an explicitly governed reconsideration process is required.

### Request information

A complete change request should contain:

- Unique request identifier.
- Project identifier.
- Request title and description.
- Requesting stakeholder.
- Change category.
- Affected scope item.
- Proposed deliverable definition.
- Priority and risk information.
- Baseline version against which it was submitted.
- Submission timestamp.
- Impact assessment.
- Approval decisions.
- Implementation history.

The baseline version is particularly important. It allows the implementation process to identify whether the original assessment was performed against an outdated scope.

## 5. Impact Assessment

Impact assessment determines how a proposed change affects the project.

A change can appear technically small while introducing substantial cost, schedule, resource, security, or operational consequences.

The implementations use structured assessments.

### Cost impact

Cost impact estimates additional expenditure caused by the proposed change.

Relevant factors include:

- Development expenditure.
- Infrastructure expenditure.
- Licensing costs.
- Testing costs.
- Integration costs.
- Maintenance expenditure.
- Training and support costs.

The additional cost must be evaluated against the approved budget and applicable financial authorization limits.

### Schedule impact

Schedule impact measures the additional time required to implement the proposed change.

Relevant factors include:

- Development effort.
- Integration dependencies.
- Testing duration.
- Approval delays.
- Procurement lead time.
- Deployment constraints.

The schedule assessment must consider dependencies rather than treating the proposed work as an isolated activity.

### Resource impact

Resource impact identifies additional personnel, equipment, infrastructure, and specialist capabilities.

A project can have sufficient budget but insufficient available resources.

### Technical impact

Technical assessment identifies architectural changes, compatibility issues, integration requirements, security implications, and technical constraints.

### Operational impact

Operational assessment considers maintenance, service availability, monitoring, support requirements, and the consequences for existing users.

### Risk assessment

| Risk | Interpretation |
|---|---|
| LOW | Limited and manageable consequences |
| MEDIUM | Requires normal mitigation and monitoring |
| HIGH | Requires enhanced evaluation |
| CRITICAL | Requires designated risk authorization |

The implementations use these categories to demonstrate policy-based decision making.

A production policy may require multiple independent assessments for high-risk changes.

## 6. Approval and Authorization

Approval is the formal decision to accept a proposed change under the project's governance rules.

The person submitting a change is not automatically authorized to approve it.

The example implementations use separate responsibilities.

| Role | Responsibility |
|---|---|
| Project Manager | Coordinates scope control and implementation |
| Technical Lead | Evaluates technical consequences |
| Finance Manager | Evaluates financial consequences |
| Project Sponsor | Provides project-level authorization |
| Risk Officer | Provides designated risk authorization |

### Approval requirements

A change can be approved only after the required conditions have been satisfied.

Typical conditions include:

- Complete impact assessment.
- Cost within the applicable authorization limit.
- Schedule extension within the permitted limit.
- Acceptable risk level.
- Required reviewer decisions.
- Valid project baseline.
- No unresolved critical dependencies.
- Authorized approval decision.

An approval is a recorded decision, not merely evidence that someone has viewed the request.

A decision record should identify the approver, decision, reason, and timestamp.

### Rejection

A rejection prevents the proposed change from entering implementation.

The decision should contain a reason, such as excessive cost, unacceptable risk, schedule impact, or conflict with project objectives.

Rejected changes remain part of the historical record.

### Multiple approvals

Some projects require more than one approval.

For example, a financial change may require sponsor and finance authorization. A critical-risk change may require a designated risk officer.

The approval policy determines the required number and eligibility of approvers.

The JavaScript and PostgreSQL implementations provide configurable approval thresholds. The Python and C++ demonstrations use a simplified single-authorized-approval policy.

## 7. Change Impact and Dependency Management

A project is a collection of related deliverables rather than an isolated list of independent tasks.

Consider the following relationship:

Authentication Service
→ Reporting Dashboard
→ Security Analytics

If the reporting dashboard depends on authentication, removing authentication can affect the reporting deliverable even when the reporting deliverable itself is unchanged.

A dependency relationship should therefore be recorded separately from the scope item.

The implementations use dependency collections and relational tables to represent these relationships.

### Dependency validation

Before publishing a new baseline:

1. Identify the affected scope item.
2. Identify its dependent deliverables.
3. Evaluate technical and operational consequences.
4. Reject invalid removal operations.
5. Validate the resulting baseline.
6. Publish the revised baseline only after validation succeeds.

Dependency validation prevents a new baseline from containing references to nonexistent prerequisites.

The PostgreSQL implementation uses a separate `scope_dependencies` table. The application implementations use sets or collections.

The SQL model includes direct dependency validation. A larger project may require recursive dependency analysis to detect indirect dependencies and cycles.

## 8. Scope Creep and Gold Plating

Scope creep occurs when project scope expands without appropriate evaluation and authorization.

Common causes include:

- Informal stakeholder requests.
- Unrecorded requirements.
- Uncontrolled feature additions.
- Incomplete acceptance criteria.
- Missing impact assessments.
- Weak approval controls.
- Unauthorized implementation.

Gold plating occurs when a team adds functionality that was not requested or approved.

Both can increase project costs, extend schedules, introduce defects, and make acceptance more difficult.

A controlled scope process requires every material scope change to have a traceable decision.

Routine clarification of an existing requirement should not automatically become a scope change. The project manager must determine whether the clarification changes an approved deliverable, acceptance condition, cost, or schedule.

## 9. Implementation Architecture

The five source files provide different engineering perspectives on the same management process.

| File | Engineering perspective |
|---|---|
| Python | Object-oriented workflow simulation |
| JavaScript | Event-driven management and policy evaluation |
| C++17 | State-controlled governance engine |
| Java 17 | Enterprise domain and service architecture |
| PostgreSQL | Relational persistence and database enforcement |

### Python implementation

The Python implementation uses dataclasses and enumerations to model the project domain.

`ScopeItem` represents an approved deliverable.

`ScopeBaseline` represents a versioned scope snapshot.

`ImpactAssessment` records the consequences of a proposed change.

`ChangeRequest` represents the formal request and its history.

`ScopeManager` coordinates submission, assessment, authorization, implementation, and reporting.

The transition table prevents invalid workflow operations.

The implementation uses dictionaries for efficient request and scope-item lookup.

A new baseline is constructed from the previous baseline instead of modifying the previous snapshot.

The JSON export records the project report, current baseline, requests, and audit events.

The demonstration introduces an audit analytics deliverable, evaluates its impact, records sponsor approval, and publishes a new baseline.

### JavaScript implementation

The JavaScript implementation uses Node.js and an event-driven architecture.

`EventEmitter` publishes audit events when important operations occur.

`Map` stores scope items, requests, roles, and approval decisions.

`Set` represents authorized risk approvers.

`ApprovalPolicy` separates approval rules from workflow execution.

`Baseline` provides a versioned snapshot.

The asynchronous implementation method uses a Promise queue to serialize baseline writes. This prevents two concurrent implementation operations from independently publishing conflicting snapshots within the same process.

The implementation also checks the baseline version recorded when the request was submitted.

A request based on an outdated baseline is rejected for reassessment.

Audit export uses exclusive file creation to avoid unintentionally overwriting an existing file.

This implementation demonstrates event-driven processing, asynchronous execution, policy separation, and concurrency control.

### C++17 implementation

The C++ implementation emphasizes explicit domain modeling and controlled state transitions.

Enumerations represent change types, workflow states, roles, decisions, and risks.

Structures represent scope items, impact assessments, requests, approvals, and baselines.

`ScopeGovernance` owns the project state and exposes controlled operations.

STL maps provide indexed access to requests and scope items. Sets represent dependencies and permitted transitions.

The engine evaluates cost, schedule, financial authorization, risk, and dependency constraints.

The implementation constructs a candidate baseline and validates its dependencies before publishing it.

This design emphasizes explicit validation, predictable state management, and efficient collection operations.

### Java 17 implementation

The Java implementation uses an enterprise-oriented domain and service design.

Records represent immutable value objects, including scope items, impact assessments, approval decisions, and audit events.

`ScopeBaseline` maintains an unmodifiable snapshot.

`ScopePolicy` defines a policy evaluation interface.

`StandardScopePolicy` provides the standard evaluation implementation.

`ScopeService` coordinates authorization, request processing, assessment, approval, implementation, and reporting.

Custom exceptions distinguish authorization failures, validation errors, and invalid state transitions.

The synchronized implementation operation protects baseline publication within the running application.

The service also uses streams for request aggregation and status reporting.

### PostgreSQL implementation

The SQL implementation provides persistent relational management of the scope-change lifecycle.

Its schema separates:

- Projects.
- Project users.
- Project memberships.
- Scope baselines.
- Scope items.
- Baseline membership.
- Scope dependencies.
- Change requests.
- Impact assessments.
- Approval policies.
- Approval decisions.
- Request history.
- Audit events.

Primary keys provide record identity.

Foreign keys preserve relationships.

Unique constraints prevent duplicate request numbers and repeated decisions by the same approver.

Check constraints validate important numeric and structured-data conditions.

Indexes support request retrieval, status reporting, audit retrieval, and baseline lookup.

The database uses enumerated types for request states and change categories.

The `validate_change_transition()` trigger prevents invalid status changes.

The approval trigger verifies approver eligibility, project membership, and separation between assessment and approval.

The `evaluate_change_request()` function checks whether the request satisfies applicable approval conditions.

The `record_approval()` procedure records an authorized decision and updates the request state.

The `implement_scope_change()` procedure creates a new baseline inside the calling transaction.

If an operation fails, PostgreSQL can roll back the transaction rather than leaving a partially published baseline.

## 10. Database Relationship Model

The relational structure follows this hierarchy:

Project
→ Project Members
→ Scope Baselines
→ Scope Items
→ Scope Dependencies

Project
→ Change Requests
→ Impact Assessments
→ Approval Decisions
→ Request History

Project
→ Approval Policies
→ Baseline Versions
→ Audit Events

A change request references its project, requester, affected scope item, and original baseline version.

The impact assessment is stored separately because its purpose differs from the request description.

Approval decisions are separate records because multiple authorized users may participate in a decision.

Baseline membership is also separate from the scope item itself. This allows historical baseline snapshots to preserve the scope definition that was approved at a particular point in time.

## 11. Transaction Management and Baseline Publication

Baseline publication is a critical operation.

It must not update the project version while leaving the associated scope items incomplete.

The PostgreSQL implementation performs the following operations within one transaction:

1. Lock and retrieve the change request.
2. Verify its approved state.
3. Verify the original baseline version.
4. Verify implementation authority.
5. Change the request state to implementation.
6. Create the next baseline.
7. Copy the existing baseline membership.
8. Apply the approved addition, modification, or removal.
9. Update the project baseline version.
10. Mark the request completed.
11. Record the audit event.

The transaction ensures that these operations succeed together or fail together.

The JavaScript implementation uses an in-process Promise queue. The Python and C++ implementations demonstrate sequential processing.

A production deployment involving multiple application instances requires database-level concurrency control, transaction isolation, and appropriate row locking.

## 12. Validation and Failure Handling

Scope management requires validation at different levels.

| Validation area | Example failure |
|---|---|
| Request validation | Missing title or description |
| Scope validation | Duplicate deliverable identifier |
| Impact validation | Negative cost or schedule |
| Authorization | Unauthorized user attempts approval |
| Approval | Missing required approval |
| State transition | Rejected request enters implementation |
| Budget control | Change exceeds financial limits |
| Schedule control | Extension exceeds project policy |
| Dependency control | Required deliverable is removed |
| Baseline control | Request references an outdated version |
| Persistence | Database transaction fails |

The implementations use exceptions or database exceptions to prevent invalid operations.

Validation should occur before publishing a revised baseline.

Errors should be recorded with enough context to identify the affected request and operation without unnecessarily exposing confidential project information.

## 13. Security and Governance Controls

Scope-change records can contain contractual, financial, architectural, and operational information.

A production implementation should enforce the following controls:

- Role-based access control.
- Project membership verification.
- Separation of requester, assessor, and approver responsibilities.
- Authorized implementation operations.
- Immutable historical baseline records.
- Auditable decision records.
- Controlled database privileges.
- Encrypted database connections.
- Protected report exports.
- Backup and recovery procedures.
- Transactional baseline publication.

The examples implement basic role validation and audit recording.

Application-level authorization is not a replacement for database access controls. A production deployment should use authenticated identities, database roles, controlled stored-procedure execution, and independently protected audit storage.

The sample SQL database uses demonstration users and fixed identifiers. These records are not a substitute for production authentication or identity management.

## 14. Performance Considerations

Scope management typically involves frequent request retrieval, status filtering, impact analysis, and historical reporting.

The implementations use appropriate data structures for their execution environments.

| Implementation | Relevant design choice |
|---|---|
| Python | Dictionaries provide average constant-time key lookup |
| JavaScript | Maps and Sets provide efficient indexed access and membership checks |
| C++17 | Ordered maps and sets provide logarithmic lookup |
| Java 17 | Hash maps and immutable snapshots support structured access |
| PostgreSQL | Composite and filtered indexes accelerate common queries |

Baseline copying has a cost proportional to the number of scope items.

For small and medium projects, complete baseline snapshots provide straightforward historical traceability.

For very large scope models, more advanced approaches may use incremental baseline changes, normalized version tables, or carefully designed immutable snapshot storage.

Indexes should be selected based on actual query patterns. Excessive indexing increases storage requirements and write costs.

## 15. Practical Scope Management Workflow

A realistic project workflow can be represented as:

Stakeholder identifies a requirement
→ Change request recorded
→ Project manager checks completeness
→ Technical and financial assessment
→ Schedule and resource evaluation
→ Risk evaluation
→ Authorized decision
→ Approved change implementation
→ Acceptance verification
→ Revised baseline publication
→ Audit and reporting

A change request that fails an approval condition should remain outside the approved baseline.

A change that receives approval but is not implemented must also remain outside the completed baseline.

This distinction prevents the project team from confusing authorization with delivery.

## 16. Limitations of the Demonstration

The implementations provide a working scope-management model, not a complete enterprise project-management platform.

The examples intentionally use simplified governance policies.

They do not implement:

- Integration with external project scheduling systems.
- Automated procurement workflows.
- Contractual change-order processing.
- Full cost forecasting and earned-value analysis.
- Multi-project resource optimization.
- Enterprise identity-provider integration.
- Distributed event processing.
- Electronic signature verification.
- Complete indirect dependency and cycle detection.
- Automated rollback of external implementation activities.

The SQL example includes the core relational workflow, but production use requires additional database hardening, ownership controls, row-level security, controlled privileges, and concurrency testing.

The Python, C++, and Java examples demonstrate sequential application workflows. They require persistent storage and distributed concurrency controls before deployment in a multi-user enterprise environment.

The JavaScript example serializes operations only within one process. It does not provide distributed locking across multiple application instances.

## 17. Implementation Execution

| Deliverable | Runtime or execution environment |
|---|---|
| Python | Python 3.10 or later |
| JavaScript | Node.js 18 or later |
| C++17 | C++ compiler supporting C++17 |
| Java | Java 17 |
| PostgreSQL | PostgreSQL 15 or later |

The Python, JavaScript, C++17, and Java 17 programs use standard language capabilities without third-party dependencies.

The PostgreSQL script creates the schema, database objects, sample project records, approval policies, example requests, and reporting queries.

The SQL implementation publishes its approved sample change through a separate transaction.

The examples use the same enterprise security project scenario so that scope definitions, request decisions, impact assessments, and baseline changes can be compared across the five implementations.
