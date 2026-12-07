# Schedule Changes: Managing Timeline Changes

## 1. Project Schedule Change Management

Schedule change management is the controlled process of identifying, assessing, approving, implementing, and monitoring modifications to an approved project timeline.

A project schedule represents planned work, task durations, dependencies, resources, milestones, and completion dates. Changes become necessary when actual project conditions differ from the assumptions used to establish the original schedule.

Common causes include:

- Unexpected technical complexity.
- Delayed material or equipment delivery.
- Resource shortages.
- Changes in project scope.
- Regulatory requirements.
- Dependencies on external organisations.
- Testing and quality-assurance failures.
- Unplanned operational interruptions.

The objective is to control the consequences of these changes without losing visibility of the original commitments.

## 2. Schedule Management Terminology

| Term | Meaning |
|---|---|
| Project schedule | Time-based representation of project activities |
| Task | A defined unit of project work |
| Milestone | A significant project event or achievement |
| Dependency | A relationship between two activities |
| Baseline | An approved reference version of the schedule |
| Schedule variance | Difference between planned and actual timing |
| Change request | Formal proposal to modify an approved schedule |
| Impact assessment | Evaluation of consequences of a proposed change |
| Change approval | Formal authorisation to implement a change |
| Critical path | Longest dependency-driven path determining minimum project completion time |
| Float | Time an activity can move without affecting a defined downstream date |
| Resource allocation | Assignment of personnel, equipment, or other resources |
| Change implementation | Execution of an approved schedule modification |
| Change log | Historical record of schedule modifications |

## 3. Schedule Baselines and Current Schedules

A baseline is the approved reference against which project performance and schedule changes are measured.

Three schedule representations must remain distinct.

| Representation | Purpose |
|---|---|
| Original baseline | Records the initially approved commitments |
| Current baseline | Represents the latest formally approved schedule |
| Working schedule | Represents the current operational plan, including ongoing execution information |

Changing a task's working dates does not automatically authorise a baseline modification.

An approved change should produce a new baseline version. Previous versions should remain available for historical comparison and audit purposes.

Example:

| Task | Original finish | Revised finish |
|---|---|---|
| Requirements | 5 December | 5 December |
| Architecture | 10 December | 10 December |
| Development | 20 December | 23 December |
| Testing | 25 December | 28 December |

The revised dates become an approved baseline only after the applicable governance process is completed.

## 4. Schedule Change Lifecycle

The implementations use a controlled state-transition model.

| State | Meaning |
|---|---|
| DRAFT | Request is being prepared |
| SUBMITTED | Request has been formally submitted |
| UNDER_REVIEW | Impact and justification are being evaluated |
| APPROVED | Required approval decisions have been obtained |
| REJECTED | Request has been declined |
| IMPLEMENTED | Approved changes have been applied |
| CANCELLED | Request has been withdrawn before implementation |

The lifecycle is:

DRAFT → SUBMITTED → UNDER_REVIEW → APPROVED → IMPLEMENTED

Alternative paths include:

- DRAFT → CANCELLED
- SUBMITTED → CANCELLED
- UNDER_REVIEW → REJECTED
- APPROVED → CANCELLED

Terminal states cannot be reopened through ordinary state transitions. A rejected proposal requiring reconsideration should be submitted as a new request with a new identity.

## 5. Change Request Management

A change request provides the formal record of a proposed timeline modification.

Each request contains:

- Unique change identifier.
- Project identifier.
- Request title and description.
- Requesting individual.
- Reason for modification.
- Priority.
- Affected tasks.
- Original task dates.
- Proposed task dates.
- Estimated financial impact.
- Estimated schedule impact.
- Risk assessment.
- Review decisions.
- Implementation information.

A proposed change is not the same as an implemented schedule modification.

The proposed dates describe a possible future state. The actual project schedule remains unchanged until the request passes the required controls.

### Change priorities

| Priority | Interpretation |
|---|---|
| LOW | Minor adjustment with limited consequences |
| MEDIUM | Manageable modification affecting selected activities |
| HIGH | Significant impact on milestones or resources |
| CRITICAL | Urgent change with substantial delivery implications |

Priority determines attention and escalation requirements. It does not automatically authorise implementation.

## 6. Impact Assessment

Impact assessment establishes whether a proposed schedule change is feasible and what consequences it introduces.

The implementations evaluate several dimensions.

### 6.1 Schedule impact

For a task:

Schedule variance = Proposed finish date − Original finish date

A positive result represents a delay. A negative result represents an earlier proposed finish.

The analysis should identify:

- Affected tasks.
- Start-date movement.
- Finish-date movement.
- Downstream dependencies.
- Milestone consequences.
- Overall project completion changes.

A task-level delay does not necessarily produce an equivalent project-level delay. Available float and dependency relationships influence the final result.

### 6.2 Financial impact

Financial impact measures the additional or reduced expenditure associated with the change.

Revised project cost = Current project cost + Estimated change cost

Budget availability must be evaluated independently from the schedule impact.

A technically feasible timeline modification may still be financially unacceptable.

### 6.3 Risk assessment

The implementations use a simplified illustrative risk score:

Risk score = Minimum of 100 and:

- Twice the absolute maximum finish-date movement.
- Plus the absolute cost impact expressed as a percentage of approved budget.

This is an educational scoring mechanism rather than a calibrated project-risk model.

Production systems should consider probability, severity, dependency exposure, uncertainty, resource availability, and project-specific risk thresholds.

## 7. Dependency Management

Dependencies define the order in which project activities can be performed.

The implementations primarily model Finish-to-Start dependencies.

For example:

Requirements → Architecture → Development → Testing

A successor activity cannot begin before its predecessor finishes under this relationship.

Dependency validation must consider the complete proposed schedule, not just individual task dates.

Circular dependencies are invalid because they create an impossible execution sequence.

A production scheduling engine should also support:

- Start-to-Start relationships.
- Finish-to-Finish relationships.
- Start-to-Finish relationships.
- Dependency lags and leads.
- Working calendars.
- Public holidays.
- Resource constraints.
- Multiple critical paths.

## 8. Review and Approval Governance

Impact assessment and approval are separate operations.

Impact assessment establishes the technical, financial, and operational consequences of a proposal.

Review evaluates whether the proposal is justified and acceptable.

Approval records an authorised decision.

Typical approval roles include:

- Project Manager.
- Technical Director.
- Project Sponsor.
- Finance Controller.
- Department Head.

Approval rules can specify:

- Minimum number of approvals.
- Eligible reviewer roles.
- Financial approval thresholds.
- Escalation conditions.
- Separation of requester and approver.
- Additional review requirements for critical changes.

A review decision must be traceable to the reviewer, decision, comments, and timestamp.

A rejection prevents implementation through the ordinary workflow.

## 9. Implementation Controls

Approval alone does not guarantee successful implementation.

Before applying a change, the system should verify:

1. The request has reached the approved state.
2. Required approvals remain valid.
3. The proposed delay is within policy limits.
4. Financial limits are satisfied.
5. Project budget availability is sufficient.
6. Affected tasks still match the dates assessed during review.
7. Task dependencies remain valid.
8. Required validation checks have passed.

The last check is important because project conditions may change between assessment and implementation.

Implementation should be atomic. Either all affected task dates, financial changes, and baseline records are committed, or none are.

## 10. Python Implementation

The Python implementation provides an object-oriented schedule-management simulation.

### Main components

| Component | Responsibility |
|---|---|
| `Task` | Stores activity dates, dependencies, resources, and progress |
| `Project` | Maintains project tasks, budget, and change history |
| `ScheduleBaseline` | Preserves approved schedule versions |
| `ChangeRequest` | Stores proposed changes and review decisions |
| `ScheduleManager` | Controls validation, assessment, approvals, and implementation |

### Important mechanisms

**Dataclasses**

Dataclasses provide structured representations of projects, tasks, baselines, and change requests.

**Enums**

Enums prevent inconsistent status, priority, and decision values.

**Dependency validation**

Depth-first traversal identifies circular dependencies and missing tasks.

**Impact assessment**

The manager calculates task-level date movement, maximum delay, and an illustrative risk score.

**State management**

A transition table prevents invalid changes to request status.

**Transactional implementation**

The proposed task dictionary is validated before replacing the current schedule. Previous state is restored if implementation fails.

**Reporting**

The report includes project progress, task counts, financial information, and change-state counts.

**File handling**

The implementation exports structured JSON reporting information.

### Executing the Python file

Run:

`python schedule_management.py`

Only Python's standard library is required.

## 11. JavaScript Implementation

The JavaScript implementation focuses on event-driven scheduling operations and asynchronous processing.

### Main components

| Component | Responsibility |
|---|---|
| `ProjectSchedule` | Maintains schedule state and validates changes |
| `ScheduleController` | Coordinates schedule operations |
| `EventEmitter` | Publishes lifecycle events |
| `ChangeState` | Defines permitted request states |
| `Decision` | Defines approval and rejection decisions |

### Event-driven mechanisms

The controller publishes events such as:

- `change:submitted`
- `change:assessed`
- `change:decision`
- `change:error`
- `schedule:baseline-created`

Other application components can subscribe to these events.

For example, a notification service could listen for an approved change and communicate the revised dates to affected stakeholders.

The implementation uses Promises and asynchronous file operations for impact processing and report export.

`Map` provides indexed task and change-request storage. `Set` supports dependency traversal and duplicate detection.

The JSON export uses a temporary file followed by a rename operation to reduce the risk of partially written reports.

### Executing the JavaScript file

Run:

`node schedule_management.js`

Node.js 18 or later is required.

No external npm packages are required.

## 12. C++17 Implementation

The C++ implementation focuses on a governance engine that evaluates whether a proposed schedule modification satisfies implementation policies.

### Main components

| Component | Responsibility |
|---|---|
| `Task` | Represents project activities |
| `ChangeRequest` | Represents proposed schedule modifications |
| `Review` | Stores reviewer decisions |
| `BranchPolicy` | Defines governance thresholds |
| `ImpactReport` | Represents assessment results |
| `ScheduleGovernanceEngine` | Evaluates and implements changes |

### Important mechanisms

The engine uses:

- `std::map` for task and request indexing.
- `std::vector` for review records and findings.
- `std::set` for dependency traversal.
- `std::function` for recursive dependency validation.
- STL algorithms for approval counting.
- Exceptions for invalid operations.
- Candidate-state validation before schedule replacement.

The policy engine checks approval requirements, budget tolerance, schedule delay, and dependency integrity.

The implementation demonstrates how an operational scheduling application can separate project state from governance decisions.

### Executing the C++ program

Compile:

`g++ -std=c++17 -O2 -Wall -Wextra -pedantic schedule_management.cpp -o schedule_management`

Run:

`./schedule_management`

On Windows:

`schedule_management.exe`

No external libraries are required.

## 13. Java 17 Implementation

The Java implementation uses an enterprise-oriented domain model.

### Main components

| Component | Responsibility |
|---|---|
| `Task` | Immutable activity representation |
| `Reviewer` | Reviewer identity and organisational role |
| `ChangeRequest` | Change proposal and lifecycle state |
| `ReviewDecision` | Recorded approval or rejection |
| `ChangePolicy` | Governance configuration |
| `ApprovalPolicy` | Reviewer eligibility contract |
| `ScheduleRepository` | Schedule and baseline storage |
| `ScheduleService` | Business rules and implementation operations |

### Enterprise design decisions

**Records**

Java records represent immutable task, reviewer, policy, impact, and baseline information.

**Interfaces**

`ApprovalPolicy` separates reviewer eligibility from the schedule-processing service.

**Collections**

Maps provide indexed task and change access. Lists preserve review and baseline history.

**Streams**

Stream operations evaluate approval counts and project reporting information.

**Domain exceptions**

Validation and policy failures are represented through dedicated exception types.

**Service separation**

The repository manages stored project information, while the service applies business rules and governs state transitions.

### Executing the Java program

Compile:

`javac --release 17 ScheduleGovernance.java`

Run:

`java ScheduleGovernance`

No third-party dependencies are required.

## 14. PostgreSQL Implementation

The PostgreSQL implementation provides a relational model for schedule governance and historical tracking.

### Database entities

| Table | Purpose |
|---|---|
| `projects` | Project identity and financial limits |
| `reviewers` | Reviewer identities and organisational roles |
| `tasks` | Planned activities and progress |
| `task_dependencies` | Activity relationships |
| `schedule_baselines` | Approved schedule versions |
| `baseline_task_dates` | Task dates captured in each baseline |
| `change_requests` | Proposed timeline modifications |
| `proposed_task_changes` | Original and proposed activity dates |
| `change_reviews` | Formal review decisions |
| `review_comments` | Review discussions |
| `project_change_policies` | Project-specific governance rules |
| `policy_eligible_roles` | Permitted approval roles |
| `change_status_checks` | Automated validation results |
| `schedule_audit_log` | Historical governance events |

### Database integrity

Primary keys establish record identity.

Foreign keys maintain relationships between projects, tasks, reviewers, and changes.

Unique constraints prevent duplicate task codes, change codes, reviewer decisions, and baseline versions.

Check constraints enforce valid financial amounts, progress values, task durations, and date ranges.

Indexes support common queries involving project schedules, change states, reviews, and audit history.

### Triggers

The implementation contains three important trigger mechanisms:

- Change-state validation prevents invalid lifecycle transitions.
- Audit logging records changes to request status.
- Dependency validation rejects circular task relationships.

### Functions

`calculate_change_impact()` calculates affected task counts, maximum finish-date movement, cost impact, and risk score.

`evaluate_change_eligibility()` checks approval requirements, reviewer eligibility, unresolved discussions, budget limits, and failed automated checks.

`create_schedule_baseline()` records a new version of the approved schedule and its associated task dates.

### Procedure

`implement_schedule_change()` applies an approved change within a transaction.

It locks relevant project and task records, checks the latest task dates, validates dependencies, updates the schedule, adjusts project cost, creates a new baseline, and records the implementation event.

If an operation fails, PostgreSQL rolls back the transaction.

### Executing the SQL file

Run the complete script using:

`psql -U postgres -d postgres -f schedule_management.sql`

The script creates its own schema and sample records.

It requires a PostgreSQL version supporting the SQL features used in the implementation.

## 15. Performance and Security Considerations

### Performance

The implementations use indexed task and change identifiers to avoid repeated full collection scans where possible.

For larger scheduling systems, important improvements include:

- Indexing frequently filtered project and change fields.
- Limiting historical records returned in routine reports.
- Caching frequently accessed baseline information.
- Recalculating only affected dependency paths.
- Separating schedule calculation from notification processing.
- Using database transactions for concurrent updates.
- Maintaining a materialised reporting layer when reporting volume justifies it.

Dependency validation using depth-first traversal takes O(V + E) time, where V represents tasks and E represents dependency relationships.

### Security

A production scheduling platform should implement:

- Authenticated user identities.
- Role-based permissions.
- Separation of request and approval responsibilities.
- Restricted baseline modification.
- Parameterised SQL queries.
- Protected database credentials.
- Immutable or access-controlled audit records.
- Input validation.
- Controlled administrative overrides.
- Backup and recovery procedures.

The sample implementations demonstrate domain-level governance. They do not implement complete authentication, distributed authorisation, or enterprise identity integration.

## 16. Edge Cases and Failure Conditions

| Condition | Expected handling |
|---|---|
| Duplicate task identifier | Reject insertion |
| Unknown task dependency | Reject schedule |
| Circular dependencies | Reject schedule |
| Completed task rescheduling | Reject proposal |
| Negative duration | Reject proposal |
| Missing reviewer | Reject review |
| Duplicate reviewer decision | Reject review |
| Insufficient approvals | Prevent implementation |
| Reviewer without eligible role | Reject approval |
| Rejected request | Prevent implementation |
| Budget limit exceeded | Block implementation |
| Delay limit exceeded | Block implementation |
| Dependency conflict | Reject proposed schedule |
| Task dates changed after assessment | Require reassessment |
| Unresolved review discussions | Apply configured policy |
| Failed automated check | Block implementation |
| Invalid state transition | Reject operation |

A production implementation should also handle concurrent changes, stale approvals, resource conflicts, calendar exceptions, and changes to the critical path.

## 17. Cross-Language Design Comparison

| Engineering concern | Python | JavaScript | C++17 | Java 17 | PostgreSQL |
|---|---|---|---|---|---|
| Main perspective | Workflow simulation | Event-driven processing | Governance engine | Enterprise domain model | Relational governance |
| State management | Dataclasses and enums | Objects and Maps | Structs and classes | Records and service classes | Transactional records |
| Validation | Exceptions | Custom errors | Exceptions | Domain exceptions | Constraints and triggers |
| Dependencies | DFS | DFS | DFS | DFS | Recursive CTE |
| Approvals | Decision records | Event-driven decisions | Policy evaluation | Role-based approval | Relational review records |
| Baselines | Object snapshots | Immutable snapshots | Versioned maps | Immutable records | Versioned tables |
| Reporting | JSON | JSON export | Console report | Structured report | Views and queries |

## 18. Important Technical Distinctions

The following concepts must not be treated as interchangeable.

| Concept | Function |
|---|---|
| Schedule baseline | Approved reference timeline |
| Working schedule | Current operational timeline |
| Change request | Proposal to modify the schedule |
| Impact assessment | Evaluation of consequences |
| Review | Examination of the proposed change |
| Approval | Formal authorisation decision |
| Implementation | Application of authorised modifications |
| Audit log | Historical evidence of decisions and operations |

A request does not change the schedule merely because it has been submitted.

A review does not automatically constitute approval.

An approval does not establish that implementation has succeeded.

Implementation should only occur after the configured governance conditions have been satisfied.

## 19. Practical Project Workflow

The integrated domain model follows this sequence:

Project Creation
    |
    v
Task Definition
    |
    v
Dependency Configuration
    |
    v
Initial Schedule Baseline
    |
    v
Project Execution
    |
    v
Schedule Deviation Identified
    |
    v
Change Request Submitted
    |
    v
Impact Assessment
    |
    v
Technical and Financial Review
    |
    v
Approval Decision
    |
    v
Policy and Dependency Validation
    |
    v
Schedule Implementation
    |
    v
New Baseline Version
    |
    v
Monitoring and Audit

This workflow establishes traceability between the original commitments, proposed modifications, approval decisions, and final project schedule.

## 20. Implementation Limitations

The implementations intentionally use simplified scheduling assumptions.

They do not provide a complete commercial project scheduling platform.

Specific limitations include:

- Calendar calculations use simplified day-based timelines.
- The examples do not implement national holiday calendars.
- Resource levelling is not implemented.
- Critical-path and float calculations are not fully implemented.
- The risk score is illustrative.
- Reviewer eligibility is simplified.
- Distributed transaction coordination is not implemented.
- External notification services are not connected.
- Administrative override mechanisms require additional security controls.
- Baseline history is demonstrated through snapshots rather than a complete enterprise version-control service.

These limitations distinguish a working educational governance model from a fully integrated project portfolio management system.
