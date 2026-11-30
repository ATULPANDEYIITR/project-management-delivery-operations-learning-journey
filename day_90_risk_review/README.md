# Risk Review and Risk Management System

## 1. Domain Overview

Risk review is a structured management activity used to examine identified risks, validate their assessments, evaluate existing controls, determine appropriate treatment, and establish whether remaining exposure is acceptable.

A risk management system maintains information about threats, vulnerabilities, potential consequences, control effectiveness, ownership, treatment activities, and review decisions.

The implementation uses a quantitative likelihood-impact model supported by qualitative governance decisions.

The central assessment formula is:

\[
R = L \times I
\]

Where:

- \(R\) represents the risk score.
- \(L\) represents the likelihood of occurrence.
- \(I\) represents the potential impact.

Both likelihood and impact use a scale from 1 to 5. The resulting score ranges from 1 to 25.

## 2. Risk Classification

The system uses four risk levels.

| Score | Classification | Interpretation |
|---|---|---|
| 1-4 | LOW | Limited exposure |
| 5-9 | MEDIUM | Exposure requiring management |
| 10-16 | HIGH | Significant exposure requiring treatment |
| 17-25 | CRITICAL | Severe exposure requiring escalation |

Risk classification provides a consistent method for comparing risks across departments.

A classification is not a substitute for professional judgment. Regulatory obligations, business criticality, safety implications, and organizational risk appetite can require escalation even when a numerical score is relatively low.

### 2.1 Inherent Risk

Inherent risk represents exposure before considering the effect of existing controls.

For example:

- Likelihood: 4
- Impact: 5
- Inherent score: 20
- Classification: CRITICAL

This assessment describes the underlying exposure rather than the effectiveness of current safeguards.

### 2.2 Residual Risk

Residual risk represents the exposure remaining after accounting for applicable controls.

The implementations demonstrate a sequential control-reduction model:

\[
R_r = R_i \prod_{j=1}^{n}(1-E_j)
\]

Where:

- \(R_r\) is residual exposure.
- \(R_i\) is inherent exposure.
- \(E_j\) is the effectiveness of control \(j\).
- \(n\) is the number of applicable controls.

For example, two controls with effectiveness values of 0.60 and 0.50 produce:

\[
20 \times (1-0.60) \times (1-0.50)=4
\]

The modeled residual score is 4.

This calculation is an illustrative assumption. Real-world controls may overlap, depend on one another, or address different portions of an exposure. Their effectiveness should not automatically be multiplied without validating independence and applicability.

The system excludes controls that are not implemented or lack supporting evidence.

## 3. Risk Identification and Categorization

The implementations support seven risk categories.

| Category | Description |
|---|---|
| Operational | Failures in organizational processes or services |
| Financial | Financial losses, liquidity, and market exposure |
| Cybersecurity | Unauthorized access, data compromise, and cyberattacks |
| Compliance | Regulatory, statutory, and contractual non-compliance |
| Strategic | Failures affecting long-term organizational objectives |
| Reputational | Damage to stakeholder confidence |
| Technological | Infrastructure, software, and technology failures |

A risk record contains:

- Unique risk identifier
- Risk title
- Description
- Category
- Risk owner
- Likelihood
- Impact
- Inherent score
- Residual score
- Current status
- Existing controls
- Treatment strategy
- Mitigation plan
- Due date
- Audit information

Risk ownership establishes accountability for monitoring and treatment. It does not automatically provide authority to independently approve the same risk.

## 4. Risk Review Lifecycle

The implemented workflow uses explicit risk states.

| State | Meaning |
|---|---|
| IDENTIFIED | Risk has been recorded |
| ASSESSED | Initial assessment has been completed |
| UNDER_REVIEW | Independent review is in progress |
| TREATMENT_PLANNED | A treatment strategy has been documented |
| MITIGATING | Risk-reduction activities are underway |
| ACCEPTED | Risk has received an acceptance decision |
| CLOSED | Risk has been formally closed |
| ESCALATED | Risk requires higher-level attention |

The principal workflow is:

    Risk Identification
           |
           v
    Initial Assessment
           |
           v
    Control Evaluation
           |
           v
    Residual Risk Assessment
           |
           v
    Treatment Planning
           |
           v
    Independent Risk Review
           |
           v
    Decision
       /   |   \
      /    |    \
 Approve Reassess Escalate
   |       |        |
   v       v        v
Treatment Assessment Higher-level
Execution             Review
   |
   v
Monitoring
   |
   v
Closure

The system also permits reassessment and subsequent review when new evidence, threats, control failures, or changes in business conditions occur.

A closed risk is a finalized record. A new exposure arising from a previously closed risk should be documented through a controlled reopening or a new risk record, depending on organizational policy.

## 5. Risk Treatment Strategies

Four treatment strategies are implemented.

| Strategy | Meaning | Application |
|---|---|---|
| AVOID | Eliminate the activity creating the exposure | Discontinue an unsafe process |
| MITIGATE | Reduce likelihood or impact | Implement access controls |
| TRANSFER | Shift specified financial consequences | Use insurance or contractual arrangements |
| ACCEPT | Formally retain the remaining exposure | Accept an exposure within approved risk appetite |

Transfer does not eliminate accountability or every consequence of a risk.

Acceptance must be supported by organizational authority and applicable policy. The example implementations prevent acceptance when the residual score exceeds the configured threshold.

A mitigation plan includes a description, responsible individual, deadline, and evidence of completion.

## 6. Control Evaluation

Controls are safeguards designed to prevent, detect, or correct undesirable events.

Three control types are represented.

### Preventive Controls

Preventive controls reduce the probability of an incident.

Examples:

- Multi-factor authentication
- Access restrictions
- Security awareness requirements
- Segregation of duties

### Detective Controls

Detective controls identify incidents or control failures.

Examples:

- Security event monitoring
- Audit logging
- Intrusion detection
- Transaction monitoring

### Corrective Controls

Corrective controls support recovery and reduce the consequences of an incident.

Examples:

- Backup restoration
- Incident recovery procedures
- Business continuity exercises
- Disaster recovery arrangements

Control evaluation requires more than recording a control as implemented.

The system distinguishes:

- Proposed controls
- Implemented controls
- Verified controls
- Failed controls
- Controls requiring further review

Evidence references and testing timestamps support accountability.

A control that has not been tested should not automatically receive its stated effectiveness rating.

## 7. Independent Risk Review

Risk review evaluates the quality and reliability of an assessment.

The reviewer examines:

- Whether the risk description identifies a meaningful exposure.
- Whether likelihood and impact assumptions are reasonable.
- Whether the classification follows the approved policy.
- Whether existing controls address the identified exposure.
- Whether control evidence is sufficient.
- Whether residual exposure is calculated appropriately.
- Whether the treatment strategy is proportionate.
- Whether the treatment owner and deadline are defined.
- Whether significant findings have been addressed.

The implementations enforce separation between the risk owner and the independent reviewer.

Four decisions are supported:

| Decision | Meaning |
|---|---|
| APPROVE | Assessment and proposed treatment are acceptable for the applicable review stage |
| REASSESS | Assessment requires further examination |
| ESCALATE | Higher-level management attention is required |
| REJECT | The submitted assessment or proposal is not accepted |

Approval of a review does not necessarily mean that the risk has been eliminated or that mitigation has been completed.

A review decision is an evaluation of the submitted assessment at a particular point in time.

Review records preserve the reviewer, decision, comments, timestamp, and risk version.

## 8. Risk Approval and Governance

Review decisions and formal risk acceptance are separate governance activities.

An independent reviewer evaluates the assessment. An authorized approver determines whether the organization may proceed under its established risk authority.

The SQL implementation models separate review and approval records.

The approval mechanism considers:

- Approver identity
- Assigned organizational role
- Risk version
- Approval decision
- Comments
- Approval timestamp
- Applicable policy

A previous approval should not automatically remain valid after material changes to likelihood, impact, controls, or residual exposure.

The implementations use version information to associate decisions with the assessed state.

A production deployment should also enforce authorization through authenticated identities, database permissions, and transaction-safe approval processing.

## 9. Python Implementation

The Python file provides an executable risk management simulation using standard-library components.

### 9.1 Domain Modeling

Dataclasses represent:

- `Risk`
- `Control`
- `Review`
- `AuditEvent`
- `RiskPolicy`

Enums define categories, workflow states, treatment strategies, and review decisions.

This reduces inconsistent string-based state management.

### 9.2 Risk Management System

`RiskManagementSystem` maintains:

- Risk register
- Review history
- Audit history
- Risk classification policy

Its methods implement risk registration, control assignment, assessment, treatment planning, review processing, mitigation, and closure.

### 9.3 Validation

Validation covers:

- Missing risk information
- Invalid likelihood and impact
- Duplicate controls
- Invalid effectiveness values
- Invalid review decisions
- Unauthorized self-review
- Invalid workflow transitions
- Missing evidence
- Acceptance above the configured threshold

### 9.4 Reporting and Export

The dashboard calculates risk distribution, overdue items, open risks, escalations, and ongoing reviews.

JSON export creates a report containing risk records, review decisions, and audit events.

The temporary-file replacement approach reduces the possibility of leaving a partially written report.

The implementation is an in-memory simulation. It does not provide multi-user persistence or database transaction isolation.

## 10. JavaScript Implementation

The JavaScript file provides an event-driven model suitable for integration into an asynchronous service.

### 10.1 Event-Driven Architecture

The `RiskReviewEngine` extends Node.js `EventEmitter`.

Important events include:

| Event | Purpose |
|---|---|
| riskRegistered | Indicates creation of a risk |
| riskChanged | Indicates a state or record change |
| reviewCompleted | Indicates a completed review |
| audit | Records an auditable action |

This separates domain operations from reporting and event consumers.

### 10.2 Asynchronous Review Processing

Review submission uses asynchronous execution and a pending-review registry.

The pending-review registry prevents overlapping review operations for the same risk within the process.

This is useful for demonstrating asynchronous workflows, although a distributed deployment requires database locking, unique constraints, or another shared coordination mechanism.

### 10.3 State Management

The implementation uses:

- `Map` for risk and control registries
- `Set`-compatible collection patterns where appropriate
- Frozen policy objects
- Immutable review and audit records
- Explicit workflow states
- Version numbers

The `mutate` operation preserves selected state if an operation fails.

The report is exported using Node.js filesystem promises.

Production services should use transactional persistence rather than treating in-memory rollback as a replacement for database transactions.

## 11. C++17 Implementation

The C++ implementation focuses on a repository-independent risk governance engine.

### 11.1 Domain Structures

The main structures are:

- `Risk`
- `Control`
- `Review`
- `AuditEvent`
- `RiskPolicy`

Enums represent risk categories, status transitions, treatment strategies, and review decisions.

### 11.2 Data Structures

The implementation uses:

| Structure | Purpose |
|---|---|
| `map` | Risk lookup by identifier |
| `vector` | Controls, reviews, and audit events |
| `optional` | Treatment values that may not yet exist |
| `find_if` | Duplicate control detection |

Risk retrieval through an ordered map takes \(O(\log n)\) time.

Control searches take \(O(c)\), where \(c\) is the number of controls attached to a risk.

### 11.3 Governance Enforcement

The engine prevents:

- Invalid risk scores
- Duplicate control identifiers
- Unauthorized independent reviews
- Invalid treatment transitions
- Acceptance above the risk threshold
- Closure without evidence

The implementation also validates score invariants.

It uses standard C++17 facilities and does not require external dependencies.

## 12. Java 17 Implementation

The Java implementation presents an enterprise-oriented service architecture.

### 12.1 Domain Types

Java records represent immutable objects such as:

- `RiskPolicy`
- `Control`
- `Review`
- `AuditEvent`
- `Assessment`

The mutable `Risk` class maintains workflow state and associated controls.

### 12.2 Service Separation

`RiskManagementService` handles risk registration, treatment assignment, control evaluation, workflow transitions, and reporting.

`IndependentReviewService` handles review decisions.

The `ReviewService` interface separates review behavior from the main management service.

This separation makes it possible to replace the review implementation without redesigning the entire domain model.

### 12.3 Enterprise Controls

The implementation includes:

- Independent reviewer validation
- Custom exceptions
- Explicit treatment decisions
- Immutable review records
- Risk versioning
- Unmodifiable reporting collections
- Audit events
- Workflow validation

The model is suitable as a foundation for a larger service application, but its in-memory collections do not provide durable storage, distributed concurrency control, or database-level authorization.

## 13. PostgreSQL Database Architecture

The SQL implementation models the risk management process using relational structures.

### 13.1 Entity Relationships

The principal database relationships are:

    Departments
        |
        v
       Users
        |
        +------ User Roles
        |
        v
       Risks
        |
        +------ Risk Controls ------ Controls
        |
        +------ Risk Reviews
        |             |
        |             +------ Review Comments
        |
        +------ Risk Treatments
        |
        +------ Risk Approvals
        |
        +------ Risk Audit Log

Risk policies and approval requirements define the governance rules used to evaluate records.

### 13.2 Database Integrity

Primary keys identify records.

Foreign keys maintain relationships between risks, owners, controls, reviewers, approvers, and departments.

Check constraints validate:

- Likelihood and impact
- Residual scores
- Risk states
- Treatment strategies
- Control effectiveness
- Review decisions
- Approval decisions

Unique constraints prevent duplicate references and repeated reviewer or approval decisions for the same risk version.

### 13.3 Triggers

The risk metadata trigger updates timestamps and increments the record version.

The audit trigger records risk creation and updates.

The control validation trigger requires implemented controls and testing evidence before they can be marked verified.

These database mechanisms protect integrity even when records are modified through different application entry points.

### 13.4 Functions and Procedures

The database provides four principal processing mechanisms.

| Mechanism | Responsibility |
|---|---|
| `classify_risk` | Determines risk classification |
| `calculate_residual_risk` | Calculates modeled residual exposure |
| `risk_review_eligibility` | Evaluates review and approval conditions |
| `process_risk_review` | Processes an authorized review decision |

The eligibility function considers the current risk version, independent reviews, authorized approvals, residual exposure, and unresolved review comments.

### 13.5 Indexing

Indexes support common operational queries.

The database indexes:

- Risk status
- Risk owner
- Risk category
- Residual score
- Treatment deadlines
- Review history
- Reviewer identity
- Audit history
- Unresolved review comments

These indexes support frequent reporting and workflow operations.

Index selection should be revisited as actual data volumes and query execution plans become available.

## 14. Review Eligibility

Review eligibility is a decision based on multiple governance conditions.

The database example requires:

1. The risk to be under review.
2. Sufficient independent review decisions.
3. An authorized approval.
4. Residual exposure within the configured acceptance threshold.
5. No unresolved review discussions when the policy requires resolution.

The conditions are evaluated together rather than treating a single approval as sufficient.

The example SQL approval requirements table supports different approval thresholds based on residual exposure. A production implementation should connect those requirements directly to the approval evaluation procedure and enforce the configured approval count for each risk.

## 15. Failure Conditions and Edge Cases

The implementations account for several failure scenarios.

| Failure | Expected behavior |
|---|---|
| Invalid likelihood | Reject the assessment |
| Impact outside the scale | Reject the assessment |
| Duplicate control | Reject the assignment |
| Missing control evidence | Exclude the control from modeled reduction |
| Missing review comments | Reject the review |
| Owner attempts self-review | Reject the decision |
| Review submitted in an invalid state | Reject the transition |
| Residual score above acceptance limit | Prevent acceptance |
| Missing closure evidence | Prevent closure |
| Unknown risk identifier | Return an explicit error |
| Invalid treatment deadline | Reject treatment assignment |

A particularly important distinction is between a missing control and a failed control. Neither should be treated as an effective safeguard.

Likewise, a risk marked as accepted should not be interpreted as a risk that no longer exists.

## 16. Security and Audit Considerations

Risk management records may contain sensitive operational, financial, security, and organizational information.

A production deployment should implement:

- Role-based access control
- Strong user authentication
- Separation of duties
- Restricted risk modification permissions
- Restricted approval permissions
- Encrypted communication
- Protected database credentials
- Secure evidence storage
- Audit log access restrictions
- Backup and recovery procedures
- Data retention policies
- Monitoring of privileged operations

Audit records should identify the actual authenticated actor rather than trusting an arbitrary actor name supplied by an application request.

The SQL audit trigger records risk changes, but a production audit architecture should also cover changes to controls, reviews, comments, treatments, approvals, and policy configurations.

For stronger audit assurance, use restricted database privileges and a separately protected audit repository.

## 17. Performance and Operational Limitations

The Python, JavaScript, C++, and Java programs maintain data in memory.

Their primary purpose is to demonstrate risk domain behavior, assessment calculations, validation, and workflow transitions.

The PostgreSQL implementation provides relational persistence and database-level integrity mechanisms.

The current examples use a simplified multiplicative control model. They do not implement probabilistic simulation, Monte Carlo analysis, financial loss distributions, threat-frequency modeling, or advanced quantitative risk estimation.

The examples also do not establish a universal risk scoring standard. Organizations must configure thresholds according to their approved risk appetite and regulatory obligations.

For enterprise deployment, additional requirements include:

- Persistent identity management
- Concurrent transaction handling
- Version-aware approval invalidation
- Formal risk acceptance authority
- Evidence retention
- Policy version management
- Workflow notifications
- Periodic reassessment schedules
- Business continuity integration
- Management reporting

## 18. Practical Interpretation

Risk management is a continuous process rather than a one-time scoring exercise.

An initial assessment identifies the exposure. Control evaluation determines how existing safeguards affect that exposure. Independent review challenges the assumptions and supporting evidence. Treatment planning establishes accountability for reducing or managing the remaining exposure.

Management then determines whether the residual risk is acceptable under the organization's governance framework.

The distinction between assessment, review, treatment, acceptance, and closure is essential.

A risk can have effective controls and still require review. A reviewed risk can still require treatment. A treatment plan can exist without completed mitigation. An accepted risk can continue to require monitoring.

The system models these distinctions through separate domain entities, explicit decisions, controlled state transitions, version tracking, and audit records.
