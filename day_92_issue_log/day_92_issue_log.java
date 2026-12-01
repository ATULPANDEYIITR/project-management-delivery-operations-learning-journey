import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Predicate;
import java.util.stream.Collectors;

/*
 * Enterprise Issue Log Management System
 *
 * Java 17 implementation featuring:
 * - Immutable domain records
 * - Controlled lifecycle transitions
 * - Role-aware assignment
 * - SLA policies
 * - Audit history
 * - Optimistic concurrency
 * - Reporting and filtering
 */

public class IssueLogManagement {

    // -----------------------------------------------------
    // Enumerations
    // -----------------------------------------------------

    enum IssueStatus {
        OPEN,
        IN_PROGRESS,
        BLOCKED,
        RESOLVED,
        CLOSED,
        REOPENED
    }

    enum Priority {
        CRITICAL(1, 1),
        HIGH(2, 4),
        MEDIUM(3, 24),
        LOW(4, 72);

        private final int ranking;
        private final int responseHours;

        Priority(int ranking, int responseHours) {
            this.ranking = ranking;
            this.responseHours = responseHours;
        }

        public int ranking() {
            return ranking;
        }

        public int responseHours() {
            return responseHours;
        }
    }

    enum Severity {
        CRITICAL,
        MAJOR,
        MINOR,
        TRIVIAL
    }

    enum Category {
        BUG,
        SECURITY,
        PERFORMANCE,
        INFRASTRUCTURE,
        REQUIREMENT,
        DOCUMENTATION,
        OTHER
    }

    enum Role {
        REPORTER,
        DEVELOPER,
        PROJECT_MANAGER,
        SECURITY_AUDITOR,
        ADMINISTRATOR
    }

    enum ReviewDecision {
        NOT_REVIEWED,
        ACCEPTED,
        REJECTED
    }

    // -----------------------------------------------------
    // Custom exceptions
    // -----------------------------------------------------

    static class IssueException extends RuntimeException {
        IssueException(String message) {
            super(message);
        }
    }

    static class NotFoundException extends IssueException {
        NotFoundException(String message) {
            super(message);
        }
    }

    static class TransitionException extends IssueException {
        TransitionException(String message) {
            super(message);
        }
    }

    static class AuthorizationException extends IssueException {
        AuthorizationException(String message) {
            super(message);
        }
    }

    static class ConcurrencyException extends IssueException {
        ConcurrencyException(String message) {
            super(message);
        }
    }

    static class ValidationException extends IssueException {
        ValidationException(String message) {
            super(message);
        }
    }

    // -----------------------------------------------------
    // Validation
    // -----------------------------------------------------

    static final class Validation {

        private Validation() {}

        static String text(
            String value,
            String field,
            int maximum
        ) {
            if (value == null) {
                throw new ValidationException(field + " is required");
            }

            String normalized = value.strip();

            if (normalized.isEmpty() ||
                normalized.length() > maximum) {
                throw new ValidationException(
                    field + " must contain 1-" + maximum + " characters"
                );
            }

            return normalized;
        }

        static String email(String email) {
            String value = text(email, "Email", 254);

            if (!value.matches(
                "^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$"
            )) {
                throw new ValidationException("Invalid email");
            }

            return value.toLowerCase();
        }
    }

    // -----------------------------------------------------
    // Identity and domain records
    // -----------------------------------------------------

    record User(
        String email,
        String fullName,
        Set<Role> roles,
        boolean active
    ) {
        User {
            email = Validation.email(email);
            fullName = Validation.text(fullName, "Full name", 150);
            roles = Set.copyOf(roles);

            if (roles.isEmpty()) {
                throw new ValidationException("At least one role is required");
            }
        }

        boolean hasRole(Role role) {
            return active && roles.contains(role);
        }
    }

    record IssueComment(
        UUID id,
        String author,
        String message,
        Instant createdAt
    ) {
        IssueComment {
            Objects.requireNonNull(id);
            author = Validation.email(author);
            message = Validation.text(message, "Comment", 3000);
            Objects.requireNonNull(createdAt);
        }
    }

    record AuditEntry(
        UUID id,
        String actor,
        String action,
        String previousValue,
        String newValue,
        Instant timestamp
    ) {
        AuditEntry {
            Objects.requireNonNull(id);
            actor = Validation.email(actor);
            action = Validation.text(action, "Action", 100);
            Objects.requireNonNull(timestamp);
        }
    }

    record Issue(
        UUID id,
        long issueNumber,
        String title,
        String description,
        String project,
        Category category,
        Priority priority,
        Severity severity,
        IssueStatus status,
        String reporter,
        String assignee,
        Instant createdAt,
        Instant updatedAt,
        Instant dueAt,
        Instant resolvedAt,
        Instant closedAt,
        List<IssueComment> comments,
        List<AuditEntry> history,
        Set<String> tags,
        long version
    ) {
        Issue {
            Objects.requireNonNull(id);

            if (issueNumber <= 0 || version < 1) {
                throw new ValidationException("Invalid issue number or version");
            }

            title = Validation.text(title, "Title", 200);
            description = Validation.text(
                description,
                "Description",
                5000
            );

            project = Validation.text(project, "Project", 100);

            Objects.requireNonNull(category);
            Objects.requireNonNull(priority);
            Objects.requireNonNull(severity);
            Objects.requireNonNull(status);

            reporter = Validation.email(reporter);

            if (assignee != null) {
                assignee = Validation.email(assignee);
            }

            Objects.requireNonNull(createdAt);
            Objects.requireNonNull(updatedAt);

            if (dueAt != null && dueAt.isBefore(createdAt)) {
                throw new ValidationException(
                    "Due date cannot precede creation"
                );
            }

            comments = List.copyOf(comments);
            history = List.copyOf(history);
            tags = Set.copyOf(tags);
        }

        boolean isOverdue(Instant now) {
            if (dueAt == null ||
                status == IssueStatus.RESOLVED ||
                status == IssueStatus.CLOSED) {
                return false;
            }

            return now.isAfter(dueAt);
        }

        Duration age(Instant now) {
            return Duration.between(createdAt, now);
        }

        Issue with(
            IssueStatus newStatus,
            Priority newPriority,
            String newAssignee,
            Instant newResolvedAt,
            Instant newClosedAt,
            List<IssueComment> newComments,
            List<AuditEntry> newHistory,
            Set<String> newTags,
            long newVersion
        ) {
            return new Issue(
                id,
                issueNumber,
                title,
                description,
                project,
                category,
                newPriority,
                severity,
                newStatus,
                reporter,
                newAssignee,
                createdAt,
                Instant.now(),
                dueAt,
                newResolvedAt,
                newClosedAt,
                newComments,
                newHistory,
                newTags,
                newVersion
            );
        }
    }

    // -----------------------------------------------------
    // Issue creation request
    // -----------------------------------------------------

    record CreateIssueRequest(
        String title,
        String description,
        String project,
        Category category,
        Priority priority,
        Severity severity,
        String reporter,
        String assignee,
        Instant dueAt,
        Set<String> tags
    ) {
        CreateIssueRequest {
            title = Validation.text(title, "Title", 200);
            description = Validation.text(
                description,
                "Description",
                5000
            );

            project = Validation.text(project, "Project", 100);

            Objects.requireNonNull(category);
            Objects.requireNonNull(priority);
            Objects.requireNonNull(severity);

            reporter = Validation.email(reporter);

            if (assignee != null) {
                assignee = Validation.email(assignee);
            }

            tags = Set.copyOf(tags);
        }
    }

    // -----------------------------------------------------
    // Repository abstraction
    // -----------------------------------------------------

    interface IssueRepository {
        void save(Issue issue);
        Optional<Issue> findById(UUID id);
        List<Issue> findAll();
    }

    static final class InMemoryIssueRepository
        implements IssueRepository {

        private final Map<UUID, Issue> storage = new HashMap<>();

        @Override
        public synchronized void save(Issue issue) {
            storage.put(issue.id(), issue);
        }

        @Override
        public synchronized Optional<Issue> findById(UUID id) {
            return Optional.ofNullable(storage.get(id));
        }

        @Override
        public synchronized List<Issue> findAll() {
            return List.copyOf(storage.values());
        }
    }

    // -----------------------------------------------------
    // Lifecycle policy
    // -----------------------------------------------------

    static final class LifecyclePolicy {

        private static final Map<IssueStatus, Set<IssueStatus>>
            TRANSITIONS = Map.of(
                IssueStatus.OPEN,
                Set.of(
                    IssueStatus.IN_PROGRESS,
                    IssueStatus.BLOCKED,
                    IssueStatus.CLOSED
                ),

                IssueStatus.IN_PROGRESS,
                Set.of(
                    IssueStatus.BLOCKED,
                    IssueStatus.RESOLVED,
                    IssueStatus.OPEN
                ),

                IssueStatus.BLOCKED,
                Set.of(
                    IssueStatus.IN_PROGRESS,
                    IssueStatus.OPEN,
                    IssueStatus.CLOSED
                ),

                IssueStatus.RESOLVED,
                Set.of(
                    IssueStatus.CLOSED,
                    IssueStatus.REOPENED
                ),

                IssueStatus.CLOSED,
                Set.of(IssueStatus.REOPENED),

                IssueStatus.REOPENED,
                Set.of(
                    IssueStatus.IN_PROGRESS,
                    IssueStatus.BLOCKED,
                    IssueStatus.CLOSED
                )
            );

        void validate(
            IssueStatus current,
            IssueStatus next
        ) {
            if (!TRANSITIONS.get(current).contains(next)) {
                throw new TransitionException(
                    "Invalid transition: " + current + " -> " + next
                );
            }
        }
    }

    // -----------------------------------------------------
    // Authorization policy
    // -----------------------------------------------------

    static final class AuthorizationPolicy {

        void requireActive(User actor) {
            if (!actor.active()) {
                throw new AuthorizationException(
                    "Inactive users cannot modify issues"
                );
            }
        }

        void requireAssignmentPermission(
            User actor,
            User assignee
        ) {
            requireActive(actor);

            if (!assignee.active()) {
                throw new AuthorizationException(
                    "Cannot assign issues to inactive users"
                );
            }

            if (!assignee.hasRole(Role.DEVELOPER) &&
                !assignee.hasRole(Role.PROJECT_MANAGER) &&
                !assignee.hasRole(Role.SECURITY_AUDITOR)) {
                throw new AuthorizationException(
                    "User is not eligible for issue assignment"
                );
            }

            if (!actor.hasRole(Role.ADMINISTRATOR) &&
                !actor.hasRole(Role.PROJECT_MANAGER)) {
                throw new AuthorizationException(
                    "Assignment requires management privileges"
                );
            }
        }

        void requirePriorityPermission(User actor) {
            requireActive(actor);

            if (!actor.hasRole(Role.ADMINISTRATOR) &&
                !actor.hasRole(Role.PROJECT_MANAGER)) {
                throw new AuthorizationException(
                    "Priority modification requires management privileges"
                );
            }
        }

        void requireResolutionPermission(User actor) {
            requireActive(actor);

            if (!actor.hasRole(Role.DEVELOPER) &&
                !actor.hasRole(Role.ADMINISTRATOR) &&
                !actor.hasRole(Role.SECURITY_AUDITOR)) {
                throw new AuthorizationException(
                    "User cannot resolve issues"
                );
            }
        }
    }

    // -----------------------------------------------------
    // SLA policy
    // -----------------------------------------------------

    record SlaResult(
        UUID issueId,
        Instant deadline,
        boolean breached,
        long elapsedHours
    ) {}

    static final class SlaPolicy {

        SlaResult evaluate(Issue issue, Instant now) {
            Instant deadline = issue.createdAt().plus(
                Duration.ofHours(issue.priority().responseHours())
            );

            boolean completed =
                issue.status() == IssueStatus.RESOLVED ||
                issue.status() == IssueStatus.CLOSED;

            boolean breached =
                !completed && now.isAfter(deadline);

            long elapsedHours = Duration.between(
                issue.createdAt(),
                now
            ).toHours();

            return new SlaResult(
                issue.id(),
                deadline,
                breached,
                elapsedHours
            );
        }
    }

    // -----------------------------------------------------
    // Issue service
    // -----------------------------------------------------

    static final class IssueService {

        private final IssueRepository repository;
        private final LifecyclePolicy lifecycle;
        private final AuthorizationPolicy authorization;
        private final SlaPolicy slaPolicy;

        private long nextNumber = 1;

        IssueService(IssueRepository repository) {
            this.repository = repository;
            this.lifecycle = new LifecyclePolicy();
            this.authorization = new AuthorizationPolicy();
            this.slaPolicy = new SlaPolicy();
        }

        private Issue requireIssue(UUID id) {
            return repository.findById(id)
                .orElseThrow(() ->
                    new NotFoundException("Issue not found: " + id)
                );
        }

        private Issue update(
            Issue old,
            User actor,
            String action,
            String previous,
            String next,
            IssueStatus status,
            Priority priority,
            String assignee,
            Instant resolvedAt,
            Instant closedAt,
            List<IssueComment> comments,
            Set<String> tags
        ) {
            authorization.requireActive(actor);

            List<AuditEntry> history =
                new ArrayList<>(old.history());

            history.add(new AuditEntry(
                UUID.randomUUID(),
                actor.email(),
                action,
                previous,
                next,
                Instant.now()
            ));

            Issue updated = old.with(
                status,
                priority,
                assignee,
                resolvedAt,
                closedAt,
                comments,
                history,
                tags,
                old.version() + 1
            );

            repository.save(updated);

            return updated;
        }

        Issue create(
            CreateIssueRequest request,
            User actor
        ) {
            authorization.requireActive(actor);

            if (!actor.email().equals(request.reporter()) &&
                !actor.hasRole(Role.ADMINISTRATOR)) {
                throw new AuthorizationException(
                    "Only the reporter or administrator can register this issue"
                );
            }

            if (request.assignee() != null &&
                !request.assignee().equals(actor.email()) &&
                !actor.hasRole(Role.ADMINISTRATOR) &&
                !actor.hasRole(Role.PROJECT_MANAGER)) {
                throw new AuthorizationException(
                    "Assignment requires management privileges"
                );
            }

            Instant now = Instant.now();

            UUID id = UUID.randomUUID();

            AuditEntry created = new AuditEntry(
                UUID.randomUUID(),
                actor.email(),
                "ISSUE_CREATED",
                null,
                IssueStatus.OPEN.name(),
                now
            );

            Issue issue = new Issue(
                id,
                nextNumber++,
                request.title(),
                request.description(),
                request.project(),
                request.category(),
                request.priority(),
                request.severity(),
                IssueStatus.OPEN,
                request.reporter(),
                request.assignee(),
                now,
                now,
                request.dueAt(),
                null,
                null,
                List.of(),
                List.of(created),
                request.tags(),
                1
            );

            repository.save(issue);

            return issue;
        }

        Issue assign(
            UUID id,
            User actor,
            User assignee
        ) {
            Issue old = requireIssue(id);

            authorization.requireAssignmentPermission(
                actor,
                assignee
            );

            return update(
                old,
                actor,
                "ASSIGNED",
                old.assignee(),
                assignee.email(),
                old.status(),
                old.priority(),
                assignee.email(),
                old.resolvedAt(),
                old.closedAt(),
                old.comments(),
                old.tags()
            );
        }

        Issue changePriority(
            UUID id,
            User actor,
            Priority priority
        ) {
            Issue old = requireIssue(id);

            authorization.requirePriorityPermission(actor);

            return update(
                old,
                actor,
                "PRIORITY_CHANGED",
                old.priority().name(),
                priority.name(),
                old.status(),
                priority,
                old.assignee(),
                old.resolvedAt(),
                old.closedAt(),
                old.comments(),
                old.tags()
            );
        }

        Issue transition(
            UUID id,
            User actor,
            IssueStatus nextStatus
        ) {
            Issue old = requireIssue(id);

            authorization.requireActive(actor);

            lifecycle.validate(old.status(), nextStatus);

            if (nextStatus == IssueStatus.RESOLVED) {
                authorization.requireResolutionPermission(actor);
            }

            if (nextStatus == IssueStatus.CLOSED &&
                !actor.hasRole(Role.PROJECT_MANAGER) &&
                !actor.hasRole(Role.ADMINISTRATOR)) {
                throw new AuthorizationException(
                    "Closing an issue requires management privileges"
                );
            }

            Instant resolvedAt = old.resolvedAt();
            Instant closedAt = old.closedAt();

            if (nextStatus == IssueStatus.RESOLVED) {
                resolvedAt = Instant.now();
            }

            if (nextStatus == IssueStatus.CLOSED) {
                closedAt = Instant.now();
            }

            if (nextStatus == IssueStatus.REOPENED) {
                resolvedAt = null;
                closedAt = null;
            }

            return update(
                old,
                actor,
                "STATUS_CHANGED",
                old.status().name(),
                nextStatus.name(),
                nextStatus,
                old.priority(),
                old.assignee(),
                resolvedAt,
                closedAt,
                old.comments(),
                old.tags()
            );
        }

        Issue addComment(
            UUID id,
            User actor,
            String message
        ) {
            Issue old = requireIssue(id);

            authorization.requireActive(actor);

            List<IssueComment> comments =
                new ArrayList<>(old.comments());

            comments.add(new IssueComment(
                UUID.randomUUID(),
                actor.email(),
                message,
                Instant.now()
            ));

            return update(
                old,
                actor,
                "COMMENT_ADDED",
                null,
                message,
                old.status(),
                old.priority(),
                old.assignee(),
                old.resolvedAt(),
                old.closedAt(),
                comments,
                old.tags()
            );
        }

        Issue addTag(
            UUID id,
            User actor,
            String tag
        ) {
            Issue old = requireIssue(id);

            authorization.requireActive(actor);

            String normalized = Validation.text(tag, "Tag", 50)
                .toLowerCase();

            Set<String> tags = new HashSet<>(old.tags());

            if (!tags.add(normalized)) {
                return old;
            }

            return update(
                old,
                actor,
                "TAG_ADDED",
                null,
                normalized,
                old.status(),
                old.priority(),
                old.assignee(),
                old.resolvedAt(),
                old.closedAt(),
                old.comments(),
                tags
            );
        }

        // Optimistic concurrency protects against stale updates.
        Issue transitionVersioned(
            UUID id,
            long expectedVersion,
            User actor,
            IssueStatus nextStatus
        ) {
            Issue current = requireIssue(id);

            if (current.version() != expectedVersion) {
                throw new ConcurrencyException(
                    "Expected version " + expectedVersion +
                    ", current version is " + current.version()
                );
            }

            return transition(id, actor, nextStatus);
        }

        List<Issue> search(
            Predicate<Issue> predicate
        ) {
            return repository.findAll()
                .stream()
                .filter(predicate)
                .sorted(
                    Comparator.comparingInt(
                        issue -> issue.priority().ranking()
                    )
                )
                .toList();
        }

        List<Issue> findOverdue(Instant now) {
            return search(issue -> issue.isOverdue(now));
        }

        SlaResult evaluateSla(UUID id, Instant now) {
            return slaPolicy.evaluate(requireIssue(id), now);
        }

        Map<IssueStatus, Long> statusReport() {
            Map<IssueStatus, Long> report =
                new EnumMap<>(IssueStatus.class);

            for (IssueStatus status : IssueStatus.values()) {
                report.put(status, 0L);
            }

            repository.findAll().stream()
                .collect(Collectors.groupingBy(
                    Issue::status,
                    Collectors.counting()
                ))
                .forEach(report::put);

            return report;
        }

        Map<Priority, Long> priorityReport() {
            return repository.findAll()
                .stream()
                .collect(Collectors.groupingBy(
                    Issue::priority,
                    () -> new EnumMap<>(Priority.class),
                    Collectors.counting()
                ));
        }

        List<Issue> allIssues() {
            return repository.findAll();
        }
    }

    // -----------------------------------------------------
    // Application entry point
    // -----------------------------------------------------

    public static void main(String[] args) {

        IssueRepository repository =
            new InMemoryIssueRepository();

        IssueService service = new IssueService(repository);

        User manager = new User(
            "manager@example.com",
            "Project Manager",
            Set.of(
                Role.PROJECT_MANAGER,
                Role.REPORTER
            ),
            true
        );

        User developer = new User(
            "developer@example.com",
            "Application Developer",
            Set.of(Role.DEVELOPER),
            true
        );

        User auditor = new User(
            "auditor@example.com",
            "Security Auditor",
            Set.of(Role.SECURITY_AUDITOR),
            true
        );

        // Register a critical security issue.
        Issue securityIssue = service.create(
            new CreateIssueRequest(
                "Unauthorized administration endpoint",
                "The endpoint does not correctly enforce authorization.",
                "IDENTITY_PLATFORM",
                Category.SECURITY,
                Priority.CRITICAL,
                Severity.CRITICAL,
                manager.email(),
                null,
                Instant.now().plus(Duration.ofDays(2)),
                Set.of("security", "authorization")
            ),
            manager
        );

        // Register a performance issue.
        Issue performanceIssue = service.create(
            new CreateIssueRequest(
                "Slow dashboard rendering",
                "Dashboard rendering exceeds the service latency target.",
                "ANALYTICS",
                Category.PERFORMANCE,
                Priority.HIGH,
                Severity.MAJOR,
                manager.email(),
                null,
                null,
                Set.of("performance")
            ),
            manager
        );

        securityIssue = service.assign(
            securityIssue.id(),
            manager,
            developer
        );

        securityIssue = service.addComment(
            securityIssue.id(),
            auditor,
            "The authorization failure was reproduced."
        );

        securityIssue = service.transition(
            securityIssue.id(),
            developer,
            IssueStatus.IN_PROGRESS
        );

        securityIssue = service.transition(
            securityIssue.id(),
            developer,
            IssueStatus.RESOLVED
        );

        securityIssue = service.transition(
            securityIssue.id(),
            manager,
            IssueStatus.CLOSED
        );

        securityIssue = service.transition(
            securityIssue.id(),
            auditor,
            IssueStatus.REOPENED
        );

        performanceIssue = service.assign(
            performanceIssue.id(),
            manager,
            developer
        );

        performanceIssue = service.changePriority(
            performanceIssue.id(),
            manager,
            Priority.MEDIUM
        );

        performanceIssue = service.addTag(
            performanceIssue.id(),
            developer,
            "database"
        );

        System.out.println("\nISSUE REGISTER");

        service.allIssues().forEach(issue -> {
            System.out.println(
                issue.issueNumber() +
                " | " + issue.title() +
                " | " + issue.status() +
                " | " + issue.priority() +
                " | " + issue.assignee()
            );
        });

        System.out.println("\nSTATUS REPORT");
        service.statusReport().forEach(
            (status, count) ->
                System.out.println(status + ": " + count)
        );

        System.out.println("\nPRIORITY REPORT");
        service.priorityReport().forEach(
            (priority, count) ->
                System.out.println(priority + ": " + count)
        );

        System.out.println("\nSLA REPORT");
        System.out.println(
            service.evaluateSla(
                securityIssue.id(),
                Instant.now()
            )
        );

        System.out.println("\nAUDIT HISTORY");

        securityIssue.history().forEach(
            System.out::println
        );

        // Verify optimistic concurrency.
        try {
            service.transitionVersioned(
                securityIssue.id(),
                1,
                manager,
                IssueStatus.CLOSED
            );
        } catch (ConcurrencyException exception) {
            System.out.println(
                "Expected concurrency rejection: " +
                exception.getMessage()
            );
        }

        // Verify authorization restrictions.
        try {
            service.changePriority(
                performanceIssue.id(),
                developer,
                Priority.CRITICAL
            );
        } catch (AuthorizationException exception) {
            System.out.println(
                "Expected authorization rejection: " +
                exception.getMessage()
            );
        }

        // Verify lifecycle restrictions.
        try {
            service.transition(
                performanceIssue.id(),
                developer,
                IssueStatus.CLOSED
            );
        } catch (TransitionException exception) {
            System.out.println(
                "Expected lifecycle rejection: " +
                exception.getMessage()
            );
        }

        if (service.allIssues().size() != 2) {
            throw new IllegalStateException(
                "Issue count verification failed"
            );
        }

        System.out.println("\nJava 17 issue management checks passed.");
    }
}
