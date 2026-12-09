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
 * Enterprise Change and Issue Review Management.
 *
 * Java version: 17
 *
 * Provides:
 * - Explicit repository domain types
 * - Change and issue state transitions
 * - Review and discussion management
 * - Approval freshness and reviewer eligibility
 * - Branch-level governance policies
 * - Merge eligibility evaluation
 * - Audit events
 */

public class ChangeIssueReviewSystem {

    enum Role {
        CONTRIBUTOR, REVIEWER, MAINTAINER, ADMIN
    }

    enum ChangeState {
        DRAFT, OPEN, UNDER_REVIEW, CHANGES_REQUESTED,
        APPROVED, MERGED, CLOSED
    }

    enum IssueState {
        OPEN, TRIAGED, IN_PROGRESS, UNDER_REVIEW,
        RESOLVED, CLOSED
    }

    enum Decision {
        COMMENT, APPROVE, REQUEST_CHANGES
    }

    enum CheckState {
        PENDING, PASSED, FAILED
    }

    static class DomainException extends RuntimeException {
        DomainException(String message) {
            super(message);
        }
    }

    static String required(String value, String field) {
        Objects.requireNonNull(value, field);

        if (value.isBlank() || value.length() > 10000) {
            throw new DomainException("Invalid " + field);
        }

        return value.strip();
    }

    record User(
        String id,
        String name,
        Role role,
        boolean active
    ) {
        User {
            required(id, "user ID");
            required(name, "user name");
            Objects.requireNonNull(role);
        }
    }

    record Commit(String hash, String message) {
        Commit {
            required(hash, "commit hash");
            required(message, "commit message");
        }
    }

    record StatusCheck(
        String name,
        CheckState state,
        String details,
        Instant updatedAt
    ) {}

    record AuditEvent(
        String eventId,
        String action,
        String actorId,
        String objectId,
        Instant timestamp
    ) {}

    record Discussion(
        String id,
        String authorId,
        String filePath,
        Integer line,
        String body,
        boolean resolved,
        String resolvedBy,
        Instant createdAt
    ) {
        Discussion resolve(String actorId) {
            return new Discussion(
                id, authorId, filePath, line, body,
                true, actorId, createdAt
            );
        }
    }

    record Review(
        String id,
        String reviewerId,
        Decision decision,
        String commitHash,
        boolean dismissed,
        Instant createdAt
    ) {}

    record BranchPolicy(
        int requiredApprovals,
        Set<String> requiredChecks,
        boolean requireMaintainerApproval,
        boolean requireResolvedDiscussions,
        boolean prohibitDirectPush,
        boolean prohibitForcePush,
        boolean prohibitDeletion,
        boolean requireLinearHistory,
        boolean allowAdministratorBypass
    ) {
        BranchPolicy {
            if (requiredApprovals < 0) {
                throw new DomainException(
                    "Approval count cannot be negative"
                );
            }

            requiredChecks = Set.copyOf(requiredChecks);
        }

        static BranchPolicy standard() {
            return new BranchPolicy(
                2,
                Set.of("tests", "security", "lint"),
                true,
                true,
                true,
                true,
                true,
                true,
                false
            );
        }
    }

    static class ChangeRequest {
        private final String id;
        private final String title;
        private final String description;
        private final String authorId;
        private final String sourceBranch;
        private final String targetBranch;

        private final List<Commit> commits = new ArrayList<>();
        private final List<Review> reviews = new ArrayList<>();
        private final Map<String, Discussion> discussions = new HashMap<>();
        private final Map<String, StatusCheck> checks = new HashMap<>();
        private final Set<String> assignedReviewers = new HashSet<>();

        private ChangeState state;
        private boolean draft;
        private long version = 1;

        ChangeRequest(
            String id,
            String title,
            String description,
            String authorId,
            String sourceBranch,
            String targetBranch,
            List<Commit> commits,
            boolean draft
        ) {
            this.id = id;
            this.title = required(title, "title");
            this.description = required(description, "description");
            this.authorId = authorId;
            this.sourceBranch = required(sourceBranch, "source branch");
            this.targetBranch = required(targetBranch, "target branch");

            if (sourceBranch.equals(targetBranch)) {
                throw new DomainException("Branches must differ");
            }

            if (commits.isEmpty()) {
                throw new DomainException("At least one commit is required");
            }

            Set<String> hashes = new HashSet<>();

            for (Commit commit : commits) {
                if (!hashes.add(commit.hash())) {
                    throw new DomainException("Duplicate commit");
                }
            }

            this.commits.addAll(commits);
            this.draft = draft;
            this.state = draft ? ChangeState.DRAFT : ChangeState.OPEN;
        }

        String id() {
            return id;
        }

        String authorId() {
            return authorId;
        }

        String targetBranch() {
            return targetBranch;
        }

        ChangeState state() {
            return state;
        }

        String currentCommit() {
            return commits.get(commits.size() - 1).hash();
        }

        long version() {
            return version;
        }

        void incrementVersion() {
            version++;
        }
    }

    static class Issue {
        private final String id;
        private final String title;
        private final String description;
        private final String reporterId;
        private final String severity;

        private IssueState state = IssueState.OPEN;
        private String assigneeId;
        private String linkedChangeId;
        private String resolution;

        Issue(
            String id,
            String title,
            String description,
            String reporterId,
            String severity
        ) {
            this.id = id;
            this.title = required(title, "issue title");
            this.description = required(description, "issue description");
            this.reporterId = reporterId;

            if (!Set.of("low", "medium", "high", "critical")
                .contains(severity)) {
                throw new DomainException("Invalid severity");
            }

            this.severity = severity;
        }
    }

    record MergeEvaluation(
        boolean eligible,
        List<String> failures,
        int approvalCount
    ) {
        MergeEvaluation {
            failures = List.copyOf(failures);
        }
    }

    interface AuditPublisher {
        void publish(AuditEvent event);
    }

    static class InMemoryAuditPublisher implements AuditPublisher {
        private final List<AuditEvent> events = new ArrayList<>();

        @Override
        public synchronized void publish(AuditEvent event) {
            events.add(event);
        }

        synchronized List<AuditEvent> events() {
            return List.copyOf(events);
        }
    }

    static class ReviewService {
        private final Map<String, User> users = new HashMap<>();
        private final Map<String, ChangeRequest> changes = new HashMap<>();
        private final Map<String, Issue> issues = new HashMap<>();
        private final Map<String, BranchPolicy> policies = new HashMap<>();

        private final AuditPublisher auditPublisher;

        ReviewService(AuditPublisher auditPublisher) {
            this.auditPublisher = auditPublisher;
        }

        private void audit(String action, String actor, String object) {
            auditPublisher.publish(new AuditEvent(
                UUID.randomUUID().toString(),
                action,
                actor,
                object,
                Instant.now()
            ));
        }

        synchronized void registerUser(User user) {
            if (users.putIfAbsent(user.id(), user) != null) {
                throw new DomainException("Duplicate user");
            }
        }

        private User activeUser(String id) {
            User user = users.get(id);

            if (user == null || !user.active()) {
                throw new DomainException("Inactive or unknown user");
            }

            return user;
        }

        private User authorize(String id, Role... roles) {
            User user = activeUser(id);

            for (Role role : roles) {
                if (user.role() == role) {
                    return user;
                }
            }

            throw new DomainException("Permission denied");
        }

        synchronized ChangeRequest createChange(
            String authorId,
            String title,
            String description,
            String source,
            String target,
            List<Commit> commits,
            boolean draft
        ) {
            activeUser(authorId);

            String id = "CHG-" + UUID.randomUUID();

            ChangeRequest change = new ChangeRequest(
                id, title, description, authorId,
                source, target, commits, draft
            );

            changes.put(id, change);
            policies.putIfAbsent(target, BranchPolicy.standard());

            audit("CHANGE_CREATED", authorId, id);
            return change;
        }

        private ChangeRequest getChange(String id) {
            ChangeRequest change = changes.get(id);

            if (change == null) {
                throw new DomainException("Change not found");
            }

            return change;
        }

        private Issue getIssue(String id) {
            Issue issue = issues.get(id);

            if (issue == null) {
                throw new DomainException("Issue not found");
            }

            return issue;
        }

        synchronized void publishChange(String id, String actorId) {
            User actor = activeUser(actorId);
            ChangeRequest change = getChange(id);

            if (!actorId.equals(change.authorId()) &&
                actor.role() != Role.MAINTAINER &&
                actor.role() != Role.ADMIN) {
                throw new DomainException("Publish denied");
            }

            if (!change.draft) {
                throw new DomainException("Already published");
            }

            change.draft = false;
            change.state = ChangeState.OPEN;
            change.incrementVersion();

            audit("CHANGE_PUBLISHED", actorId, id);
        }

        synchronized void assignReviewer(
            String changeId,
            String reviewerId,
            String actorId
        ) {
            authorize(actorId, Role.MAINTAINER, Role.ADMIN);

            User reviewer = activeUser(reviewerId);
            ChangeRequest change = getChange(changeId);

            if (reviewerId.equals(change.authorId())) {
                throw new DomainException("Self-review is prohibited");
            }

            if (reviewer.role() != Role.REVIEWER &&
                reviewer.role() != Role.MAINTAINER &&
                reviewer.role() != Role.ADMIN) {
                throw new DomainException("Reviewer is not eligible");
            }

            change.assignedReviewers.add(reviewerId);
            change.incrementVersion();

            audit("REVIEWER_ASSIGNED", actorId, changeId);
        }

        synchronized Review submitReview(
            String changeId,
            String reviewerId,
            Decision decision,
            String commitHash
        ) {
            User reviewer = authorize(
                reviewerId,
                Role.REVIEWER,
                Role.MAINTAINER,
                Role.ADMIN
            );

            ChangeRequest change = getChange(changeId);

            if (change.draft ||
                change.state == ChangeState.MERGED ||
                change.state == ChangeState.CLOSED) {
                throw new DomainException("Change is not reviewable");
            }

            if (reviewerId.equals(change.authorId())) {
                throw new DomainException("Self-review is prohibited");
            }

            if (!change.assignedReviewers.isEmpty() &&
                !change.assignedReviewers.contains(reviewerId)) {
                throw new DomainException("Reviewer not assigned");
            }

            if (!change.currentCommit().equals(commitHash)) {
                throw new DomainException("Stale review submission");
            }

            Review review = new Review(
                UUID.randomUUID().toString(),
                reviewerId,
                Objects.requireNonNull(decision),
                commitHash,
                false,
                Instant.now()
            );

            change.reviews.add(review);

            change.state = decision == Decision.REQUEST_CHANGES
                ? ChangeState.CHANGES_REQUESTED
                : ChangeState.UNDER_REVIEW;

            change.incrementVersion();
            audit("REVIEW_SUBMITTED", reviewerId, changeId);

            return review;
        }

        synchronized void addCommit(
            String changeId,
            String actorId,
            Commit commit
        ) {
            User actor = activeUser(actorId);
            ChangeRequest change = getChange(changeId);

            if (!actorId.equals(change.authorId()) &&
                actor.role() != Role.MAINTAINER &&
                actor.role() != Role.ADMIN) {
                throw new DomainException("Commit update denied");
            }

            if (change.state == ChangeState.MERGED ||
                change.state == ChangeState.CLOSED) {
                throw new DomainException("Change is terminal");
            }

            if (change.commits.stream().anyMatch(
                existing -> existing.hash().equals(commit.hash())
            )) {
                throw new DomainException("Duplicate commit");
            }

            change.commits.add(commit);
            change.state = ChangeState.UNDER_REVIEW;
            change.incrementVersion();

            audit("COMMIT_ADDED", actorId, changeId);
        }

        synchronized Discussion addDiscussion(
            String changeId,
            String authorId,
            String filePath,
            Integer line,
            String body
        ) {
            activeUser(authorId);

            ChangeRequest change = getChange(changeId);

            if (change.state == ChangeState.MERGED ||
                change.state == ChangeState.CLOSED) {
                throw new DomainException("Change is terminal");
            }

            String file = required(filePath, "file path");

            if (file.startsWith("/") ||
                file.contains("\\") ||
                List.of(file.split("/")).contains("..")) {
                throw new DomainException("Unsafe repository path");
            }

            if (line != null && line < 1) {
                throw new DomainException("Invalid line number");
            }

            Discussion discussion = new Discussion(
                UUID.randomUUID().toString(),
                authorId,
                file,
                line,
                required(body, "discussion"),
                false,
                null,
                Instant.now()
            );

            change.discussions.put(discussion.id(), discussion);
            change.incrementVersion();

            audit("DISCUSSION_CREATED", authorId, changeId);
            return discussion;
        }

        synchronized void resolveDiscussion(
            String changeId,
            String discussionId,
            String actorId
        ) {
            authorize(
                actorId, Role.REVIEWER, Role.MAINTAINER, Role.ADMIN
            );

            ChangeRequest change = getChange(changeId);
            Discussion discussion = change.discussions.get(discussionId);

            if (discussion == null) {
                throw new DomainException("Discussion not found");
            }

            change.discussions.put(
                discussionId, discussion.resolve(actorId)
            );

            change.incrementVersion();
            audit("DISCUSSION_RESOLVED", actorId, changeId);
        }

        synchronized void updateCheck(
            String changeId,
            String checkName,
            CheckState state,
            String details
        ) {
            ChangeRequest change = getChange(changeId);

            String name = required(checkName, "check name");

            change.checks.put(name, new StatusCheck(
                name,
                Objects.requireNonNull(state),
                required(details, "check details"),
                Instant.now()
            ));

            change.incrementVersion();
            audit("CHECK_UPDATED", "SYSTEM", changeId);
        }

        synchronized Issue createIssue(
            String reporterId,
            String title,
            String description,
            String severity
        ) {
            activeUser(reporterId);

            String id = "ISS-" + UUID.randomUUID();

            Issue issue = new Issue(
                id, title, description, reporterId, severity
            );

            issues.put(id, issue);
            audit("ISSUE_CREATED", reporterId, id);

            return issue;
        }

        synchronized void linkIssue(
            String issueId,
            String changeId,
            String actorId
        ) {
            authorize(actorId, Role.MAINTAINER, Role.ADMIN);

            Issue issue = getIssue(issueId);
            getChange(changeId);

            if (issue.linkedChangeId != null) {
                throw new DomainException("Issue already linked");
            }

            issue.linkedChangeId = changeId;
            audit("ISSUE_LINKED", actorId, issueId);
        }

        synchronized void resolveIssue(
            String issueId,
            String resolution,
            String actorId
        ) {
            authorize(actorId, Role.MAINTAINER, Role.ADMIN);

            Issue issue = getIssue(issueId);

            if (issue.state == IssueState.RESOLVED ||
                issue.state == IssueState.CLOSED) {
                throw new DomainException("Issue already resolved");
            }

            if (issue.linkedChangeId != null &&
                getChange(issue.linkedChangeId).state != ChangeState.MERGED) {
                throw new DomainException("Linked change is not merged");
            }

            issue.resolution = required(resolution, "resolution");
            issue.state = IssueState.RESOLVED;

            audit("ISSUE_RESOLVED", actorId, issueId);
        }

        synchronized MergeEvaluation evaluate(String changeId) {
            ChangeRequest change = getChange(changeId);
            BranchPolicy policy = policies.get(change.targetBranch());

            List<String> failures = new ArrayList<>();

            if (change.draft) {
                failures.add("Draft change");
            }

            if (change.state == ChangeState.MERGED ||
                change.state == ChangeState.CLOSED) {
                failures.add("Terminal change");
            }

            String currentCommit = change.currentCommit();

            Map<String, User> approvals = change.reviews.stream()
                .filter(review ->
                    review.decision() == Decision.APPROVE &&
                    !review.dismissed() &&
                    review.commitHash().equals(currentCommit)
                )
                .map(Review::reviewerId)
                .distinct()
                .map(users::get)
                .filter(Objects::nonNull)
                .filter(User::active)
                .collect(Collectors.toMap(
                    User::id,
                    user -> user,
                    (first, second) -> first
                ));

            if (approvals.size() < policy.requiredApprovals()) {
                failures.add("Insufficient current approvals");
            }

            boolean maintainerApproval = approvals.values().stream()
                .anyMatch(user ->
                    user.role() == Role.MAINTAINER ||
                    user.role() == Role.ADMIN
                );

            if (policy.requireMaintainerApproval() &&
                !maintainerApproval) {
                failures.add("Maintainer approval required");
            }

            boolean changesRequested = change.reviews.stream()
                .anyMatch(review ->
                    review.decision() == Decision.REQUEST_CHANGES &&
                    !review.dismissed() &&
                    review.commitHash().equals(currentCommit)
                );

            if (changesRequested) {
                failures.add("Active change request");
            }

            for (String requiredCheck : policy.requiredChecks()) {
                StatusCheck check = change.checks.get(requiredCheck);

                if (check == null || check.state() != CheckState.PASSED) {
                    failures.add("Check not passed: " + requiredCheck);
                }
            }

            if (policy.requireResolvedDiscussions()) {
                boolean unresolved = change.discussions.values().stream()
                    .anyMatch(discussion -> !discussion.resolved());

                if (unresolved) {
                    failures.add("Unresolved discussions");
                }
            }

            return new MergeEvaluation(
                failures.isEmpty(),
                failures,
                approvals.size()
            );
        }

        synchronized void merge(String changeId, String actorId) {
            authorize(actorId, Role.MAINTAINER, Role.ADMIN);

            ChangeRequest change = getChange(changeId);
            MergeEvaluation evaluation = evaluate(changeId);

            if (!evaluation.eligible()) {
                throw new DomainException(
                    "Merge blocked: " + String.join(
                        "; ", evaluation.failures()
                    )
                );
            }

            change.state = ChangeState.MERGED;
            change.incrementVersion();

            audit("CHANGE_MERGED", actorId, changeId);
        }

        synchronized void closeChange(String changeId, String actorId) {
            User actor = activeUser(actorId);
            ChangeRequest change = getChange(changeId);

            if (!actorId.equals(change.authorId()) &&
                actor.role() != Role.MAINTAINER &&
                actor.role() != Role.ADMIN) {
                throw new DomainException("Close denied");
            }

            if (change.state == ChangeState.MERGED) {
                throw new DomainException("Change already merged");
            }

            change.state = ChangeState.CLOSED;
            change.incrementVersion();

            audit("CHANGE_CLOSED", actorId, changeId);
        }

        synchronized Map<ChangeState, Long> changeReport() {
            Map<ChangeState, Long> result =
                new EnumMap<>(ChangeState.class);

            for (ChangeState state : ChangeState.values()) {
                result.put(state, 0L);
            }

            changes.values().forEach(change ->
                result.merge(change.state, 1L, Long::sum)
            );

            return Collections.unmodifiableMap(result);
        }
    }

    public static void main(String[] args) {
        InMemoryAuditPublisher publisher =
            new InMemoryAuditPublisher();

        ReviewService service = new ReviewService(publisher);

        try {
            service.registerUser(new User(
                "alice", "Alice", Role.CONTRIBUTOR, true
            ));

            service.registerUser(new User(
                "bob", "Bob", Role.REVIEWER, true
            ));

            service.registerUser(new User(
                "carol", "Carol", Role.MAINTAINER, true
            ));

            ChangeRequest change = service.createChange(
                "alice",
                "Introduce security audit logging",
                "Record authentication and authorization events.",
                "feature/audit",
                "main",
                List.of(
                    new Commit("c001", "Create audit event model"),
                    new Commit("c002", "Validate audit payloads")
                ),
                false
            );

            service.assignReviewer(
                change.id(), "bob", "carol"
            );

            Discussion discussion = service.addDiscussion(
                change.id(),
                "bob",
                "src/audit.java",
                85,
                "Verify that credentials are never written to logs."
            );

            service.resolveDiscussion(
                change.id(), discussion.id(), "carol"
            );

            service.submitReview(
                change.id(),
                "bob",
                Decision.APPROVE,
                "c002"
            );

            service.submitReview(
                change.id(),
                "carol",
                Decision.APPROVE,
                "c002"
            );

            service.updateCheck(
                change.id(), "tests", CheckState.PASSED, "Tests passed"
            );

            service.updateCheck(
                change.id(), "security", CheckState.PASSED,
                "Security validation passed"
            );

            service.updateCheck(
                change.id(), "lint", CheckState.PASSED, "No lint errors"
            );

            MergeEvaluation evaluation = service.evaluate(change.id());

            System.out.println("Merge eligible: " + evaluation.eligible());
            System.out.println("Approval count: " + evaluation.approvalCount());

            if (!evaluation.eligible()) {
                evaluation.failures().forEach(System.out::println);
            } else {
                service.merge(change.id(), "carol");
            }

            Issue issue = service.createIssue(
                "alice",
                "Missing audit correlation ID",
                "Some security events lack correlation identifiers.",
                "high"
            );

            service.linkIssue(issue.id, change.id(), "carol");

            service.resolveIssue(
                issue.id,
                "Correlation identifiers were implemented and merged.",
                "carol"
            );

            System.out.println("Change report: " + service.changeReport());
            System.out.println("Audit events: " + publisher.events().size());

        } catch (DomainException exception) {
            System.err.println("Governance error: " + exception.getMessage());
            System.exitCode = 1;
        }
    }
}
