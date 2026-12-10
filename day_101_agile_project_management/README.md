# Introduction to Agile Project Management

## 1. Agile Project Management

Agile project management is an iterative approach to planning, developing, testing, delivering, and improving products. It emphasizes customer collaboration, adaptability, continuous feedback, working software, and incremental delivery.

Traditional project management commonly organizes work into sequential phases. Agile organizes development into smaller increments that can be inspected and adjusted throughout the project.

Agile does not mean working without planning or documentation. It changes how planning, delivery, feedback, and adaptation are organized.

### 1.1 Agile Manifesto

The Agile Manifesto establishes four fundamental values:

| Value | Meaning |
|---|---|
| Individuals and interactions over processes and tools | Collaboration and communication receive priority. |
| Working software over comprehensive documentation | Functional product increments provide tangible evidence of progress. |
| Customer collaboration over contract negotiation | Continuous stakeholder participation improves product relevance. |
| Responding to change over following a plan | Plans adapt when new information becomes available. |

The values on the right remain important. Agile gives greater emphasis to the values on the left.

### 1.2 Twelve Agile Principles

The twelve principles emphasize:

1. Satisfying customers through early and continuous delivery.
2. Accepting changing requirements, including during development.
3. Delivering working software frequently.
4. Encouraging daily collaboration between business stakeholders and developers.
5. Building projects around motivated individuals.
6. Using direct communication as an effective information-sharing method.
7. Measuring progress through working software.
8. Maintaining a sustainable development pace.
9. Maintaining technical excellence and good design.
10. Maximizing simplicity.
11. Encouraging self-organizing teams.
12. Regularly reflecting on performance and adjusting working practices.

These principles guide decision-making across Agile frameworks.

## 2. Agile Frameworks and Methodologies

Agile is an umbrella approach rather than a single project management methodology.

Different frameworks apply Agile principles through different processes and management structures.

### 2.1 Scrum

Scrum is a lightweight framework for managing complex product development.

It organizes work into fixed-length iterations called Sprints.

A Scrum Team contains three accountabilities:

| Accountability | Responsibility |
|---|---|
| Product Owner | Maximizes product value and manages Product Backlog ordering. |
| Scrum Master | Establishes Scrum effectiveness and helps address impediments. |
| Developers | Create a usable product increment during each Sprint. |

Scrum defines five events:

| Event | Purpose |
|---|---|
| Sprint | Container for all Scrum activities. |
| Sprint Planning | Establishes the Sprint Goal and selects work. |
| Daily Scrum | Inspects progress toward the Sprint Goal and adapts the plan. |
| Sprint Review | Inspects the increment and discusses future adaptations. |
| Sprint Retrospective | Identifies improvements to team effectiveness and quality. |

Scrum also defines three artifacts:

- Product Backlog: An ordered, evolving list of product work.
- Sprint Backlog: The Sprint Goal, selected Product Backlog items, and the delivery plan.
- Increment: The usable, integrated result of completed work.

Each artifact has a corresponding commitment:

| Artifact | Commitment |
|---|---|
| Product Backlog | Product Goal |
| Sprint Backlog | Sprint Goal |
| Increment | Definition of Done |

The implementation models these artifacts through user stories, backlog records, Sprint records, and completion rules.

### 2.2 Kanban

Kanban focuses on visualizing work and controlling its flow.

A Kanban board commonly contains:

`Backlog → Ready → In Progress → Review → Done`

Its important concepts include:

- Work in Progress (WIP): Limits the amount of simultaneous work.
- Flow: Movement of work through the system.
- Lead Time: Time between a request and its delivery.
- Cycle Time: Time between starting and completing work.
- Throughput: Number of completed work items over a defined period.
- Continuous Improvement: Improving workflow based on observed performance.

Kanban does not require fixed-length Sprints or mandatory story-point estimation.

### 2.3 Extreme Programming

Extreme Programming (XP) emphasizes software engineering practices, including:

- Pair programming.
- Test-driven development.
- Continuous integration.
- Refactoring.
- Small releases.
- Collective code ownership.
- Continuous customer feedback.

XP complements iterative project management with strong engineering discipline.

### 2.4 Agile and Traditional Project Management

| Dimension | Traditional approach | Agile approach |
|---|---|---|
| Planning | Primarily upfront | Continuous and adaptive |
| Delivery | Often phase-based | Incremental |
| Requirements | More fixed | Evolving |
| Feedback | Often milestone-based | Frequent |
| Testing | Often concentrated in later phases | Integrated throughout development |
| Change | Managed through formal change processes | Incorporated through reprioritization |
| Progress | Milestones and planned activities | Working increments and outcomes |
| Team organization | Often hierarchical | Encourages self-management |

Neither approach is universally superior. Project complexity, regulatory constraints, organizational structure, and delivery requirements influence methodology selection.

## 3. Product Backlog Management

The Product Backlog is an ordered collection of work required to improve a product.

It can contain:

- Features.
- User stories.
- Defects.
- Technical improvements.
- Research activities.
- Security requirements.
- Infrastructure improvements.

The Product Owner is accountable for effective Product Backlog management.

### 3.1 User Stories

A user story expresses a requirement from the perspective of its intended user.

A common structure is:

`As a [user], I want [capability], so that [benefit].`

Example:

As a banking customer, I want to authenticate securely so that I can access my account information.

A user story should communicate a meaningful outcome rather than merely describe a technical task.

### 3.2 Acceptance Criteria

Acceptance criteria describe conditions that a story must satisfy.

For customer authentication:

- Valid credentials authenticate successfully.
- Invalid credentials are rejected.
- Repeated failed attempts are rate limited.

Acceptance criteria make expected behavior testable.

They are not automatically equivalent to the Definition of Done. Acceptance criteria specify story-level conditions, while the Definition of Done establishes the quality standard applicable to an Increment.

### 3.3 Product Backlog Refinement

Backlog refinement is the ongoing activity of:

1. Clarifying requirements.
2. Breaking down large items.
3. Adding acceptance criteria.
4. Estimating effort.
5. Identifying dependencies.
6. Reordering items.

Refinement helps ensure that upcoming work is sufficiently understood for selection.

### 3.4 Prioritization

The implementations use priority and business value to demonstrate backlog ordering.

| Priority | Meaning |
|---|---|
| Critical | Essential work with an immediate business or operational impact. |
| High | Important work with substantial value. |
| Medium | Useful work with moderate value. |
| Low | Work that can generally be deferred. |

The example ordering first considers priority and then business value.

This is a simplified prioritization policy. Real product decisions can also consider risk, dependencies, regulatory obligations, cost of delay, and uncertainty.

## 4. Agile Estimation and Sprint Capacity

Agile estimation helps teams understand the relative size and complexity of work.

### 4.1 Story Points

Story points are relative estimates rather than direct measurements of time.

They can account for:

- Complexity.
- Effort.
- Technical uncertainty.
- Dependencies.
- Testing requirements.

A team may use a Fibonacci-like sequence:

`1, 2, 3, 5, 8, 13, 21`

A story estimated at eight points is generally considered more substantial than one estimated at three points.

Story points are team-relative. They should not be used as a direct productivity comparison between different teams.

### 4.2 Planning Poker

Planning Poker is a collaborative estimation technique.

Participants independently estimate a story, reveal their estimates, discuss significant differences, and estimate again.

This reduces the influence of a single participant's initial estimate.

### 4.3 Sprint Capacity

Sprint capacity represents the work a team reasonably expects to complete during a Sprint.

The example implementations use a simplified capacity rule:

`Total selected story points <= Sprint capacity`

For example:

| Story | Points |
|---|---:|
| Authentication | 8 |
| Account dashboard | 5 |
| Transaction history | 8 |
| Total | 21 |

A team with a capacity of 20 points cannot select all three stories under the example policy.

Actual Sprint planning also considers availability, holidays, dependencies, technical risk, historical performance, and the Sprint Goal.

## 5. Sprint Lifecycle

A Sprint is a fixed-length period during which the team works toward a Sprint Goal and produces a usable Increment.

The implemented lifecycle is:

`Product Backlog`

`      ↓`

`Sprint Planning`

`      ↓`

`Sprint Execution`

`      ↓`

`Daily Scrum and Continuous Development`

`      ↓`

`Increment and Definition of Done`

`      ↓`

`Sprint Review`

`      ↓`

`Sprint Retrospective`

`      ↓`

`Adapted Product Backlog and Working Practices`

### 5.1 Sprint Planning

Sprint Planning establishes:

- Why the Sprint is valuable.
- What work can be completed.
- How the selected work will be delivered.

The implementation checks:

- Sprint status.
- Story readiness.
- Duplicate allocations.
- Team capacity.
- Existing Sprint assignments.

A Sprint cannot start without selected work.

### 5.2 Sprint Execution

During execution, Developers organize and adapt their work to achieve the Sprint Goal.

The example state transitions are:

`BACKLOG → READY → IN_PROGRESS → REVIEW → DONE`

A review rejection can return a story to `IN_PROGRESS`.

A completed story cannot be reopened through an ordinary state transition. A new change should normally be represented as additional backlog work.

### 5.3 Daily Scrum

The Daily Scrum is a 15-minute event for Developers.

Its purpose is to inspect progress toward the Sprint Goal and adapt the Sprint Backlog.

The implementation records daily remaining work.

These records support burndown analysis, although a numeric remaining-work estimate alone does not represent all aspects of team progress.

### 5.4 Sprint Review

The Sprint Review inspects the outcome of the Sprint with stakeholders.

It supports discussion of:

- Delivered functionality.
- Business value.
- Stakeholder feedback.
- Product changes.
- Future priorities.

The Sprint Review is not merely a formal presentation or an approval meeting.

### 5.5 Sprint Retrospective

The Sprint Retrospective examines how the team worked.

Typical discussion areas include:

- Collaboration.
- Quality.
- Communication.
- Development practices.
- Tools and workflow.
- Impediments.
- Process improvements.

The implementation stores positive observations, improvement areas, and actionable changes.

## 6. Definition of Done and Increment Delivery

The Definition of Done establishes the quality requirements for an Increment.

Typical conditions include:

- Required automated tests pass.
- Acceptance criteria are satisfied.
- Security checks are completed.
- Code meets agreed standards.
- Integration succeeds.
- Documentation is updated where necessary.
- The work is usable and integrated.

The example implementations require every acceptance criterion to be verified before a story can enter `DONE`.

This provides a basic completion control.

A production implementation should also enforce a shared Definition of Done across the applicable product work.

A story marked complete does not necessarily mean the entire Sprint Goal has been achieved. Sprint outcomes and Increment usability must be evaluated separately.

## 7. Agile Performance Measurement

Agile measurement should support planning, transparency, and improvement rather than create individual productivity rankings.

### 7.1 Velocity

Velocity represents the amount of work completed during a Sprint, commonly expressed in story points.

The implemented calculation is:

`Velocity = Sum of completed story points`

Example:

| Sprint | Committed | Completed | Velocity |
|---|---:|---:|---:|
| Sprint 1 | 13 | 13 | 13 |
| Sprint 2 | 18 | 15 | 15 |
| Sprint 3 | 20 | 17 | 17 |

Average velocity:

`(13 + 15 + 17) / 3 = 15`

This provides a historical planning reference.

Velocity is not a universal productivity metric and should not be compared across teams using different estimation practices.

### 7.2 Burndown Chart

A Sprint Burndown Chart displays remaining work over time.

The vertical axis represents remaining work, while the horizontal axis represents time.

A downward trend generally indicates decreasing remaining work.

The ideal line provides a reference for the planned reduction of work.

Actual progress can differ because of:

- New information.
- Changed estimates.
- Newly discovered work.
- Blockers.
- Defects.
- Changes in Sprint scope.

### 7.3 Other Useful Agile Metrics

| Metric | Purpose |
|---|---|
| Lead Time | Measures request-to-delivery time. |
| Cycle Time | Measures active work duration. |
| Throughput | Measures completed work items. |
| Escaped Defects | Tracks defects identified after delivery. |
| Sprint Goal Achievement | Evaluates whether the Sprint Goal was achieved. |
| Cumulative Flow | Shows work distribution across workflow states. |
| Work in Progress | Shows simultaneous unfinished work. |

Metrics should be interpreted together rather than in isolation.

## 8. Python Implementation

The Python implementation models Agile project execution using an object-oriented domain design.

### 8.1 Main Components

| Component | Responsibility |
|---|---|
| `UserStory` | Stores story details and controls status transitions. |
| `ProductBacklog` | Maintains stories and prioritizes backlog items. |
| `Sprint` | Represents Sprint dates, capacity, and selected stories. |
| `AgileProject` | Coordinates project operations and workflow. |
| `AgileEvent` | Records important project events. |

### 8.2 Data Structures

The implementation uses dictionaries for indexed story and Sprint retrieval.

Lists maintain event history, daily work snapshots, and retrospective records.

Dataclasses provide structured domain objects.

Enums restrict priority and workflow values to recognized states.

### 8.3 Validation

The application validates:

- Story titles.
- Descriptions.
- Acceptance criteria.
- Story-point estimates.
- Business values.
- Sprint capacity.
- Duplicate story allocation.
- Workflow transitions.
- Definition of Done.

Custom exceptions distinguish validation failures, capacity violations, and workflow errors.

### 8.4 Persistence

The `save()` method serializes a project snapshot to JSON.

It writes to a temporary file before replacing the destination file, reducing the risk of partially written snapshots.

This is a local demonstration mechanism rather than a transactional multi-user persistence system.

### 8.5 Performance

Dictionary-based identifier lookup provides expected constant-time retrieval.

Backlog sorting requires approximately `O(n log n)` time for `n` stories.

Sprint metrics require time proportional to the number of selected stories.

A larger implementation should introduce database persistence, transactional updates, and event-history pagination.

## 9. JavaScript Implementation

The JavaScript implementation emphasizes asynchronous event handling and workflow coordination.

### 9.1 Event-Driven Architecture

The `EventBus` maintains subscriptions using a Map of event names and Sets of listeners.

Events communicate important project changes.

Examples include:

- `story.completed`
- `sprint.started`
- `story.created`

Listeners are executed asynchronously using Promises.

`Promise.allSettled()` captures individual listener failures without immediately stopping the remaining listeners.

### 9.2 Structured State

The implementation uses:

- Classes for domain entities.
- Maps for backlog and Sprint storage.
- Sets for verified acceptance criteria.
- Frozen objects for event records.
- Promises for asynchronous notifications.

The state machine prevents invalid story transitions.

### 9.3 Reporting

The reporting mechanism produces a structured JSON document containing:

- Project details.
- Product backlog.
- Sprint metrics.
- Average velocity.
- Sprint reviews.
- Retrospectives.

File creation uses exclusive mode to avoid unintentionally replacing an existing report.

### 9.4 Engineering Considerations

The event-driven approach separates core workflow operations from notifications.

Production applications should consider:

- Durable event storage.
- Retry policies.
- Idempotent event processing.
- Authorization.
- Event ordering.
- Transaction boundaries.
- Concurrent updates.

An in-memory event bus does not provide distributed event delivery guarantees.

## 10. C++17 Implementation

The C++ implementation demonstrates a strongly typed Agile workflow engine using standard-library data structures.

### 10.1 Domain Modeling

The primary structures are:

- `UserStory`
- `Sprint`
- `SprintMetrics`
- `AgileProject`

Enums represent priorities, story states, and Sprint states.

Custom exceptions distinguish validation, workflow, and capacity failures.

### 10.2 Data Management

The implementation uses `std::map` to maintain indexed project records.

Vectors store Sprint selections and burndown observations.

Sets provide duplicate detection and acceptance-criteria validation.

STL algorithms support sorting, searching, aggregation, and collection comparisons.

### 10.3 Workflow Integrity

The project engine validates all selected stories before starting a Sprint.

This reduces the possibility of partial workflow updates.

Story transitions are explicitly checked before state changes.

The Definition of Done is enforced through a comparison between required and verified criteria.

### 10.4 Complexity

| Operation | Approximate complexity |
|---|---|
| Story lookup | `O(log n)` |
| Sprint lookup | `O(log s)` |
| Backlog sorting | `O(n log n)` |
| Story selection validation | Depends on selected stories and active Sprint allocations |
| Sprint metrics | `O(k log n)` with map-based story lookup |

Here, `n` is the number of stories, `s` is the number of Sprints, and `k` is the number of selected stories.

The implementation prioritizes explicit domain rules and predictable resource use.

## 11. Java 17 Implementation

The Java implementation adopts an enterprise-oriented service architecture.

### 11.1 Domain Types

The principal types are:

| Type | Function |
|---|---|
| `UserStory` | Immutable representation of a user story. |
| `Sprint` | Immutable representation of Sprint state. |
| `SprintMetrics` | Structured reporting output. |
| `AgileEvent` | Project event record. |
| `Retrospective` | Structured improvement record. |
| `SprintPolicy` | Interface for capacity policies. |
| `AgileProjectService` | Application-level workflow coordination. |

Java records reduce repetitive data-model code.

Immutable lists and copied collections help prevent unintended external modification of domain data.

### 11.2 Policy-Based Design

`SprintPolicy` separates capacity validation from project workflow.

`StandardSprintPolicy` implements the standard capacity rule.

This design allows alternative policies to be introduced without changing the principal Sprint service operations.

### 11.3 Service Responsibilities

The service coordinates:

- Story creation.
- Backlog ordering.
- Sprint planning.
- Sprint activation.
- Story assignment.
- Completion validation.
- Daily Scrum records.
- Sprint completion.
- Review records.
- Retrospectives.
- Velocity reporting.

### 11.4 Enterprise Considerations

The example maintains state in memory.

An enterprise deployment would normally introduce:

- Repository interfaces.
- Database transactions.
- Authentication and authorization.
- Role-based access controls.
- Audit retention.
- Concurrent modification controls.
- API validation.
- Integration testing.
- Database-backed event records.

The immutable domain objects help clarify state changes, but persistence and concurrency controls remain separate architectural responsibilities.

## 12. PostgreSQL Relational Implementation

The PostgreSQL implementation provides a relational model for Agile project management.

### 12.1 Database Structure

The principal relationships are:

`Team Members`

`      ↓`

`Projects → Project Members`

`      ↓`

`User Stories → Acceptance Criteria`

`      ↓`

`Sprints → Sprint Stories`

`      ↓`

`Daily Scrum`

`      ↓`

`Sprint Reviews and Retrospective Actions`

`      ↓`

`Agile Events`

### 12.2 Relational Integrity

Primary keys uniquely identify records.

Foreign keys preserve relationships between projects, members, stories, and Sprints.

Unique constraints prevent duplicate project membership, Sprint names, and story allocations within the same Sprint.

Check constraints enforce valid numerical values, required text, and consistent completion metadata.

### 12.3 Triggers

The database implements two important trigger mechanisms.

**Story audit trigger**

`trg_story_audit` records story creation and state changes in `agile_events`.

**Story transition trigger**

`trg_validate_story_transition` rejects invalid state changes and verifies the Definition of Done before completion.

The daily Scrum trigger prevents remaining-work observations from exceeding the valid unfinished commitment.

### 12.4 Stored Procedures

The database provides three main workflow procedures:

| Procedure | Function |
|---|---|
| `plan_sprint` | Validates Sprint allocation and capacity. |
| `start_sprint` | Activates a planned Sprint and starts selected stories. |
| `complete_sprint` | Changes an active Sprint to completed. |

The `verify_acceptance_criterion` function records criterion verification and checks project membership.

### 12.5 Reporting Views

The database defines:

- `prioritized_product_backlog`
- `sprint_velocity_report`
- `open_retrospective_actions`

These views provide reusable reporting structures.

Additional SQL queries demonstrate backlog retrieval, incomplete acceptance-criteria detection, Sprint capacity validation, velocity aggregation, burndown calculations, and event-history retrieval.

### 12.6 Database Performance

Indexes support common queries involving:

- Project and story status.
- Backlog priority.
- Assigned developers.
- Sprint status.
- Sprint dates.
- Event chronology.
- Open retrospective actions.

Composite indexes are useful when query filters match their leading columns.

Index selection should be reviewed against actual query plans and workload characteristics.

### 12.7 Transactional Integrity

PostgreSQL transactions protect related operations.

For example, Sprint activation modifies story states and Sprint status within the same transaction.

If a procedure raises an uncaught exception, its transaction cannot commit partially.

The failure demonstration uses a nested exception block to capture an expected planning failure while preserving the surrounding transaction.

The schema provides workflow integrity controls, but production deployments should also apply database roles, least-privilege permissions, and stronger authorization checks.

## 13. Important Agile Distinctions

The following concepts are related but have different responsibilities.

| Concept | Primary responsibility |
|---|---|
| Agile | Values and principles for adaptive product development. |
| Scrum | Framework for organizing iterative product development. |
| Sprint | Fixed-length development period. |
| Product Backlog | Ordered collection of product work. |
| Sprint Backlog | Selected Sprint work and delivery plan. |
| User Story | User-oriented description of a requirement. |
| Acceptance Criteria | Conditions that establish story-level acceptance. |
| Definition of Done | Shared quality standard for an Increment. |
| Story Points | Relative estimation of work. |
| Velocity | Historical amount of completed estimated work. |
| Sprint Review | Inspection of the Increment and product adaptation. |
| Sprint Retrospective | Inspection and improvement of team effectiveness. |
| Kanban | Method for managing and improving workflow. |
| XP | Engineering practices supporting high-quality iterative delivery. |

A Product Backlog is not a Sprint Backlog. A Sprint Review is not a Sprint Retrospective. Acceptance criteria are not the complete Definition of Done. Velocity is not an individual productivity score.

These distinctions support correct application of Agile practices.

## 14. Practical Limitations and Governance

The implementations are educational domain models, not complete commercial project management platforms.

They intentionally simplify several organizational concerns.

### 14.1 Simplified Estimation

Story points are treated as integer values.

Actual teams may use different estimation methods and may revise estimates as they learn more about the work.

### 14.2 Simplified Capacity

Capacity is represented by a single numeric limit.

Real Sprint planning involves team availability, technical uncertainty, dependencies, and historical performance.

### 14.3 Simplified Workflow

The examples implement a common story lifecycle.

Actual organizations may use different development, testing, security, and deployment states.

### 14.4 Security

Project management data can contain confidential product requirements and operational information.

Production systems should implement:

- Authentication.
- Role-based authorization.
- Input validation.
- Audit trails.
- Secure data storage.
- Access logging.
- Backup and recovery.
- Retention policies.

### 14.5 Concurrent Operations

The examples primarily use in-memory execution or database transaction controls.

Multi-user systems require explicit handling of simultaneous updates, duplicate requests, conflicting assignments, and stale data.

### 14.6 Measurement Limitations

Velocity and burndown are planning and transparency tools.

They do not independently establish business value, product quality, customer satisfaction, or team effectiveness.

Agile governance should combine quantitative measurements with stakeholder feedback, product outcomes, technical quality, and continuous improvement.
