import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * Enterprise Scope Change Management System
 *
 * Java 17
 *
 * Provides:
 * - Scope baseline management
 * - Change request lifecycle
 * - Impact assessments
 * - Approval policies
 * - Role-based authorization
 * - Dependency validation
 * - Baseline version control
 * - Audit events
 * - Transaction-like implementation
 */

public class ScopeManagement {

    enum ChangeType {
        ADDITION, MODIFICATION, REMOVAL
    }

    enum Status {
        SUBMITTED,
        UNDER_REVIEW,
        APPROVED,
        REJECTED,
        IMPLEMENTING,
        COMPLETED,
        WITHDRAWN
    }

    enum Risk {
        LOW, MEDIUM, HIGH, CRITICAL
    }

    enum Decision {
        APPROVE, REJECT
    }

    enum Role {
        PROJECT_MANAGER,
        TECHNICAL_LEAD,
        SPONSOR,
        FINANCE_MANAGER,
        RISK_OFFICER
    }

    static class ScopeException extends RuntimeException {
        ScopeException(String message) {
            super(message);
        }
    }

    static class AuthorizationException extends ScopeException {
        AuthorizationException(String message) {
            super(message);
        }
    }

    static class ValidationException extends ScopeException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class TransitionException extends ScopeException {
        TransitionException(String message) {
            super(message);
        }
    }

    static void requireText(String value, String field) {
        if (value == null || value.isBlank()) {
            throw new ValidationException(field + " is required.");
        }
    }

    static double requireNonNegative(double value, String field) {
        if (!Double.isFinite(value) || value < 0) {
            throw new ValidationException(
                field + " must be a non-negative finite number."
            );
        }
        return value;
    }

    record ScopeItem(
        String id,
        String name,
        String deliverable,
        List<String> acceptanceCriteria,
        Set<String> dependencies
    ) {
        ScopeItem {
            requireText(id, "Item ID");
            requireText(name, "Item name");
            requireText(deliverable, "Deliverable");

            acceptanceCriteria = List.copyOf(acceptanceCriteria);
            dependencies = Set.copyOf(dependencies);

            if (acceptanceCriteria.isEmpty()) {
                throw new ValidationException(
                    "Acceptance criteria are required."
                );
            }

            acceptanceCriteria.forEach(
                criterion -> requireText(criterion, "Acceptance criterion")
            );
        }
    }

    record ImpactAssessment(
        double cost,
        int scheduleDays,
        int resources,
        Risk risk,
        String technicalImpact,
        String operationalImpact
    ) {
        ImpactAssessment {
            requireNonNegative(cost, "Cost");
            requireText(risk == null ? null : risk.name(), "Risk");
            requireText(technicalImpact, "Technical impact");
            requireText(operationalImpact, "Operational impact");

            if (scheduleDays < 0 || resources < 0) {
                throw new ValidationException(
                    "Schedule and resource values cannot be negative."
                );
            }
        }
    }

    record Approval(
        String actor,
        Decision decision,
        String reason,
        Instant timestamp
    ) {}

    record AuditEvent(
        String actor,
        String action,
        String details,
        Instant timestamp,
        int baselineVersion
    ) {}

    record Policy(
        double maximumCost,
        int maximumScheduleDays,
        int minimumApprovals,
        Set<String> criticalRiskApprovers
    ) {
        Policy {
            requireNonNegative(maximumCost, "Maximum cost");

            if (maximumScheduleDays < 0 || minimumApprovals < 1) {
                throw new ValidationException("Invalid policy limits.");
            }

            criticalRiskApprovers = Set.copyOf(criticalRiskApprovers);
        }
    }

    static class ScopeBaseline {
        private final int version;
        private final Map<String, ScopeItem> items;
        private final String approvedBy;
        private final Instant createdAt;

        ScopeBaseline(
            int version,
            Map<String, ScopeItem> items,
            String approvedBy
        ) {
            if (version < 1 || items.isEmpty()) {
                throw new ValidationException("Invalid scope baseline.");
            }

            this.version = version;
            this.items = Collections.unmodifiableMap(
                new LinkedHashMap<>(items)
            );
            this.approvedBy = approvedBy;
            this.createdAt = Instant.now();
        }

        int version() {
            return version;
        }

        Map<String, ScopeItem> items() {
            return items;
        }

        String approvedBy() {
            return approvedBy;
        }

        Instant createdAt() {
            return createdAt;
        }
    }

    static class ChangeRequest {
        final String id;
        final String title;
        final String description;
        final String requester;
        final String affectedItem;
        final ChangeType type;
        final ScopeItem proposedItem;
        final int baseVersion;

        Status status = Status.SUBMITTED;
        ImpactAssessment impact;

        final Map<String, Approval> approvals = new LinkedHashMap<>();
        final List<String> history = new ArrayList<>();

        ChangeRequest(
            String title,
            String description,
            String requester,
            String affectedItem,
            ChangeType type,
            ScopeItem proposedItem,
            int baseVersion
        ) {
            this.id = UUID.randomUUID().toString();
            this.title = title;
            this.description = description;
            this.requester = requester;
            this.affectedItem = affectedItem;
            this.type = type;
            this.proposedItem = proposedItem;
            this.baseVersion = baseVersion;
        }
    }

    interface ScopePolicy {
        List<String> evaluate(ChangeRequest request);
    }

    static class StandardScopePolicy implements ScopePolicy {
        private final Policy policy;

        StandardScopePolicy(Policy policy) {
            this.policy = policy;
        }

        @Override
        public List<String> evaluate(ChangeRequest request) {
            List<String> failures = new ArrayList<>();

            if (request.impact == null) {
                return List.of("Impact assessment is missing.");
            }

            if (request.impact.cost() > policy.maximumCost()) {
                failures.add("Change cost exceeds policy.");
            }

            if (
                request.impact.scheduleDays() >
                policy.maximumScheduleDays()
            ) {
                failures.add("Schedule extension exceeds policy.");
            }

            if (
                request.impact.risk() == Risk.CRITICAL &&
                policy.criticalRiskApprovers().isEmpty()
            ) {
                failures.add("Critical risk has no designated approver.");
            }

            return failures;
        }
    }

    static class ScopeService {

        private static final Map<Status, Set<Status>> TRANSITIONS =
            createTransitions();

        private final String projectName;
        private final double projectBudget;
        private final Policy policy;
        private final ScopePolicy evaluator;

        private final Map<String, Role> users = new HashMap<>();
        private final Map<String, ChangeRequest> requests =
            new LinkedHashMap<>();

        private final List<ScopeBaseline> baselines =
            new ArrayList<>();

        private final List<AuditEvent> audit =
            new ArrayList<>();

        ScopeService(
            String projectName,
            double projectBudget,
            Policy policy,
            List<ScopeItem> initialItems
        ) {
            requireText(projectName, "Project name");
            requireNonNegative(projectBudget, "Project budget");

            if (projectBudget == 0 || initialItems.isEmpty()) {
                throw new ValidationException(
                    "Project budget and initial scope must be positive."
                );
            }

            this.projectName = projectName;
            this.projectBudget = projectBudget;
            this.policy = policy;
            this.evaluator = new StandardScopePolicy(policy);

            registerUsers();

            Map<String, ScopeItem> items = new LinkedHashMap<>();

            for (ScopeItem item : initialItems) {
                if (items.putIfAbsent(item.id(), item) != null) {
                    throw new ValidationException(
                        "Duplicate baseline item: " + item.id()
                    );
                }
            }

            validateDependencies(items);

            baselines.add(
                new ScopeBaseline(1, items, "sponsor")
            );
        }

        private static Map<Status, Set<Status>> createTransitions() {
            EnumMap<Status, Set<Status>> map =
                new EnumMap<>(Status.class);

            map.put(Status.SUBMITTED, Set.of(
                Status.UNDER_REVIEW,
                Status.WITHDRAWN
            ));

            map.put(Status.UNDER_REVIEW, Set.of(
                Status.APPROVED,
                Status.REJECTED,
                Status.WITHDRAWN
            ));

            map.put(Status.APPROVED, Set.of(Status.IMPLEMENTING));
            map.put(Status.IMPLEMENTING, Set.of(Status.COMPLETED));
            map.put(Status.REJECTED, Set.of());
            map.put(Status.COMPLETED, Set.of());
            map.put(Status.WITHDRAWN, Set.of());

            return Collections.unmodifiableMap(map);
        }

        private void registerUsers() {
            users.put("pm", Role.PROJECT_MANAGER);
            users.put("engineer", Role.TECHNICAL_LEAD);
            users.put("sponsor", Role.SPONSOR);
            users.put("finance", Role.FINANCE_MANAGER);
            users.put("risk", Role.RISK_OFFICER);
        }

        private ScopeBaseline baseline() {
            return baselines.get(baselines.size() - 1);
        }

        private void authorize(String actor, Role... allowed) {
            Role actual = users.get(actor);

            if (actual == null) {
                throw new AuthorizationException("Unknown user.");
            }

            for (Role role : allowed) {
                if (actual == role) {
                    return;
                }
            }

            throw new AuthorizationException(
                actor + " does not have the required role."
            );
        }

        private void log(
            String actor,
            String action,
            String details
        ) {
            audit.add(new AuditEvent(
                actor,
                action,
                details,
                Instant.now(),
                baseline().version()
            ));
        }

        private void transition(
            ChangeRequest request,
            Status next,
            String actor,
            String reason
        ) {
            if (!TRANSITIONS.get(request.status).contains(next)) {
                throw new TransitionException(
                    "Invalid transition: " +
                    request.status + " -> " + next
                );
            }

            Status previous = request.status;
            request.status = next;

            request.history.add(
                Instant.now() + " | " +
                previous + " -> " + next + " | " + reason
            );

            log(actor, "STATE_TRANSITION", request.id + ": " + next);
        }

        String submit(
            String actor,
            String title,
            String description,
            ChangeType type,
            String affectedItem,
            ScopeItem proposedItem
        ) {
            authorize(
                actor,
                Role.PROJECT_MANAGER,
                Role.TECHNICAL_LEAD,
                Role.SPONSOR
            );

            requireText(title, "Title");
            requireText(description, "Description");
            requireText(affectedItem, "Affected item");

            boolean exists = baseline().items().containsKey(affectedItem);

            if (type == ChangeType.ADDITION && exists) {
                throw new ValidationException("Item already exists.");
            }

            if (type != ChangeType.ADDITION && !exists) {
                throw new ValidationException("Affected item does not exist.");
            }

            if (type == ChangeType.REMOVAL && proposedItem != null) {
                throw new ValidationException(
                    "Removal cannot contain a proposed item."
                );
            }

            if (type != ChangeType.REMOVAL) {
                Objects.requireNonNull(proposedItem);

                if (!affectedItem.equals(proposedItem.id())) {
                    throw new ValidationException("Proposed item ID mismatch.");
                }
            }

            ChangeRequest request = new ChangeRequest(
                title,
                description,
                actor,
                affectedItem,
                type,
                proposedItem,
                baseline().version()
            );

            requests.put(request.id, request);
            log(actor, "CHANGE_SUBMITTED", request.id);

            return request.id;
        }

        void assess(
            String requestId,
            String actor,
            ImpactAssessment impact
        ) {
            authorize(
                actor,
                Role.PROJECT_MANAGER,
                Role.TECHNICAL_LEAD,
                Role.FINANCE_MANAGER
            );

            ChangeRequest request = getRequest(requestId);

            if (
                request.status != Status.SUBMITTED &&
                request.status != Status.UNDER_REVIEW
            ) {
                throw new TransitionException(
                    "Request cannot be assessed."
                );
            }

            request.impact = Objects.requireNonNull(impact);

            if (request.status == Status.SUBMITTED) {
                transition(
                    request,
                    Status.UNDER_REVIEW,
                    actor,
                    "Impact assessment completed"
                );
            }

            log(actor, "IMPACT_ASSESSED", request.id);
        }

        void decide(
            String requestId,
            String actor,
            Decision decision,
            String reason
        ) {
            authorize(
                actor,
                Role.SPONSOR,
                Role.FINANCE_MANAGER,
                Role.RISK_OFFICER
            );

            ChangeRequest request = getRequest(requestId);

            if (request.status != Status.UNDER_REVIEW) {
                throw new TransitionException(
                    "Request is not under review."
                );
            }

            requireText(reason, "Decision reason");

            if (request.approvals.containsKey(actor)) {
                throw new ValidationException(
                    "Duplicate approval decision."
                );
            }

            if (decision == Decision.REJECT) {
                request.approvals.put(
                    actor,
                    new Approval(
                        actor,
                        decision,
                        reason,
                        Instant.now()
                    )
                );

                transition(
                    request,
                    Status.REJECTED,
                    actor,
                    reason
                );
                return;
            }

            List<String> failures = evaluator.evaluate(request);

            if (request.impact.cost() > projectBudget) {
                failures = new ArrayList<>(failures);
                failures.add("Project budget exceeded.");
            }

            if (
                request.impact.risk() == Risk.CRITICAL &&
                !policy.criticalRiskApprovers().contains(actor)
            ) {
                failures = new ArrayList<>(failures);
                failures.add("Critical risk requires designated approver.");
            }

            if (!failures.isEmpty()) {
                throw new ValidationException(
                    String.join(" ", failures)
                );
            }

            request.approvals.put(
                actor,
                new Approval(
                    actor,
                    decision,
                    reason,
                    Instant.now()
                )
            );

            long approvalCount = request.approvals.values()
                .stream()
                .filter(a -> a.decision() == Decision.APPROVE)
                .count();

            log(actor, "APPROVAL_RECORDED", request.id);

            if (approvalCount >= policy.minimumApprovals()) {
                transition(
                    request,
                    Status.APPROVED,
                    actor,
                    "Required approval threshold reached"
                );
            }
        }

        synchronized void implement(
            String requestId,
            String actor
        ) {
            authorize(
                actor,
                Role.PROJECT_MANAGER,
                Role.TECHNICAL_LEAD
            );

            ChangeRequest request = getRequest(requestId);

            if (request.status != Status.APPROVED) {
                throw new TransitionException(
                    "Only approved changes can be implemented."
                );
            }

            if (request.baseVersion != baseline().version()) {
                throw new ValidationException(
                    "Baseline has changed. Reassessment is required."
                );
            }

            transition(
                request,
                Status.IMPLEMENTING,
                actor,
                "Implementation started"
            );

            // Build and validate a candidate baseline before publication.
            Map<String, ScopeItem> candidate =
                new LinkedHashMap<>(baseline().items());

            switch (request.type) {
                case ADDITION ->
                    candidate.put(request.affectedItem, request.proposedItem);

                case MODIFICATION ->
                    candidate.put(request.affectedItem, request.proposedItem);

                case REMOVAL ->
                    candidate.remove(request.affectedItem);
            }

            validateDependencies(candidate);

            ScopeBaseline nextBaseline = new ScopeBaseline(
                baseline().version() + 1,
                candidate,
                actor
            );

            baselines.add(nextBaseline);

            transition(
                request,
                Status.COMPLETED,
                actor,
                "New baseline published"
            );

            log(
                actor,
                "BASELINE_PUBLISHED",
                "Version " + nextBaseline.version()
            );
        }

        private void validateDependencies(
            Map<String, ScopeItem> items
        ) {
            for (ScopeItem item : items.values()) {
                for (String dependency : item.dependencies()) {
                    if (!items.containsKey(dependency)) {
                        throw new ValidationException(
                            "Missing dependency " + dependency +
                            " for " + item.id()
                        );
                    }
                }
            }
        }

        private ChangeRequest getRequest(String id) {
            ChangeRequest request = requests.get(id);

            if (request == null) {
                throw new ValidationException(
                    "Unknown change request."
                );
            }

            return request;
        }

        void printReport() {
            Map<Status, Long> counts = requests.values()
                .stream()
                .collect(Collectors.groupingBy(
                    request -> request.status,
                    () -> new EnumMap<>(Status.class),
                    Collectors.counting()
                ));

            System.out.println("\nPROJECT: " + projectName);
            System.out.println("BASELINE VERSION: " + baseline().version());
            System.out.println("APPROVED SCOPE ITEMS: " +
                baseline().items().size());
            System.out.println("TOTAL CHANGE REQUESTS: " + requests.size());

            System.out.println("\nREQUEST STATUS COUNTS");

            for (Status status : Status.values()) {
                System.out.println(
                    status + ": " + counts.getOrDefault(status, 0L)
                );
            }

            System.out.println("\nAUDIT EVENTS: " + audit.size());

            audit.forEach(event ->
                System.out.println(
                    event.timestamp() + " | " +
                    event.actor() + " | " +
                    event.action() + " | " +
                    event.details()
                )
            );
        }
    }

    public static void main(String[] args) {
        try {
            ScopeItem authentication = new ScopeItem(
                "DEL-001",
                "Authentication",
                "Secure authentication service",
                List.of("MFA", "Audit logging"),
                Set.of()
            );

            ScopeItem reporting = new ScopeItem(
                "DEL-002",
                "Reporting",
                "Management dashboard",
                List.of("Export support", "Validated reports"),
                Set.of("DEL-001")
            );

            Policy policy = new Policy(
                15000,
                30,
                1,
                Set.of("risk")
            );

            ScopeService service = new ScopeService(
                "Enterprise Security Platform",
                100000,
                policy,
                List.of(authentication, reporting)
            );

            ScopeItem analytics = new ScopeItem(
                "DEL-003",
                "Audit Analytics",
                "Analytics dashboard",
                List.of("Searchable events", "Export support"),
                Set.of("DEL-001")
            );

            String requestId = service.submit(
                "pm",
                "Add audit analytics",
                "Add audit analytics to the approved project scope.",
                ChangeType.ADDITION,
                "DEL-003",
                analytics
            );

            service.assess(
                requestId,
                "engineer",
                new ImpactAssessment(
                    8000,
                    12,
                    2,
                    Risk.MEDIUM,
                    "Requires an additional analytics service.",
                    "Requires additional maintenance."
                )
            );

            service.decide(
                requestId,
                "sponsor",
                Decision.APPROVE,
                "Cost and schedule are within policy."
            );

            service.implement(requestId, "pm");

            service.printReport();

            try {
                service.decide(
                    requestId,
                    "sponsor",
                    Decision.APPROVE,
                    "Duplicate approval"
                );
            } catch (ScopeException exception) {
                System.out.println(
                    "\nEXPECTED CONTROL: " + exception.getMessage()
                );
            }

            System.out.println("\nExecution completed.");

        } catch (ScopeException exception) {
            System.err.println(
                "Scope management failure: " + exception.getMessage()
            );
            System.exit(1);
        }
    }
}
