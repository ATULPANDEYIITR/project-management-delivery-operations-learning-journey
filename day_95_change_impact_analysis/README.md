# Change Impact Analysis

## 1. Introduction

Change Impact Analysis (CIA) is a structured process for identifying and evaluating the consequences of a proposed modification to a software system, infrastructure environment, database, application interface, or business process.

A change can affect more than the component being modified. Other components may consume its interfaces, depend on its data structures, share its infrastructure, or rely on its operational behavior.

Change Impact Analysis identifies these relationships before implementation so that engineering teams can estimate the scope of work, identify risks, determine required tests, allocate responsibilities, and plan implementation.

The project implements a dependency-based analysis system in Python, JavaScript, C++17, Java 17, and PostgreSQL.

## 2. Core Concepts

### 2.1 Change Request

A change request describes a proposed modification.

Its principal attributes are:

| Attribute | Description |
|---|---|
| Change ID | Unique change reference |
| Description | Explanation of the proposed modification |
| Change type | Technical category of the modification |
| Affected components | Components directly modified |
| Severity | Consequence scale from 1 to 10 |
| Probability | Estimated likelihood of the associated risk |
| Breaking change | Indicates potential incompatibility |
| Status | Current analysis workflow state |

The change request represents a proposal. It does not represent the completed implementation or the actual state of the production system.

### 2.2 System Components

A component is an identifiable element of a larger system.

Examples include:

- Databases
- Authentication services
- Application programming interfaces
- Frontend applications
- Backend services
- Infrastructure resources
- Analytics platforms
- Notification services

Each component has an identifier, name, owner, criticality classification, dependencies, and estimated recovery time.

Component ownership identifies the team responsible for investigating or validating the affected element.

### 2.3 Dependency Relationships

A dependency relationship describes how one component relies on another.

For example:

    Customer Web Application
              |
              v
          Customer API
              |
              v
     Authentication Service
              |
              v
       Customer Database

If the database changes, the authentication service may require modification or validation. The Customer API may also be affected, followed by applications and services consuming the API.

Dependency analysis therefore examines both direct and indirect relationships.

### 2.4 Direct and Indirect Impact

**Direct impact** occurs when a component is explicitly included in the change scope.

**Indirect impact** occurs when another component depends on an affected component.

Consider this dependency graph:

    Database
       |
       +---- Authentication
       |          |
       |          +---- Customer Web
       |
       +---- Customer API
                  |
                  +---- Billing
                  |
                  +---- Notifications

A database modification directly affects the database and can indirectly affect authentication, the API, billing, notifications, and the web application.

The analysis must distinguish the original modification from its propagated consequences.

## 3. Dependency Graph Analysis

### 3.1 Graph Representation

The implementations represent dependencies using a directed graph.

If component A depends on component B, the relationship is:

    A -> B

For impact propagation, traversal follows the reverse relationship.

If B changes, all components that depend on B become potential impact candidates.

The reverse dependency graph can be represented as:

    Changed Component
          |
          v
    Direct Dependents
          |
          v
    Indirect Dependents
          |
          v
    Further Dependents

### 3.2 Breadth-First Search

Breadth-First Search (BFS) identifies reachable dependent components and calculates their shortest dependency distance.

The distance represents the number of dependency relationships separating a changed component from an affected component.

| Distance | Meaning |
|---:|---|
| 0 | Directly modified component |
| 1 | Direct dependent |
| 2 | Second-level dependent |
| 3 | Third-level dependent |

For a graph with V vertices and E edges, BFS has a time complexity of O(V + E) and a space complexity of O(V).

BFS is appropriate because the analysis requires reachability and shortest unweighted dependency distances rather than exhaustive enumeration of every possible path.

### 3.3 Cycle Detection

Circular dependencies can produce confusing or unreliable impact relationships.

For example:

    Component A -> Component B
    Component B -> Component C
    Component C -> Component A

All implementations validate the dependency graph and reject circular relationships.

Python, JavaScript, and Java use depth-first traversal. C++17 uses recursive graph traversal. PostgreSQL validates dependency insertions using recursive SQL.

## 4. Risk Evaluation

Finding affected components is not sufficient. The analysis must also estimate their relative risk.

The implementations use a transparent scoring model.

### 4.1 Risk Score

The model is:

\[
R = \min(100, S \times 10 \times P \times W
\times C \times B \times D)
\]

Where:

| Variable | Meaning |
|---|---|
| R | Risk prioritization score |
| S | Change severity |
| P | Estimated probability |
| W | Component criticality weight |
| C | Change category multiplier |
| B | Breaking-change multiplier |
| D | Dependency proximity factor |

The criticality weights are:

| Criticality | Weight |
|---|---:|
| LOW | 1.0 |
| MEDIUM | 1.5 |
| HIGH | 2.0 |
| CRITICAL | 3.0 |

The dependency proximity factor is:

\[
D = \frac{1}{1+d}
\]

Here, d is the shortest dependency distance.

Sensitive database and security changes receive a category multiplier of 1.2. Breaking changes receive a multiplier of 1.25.

### 4.2 Impact Classification

| Score | Impact level |
|---:|---|
| Greater than 0 and below 25 | LOW |
| 25 to below 45 | MEDIUM |
| 45 to below 70 | HIGH |
| 70 to 100 | CRITICAL |

These thresholds are configurable engineering policy choices, not universal industry standards.

### 4.3 Interpretation

A database modification with high severity and a high probability of causing problems may affect several critical services.

The database itself may receive the highest score because it is directly modified and has high business criticality.

An indirectly affected component receives a lower proximity factor.

This does not mean indirect components are safe. A low numerical score does not replace technical investigation, integration testing, security assessment, or business-owner review.

The score is intended to prioritize investigation, not predict failure with statistical certainty.

## 5. Python Implementation

The Python implementation provides a complete repository-style dependency analysis workflow.

### Main structures

| Structure | Responsibility |
|---|---|
| `Component` | Represents a system component |
| `ChangeRequest` | Defines a proposed change |
| `DependencyGraph` | Stores and validates dependencies |
| `ImpactAnalyzer` | Evaluates affected components |
| `ImpactResult` | Stores component-level assessment |
| `ChangeImpactWorkflow` | Coordinates execution and reporting |

### Implemented mechanisms

- Dataclasses for structured domain records.
- Enums for change categories and impact levels.
- Dictionaries and sets for graph representation.
- Reverse dependency indexing.
- Breadth-first dependency traversal.
- Circular dependency detection.
- Risk scoring and classification.
- Validation of change attributes.
- JSON report serialization.
- File persistence with overwrite protection.
- Assertions for testing expected behavior.

The example modifies the customer database schema and calculates the resulting impact across the connected services.

The report identifies affected components, risk levels, dependency distances, explanations, and responsible teams.

The implementation uses only standard-library modules.

## 6. JavaScript Implementation

The JavaScript implementation adopts an event-driven architecture.

Its primary purpose is to model change analysis as an asynchronous operational process rather than only a synchronous calculation.

### Main structures

| Structure | Responsibility |
|---|---|
| `DependencyGraph` | Maintains component relationships |
| `RiskPolicy` | Calculates risk scores |
| `ValidationTask` | Represents an asynchronous validation operation |
| `ChangeImpactEngine` | Coordinates analysis and events |
| `ValidationError` | Represents invalid operations |

### Event-driven behavior

The engine publishes events when analysis finishes.

Two events are implemented:

- `analysisCompleted`
- `criticalImpactDetected`

Consumers can subscribe to these events and respond to analysis results.

For example, a critical-impact event can initiate an operational notification or a request for additional investigation.

### Asynchronous validation

Validation tasks execute using asynchronous functions and `Promise.all()`.

This permits independent validation operations to run concurrently.

Each task produces a separate result:

- PASSED
- FAILED
- ERROR

A failed validation is distinguishable from an execution error.

The implementation also stores analysis reports in a private history map and rejects duplicate change identifiers.

This architecture can be extended to connect change analysis with deployment pipelines, automated test systems, notification services, and engineering dashboards.

## 7. C++17 Implementation

The C++17 implementation emphasizes efficient graph processing and explicit domain modeling.

### Main structures

| Structure | Responsibility |
|---|---|
| `Component` | Component definition |
| `ChangeRequest` | Change specification |
| `ImpactRecord` | Assessment result |
| `DependencyGraph` | Dependency graph management |
| `ImpactEngine` | Risk calculation and reporting |

### Engineering decisions

The graph uses:

- `unordered_map` for component lookup.
- `vector` for dependency relationships.
- `queue` for BFS traversal.
- `map` for ordered analysis results.
- STL algorithms for result sorting.

The implementation validates dependency references before analysis.

Risk results are sorted in descending order, ensuring that the highest-priority components appear first.

Exceptions represent invalid component definitions, missing dependencies, circular relationships, and invalid change requests.

The implementation is suitable for studying graph algorithms and the management of large component inventories.

For very large systems, iterative cycle detection, memory-efficient adjacency structures, incremental graph updates, and cached reachability indexes may be appropriate.

## 8. Java 17 Implementation

The Java implementation uses an enterprise-oriented service architecture.

It separates domain definitions, dependency processing, risk evaluation, workflow state, and application services.

### Main domain types

| Type | Responsibility |
|---|---|
| `Component` | Immutable component record |
| `ChangeRequest` | Immutable change record |
| `ImpactAssessment` | Component-level impact |
| `AnalysisReport` | Analysis output |
| `AnalysisPolicy` | Risk calculation configuration |
| `ChangeRegistry` | Change lifecycle management |
| `ImpactAnalysisService` | Analysis orchestration |

### Policy-based evaluation

The `RiskEvaluator` interface separates risk evaluation from the analysis service.

`PolicyRiskEvaluator` implements the scoring rules using an explicit policy object.

This separation makes it possible to introduce alternative policies without modifying the dependency graph or the analysis workflow.

### State management

The enterprise model defines the following change states:

    SUBMITTED
        |
        v
    ANALYZING
       / \
      v   v
  ANALYZED REJECTED
      |
      v
  COMPLETED

Invalid state transitions are rejected.

The service also handles analysis failures by moving an active analysis into the rejected state.

Immutable records and defensive collection copies reduce unintended changes to domain data.

The implementation demonstrates how change impact processing can be integrated into an enterprise application with explicit domain boundaries and controlled state transitions.

## 9. PostgreSQL Implementation

The database implementation provides a relational representation of change analysis.

### 9.1 Database Relationships

The principal relationships are:

    Repositories
         |
         v
      Components
         |
         v
   Component Dependencies

    Repositories
         |
         v
   Change Requests
         |
         v
     Change Scope
         |
         v
    Analysis Runs
         |
         v
 Impact Assessments
         |
         v
  Validation Results

Validation tasks are associated with repositories and the components they cover.

### 9.2 Main Tables

| Table | Purpose |
|---|---|
| `repositories` | Stores repository and system ownership |
| `components` | Stores component metadata |
| `component_dependencies` | Stores dependency relationships |
| `change_requests` | Stores proposed changes |
| `change_scope` | Identifies directly changed components |
| `analysis_runs` | Records individual analysis executions |
| `impact_assessments` | Stores component-level impact results |
| `validation_tasks` | Defines required validation activities |
| `task_component_scope` | Maps tasks to relevant components |
| `validation_results` | Stores execution outcomes |

### 9.3 Referential Integrity

Primary keys identify records.

Foreign keys enforce valid relationships between repositories, components, changes, analyses, and validation tasks.

Unique constraints prevent duplicate component relationships and duplicate task results for the same analysis.

Check constraints validate severity, probability, dependency distance, recovery time, and risk scores.

Triggers enforce repository consistency and valid change-state transitions.

### 9.4 Recursive SQL

The impact-analysis procedure uses a recursive common table expression.

The recursive query begins with directly changed components and follows reverse dependencies to discover indirect impacts.

The resulting distances are grouped using `MIN(distance)` so that each component receives its shortest dependency distance.

The recursive traversal has a maximum depth of 100.

The procedure then:

1. Locks the change request.
2. Validates its state and scope.
3. Creates an analysis record.
4. Discovers affected components.
5. Calculates component-level risk.
6. Creates impact assessment records.
7. Associates relevant validation tasks.
8. Updates analysis counts.
9. Changes the request state to ANALYZED.

The analysis runs inside the caller's transaction.

### 9.5 Database Reporting

The SQL script includes queries for:

- Latest analysis records.
- Detailed component impact.
- Team-level investigation workload.
- Risk distribution.
- Validation task status.
- Recursive dependency exploration.
- Changes without defined scope.
- Historical component risk.

The reporting views provide reusable access to analysis results.

## 10. Validation and Testing

Validation is essential because an incorrect dependency model can produce an incomplete or misleading impact report.

The five implementations address different validation requirements.

| Validation | Purpose |
|---|---|
| Unique component identifiers | Prevent identity conflicts |
| Dependency existence | Prevent references to missing components |
| Cycle detection | Reject circular relationships |
| Severity validation | Enforce the supported severity range |
| Probability validation | Restrict probability to 0 through 1 |
| Change scope validation | Require at least one directly changed component |
| Risk bounds | Restrict scores to the supported range |
| State validation | Prevent invalid workflow transitions |
| Duplicate protection | Avoid duplicate analysis operations |

The sample tests verify dependency traversal, risk ordering, invalid inputs, and graph integrity.

The PostgreSQL implementation adds database-level constraints and transactional processing.

## 11. Practical Change Impact Workflow

A realistic engineering workflow follows this sequence:

| Stage | Activity | Output |
|---|---|---|
| 1 | Register the proposed change | Change request |
| 2 | Identify directly modified components | Change scope |
| 3 | Retrieve dependency relationships | Dependency graph |
| 4 | Calculate direct and indirect impacts | Affected component list |
| 5 | Evaluate component criticality and risk | Risk classifications |
| 6 | Identify responsible teams | Ownership assignments |
| 7 | Determine required validation activities | Validation plan |
| 8 | Execute tests and reviews | Validation results |
| 9 | Reassess unresolved risks | Updated impact assessment |
| 10 | Record the final change outcome | Change history |

A change should not be considered operationally ready merely because its impact analysis has completed.

The analysis identifies potential consequences. Validation activities provide evidence about whether those consequences have been adequately addressed.

## 12. Limitations and Engineering Considerations

### 12.1 Dependency Completeness

The accuracy of impact analysis depends on the completeness of the dependency inventory.

Undocumented API consumers, external services, manual operational processes, and shared infrastructure may be missing from the graph.

An incomplete graph produces an incomplete impact assessment.

### 12.2 Dynamic Dependencies

Some dependencies exist only during runtime.

Examples include dynamically selected services, configuration-driven integrations, event subscriptions, and externally managed resources.

A static dependency graph cannot reliably discover all such relationships.

Runtime telemetry and deployment metadata can improve the dependency inventory.

### 12.3 Risk Model Limitations

The risk formula is deterministic and rule-based.

It does not learn from historical incidents, production failures, or observed deployment outcomes.

Its weights and thresholds require calibration against organizational experience.

A risk score should not be interpreted as a measured probability of system failure.

### 12.4 Database Concurrency

Concurrent changes can modify dependency relationships while an analysis is executing.

Production implementations should define consistent snapshot behavior and dependency-version tracking.

The SQL procedure locks an individual change request but does not establish a complete organization-wide dependency snapshot.

### 12.5 Large-Scale Performance

For a graph containing V components and E dependency relationships, BFS requires O(V + E) time.

Repeated full-graph analysis may become expensive when many changes occur simultaneously.

Potential improvements include:

- Incremental dependency updates.
- Cached reverse dependency indexes.
- Component-level analysis partitions.
- Versioned dependency snapshots.
- Background processing.
- Analysis result retention policies.

### 12.6 Security and Auditability

Change descriptions, dependency information, infrastructure details, and ownership records may contain sensitive organizational information.

Production systems should enforce:

- Role-based database permissions.
- Least-privilege access.
- Authenticated change submissions.
- Audit logging.
- Protected analysis history.
- Secure report storage.
- Input validation.
- Controlled access to technical dependency maps.

The PostgreSQL sample establishes relational integrity but does not implement a complete enterprise identity or authorization system.

## 13. Cross-Language Implementation Comparison

| Dimension | Python | JavaScript | C++17 | Java 17 | PostgreSQL |
|---|---|---|---|---|---|
| Primary focus | Workflow simulation | Event-driven processing | Graph engine | Enterprise service architecture | Persistent relational model |
| Graph representation | Dictionaries and sets | Maps and sets | STL containers | Collections | Relational edges |
| Traversal | BFS | BFS | BFS | BFS | Recursive CTE |
| Risk evaluation | Analyzer class | Policy class | Engine class | Policy interface | SQL function |
| Validation | Exceptions and assertions | Custom errors | Exceptions | Domain validation | Constraints and triggers |
| Concurrency model | Synchronous execution | Async tasks | Sequential execution | Service-oriented processing | Transactions |
| Reporting | JSON | Structured objects | Console report | Immutable report records | Views and queries |
| State management | Workflow execution | Event history | Explicit analysis results | State-transition registry | Enum-based states |

## 14. Expected Execution Results

All five implementations use a customer-platform scenario containing:

- Customer Database
- Authentication Service
- Customer API
- Billing Service
- Customer Web Application
- Analytics Platform
- Notification Service

The primary scenario modifies the customer database with a breaking schema change.

The analysis identifies the database as directly affected and the dependent services as indirect impact candidates.

The output ranks components according to their calculated risk scores and identifies their responsible teams.

The implementations are independent demonstrations of the same change impact analysis problem. Their scoring policies and domain structures are deliberately aligned so that the results can be compared while each language demonstrates a distinct engineering approach.
