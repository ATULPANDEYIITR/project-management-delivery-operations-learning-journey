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

public class ScheduleGovernance {

    enum ChangeStatus {
        DRAFT,
        SUBMITTED,
        UNDER_REVIEW,
        APPROVED,
        REJECTED,
        IMPLEMENTED,
        CANCELLED
    }

    enum Priority {
        LOW,
        MEDIUM,
        HIGH,
        CRITICAL
    }

    enum Decision {
        APPROVE,
        REJECT
    }

    enum Role {
        PROJECT_MANAGER,
        TECHNICAL_DIRECTOR,
        PROJECT_SPONSOR,
        FINANCE_CONTROLLER,
        DEPARTMENT_HEAD
    }

    static class ScheduleException extends RuntimeException {
        ScheduleException(String message) {
            super(message);
        }
    }

    static class ValidationException extends ScheduleException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class PolicyException extends ScheduleException {
        PolicyException(String message) {
            super(message);
        }
    }

    record Task(
        String id,
        String name,
        int startDay,
        int endDay,
        int progress,
        List<String> dependencies,
        String resource
    ) {
        Task {
            Objects.requireNonNull(id);
            Objects.requireNonNull(name);
            dependencies = List.copyOf(dependencies);

            if (id.isBlank() || name.isBlank()) {
                throw new ValidationException(
                    "Task identity is required."
                );
            }

            if (startDay < 0 || endDay < startDay) {
                throw new ValidationException(
                    "Invalid task timeline."
                );
            }

            if (progress < 0 || progress > 100) {
                throw new ValidationException(
                    "Progress must be between 0 and 100."
                );
            }
        }

        int duration() {
            return endDay - startDay + 1;
        }
    }

    record Reviewer(
        String id,
        String name,
        Role role
    ) {
        Reviewer {
            if (id == null || id.isBlank() ||
                name == null || name.isBlank()) {
                throw new ValidationException(
                    "Reviewer identity is required."
                );
            }
            Objects.requireNonNull(role);
        }
    }

    record ReviewDecision(
        Reviewer reviewer,
        Decision decision,
        String comments,
        Instant timestamp
    ) {}

    record ProposedDates(
        int startDay,
        int endDay
    ) {
        ProposedDates {
            if (startDay < 0 || endDay < startDay) {
                throw new ValidationException(
                    "Invalid proposed dates."
                );
            }
        }
    }

    record ChangePolicy(
        int requiredApprovals,
        int maximumDelayDays,
        double maximumCostIncrease,
        Set<Role> eligibleRoles,
        boolean requireBudgetAvailability
    ) {
        ChangePolicy {
            eligibleRoles = Set.copyOf(eligibleRoles);

            if (requiredApprovals < 1 ||
                maximumDelayDays < 0 ||
                maximumCostIncrease < 0) {
                throw new ValidationException(
                    "Invalid change policy."
                );
            }
        }
    }

    static class ChangeRequest {
        private final String id;
        private final String title;
        private final String requester;
        private final String reason;
        private final Priority priority;
        private final Map<String, ProposedDates> proposedDates;
        private final double costImpact;
        private final Instant createdAt;

        private ChangeStatus status = ChangeStatus.DRAFT;
        private final List<ReviewDecision> reviews = new ArrayList<>();

        private int maximumDelay;
        private int riskScore;

        ChangeRequest(
            String title,
            String requester,
            String reason,
            Priority priority,
            Map<String, ProposedDates> proposedDates,
            double costImpact
        ) {
            if (title == null || title.isBlank() ||
                requester == null || requester.isBlank() ||
                reason == null || reason.isBlank()) {
                throw new ValidationException(
                    "Incomplete change request."
                );
            }

            if (!Double.isFinite(costImpact)) {
                throw new ValidationException(
                    "Invalid cost impact."
                );
            }

            if (proposedDates == null || proposedDates.isEmpty()) {
                throw new ValidationException(
                    "At least one task must be changed."
                );
            }

            this.id = UUID.randomUUID().toString();
            this.title = title;
            this.requester = requester;
            this.reason = reason;
            this.priority = Objects.requireNonNull(priority);
            this.proposedDates = Map.copyOf(proposedDates);
            this.costImpact = costImpact;
            this.createdAt = Instant.now();
        }

        String id() {
            return id;
        }

        ChangeStatus status() {
            return status;
        }

        List<ReviewDecision> reviews() {
            return Collections.unmodifiableList(reviews);
        }
    }

    record ImpactReport(
        String changeId,
        int maximumDelay,
        double costImpact,
        int riskScore,
        List<String> findings
    ) {
        ImpactReport {
            findings = List.copyOf(findings);
        }
    }

    record ScheduleBaseline(
        int version,
        Instant createdAt,
        String description,
        Map<String, Task> tasks,
        double projectCost
    ) {
        ScheduleBaseline {
            tasks = Map.copyOf(tasks);
        }
    }

    interface ApprovalPolicy {
        boolean isEligible(Reviewer reviewer);
    }

    static class RoleBasedApprovalPolicy implements ApprovalPolicy {
        private final Set<Role> permittedRoles;

        RoleBasedApprovalPolicy(Set<Role> permittedRoles) {
            this.permittedRoles = Set.copyOf(permittedRoles);
        }

        @Override
        public boolean isEligible(Reviewer reviewer) {
            return permittedRoles.contains(reviewer.role());
        }
    }

    static class ScheduleRepository {
        private Map<String, Task> tasks = new HashMap<>();
        private final Map<String, ChangeRequest> changes =
            new HashMap<>();

        private final List<ScheduleBaseline> baselines =
            new ArrayList<>();

        void addTask(Task task) {
            if (tasks.containsKey(task.id())) {
                throw new ValidationException("Duplicate task.");
            }

            Map<String, Task> candidate = new HashMap<>(tasks);
            candidate.put(task.id(), task);

            validateDependencies(candidate);
            tasks = candidate;
        }

        Map<String, Task> taskSnapshot() {
            return Collections.unmodifiableMap(
                new HashMap<>(tasks)
            );
        }

        void saveChange(ChangeRequest change) {
            if (changes.putIfAbsent(change.id(), change) != null) {
                throw new ValidationException("Duplicate change.");
            }
        }

        ChangeRequest findChange(String id) {
            ChangeRequest change = changes.get(id);

            if (change == null) {
                throw new ValidationException(
                    "Change request not found."
                );
            }

            return change;
        }

        void saveBaseline(
            String description,
            double cost
        ) {
            baselines.add(new ScheduleBaseline(
                baselines.size() + 1,
                Instant.now(),
                description,
                tasks,
                cost
            ));
        }

        List<ScheduleBaseline> baselines() {
            return Collections.unmodifiableList(baselines);
        }

        void replaceTasks(Map<String, Task> candidate) {
            validateDependencies(candidate);
            tasks = new HashMap<>(candidate);
        }

        private void validateDependencies(
            Map<String, Task> candidate
        ) {
            Set<String> visiting = new HashSet<>();
            Set<String> visited = new HashSet<>();

            for (String id : candidate.keySet()) {
                visit(id, candidate, visiting, visited);
            }

            for (Task task : candidate.values()) {
                for (String dependency : task.dependencies()) {
                    Task predecessor = candidate.get(dependency);

                    if (predecessor == null) {
                        throw new ValidationException(
                            "Missing dependency: " + dependency
                        );
                    }

                    if (task.startDay() <= predecessor.endDay()) {
                        throw new ValidationException(
                            "Dependency overlap: " + task.id()
                        );
                    }
                }
            }
        }

        private void visit(
            String id,
            Map<String, Task> candidate,
            Set<String> visiting,
            Set<String> visited
        ) {
            if (visiting.contains(id)) {
                throw new ValidationException(
                    "Circular task dependency."
                );
            }

            if (visited.contains(id)) return;

            Task task = candidate.get(id);

            if (task == null) {
                throw new ValidationException("Unknown task.");
            }

            visiting.add(id);

            for (String dependency : task.dependencies()) {
                visit(dependency, candidate, visiting, visited);
            }

            visiting.remove(id);
            visited.add(id);
        }

        Map<String, ChangeRequest> changeSnapshot() {
            return Collections.unmodifiableMap(changes);
        }
    }

    static class ScheduleService {
        private final ScheduleRepository repository;
        private final ChangePolicy policy;
        private final ApprovalPolicy approvalPolicy;

        private final double approvedBudget;
        private double currentCost;

        private static final Map<ChangeStatus, Set<ChangeStatus>>
            TRANSITIONS = Map.of(
                ChangeStatus.DRAFT,
                Set.of(ChangeStatus.SUBMITTED, ChangeStatus.CANCELLED),

                ChangeStatus.SUBMITTED,
                Set.of(
                    ChangeStatus.UNDER_REVIEW,
                    ChangeStatus.CANCELLED
                ),

                ChangeStatus.UNDER_REVIEW,
                Set.of(
                    ChangeStatus.APPROVED,
                    ChangeStatus.REJECTED
                ),

                ChangeStatus.APPROVED,
                Set.of(
                    ChangeStatus.IMPLEMENTED,
                    ChangeStatus.CANCELLED
                ),

                ChangeStatus.REJECTED, Set.of(),
                ChangeStatus.IMPLEMENTED, Set.of(),
                ChangeStatus.CANCELLED, Set.of()
            );

        ScheduleService(
            ScheduleRepository repository,
            ChangePolicy policy,
            ApprovalPolicy approvalPolicy,
            double approvedBudget,
            double currentCost
        ) {
            this.repository = repository;
            this.policy = policy;
            this.approvalPolicy = approvalPolicy;
            this.approvedBudget = approvedBudget;
            this.currentCost = currentCost;

            if (approvedBudget <= 0 ||
                currentCost < 0 ||
                currentCost > approvedBudget) {
                throw new ValidationException(
                    "Invalid financial configuration."
                );
            }
        }

        private void transition(
            ChangeRequest change,
            ChangeStatus next
        ) {
            if (!TRANSITIONS.get(change.status).contains(next)) {
                throw new PolicyException(
                    "Invalid state transition: " +
                    change.status + " -> " + next
                );
            }

            change.status = next;
        }

        ChangeRequest submit(ChangeRequest change) {
            repository.saveChange(change);
            transition(change, ChangeStatus.SUBMITTED);
            return change;
        }

        ImpactReport assess(String changeId) {
            ChangeRequest change =
                repository.findChange(changeId);

            List<String> findings = new ArrayList<>();
            int maximumDelay = 0;

            Map<String, Task> tasks =
                repository.taskSnapshot();

            for (var entry : change.proposedDates.entrySet()) {
                Task task = tasks.get(entry.getKey());

                if (task == null) {
                    throw new ValidationException(
                        "Unknown task: " + entry.getKey()
                    );
                }

                if (task.progress() == 100) {
                    throw new PolicyException(
                        "Completed tasks cannot be rescheduled."
                    );
                }

                ProposedDates dates = entry.getValue();

                int delay = dates.endDay() - task.endDay();

                maximumDelay = Math.max(maximumDelay, delay);

                findings.add(
                    task.name() + ": end-date shift " +
                    delay + " days"
                );
            }

            int risk = (int) Math.min(
                100,
                Math.abs(maximumDelay) * 2 +
                Math.abs(change.costImpact) /
                approvedBudget * 100
            );

            change.maximumDelay = maximumDelay;
            change.riskScore = risk;

            return new ImpactReport(
                changeId,
                maximumDelay,
                change.costImpact,
                risk,
                findings
            );
        }

        void review(
            String changeId,
            Reviewer reviewer,
            Decision decision,
            String comments
        ) {
            ChangeRequest change =
                repository.findChange(changeId);

            if (!approvalPolicy.isEligible(reviewer)) {
                throw new PolicyException(
                    "Reviewer is not eligible."
                );
            }

            if (change.status == ChangeStatus.SUBMITTED) {
                transition(
                    change,
                    ChangeStatus.UNDER_REVIEW
                );
            }

            if (change.status != ChangeStatus.UNDER_REVIEW) {
                throw new PolicyException(
                    "Change is not awaiting review."
                );
            }

            boolean duplicate = change.reviews.stream()
                .anyMatch(review ->
                    review.reviewer().id().equals(reviewer.id())
                );

            if (duplicate) {
                throw new PolicyException(
                    "Reviewer has already decided."
                );
            }

            change.reviews.add(new ReviewDecision(
                reviewer,
                decision,
                comments == null ? "" : comments,
                Instant.now()
            ));

            if (decision == Decision.REJECT) {
                transition(change, ChangeStatus.REJECTED);
                return;
            }

            long approvals = change.reviews.stream()
                .filter(review ->
                    review.decision() == Decision.APPROVE
                )
                .count();

            if (approvals >= policy.requiredApprovals()) {
                transition(change, ChangeStatus.APPROVED);
            }
        }

        List<String> evaluateEligibility(
            ChangeRequest change
        ) {
            List<String> failures = new ArrayList<>();

            if (change.status != ChangeStatus.APPROVED) {
                failures.add("Required approval is missing.");
            }

            if (change.maximumDelay > policy.maximumDelayDays()) {
                failures.add("Delay limit exceeded.");
            }

            if (change.costImpact >
                approvedBudget * policy.maximumCostIncrease()) {
                failures.add("Budget increase limit exceeded.");
            }

            if (policy.requireBudgetAvailability() &&
                currentCost + change.costImpact > approvedBudget) {
                failures.add("Insufficient budget.");
            }

            if (currentCost + change.costImpact < 0) {
                failures.add("Project cost cannot be negative.");
            }

            return failures;
        }

        ScheduleBaseline implement(String changeId) {
            ChangeRequest change =
                repository.findChange(changeId);

            ImpactReport impact = assess(changeId);

            List<String> failures = evaluateEligibility(change);

            if (!failures.isEmpty()) {
                throw new PolicyException(
                    "Implementation blocked: " +
                    String.join("; ", failures)
                );
            }

            Map<String, Task> original =
                repository.taskSnapshot();

            Map<String, Task> candidate =
                new HashMap<>(original);

            for (var entry : change.proposedDates.entrySet()) {
                String taskId = entry.getKey();
                Task old = candidate.get(taskId);
                ProposedDates dates = entry.getValue();

                candidate.put(taskId, new Task(
                    old.id(),
                    old.name(),
                    dates.startDay(),
                    dates.endDay(),
                    old.progress(),
                    old.dependencies(),
                    old.resource()
                ));
            }

            double previousCost = currentCost;

            try {
                repository.replaceTasks(candidate);
                currentCost += change.costImpact;

                repository.saveBaseline(
                    "Approved change: " + change.id,
                    currentCost
                );

                transition(
                    change,
                    ChangeStatus.IMPLEMENTED
                );

                return repository.baselines().get(
                    repository.baselines().size() - 1
                );

            } catch (RuntimeException error) {
                repository.replaceTasks(original);
                currentCost = previousCost;
                throw error;
            }
        }

        Map<String, Object> report() {
            Map<String, Object> result = new HashMap<>();

            result.put("projectBudget", approvedBudget);
            result.put("currentCost", currentCost);
            result.put(
                "remainingBudget",
                approvedBudget - currentCost
            );
            result.put(
                "taskCount",
                repository.taskSnapshot().size()
            );
            result.put(
                "baselineCount",
                repository.baselines().size()
            );

            Map<ChangeStatus, Long> counts =
                new EnumMap<>(ChangeStatus.class);

            for (ChangeStatus status : ChangeStatus.values()) {
                long count = repository.changeSnapshot().values()
                    .stream()
                    .filter(change -> change.status == status)
                    .count();

                counts.put(status, count);
            }

            result.put("changeStatusCounts", counts);
            return result;
        }
    }

    public static void main(String[] args) {
        try {
            ScheduleRepository repository =
                new ScheduleRepository();

            repository.addTask(new Task(
                "T1", "Requirements",
                0, 4, 100, List.of(), "Planning"
            ));

            repository.addTask(new Task(
                "T2", "System Design",
                5, 9, 100, List.of("T1"), "Architecture"
            ));

            repository.addTask(new Task(
                "T3", "Development",
                10, 19, 40, List.of("T2"), "Engineering"
            ));

            repository.addTask(new Task(
                "T4", "Testing",
                20, 24, 0, List.of("T3"), "Quality"
            ));

            repository.saveBaseline(
                "Initial approved schedule",
                250000
            );

            ChangePolicy policy = new ChangePolicy(
                2,
                30,
                0.10,
                Set.of(
                    Role.TECHNICAL_DIRECTOR,
                    Role.PROJECT_SPONSOR,
                    Role.DEPARTMENT_HEAD
                ),
                true
            );

            ApprovalPolicy approvalPolicy =
                new RoleBasedApprovalPolicy(
                    policy.eligibleRoles()
                );

            ScheduleService service = new ScheduleService(
                repository,
                policy,
                approvalPolicy,
                500000,
                250000
            );

            Map<String, ProposedDates> proposed =
                Map.of(
                    "T3", new ProposedDates(10, 22),
                    "T4", new ProposedDates(23, 27)
                );

            ChangeRequest change = new ChangeRequest(
                "Extend development timeline",
                "Engineering Manager",
                "Integration testing requires additional time.",
                Priority.HIGH,
                proposed,
                15000
            );

            service.submit(change);

            ImpactReport impact = service.assess(change.id());

            System.out.println("IMPACT ASSESSMENT");
            System.out.println(impact);

            service.review(
                change.id(),
                new Reviewer(
                    "R1", "Technical Director",
                    Role.TECHNICAL_DIRECTOR
                ),
                Decision.APPROVE,
                "Technical impact accepted."
            );

            service.review(
                change.id(),
                new Reviewer(
                    "R2", "Project Sponsor",
                    Role.PROJECT_SPONSOR
                ),
                Decision.APPROVE,
                "Funding accepted."
            );

            ScheduleBaseline baseline =
                service.implement(change.id());

            System.out.println("\nNEW BASELINE");
            System.out.println(baseline);

            System.out.println("\nENTERPRISE REPORT");
            System.out.println(service.report());

            if (change.status() != ChangeStatus.IMPLEMENTED) {
                throw new AssertionError(
                    "Change implementation failed."
                );
            }

            System.out.println("\nAll enterprise governance tests passed.");

        } catch (ScheduleException error) {
            System.err.println(
                "Governance error: " + error.getMessage()
            );
            System.exit(1);
        }
    }
}
