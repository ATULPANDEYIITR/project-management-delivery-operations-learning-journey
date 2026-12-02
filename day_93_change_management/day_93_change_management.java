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
 * Enterprise Project Change Management System.
 *
 * Java 17.
 * No external dependencies.
 */
public class ChangeManagementSystem {

    enum ChangeType {
        SCOPE, COST, SCHEDULE, TECHNICAL,
        SECURITY, QUALITY, RESOURCE
    }

    enum Priority {
        LOW, MEDIUM, HIGH, CRITICAL
    }

    enum Status {
        SUBMITTED,
        UNDER_REVIEW,
        APPROVED,
        REJECTED,
        SCHEDULED,
        IMPLEMENTING,
        IMPLEMENTED,
        VERIFIED,
        CLOSED,
        ROLLED_BACK
    }

    enum Decision {
        APPROVE,
        REJECT,
        REQUEST_CHANGES
    }

    enum Role {
        REQUESTER,
        ASSESSOR,
        REVIEWER,
        PROJECT_MANAGER,
        ENGINEER,
        VERIFIER,
        ROLLBACK_OPERATOR
    }

    static class ChangeException extends RuntimeException {
        ChangeException(String message) {
            super(message);
        }
    }

    static class ValidationException extends ChangeException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class AuthorizationException extends ChangeException {
        AuthorizationException(String message) {
            super(message);
        }
    }

    static class StateException extends ChangeException {
        StateException(String message) {
            super(message);
        }
    }

    record User(
        String id,
        String name,
        Set<Role> roles
    ) {
        User {
            Objects.requireNonNull(id);
            Objects.requireNonNull(name);
            Objects.requireNonNull(roles);

            if (id.isBlank() || name.isBlank() || roles.isEmpty()) {
                throw new ValidationException("Invalid user.");
            }

            roles = Set.copyOf(roles);
        }
    }

    record ImpactAssessment(
        double costIncrease,
        int scheduleDelayDays,
        int riskScore,
        Set<String> affectedTeams,
        String technicalImpact,
        String mitigationPlan
    ) {
        ImpactAssessment {
            if (!Double.isFinite(costIncrease) || costIncrease < 0) {
                throw new ValidationException("Invalid cost increase.");
            }

            if (scheduleDelayDays < 0) {
                throw new ValidationException("Invalid schedule delay.");
            }

            if (riskScore < 1 || riskScore > 10) {
                throw new ValidationException("Risk score must be 1-10.");
            }

            if (affectedTeams == null || affectedTeams.isEmpty()) {
                throw new ValidationException("Affected teams required.");
            }

            affectedTeams = Set.copyOf(affectedTeams);

            if (affectedTeams.stream().anyMatch(String::isBlank)) {
                throw new ValidationException("Invalid team name.");
            }

            if (technicalImpact == null || technicalImpact.isBlank()
                    || mitigationPlan == null || mitigationPlan.isBlank()) {
                throw new ValidationException(
                    "Impact and mitigation descriptions are required."
                );
            }
        }
    }

    record Review(
        String reviewerId,
        Decision decision,
        String comments,
        Instant reviewedAt
    ) {
        Review {
            Objects.requireNonNull(reviewerId);
            Objects.requireNonNull(decision);
            Objects.requireNonNull(reviewedAt);

            if (comments == null || comments.isBlank()) {
                throw new ValidationException("Review comments required.");
            }
        }
    }

    record AuditEntry(
        Instant timestamp,
        String actor,
        String event,
        String details
    ) {}

    record ApprovalPolicy(
        int minimumApprovals,
        double financialThreshold,
        int highRiskThreshold
    ) {
        ApprovalPolicy {
            if (minimumApprovals < 1
                    || !Double.isFinite(financialThreshold)
                    || financialThreshold < 0
                    || highRiskThreshold < 1
                    || highRiskThreshold > 10) {
                throw new ValidationException("Invalid approval policy.");
            }
        }

        int requiredApprovals(ChangeRequest request) {
            ImpactAssessment assessment = request.assessment();

            if (assessment == null) {
                throw new StateException("Impact assessment missing.");
            }

            int required = minimumApprovals;

            if (assessment.costIncrease() > financialThreshold) {
                required++;
            }

            if (assessment.riskScore() >= highRiskThreshold) {
                required++;
            }

            if (request.type() == ChangeType.SECURITY) {
                required++;
            }

            return required;
        }
    }

    static final Map<Status, Set<Status>> TRANSITIONS;

    static {
        EnumMap<Status, Set<Status>> map =
            new EnumMap<>(Status.class);

        map.put(Status.SUBMITTED, Set.of(Status.UNDER_REVIEW));

        map.put(Status.UNDER_REVIEW, Set.of(
            Status.APPROVED,
            Status.REJECTED,
            Status.SUBMITTED
        ));

        map.put(Status.APPROVED, Set.of(
            Status.SCHEDULED,
            Status.ROLLED_BACK
        ));

        map.put(Status.REJECTED, Set.of());

        map.put(Status.SCHEDULED, Set.of(
            Status.IMPLEMENTING,
            Status.ROLLED_BACK
        ));

        map.put(Status.IMPLEMENTING, Set.of(
            Status.IMPLEMENTED,
            Status.ROLLED_BACK
        ));

        map.put(Status.IMPLEMENTED, Set.of(
            Status.VERIFIED,
            Status.ROLLED_BACK
        ));

        map.put(Status.VERIFIED, Set.of(
            Status.CLOSED,
            Status.ROLLED_BACK
        ));

        map.put(Status.CLOSED, Set.of());
        map.put(Status.ROLLED_BACK, Set.of());

        TRANSITIONS = Collections.unmodifiableMap(map);
    }

    static class ChangeRequest {

        private final String id;
        private final String title;
        private final String description;
        private final ChangeType type;
        private final Priority priority;
        private final String requesterId;
        private final double baselineCost;
        private final int baselineDurationDays;

        private Status status = Status.SUBMITTED;
        private ImpactAssessment assessment;

        private final Map<String, Review> reviews = new HashMap<>();
        private final List<AuditEntry> history = new ArrayList<>();

        private String implementationResult;
        private String verificationEvidence;
        private String rollbackReason;

        ChangeRequest(
            String title,
            String description,
            ChangeType type,
            Priority priority,
            String requesterId,
            double baselineCost,
            int baselineDurationDays
        ) {
            this.id = UUID.randomUUID().toString();

            if (title == null || title.isBlank()
                    || description == null || description.isBlank()) {
                throw new ValidationException(
                    "Title and description are required."
                );
            }

            if (!Double.isFinite(baselineCost) || baselineCost < 0
                    || baselineDurationDays < 0) {
                throw new ValidationException("Invalid project baseline.");
            }

            this.title = title;
            this.description = description;
            this.type = Objects.requireNonNull(type);
            this.priority = Objects.requireNonNull(priority);
            this.requesterId = Objects.requireNonNull(requesterId);
            this.baselineCost = baselineCost;
            this.baselineDurationDays = baselineDurationDays;

            record("SUBMITTED", requesterId, "Request created.");
        }

        void record(String event, String actor, String details) {
            history.add(new AuditEntry(
                Instant.now(), actor, event, details
            ));
        }

        void transition(Status next, String actor, String details) {
            if (!TRANSITIONS.get(status).contains(next)) {
                throw new StateException(
                    "Invalid transition: " + status + " -> " + next
                );
            }

            Status previous = status;
            status = next;

            record(
                "STATE_CHANGED",
                actor,
                previous + " -> " + next + ". " + details
            );
        }

        String id() {
            return id;
        }

        String title() {
            return title;
        }

        ChangeType type() {
            return type;
        }

        Status status() {
            return status;
        }

        ImpactAssessment assessment() {
            return assessment;
        }

        Map<String, Review> reviews() {
            return Collections.unmodifiableMap(reviews);
        }

        List<AuditEntry> history() {
            return List.copyOf(history);
        }
    }

    static class ApprovalService {

        private final ApprovalPolicy policy;

        ApprovalService(ApprovalPolicy policy) {
            this.policy = policy;
        }

        int approvedCount(ChangeRequest request) {
            return (int) request.reviews.values().stream()
                .filter(review -> review.decision() == Decision.APPROVE)
                .count();
        }

        boolean isEligible(ChangeRequest request) {
            return approvedCount(request) >=
                policy.requiredApprovals(request);
        }

        int remainingApprovals(ChangeRequest request) {
            return Math.max(
                0,
                policy.requiredApprovals(request) - approvedCount(request)
            );
        }
    }

    static class ChangeManagementService {

        private final Map<String, User> users = new HashMap<>();
        private final Map<String, ChangeRequest> requests = new HashMap<>();

        private final ApprovalService approvalService;

        ChangeManagementService(ApprovalPolicy policy) {
            approvalService = new ApprovalService(policy);
        }

        void registerUser(User user) {
            if (users.putIfAbsent(user.id(), user) != null) {
                throw new ValidationException("Duplicate user.");
            }
        }

        User authorize(String userId, Role requiredRole) {
            User user = users.get(userId);

            if (user == null || !user.roles().contains(requiredRole)) {
                throw new AuthorizationException(
                    "Missing role: " + requiredRole
                );
            }

            return user;
        }

        ChangeRequest getRequest(String id) {
            ChangeRequest request = requests.get(id);

            if (request == null) {
                throw new ValidationException("Unknown request.");
            }

            return request;
        }

        String submit(
            String requester,
            String title,
            String description,
            ChangeType type,
            Priority priority,
            double baselineCost,
            int baselineDays
        ) {
            authorize(requester, Role.REQUESTER);

            ChangeRequest request = new ChangeRequest(
                title,
                description,
                type,
                priority,
                requester,
                baselineCost,
                baselineDays
            );

            requests.put(request.id(), request);
            return request.id();
        }

        void assess(
            String assessor,
            String requestId,
            ImpactAssessment assessment
        ) {
            authorize(assessor, Role.ASSESSOR);

            ChangeRequest request = getRequest(requestId);

            if (request.status() != Status.SUBMITTED) {
                throw new StateException("Request is not awaiting assessment.");
            }

            request.assessment = Objects.requireNonNull(assessment);

            request.transition(
                Status.UNDER_REVIEW,
                assessor,
                "Impact assessment completed."
            );
        }

        void review(
            String reviewer,
            String requestId,
            Decision decision,
            String comments
        ) {
            authorize(reviewer, Role.REVIEWER);

            ChangeRequest request = getRequest(requestId);

            if (request.status() != Status.UNDER_REVIEW) {
                throw new StateException("Request is not under review.");
            }

            if (request.requesterId.equals(reviewer)) {
                throw new AuthorizationException(
                    "Requesters cannot approve their own requests."
                );
            }

            if (request.reviews.containsKey(reviewer)) {
                throw new ValidationException(
                    "Reviewer already submitted a decision."
                );
            }

            Review review = new Review(
                reviewer,
                decision,
                comments,
                Instant.now()
            );

            request.reviews.put(reviewer, review);

            request.record(
                "REVIEW_RECORDED",
                reviewer,
                decision.toString()
            );

            switch (decision) {
                case REJECT -> request.transition(
                    Status.REJECTED, reviewer, comments
                );

                case REQUEST_CHANGES -> request.transition(
                    Status.SUBMITTED, reviewer, comments
                );

                case APPROVE -> {
                    if (approvalService.isEligible(request)) {
                        request.transition(
                            Status.APPROVED,
                            reviewer,
                            "Approval policy satisfied."
                        );
                    }
                }
            }
        }

        void schedule(String manager, String requestId) {
            authorize(manager, Role.PROJECT_MANAGER);

            getRequest(requestId).transition(
                Status.SCHEDULED,
                manager,
                "Implementation window assigned."
            );
        }

        void implement(
            String engineer,
            String requestId,
            String result
        ) {
            authorize(engineer, Role.ENGINEER);

            if (result == null || result.isBlank()) {
                throw new ValidationException("Implementation result required.");
            }

            ChangeRequest request = getRequest(requestId);

            request.transition(
                Status.IMPLEMENTING, engineer, "Implementation started."
            );

            request.implementationResult = result;

            request.transition(
                Status.IMPLEMENTED, engineer, result
            );
        }

        void verify(
            String verifier,
            String requestId,
            boolean passed,
            String evidence
        ) {
            authorize(verifier, Role.VERIFIER);

            ChangeRequest request = getRequest(requestId);

            if (verifier.equals(request.requesterId)) {
                throw new AuthorizationException(
                    "Independent verification required."
                );
            }

            if (request.status() != Status.IMPLEMENTED) {
                throw new StateException("Change is not implemented.");
            }

            if (evidence == null || evidence.isBlank()) {
                throw new ValidationException("Verification evidence required.");
            }

            request.verificationEvidence = evidence;

            if (passed) {
                request.transition(
                    Status.VERIFIED, verifier, evidence
                );
            } else {
                rollback(
                    verifier,
                    requestId,
                    "Verification failure: " + evidence
                );
            }
        }

        void close(String manager, String requestId) {
            authorize(manager, Role.PROJECT_MANAGER);

            getRequest(requestId).transition(
                Status.CLOSED,
                manager,
                "Change formally closed."
            );
        }

        void rollback(
            String operator,
            String requestId,
            String reason
        ) {
            authorize(operator, Role.ROLLBACK_OPERATOR);

            if (reason == null || reason.isBlank()) {
                throw new ValidationException("Rollback reason required.");
            }

            ChangeRequest request = getRequest(requestId);

            request.rollbackReason = reason;

            request.transition(
                Status.ROLLED_BACK,
                operator,
                reason
            );
        }

        Map<Status, Long> statusReport() {
            EnumMap<Status, Long> report =
                new EnumMap<>(Status.class);

            for (Status status : Status.values()) {
                report.put(status, 0L);
            }

            Map<Status, Long> actual = requests.values().stream()
                .collect(Collectors.groupingBy(
                    ChangeRequest::status,
                    () -> new EnumMap<>(Status.class),
                    Collectors.counting()
                ));

            report.putAll(actual);

            return Collections.unmodifiableMap(report);
        }

        double totalAdditionalCost() {
            return requests.values().stream()
                .map(ChangeRequest::assessment)
                .filter(Objects::nonNull)
                .mapToDouble(ImpactAssessment::costIncrease)
                .sum();
        }

        void printReport() {
            System.out.println("\nPROJECT CHANGE REPORT");
            System.out.println("Total requests: " + requests.size());

            System.out.printf(
                "Additional assessed cost: %.2f%n",
                totalAdditionalCost()
            );

            statusReport().forEach(
                (status, count) ->
                    System.out.println(status + ": " + count)
            );
        }

        void printRequest(String requestId) {
            ChangeRequest request = getRequest(requestId);

            System.out.println("\nCHANGE REQUEST");
            System.out.println("ID: " + request.id());
            System.out.println("Title: " + request.title());
            System.out.println("Status: " + request.status());
            System.out.println("Reviews: " + request.reviews().size());
            System.out.println("Audit events: " + request.history().size());
        }
    }

    public static void main(String[] args) {
        try {
            ApprovalPolicy policy = new ApprovalPolicy(
                2,
                10000,
                8
            );

            ChangeManagementService service =
                new ChangeManagementService(policy);

            service.registerUser(new User(
                "U001", "Project Owner", Set.of(Role.REQUESTER)
            ));

            service.registerUser(new User(
                "U002", "Technical Assessor",
                Set.of(Role.ASSESSOR, Role.VERIFIER)
            ));

            service.registerUser(new User(
                "U003", "Finance Manager",
                Set.of(Role.REVIEWER, Role.PROJECT_MANAGER)
            ));

            service.registerUser(new User(
                "U004", "Security Reviewer",
                Set.of(Role.REVIEWER)
            ));

            service.registerUser(new User(
                "U005", "Engineer", Set.of(Role.ENGINEER)
            ));

            service.registerUser(new User(
                "U006", "Operations Controller",
                Set.of(Role.ROLLBACK_OPERATOR)
            ));

            String requestId = service.submit(
                "U001",
                "Enterprise database modernization",
                "Upgrade the database infrastructure.",
                ChangeType.TECHNICAL,
                Priority.HIGH,
                80000,
                30
            );

            service.assess(
                "U002",
                requestId,
                new ImpactAssessment(
                    15000,
                    4,
                    7,
                    Set.of("Database", "Infrastructure", "Security"),
                    "Temporary database interruption.",
                    "Staged migration with verified backups."
                )
            );

            service.review(
                "U003",
                requestId,
                Decision.APPROVE,
                "Financial impact approved."
            );

            service.review(
                "U004",
                requestId,
                Decision.APPROVE,
                "Security controls accepted."
            );

            service.schedule("U003", requestId);

            service.implement(
                "U005",
                requestId,
                "Database migration completed successfully."
            );

            service.verify(
                "U002",
                requestId,
                true,
                "Integration and recovery tests passed."
            );

            service.close("U003", requestId);

            service.printRequest(requestId);
            service.printReport();

        } catch (ChangeException exception) {
            System.err.println(
                "CHANGE MANAGEMENT ERROR: " + exception.getMessage()
            );

            System.exit(1);
        }
    }
}
