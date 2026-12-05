import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * Enterprise Change Approval and Governance Application.
 *
 * Java version: 17
 *
 * Demonstrates:
 * - Domain-driven change management
 * - Role-based approval policies
 * - Approval thresholds
 * - Separation of duties
 * - Immutable review decisions
 * - State transition enforcement
 * - Deployment authorization
 * - Audit event recording
 */

public class ChangeApprovalSystem {

    enum ChangeType {
        STANDARD, NORMAL, EMERGENCY
    }

    enum Risk {
        LOW, MEDIUM, HIGH, CRITICAL
    }

    enum Status {
        DRAFT,
        SUBMITTED,
        UNDER_REVIEW,
        APPROVED,
        REJECTED,
        SCHEDULED,
        IMPLEMENTING,
        COMPLETED,
        FAILED,
        ROLLED_BACK,
        CANCELLED
    }

    enum Decision {
        APPROVE, REJECT, REQUEST_CHANGES
    }

    enum CheckState {
        PENDING, PASSED, FAILED
    }

    record User(
        String id,
        String name,
        Set<String> roles,
        boolean active
    ) {
        User {
            Objects.requireNonNull(id);
            Objects.requireNonNull(name);
            Objects.requireNonNull(roles);

            if (id.isBlank() || name.isBlank()) {
                throw new IllegalArgumentException(
                    "User ID and name are required."
                );
            }

            roles = Set.copyOf(roles);
        }

        boolean hasRole(String role) {
            return roles.contains(role);
        }
    }

    record ApprovalDecision(
        String approverId,
        Decision decision,
        String comment,
        Instant timestamp
    ) {
        ApprovalDecision {
            Objects.requireNonNull(approverId);
            Objects.requireNonNull(decision);
            Objects.requireNonNull(comment);
            Objects.requireNonNull(timestamp);

            if (comment.isBlank()) {
                throw new IllegalArgumentException(
                    "Decision comment is required."
                );
            }
        }
    }

    record Policy(
        Set<String> eligibleRoles,
        int minimumApprovals,
        boolean requireTesting,
        boolean requireRollback,
        boolean requireMaintenanceWindow
    ) {
        Policy {
            eligibleRoles = Set.copyOf(eligibleRoles);

            if (minimumApprovals < 1) {
                throw new IllegalArgumentException(
                    "Approval threshold must be positive."
                );
            }
        }
    }

    record AuditEvent(
        String eventId,
        String changeId,
        String actorId,
        String action,
        String details,
        Instant timestamp
    ) {}

    record Evaluation(
        boolean eligible,
        List<String> reasons,
        int approvalCount
    ) {
        Evaluation {
            reasons = List.copyOf(reasons);
        }
    }

    static class ChangeException extends RuntimeException {
        ChangeException(String message) {
            super(message);
        }
    }

    static class AuthorizationException extends ChangeException {
        AuthorizationException(String message) {
            super(message);
        }
    }

    static class ValidationException extends ChangeException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class StateException extends ChangeException {
        StateException(String message) {
            super(message);
        }
    }

    static class ChangeRequest {
        private final String id;
        private final String title;
        private final String description;
        private final String requesterId;
        private final ChangeType type;
        private final Risk risk;
        private final Set<String> services;
        private final String implementationPlan;
        private final String rollbackPlan;
        private final boolean testingCompleted;
        private final String maintenanceWindow;

        private Status status = Status.DRAFT;

        private final Map<String, ApprovalDecision> approvals =
            new HashMap<>();

        private final Map<String, CheckState> checks =
            new HashMap<>();

        ChangeRequest(
            String title,
            String description,
            String requesterId,
            ChangeType type,
            Risk risk,
            Set<String> services,
            String implementationPlan,
            String rollbackPlan,
            boolean testingCompleted,
            String maintenanceWindow
        ) {
            this.id = UUID.randomUUID().toString();

            if (title == null || title.isBlank()) {
                throw new ValidationException("Title is mandatory.");
            }

            if (description == null || description.trim().length() < 10) {
                throw new ValidationException("Description is too short.");
            }

            if (requesterId == null || requesterId.isBlank()) {
                throw new ValidationException("Requester is mandatory.");
            }

            if (services == null || services.isEmpty()) {
                throw new ValidationException("Affected services are required.");
            }

            if (services.stream().anyMatch(String::isBlank)) {
                throw new ValidationException("Invalid service name.");
            }

            if (implementationPlan == null ||
                implementationPlan.isBlank()) {
                throw new ValidationException(
                    "Implementation plan is required."
                );
            }

            this.title = title;
            this.description = description;
            this.requesterId = requesterId;
            this.type = Objects.requireNonNull(type);
            this.risk = Objects.requireNonNull(risk);
            this.services = Set.copyOf(services);
            this.implementationPlan = implementationPlan;
            this.rollbackPlan = rollbackPlan == null ? "" : rollbackPlan;
            this.testingCompleted = testingCompleted;
            this.maintenanceWindow =
                maintenanceWindow == null ? "" : maintenanceWindow;
        }

        String id() {
            return id;
        }

        String requesterId() {
            return requesterId;
        }

        Risk risk() {
            return risk;
        }

        Status status() {
            return status;
        }

        Map<String, ApprovalDecision> approvals() {
            return Collections.unmodifiableMap(approvals);
        }

        Map<String, CheckState> checks() {
            return Collections.unmodifiableMap(checks);
        }
    }

    static class ChangeService {
        private final Map<String, User> users = new HashMap<>();
        private final Map<String, ChangeRequest> changes = new HashMap<>();
        private final List<AuditEvent> audit = new ArrayList<>();

        private final Map<Risk, Policy> policies =
            new EnumMap<>(Risk.class);

        ChangeService() {
            policies.put(Risk.LOW, new Policy(
                Set.of("TEAM_LEAD"), 1, true, false, true
            ));

            policies.put(Risk.MEDIUM, new Policy(
                Set.of("TEAM_LEAD", "SERVICE_OWNER"),
                2, true, true, true
            ));

            policies.put(Risk.HIGH, new Policy(
                Set.of("SERVICE_OWNER", "SECURITY_OFFICER"),
                2, true, true, true
            ));

            policies.put(Risk.CRITICAL, new Policy(
                Set.of(
                    "SERVICE_OWNER",
                    "SECURITY_OFFICER",
                    "CHANGE_MANAGER"
                ),
                3, true, true, true
            ));
        }

        void registerUser(User user) {
            Objects.requireNonNull(user);

            if (users.putIfAbsent(user.id(), user) != null) {
                throw new ValidationException("Duplicate user.");
            }
        }

        private User requireUser(String id) {
            User user = users.get(id);

            if (user == null || !user.active()) {
                throw new AuthorizationException(
                    "Unknown or inactive user."
                );
            }

            return user;
        }

        private ChangeRequest requireChange(String id) {
            ChangeRequest change = changes.get(id);

            if (change == null) {
                throw new ValidationException("Change not found.");
            }

            return change;
        }

        private void log(
            ChangeRequest change,
            String actor,
            String action,
            String details
        ) {
            audit.add(new AuditEvent(
                UUID.randomUUID().toString(),
                change.id(),
                actor,
                action,
                details,
                Instant.now()
            ));
        }

        private void transition(
            ChangeRequest change,
            Status expected,
            Status target,
            String actor
        ) {
            if (change.status != expected) {
                throw new StateException(
                    "Expected " + expected +
                    " but found " + change.status
                );
            }

            change.status = target;
            log(change, actor, "STATE_CHANGED", target.name());
        }

        String create(ChangeRequest change) {
            requireUser(change.requesterId());

            Policy policy = policies.get(change.risk());

            if (policy.requireRollback() &&
                change.rollbackPlan.isBlank()) {
                throw new ValidationException(
                    "Rollback plan is mandatory."
                );
            }

            changes.put(change.id(), change);
            log(change, change.requesterId(), "CREATED", change.title);

            return change.id();
        }

        void submit(String id, String actorId) {
            ChangeRequest change = requireChange(id);
            requireUser(actorId);

            if (!actorId.equals(change.requesterId())) {
                throw new AuthorizationException(
                    "Only the requester may submit."
                );
            }

            transition(
                change, Status.DRAFT, Status.SUBMITTED, actorId
            );
        }

        void beginReview(String id, String managerId) {
            ChangeRequest change = requireChange(id);
            User manager = requireUser(managerId);

            if (!manager.hasRole("CHANGE_MANAGER")) {
                throw new AuthorizationException(
                    "Change manager role required."
                );
            }

            transition(
                change,
                Status.SUBMITTED,
                Status.UNDER_REVIEW,
                managerId
            );
        }

        void recordCheck(
            String id,
            String managerId,
            String checkName,
            CheckState state
        ) {
            ChangeRequest change = requireChange(id);
            User manager = requireUser(managerId);

            if (!manager.hasRole("CHANGE_MANAGER")) {
                throw new AuthorizationException(
                    "Manager role required."
                );
            }

            if (change.status != Status.UNDER_REVIEW) {
                throw new StateException(
                    "Checks require review state."
                );
            }

            if (checkName == null || checkName.isBlank()) {
                throw new ValidationException("Check name is required.");
            }

            change.checks.put(checkName, state);

            log(change, managerId, "CHECK_RECORDED",
                checkName + ": " + state);
        }

        void decide(
            String id,
            String approverId,
            Decision decision,
            String comment
        ) {
            ChangeRequest change = requireChange(id);
            User approver = requireUser(approverId);

            if (change.status != Status.UNDER_REVIEW) {
                throw new StateException("Change is not under review.");
            }

            if (approverId.equals(change.requesterId())) {
                throw new AuthorizationException(
                    "Self-approval is prohibited."
                );
            }

            Policy policy = policies.get(change.risk());

            boolean eligible = approver.roles().stream()
                .anyMatch(policy.eligibleRoles()::contains);

            if (!eligible) {
                throw new AuthorizationException(
                    "Approver role is not eligible."
                );
            }

            if (change.approvals.containsKey(approverId)) {
                throw new ValidationException(
                    "Duplicate approval decision."
                );
            }

            ApprovalDecision approval = new ApprovalDecision(
                approverId,
                decision,
                comment,
                Instant.now()
            );

            change.approvals.put(approverId, approval);

            log(change, approverId, "DECISION_RECORDED",
                decision.name());

            if (decision == Decision.REJECT) {
                change.status = Status.REJECTED;
            }

            if (decision == Decision.REQUEST_CHANGES) {
                change.status = Status.DRAFT;
            }
        }

        Evaluation evaluate(String id) {
            ChangeRequest change = requireChange(id);
            Policy policy = policies.get(change.risk());

            List<String> errors = new ArrayList<>();
            Set<String> approvedRoles = new HashSet<>();

            if (change.status != Status.UNDER_REVIEW) {
                errors.add("Change is not under review.");
            }

            int approvalCount = 0;

            for (ApprovalDecision decision : change.approvals.values()) {
                if (decision.decision() != Decision.APPROVE) {
                    continue;
                }

                User approver = users.get(decision.approverId());

                if (approver == null || !approver.active()) {
                    continue;
                }

                approvalCount++;

                approvedRoles.addAll(
                    approver.roles().stream()
                        .filter(policy.eligibleRoles()::contains)
                        .collect(Collectors.toSet())
                );
            }

            if (approvalCount < policy.minimumApprovals()) {
                errors.add("Approval threshold not reached.");
            }

            Set<String> missingRoles =
                new HashSet<>(policy.eligibleRoles());

            missingRoles.removeAll(approvedRoles);

            if (!missingRoles.isEmpty()) {
                errors.add(
                    "Missing approval roles: " + missingRoles
                );
            }

            if (policy.requireTesting() && !change.testingCompleted) {
                errors.add("Testing is incomplete.");
            }

            if (policy.requireRollback() && change.rollbackPlan.isBlank()) {
                errors.add("Rollback plan missing.");
            }

            if (policy.requireMaintenanceWindow() &&
                change.maintenanceWindow.isBlank()) {
                errors.add("Maintenance window missing.");
            }

            if (change.checks.isEmpty()) {
                errors.add("No status checks recorded.");
            }

            change.checks.forEach((name, state) -> {
                if (state != CheckState.PASSED) {
                    errors.add("Unsuccessful check: " + name);
                }
            });

            return new Evaluation(
                errors.isEmpty(),
                errors,
                approvalCount
            );
        }

        void authorize(String id, String managerId) {
            ChangeRequest change = requireChange(id);
            User manager = requireUser(managerId);

            if (!manager.hasRole("CHANGE_MANAGER")) {
                throw new AuthorizationException(
                    "Manager role required."
                );
            }

            Evaluation evaluation = evaluate(id);

            if (!evaluation.eligible()) {
                throw new ValidationException(
                    String.join("; ", evaluation.reasons())
                );
            }

            transition(
                change,
                Status.UNDER_REVIEW,
                Status.APPROVED,
                managerId
            );
        }

        void schedule(String id, String managerId) {
            ChangeRequest change = requireChange(id);
            User manager = requireUser(managerId);

            if (!manager.hasRole("CHANGE_MANAGER")) {
                throw new AuthorizationException("Manager required.");
            }

            transition(
                change, Status.APPROVED, Status.SCHEDULED, managerId
            );
        }

        void deploy(String id, String implementerId) {
            ChangeRequest change = requireChange(id);
            User implementer = requireUser(implementerId);

            if (!implementer.hasRole("IMPLEMENTER")) {
                throw new AuthorizationException("Implementer required.");
            }

            transition(
                change,
                Status.SCHEDULED,
                Status.IMPLEMENTING,
                implementerId
            );
        }

        void complete(String id, String implementerId) {
            ChangeRequest change = requireChange(id);
            User implementer = requireUser(implementerId);

            if (!implementer.hasRole("IMPLEMENTER")) {
                throw new AuthorizationException("Implementer required.");
            }

            transition(
                change,
                Status.IMPLEMENTING,
                Status.COMPLETED,
                implementerId
            );
        }

        void fail(String id, String implementerId, String reason) {
            ChangeRequest change = requireChange(id);
            User implementer = requireUser(implementerId);

            if (!implementer.hasRole("IMPLEMENTER")) {
                throw new AuthorizationException("Implementer required.");
            }

            if (reason == null || reason.isBlank()) {
                throw new ValidationException("Failure reason required.");
            }

            transition(
                change,
                Status.IMPLEMENTING,
                Status.FAILED,
                implementerId
            );

            log(change, implementerId, "FAILURE_REASON", reason);
        }

        void rollback(String id, String implementerId) {
            ChangeRequest change = requireChange(id);
            User implementer = requireUser(implementerId);

            if (!implementer.hasRole("IMPLEMENTER")) {
                throw new AuthorizationException("Implementer required.");
            }

            if (change.rollbackPlan.isBlank()) {
                throw new ValidationException("Rollback plan missing.");
            }

            transition(
                change,
                Status.FAILED,
                Status.ROLLED_BACK,
                implementerId
            );
        }

        Map<Status, Long> report() {
            return changes.values().stream().collect(
                Collectors.groupingBy(
                    ChangeRequest::status,
                    () -> new EnumMap<>(Status.class),
                    Collectors.counting()
                )
            );
        }

        List<AuditEvent> auditTrail() {
            return List.copyOf(audit);
        }

        ChangeRequest get(String id) {
            return requireChange(id);
        }
    }

    public static void main(String[] args) {
        ChangeService service = new ChangeService();

        service.registerUser(new User(
            "U1", "Ananya", Set.of("REQUESTER"), true
        ));

        service.registerUser(new User(
            "U2", "Priya", Set.of("SERVICE_OWNER"), true
        ));

        service.registerUser(new User(
            "U3", "Arjun", Set.of("SECURITY_OFFICER"), true
        ));

        service.registerUser(new User(
            "U4", "Meera", Set.of("CHANGE_MANAGER"), true
        ));

        service.registerUser(new User(
            "U5", "Dev", Set.of("IMPLEMENTER"), true
        ));

        ChangeRequest request = new ChangeRequest(
            "Production database encryption upgrade",
            "Upgrade encryption and database access controls.",
            "U1",
            ChangeType.NORMAL,
            Risk.HIGH,
            Set.of("customer-api", "transaction-db"),
            "Apply new encryption configuration.",
            "Restore the previous database configuration.",
            true,
            "2026-12-08 01:00 UTC"
        );

        String id = service.create(request);

        service.submit(id, "U1");
        service.beginReview(id, "U4");

        service.recordCheck(
            id, "U4", "security-test", CheckState.PASSED
        );

        service.recordCheck(
            id, "U4", "backup-test", CheckState.PASSED
        );

        service.recordCheck(
            id, "U4", "integration-test", CheckState.PASSED
        );

        service.decide(
            id,
            "U2",
            Decision.APPROVE,
            "Service impact reviewed."
        );

        service.decide(
            id,
            "U3",
            Decision.APPROVE,
            "Security requirements satisfied."
        );

        Evaluation result = service.evaluate(id);

        System.out.println("Eligible: " + result.eligible());
        System.out.println("Approval count: " + result.approvalCount());
        System.out.println("Reasons: " + result.reasons());

        if (!result.eligible()) {
            throw new ValidationException("Change cannot be authorized.");
        }

        service.authorize(id, "U4");
        service.schedule(id, "U4");
        service.deploy(id, "U5");
        service.complete(id, "U5");

        if (service.get(id).status() != Status.COMPLETED) {
            throw new IllegalStateException("Unexpected final status.");
        }

        System.out.println("Final status: " + service.get(id).status());
        System.out.println("Report: " + service.report());
        System.out.println("Audit events: " + service.auditTrail().size());
    }
}
