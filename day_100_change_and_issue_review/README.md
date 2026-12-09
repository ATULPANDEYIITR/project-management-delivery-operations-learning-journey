# Change and Issue Review Management System

## 1. Domain and Scope

Change and Issue Review Management is the process of examining proposed repository modifications and reported software problems before accepting changes into a shared development environment.

The system models two related but distinct workflows:

- **Change review:** Evaluating proposed modifications to source code, configuration, documentation, and other repository artifacts.
- **Issue review:** Examining reported defects, vulnerabilities, operational problems, and enhancement requests to establish their validity, severity, ownership, and resolution.

A change represents a proposed modification. An issue represents a reported problem or requirement. An issue may be linked to a change when that change implements its resolution.

The implementation also models repository governance because review decisions alone do not establish whether a change can be merged.

## 2. Core Terminology

| Term | Meaning |
|---|---|
| Repository | Version-controlled project containing source files and development history. |
| Branch | Independent development line within a repository. |
| Source branch | Branch containing proposed modifications. |
| Target branch | Branch intended to receive the modifications. |
| Commit | Immutable recorded change in repository history. |
| Changeset | Collection of modifications associated with a proposed change. |
| Change request | Formal proposal to incorporate changes into another branch. |
| Draft change | Proposal that is not yet ready for formal review. |
| Reviewer | Authorized person responsible for examining proposed modifications. |
| Review decision | Recorded assessment of the proposed changes. |
| Inline comment | Review observation associated with a particular file and line. |
| Discussion | Conversation associated with a review observation. |
| Approval | Positive review decision for a specific revision. |
| Stale approval | Previously recorded approval that no longer applies to the current revision. |
| Status check | Automated validation result associated with a particular commit. |
| Branch protection | Repository-level policy restricting operations on protected branches. |
| Merge eligibility | Result of evaluating whether all required merge conditions are satisfied. |
| Issue | Reported defect, security concern, operational problem, or enhancement request. |
| Resolution | Recorded explanation of how an issue was addressed. |
| Audit event | Historical record of a significant workflow operation. |

## 3. Relationship Between Change Review and Issue Review

The two workflows share repository information but serve different purposes.

### Change review

Change review evaluates a proposed implementation.

Typical questions include:

- Does the modification meet the stated requirement?
- Does it introduce security weaknesses?
- Are error conditions handled correctly?
- Are tests adequate?
- Does the modification create compatibility problems?
- Are the affected files and interfaces within the intended scope?
- Are the proposed changes maintainable?

### Issue review

Issue review evaluates a reported problem.

Typical questions include:

- Can the reported problem be reproduced?
- Is the report technically valid?
- What is its severity?
- Which component is affected?
- Who is responsible for investigating it?
- Is there an associated change request?
- Has the proposed correction been incorporated and verified?

A change request does not automatically resolve an issue. Resolution must be supported by the actual implementation and its verification.

## 4. Change Review Lifecycle

The implemented change lifecycle uses explicit states.

| State | Meaning |
|---|---|
| Draft | Proposal is being prepared. |
| Open | Proposal is available for review. |
| Under Review | Review activity is in progress. |
| Changes Requested | A reviewer has identified modifications that must be addressed. |
| Approved | Review requirements have been satisfied at the applicable revision. |
| Merged | Proposed changes have been incorporated. |
| Closed | Proposal has been terminated without merging. |

The lifecycle is represented as:

Draft → Open → Under Review → Approved → Merged

An alternative path is:

Under Review → Changes Requested → New Commit → Under Review

A proposal can also be closed without merging. A closed proposal can be reopened under the implemented workflow, but a merged proposal cannot be treated as an ordinary closed proposal.

### 4.1 Source and target branches

The source branch contains the proposed modifications. The target branch is the intended destination.

The change request records the relationship between these branches. It does not itself modify either branch.

A commit added to the source branch changes the proposed changeset. It does not automatically modify the target branch.

The merge operation incorporates an eligible changeset into the target branch.

### 4.2 Commits and changesets

A commit records a particular repository modification.

A changeset is the collection of relevant commits being evaluated.

Review decisions reference commit identifiers because the same proposal can evolve during review.

When a new commit is added, earlier approvals must not automatically authorize the revised changeset.

### 4.3 Synchronizing the target branch

The target branch may advance while a proposal is being reviewed.

Synchronization means incorporating relevant target-branch updates into the source branch or otherwise updating the proposed changeset against the latest target state.

This can introduce:

- New compilation failures.
- Changed interfaces.
- Conflicting modifications.
- Failed automated tests.
- Newly relevant security concerns.

The updated proposal must be evaluated against its current commit and applicable repository rules.

### 4.4 Merge strategies

Common repository merge strategies include:

| Strategy | Behavior |
|---|---|
| Merge commit | Preserves the source branch history and creates a merge commit. |
| Squash merge | Combines the proposed commits into one target-branch commit. |
| Rebase and merge | Replays proposed commits onto the updated target history. |

The implementations model eligibility and the resulting merge state. They do not execute actual Git merge algorithms.

### 4.5 Merge conflicts

A merge conflict occurs when Git cannot automatically reconcile overlapping modifications.

A conflict is a repository integration problem, not a review decision.

The contributor must resolve conflicts, update the source branch, and ensure that applicable automated checks and reviews remain valid.

The implementation does not simulate Git's file-level three-way merge algorithm.

## 5. Review Mechanics and Responsibilities

A review evaluates the technical quality and correctness of proposed modifications.

Reviewers should assess the changes against the requirement, affected components, security expectations, and repository conventions.

### 5.1 Review decisions

| Decision | Meaning |
|---|---|
| Comment | Provides feedback without granting approval or formally requesting changes. |
| Approve | Records acceptance of the reviewed revision. |
| Request Changes | Identifies modifications required before acceptance. |

These decisions are distinct from the overall change lifecycle.

An approval is not equivalent to a successful automated check. A successful test is not equivalent to a human review.

### 5.2 Inline comments

Inline comments identify specific concerns in a file.

Examples include:

- Incorrect input validation.
- Missing authorization checks.
- Unhandled exceptions.
- Unsafe data handling.
- Incorrect database transactions.
- Missing test coverage.
- Unclear control flow.

A comment should describe the observed problem, its consequences, and the expected correction.

The Python, JavaScript, C++17, and Java implementations associate discussion records with file paths and optional line numbers.

### 5.3 Discussion resolution

A discussion remains unresolved until an authorized participant records its resolution.

Resolution indicates that the conversation has been addressed. It does not independently establish that the implementation is correct.

A resolved discussion and an approved change are separate workflow facts.

### 5.4 Review quality

A technically effective review should consider:

| Review dimension | Evaluation |
|---|---|
| Correctness | Does the implementation satisfy its intended behavior? |
| Security | Are authentication, authorization, validation, and data protection adequate? |
| Reliability | Are failure states and recovery paths handled? |
| Testing | Are normal, boundary, and negative cases covered? |
| Performance | Are unnecessary operations and inefficient algorithms avoided? |
| Maintainability | Is the implementation understandable and consistent? |
| Compatibility | Does the change preserve required interfaces and existing behavior? |
| Scope | Does the proposal avoid unrelated modifications? |

Reviewers should prioritize significant defects and security risks rather than focusing exclusively on formatting or personal preferences.

## 6. Approval Semantics

An approval is an explicit review decision associated with a reviewer and a particular commit.

It records acceptance of the reviewed revision. It does not automatically authorize repository modification.

### 6.1 Reviewer eligibility

The implementations distinguish:

- Contributors, who submit changes.
- Reviewers, who evaluate changes.
- Maintainers, who administer repository workflows and merge eligible changes.
- Administrators, who have elevated administrative permissions subject to configured policies.

Self-approval is prohibited.

When a reviewer assignment list exists, only assigned reviewers can submit formal reviews.

Inactive users cannot provide valid approvals.

### 6.2 Required approvals

A branch policy may require a minimum number of distinct eligible reviewers.

For example:

- Two current approvals.
- At least one maintainer approval.
- No active change-request decision.
- All required automated checks passing.

The approval count uses distinct reviewer identities. Multiple approvals from the same reviewer do not increase the count.

### 6.3 Stale approvals

An approval references a particular commit.

If the source branch receives a new commit, the previously reviewed revision is no longer necessarily equivalent to the current revision.

The implementations therefore evaluate approvals against the current commit identifier.

The Python implementation removes outdated approval records from its active review collection while retaining comments and dismissed records.

The JavaScript, C++17, and Java implementations retain historical review records and exclude decisions associated with outdated commits during eligibility evaluation.

The PostgreSQL implementation uses the current commit identifier in its eligibility queries.

### 6.4 Dismissed approvals

A dismissed review remains part of the historical record but cannot count toward current approval requirements.

The PostgreSQL and JavaScript implementations represent dismissal explicitly.

A production system should record the identity, reason, and timestamp associated with dismissal.

## 7. Automated Status Checks

Automated status checks validate a particular revision.

The implementations demonstrate three required checks:

- `tests`
- `security`
- `lint`

Each check has three possible states:

| State | Meaning |
|---|---|
| Pending | Validation has not completed. |
| Passed | Validation completed successfully. |
| Failed | Validation identified a problem or did not satisfy its requirements. |

A missing check is not treated as a successful check.

A check that passed for an earlier commit does not automatically validate a newer commit.

Typical production checks may include:

- Unit and integration tests.
- Static analysis.
- Dependency vulnerability scanning.
- Secret detection.
- Build verification.
- Code formatting.
- Software composition analysis.

## 8. Branch Protection and Repository Governance

Branch protection establishes repository-level restrictions.

It is distinct from the technical review process and the recording of approval decisions.

A protected branch can require:

- Pull Request-based integration.
- A minimum number of approvals.
- Successful status checks.
- Resolved review conversations.
- Linear history.
- Restricted direct pushes.
- Restricted force pushes.
- Restricted branch deletion.

The implementations represent these rules through branch policies and merge-eligibility evaluation.

### 8.1 Direct-push restrictions

A protected branch can prohibit ordinary direct pushes.

This ensures that proposed modifications pass through the configured repository workflow.

### 8.2 Force-push restrictions

A force push can rewrite branch history.

Restricting force pushes protects shared development history and reduces the risk of removing commits that other contributors depend on.

### 8.3 Branch deletion restrictions

A protected branch may not be deleted by ordinary repository users.

This protects important integration branches and prevents accidental removal of shared development history.

### 8.4 Linear-history requirements

A repository may require a linear commit history.

Such a policy can restrict merge commits and require an approved rebase or squash strategy.

The implementations model the policy flag but do not execute actual Git history transformations.

### 8.5 Administrator bypass

Some repository platforms support controlled administrative bypass mechanisms.

An administrator bypass must be treated as an explicit governance exception, not as an ordinary approval.

The sample policies default to disabling bypass.

The executable examples do not provide an unrestricted bypass operation.

## 9. Merge Eligibility

Merge eligibility combines independent workflow conditions.

The relationship is:

Repository
→ Branches
→ Commits
→ Change Request
→ Reviews
→ Discussions
→ Approvals
→ Status Checks
→ Branch Protection
→ Merge Eligibility
→ Merge

The eligibility engine evaluates:

1. The proposal is not a draft.
2. The proposal has not already been merged or closed.
3. Current approvals meet the required threshold.
4. Required maintainer approval exists when configured.
5. No active change-request decision blocks integration.
6. Every required status check has passed for the current commit.
7. Required review discussions are resolved.

The result is a Boolean eligibility decision accompanied by blocking reasons.

This separation is important because a change can be technically approved while still being blocked by an unsuccessful security check or an unresolved discussion.

## 10. Issue Review Lifecycle

Issue management follows a separate state model.

| State | Meaning |
|---|---|
| Open | Newly reported issue. |
| Triaged | Issue has been examined and classified. |
| In Progress | Investigation or implementation has started. |
| Under Review | A proposed resolution is being evaluated. |
| Resolved | An acceptable resolution has been recorded. |
| Closed | Issue workflow has been terminated. |

A typical workflow is:

Open → Triaged → In Progress → Under Review → Resolved → Closed

### 10.1 Severity classification

The system uses four severity levels.

| Severity | Interpretation |
|---|---|
| Low | Limited impact with an available workaround. |
| Medium | Noticeable functional or operational impact. |
| High | Significant functionality, reliability, or security impact. |
| Critical | Severe system compromise, major service disruption, or comparable impact. |

Severity classification supports investigation priority. It does not replace a detailed impact assessment.

### 10.2 Issue assignment

Assignment identifies the person responsible for investigation or implementation.

The system separates the reporter from the assignee.

A reporter creates the issue. A maintainer authorizes assignment.

### 10.3 Linking changes to issues

A change may be linked to an issue to establish traceability.

The relationship allows reviewers to understand the problem addressed by a proposed implementation.

The implemented resolution rule prevents an issue linked to a change from being resolved before that change is merged.

In a production environment, issue resolution should also require appropriate verification evidence.

## 11. Python Implementation

**File:** `change_issue_review.py`

The Python implementation provides a repository workflow simulator using standard-library features.

### Main components

| Component | Responsibility |
|---|---|
| `ReviewSystem` | Coordinates repository workflow operations. |
| `User` | Represents a repository participant. |
| `ChangeRequest` | Stores a proposed modification. |
| `Issue` | Stores a reported software problem. |
| `Review` | Records a review decision. |
| `Comment` | Stores an inline review observation. |
| `StatusCheck` | Stores automated validation state. |
| `BranchPolicy` | Defines repository governance rules. |

### Technical mechanisms

- Dataclasses model repository records.
- Enums restrict workflow states and decisions.
- Dictionaries provide direct object lookup.
- Sets prevent duplicate reviewer assignments.
- Exceptions represent invalid transitions and authorization failures.
- JSON serialization exports workflow information.
- Logging records important execution events.
- Unit tests validate merge behavior, stale approvals, self-review prevention, and issue resolution restrictions.

The approval calculation uses the latest commit identifier rather than treating every historical approval as valid.

Dictionary-based record retrieval provides average constant-time lookup. Reviewer and approval evaluation require scanning the relevant records.

## 12. JavaScript Implementation

**File:** `change_issue_review.js`

The JavaScript implementation uses an event-driven architecture.

### Main components

- `RepositoryReviewEngine`
- `Mutex`
- `DomainError`
- Event-based audit publisher
- Map-based repository collections
- Asynchronous workflow methods

### Engineering decisions

`Map` provides direct lookup of changes, issues, and users.

`Set` maintains unique reviewer assignments.

`EventEmitter` publishes audit events when significant workflow operations occur.

The asynchronous `Mutex` serializes critical state transitions within the running process.

`structuredClone()` creates detached snapshots of supported data structures.

The eligibility engine returns structured failure information rather than relying on a single Boolean value.

The event-driven design allows an application to connect audit listeners, notifications, and reporting consumers without placing all behavior inside the main workflow service.

The mutex is process-local. It does not provide distributed locking across multiple application instances.

## 13. C++17 Implementation

**File:** `change_issue_review.cpp`

The C++17 implementation emphasizes domain modeling and repository governance evaluation.

### Main components

| Component | Responsibility |
|---|---|
| `GovernanceEngine` | Manages repository review operations. |
| `ChangeRequest` | Stores proposed changes. |
| `Review` | Represents an individual decision. |
| `Discussion` | Represents a review conversation. |
| `StatusCheck` | Represents an automated validation result. |
| `BranchPolicy` | Represents target-branch restrictions. |
| `Issue` | Represents an independently tracked problem. |

### Technical mechanisms

- `unordered_map` provides average constant-time lookup.
- `vector` preserves commit and review ordering.
- `set` prevents duplicate reviewer identities.
- `enum class` prevents accidental mixing of unrelated states.
- STL algorithms perform filtering and decision aggregation.
- Exceptions report invalid operations.
- Explicit eligibility evaluation produces blocking reasons.

The implementation distinguishes historical reviews from current approvals by matching commit hashes.

The algorithm scans reviews, status checks, and discussions associated with a change.

If there are R reviews, C required checks, and D discussions, the main eligibility evaluation has approximately O(R + C + D) time complexity, excluding hash-table lookup overhead.

## 14. Java 17 Implementation

**File:** `ChangeIssueReviewSystem.java`

The Java implementation emphasizes enterprise-oriented domain boundaries and explicit service operations.

### Main components

- `User` record.
- `Commit` record.
- `Review` record.
- `Discussion` record.
- `BranchPolicy` record.
- `MergeEvaluation` record.
- `ChangeRequest` domain class.
- `Issue` domain class.
- `ReviewService`.
- `AuditPublisher` interface.
- `InMemoryAuditPublisher`.

### Technical mechanisms

Records provide compact immutable representations for individual domain values.

The `ReviewService` coordinates state transitions and authorization.

The `AuditPublisher` interface separates audit-event publication from business operations.

The in-memory implementation demonstrates this separation without an external messaging system.

Streams and collectors calculate distinct current approvals.

Synchronized service methods protect shared in-memory state within one Java process.

The implementation uses explicit exceptions for authorization failures, invalid state transitions, and missing records.

The immutable `MergeEvaluation` record returns eligibility and blocking reasons together.

For a production enterprise deployment, synchronized in-memory methods would need to be replaced or supplemented by transactional persistence, optimistic locking, and distributed coordination.

## 15. PostgreSQL Database Implementation

**File:** `change_issue_review.sql`

The database implementation uses a normalized relational model.

### Main tables

| Table | Purpose |
|---|---|
| `users` | Repository participants and roles. |
| `repositories` | Repository metadata. |
| `branches` | Source and target branch records. |
| `commits` | Version-control history references. |
| `change_requests` | Proposed repository changes. |
| `change_commits` | Commits associated with each proposal. |
| `reviewer_assignments` | Reviewer assignment records. |
| `reviews` | Formal review decisions. |
| `review_comments` | Inline comments and discussion resolution. |
| `status_checks` | Automated validation outcomes. |
| `issues` | Reported defects and requirements. |
| `branch_protection_policies` | Target-branch governance settings. |
| `required_status_checks` | Required automated checks. |
| `audit_events` | Historical workflow activity. |

### Database integrity

Primary keys provide record identity.

Foreign keys enforce relationships between repositories, branches, commits, users, reviews, and issues.

Unique constraints prevent duplicate repository names, branch names, reviewer assignments, and commit associations.

Check constraints enforce valid values and basic data integrity.

Triggers validate cross-table branch relationships, reviewer eligibility, discussion resolution, and linked issue resolution.

Partial indexes accelerate queries involving unresolved discussions and active review records.

### Merge eligibility function

`evaluate_merge_eligibility()` returns eligibility information for an individual change request.

It evaluates:

- Current approvals.
- Required maintainer approval.
- Active change requests.
- Unresolved discussions.
- Required status checks.
- Draft and terminal states.

The function returns individual failure reasons, making it possible to display blocking conditions in a repository dashboard.

### Merge procedure

`merge_change_request()`:

1. Validates the actor's role.
2. Locks the target change request.
3. Evaluates the current repository policy.
4. Rejects the transaction if a required condition fails.
5. Records the merged state.
6. Creates an audit event.

The transaction ensures that the merge-state update and its audit event are committed together.

The sample SQL represents repository workflow metadata. It does not update an actual Git repository or execute Git merge operations.

## 16. Cross-Language Implementation Comparison

| Capability | Python | JavaScript | C++17 | Java 17 | PostgreSQL |
|---|---|---|---|---|---|
| Domain modeling | Dataclasses | Objects and classes | Structs | Records and classes | Relational tables |
| State management | Dictionaries | Maps | STL containers | Collections | Transactions |
| Reviewer assignment | Sets | Sets | Sets | HashSet | Relational table |
| Review decisions | Enums | Frozen objects | Enum classes | Enums | PostgreSQL enums |
| Discussions | Comment objects | Discussion maps | Structs | Immutable records | Comment table |
| Approval evaluation | Service method | Policy evaluation | Governance engine | Service layer | SQL function |
| Event handling | Logging | EventEmitter | Audit vector | Audit interface | Audit table |
| Concurrency | Single-process model | Async mutex | Single-threaded example | Synchronized methods | Row locking |
| Persistence | JSON export | In-memory | In-memory | In-memory | Relational database |
| Failure handling | Exceptions | Domain errors | Exceptions | Domain exceptions | Constraints and exceptions |

## 17. Security and Reliability Considerations

A production change and issue review system must protect both repository contents and workflow metadata.

Important controls include:

- Authentication before repository operations.
- Role-based authorization.
- Self-review restrictions.
- Reviewer eligibility validation.
- Protection against stale approvals.
- Validation of file paths and user-supplied text.
- Immutable historical audit records.
- Restricted merge operations.
- Protection against unauthorized branch modifications.
- Transactional consistency.
- Secure handling of credentials and access tokens.

Additional production considerations include:

**Identity security:** Reviewer identity should be verified through a trusted authentication system.

**Audit integrity:** Audit events should record actor identity, operation, timestamp, and relevant object identifiers. Production audit storage should prevent unauthorized modification.

**Concurrency:** Two maintainers must not independently merge conflicting versions of the same proposal. Database transactions, row locks, and version checks are appropriate controls.

**Policy changes:** A policy change during review should trigger a fresh eligibility evaluation before merging.

**Automated checks:** Check results must be associated with the exact commit and trusted execution environment.

**External integrations:** Webhooks and repository events should be authenticated, verified, and processed idempotently.

**Sensitive information:** Issue descriptions and review comments should not contain passwords, access tokens, or confidential production data.

## 18. Limitations of the Implementations

These implementations are educational workflow models, not complete Git hosting platforms.

| Area | Limitation |
|---|---|
| Git integration | Git objects and actual merge operations are not executed. |
| Conflict resolution | File-level three-way merging is not implemented. |
| Authentication | User identities are supplied directly to the examples. |
| Notifications | Email and messaging delivery are not implemented. |
| Distributed concurrency | Python, C++, and Java examples do not provide distributed locking. |
| JavaScript concurrency | Mutex protection is limited to one process. |
| Policy administration | The examples provide a limited policy configuration model. |
| Administrator bypass | A controlled bypass workflow is not implemented. |
| Audit retention | Advanced immutable audit storage is not implemented. |
| Issue verification | Resolution evidence is represented by a resolution description. |
| Database authorization | The SQL example does not configure a complete production role and privilege model. |
| Branch synchronization | Actual rebase, merge, and synchronization operations are not implemented. |

The examples demonstrate how proposed changes, review decisions, issues, automated checks, approvals, and repository governance can be represented as separate but connected technical mechanisms.
