"use strict";

/*
 * Event-driven project schedule change management.
 * Runtime: Node.js 18+
 * Dependencies: Node.js standard library only.
 */

const { EventEmitter } = require("node:events");
const fs = require("node:fs/promises");
const crypto = require("node:crypto");

const ChangeState = Object.freeze({
    DRAFT: "DRAFT",
    SUBMITTED: "SUBMITTED",
    REVIEW: "REVIEW",
    APPROVED: "APPROVED",
    REJECTED: "REJECTED",
    IMPLEMENTED: "IMPLEMENTED",
    CANCELLED: "CANCELLED"
});

const Decision = Object.freeze({
    APPROVE: "APPROVE",
    REJECT: "REJECT"
});

class ScheduleError extends Error {}
class ValidationError extends ScheduleError {}
class PolicyError extends ScheduleError {}
class TransitionError extends ScheduleError {}

const TRANSITIONS = Object.freeze({
    DRAFT: ["SUBMITTED", "CANCELLED"],
    SUBMITTED: ["REVIEW", "CANCELLED"],
    REVIEW: ["APPROVED", "REJECTED"],
    APPROVED: ["IMPLEMENTED", "CANCELLED"],
    REJECTED: [],
    IMPLEMENTED: [],
    CANCELLED: []
});

function parseDate(value) {
    if (typeof value !== "string" ||
        !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
        throw new ValidationError(`Invalid date: ${value}`);
    }

    const date = new Date(`${value}T00:00:00.000Z`);

    if (Number.isNaN(date.getTime()) ||
        date.toISOString().slice(0, 10) !== value) {
        throw new ValidationError(`Invalid calendar date: ${value}`);
    }

    return date;
}

function dayDifference(first, second) {
    return Math.round(
        (parseDate(second).getTime() -
         parseDate(first).getTime()) / 86400000
    );
}

function validateTask(task) {
    if (!task.id || !task.name) {
        throw new ValidationError("Task ID and name are required.");
    }

    if (!Number.isInteger(task.duration) || task.duration < 1) {
        throw new ValidationError("Duration must be a positive integer.");
    }

    if (task.progress < 0 || task.progress > 100) {
        throw new ValidationError("Invalid progress.");
    }

    if (dayDifference(task.start, task.end) < 0) {
        throw new ValidationError("Task end precedes start.");
    }

    if (!Array.isArray(task.dependencies)) {
        throw new ValidationError("Dependencies must be an array.");
    }
}

function cloneTasks(tasks) {
    return new Map(
        [...tasks.entries()].map(([id, task]) => [
            id,
            structuredClone(task)
        ])
    );
}

class ProjectSchedule {
    constructor({
        id,
        name,
        budget,
        tasks,
        approvalCount = 2,
        maxDelayDays = 30,
        maxCostChange = 0.10
    }) {
        if (!id || !name || !Number.isFinite(budget) || budget <= 0) {
            throw new ValidationError("Invalid project configuration.");
        }

        this.id = id;
        this.name = name;
        this.budget = budget;
        this.currentCost = 0;
        this.approvalCount = approvalCount;
        this.maxDelayDays = maxDelayDays;
        this.maxCostChange = maxCostChange;

        this.tasks = new Map();
        for (const task of tasks) {
            validateTask(task);
            if (this.tasks.has(task.id)) {
                throw new ValidationError("Duplicate task ID.");
            }
            this.tasks.set(task.id, structuredClone(task));
        }

        this.changes = new Map();
        this.baselines = [];
        this.validateDependencies();
    }

    validateDependencies(tasks = this.tasks) {
        const visiting = new Set();
        const visited = new Set();

        const visit = id => {
            if (visiting.has(id)) {
                throw new ValidationError("Circular dependency detected.");
            }
            if (visited.has(id)) return;

            const task = tasks.get(id);
            if (!task) throw new ValidationError(`Unknown task ${id}`);

            visiting.add(id);

            for (const dependency of task.dependencies) {
                if (!tasks.has(dependency)) {
                    throw new ValidationError(
                        `Missing dependency ${dependency}`
                    );
                }
                visit(dependency);
            }

            visiting.delete(id);
            visited.add(id);
        };

        for (const id of tasks.keys()) visit(id);
    }

    createBaseline(description) {
        const baseline = Object.freeze({
            version: this.baselines.length + 1,
            createdAt: new Date().toISOString(),
            description,
            tasks: Object.freeze(
                Object.fromEntries(
                    [...this.tasks].map(([id, task]) => [
                        id,
                        structuredClone(task)
                    ])
                )
            ),
            cost: this.currentCost
        });

        this.baselines.push(baseline);
        return baseline;
    }

    createChange({
        title,
        requester,
        reason,
        priority,
        proposedDates,
        costImpact = 0
    }) {
        if (!title?.trim() || !requester?.trim() || !reason?.trim()) {
            throw new ValidationError("Change information is incomplete.");
        }

        if (!["LOW", "MEDIUM", "HIGH", "CRITICAL"].includes(priority)) {
            throw new ValidationError("Invalid priority.");
        }

        if (!Number.isFinite(costImpact)) {
            throw new ValidationError("Cost impact must be numeric.");
        }

        if (!proposedDates ||
            Object.keys(proposedDates).length === 0) {
            throw new ValidationError("No schedule changes provided.");
        }

        for (const [taskId, dates] of Object.entries(proposedDates)) {
            const task = this.tasks.get(taskId);

            if (!task) throw new ValidationError(`Unknown task ${taskId}`);
            if (task.progress === 100) {
                throw new PolicyError("Completed tasks cannot be rescheduled.");
            }

            parseDate(dates.start);
            parseDate(dates.end);

            if (dayDifference(dates.start, dates.end) < 0) {
                throw new ValidationError("Invalid proposed date range.");
            }
        }

        const id = crypto.randomUUID();

        const change = {
            id,
            title,
            requester,
            reason,
            priority,
            proposedDates: structuredClone(proposedDates),
            costImpact,
            status: ChangeState.DRAFT,
            decisions: [],
            createdAt: new Date().toISOString()
        };

        this.changes.set(id, change);
        return change;
    }

    transition(change, next) {
        if (!TRANSITIONS[change.status]?.includes(next)) {
            throw new TransitionError(
                `Invalid transition ${change.status} -> ${next}`
            );
        }

        change.status = next;
    }

    submit(id) {
        const change = this.getChange(id);
        this.transition(change, ChangeState.SUBMITTED);
        return change;
    }

    assessImpact(id) {
        const change = this.getChange(id);
        const impacts = [];

        let maximumDelay = 0;

        for (const [taskId, proposed] of
            Object.entries(change.proposedDates)) {
            const current = this.tasks.get(taskId);

            const startShift = dayDifference(
                current.start, proposed.start
            );

            const endShift = dayDifference(
                current.end, proposed.end
            );

            maximumDelay = Math.max(maximumDelay, endShift);

            impacts.push({
                taskId,
                startShift,
                endShift,
                oldStart: current.start,
                newStart: proposed.start,
                oldEnd: current.end,
                newEnd: proposed.end
            });
        }

        const risk = Math.min(
            100,
            Math.abs(maximumDelay) * 2 +
            Math.abs(change.costImpact) / this.budget * 100
        );

        return Object.freeze({
            changeId: id,
            impacts,
            maximumDelay,
            costImpact: change.costImpact,
            risk: Number(risk.toFixed(2))
        });
    }

    review(id, reviewer, decision, comments = "") {
        const change = this.getChange(id);

        if (!reviewer?.trim()) {
            throw new ValidationError("Reviewer is required.");
        }

        if (!Object.values(Decision).includes(decision)) {
            throw new ValidationError("Invalid decision.");
        }

        if (change.status === ChangeState.SUBMITTED) {
            this.transition(change, ChangeState.REVIEW);
        }

        if (change.status !== ChangeState.REVIEW) {
            throw new TransitionError("Change is not under review.");
        }

        if (change.decisions.some(d => d.reviewer === reviewer)) {
            throw new PolicyError("Duplicate reviewer decision.");
        }

        change.decisions.push({
            reviewer,
            decision,
            comments,
            timestamp: new Date().toISOString()
        });

        if (decision === Decision.REJECT) {
            this.transition(change, ChangeState.REJECTED);
            return change;
        }

        const approvals = change.decisions.filter(
            d => d.decision === Decision.APPROVE
        ).length;

        if (approvals >= this.approvalCount) {
            this.transition(change, ChangeState.APPROVED);
        }

        return change;
    }

    implement(id) {
        const change = this.getChange(id);

        if (change.status !== ChangeState.APPROVED) {
            throw new PolicyError("Change requires approval.");
        }

        const impact = this.assessImpact(id);

        if (change.costImpact > this.budget * this.maxCostChange) {
            throw new PolicyError("Budget tolerance exceeded.");
        }

        if (impact.maximumDelay > this.maxDelayDays) {
            throw new PolicyError("Maximum delay exceeded.");
        }

        const updated = cloneTasks(this.tasks);

        for (const [taskId, proposed] of
            Object.entries(change.proposedDates)) {
            const task = updated.get(taskId);

            task.start = proposed.start;
            task.end = proposed.end;
            task.duration = dayDifference(
                proposed.start, proposed.end
            ) + 1;
        }

        // Validate dependency dates before replacing the live schedule.
        for (const [id, task] of updated) {
            for (const dependency of task.dependencies) {
                if (task.start < updated.get(dependency).end) {
                    throw new PolicyError(
                        `Dependency conflict: ${id} starts before ${dependency} ends.`
                    );
                }
            }
        }

        this.validateDependencies(updated);

        const previousTasks = this.tasks;
        const previousCost = this.currentCost;

        try {
            this.tasks = updated;
            this.currentCost += change.costImpact;

            const baseline = this.createBaseline(
                `Change ${id}: ${change.title}`
            );

            this.transition(change, ChangeState.IMPLEMENTED);
            return baseline;
        } catch (error) {
            this.tasks = previousTasks;
            this.currentCost = previousCost;
            throw error;
        }
    }

    getChange(id) {
        const change = this.changes.get(id);
        if (!change) throw new ValidationError("Change not found.");
        return change;
    }

    report() {
        const tasks = [...this.tasks.values()];

        const averageProgress = tasks.reduce(
            (sum, task) => sum + task.progress, 0
        ) / tasks.length;

        const statusCounts = Object.fromEntries(
            Object.values(ChangeState).map(status => [
                status,
                [...this.changes.values()].filter(
                    change => change.status === status
                ).length
            ])
        );

        return {
            projectId: this.id,
            projectName: this.name,
            taskCount: tasks.length,
            averageProgress: Number(averageProgress.toFixed(2)),
            currentCost: this.currentCost,
            remainingBudget: this.budget - this.currentCost,
            baselineVersion: this.baselines.length,
            changeStatusCounts: statusCounts
        };
    }
}

class ScheduleController extends EventEmitter {
    constructor(schedule) {
        super();
        this.schedule = schedule;
    }

    async processChange(changeId) {
        const change = this.schedule.getChange(changeId);

        this.emit("change:submitted", {
            changeId,
            timestamp: new Date().toISOString()
        });

        try {
            const impact = await Promise.resolve(
                this.schedule.assessImpact(changeId)
            );

            this.emit("change:assessed", impact);
            return impact;
        } catch (error) {
            this.emit("change:error", {
                changeId,
                message: error.message
            });
            throw error;
        }
    }

    approve(changeId, reviewer, decision, comments) {
        const result = this.schedule.review(
            changeId, reviewer, decision, comments
        );

        this.emit("change:decision", {
            changeId,
            reviewer,
            decision,
            status: result.status
        });

        return result;
    }

    implement(changeId) {
        const baseline = this.schedule.implement(changeId);

        this.emit("schedule:baseline-created", {
            version: baseline.version,
            changeId,
            description: baseline.description
        });

        return baseline;
    }
}

async function main() {
    const today = new Date().toISOString().slice(0, 10);

    const schedule = new ProjectSchedule({
        id: "PRJ-2026-01",
        name: "Infrastructure Modernisation",
        budget: 500000,
        approvalCount: 2,
        maxDelayDays: 30,
        maxCostChange: 0.10,
        tasks: [
            {
                id: "T1",
                name: "Requirements",
                start: today,
                end: today,
                duration: 1,
                dependencies: [],
                progress: 100
            },
            {
                id: "T2",
                name: "Design",
                start: today,
                end: today,
                duration: 1,
                dependencies: ["T1"],
                progress: 50
            },
            {
                id: "T3",
                name: "Implementation",
                start: today,
                end: today,
                duration: 1,
                dependencies: ["T2"],
                progress: 20
            }
        ]
    });

    schedule.createBaseline("Original approved baseline");

    const controller = new ScheduleController(schedule);

    controller.on("change:assessed", impact => {
        console.log("Impact assessed:", impact);
    });

    controller.on("change:decision", decision => {
        console.log("Review decision:", decision);
    });

    controller.on("schedule:baseline-created", baseline => {
        console.log("New baseline:", baseline);
    });

    controller.on("change:error", error => {
        console.error("Change failure:", error);
    });

    const change = schedule.createChange({
        title: "Extend implementation period",
        requester: "Engineering Manager",
        reason: "Integration testing requires additional time.",
        priority: "HIGH",
        proposedDates: {
            T3: {
                start: today,
                end: today
            }
        },
        costImpact: 15000
    });

    schedule.submit(change.id);

    await controller.processChange(change.id);

    controller.approve(
        change.id,
        "Technical Director",
        Decision.APPROVE,
        "Technical impact reviewed."
    );

    controller.approve(
        change.id,
        "Project Sponsor",
        Decision.APPROVE,
        "Budget allocation accepted."
    );

    const baseline = controller.implement(change.id);

    console.log("\nPROJECT REPORT");
    console.log(JSON.stringify(schedule.report(), null, 2));

    // Atomic report export using a temporary file and rename.
    const output = {
        generatedAt: new Date().toISOString(),
        report: schedule.report(),
        baseline,
        changes: [...schedule.changes.values()]
    };

    const temporary = `schedule-report-${crypto.randomUUID()}.tmp`;
    const destination = "schedule-report.json";

    try {
        await fs.writeFile(
            temporary,
            JSON.stringify(output, null, 2),
            { encoding: "utf8", flag: "wx" }
        );

        await fs.rename(temporary, destination);
        console.log(`Report saved to ${destination}`);
    } catch (error) {
        await fs.rm(temporary, { force: true }).catch(() => {});
        throw error;
    }

    if (schedule.getChange(change.id).status !==
        ChangeState.IMPLEMENTED) {
        throw new Error("Implementation verification failed.");
    }

    console.log("Schedule management tests passed.");
}

main().catch(error => {
    console.error("Application failure:", error.message);
    process.exitCode = 1;
});
