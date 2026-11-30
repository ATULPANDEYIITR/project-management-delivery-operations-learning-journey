# Issue Management System

## 1. Domain Overview

Issue Management is the systematic identification, recording, classification, assignment, tracking, resolution, and closure of problems affecting a project, product, service, or operational process.

An issue represents an identified problem or work item requiring ownership and controlled action.

Examples include:

- Software defects affecting application functionality.
- Infrastructure failures affecting service availability.
- Project risks requiring mitigation.
- Dependencies preventing scheduled activities.
- Change requests requiring evaluation and implementation.
- Operational incidents requiring restoration of services.
- Tasks requiring completion to achieve project objectives.

Issue Management provides traceability between a reported problem, its responsible owner, its resolution activities, and the final outcome.

### Issue Management Lifecycle

    Identification
         |
         v
    Registration
         |
         v
    Classification
         |
         v
    Prioritization
         |
         v
    Assignment
         |
         v
    Investigation
         |
         +----------> Blocked
         |               |
         |               v
         |          Dependency resolution
         |               |
         v               v
    Implementation <-----+
         |
         v
    Verification
         |
         v
    Resolution
         |
         v
    Closure
         |
         v
    Historical reporting

An issue can be reopened when the reported problem returns or the proposed resolution proves unsuccessful.

## 2. Core Concepts

### 2.1 Issue

An issue is an independently identifiable problem, task, risk, incident, or change request.

A well-defined issue contains:

| Attribute | Purpose |
|---|---|
| Issue ID | Unique identifier |
| Title | Concise problem description |
| Description | Detailed problem information |
| Issue type | Classification |
| Priority | Relative urgency |
| Status | Current lifecycle state |
| Reporter | Person registering the issue |
| Assignee | Person responsible for handling it |
| Due date | Expected completion date |
| Dependencies | Related issues that affect execution |
| Comments | Investigation and communication records |
| Audit history | Historical record of changes |
| Version | Concurrency control |

The issue record represents the current operational state. Its audit history records how that state was reached.

### 2.2 Issue Types

Issue types distinguish the nature of the work.

| Type | Meaning | Example |
|---|---|---|
| BUG | Defect in existing functionality | Incorrect payment calculation |
| TASK | Planned activity | Configure monitoring |
| RISK | Potential problem requiring management | Possible capacity shortage |
| INCIDENT | Actual operational disruption | Production outage |
| CHANGE | Requested modification | Database migration |
| DEPENDENCY | Work dependent on another activity | External API integration |

A risk describes a potential future problem. An incident describes an actual disruption. A defect identifies incorrect system behavior. These classifications should not be treated as interchangeable.

### 2.3 Priority

Priority establishes the relative urgency of an issue.

| Priority | Interpretation | Typical treatment |
|---|---|---|
| CRITICAL | Severe operational or business impact | Immediate attention |
| HIGH | Significant impact | Urgent resolution |
| MEDIUM | Normal operational importance | Planned resolution |
| LOW | Limited impact | Routine scheduling |

Priority should reflect business impact and urgency rather than the personal preference of the reporter.

Priority and severity are separate concepts. Severity describes the magnitude of the impact, whereas priority determines the order in which work should be addressed.

### 2.4 Roles and Responsibilities

| Role | Responsibility |
|---|---|
| REPORTER | Identifies and registers issues |
| DEVELOPER | Investigates and implements resolutions |
| MANAGER | Assigns ownership and manages dependencies |
| ADMIN | Exercises administrative control |

The implementations use role-based authorization for assignment and dependency administration.

Operational deployments should enforce authorization at the service and database boundaries rather than trusting information supplied by a client.

## 3. Issue Status and State Management

The system implements six lifecycle states.

| Status | Meaning |
|---|---|
| OPEN | Registered and awaiting action |
| IN_PROGRESS | Assigned and actively being handled |
| BLOCKED | Progress prevented by an unresolved condition |
| RESOLVED | A proposed solution has been implemented |
| CLOSED | The issue lifecycle has been completed |
| REOPENED | A previously resolved or closed issue requires further work |

### 3.1 Valid State Transitions

| Current state | Permitted next states |
|---|---|
| OPEN | IN_PROGRESS, BLOCKED, CLOSED |
| IN_PROGRESS | BLOCKED, RESOLVED, OPEN |
| BLOCKED | IN_PROGRESS, OPEN, CLOSED |
| RESOLVED | CLOSED, REOPENED |
| CLOSED | REOPENED |
| REOPENED | IN_PROGRESS, BLOCKED, CLOSED |

A state transition is a controlled operation rather than an unrestricted modification of a status field.

For example:

- An unassigned issue cannot enter IN_PROGRESS.
- An issue with unresolved dependencies cannot enter IN_PROGRESS.
- A closed issue cannot receive new comments.
- An invalid transition must be rejected.
- Reopening a resolved issue clears its previous resolution timestamp.

The distinction between RESOLVED and CLOSED is important. Resolution indicates that corrective work has been completed. Closure indicates that the issue lifecycle has been formally completed.

## 4. Issue Assignment and Ownership

Assignment establishes responsibility for investigation and resolution.

The system distinguishes:

- Reporter: person who identifies the problem.
- Assignee: person responsible for execution.
- Manager: person authorized to distribute work.

An issue must have an eligible assignee before execution begins.

The implementations reject inactive users and restrict assignment to eligible developer or manager roles.

Assignment is not equivalent to resolution. An assigned issue may remain open, blocked, or in progress.

A project manager should monitor:

- Unassigned issues.
- Individual workload.
- Critical outstanding issues.
- Overdue work.
- Blocked activities.
- Issues with repeated reopening.

## 5. Dependency Management

Issue dependencies represent relationships between work items.

For example:

    OPS-001: Restore database connectivity
                  |
                  v
    OPS-002: Implement database monitoring
                  |
                  v
    OPS-003: Validate monitoring alerts

OPS-002 cannot begin until OPS-001 is resolved or closed.

The dependency relationship is directed:

    Issue A --> Issue B

It means that Issue A depends on Issue B.

A dependency graph must not contain cycles.

For example:

    Issue A --> Issue B
       ^          |
       |          v
       +------ Issue C

This relationship creates a circular dependency and must be rejected.

The Python, JavaScript, C++17, and Java 17 implementations use graph traversal to detect cycles. The PostgreSQL implementation uses a recursive common table expression and a database trigger.

For a graph containing V issues and E dependency relationships, graph traversal has a time complexity of O(V + E) in the general case.

## 6. Comments and Communication

Comments preserve investigation details and operational communication.

Examples include:

- Root-cause investigation findings.
- Diagnostic observations.
- Implementation decisions.
- Testing results.
- External dependency updates.
- Resolution evidence.

Comments are associated with an issue and an author.

A comment is a separate record from the issue description. This separation preserves the original problem statement while allowing investigation details to accumulate.

The implementations validate comment length and reject comments on closed issues.

In production environments, comments should also support appropriate access controls, input sanitization, retention rules, and protection of confidential information.

## 7. Audit History and Traceability

An audit record captures a meaningful operation performed on an issue.

Typical events include:

| Event | Information recorded |
|---|---|
| CREATED | Initial registration |
| ASSIGNED | Ownership modification |
| STATUS_CHANGED | Previous and new status |
| DEPENDENCY_ADDED | New dependency relationship |
| COMMENT_ADDED | Communication event |
| ISSUE_UPDATED | General modification |

An audit entry should identify:

- The affected issue.
- The responsible user.
- The operation performed.
- The previous and resulting state where applicable.
- The timestamp.
- Relevant contextual information.

Audit history differs from the current issue record.

The issue record describes what is true now. The audit history describes the sequence of operations that produced the current state.

For stronger production assurance, audit records should be protected against unauthorized modification and deletion.

## 8. Python Implementation

The Python implementation provides a repository-independent simulation of the complete issue lifecycle.

### Implemented mechanisms

| Component | Implementation |
|---|---|
| Domain modeling | Dataclasses |
| Enumerations | `Enum` |
| User management | Dictionary |
| Issue management | Dictionary |
| Dependencies | Sets |
| Comments | Lists |
| State management | Transition mapping |
| Authorization | Role validation |
| Error handling | Custom exceptions |
| Audit history | AuditEntry |
| Reporting | Counter |
| Export | JSON |
| Concurrency validation | Version comparison |

### 8.1 Object Model

`User` represents an authenticated system participant.

`Issue` stores the operational details of an issue, including its status, priority, ownership, dependencies, comments, and audit history.

`Comment` records communication associated with an issue.

`AuditEntry` records an operation and its actor.

`IssueManagementSystem` coordinates the domain operations.

### 8.2 Validation and Exception Handling

The implementation defines:

- `ValidationError`
- `TransitionError`
- `AuthorizationError`
- `ConcurrencyError`

These exceptions distinguish invalid input, illegal lifecycle operations, unauthorized actions, and stale updates.

### 8.3 Optimistic Concurrency

Each issue maintains a version number.

An operation can provide an expected version. If the stored version differs, the operation is rejected.

For example:

    Stored version: 5
    Expected version: 3

    Result: ConcurrencyError

This prevents an operation from silently overwriting a more recent state.

The demonstration uses this mechanism to show a stale assignment request.

The in-memory implementation does not provide distributed locking or persistent transactional guarantees. A production implementation should use database transactions and conditional updates.

### 8.4 File Export

The JSON export serializes issue records, including dependencies, comments, and audit history.

The implementation writes to a temporary file and then replaces the destination.

This reduces the likelihood of exposing a partially written export file. Atomic replacement and durability guarantees still depend on the operating system and filesystem.

### 8.5 Complexity

- Issue lookup: average O(1).
- User lookup: average O(1).
- Status reporting: O(N).
- Overdue issue identification: O(N).
- Dependency cycle detection: O(V + E) in the general case.
- JSON export: O(N + H + C), where H represents history entries and C represents comments.

## 9. JavaScript Implementation

The JavaScript implementation models issue management as an asynchronous, event-driven service.

It uses Node.js standard-library capabilities rather than requiring third-party packages.

### 9.1 Event-Driven Architecture

The `IssueManagementService` extends `EventEmitter`.

It publishes events such as:

| Event | Trigger |
|---|---|
| issue.created | New issue registration |
| issue.assigned | Assignment operation |
| issue.statusChanged | Lifecycle transition |
| issue.dependencyAdded | Dependency registration |
| issue.commentAdded | New comment |

The event-driven approach separates the operation that changes issue state from the systems that respond to that change.

Potential consumers include:

- Notification services.
- Project dashboards.
- Operational monitoring.
- Reporting services.
- Integration systems.

### 9.2 Private State

The service uses JavaScript private fields:

- `#users`
- `#issues`
- `#nextId`
- `#nextCommentId`
- `#eventQueue`

This limits direct external access to internal state.

The service exposes snapshots instead of returning mutable internal issue objects.

### 9.3 Asynchronous Processing

The implementation uses:

- `async` functions.
- Promises.
- EventEmitter.
- Serialized event delivery.
- Asynchronous file operations.

The event queue preserves the order in which event publications are requested.

It is an in-process queue, not a durable distributed message broker. A production event-processing system should account for process failure, event replay, duplicate delivery, and persistent message storage.

### 9.4 Structured Data and Reporting

JavaScript `Map` stores users and issues.

`Set` maintains unique dependency relationships.

Array filtering provides issue searches based on status, priority, and assignee.

The report calculates status and priority distributions and identifies overdue issues.

### 9.5 Export Security

The implementation uses:

- `path.resolve()` for destination resolution.
- Cryptographically generated temporary filenames.
- Exclusive temporary-file creation.
- Restricted file permissions.
- Cleanup after export failures.

Applications accepting user-controlled export destinations should enforce an approved directory boundary.

## 10. C++17 Implementation

The C++17 implementation provides a strongly typed issue-management engine.

It emphasizes explicit domain modeling, controlled state changes, efficient lookups, and predictable error handling.

### 10.1 Domain Structures

| Type | Responsibility |
|---|---|
| User | Identity and authorization |
| Issue | Issue state and relationships |
| Comment | Communication record |
| AuditRecord | Historical operation |
| GovernanceEngine | Business rule enforcement |

Enumerations represent statuses, priorities, issue classifications, and roles.

The implementation uses:

- `std::map` for ordered entity storage.
- `std::set` for unique dependencies.
- `std::vector` for comments and audit records.
- `std::chrono` for timestamps.
- `std::runtime_error` for domain exceptions.

### 10.2 Governance Engine

The `GovernanceEngine` centralizes:

- User registration.
- Issue creation.
- Assignment.
- Dependency registration.
- State transitions.
- Comment management.
- Overdue identification.
- Reporting.

This avoids unrestricted modification of issue records by external application components.

### 10.3 Dependency Validation

The recursive graph traversal identifies circular dependencies.

The visited set prevents repeated exploration of previously examined nodes.

This is important when the dependency graph contains multiple paths to the same issue.

### 10.4 Error Handling

The engine rejects:

- Unknown users.
- Missing issues.
- Duplicate users.
- Invalid assignments.
- Stale versions.
- Unauthorized operations.
- Illegal transitions.
- Circular dependencies.
- Execution with unresolved dependencies.

Exceptions propagate to the application boundary, where the demonstration reports them.

### 10.5 Performance Considerations

`std::map` provides O(log N) lookup and insertion.

`std::set` provides O(log E) insertion and lookup for dependency relationships.

The design favors predictable ordered storage rather than the faster average-case lookup of unordered containers.

For large workloads, an alternative implementation could use `std::unordered_map` for entity lookup while retaining ordered containers where deterministic iteration is important.

## 11. Java 17 Implementation

The Java implementation models an enterprise-oriented issue-management service using explicit domain types and centralized business policies.

### 11.1 Enterprise Domain Model

The implementation uses:

- Enums for controlled classifications.
- Records for immutable data transfer objects.
- Classes for mutable domain entities.
- Collections for entity management.
- Streams for reporting.
- Custom exceptions for domain failures.
- A dedicated transition policy.
- Synchronized service operations.

The `IssueService` acts as the application service coordinating issue operations.

### 11.2 Immutable Snapshots

`IssueSnapshot` provides an external representation of issue state.

The service returns immutable dependency sets and snapshot records.

This separates the mutable internal entity from the representation exposed to application consumers.

### 11.3 Policy-Based State Management

`TransitionPolicy` defines valid state transitions independently of the main service.

This provides a clear separation between:

- State definitions.
- Transition rules.
- Business operations.
- Validation.
- Reporting.

Additional enterprise policies can be introduced without embedding every rule directly into the issue entity.

### 11.4 Concurrency

The service methods use synchronization to serialize operations within one service instance.

Version validation provides an additional safeguard against stale requests.

These mechanisms do not automatically coordinate multiple application instances or database transactions.

A distributed enterprise implementation should use transactional persistence, optimistic locking, and appropriate isolation levels.

### 11.5 Reporting

Java Streams support:

- Filtering issues by status.
- Filtering by priority.
- Aggregating status counts.
- Calculating unassigned workload.

The use of `EnumMap` provides efficient storage for enumeration-based reporting categories.

## 12. PostgreSQL Database Architecture

The PostgreSQL implementation models a relational issue-management workflow.

### 12.1 Entity Relationships

    USERS
      |
      +----------------------+
      |                      |
      v                      v
    PROJECTS              COMMENTS
      |
      v
    ISSUES
      |
      +-------- ISSUE_DEPENDENCIES
      |
      +-------- ISSUE_COMMENTS
      |
      +-------- ISSUE_HISTORY
      |
      +-------- STATUS TRANSITIONS

A project contains multiple issues.

An issue has a reporter and may have an assignee.

An issue can depend on other issues in the same or another project.

An issue can have multiple comments and historical events.

### 12.2 Database Tables

| Table | Purpose |
|---|---|
| users | User identities and roles |
| projects | Project information |
| issues | Main issue records |
| issue_dependencies | Dependency relationships |
| issue_comments | Issue discussions |
| issue_history | Audit events |
| allowed_transitions | Valid state changes |

### 12.3 Referential Integrity

Primary keys uniquely identify records.

Foreign keys enforce relationships between projects, users, issues, dependencies, and comments.

Unique constraints prevent duplicate usernames, email addresses, project keys, issue keys, and dependency pairs.

Check constraints enforce basic data validity.

These constraints provide integrity enforcement independently of the application interface.

### 12.4 Trigger-Based Validation

The `validate_issue_update()` trigger function:

- Checks immutable issue identity fields.
- Validates status transitions.
- Enforces assignment before execution.
- Checks unresolved dependencies.
- Maintains resolution and closure timestamps.
- Increments the issue version.
- Updates the modification timestamp.

The `audit_issue_update()` function records changes after successful updates.

The insert trigger records initial issue creation.

The assignment trigger validates assignee eligibility.

### 12.5 Recursive Dependency Validation

The dependency trigger uses a recursive CTE.

A recursive CTE repeatedly evaluates relationships until no additional reachable nodes remain.

If the proposed dependency creates a path back to the original issue, the insertion is rejected.

This prevents cyclic relationships at the database level.

### 12.6 Stored Procedures

`add_issue_dependency()` validates the manager or administrator role before registering a dependency.

`add_issue_comment()` validates the author, comment content, and issue state before inserting a comment.

These procedures centralize frequently used database operations.

Database procedure execution privileges should be configured carefully in production. The sample role checks illustrate business validation but do not replace authenticated database identities or row-level security.

### 12.7 Views and Functions

`issue_management_report` combines issue, project, reporter, and assignee information.

`is_issue_eligible()` determines whether an issue can enter execution based on its current status, assignment, and dependencies.

The reporting queries demonstrate:

- Retrieval.
- Validation.
- Aggregation.
- Workload calculation.
- Resolution-time analysis.
- Priority scoring.
- Audit inspection.
- Project dashboards.

### 12.8 Indexing

The SQL implementation includes indexes for common access patterns.

| Index | Query purpose |
|---|---|
| Project and status | Project-level issue filtering |
| Priority and status | Urgent issue identification |
| Assignee and status | Workload reporting |
| Due date | Overdue issue retrieval |
| Creation timestamp | Recent issue retrieval |
| Dependency reverse lookup | Dependency traversal |
| Comment issue and time | Discussion retrieval |
| Audit issue and time | Historical investigation |

The partial due-date index excludes completed issues.

Indexes improve read performance but introduce storage requirements and additional write overhead.

Execution plans should be examined with `EXPLAIN ANALYZE` against representative production data.

## 13. Transaction Management

A transaction groups related database operations into one logical unit.

The SQL demonstration uses explicit transactions for:

- Initial issue registration.
- Dependency registration.
- Status processing.
- Comment insertion.

The main ACID properties are:

| Property | Meaning |
|---|---|
| Atomicity | All transaction operations succeed or are rolled back |
| Consistency | Constraints preserve valid database states |
| Isolation | Concurrent transactions are controlled |
| Durability | Committed changes persist |

A failed operation can abort a transaction. The caller must roll it back before continuing in the same transaction context.

For concurrent issue updates, conditional version checks or database-level optimistic locking should be used.

## 14. Issue Prioritization and Reporting

Operational issue management requires more than maintaining a list of problems.

A project manager needs visibility into:

- Total registered issues.
- Critical unresolved issues.
- Blocked issues.
- Overdue issues.
- Unassigned work.
- Individual workload.
- Average resolution time.
- Dependency bottlenecks.
- Reopened issues.

The PostgreSQL prioritization query uses a simple weighted score.

    Priority score
        =
    Base priority weight
        +
    Overdue adjustment

The example assigns higher weights to critical and high-priority issues.

This is a demonstration of rule-based prioritization, not a universally valid business scoring model.

A production scoring model should consider operational impact, service-level commitments, business value, security exposure, and available resources.

## 15. Security and Reliability Considerations

An enterprise issue-management platform should address the following concerns.

| Area | Required control |
|---|---|
| Authentication | Verify user identity |
| Authorization | Enforce role-based permissions |
| Input validation | Reject invalid issue data |
| SQL security | Use parameterized statements |
| Audit integrity | Restrict modification of historical records |
| Concurrency | Prevent stale updates |
| File exports | Restrict paths and permissions |
| Data privacy | Protect sensitive issue information |
| Availability | Back up persistent records |
| Recovery | Support restoration and reopening |
| Monitoring | Record failures and operational metrics |
| Retention | Apply appropriate data-retention policies |

The sample programs demonstrate domain-level authorization and validation. They do not implement a complete authentication service, distributed transaction coordinator, or production access-control infrastructure.

The PostgreSQL script uses a session setting to associate an actor with audit events. A production system must prevent untrusted clients from assigning arbitrary actor identities and should derive identity from a trusted authentication boundary.

## 16. Implementation Comparison

| Capability | Python | JavaScript | C++17 | Java 17 | PostgreSQL |
|---|---|---|---|---|---|
| Issue registration | Yes | Yes | Yes | Yes | Yes |
| Assignment | Yes | Yes | Yes | Yes | Yes |
| Status transitions | Yes | Yes | Yes | Yes | Yes |
| Dependencies | Yes | Yes | Yes | Yes | Yes |
| Cycle detection | Yes | Yes | Yes | Yes | Yes |
| Comments | Yes | Yes | Yes | Yes | Yes |
| Audit records | Yes | Yes | Yes | Yes | Yes |
| Role validation | Yes | Yes | Yes | Yes | Yes |
| Version control | Yes | Yes | Yes | Yes | Yes |
| Reporting | Yes | Yes | Yes | Yes | Yes |
| Persistent storage | JSON export | JSON export | In-memory | In-memory | Relational tables |
| Event processing | No | Yes | No | No | Triggers |

The five implementations share a consistent issue-management domain but demonstrate different engineering approaches.

Python emphasizes rapid domain modeling and validation.

JavaScript emphasizes asynchronous processing and event-driven integration.

C++17 emphasizes strongly typed domain modeling and explicit resource-conscious data structures.

Java 17 emphasizes enterprise service organization and policy separation.

PostgreSQL emphasizes relational integrity, transactional processing, database-level validation, and reporting.

## 17. Limitations and Practical Implications

The implementations are educational domain models rather than complete distributed project-management platforms.

The following distinctions are important:

- An issue is not necessarily a software defect.
- A risk is not necessarily an incident.
- Assignment does not mean work has started.
- IN_PROGRESS does not mean the issue is resolved.
- RESOLVED does not necessarily mean CLOSED.
- A dependency is not the same as an assignment.
- Priority does not automatically determine resolution order.
- An audit log is not a replacement for operational monitoring.
- Optimistic version checks are not equivalent to distributed locking.
- An in-process event queue is not a durable messaging platform.

The implementations establish a common operational model for identifying, classifying, assigning, monitoring, resolving, and reporting project problems.
