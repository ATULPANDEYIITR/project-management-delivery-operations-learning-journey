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
import java.util.stream.Collectors;

/*
 * AGILE PRINCIPLES
 *
 * Enterprise-oriented Agile delivery management system.
 *
 * Features:
 * - Agile values and principles
 * - Product ownership and customer collaboration
 * - Product backlog management
 * - Sprint planning and execution
 * - Team capacity and work allocation
 * - Acceptance criteria
 * - Definition of Done
 * - Incremental product delivery
 * - Customer feedback
 * - Retrospective improvement
 * - Velocity and cycle-time metrics
 * - Immutable domain records
 * - Explicit workflow transitions
 *
 * Java 17, no third-party dependencies.
 */

public class AgilePrinciples {

    enum Priority {
        CRITICAL(1),
        HIGH(2),
        MEDIUM(3),
        LOW(4);

        private final int rank;

        Priority(int rank) {
            this.rank = rank;
        }

        int rank() {
            return rank;
        }
    }

    enum StoryStatus {
        BACKLOG,
        SELECTED,
        IN_PROGRESS,
        REVIEW,
        DONE,
        BLOCKED
    }

    enum SprintStatus {
        PLANNED,
        ACTIVE,
        COMPLETED,
        CANCELLED
    }

    enum EventType {
        STORY_CREATED,
        STORY_STARTED,
        STORY_COMPLETED,
        CUSTOMER_FEEDBACK,
        SPRINT_COMPLETED,
        IMPROVEMENT_CREATED
    }

    static class AgileException extends RuntimeException {
        AgileException(String message) {
            super(message);
        }
    }

    static class ValidationException extends AgileException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class WorkflowException extends AgileException {
        WorkflowException(String message) {
            super(message);
        }
    }

    record TeamMember(
        String id,
        String name,
        String role,
        int capacityPoints
    ) {
        TeamMember {
            requireText(id, "Member ID");
            requireText(name, "Member name");
            requireText(role, "Member role");

            if (capacityPoints < 0) {
                throw new ValidationException(
                    "Member capacity cannot be negative."
                );
            }
        }
    }

    record AcceptanceCriterion(
        String description
    ) {
        AcceptanceCriterion {
            requireText(description, "Acceptance criterion");
        }
    }

    record UserStory(
        String id,
        String title,
        String description,
        int businessValue,
        int effort,
        Priority priority,
        List<AcceptanceCriterion> criteria
    ) {
        UserStory {
            requireText(id, "Story ID");
            requireText(title, "Story title");
            requireText(description, "Story description");

            Objects.requireNonNull(priority, "Priority is required.");

            if (businessValue < 1 || businessValue > 100) {
                throw new ValidationException(
                    "Business value must be between 1 and 100."
                );
            }

            if (effort < 1 || effort > 100) {
                throw new ValidationException(
                    "Effort must be between 1 and 100."
                );
            }

            if (criteria == null || criteria.isEmpty()) {
                throw new ValidationException(
                    "Acceptance criteria are required."
                );
            }

            criteria = List.copyOf(criteria);
        }

        double valueRatio() {
            return (double) businessValue / effort;
        }
    }

    record StorySnapshot(
        UserStory story,
        StoryStatus status,
        Optional<String> assignee,
        Optional<Instant> startedAt,
        Optional<Instant> completedAt
    ) {}

    record AgileEvent(
        String id,
        EventType type,
        Instant occurredAt,
        String entityId,
        String description
    ) {}

    record CustomerFeedback(
        String id,
        String sprintId,
        String message,
        Instant receivedAt
    ) {}

    record ImprovementAction(
        String id,
        String description,
        String owner,
        boolean completed
    ) {
        ImprovementAction complete() {
            return new ImprovementAction(
                id,
                description,
                owner,
                true
            );
        }
    }

    record SprintReport(
        String sprintName,
        int committedPoints,
        int completedPoints,
        int incompleteStories,
        double completionRate
    ) {}

    record ProjectReport(
        String projectName,
        int backlogItems,
        int completedItems,
        int blockedItems,
        int feedbackItems,
        double velocity
    ) {}

    static void requireText(String value, String field) {
        if (value == null || value.isBlank()) {
            throw new ValidationException(
                field + " cannot be empty."
            );
        }
    }

    interface AgilePolicy {
        void validateSprint(
            List<StorySnapshot> stories,
            int capacity
        );
    }

    static final class CapacityPolicy implements AgilePolicy {

        @Override
        public void validateSprint(
            List<StorySnapshot> stories,
            int capacity
        ) {
            int total = stories.stream()
                .mapToInt(snapshot -> snapshot.story().effort())
                .sum();

            if (total > capacity) {
                throw new ValidationException(
                    "Sprint effort exceeds team capacity."
                );
            }
        }
    }

    static final class DefinitionOfDonePolicy {

        void validate(
            UserStory story,
            Set<String> passedCriteria
        ) {
            Set<String> required = story.criteria()
                .stream()
                .map(AcceptanceCriterion::description)
                .collect(Collectors.toSet());

            Set<String> missing = new HashSet<>(required);
            missing.removeAll(passedCriteria);

            if (!missing.isEmpty()) {
                throw new ValidationException(
                    "Definition of Done not satisfied: " + missing
                );
            }
        }
    }

    static final class AgileSprint {

        private final String id;
        private final String name;
        private final String goal;
        private final Instant startDate;
        private final Instant endDate;

        private SprintStatus status = SprintStatus.PLANNED;

        private final List<String> storyIds = new ArrayList<>();

        private final List<CustomerFeedback> feedback =
            new ArrayList<>();

        AgileSprint(
            String name,
            String goal,
            Instant startDate,
            int durationDays
        ) {
            requireText(name, "Sprint name");
            requireText(goal, "Sprint goal");

            Objects.requireNonNull(startDate);

            if (durationDays < 1 || durationDays > 30) {
                throw new ValidationException(
                    "Sprint duration must be 1 to 30 days."
                );
            }

            this.id = UUID.randomUUID().toString();
            this.name = name;
            this.goal = goal;
            this.startDate = startDate;
            this.endDate = startDate.plus(
                Duration.ofDays(durationDays)
            );
        }

        String id() {
            return id;
        }

        String name() {
            return name;
        }

        String goal() {
            return goal;
        }

        SprintStatus status() {
            return status;
        }
    }

    static final class AgileProject {

        private final String name;
        private final String customer;

        private final Map<String, TeamMember> members =
            new HashMap<>();

        private final Map<String, StorySnapshot> backlog =
            new HashMap<>();

        private final Map<String, AgileSprint> sprints =
            new HashMap<>();

        private final List<AgileEvent> events =
            new ArrayList<>();

        private final List<CustomerFeedback> feedback =
            new ArrayList<>();

        private final List<ImprovementAction> improvements =
            new ArrayList<>();

        private final AgilePolicy capacityPolicy =
            new CapacityPolicy();

        private final DefinitionOfDonePolicy donePolicy =
            new DefinitionOfDonePolicy();

        AgileProject(String name, String customer) {
            requireText(name, "Project name");
            requireText(customer, "Customer");

            this.name = name;
            this.customer = customer;
        }

        private void record(
            EventType type,
            String entityId,
            String description
        ) {
            events.add(new AgileEvent(
                UUID.randomUUID().toString(),
                type,
                Instant.now(),
                entityId,
                description
            ));
        }

        void addMember(TeamMember member) {
            if (members.containsKey(member.id())) {
                throw new ValidationException(
                    "Duplicate member identifier."
                );
            }

            members.put(member.id(), member);
        }

        private int teamCapacity() {
            return members.values()
                .stream()
                .mapToInt(TeamMember::capacityPoints)
                .sum();
        }

        void addStory(UserStory story) {
            if (backlog.containsKey(story.id())) {
                throw new ValidationException(
                    "Duplicate story identifier."
                );
            }

            StorySnapshot snapshot = new StorySnapshot(
                story,
                StoryStatus.BACKLOG,
                Optional.empty(),
                Optional.empty(),
                Optional.empty()
            );

            backlog.put(story.id(), snapshot);

            record(
                EventType.STORY_CREATED,
                story.id(),
                story.title()
            );
        }

        List<UserStory> prioritizeBacklog() {
            return backlog.values()
                .stream()
                .filter(s -> s.status() == StoryStatus.BACKLOG)
                .map(StorySnapshot::story)
                .sorted(
                    Comparator
                        .comparingInt(
                            (UserStory s) -> s.priority().rank()
                        )
                        .thenComparing(
                            Comparator.comparingDouble(
                                UserStory::valueRatio
                            ).reversed()
                        )
                        .thenComparingInt(UserStory::effort)
                )
                .toList();
        }

        AgileSprint createSprint(
            String name,
            String goal,
            Instant startDate,
            int durationDays
        ) {
            AgileSprint sprint = new AgileSprint(
                name,
                goal,
                startDate,
                durationDays
            );

            if (sprints.values().stream().anyMatch(
                existing -> existing.name().equals(name)
            )) {
                throw new ValidationException(
                    "Sprint name already exists."
                );
            }

            sprints.put(sprint.id(), sprint);

            return sprint;
        }

        private StorySnapshot getStory(String id) {
            StorySnapshot story = backlog.get(id);

            if (story == null) {
                throw new ValidationException(
                    "Unknown story: " + id
                );
            }

            return story;
        }

        private AgileSprint getSprint(String id) {
            AgileSprint sprint = sprints.get(id);

            if (sprint == null) {
                throw new ValidationException(
                    "Unknown sprint: " + id
                );
            }

            return sprint;
        }

        private void updateStory(
            String id,
            StoryStatus status,
            Optional<String> assignee,
            Optional<Instant> startedAt,
            Optional<Instant> completedAt
        ) {
            StorySnapshot current = getStory(id);

            backlog.put(id, new StorySnapshot(
                current.story(),
                status,
                assignee,
                startedAt,
                completedAt
            ));
        }

        void planSprint(
            String sprintId,
            List<String> selectedIds
        ) {
            AgileSprint sprint = getSprint(sprintId);

            if (sprint.status != SprintStatus.PLANNED) {
                throw new WorkflowException(
                    "Sprint is not in planned state."
                );
            }

            if (selectedIds == null || selectedIds.isEmpty()) {
                throw new ValidationException(
                    "Sprint cannot have empty selection."
                );
            }

            if (new HashSet<>(selectedIds).size()
                != selectedIds.size()) {
                throw new ValidationException(
                    "Duplicate story selection."
                );
            }

            List<StorySnapshot> selected = selectedIds.stream()
                .map(this::getStory)
                .toList();

            if (selected.stream().anyMatch(
                s -> s.status() != StoryStatus.BACKLOG
            )) {
                throw new WorkflowException(
                    "Selected stories must be in backlog."
                );
            }

            capacityPolicy.validateSprint(
                selected,
                teamCapacity()
            );

            // State changes happen only after all validations pass.
            for (StorySnapshot snapshot : selected) {
                updateStory(
                    snapshot.story().id(),
                    StoryStatus.SELECTED,
                    Optional.empty(),
                    Optional.empty(),
                    Optional.empty()
                );
            }

            sprint.storyIds.addAll(selectedIds);
        }

        void startSprint(String sprintId) {
            AgileSprint sprint = getSprint(sprintId);

            if (sprint.status != SprintStatus.PLANNED) {
                throw new WorkflowException(
                    "Sprint cannot be started."
                );
            }

            if (sprint.storyIds.isEmpty()) {
                throw new WorkflowException(
                    "Empty sprint cannot start."
                );
            }

            sprint.status = SprintStatus.ACTIVE;
        }

        void startStory(String storyId, String memberId) {
            StorySnapshot snapshot = getStory(storyId);

            if (snapshot.status() != StoryStatus.SELECTED) {
                throw new WorkflowException(
                    "Story must be selected."
                );
            }

            if (!members.containsKey(memberId)) {
                throw new ValidationException(
                    "Unknown team member."
                );
            }

            updateStory(
                storyId,
                StoryStatus.IN_PROGRESS,
                Optional.of(memberId),
                Optional.of(Instant.now()),
                Optional.empty()
            );

            record(
                EventType.STORY_STARTED,
                storyId,
                "Work started by " + members.get(memberId).name()
            );
        }

        void submitForReview(String storyId) {
            StorySnapshot snapshot = getStory(storyId);

            if (snapshot.status() != StoryStatus.IN_PROGRESS) {
                throw new WorkflowException(
                    "Story is not in progress."
                );
            }

            updateStory(
                storyId,
                StoryStatus.REVIEW,
                snapshot.assignee(),
                snapshot.startedAt(),
                Optional.empty()
            );
        }

        void completeStory(
            String storyId,
            Set<String> passedCriteria
        ) {
            StorySnapshot snapshot = getStory(storyId);

            if (
                snapshot.status() != StoryStatus.IN_PROGRESS &&
                snapshot.status() != StoryStatus.REVIEW
            ) {
                throw new WorkflowException(
                    "Story cannot be completed."
                );
            }

            donePolicy.validate(
                snapshot.story(),
                passedCriteria
            );

            updateStory(
                storyId,
                StoryStatus.DONE,
                snapshot.assignee(),
                snapshot.startedAt(),
                Optional.of(Instant.now())
            );

            record(
                EventType.STORY_COMPLETED,
                storyId,
                snapshot.story().title()
            );
        }

        void blockStory(String storyId, String reason) {
            requireText(reason, "Block reason");

            StorySnapshot snapshot = getStory(storyId);

            if (
                snapshot.status() != StoryStatus.IN_PROGRESS &&
                snapshot.status() != StoryStatus.REVIEW
            ) {
                throw new WorkflowException(
                    "Story cannot be blocked."
                );
            }

            updateStory(
                storyId,
                StoryStatus.BLOCKED,
                snapshot.assignee(),
                snapshot.startedAt(),
                Optional.empty()
            );
        }

        void unblockStory(String storyId) {
            StorySnapshot snapshot = getStory(storyId);

            if (snapshot.status() != StoryStatus.BLOCKED) {
                throw new WorkflowException(
                    "Story is not blocked."
                );
            }

            updateStory(
                storyId,
                StoryStatus.IN_PROGRESS,
                snapshot.assignee(),
                snapshot.startedAt(),
                Optional.empty()
            );
        }

        void recordCustomerFeedback(
            String sprintId,
            String message
        ) {
            AgileSprint sprint = getSprint(sprintId);

            requireText(message, "Customer feedback");

            if (sprint.status != SprintStatus.ACTIVE) {
                throw new WorkflowException(
                    "Feedback requires an active sprint."
                );
            }

            CustomerFeedback item = new CustomerFeedback(
                UUID.randomUUID().toString(),
                sprintId,
                message,
                Instant.now()
            );

            feedback.add(item);
            sprint.feedback.add(item);

            record(
                EventType.CUSTOMER_FEEDBACK,
                sprintId,
                message
            );
        }

        SprintReport completeSprint(String sprintId) {
            AgileSprint sprint = getSprint(sprintId);

            if (sprint.status != SprintStatus.ACTIVE) {
                throw new WorkflowException(
                    "Sprint is not active."
                );
            }

            int committed = 0;
            int completed = 0;
            int incomplete = 0;

            for (String storyId : sprint.storyIds) {
                StorySnapshot snapshot = getStory(storyId);

                committed += snapshot.story().effort();

                if (snapshot.status() == StoryStatus.DONE) {
                    completed += snapshot.story().effort();
                } else {
                    incomplete++;

                    updateStory(
                        storyId,
                        StoryStatus.BACKLOG,
                        Optional.empty(),
                        Optional.empty(),
                        Optional.empty()
                    );
                }
            }

            sprint.status = SprintStatus.COMPLETED;

            double rate = committed == 0
                ? 0.0
                : 100.0 * completed / committed;

            SprintReport report = new SprintReport(
                sprint.name(),
                committed,
                completed,
                incomplete,
                rate
            );

            record(
                EventType.SPRINT_COMPLETED,
                sprintId,
                sprint.name()
            );

            return report;
        }

        void addImprovement(String description, String ownerId) {
            requireText(description, "Improvement description");

            if (!members.containsKey(ownerId)) {
                throw new ValidationException(
                    "Improvement owner is not a team member."
                );
            }

            improvements.add(new ImprovementAction(
                UUID.randomUUID().toString(),
                description,
                ownerId,
                false
            ));

            record(
                EventType.IMPROVEMENT_CREATED,
                ownerId,
                description
            );
        }

        double calculateVelocity() {
            List<AgileSprint> completedSprints = sprints.values()
                .stream()
                .filter(s -> s.status == SprintStatus.COMPLETED)
                .toList();

            if (completedSprints.isEmpty()) {
                return 0.0;
            }

            int start = Math.max(0, completedSprints.size() - 3);

            List<AgileSprint> recent =
                completedSprints.subList(
                    start,
                    completedSprints.size()
                );

            return recent.stream()
                .mapToInt(sprint -> sprint.storyIds.stream()
                    .map(this::getStory)
                    .filter(s -> s.status() == StoryStatus.DONE)
                    .mapToInt(s -> s.story().effort())
                    .sum()
                )
                .average()
                .orElse(0.0);
        }

        ProjectReport report() {
            List<StorySnapshot> stories =
                new ArrayList<>(backlog.values());

            return new ProjectReport(
                name,
                stories.size(),
                (int) stories.stream().filter(
                    s -> s.status() == StoryStatus.DONE
                ).count(),
                (int) stories.stream().filter(
                    s -> s.status() == StoryStatus.BLOCKED
                ).count(),
                feedback.size(),
                calculateVelocity()
            );
        }

        void printEvents() {
            for (AgileEvent event : events) {
                System.out.printf(
                    "%s | %s | %s%n",
                    event.occurredAt(),
                    event.type(),
                    event.description()
                );
            }
        }
    }

    public static void main(String[] args) {

        try {
            AgileProject project = new AgileProject(
                "Digital Banking Platform",
                "Banking Customer"
            );

            TeamMember developer = new TeamMember(
                "M001",
                "Asha",
                "Developer",
                12
            );

            TeamMember tester = new TeamMember(
                "M002",
                "Rahul",
                "Tester",
                8
            );

            TeamMember designer = new TeamMember(
                "M003",
                "Meera",
                "Designer",
                5
            );

            project.addMember(developer);
            project.addMember(tester);
            project.addMember(designer);

            UserStory login = new UserStory(
                "US-001",
                "Secure Login",
                "Implement secure customer authentication.",
                95,
                5,
                Priority.CRITICAL,
                List.of(
                    new AcceptanceCriterion("Login succeeds"),
                    new AcceptanceCriterion(
                        "Invalid credentials rejected"
                    )
                )
            );

            UserStory dashboard = new UserStory(
                "US-002",
                "Account Dashboard",
                "Display balances and account transactions.",
                85,
                8,
                Priority.HIGH,
                List.of(
                    new AcceptanceCriterion("Balances displayed"),
                    new AcceptanceCriterion(
                        "Transactions displayed"
                    )
                )
            );

            UserStory export = new UserStory(
                "US-003",
                "Transaction Export",
                "Export transaction history.",
                65,
                5,
                Priority.MEDIUM,
                List.of(
                    new AcceptanceCriterion(
                        "CSV export available"
                    )
                )
            );

            project.addStory(login);
            project.addStory(dashboard);
            project.addStory(export);

            AgileSprint sprint = project.createSprint(
                "Sprint 1",
                "Deliver secure authentication and account visibility.",
                Instant.now(),
                14
            );

            List<String> selected = project.prioritizeBacklog()
                .stream()
                .limit(2)
                .map(UserStory::id)
                .toList();

            project.planSprint(sprint.id(), selected);
            project.startSprint(sprint.id());

            project.startStory(login.id(), developer.id());

            project.submitForReview(login.id());

            project.completeStory(
                login.id(),
                Set.of(
                    "Login succeeds",
                    "Invalid credentials rejected"
                )
            );

            project.startStory(dashboard.id(), designer.id());

            project.completeStory(
                dashboard.id(),
                Set.of(
                    "Balances displayed",
                    "Transactions displayed"
                )
            );

            project.recordCustomerFeedback(
                sprint.id(),
                "Customers requested clearer transaction descriptions."
            );

            SprintReport sprintReport =
                project.completeSprint(sprint.id());

            project.addImprovement(
                "Improve acceptance criteria during refinement.",
                tester.id()
            );

            System.out.println("\nSPRINT REPORT");
            System.out.println(sprintReport);

            System.out.println("\nPROJECT REPORT");
            System.out.println(project.report());

            System.out.println("\nEVENT HISTORY");
            project.printEvents();

            // Demonstrate capacity and workflow failure handling.
            try {
                project.startStory(export.id(), developer.id());
            } catch (WorkflowException exception) {
                System.out.println(
                    "\nExpected workflow rejection: "
                    + exception.getMessage()
                );
            }

        } catch (AgileException exception) {
            System.err.println(
                "Agile execution failed: " + exception.getMessage()
            );

            System.exit(1);
        }
    }
}
