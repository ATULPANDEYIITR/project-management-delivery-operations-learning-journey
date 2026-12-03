import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * Enterprise Change Request Documentation and Governance System.
 *
 * Java 17
 *
 * Implements:
 * - Change request domain models
 * - Documentation versioning
 * - Role-based access control
 * - Review and approval separation
 * - Controlled workflow transitions
 * - Audit history
 * - Implementation evidence
 * - Reporting
 */

public class ChangeRequestManagement {

    // -----------------------------------------------------
    // Enumerations
    // -----------------------------------------------------

    enum ChangeType {
        STANDARD,
        NORMAL,
        EMERGENCY
    }

    enum Priority {
        LOW,
        MEDIUM,
        HIGH,
        CRITICAL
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
        CANCELLED
    }

    enum Decision {
        APPROVED,
        REJECTED,
        NEEDS_INFORMATION
    }

    enum Role {
        REQUESTER,
        REVIEWER,
        CHANGE_MANAGER,
        IMPLEMENTER,
        ADMINISTRATOR
    }

    // -----------------------------------------------------
    // Exceptions
    // -----------------------------------------------------

    static class DomainException extends RuntimeException {
        DomainException(String message) {
            super(message);
        }
    }

    static class ValidationException extends DomainException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class AuthorizationException extends DomainException {
        AuthorizationException(String message) {
            super(message);
        }
    }

    static class WorkflowException extends DomainException {
        WorkflowException(String message) {
            super(message);
        }
    }

    static class VersionConflictException extends DomainException {
        VersionConflictException(String message) {
            super(message);
        }
    }

    // -----------------------------------------------------
    // Immutable domain records
    // -----------------------------------------------------

    record User(
        String username,
        Role role,
        boolean active
    ) {
        User {
            if (username == null || username.isBlank()) {
                throw new ValidationException("Invalid username.");
            }

            if (role == null) {
                throw new ValidationException("User role is required.");
            }
        }
    }

    record Review(
        String reviewer,
        Decision decision,
        String comments,
        Instant timestamp
    ) {}

    record DocumentationChange(
        String field,
        String oldValue,
        String newValue,
        String editor,
        Instant timestamp,
        int version
    ) {}

    record AuditEvent(
        String actor,
        String action,
        String details,
        int version,
        Instant timestamp
    ) {}

    record ImplementationEvidence(
        String implementer,
        String description,
        boolean successful,
        Instant timestamp
    ) {}

    // -----------------------------------------------------
    // Change request aggregate
    // -----------------------------------------------------

    static final class ChangeRequest {

        private final String id;
        private final String requester;
        private final ChangeType type;
        private final Priority priority;
        private final List<String> affectedSystems;

        private final List<Review> reviews = new ArrayList<>();
        private final List<DocumentationChange> documentationHistory =
            new ArrayList<>();
        private final List<AuditEvent> audit = new ArrayList<>();
        private final List<ImplementationEvidence> evidence =
            new ArrayList<>();

        private String title;
        private String description;
        private String justification;
        private String implementationPlan;
        private String rollbackPlan;
        private String riskAssessment;

        private Status status = Status.DRAFT;
        private int version = 1;

        private final Instant createdAt = Instant.now();
        private Instant updatedAt = Instant.now();

        ChangeRequest(
            String requester,
            String title,
            String description,
            String justification,
            ChangeType type,
            Priority priority,
            List<String> affectedSystems,
            String implementationPlan,
            String rollbackPlan,
            String riskAssessment
        ) {
            this.id = UUID.randomUUID().toString();
            this.requester = requester;
            this.title = title;
            this.description = description;
            this.justification = justification;
            this.type = type;
            this.priority = priority;

            this.affectedSystems = List.copyOf(affectedSystems);

            this.implementationPlan = implementationPlan;
            this.rollbackPlan = rollbackPlan;
            this.riskAssessment = riskAssessment;

            validate();
        }

        private static void requireText(
            String value,
            String field,
            int maximum
        ) {
            if (
                value == null ||
                value.isBlank() ||
                value.length() > maximum
            ) {
                throw new ValidationException(
                    "Invalid field: " + field
                );
            }
        }

        void validate() {
            requireText(title, "title", 200);
            requireText(description, "description", 5000);
            requireText(justification, "justification", 5000);
            requireText(implementationPlan, "implementation plan", 5000);
            requireText(rollbackPlan, "rollback plan", 5000);
            requireText(riskAssessment, "risk assessment", 5000);

            if (requester == null || requester.isBlank()) {
                throw new ValidationException("Requester is required.");
            }

            if (type == null || priority == null) {
                throw new ValidationException(
                    "Change type and priority are required."
                );
            }

            if (
                affectedSystems.isEmpty() ||
                affectedSystems.size() > 30
            ) {
                throw new ValidationException(
                    "Invalid affected systems count."
                );
            }

            Set<String> unique = new HashSet<>();

            for (String system : affectedSystems) {
                requireText(system, "affected system", 200);

                if (!unique.add(system.toLowerCase())) {
                    throw new ValidationException(
                        "Duplicate affected system."
                    );
                }
            }

            if (
                type == ChangeType.EMERGENCY &&
                priority != Priority.HIGH &&
                priority != Priority.CRITICAL
            ) {
                throw new ValidationException(
                    "Emergency changes require high or critical priority."
                );
            }
        }

        void updateDocumentation(
            String field,
            String newValue,
            String editor,
            int expectedVersion
        ) {
            if (status != Status.DRAFT) {
                throw new WorkflowException(
                    "Only draft requests can be edited."
                );
            }

            if (version != expectedVersion) {
                throw new VersionConflictException(
                    "Document version conflict."
                );
            }

            requireText(newValue, field, 5000);

            String previous;

            switch (field) {
                case "title" -> {
                    previous = title;
                    title = newValue;
                }
                case "description" -> {
                    previous = description;
                    description = newValue;
                }
                case "justification" -> {
                    previous = justification;
                    justification = newValue;
                }
                case "implementationPlan" -> {
                    previous = implementationPlan;
                    implementationPlan = newValue;
                }
                case "rollbackPlan" -> {
                    previous = rollbackPlan;
                    rollbackPlan = newValue;
                }
                case "riskAssessment" -> {
                    previous = riskAssessment;
                    riskAssessment = newValue;
                }
                default -> throw new ValidationException(
                    "Unsupported documentation field."
                );
            }

            try {
                validate();
            } catch (RuntimeException exception) {
                restoreField(field, previous);
                throw exception;
            }

            version++;

            documentationHistory.add(
                new DocumentationChange(
                    field,
                    previous,
                    newValue,
                    editor,
                    Instant.now(),
                    version
                )
            );

            updatedAt = Instant.now();
        }

        private void restoreField(String field, String value) {
            switch (field) {
                case "title" -> title = value;
                case "description" -> description = value;
                case "justification" -> justification = value;
                case "implementationPlan" -> implementationPlan = value;
                case "rollbackPlan" -> rollbackPlan = value;
                case "riskAssessment" -> riskAssessment = value;
                default -> throw new ValidationException(
                    "Unsupported documentation field."
                );
            }
        }

        void addReview(Review review) {
            if (status != Status.UNDER_REVIEW) {
                throw new WorkflowException(
                    "Request is not under review."
                );
            }

            if (requester.equals(review.reviewer())) {
                throw new AuthorizationException(
                    "Self-review is prohibited."
                );
            }

            boolean alreadyReviewed = reviews.stream()
                .anyMatch(r -> r.reviewer().equals(review.reviewer()));

            if (alreadyReviewed) {
                throw new WorkflowException(
                    "Duplicate reviewer decision."
                );
            }

            reviews.add(review);
            version++;

            recordAudit(
                review.reviewer(),
                "REVIEW_RECORDED",
                review.decision().name()
            );
        }

        long approvalCount() {
            return reviews.stream()
                .filter(r -> r.decision() == Decision.APPROVED)
                .map(Review::reviewer)
                .distinct()
                .count();
        }

        void addEvidence(ImplementationEvidence item) {
            evidence.add(item);
        }

        void transition(Status target, String actor, String details) {
            Set<Status> allowed = transitions().getOrDefault(
                status,
                Set.of()
            );

            if (!allowed.contains(target)) {
                throw new WorkflowException(
                    "Invalid transition: " + status + " -> " + target
                );
            }

            Status previous = status;

            status = target;
            version++;
            updatedAt = Instant.now();

            recordAudit(
                actor,
                "STATUS_CHANGED",
                previous + " -> " + target + ": " + details
            );
        }

        private void recordAudit(
            String actor,
            String action,
            String details
        ) {
            audit.add(
                new AuditEvent(
                    actor,
                    action,
                    details,
                    version,
                    Instant.now()
                )
            );
        }

        private static Map<Status, Set<Status>> transitions() {
            Map<Status, Set<Status>> map =
                new EnumMap<>(Status.class);

            map.put(Status.DRAFT, Set.of(
                Status.SUBMITTED,
                Status.CANCELLED
            ));

            map.put(Status.SUBMITTED, Set.of(
                Status.UNDER_REVIEW,
                Status.CANCELLED
            ));

            map.put(Status.UNDER_REVIEW, Set.of(
                Status.APPROVED,
                Status.REJECTED,
                Status.SUBMITTED,
                Status.CANCELLED
            ));

            map.put(Status.APPROVED, Set.of(
                Status.SCHEDULED,
                Status.CANCELLED
            ));

            map.put(Status.SCHEDULED, Set.of(
                Status.IMPLEMENTING,
                Status.CANCELLED
            ));

            map.put(Status.IMPLEMENTING, Set.of(
                Status.COMPLETED,
                Status.FAILED
            ));

            map.put(Status.FAILED, Set.of(
                Status.SCHEDULED,
                Status.CANCELLED
            ));

            map.put(Status.REJECTED, Set.of());
            map.put(Status.COMPLETED, Set.of());
            map.put(Status.CANCELLED, Set.of());

            return Collections.unmodifiableMap(map);
        }

        String id() { return id; }
        String requester() { return requester; }
        String title() { return title; }
        Priority priority() { return priority; }
        Status status() { return status; }
        int version() { return version; }
        Instant createdAt() { return createdAt; }

        List<Review> reviews() {
            return List.copyOf(reviews);
        }

        List<DocumentationChange> documentationHistory() {
            return List.copyOf(documentationHistory);
        }

        List<AuditEvent> audit() {
            return List.copyOf(audit);
        }

        List<ImplementationEvidence> evidence() {
            return List.copyOf(evidence);
        }

        List<String> affectedSystems() {
            return affectedSystems;
        }
    }

    // -----------------------------------------------------
    // Governance policy
    // -----------------------------------------------------

    record ApprovalPolicy(
        int requiredApprovals,
        boolean prohibitSelfReview
    ) {
        ApprovalPolicy {
            if (requiredApprovals < 1) {
                throw new ValidationException(
                    "Approval requirement must be positive."
                );
            }
        }
    }

    // -----------------------------------------------------
    // Enterprise service layer
    // -----------------------------------------------------

    static final class ChangeManagementService {

        private final Map<String, User> users = new HashMap<>();
        private final Map<String, ChangeRequest> requests = new HashMap<>();

        void registerUser(User user) {
            if (users.putIfAbsent(user.username(), user) != null) {
                throw new WorkflowException("Duplicate user.");
            }
        }

        private User authorize(
            String username,
            Set<Role> permittedRoles
        ) {
            User user = users.get(username);

            if (user == null || !user.active()) {
                throw new AuthorizationException(
                    "User unavailable or inactive."
                );
            }

            if (!permittedRoles.contains(user.role())) {
                throw new AuthorizationException(
                    "Insufficient permissions."
                );
            }

            return user;
        }

        private ChangeRequest getRequest(String id) {
            ChangeRequest request = requests.get(id);

            if (request == null) {
                throw new DomainException(
                    "Change request not found."
                );
            }

            return request;
        }

        ChangeRequest create(
            String username,
            ChangeRequest request
        ) {
            authorize(
                username,
                Set.of(Role.REQUESTER, Role.ADMINISTRATOR)
            );

            if (!request.requester().equals(username)) {
                throw new AuthorizationException(
                    "Requester identity mismatch."
                );
            }

            if (requests.putIfAbsent(request.id(), request) != null) {
                throw new WorkflowException(
                    "Duplicate change request."
                );
            }

            return request;
        }

        void updateDocumentation(
            String id,
            String username,
            String field,
            String value,
            int expectedVersion
        ) {
            authorize(
                username,
                Set.of(Role.REQUESTER, Role.ADMINISTRATOR)
            );

            ChangeRequest request = getRequest(id);

            if (!request.requester().equals(username)) {
                throw new AuthorizationException(
                    "Only the requester can edit documentation."
                );
            }

            request.updateDocumentation(
                field,
                value,
                username,
                expectedVersion
            );
        }

        void submit(String id, String username) {
            authorize(
                username,
                Set.of(Role.REQUESTER, Role.ADMINISTRATOR)
            );

            ChangeRequest request = getRequest(id);

            if (!request.requester().equals(username)) {
                throw new AuthorizationException(
                    "Submission not authorized."
                );
            }

            request.validate();

            request.transition(
                Status.SUBMITTED,
                username,
                "Documentation submitted."
            );
        }

        void startReview(String id, String username) {
            authorize(
                username,
                Set.of(Role.REVIEWER, Role.CHANGE_MANAGER)
            );

            getRequest(id).transition(
                Status.UNDER_REVIEW,
                username,
                "Review started."
            );
        }

        void review(
            String id,
            String username,
            Decision decision,
            String comments
        ) {
            authorize(
                username,
                Set.of(Role.REVIEWER, Role.CHANGE_MANAGER)
            );

            if (comments == null || comments.isBlank()) {
                throw new ValidationException(
                    "Review comments are required."
                );
            }

            ChangeRequest request = getRequest(id);

            request.addReview(
                new Review(
                    username,
                    decision,
                    comments,
                    Instant.now()
                )
            );

            if (decision == Decision.REJECTED) {
                request.transition(
                    Status.REJECTED,
                    username,
                    "Review rejected the change."
                );
            } else if (decision == Decision.NEEDS_INFORMATION) {
                request.transition(
                    Status.SUBMITTED,
                    username,
                    "Additional information requested."
                );
            }
        }

        void approve(
            String id,
            String username,
            ApprovalPolicy policy
        ) {
            authorize(
                username,
                Set.of(Role.CHANGE_MANAGER)
            );

            ChangeRequest request = getRequest(id);

            if (request.status() != Status.UNDER_REVIEW) {
                throw new WorkflowException(
                    "Request is not under review."
                );
            }

            if (
                policy.prohibitSelfReview() &&
                request.reviews().stream().anyMatch(
                    review ->
                        review.reviewer().equals(request.requester())
                )
            ) {
                throw new AuthorizationException(
                    "Requester review is ineligible."
                );
            }

            if (
                request.approvalCount() <
                policy.requiredApprovals()
            ) {
                throw new WorkflowException(
                    "Approval threshold not satisfied."
                );
            }

            request.transition(
                Status.APPROVED,
                username,
                "Approval policy satisfied."
            );
        }

        void schedule(String id, String username) {
            authorize(
                username,
                Set.of(Role.CHANGE_MANAGER)
            );

            getRequest(id).transition(
                Status.SCHEDULED,
                username,
                "Implementation scheduled."
            );
        }

        void implement(String id, String username) {
            authorize(
                username,
                Set.of(Role.IMPLEMENTER)
            );

            getRequest(id).transition(
                Status.IMPLEMENTING,
                username,
                "Implementation started."
            );
        }

        void complete(
            String id,
            String username,
            boolean successful,
            String evidence
        ) {
            authorize(
                username,
                Set.of(Role.IMPLEMENTER)
            );

            if (evidence == null || evidence.isBlank()) {
                throw new ValidationException(
                    "Implementation evidence is required."
                );
            }

            ChangeRequest request = getRequest(id);

            request.addEvidence(
                new ImplementationEvidence(
                    username,
                    evidence,
                    successful,
                    Instant.now()
                )
            );

            request.transition(
                successful ? Status.COMPLETED : Status.FAILED,
                username,
                evidence
            );
        }

        List<ChangeRequest> search(
            Status status,
            Priority priority
        ) {
            return requests.values().stream()
                .filter(r -> status == null || r.status() == status)
                .filter(r -> priority == null || r.priority() == priority)
                .sorted((a, b) ->
                    b.createdAt().compareTo(a.createdAt())
                )
                .collect(Collectors.toUnmodifiableList());
        }

        ChangeRequest find(String id) {
            return getRequest(id);
        }
    }

    // -----------------------------------------------------
    // Reporting
    // -----------------------------------------------------

    static void printReport(ChangeRequest request) {
        System.out.println("\nCHANGE REQUEST REPORT");
        System.out.println("==============================");

        System.out.println("ID: " + request.id());
        System.out.println("Title: " + request.title());
        System.out.println("Priority: " + request.priority());
        System.out.println("Status: " + request.status());
        System.out.println("Version: " + request.version());

        System.out.println("\nAFFECTED SYSTEMS");

        request.affectedSystems().forEach(
            system -> System.out.println("- " + system)
        );

        System.out.println("\nDOCUMENTATION HISTORY");

        request.documentationHistory().forEach(
            entry -> System.out.println(
                entry.field() + " | " +
                entry.editor() + " | " +
                entry.timestamp()
            )
        );

        System.out.println("\nREVIEW DECISIONS");

        request.reviews().forEach(
            review -> System.out.println(
                review.reviewer() + " | " +
                review.decision() + " | " +
                review.comments()
            )
        );

        System.out.println("\nAUDIT HISTORY");

        request.audit().forEach(
            event -> System.out.println(
                event.actor() + " | " +
                event.action() + " | " +
                event.details()
            )
        );

        System.out.println("\nIMPLEMENTATION EVIDENCE");

        request.evidence().forEach(
            evidence -> System.out.println(
                evidence.implementer() + " | " +
                evidence.description()
            )
        );
    }

    // -----------------------------------------------------
    // Application entry point
    // -----------------------------------------------------

    public static void main(String[] args) {

        ChangeManagementService service =
            new ChangeManagementService();

        service.registerUser(
            new User("alice", Role.REQUESTER, true)
        );

        service.registerUser(
            new User("bob", Role.REVIEWER, true)
        );

        service.registerUser(
            new User("carol", Role.REVIEWER, true)
        );

        service.registerUser(
            new User("david", Role.CHANGE_MANAGER, true)
        );

        service.registerUser(
            new User("eric", Role.IMPLEMENTER, true)
        );

        ChangeRequest request = new ChangeRequest(
            "alice",
            "Production database security patch",
            "Apply a security patch to the production database.",
            "Reduce exposure to a documented vulnerability.",
            ChangeType.NORMAL,
            Priority.HIGH,
            List.of(
                "PostgreSQL Production",
                "Application API"
            ),
            "Verify backup, install patch and execute health checks.",
            "Restore verified backup and previous package version.",
            "Temporary service interruption during deployment."
        );

        service.create("alice", request);

        String id = request.id();

        service.updateDocumentation(
            id,
            "alice",
            "description",
            "Apply the approved patch after backup verification.",
            1
        );

        service.submit(id, "alice");
        service.startReview(id, "bob");

        service.review(
            id,
            "bob",
            Decision.APPROVED,
            "Implementation plan is technically adequate."
        );

        service.review(
            id,
            "carol",
            Decision.APPROVED,
            "Rollback and risk controls are adequate."
        );

        service.approve(
            id,
            "david",
            new ApprovalPolicy(2, true)
        );

        service.schedule(id, "david");
        service.implement(id, "eric");

        service.complete(
            id,
            "eric",
            true,
            "Patch installed; database health checks passed."
        );

        printReport(service.find(id));

        System.out.println("\nCOMPLETED HIGH-PRIORITY REQUESTS");

        service.search(Status.COMPLETED, Priority.HIGH)
            .forEach(item ->
                System.out.println(item.id() + " | " + item.title())
            );

        try {
            service.implement(id, "eric");
        } catch (WorkflowException error) {
            System.out.println(
                "\nExpected workflow rejection: " + error.getMessage()
            );
        }
    }
}
