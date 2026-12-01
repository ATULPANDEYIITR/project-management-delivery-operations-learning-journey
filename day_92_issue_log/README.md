# Issue Log Management System

## 1. Domain Overview

An Issue Log is a structured record-management system used to register, classify, assign, prioritize, monitor, and resolve problems associated with projects, software applications, infrastructure, business processes, and operational activities.

An issue represents an identifiable problem or required action that needs ownership and controlled follow-up.

The system implemented in these five programs supports:

- Issue registration and identification.
- Project and category classification.
- Priority and severity assessment.
- Assignment and ownership tracking.
- Lifecycle and status management.
- Comments and operational discussions.
- Due-date and SLA monitoring.
- Audit history and accountability.
- Search, filtering, and reporting.
- Data persistence and validation.
- Concurrent-update protection.

The implementations use the same conceptual domain while demonstrating different engineering approaches.

## 2. Issue Log Concepts

### 2.1 Issue Record

An issue record contains the information required to understand and manage a problem.

| Attribute | Description |
|---|---|
| Issue ID | Unique internal identifier |
| Issue key | Human-readable reference |
| Title | Short description of the problem |
| Description | Detailed problem statement |
| Project | Project associated with the issue |
| Category | Classification of the issue |
| Priority | Operational urgency |
| Severity | Magnitude of the impact |
| Status | Current lifecycle position |
| Reporter | Person registering the issue |
| Assignee | Person responsible for handling it |
| Created date | Initial registration timestamp |
| Updated date | Most recent modification |
| Due date | Expected completion deadline |
| Resolved date | Time at which resolution was recorded |
| Closed date | Time at which formal closure occurred |
| Version | Record revision number |

An issue identifier must remain stable throughout its lifecycle. Changes to priority, ownership, or status must not create a new issue.

### 2.2 Issue Categories

Categories identify the nature of a problem.

| Category | Meaning | Example |
|---|---|---|
| BUG | Functional defect | Incorrect application output |
| SECURITY | Security weakness | Unauthorized access |
| PERFORMANCE | Performance problem | Excessive response time |
| INFRASTRUCTURE | Infrastructure failure | Server availability problem |
| REQUIREMENT | Requirement-related issue | Missing business requirement |
| DOCUMENTATION | Documentation defect | Incorrect operating instructions |
| OTHER | Other issue types | Unclassified operational problem |

Category classification supports filtering, ownership assignment, and management reporting.

### 2.3 Priority and Severity

Priority and severity describe different dimensions.

**Priority** determines how urgently an issue should be addressed.

**Severity** describes the magnitude of the damage or operational impact.

For example, a major infrastructure problem affecting a planned maintenance window might have high severity but medium priority. A security vulnerability with immediate exploitation potential might require both critical severity and critical priority.

The two values should not be treated as interchangeable.

| Level | Priority interpretation | Severity interpretation |
|---|---|---|
| CRITICAL | Immediate attention | Severe operational or security impact |
| HIGH | Urgent handling | Major impact |
| MEDIUM | Normal planned handling | Moderate impact |
| LOW | Lower urgency | Minor impact |

Priority is used by the implementations for ordering and SLA evaluation.

## 3. Issue Lifecycle

The issue lifecycle controls how an issue moves from registration to completion.

The implemented status model contains six states.

| Status | Meaning |
|---|---|
| OPEN | Registered and awaiting work |
| IN_PROGRESS | Actively being investigated or handled |
| BLOCKED | Progress prevented by a dependency |
| RESOLVED | A proposed or implemented solution has been recorded |
| CLOSED | Formal completion has been recorded |
| REOPENED | A previously resolved or closed issue requires further work |

### 3.1 Permitted State Transitions

The implementations enforce explicit transition rules.

| Current state | Permitted next states |
|---|---|
| OPEN | IN_PROGRESS, BLOCKED, CLOSED |
| IN_PROGRESS | BLOCKED, RESOLVED, OPEN |
| BLOCKED | IN_PROGRESS, OPEN, CLOSED |
| RESOLVED | CLOSED, REOPENED |
| CLOSED | REOPENED |
| REOPENED | IN_PROGRESS, BLOCKED, CLOSED |

The transition policy prevents invalid operations such as moving directly from OPEN to RESOLVED.

A reopened issue retains its original identifier and historical records. Its resolution and closure timestamps are cleared when it returns to active handling.

### 3.2 Lifecycle Workflow

    Issue Identification
            |
            v
      Issue Registration
            |
            v
          OPEN
            |
            v
       Assignment
            |
            v
       IN_PROGRESS
          /   \
         v     v
      BLOCKED  RESOLVED
         |        |
         v        v
    IN_PROGRESS  CLOSED
                    |
                    v
                 REOPENED
                    |
                    v
                IN_PROGRESS

The workflow supports repeated investigation and resolution cycles without losing the original issue history.

## 4. Ownership and Assignment

The reporter is the person who registers an issue.

The assignee is the person responsible for investigating and handling it.

These roles are independent.

An issue may initially be unassigned. Assignment can occur after triage, when the appropriate team or individual has been identified.

The Java implementation provides role-based assignment rules. Eligible assignment roles include:

- Developer.
- Project Manager.
- Security Auditor.
- Administrator.

Inactive users cannot receive assignments.

The Python, JavaScript, and C++ implementations validate email identifiers before recording ownership.

The PostgreSQL implementation uses foreign keys and triggers to prevent assignment to inactive or ineligible users.

An unassigned issue is not necessarily invalid, but it should remain visible in workload and operational reports.

## 5. Comments and Operational Discussions

Comments provide contextual information associated with an issue.

They can record:

- Reproduction instructions.
- Investigation findings.
- Technical observations.
- Dependency information.
- Corrective actions.
- Verification results.
- Closure explanations.

A comment is a separate record rather than a replacement for the issue description.

The implementations maintain comment authorship and timestamps.

Comments should be appended as new records instead of overwriting historical discussions.

The Python implementation uses an `IssueComment` dataclass.

The JavaScript implementation creates identifiable comment objects.

The C++ implementation stores comments in an STL vector.

The Java implementation uses immutable comment records.

The PostgreSQL implementation stores discussions in `issue_comments`, with a foreign key connecting each comment to its issue and author.

## 6. Audit History

Audit history records significant changes to an issue.

An audit event identifies:

- The person performing the operation.
- The action performed.
- The previous value.
- The new value.
- The timestamp.

Typical events include:

| Event | Recorded information |
|---|---|
| ISSUE_CREATED | Initial issue registration |
| ASSIGNED | Previous and new assignee |
| STATUS_CHANGED | Previous and new status |
| PRIORITY_CHANGED | Previous and new priority |
| COMMENT_ADDED | New comment reference |
| TAG_ADDED | Newly assigned tag |

Audit history differs from the current issue record.

The current record describes the latest known state. The audit history describes how the record reached that state.

For example:

    OPEN
      |
      | Status changed
      v
    IN_PROGRESS
      |
      | Status changed
      v
    RESOLVED
      |
      | Status changed
      v
    CLOSED
      |
      | Reopened
      v
    REOPENED

The complete sequence remains available even though only REOPENED is the current status.

The Python and JavaScript implementations maintain audit collections within each issue.

The C++ implementation stores structured audit entries.

The Java implementation uses immutable `AuditEntry` records.

The PostgreSQL implementation separates general audit events from lifecycle-specific history.

For production use, audit records should have restricted update and deletion permissions. Application-level logging alone is not sufficient to guarantee tamper resistance.

## 7. Due Dates and SLA Management

A due date represents the expected completion time of an issue.

An SLA defines a measurable service commitment.

The implementations distinguish due-date monitoring from response-time SLA evaluation.

### 7.1 Overdue Calculation

An active issue is overdue when:

`Current Time > Due Date`

Resolved and closed issues are excluded from overdue reporting.

An issue without a due date is not automatically considered overdue.

### 7.2 Priority-Based Response Targets

The implementations demonstrate the following response-time policy.

| Priority | Response target |
|---|---:|
| CRITICAL | 1 hour |
| HIGH | 4 hours |
| MEDIUM | 24 hours |
| LOW | 72 hours |

The response deadline is calculated as:

`Response Deadline = Creation Time + Response Target`

An SLA breach occurs when an active issue passes its response deadline.

The Java implementation uses `SlaPolicy` and `SlaResult` records.

The JavaScript implementation evaluates SLA deadlines through `evaluateSLA()`.

The C++ implementation uses `isSlaBreached()`.

The Python implementation evaluates due-date overdue conditions.

The PostgreSQL implementation supports configurable project-level and global SLA policies.

The SQL function `evaluate_issue_sla()` evaluates response deadlines using project-specific policy first, then global policy.

These examples use elapsed calendar hours. A production SLA may need business calendars, holidays, working hours, pause conditions, escalation rules, and separate response and resolution measurements.

## 8. Implementation Architecture

### 8.1 Python Implementation

The Python program uses an object-oriented in-memory issue-management service.

Important components:

| Component | Responsibility |
|---|---|
| Issue | Main issue record |
| IssueComment | Discussion record |
| AuditEntry | Change history |
| IssueLog | Issue-management service |
| IssueStatus | Lifecycle states |
| Priority | Priority classification |
| Severity | Impact classification |
| IssueCategory | Issue classification |

The `IssueLog` class manages registration, assignment, priority updates, lifecycle transitions, comments, tags, filtering, and dashboard generation.

A dictionary stores issue records using integer identifiers as keys.

A set stores unique tags.

Lists store comments and audit events.

Dataclasses provide structured records without unnecessary boilerplate.

### Persistence

The Python implementation uses JSON persistence.

The saved document contains:

- Schema version.
- Next issue identifier.
- Issue records.
- Comments.
- Audit history.
- Tags.
- Record versions.

The save operation writes to a temporary file before replacing the destination.

This reduces the risk of leaving a partially written file after an interruption.

The load operation reconstructs domain objects and validates identifiers and enum values.

JSON persistence is suitable for demonstration and small local workflows. It does not provide multi-user transactions, database-level locking, or concurrent writer coordination.

### 8.2 JavaScript Implementation

The JavaScript implementation uses an event-driven service architecture.

Its central service extends Node.js `EventEmitter`.

Events include:

- `issue:created`
- `issue:assigned`
- `issue:status-changed`
- `issue:comment-added`
- `issue:priority-changed`

The service separates state modifications from event observers.

This allows notifications, monitoring, and other downstream operations to respond to changes without being embedded in the main lifecycle methods.

A `Map` stores issues by UUID.

A `Set` maintains unique tags.

Promises and asynchronous filesystem operations support persistence.

### Event Processing

    Issue Service
         |
         v
    Issue Operation
         |
         v
    State Validation
         |
         v
    State Modification
         |
         v
    Audit Recording
         |
         v
    Event Emission
         |
         v
    Registered Observers

Event listener failures are isolated from the issue modification operation.

The implementation also demonstrates optimistic concurrency using issue versions.

An update is accepted only when the supplied version matches the current record version.

The JSON persistence mechanism is suitable for a single-process demonstration, not a distributed production service.

### 8.3 C++17 Implementation

The C++ implementation models the issue-management domain using strongly typed enumerations and STL containers.

Important structures include:

- `Issue`
- `Comment`
- `AuditEntry`

The `IssueManager` class controls the complete lifecycle.

A `map<int, Issue>` provides ordered identifier-based storage.

A `set<string>` maintains unique tags.

A `vector<Comment>` maintains discussion records.

A `vector<AuditEntry>` stores historical operations.

`optional` represents information that may not yet exist, including assignees, due dates, and resolution timestamps.

The lifecycle rules are represented by a map of permitted state transitions.

Priority ranking is represented by a separate map.

This avoids repeated conditional comparisons when ordering issues.

The C++ implementation also provides overdue and SLA calculations, audit reporting, workload information, and exception handling.

The program uses no third-party dependencies.

### 8.4 Java 17 Implementation

The Java implementation uses an enterprise-oriented layered architecture.

Its major components are:

| Component | Responsibility |
|---|---|
| User | User identity and role membership |
| Issue | Immutable issue record |
| IssueComment | Immutable discussion record |
| AuditEntry | Immutable audit record |
| IssueRepository | Persistence abstraction |
| InMemoryIssueRepository | Demonstration repository |
| LifecyclePolicy | Status transition validation |
| AuthorizationPolicy | Permission enforcement |
| SlaPolicy | Response-time evaluation |
| IssueService | Business operations |
| Validation | Input validation |

Java records provide immutable domain structures.

`List.copyOf()` and `Set.copyOf()` prevent callers from modifying collection contents through shared references.

The repository interface separates business logic from storage implementation.

The in-memory repository is a demonstration implementation. A relational database repository can implement the same interface.

### Authorization

The Java implementation distinguishes user identity from user permissions.

Roles include:

- REPORTER.
- DEVELOPER.
- PROJECT_MANAGER.
- SECURITY_AUDITOR.
- ADMINISTRATOR.

Different operations require different privileges.

For example, a developer may resolve an issue but cannot change its priority under the demonstrated policy.

A project manager can assign issues and modify priority.

A security auditor can reopen a closed issue.

These are application-level demonstration policies, not a universal organizational permission standard.

### 8.5 PostgreSQL Implementation

The SQL implementation models an issue-management database with relational integrity.

Its schema is named `issue_management`.

The main tables are:

| Table | Purpose |
|---|---|
| users | User identities |
| user_roles | User role assignments |
| projects | Project information |
| issues | Primary issue records |
| issue_tags | Issue classifications |
| issue_comments | Discussion records |
| issue_status_history | Lifecycle transitions |
| issue_audit_log | General audit events |
| sla_policies | Response and resolution targets |
| issue_notifications | Notification records |

The database uses primary keys, foreign keys, unique constraints, check constraints, indexes, views, functions, procedures, and triggers.

### Referential Integrity

An issue references a valid project and reporter.

An assignment references a valid user.

A comment references an existing issue and author.

A status-history record references an existing issue and responsible user.

These relationships prevent orphaned relational records.

### Database Triggers

The implementation provides several integrity mechanisms.

| Trigger | Responsibility |
|---|---|
| `trg_validate_issue_transition` | Rejects invalid lifecycle transitions |
| `trg_issue_audit_update` | Updates timestamps and versions |
| `trg_record_status_change` | Records lifecycle history |
| `trg_record_issue_creation` | Records initial registration |
| `trg_validate_issue_assignee` | Validates assignment eligibility |
| `trg_comment_audit` | Records comment creation |

The database therefore enforces important lifecycle and integrity rules even when multiple application processes access the same records.

### Database Views

The `issue_overview` view combines issue, project, reporter, and assignee information.

It also calculates overdue status and issue age.

This reduces the need to repeatedly construct the same reporting joins.

### Database Procedures and Functions

The `create_issue()` procedure registers an issue after validating the project and reporter.

The `evaluate_issue_sla()` function calculates response deadlines and breach status.

The reporting queries use aggregation, conditional counts, joins, CTEs, and lateral joins.

The SQL script includes sample records covering security, performance, and documentation issues.

It also demonstrates invalid lifecycle transitions and assignment-validation failures.

## 9. Search, Filtering, and Reporting

Issue retrieval is essential for operational monitoring.

A useful issue log must support more than retrieving individual records.

The implementations demonstrate filtering using:

- Issue status.
- Priority.
- Category.
- Project.
- Assignee.
- Keyword.
- Overdue status.

Priority-based sorting makes critical issues more visible.

### Management Metrics

The reporting components calculate:

| Metric | Interpretation |
|---|---|
| Total issues | Number of registered issues |
| Open issues | Issues awaiting active handling |
| In-progress issues | Issues under investigation |
| Blocked issues | Issues awaiting dependencies |
| Resolved issues | Issues with recorded resolution |
| Critical issues | Issues requiring highest urgency |
| Overdue issues | Active issues beyond due dates |
| Unassigned issues | Issues without an owner |
| SLA breaches | Issues beyond response targets |

Workload reporting helps identify uneven assignment distribution.

Project reporting supports comparison between different operational areas.

Age-based reporting helps identify issues that remain unresolved for extended periods.

## 10. Data Integrity and Failure Handling

Issue-management systems must prevent inconsistent records.

The five implementations demonstrate several controls.

### Input Validation

Titles, descriptions, email addresses, project identifiers, comments, and tags are validated before registration or modification.

Empty titles and descriptions are rejected.

Invalid email formats are rejected.

Enum values prevent arbitrary status and priority strings.

### Lifecycle Validation

Invalid status transitions are rejected before updating an issue.

This prevents inconsistent lifecycle states.

### Missing Records

Attempts to retrieve an unknown issue produce explicit errors.

The Python implementation uses `IssueNotFoundError`.

The JavaScript implementation uses `NotFoundError`.

The C++ implementation uses `std::out_of_range`.

The Java implementation uses `NotFoundException`.

### Assignment Validation

An assignee must have a valid identity.

The Java and PostgreSQL implementations additionally check assignment eligibility and active-user status.

### Concurrent Updates

An issue may be modified by multiple users.

Without concurrency control, one user may overwrite another user's recent changes.

The implementations demonstrate optimistic concurrency using a version number.

A client reads version 4 and attempts an update using version 4.

If another update has already created version 5, the earlier client must reload the issue before proceeding.

The PostgreSQL implementation maintains a version column and demonstrates version-qualified updates.

For production database applications, the version check must be incorporated into every relevant update operation and its affected-row count must be verified.

## 11. Performance Considerations

The implementations use different storage structures.

| Implementation | Main storage | Typical lookup |
|---|---|---|
| Python | Dictionary | Average O(1) by ID |
| JavaScript | Map | Average O(1) by ID |
| C++ | Ordered map | O(log n) by ID |
| Java | HashMap | Average O(1) by ID |
| PostgreSQL | Indexed relational tables | Depends on query plan and indexes |

For in-memory implementations, filtering generally requires scanning the issue collection.

For a collection of `n` issues, an unindexed full scan has O(n) time complexity.

Sorting filtered results has O(n log n) worst-case time complexity.

The PostgreSQL implementation provides indexes on project, status, priority, category, reporter, assignee, creation time, and due date.

A partial index supports queries that concentrate on active issues.

Indexes improve selected retrieval operations but introduce storage and write-maintenance costs.

Index selection should be based on actual query patterns and execution plans.

## 12. Security and Governance

Issue descriptions and comments may contain confidential business, infrastructure, or security information.

A production implementation should enforce:

- Authentication before accessing issue records.
- Authorization for assignment and lifecycle changes.
- Least-privilege database permissions.
- Parameterized database queries.
- Restricted audit-log modification.
- Input length and format validation.
- Protected database backups.
- Secure file permissions.
- Controlled administrative operations.
- Retention and archival policies.
- Appropriate access restrictions for sensitive issues.

The sample email-based identities identify actors but do not establish authentication.

Likewise, application-level audit collections are not independently tamper-proof.

The PostgreSQL demonstration includes relational audit records, but production deployments should use trusted application identity, database permissions, and appropriate audit-protection controls.

## 13. Limitations

The five implementations are educational issue-management models rather than complete distributed enterprise platforms.

The Python and JavaScript versions use local JSON persistence.

The C++ version uses in-memory storage.

The Java version uses an in-memory repository abstraction.

The PostgreSQL version demonstrates relational storage and workflow enforcement but does not implement a complete authentication service or distributed notification processor.

Other production requirements may include:

- Distributed transaction handling.
- Role and project-level access policies.
- Email and messaging integration.
- File and evidence attachments.
- Issue dependency relationships.
- Escalation workflows.
- Business-hours SLA calculations.
- Multi-tenant data isolation.
- Retention and archival.
- Backup and disaster recovery.
- Database migration management.
- API-level authentication and rate limiting.

These concerns require explicit architectural decisions rather than simply adding more fields to an issue record.

## 14. Execution and Verification

### Python

The implementation uses the Python standard library.

Run:

`python issue_log.py`

The program registers sample issues, processes lifecycle transitions, generates reports, tests error conditions, and verifies JSON persistence.

### JavaScript

The implementation requires Node.js 18 or later.

Run:

`node issue-log.js`

The program demonstrates event notifications, asynchronous JSON persistence, filtering, SLA evaluation, and optimistic concurrency checks.

It writes `issue-log-data.json` to the current working directory.

### C++17

Compile using:

`g++ -std=c++17 -O2 -Wall -Wextra -pedantic issue_log.cpp -o issue_log`

Run:

`./issue_log`

On Windows:

`issue_log.exe`

The program demonstrates issue registration, classification, assignment, lifecycle validation, reporting, and audit history.

### Java 17

Compile using:

`javac --release 17 IssueLogManagement.java`

Run:

`java IssueLogManagement`

The program demonstrates immutable records, role-based permissions, lifecycle policies, SLA evaluation, repository abstraction, and exception handling.

### PostgreSQL

Execute the SQL file using:

`psql -U postgres -d postgres -f issue_log.sql`

The script creates the `issue_management` schema and its database objects, inserts demonstration records, performs workflow operations, and executes reporting queries.

The SQL implementation requires a PostgreSQL database account with permission to create schemas, types, tables, sequences, functions, procedures, and triggers.

## 15. Cross-Language Concept Mapping

| Concept | Python | JavaScript | C++17 | Java 17 | PostgreSQL |
|---|---|---|---|---|---|
| Issue entity | Dataclass | Class | Struct | Record | Table |
| Identifier storage | Dictionary | Map | Map | HashMap | Primary key |
| Unique tags | Set | Set | Set | Set | Unique composite key |
| Lifecycle | Enum and policy | Enum and transition map | Enum and transition map | LifecyclePolicy | Enum and trigger |
| Comments | Dataclass | Objects | Struct | Record | Table |
| Audit | List | Array | Vector | Immutable records | Audit table |
| Validation | Exceptions | Custom errors | Exceptions | Custom exceptions | Constraints and triggers |
| Filtering | List comprehensions | Array methods | STL algorithms | Streams | WHERE and CTE |
| Reporting | Dictionary | Objects | Maps | Collections | Views and aggregates |
| Persistence | JSON | Async JSON | In-memory | Repository | Relational tables |
| Concurrency | Not implemented | Version checks | Version field | Version checks | Version-qualified updates |

## 16. Core Domain Distinctions

The following distinctions are fundamental to reliable issue-log management.

| Concept | What it represents |
|---|---|
| Issue registration | Creation of a problem record |
| Issue classification | Identification of the problem type |
| Priority | Urgency of handling |
| Severity | Magnitude of impact |
| Reporter | Person identifying the problem |
| Assignee | Person responsible for handling it |
| Status | Current lifecycle state |
| Comment | Additional contextual information |
| Audit entry | Historical record of an operation |
| Due date | Expected completion deadline |
| SLA | Defined service commitment |
| Resolution | Recording that a solution has been achieved |
| Closure | Formal completion of the issue |
| Reopening | Returning a completed issue to active handling |

An effective Issue Log Management System maintains these distinctions while connecting them through validated operations, controlled state transitions, accountable ownership, and reliable historical records.
