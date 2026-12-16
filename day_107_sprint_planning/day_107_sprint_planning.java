import java.util.*;

public class SprintPlanning {

    static class TeamMember {
        final String name;
        final double dailyCapacity;

        TeamMember(String name, double dailyCapacity) {
            if (name == null || name.isBlank()) {
                throw new IllegalArgumentException(
                    "Invalid member name."
                );
            }

            if (!Double.isFinite(dailyCapacity) ||
                dailyCapacity <= 0) {
                throw new IllegalArgumentException(
                    "Daily capacity must be positive."
                );
            }

            this.name = name;
            this.dailyCapacity = dailyCapacity;
        }
    }

    static class Task {
        final String id;
        final String title;
        final double estimate;
        final int priority;
        final String assignee;
        final List<String> dependencies;

        Task(
            String id,
            String title,
            double estimate,
            int priority,
            String assignee,
            List<String> dependencies
        ) {
            if (id == null || id.isBlank() ||
                title == null || title.isBlank() ||
                assignee == null || assignee.isBlank()) {
                throw new IllegalArgumentException(
                    "Task fields cannot be empty."
                );
            }

            if (!Double.isFinite(estimate) || estimate <= 0) {
                throw new IllegalArgumentException(
                    "Estimate must be positive."
                );
            }

            if (priority < 1 || priority > 5) {
                throw new IllegalArgumentException(
                    "Priority must be between 1 and 5."
                );
            }

            if (dependencies == null ||
                new HashSet<>(dependencies).size() !=
                dependencies.size() ||
                dependencies.stream().anyMatch(
                    d -> d == null || d.isBlank()
                )) {
                throw new IllegalArgumentException(
                    "Invalid task dependencies."
                );
            }

            this.id = id;
            this.title = title;
            this.estimate = estimate;
            this.priority = priority;
            this.assignee = assignee;
            this.dependencies = List.copyOf(dependencies);
        }
    }

    static class SprintPlanner {
        private final String name;
        private final int workingDays;

        private final Map<String, TeamMember> members =
            new TreeMap<>();

        private final Map<String, Task> tasks =
            new TreeMap<>();

        SprintPlanner(String name, int workingDays) {
            if (name == null || name.isBlank()) {
                throw new IllegalArgumentException(
                    "Sprint name is required."
                );
            }

            if (workingDays < 1 || workingDays > 30) {
                throw new IllegalArgumentException(
                    "Working days must be between 1 and 30."
                );
            }

            this.name = name;
            this.workingDays = workingDays;
        }

        void addMember(TeamMember member) {
            if (members.putIfAbsent(member.name, member) != null) {
                throw new IllegalArgumentException(
                    "Duplicate team member."
                );
            }
        }

        void addTask(Task task) {
            if (tasks.putIfAbsent(task.id, task) != null) {
                throw new IllegalArgumentException(
                    "Duplicate task ID."
                );
            }
        }

        private void validateDependencies() {
            for (Task task : tasks.values()) {
                for (String dependency : task.dependencies) {
                    if (!tasks.containsKey(dependency)) {
                        throw new IllegalArgumentException(
                            "Unknown dependency: " + dependency
                        );
                    }

                    if (dependency.equals(task.id)) {
                        throw new IllegalArgumentException(
                            "Self-dependency detected."
                        );
                    }
                }
            }

            Set<String> visited = new HashSet<>();
            Set<String> active = new HashSet<>();

            for (String id : tasks.keySet()) {
                visit(id, visited, active);
            }
        }

        private void visit(
            String id,
            Set<String> visited,
            Set<String> active
        ) {
            if (active.contains(id)) {
                throw new IllegalArgumentException(
                    "Circular dependency detected."
                );
            }

            if (visited.contains(id)) return;

            active.add(id);

            for (String dependency :
                 tasks.get(id).dependencies) {
                visit(dependency, visited, active);
            }

            active.remove(id);
            visited.add(id);
        }

        void plan() {
            validateDependencies();

            Map<String, Double> capacity = new TreeMap<>();
            double totalCapacity = 0;

            for (TeamMember member : members.values()) {
                double available =
                    member.dailyCapacity * workingDays;

                capacity.put(member.name, available);
                totalCapacity += available;
            }

            List<Task> ordered = new ArrayList<>(
                tasks.values()
            );

            for (Task task : ordered) {
                if (!members.containsKey(task.assignee)) {
                    throw new IllegalArgumentException(
                        "Unknown assignee: " + task.assignee
                    );
                }
            }

            ordered.sort(
                Comparator.comparingInt(
                    (Task t) -> t.priority
                ).reversed()
                .thenComparingDouble(t -> t.estimate)
                .thenComparing(t -> t.id)
            );

            Set<String> completed = new HashSet<>();
            Set<String> remaining = new TreeSet<>(
                tasks.keySet()
            );

            Map<String, Task> planned = new TreeMap<>();

            while (!remaining.isEmpty()) {
                boolean progress = false;

                for (Task task : ordered) {
                    if (!remaining.contains(task.id)) continue;

                    if (!completed.containsAll(task.dependencies)) {
                        continue;
                    }

                    double available = capacity.get(task.assignee);

                    if (task.estimate <= available) {
                        planned.put(task.id, task);

                        capacity.put(
                            task.assignee,
                            available - task.estimate
                        );

                        completed.add(task.id);
                        remaining.remove(task.id);
                        progress = true;
                    }
                }

                if (!progress) break;
            }

            double plannedEffort = 0;

            System.out.println("\nSPRINT PLANNING REPORT");
            System.out.println("Sprint: " + name);
            System.out.println("Working days: " + workingDays);
            System.out.printf(
                Locale.ROOT,
                "Total capacity: %.2f%n",
                totalCapacity
            );

            System.out.println("\nPLANNED TASKS");

            for (Task task : planned.values()) {
                System.out.printf(
                    Locale.ROOT,
                    "%s | %s | %s | Estimate: %.2f | Priority: %d%n",
                    task.id,
                    task.title,
                    task.assignee,
                    task.estimate,
                    task.priority
                );

                plannedEffort += task.estimate;
            }

            System.out.println("\nBACKLOG");

            for (String id : remaining) {
                Task task = tasks.get(id);

                boolean blocked = !completed.containsAll(
                    task.dependencies
                );

                System.out.println(
                    id + " | " + task.title + " | " +
                    (blocked
                        ? "Dependency not planned"
                        : "Insufficient capacity")
                );
            }

            System.out.printf(
                Locale.ROOT,
                "%nPlanned effort: %.2f%n",
                plannedEffort
            );

            System.out.println("\nREMAINING CAPACITY");

            capacity.forEach((member, available) ->
                System.out.printf(
                    Locale.ROOT,
                    "%s: %.2f%n",
                    member,
                    available
                )
            );
        }
    }

    public static void main(String[] args) {
        try {
            SprintPlanner planner =
                new SprintPlanner("Sprint 01", 10);

            planner.addMember(new TeamMember("Alice", 6));
            planner.addMember(new TeamMember("Bob", 5));
            planner.addMember(new TeamMember("Charlie", 4));

            planner.addTask(new Task(
                "T001", "Design API", 8, 5,
                "Alice", List.of()
            ));

            planner.addTask(new Task(
                "T002", "Implement API", 12, 5,
                "Bob", List.of("T001")
            ));

            planner.addTask(new Task(
                "T003", "Create database schema", 10, 4,
                "Charlie", List.of()
            ));

            planner.addTask(new Task(
                "T004", "Write API tests", 6, 3,
                "Alice", List.of("T002")
            ));

            planner.addTask(new Task(
                "T005", "Update documentation", 5, 2,
                "Bob", List.of()
            ));

            planner.plan();

        } catch (IllegalArgumentException error) {
            System.err.println(
                "Planning error: " + error.getMessage()
            );

            System.exit(1);
        }
    }
}
