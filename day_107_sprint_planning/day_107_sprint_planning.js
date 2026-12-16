"use strict";

/**
 * Sprint Planning System
 * Plans sprint tasks using priorities, estimates,
 * dependencies, and individual team member capacities.
 */

class TeamMember {
    constructor(name, dailyCapacity) {
        if (typeof name !== "string" || !name.trim()) {
            throw new Error("Invalid team member name.");
        }

        if (!Number.isFinite(dailyCapacity) || dailyCapacity <= 0) {
            throw new Error("Daily capacity must be positive.");
        }

        this.name = name;
        this.dailyCapacity = dailyCapacity;
    }
}

class SprintTask {
    constructor(id, title, estimate, priority, assignee, dependencies = []) {
        if (typeof id !== "string" || !id.trim()) {
            throw new Error("Task ID is required.");
        }

        if (typeof title !== "string" || !title.trim()) {
            throw new Error("Task title is required.");
        }

        if (!Number.isFinite(estimate) || estimate <= 0) {
            throw new Error("Task estimate must be positive.");
        }

        if (!Number.isInteger(priority) || priority < 1 || priority > 5) {
            throw new Error("Priority must be between 1 and 5.");
        }

        if (typeof assignee !== "string" || !assignee.trim()) {
            throw new Error("Assignee is required.");
        }

        if (
            !Array.isArray(dependencies) ||
            dependencies.some(dep => typeof dep !== "string" || !dep.trim()) ||
            new Set(dependencies).size !== dependencies.length
        ) {
            throw new Error("Dependencies must be unique task IDs.");
        }

        this.id = id;
        this.title = title;
        this.estimate = estimate;
        this.priority = priority;
        this.assignee = assignee;
        this.dependencies = [...dependencies];
    }
}

class SprintPlanner {
    constructor(name, workingDays) {
        if (typeof name !== "string" || !name.trim()) {
            throw new Error("Sprint name is required.");
        }

        if (!Number.isInteger(workingDays) ||
            workingDays < 1 || workingDays > 30) {
            throw new Error("Working days must be between 1 and 30.");
        }

        this.name = name;
        this.workingDays = workingDays;
        this.members = new Map();
        this.tasks = new Map();
    }

    addMember(member) {
        if (!(member instanceof TeamMember)) {
            throw new Error("Invalid team member.");
        }

        if (this.members.has(member.name)) {
            throw new Error("Duplicate team member.");
        }

        this.members.set(member.name, member);
    }

    addTask(task) {
        if (!(task instanceof SprintTask)) {
            throw new Error("Invalid task.");
        }

        if (this.tasks.has(task.id)) {
            throw new Error("Duplicate task ID.");
        }

        this.tasks.set(task.id, task);
    }

    validateDependencies() {
        for (const task of this.tasks.values()) {
            for (const dependency of task.dependencies) {
                if (!this.tasks.has(dependency)) {
                    throw new Error(
                        `Unknown dependency ${dependency} in ${task.id}`
                    );
                }

                if (dependency === task.id) {
                    throw new Error("Self-dependency detected.");
                }
            }
        }

        const visited = new Set();
        const active = new Set();

        const visit = id => {
            if (active.has(id)) {
                throw new Error("Circular dependency detected.");
            }

            if (visited.has(id)) return;

            active.add(id);

            for (const dependency of this.tasks.get(id).dependencies) {
                visit(dependency);
            }

            active.delete(id);
            visited.add(id);
        };

        for (const id of this.tasks.keys()) {
            visit(id);
        }
    }

    plan() {
        this.validateDependencies();

        const capacity = new Map();

        for (const [name, member] of this.members) {
            capacity.set(name, member.dailyCapacity * this.workingDays);
        }

        for (const task of this.tasks.values()) {
            if (!this.members.has(task.assignee)) {
                throw new Error(`Unknown assignee: ${task.assignee}`);
            }
        }

        const ordered = [...this.tasks.values()].sort(
            (a, b) =>
                b.priority - a.priority ||
                a.estimate - b.estimate ||
                a.id.localeCompare(b.id)
        );

        const completed = new Set();
        const remaining = new Set(this.tasks.keys());
        const planned = {};

        while (remaining.size > 0) {
            let progress = false;

            for (const task of ordered) {
                if (!remaining.has(task.id)) continue;

                const dependenciesReady = task.dependencies.every(
                    id => completed.has(id)
                );

                if (!dependenciesReady) continue;

                const available = capacity.get(task.assignee);

                if (task.estimate <= available) {
                    planned[task.id] = {
                        title: task.title,
                        assignee: task.assignee,
                        estimate: task.estimate,
                        priority: task.priority,
                        status: "PLANNED",
                        dependencies: task.dependencies
                    };

                    capacity.set(
                        task.assignee,
                        available - task.estimate
                    );

                    completed.add(task.id);
                    remaining.delete(task.id);
                    progress = true;
                }
            }

            if (!progress) break;
        }

        const backlog = [...remaining].sort().map(id => {
            const task = this.tasks.get(id);

            return {
                task_id: id,
                title: task.title,
                reason: task.dependencies.some(dep => !completed.has(dep))
                    ? "Dependency not planned"
                    : "Insufficient team member capacity"
            };
        });

        const plannedEffort = Object.values(planned).reduce(
            (sum, task) => sum + task.estimate,
            0
        );

        const totalCapacity = [...this.members.values()].reduce(
            (sum, member) =>
                sum + member.dailyCapacity * this.workingDays,
            0
        );

        return {
            sprint: this.name,
            working_days: this.workingDays,
            total_capacity: totalCapacity,
            planned_effort: plannedEffort,
            remaining_capacity: Object.fromEntries(capacity),
            planned_tasks: planned,
            backlog
        };
    }
}

function main() {
    try {
        const planner = new SprintPlanner("Sprint 01", 10);

        planner.addMember(new TeamMember("Alice", 6));
        planner.addMember(new TeamMember("Bob", 5));
        planner.addMember(new TeamMember("Charlie", 4));

        planner.addTask(new SprintTask(
            "T001", "Design API", 8, 5, "Alice"
        ));

        planner.addTask(new SprintTask(
            "T002", "Implement API", 12, 5, "Bob", ["T001"]
        ));

        planner.addTask(new SprintTask(
            "T003", "Create database schema", 10, 4, "Charlie"
        ));

        planner.addTask(new SprintTask(
            "T004", "Write API tests", 6, 3, "Alice", ["T002"]
        ));

        planner.addTask(new SprintTask(
            "T005", "Update documentation", 5, 2, "Bob"
        ));

        console.log(JSON.stringify(planner.plan(), null, 4));
    } catch (error) {
        console.error("Planning error:", error.message);
        process.exitCode = 1;
    }
}

main();
