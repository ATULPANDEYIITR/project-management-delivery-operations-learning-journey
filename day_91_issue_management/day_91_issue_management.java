import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumMap;
import java.util.EnumSet;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

public class IssueManagement {

    enum IssueStatus {
        OPEN,
        IN_PROGRESS,
        BLOCKED,
        RESOLVED,
        CLOSED,
        REOPENED
    }

    enum Priority {
        CRITICAL,
        HIGH,
        MEDIUM,
        LOW
    }

    enum IssueType {
        BUG,
        TASK,
        RISK,
        INCIDENT,
        CHANGE,
        DEPENDENCY
    }

    enum Role {
        REPORTER,
        DEVELOPER,
        MANAGER,
        ADMIN
    }

    static class IssueException extends RuntimeException {
        IssueException(String message) {
            super(message);
        }
    }

    static class AuthorizationException extends IssueException {
        AuthorizationException(String message) {
            super(message);
        }
    }

    static class ValidationException extends IssueException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class TransitionException extends IssueException {
        TransitionException(String message) {
            super(message);
        }
    }

    static class ConcurrencyException extends IssueException {
        ConcurrencyException(String message) {
            super(message);
        }
    }

    record User(
        String id,
        String name,
        Role role,
        boolean active
    ) {
        User {
            Objects.requireNonNull(id);
            Objects.requireNonNull(name);
            Objects.requireNonNull(role);

            if (id.isBlank() || name.isBlank()) {
                throw new ValidationException("Invalid user.");
            }
        }
    }

    record Comment(
        long id,
        String authorId,
        String message,
        Instant createdAt
    ) {}

    record AuditEntry(
        UUID eventId,
        String actorId,
        String action,
        String details,
        Instant timestamp
    ) {}

    record IssueSnapshot(
        long id,
        String title,
        String description,
        IssueType type,
        Priority priority,
        String reporterId,
        String assigneeId,
        IssueStatus status,
        Set<Long> dependencies,
        long version,
        Instant createdAt,
        Instant updatedAt,
        Instant resolvedAt
    ) {}

    static final class Issue {
        final long id;
        final String title;
        final String description;
        final IssueType type;
        final Priority priority;
        final String reporterId;
        final Instant createdAt;

        String assigneeId;
        IssueStatus status = IssueStatus.OPEN;
        final Set<Long> dependencies = new HashSet<>();
        final List<Comment> comments = new ArrayList<>();
        final List<AuditEntry> auditLog = new ArrayList<>();

        long version = 1;
        Instant updatedAt;
        Instant resolvedAt;

        Issue(
            long id,
            String title,
            String description,
            IssueType type,
            Priority priority,
            String reporterId
        ) {
            this.id = id;
            this.title = title;
            this.description = description;
            this.type = type;
            this.priority = priority;
            this.reporterId = reporterId;
            this.createdAt = Instant.now();
            this.updatedAt = createdAt;
        }
    }

    static final class TransitionPolicy {
        private final Map<IssueStatus, Set<IssueStatus>> rules =
            new EnumMap<>(IssueStatus.class);

        TransitionPolicy() {
            rules.put(
                IssueStatus.OPEN,
                EnumSet.of(
                    IssueStatus.IN_PROGRESS,
                    IssueStatus.BLOCKED,
                    IssueStatus.CLOSED
                )
            );

            rules.put(
                IssueStatus.IN_PROGRESS,
                EnumSet.of(
                    IssueStatus.BLOCKED,
                    IssueStatus.RESOLVED,
                    IssueStatus.OPEN
                )
            );

            rules.put(
                IssueStatus.BLOCKED,
                EnumSet.of(
                    IssueStatus.IN_PROGRESS,
                    IssueStatus.OPEN,
                    IssueStatus.CLOSED
                )
            );

            rules.put(
                IssueStatus.RESOLVED,
                EnumSet.of(
                    IssueStatus.CLOSED,
                    IssueStatus.REOPENED
                )
            );

            rules.put(
                IssueStatus.CLOSED,
                EnumSet.of(IssueStatus.REOPENED)
            );

            rules.put(
                IssueStatus.REOPENED,
                EnumSet.of(
                    IssueStatus.IN_PROGRESS,
                    IssueStatus.BLOCKED,
                    IssueStatus.CLOSED
                )
            );
        }

        boolean allows(
            IssueStatus current,
            IssueStatus requested
        ) {
            return rules.get(current).contains(requested);
        }
    }

    static final class IssueService {

        private final Map<String, User> users = new HashMap<>();
        private final Map<Long, Issue> issues = new HashMap<>();

        private final TransitionPolicy transitionPolicy =
            new TransitionPolicy();

        private long nextIssueId = 1;
        private long nextCommentId = 1;

        public synchronized void registerUser(User user) {
            if (users.containsKey(user.id())) {
                throw new ValidationException("Duplicate user.");
            }

            users.put(user.id(), user);
        }

        private User requireUser(String id) {
            User user = users.get(id);

            if (user == null || !user.active()) {
                throw new AuthorizationException("User unavailable.");
            }

            return user;
        }

        private Issue requireIssue(long id) {
            Issue issue = issues.get(id);

            if (issue == null) {
                throw new ValidationException("Issue not found: " + id);
            }

            return issue;
        }

        private void requireRole(
            String actorId,
            Role... allowedRoles
        ) {
            Role actual = requireUser(actorId).role();

            for (Role allowed : allowedRoles) {
                if (actual == allowed) return;
            }

            throw new AuthorizationException("Permission denied.");
        }

        private void checkVersion(Issue issue, long expectedVersion) {
            if (issue.version != expectedVersion) {
                throw new ConcurrencyException("Stale issue version.");
            }
        }

        private void record(
            Issue issue,
            String actorId,
            String action,
            String details
        ) {
            issue.auditLog.add(
                new AuditEntry(
                    UUID.randomUUID(),
                    actorId,
                    action,
                    details,
                    Instant.now()
                )
            );

            issue.updatedAt = Instant.now();
            issue.version++;
        }

        public synchronized IssueSnapshot createIssue(
            String actorId,
            String title,
            String description,
            IssueType type,
            Priority priority
        ) {
            requireUser(actorId);

            if (
                title == null ||
                title.isBlank() ||
                title.length() > 200 ||
                description == null ||
                description.isBlank()
            ) {
                throw new ValidationException("Invalid issue details.");
            }

            Issue issue = new Issue(
                nextIssueId++,
                title.trim(),
                description.trim(),
                Objects.requireNonNull(type),
                Objects.requireNonNull(priority),
                actorId
            );

            issues.put(issue.id, issue);

            record(issue, actorId, "CREATED", "Issue registered.");

            return snapshot(issue);
        }

        public synchronized IssueSnapshot assign(
            String actorId,
            long issueId,
            String assigneeId,
            long expectedVersion
        ) {
            requireRole(actorId, Role.MANAGER, Role.ADMIN);

            Issue issue = requireIssue(issueId);
            User assignee = requireUser(assigneeId);

            checkVersion(issue, expectedVersion);

            if (
                assignee.role() != Role.DEVELOPER &&
                assignee.role() != Role.MANAGER
            ) {
                throw new ValidationException("Invalid assignee.");
            }

            if (
                issue.status == IssueStatus.CLOSED ||
                issue.status == IssueStatus.RESOLVED
            ) {
                throw new TransitionException(
                    "Completed issue cannot be assigned."
                );
            }

            issue.assigneeId = assigneeId;

            record(
                issue,
                actorId,
                "ASSIGNED",
                "Assigned to " + assigneeId
            );

            return snapshot(issue);
        }

        private boolean reaches(
            long current,
            long target,
            Set<Long> visited
        ) {
            if (current == target) return true;
            if (!visited.add(current)) return false;

            for (long dependency : requireIssue(current).dependencies) {
                if (reaches(dependency, target, visited)) {
                    return true;
                }
            }

            return false;
        }

        public synchronized void addDependency(
            String actorId,
            long issueId,
            long dependencyId
        ) {
            requireRole(actorId, Role.MANAGER, Role.ADMIN);

            Issue issue = requireIssue(issueId);
            requireIssue(dependencyId);

            if (issueId == dependencyId) {
                throw new ValidationException("Self-dependency prohibited.");
            }

            if (reaches(dependencyId, issueId, new HashSet<>())) {
                throw new ValidationException("Circular dependency detected.");
            }

            if (issue.dependencies.add(dependencyId)) {
                record(
                    issue,
                    actorId,
                    "DEPENDENCY_ADDED",
                    "Dependency: " + dependencyId
                );
            }
        }

        public synchronized IssueSnapshot changeStatus(
            String actorId,
            long issueId,
            IssueStatus requested,
            long expectedVersion
        ) {
            requireUser(actorId);

            Issue issue = requireIssue(issueId);
            checkVersion(issue, expectedVersion);

            if (!transitionPolicy.allows(issue.status, requested)) {
                throw new TransitionException(
                    "Invalid transition: " +
                    issue.status + " -> " + requested
                );
            }

            if (requested == IssueStatus.IN_PROGRESS) {
                if (issue.assigneeId == null) {
                    throw new ValidationException(
                        "Issue requires an assignee."
                    );
                }

                for (long dependencyId : issue.dependencies) {
                    Issue dependency = requireIssue(dependencyId);

                    if (
                        dependency.status != IssueStatus.RESOLVED &&
                        dependency.status != IssueStatus.CLOSED
                    ) {
                        throw new ValidationException(
                            "Dependency " + dependencyId + " unresolved."
                        );
                    }
                }
            }

            IssueStatus oldStatus = issue.status;
            issue.status = requested;

            if (requested == IssueStatus.RESOLVED) {
                issue.resolvedAt = Instant.now();
            }

            if (requested == IssueStatus.REOPENED) {
                issue.resolvedAt = null;
            }

            record(
                issue,
                actorId,
                "STATUS_CHANGED",
                oldStatus + " -> " + requested
            );

            return snapshot(issue);
        }

        public synchronized Comment addComment(
            String actorId,
            long issueId,
            String message
        ) {
            requireUser(actorId);

            Issue issue = requireIssue(issueId);

            if (
                message == null ||
                message.isBlank() ||
                message.length() > 5000
            ) {
                throw new ValidationException("Invalid comment.");
            }

            if (issue.status == IssueStatus.CLOSED) {
                throw new TransitionException("Issue is closed.");
            }

            Comment comment = new Comment(
                nextCommentId++,
                actorId,
                message.trim(),
                Instant.now()
            );

            issue.comments.add(comment);

            record(
                issue,
                actorId,
                "COMMENT_ADDED",
                "Comment " + comment.id()
            );

            return comment;
        }

        private IssueSnapshot snapshot(Issue issue) {
            return new IssueSnapshot(
                issue.id,
                issue.title,
                issue.description,
                issue.type,
                issue.priority,
                issue.reporterId,
                issue.assigneeId,
                issue.status,
                Collections.unmodifiableSet(
                    new HashSet<>(issue.dependencies)
                ),
                issue.version,
                issue.createdAt,
                issue.updatedAt,
                issue.resolvedAt
            );
        }

        public synchronized List<IssueSnapshot> findIssues(
            IssueStatus status,
            Priority priority
        ) {
            return issues.values()
                .stream()
                .filter(issue ->
                    status == null || issue.status == status
                )
                .filter(issue ->
                    priority == null || issue.priority == priority
                )
                .map(this::snapshot)
                .collect(Collectors.toUnmodifiableList());
        }

        public synchronized Map<IssueStatus, Long> statusReport() {
            return issues.values()
                .stream()
                .collect(Collectors.groupingBy(
                    issue -> issue.status,
                    () -> new EnumMap<>(IssueStatus.class),
                    Collectors.counting()
                ));
        }

        public synchronized long unassignedCount() {
            return issues.values()
                .stream()
                .filter(issue ->
                    issue.assigneeId == null &&
                    issue.status != IssueStatus.CLOSED &&
                    issue.status != IssueStatus.RESOLVED
                )
                .count();
        }

        public synchronized void printReport() {
            System.out.println("\nISSUE MANAGEMENT REPORT");

            System.out.println("Total issues: " + issues.size());
            System.out.println("Status distribution: " + statusReport());
            System.out.println("Unassigned issues: " + unassignedCount());

            System.out.println("\nISSUE REGISTER");

            issues.values().forEach(issue ->
                System.out.printf(
                    "#%d | %s | %s | %s | %s | Version: %d%n",
                    issue.id,
                    issue.title,
                    issue.type,
                    issue.priority,
                    issue.status,
                    issue.version
                )
            );
        }
    }

    public static void main(String[] args) {
        IssueService service = new IssueService();

        try {
            service.registerUser(
                new User("M01", "Project Manager", Role.MANAGER, true)
            );

            service.registerUser(
                new User("D01", "Developer", Role.DEVELOPER, true)
            );

            service.registerUser(
                new User("R01", "Reporter", Role.REPORTER, true)
            );

            IssueSnapshot first = service.createIssue(
                "R01",
                "Production database outage",
                "Application cannot connect to PostgreSQL.",
                IssueType.INCIDENT,
                Priority.CRITICAL
            );

            IssueSnapshot second = service.createIssue(
                "R01",
                "Implement database monitoring",
                "Add connection monitoring and alerts.",
                IssueType.TASK,
                Priority.HIGH
            );

            service.assign("M01", first.id(), "D01", first.version());
            service.assign("M01", second.id(), "D01", second.version());

            service.addDependency("M01", second.id(), first.id());

            IssueSnapshot currentFirst =
                service.findIssues(null, null)
                    .stream()
                    .filter(issue -> issue.id() == first.id())
                    .findFirst()
                    .orElseThrow();

            service.changeStatus(
                "D01",
                first.id(),
                IssueStatus.IN_PROGRESS,
                currentFirst.version()
            );

            service.addComment(
                "D01",
                first.id(),
                "Investigating connection pool exhaustion."
            );

            IssueSnapshot refreshedFirst =
                service.findIssues(null, null)
                    .stream()
                    .filter(issue -> issue.id() == first.id())
                    .findFirst()
                    .orElseThrow();

            service.changeStatus(
                "D01",
                first.id(),
                IssueStatus.RESOLVED,
                refreshedFirst.version()
            );

            IssueSnapshot resolvedFirst =
                service.findIssues(null, null)
                    .stream()
                    .filter(issue -> issue.id() == first.id())
                    .findFirst()
                    .orElseThrow();

            service.changeStatus(
                "D01",
                first.id(),
                IssueStatus.CLOSED,
                resolvedFirst.version()
            );

            IssueSnapshot refreshedSecond =
                service.findIssues(null, null)
                    .stream()
                    .filter(issue -> issue.id() == second.id())
                    .findFirst()
                    .orElseThrow();

            service.changeStatus(
                "D01",
                second.id(),
                IssueStatus.IN_PROGRESS,
                refreshedSecond.version()
            );

            service.printReport();

            try {
                service.assign("M01", second.id(), "D01", 1);
            } catch (ConcurrencyException exception) {
                System.out.println(
                    "Expected concurrency failure: " +
                    exception.getMessage()
                );
            }

            try {
                service.changeStatus(
                    "D01",
                    second.id(),
                    IssueStatus.OPEN,
                    5
                );
            } catch (IssueException exception) {
                System.out.println(
                    "Expected validation failure: " +
                    exception.getMessage()
                );
            }

        } catch (IssueException exception) {
            System.err.println(
                "Issue management error: " + exception.getMessage()
            );
        }
    }
}
