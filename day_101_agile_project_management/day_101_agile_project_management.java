/*
 * INTRODUCTION TO AGILE PROJECT MANAGEMENT
 *
 * Enterprise-oriented Scrum project management model.
 *
 * Java 17
 * No third-party dependencies.
 *
 * Features:
 * - Typed Agile domain entities
 * - Product backlog management
 * - Sprint planning
 * - Capacity and estimation policies
 * - User story state transitions
 * - Acceptance criteria
 * - Definition of Done
 * - Daily Scrum
 * - Sprint review
 * - Sprint retrospective
 * - Velocity analytics
 * - Immutable reporting structures
 * - Validation and custom exceptions
 */

import java.time.LocalDate;
import java.time.Instant;
import java.util.*;
import java.util.stream.Collectors;


// ============================================================
// MAIN APPLICATION
// ============================================================

public class AgileProjectManagement {

    public static void main(String[] args) {
        try {
            AgileProjectService service = new AgileProjectService(
                "Digital Banking Platform",
                "Product Owner",
                "Scrum Master",
                new StandardSprintPolicy(20)
            );

            UserStory authentication = service.createStory(
                "Customer Authentication",
                "Implement secure customer login.",
                List.of(
                    "Valid credentials authenticate",
                    "Invalid credentials are rejected",
                    "Failed attempts are rate limited"
                ),
                8,
                Priority.CRITICAL,
                95
            );

            UserStory dashboard = service.createStory(
                "Account Dashboard",
                "Display customer account balances.",
                List.of(
                    "Balances are displayed",
                    "Account access is authorized"
                ),
                5,
                Priority.HIGH,
                85
            );

            UserStory history = service.createStory(
                "Transaction History",
                "Display recent transactions.",
                List.of(
                    "Transactions are sorted",
                    "Pagination is supported"
                ),
                8,
                Priority.MEDIUM,
                70
            );

            service.markReady(authentication.id());
            service.markReady(dashboard.id());
            service.markReady(history.id());

            Sprint sprint = service.createSprint(
                "Sprint 1",
                LocalDate.now(),
                LocalDate.now().plusDays(13)
            );

            service.planSprint(
                sprint.id(),
                List.of(authentication.id(), dashboard.id())
            );

            service.startSprint(sprint.id());

            service.assign(authentication.id(), "Developer A");
            service.submitForReview(authentication.id());

            service.completeStory(
                authentication.id(),
                Set.copyOf(authentication.acceptanceCriteria())
            );

            service.recordDailyScrum(sprint.id(), 5);

            service.assign(dashboard.id(), "Developer B");
            service.submitForReview(dashboard.id());

            service.completeStory(
                dashboard.id(),
                Set.copyOf(dashboard.acceptanceCriteria())
            );

            service.recordDailyScrum(sprint.id(), 0);
            service.completeSprint(sprint.id());

            service.recordSprintReview(
                sprint.id(),
                "Stakeholders accepted the delivered increment."
            );

            service.recordRetrospective(
                sprint.id(),
                List.of("Clear sprint goals", "Good collaboration"),
                List.of("Improve integration testing"),
                List.of("Add automated integration tests")
            );

            System.out.println("\nAGILE PROJECT REPORT");
            System.out.println("==============================");
            System.out.println("Project: " + service.projectName());

            service.getPrioritizedBacklog().forEach(System.out::println);

            System.out.println("\nSPRINT METRICS");
            System.out.println(service.metrics(sprint.id()));

            System.out.println(
                "Average velocity: " + service.averageVelocity()
            );

            System.out.println("\nEVENT HISTORY");

            service.events().forEach(System.out::println);

            // Invalid transitions are rejected by the domain model.
            try {
                service.submitForReview(history.id());
            } catch (AgileException exception) {
                System.out.println(
                    "Expected validation failure: " +
                    exception.getMessage()
                );
            }

        } catch (AgileException exception) {
            System.err.println(
                "Agile workflow failed: " + exception.getMessage()
            );
            System.exit(1);
        }
    }
}


// ============================================================
// DOMAIN ENUMERATIONS
// ============================================================

enum Priority {
    CRITICAL(1),
    HIGH(2),
    MEDIUM(3),
    LOW(4);

    private final int rank;

    Priority(int rank) {
        this.rank = rank;
    }

    public int rank() {
        return rank;
    }
}

enum StoryStatus {
    BACKLOG,
    READY,
    IN_PROGRESS,
    REVIEW,
    DONE
}

enum SprintStatus {
    PLANNED,
    ACTIVE,
    COMPLETED,
    CANCELLED
}


// ============================================================
// EXCEPTIONS
// ============================================================

class AgileException extends RuntimeException {
    public AgileException(String message) {
        super(message);
    }
}

class AgileValidationException extends AgileException {
    public AgileValidationException(String message) {
        super(message);
    }
}

class AgileWorkflowException extends AgileException {
    public AgileWorkflowException(String message) {
        super(message);
    }
}

class SprintCapacityException extends AgileException {
    public SprintCapacityException(String message) {
        super(message);
    }
}


// ============================================================
// VALIDATION
// ============================================================

final class Validation {

    private Validation() {}

    static String requiredText(String value, String field) {
        if (value == null || value.isBlank()) {
            throw new AgileValidationException(
                field + " cannot be empty."
            );
        }
        return value.trim();
    }

    static int boundedInteger(
        int value,
        String field,
        int minimum,
        int maximum
    ) {
        if (value < minimum || value > maximum) {
            throw new AgileValidationException(
                field + " must be between " +
                minimum + " and " + maximum
            );
        }
        return value;
    }

    static List<String> criteria(List<String> values) {
        if (values == null || values.isEmpty()) {
            throw new AgileValidationException(
                "Acceptance criteria are required."
            );
        }

        List<String> result = values.stream()
            .map(value -> requiredText(value, "Criterion"))
            .toList();

        if (new HashSet<>(result).size() != result.size()) {
            throw new AgileValidationException(
                "Duplicate acceptance criteria."
            );
        }

        return result;
    }
}


// ============================================================
// USER STORY
// ============================================================

record UserStory(
    UUID id,
    String title,
    String description,
    List<String> acceptanceCriteria,
    int storyPoints,
    Priority priority,
    int businessValue,
    StoryStatus status,
    String assignee,
    Instant createdAt,
    Instant completedAt
) {

    UserStory {
        Objects.requireNonNull(id);
        Objects.requireNonNull(priority);
        Objects.requireNonNull(status);
        Objects.requireNonNull(createdAt);

        title = Validation.requiredText(title, "Title");
        description = Validation.requiredText(
            description,
            "Description"
        );

        acceptanceCriteria = Validation.criteria(
            acceptanceCriteria
        );

        Validation.boundedInteger(
            storyPoints, "Story points", 1, 100
        );

        Validation.boundedInteger(
            businessValue, "Business value", 1, 100
        );
    }

    UserStory transition(StoryStatus next) {
        boolean allowed = switch (status) {
            case BACKLOG -> next == StoryStatus.READY;
            case READY -> next == StoryStatus.IN_PROGRESS;
            case IN_PROGRESS -> next == StoryStatus.REVIEW;
            case REVIEW ->
                next == StoryStatus.DONE ||
                next == StoryStatus.IN_PROGRESS;
            case DONE -> false;
        };

        if (!allowed) {
            throw new AgileWorkflowException(
                "Invalid transition: " + status + " -> " + next
            );
        }

        return new UserStory(
            id,
            title,
            description,
            acceptanceCriteria,
            storyPoints,
            priority,
            businessValue,
            next,
            assignee,
            createdAt,
            next == StoryStatus.DONE ? Instant.now() : completedAt
        );
    }

    UserStory assign(String developer) {
        return new UserStory(
            id,
            title,
            description,
            acceptanceCriteria,
            storyPoints,
            priority,
            businessValue,
            status,
            Validation.requiredText(developer, "Assignee"),
            createdAt,
            completedAt
        );
    }

    @Override
    public String toString() {
        return String.format(
            "%-25s | %-12s | %-10s | %2d points | value %d",
            title,
            priority,
            status,
            storyPoints,
            businessValue
        );
    }
}


// ============================================================
// SPRINT
// ============================================================

record Sprint(
    UUID id,
    String name,
    LocalDate startDate,
    LocalDate endDate,
    SprintStatus status,
    List<UUID> storyIds,
    List<Integer> dailyRemaining
) {

    Sprint {
        Objects.requireNonNull(id);
        Objects.requireNonNull(status);

        name = Validation.requiredText(name, "Sprint name");

        Objects.requireNonNull(startDate);
        Objects.requireNonNull(endDate);

        if (!endDate.isAfter(startDate)) {
            throw new AgileValidationException(
                "Sprint end date must follow start date."
            );
        }

        storyIds = List.copyOf(storyIds);
        dailyRemaining = List.copyOf(dailyRemaining);
    }

    Sprint withStatus(SprintStatus next) {
        return new Sprint(
            id, name, startDate, endDate,
            next, storyIds, dailyRemaining
        );
    }

    Sprint withStories(List<UUID> ids) {
        return new Sprint(
            id, name, startDate, endDate,
            status, ids, dailyRemaining
        );
    }

    Sprint addSnapshot(int points) {
        List<Integer> updated = new ArrayList<>(dailyRemaining);
        updated.add(points);

        return new Sprint(
            id, name, startDate, endDate,
            status, storyIds, updated
        );
    }
}


// ============================================================
// SPRINT CAPACITY POLICY
// ============================================================

interface SprintPolicy {
    void validateCommitment(int committedPoints);
}

final class StandardSprintPolicy implements SprintPolicy {

    private final int capacity;

    StandardSprintPolicy(int capacity) {
        this.capacity = Validation.boundedInteger(
            capacity,
            "Sprint capacity",
            1,
            10000
        );
    }

    @Override
    public void validateCommitment(int committedPoints) {
        if (committedPoints > capacity) {
            throw new SprintCapacityException(
                "Commitment " + committedPoints +
                " exceeds capacity " + capacity
            );
        }
    }
}


// ============================================================
// REPORTING RECORDS
// ============================================================

record SprintMetrics(
    int committedPoints,
    int completedPoints,
    int remainingPoints,
    double completionPercentage,
    int velocity,
    List<Integer> burndown
) {
    SprintMetrics {
        burndown = List.copyOf(burndown);
    }
}

record AgileEvent(
    UUID id,
    String type,
    String description,
    Instant timestamp
) {}

record Retrospective(
    UUID sprintId,
    List<String> wentWell,
    List<String> improvements,
    List<String> actions,
    Instant timestamp
) {
    Retrospective {
        wentWell = List.copyOf(wentWell);
        improvements = List.copyOf(improvements);
        actions = List.copyOf(actions);
    }
}


// ============================================================
// AGILE PROJECT SERVICE
// ============================================================

class AgileProjectService {

    private final String projectName;
    private final String productOwner;
    private final String scrumMaster;
    private final SprintPolicy sprintPolicy;

    private final Map<UUID, UserStory> backlog = new LinkedHashMap<>();
    private final Map<UUID, Sprint> sprints = new LinkedHashMap<>();

    private final List<AgileEvent> events = new ArrayList<>();
    private final List<String> sprintReviews = new ArrayList<>();
    private final List<Retrospective> retrospectives = new ArrayList<>();

    AgileProjectService(
        String projectName,
        String productOwner,
        String scrumMaster,
        SprintPolicy sprintPolicy
    ) {
        this.projectName = Validation.requiredText(
            projectName, "Project name"
        );

        this.productOwner = Validation.requiredText(
            productOwner, "Product Owner"
        );

        this.scrumMaster = Validation.requiredText(
            scrumMaster, "Scrum Master"
        );

        this.sprintPolicy = Objects.requireNonNull(sprintPolicy);
    }

    String projectName() {
        return projectName;
    }

    List<AgileEvent> events() {
        return List.copyOf(events);
    }

    private void record(String type, String description) {
        events.add(new AgileEvent(
            UUID.randomUUID(),
            type,
            description,
            Instant.now()
        ));
    }

    private UserStory requireStory(UUID id) {
        UserStory story = backlog.get(id);

        if (story == null) {
            throw new AgileValidationException(
                "User story does not exist: " + id
            );
        }

        return story;
    }

    private Sprint requireSprint(UUID id) {
        Sprint sprint = sprints.get(id);

        if (sprint == null) {
            throw new AgileValidationException(
                "Sprint does not exist: " + id
            );
        }

        return sprint;
    }

    private void updateStory(UUID id, UserStory updated) {
        backlog.put(id, updated);
    }

    public UserStory createStory(
        String title,
        String description,
        List<String> criteria,
        int points,
        Priority priority,
        int businessValue
    ) {
        UserStory story = new UserStory(
            UUID.randomUUID(),
            title,
            description,
            criteria,
            points,
            priority,
            businessValue,
            StoryStatus.BACKLOG,
            null,
            Instant.now(),
            null
        );

        backlog.put(story.id(), story);

        record("STORY_CREATED", story.title());

        return story;
    }

    public void markReady(UUID storyId) {
        UserStory story = requireStory(storyId);

        updateStory(
            storyId,
            story.transition(StoryStatus.READY)
        );

        record("STORY_READY", story.title());
    }

    public List<UserStory> getPrioritizedBacklog() {
        return backlog.values().stream()
            .sorted(
                Comparator
                    .comparingInt(
                        (UserStory s) -> s.priority().rank()
                    )
                    .thenComparing(
                        Comparator.comparingInt(
                            UserStory::businessValue
                        ).reversed()
                    )
                    .thenComparing(UserStory::title)
            )
            .toList();
    }

    public Sprint createSprint(
        String name,
        LocalDate start,
        LocalDate end
    ) {
        Sprint sprint = new Sprint(
            UUID.randomUUID(),
            name,
            start,
            end,
            SprintStatus.PLANNED,
            List.of(),
            List.of()
        );

        sprints.put(sprint.id(), sprint);
        record("SPRINT_CREATED", sprint.name());

        return sprint;
    }

    public void planSprint(UUID sprintId, List<UUID> storyIds) {
        Sprint sprint = requireSprint(sprintId);

        if (sprint.status() != SprintStatus.PLANNED) {
            throw new AgileWorkflowException(
                "Sprint is not available for planning."
            );
        }

        if (storyIds == null || storyIds.isEmpty()) {
            throw new AgileValidationException(
                "Sprint requires at least one story."
            );
        }

        if (new HashSet<>(storyIds).size() != storyIds.size()) {
            throw new AgileValidationException(
                "Duplicate story allocation."
            );
        }

        int commitment = 0;

        for (UUID id : storyIds) {
            UserStory story = requireStory(id);

            if (story.status() != StoryStatus.READY) {
                throw new AgileWorkflowException(
                    "Only READY stories can be selected."
                );
            }

            boolean allocated = sprints.values().stream()
                .filter(s ->
                    s.status() == SprintStatus.PLANNED ||
                    s.status() == SprintStatus.ACTIVE
                )
                .anyMatch(s -> s.storyIds().contains(id));

            if (allocated) {
                throw new AgileWorkflowException(
                    "Story already allocated to another sprint."
                );
            }

            commitment += story.storyPoints();
        }

        sprintPolicy.validateCommitment(commitment);

        sprints.put(sprintId, sprint.withStories(storyIds));

        record(
            "SPRINT_PLANNED",
            sprint.name() + ": " + commitment + " points"
        );
    }

    public void startSprint(UUID sprintId) {
        Sprint sprint = requireSprint(sprintId);

        if (sprint.status() != SprintStatus.PLANNED) {
            throw new AgileWorkflowException(
                "Sprint cannot be started."
            );
        }

        if (sprint.storyIds().isEmpty()) {
            throw new AgileWorkflowException(
                "Empty sprint is not permitted."
            );
        }

        if (LocalDate.now().isBefore(sprint.startDate()) ||
            LocalDate.now().isAfter(sprint.endDate())) {
            throw new AgileWorkflowException(
                "Current date is outside sprint dates."
            );
        }

        boolean anotherActive = sprints.values().stream()
            .anyMatch(s -> s.status() == SprintStatus.ACTIVE);

        if (anotherActive) {
            throw new AgileWorkflowException(
                "Another sprint is active."
            );
        }

        // Validate before applying mutations to prevent partial startup.
        for (UUID id : sprint.storyIds()) {
            if (requireStory(id).status() != StoryStatus.READY) {
                throw new AgileWorkflowException(
                    "Invalid story state during sprint startup."
                );
            }
        }

        for (UUID id : sprint.storyIds()) {
            updateStory(
                id,
                requireStory(id).transition(StoryStatus.IN_PROGRESS)
            );
        }

        sprints.put(
            sprintId,
            sprint.withStatus(SprintStatus.ACTIVE)
        );

        record("SPRINT_STARTED", sprint.name());
    }

    public void assign(UUID storyId, String developer) {
        UserStory story = requireStory(storyId);

        if (story.status() != StoryStatus.IN_PROGRESS) {
            throw new AgileWorkflowException(
                "Story is not in progress."
            );
        }

        updateStory(storyId, story.assign(developer));
    }

    public void submitForReview(UUID storyId) {
        UserStory story = requireStory(storyId);

        updateStory(
            storyId,
            story.transition(StoryStatus.REVIEW)
        );
    }

    public void completeStory(
        UUID storyId,
        Set<String> verifiedCriteria
    ) {
        UserStory story = requireStory(storyId);

        if (story.status() != StoryStatus.REVIEW) {
            throw new AgileWorkflowException(
                "Story must be in review."
            );
        }

        if (verifiedCriteria == null ||
            !verifiedCriteria.containsAll(story.acceptanceCriteria())) {
            throw new AgileWorkflowException(
                "Definition of Done is not satisfied."
            );
        }

        updateStory(
            storyId,
            story.transition(StoryStatus.DONE)
        );

        record("STORY_COMPLETED", story.title());
    }

    public void recordDailyScrum(
        UUID sprintId,
        int remainingPoints
    ) {
        Sprint sprint = requireSprint(sprintId);

        if (sprint.status() != SprintStatus.ACTIVE) {
            throw new AgileWorkflowException(
                "Daily Scrum requires an active sprint."
            );
        }

        int unfinished = sprint.storyIds().stream()
            .map(this::requireStory)
            .filter(s -> s.status() != StoryStatus.DONE)
            .mapToInt(UserStory::storyPoints)
            .sum();

        Validation.boundedInteger(
            remainingPoints,
            "Remaining points",
            0,
            unfinished
        );

        sprints.put(
            sprintId,
            sprint.addSnapshot(remainingPoints)
        );
    }

    public void completeSprint(UUID sprintId) {
        Sprint sprint = requireSprint(sprintId);

        if (sprint.status() != SprintStatus.ACTIVE) {
            throw new AgileWorkflowException(
                "Only an active sprint can be completed."
            );
        }

        sprints.put(
            sprintId,
            sprint.withStatus(SprintStatus.COMPLETED)
        );

        record("SPRINT_COMPLETED", sprint.name());
    }

    public SprintMetrics metrics(UUID sprintId) {
        Sprint sprint = requireSprint(sprintId);

        int committed = 0;
        int delivered = 0;

        for (UUID id : sprint.storyIds()) {
            UserStory story = requireStory(id);

            committed += story.storyPoints();

            if (story.status() == StoryStatus.DONE) {
                delivered += story.storyPoints();
            }
        }

        double percentage = committed == 0
            ? 0
            : delivered * 100.0 / committed;

        return new SprintMetrics(
            committed,
            delivered,
            committed - delivered,
            percentage,
            delivered,
            sprint.dailyRemaining()
        );
    }

    public void recordSprintReview(UUID sprintId, String feedback) {
        Sprint sprint = requireSprint(sprintId);

        if (sprint.status() != SprintStatus.COMPLETED) {
            throw new AgileWorkflowException(
                "Sprint review requires a completed sprint."
            );
        }

        sprintReviews.add(
            Validation.requiredText(feedback, "Review feedback")
        );
    }

    public void recordRetrospective(
        UUID sprintId,
        List<String> wentWell,
        List<String> improvements,
        List<String> actions
    ) {
        Sprint sprint = requireSprint(sprintId);

        if (sprint.status() != SprintStatus.COMPLETED) {
            throw new AgileWorkflowException(
                "Retrospective requires a completed sprint."
            );
        }

        if (improvements == null || improvements.isEmpty() ||
            actions == null || actions.isEmpty()) {
            throw new AgileValidationException(
                "Improvement and action lists are required."
            );
        }

        List<String> validatedActions = actions.stream()
            .map(action -> Validation.requiredText(action, "Action"))
            .toList();

        List<String> validatedImprovements = improvements.stream()
            .map(item -> Validation.requiredText(item, "Improvement"))
            .toList();

        List<String> validatedPositive = wentWell.stream()
            .map(item -> Validation.requiredText(item, "Observation"))
            .toList();

        retrospectives.add(new Retrospective(
            sprintId,
            validatedPositive,
            validatedImprovements,
            validatedActions,
            Instant.now()
        ));
    }

    public double averageVelocity() {
        List<Integer> velocities = sprints.values().stream()
            .filter(s -> s.status() == SprintStatus.COMPLETED)
            .map(s -> metrics(s.id()).velocity())
            .toList();

        return velocities.stream()
            .mapToInt(Integer::intValue)
            .average()
            .orElse(0.0);
    }
}
