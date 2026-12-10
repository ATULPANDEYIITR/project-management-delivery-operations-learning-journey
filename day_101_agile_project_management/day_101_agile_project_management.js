"use strict";

/*
 * INTRODUCTION TO AGILE PROJECT MANAGEMENT
 *
 * Event-driven Agile workflow and Scrum policy engine.
 *
 * Features:
 * - Product backlog and user stories
 * - Priority-based backlog ordering
 * - Sprint planning and capacity
 * - Event-driven state management
 * - Asynchronous workflow notifications
 * - Daily Scrum tracking
 * - Definition of Done
 * - Sprint review and retrospective
 * - Velocity and burndown metrics
 * - Event history and validation
 *
 * Runtime: Node.js 18+
 * Dependencies: Node.js standard library only
 */

const { randomUUID } = require("node:crypto");
const fs = require("node:fs/promises");


class AgileError extends Error {}
class ValidationError extends AgileError {}
class WorkflowError extends AgileError {}
class CapacityError extends AgileError {}


const Priority = Object.freeze({
    CRITICAL: 1,
    HIGH: 2,
    MEDIUM: 3,
    LOW: 4
});

const StoryStatus = Object.freeze({
    BACKLOG: "BACKLOG",
    READY: "READY",
    IN_PROGRESS: "IN_PROGRESS",
    REVIEW: "REVIEW",
    DONE: "DONE"
});

const SprintStatus = Object.freeze({
    PLANNED: "PLANNED",
    ACTIVE: "ACTIVE",
    COMPLETED: "COMPLETED",
    CANCELLED: "CANCELLED"
});


const TRANSITIONS = new Map([
    ["BACKLOG", new Set(["READY"])],
    ["READY", new Set(["IN_PROGRESS"])],
    ["IN_PROGRESS", new Set(["REVIEW"])],
    ["REVIEW", new Set(["IN_PROGRESS", "DONE"])],
    ["DONE", new Set()]
]);


function requireText(value, field) {
    if (typeof value !== "string" || !value.trim()) {
        throw new ValidationError(`${field} must be non-empty text.`);
    }
    return value.trim();
}


function requireInteger(value, field, min, max) {
    if (!Number.isInteger(value) || value < min || value > max) {
        throw new ValidationError(
            `${field} must be an integer between ${min} and ${max}.`
        );
    }
    return value;
}


// ============================================================
// USER STORY
// ============================================================

class UserStory {
    constructor({
        title,
        description,
        acceptanceCriteria,
        points,
        priority,
        businessValue
    }) {
        this.id = randomUUID();
        this.title = requireText(title, "Title");
        this.description = requireText(description, "Description");

        if (
            !Array.isArray(acceptanceCriteria) ||
            acceptanceCriteria.length === 0
        ) {
            throw new ValidationError(
                "Acceptance criteria must be a non-empty array."
            );
        }

        this.acceptanceCriteria = acceptanceCriteria.map(
            item => requireText(item, "Acceptance criterion")
        );

        if (new Set(this.acceptanceCriteria).size !==
            this.acceptanceCriteria.length) {
            throw new ValidationError(
                "Duplicate acceptance criteria are not permitted."
            );
        }

        if (!Object.hasOwn(Priority, priority)) {
            throw new ValidationError("Invalid priority.");
        }

        this.points = requireInteger(points, "Story points", 1, 100);
        this.businessValue = requireInteger(
            businessValue,
            "Business value",
            1,
            100
        );

        this.priority = priority;
        this.status = StoryStatus.BACKLOG;
        this.assignee = null;
        this.createdAt = new Date().toISOString();
        this.completedAt = null;
    }

    transition(nextStatus) {
        const allowed = TRANSITIONS.get(this.status);

        if (!allowed || !allowed.has(nextStatus)) {
            throw new WorkflowError(
                `Invalid transition ${this.status} -> ${nextStatus}`
            );
        }

        this.status = nextStatus;

        if (nextStatus === StoryStatus.DONE) {
            this.completedAt = new Date().toISOString();
        }
    }
}


// ============================================================
// SPRINT
// ============================================================

class Sprint {
    constructor({ name, startDate, endDate, capacity }) {
        this.id = randomUUID();
        this.name = requireText(name, "Sprint name");

        this.startDate = new Date(startDate);
        this.endDate = new Date(endDate);

        if (
            Number.isNaN(this.startDate.getTime()) ||
            Number.isNaN(this.endDate.getTime()) ||
            this.endDate <= this.startDate
        ) {
            throw new ValidationError("Invalid sprint date range.");
        }

        this.capacity = requireInteger(
            capacity,
            "Sprint capacity",
            1,
            10000
        );

        this.status = SprintStatus.PLANNED;
        this.storyIds = [];
        this.dailySnapshots = [];
    }
}


// ============================================================
// EVENT BUS
// ============================================================

class EventBus {
    constructor() {
        this.listeners = new Map();
    }

    subscribe(eventName, listener) {
        if (typeof listener !== "function") {
            throw new ValidationError("Listener must be a function.");
        }

        if (!this.listeners.has(eventName)) {
            this.listeners.set(eventName, new Set());
        }

        this.listeners.get(eventName).add(listener);

        return () => {
            this.listeners.get(eventName)?.delete(listener);
        };
    }

    async publish(eventName, payload) {
        const listeners = [
            ...(this.listeners.get(eventName) || [])
        ];

        const results = await Promise.allSettled(
            listeners.map(listener => listener(payload))
        );

        const failures = results.filter(
            result => result.status === "rejected"
        );

        if (failures.length > 0) {
            throw new AgileError(
                `${failures.length} event listener(s) failed.`
            );
        }
    }
}


// ============================================================
// AGILE PROJECT SERVICE
// ============================================================

class AgileProject {
    constructor(name, productOwner, scrumMaster) {
        this.name = requireText(name, "Project name");
        this.productOwner = requireText(productOwner, "Product Owner");
        this.scrumMaster = requireText(scrumMaster, "Scrum Master");

        this.backlog = new Map();
        this.sprints = new Map();
        this.events = [];
        this.eventBus = new EventBus();
        this.reviews = [];
        this.retrospectives = [];

        this.eventBus.subscribe("story.completed", async event => {
            console.log(`EVENT: Completed ${event.title}`);
        });
    }

    record(type, payload) {
        const event = Object.freeze({
            id: randomUUID(),
            type,
            payload: structuredClone(payload),
            timestamp: new Date().toISOString()
        });

        this.events.push(event);
        return event;
    }

    addStory(input) {
        const story = new UserStory(input);

        if (this.backlog.has(story.id)) {
            throw new ValidationError("Duplicate story ID.");
        }

        this.backlog.set(story.id, story);
        this.record("story.created", {
            id: story.id,
            title: story.title
        });

        return story;
    }

    getStory(id) {
        const story = this.backlog.get(id);

        if (!story) {
            throw new ValidationError("Story does not exist.");
        }

        return story;
    }

    prioritizeBacklog() {
        return [...this.backlog.values()].sort((a, b) =>
            Priority[a.priority] - Priority[b.priority] ||
            b.businessValue - a.businessValue ||
            a.title.localeCompare(b.title)
        );
    }

    addSprint(input) {
        const sprint = new Sprint(input);

        if (this.sprints.has(sprint.id)) {
            throw new ValidationError("Duplicate sprint.");
        }

        this.sprints.set(sprint.id, sprint);
        return sprint;
    }

    planSprint(sprintId, storyIds) {
        const sprint = this.sprints.get(sprintId);

        if (!sprint || sprint.status !== SprintStatus.PLANNED) {
            throw new WorkflowError("Sprint is not available for planning.");
        }

        if (!Array.isArray(storyIds) || storyIds.length === 0) {
            throw new ValidationError("Sprint requires selected stories.");
        }

        if (new Set(storyIds).size !== storyIds.length) {
            throw new ValidationError("Duplicate story selection.");
        }

        const stories = storyIds.map(id => this.getStory(id));

        if (stories.some(s => s.status !== StoryStatus.READY)) {
            throw new WorkflowError("All stories must be READY.");
        }

        const allocation = new Set(storyIds);

        for (const other of this.sprints.values()) {
            if (
                other.status === SprintStatus.ACTIVE ||
                other.status === SprintStatus.PLANNED
            ) {
                if (other.storyIds.some(id => allocation.has(id))) {
                    throw new WorkflowError(
                        "Story already allocated to another sprint."
                    );
                }
            }
        }

        const required = stories.reduce(
            (sum, story) => sum + story.points,
            0
        );

        if (required > sprint.capacity) {
            throw new CapacityError(
                `Required ${required}; available ${sprint.capacity}.`
            );
        }

        sprint.storyIds = [...storyIds];

        this.record("sprint.planned", {
            sprintId,
            storyIds: [...storyIds],
            committedPoints: required
        });
    }

    async startSprint(sprintId) {
        const sprint = this.sprints.get(sprintId);

        if (!sprint || sprint.status !== SprintStatus.PLANNED) {
            throw new WorkflowError("Sprint cannot be started.");
        }

        if (sprint.storyIds.length === 0) {
            throw new WorkflowError("Empty sprint is not permitted.");
        }

        const today = new Date();
        const todayDate = new Date(
            today.getFullYear(),
            today.getMonth(),
            today.getDate()
        );

        if (
            todayDate < new Date(
                sprint.startDate.getFullYear(),
                sprint.startDate.getMonth(),
                sprint.startDate.getDate()
            ) ||
            todayDate > new Date(
                sprint.endDate.getFullYear(),
                sprint.endDate.getMonth(),
                sprint.endDate.getDate()
            )
        ) {
            throw new WorkflowError("Current date is outside sprint dates.");
        }

        if ([...this.sprints.values()].some(
            s => s.status === SprintStatus.ACTIVE
        )) {
            throw new WorkflowError("An active sprint already exists.");
        }

        sprint.status = SprintStatus.ACTIVE;

        for (const id of sprint.storyIds) {
            this.getStory(id).transition(StoryStatus.IN_PROGRESS);
        }

        this.record("sprint.started", { sprintId });
        await this.eventBus.publish("sprint.started", { sprintId });
    }

    assignStory(storyId, assignee) {
        const story = this.getStory(storyId);

        if (story.status !== StoryStatus.IN_PROGRESS) {
            throw new WorkflowError("Story is not in progress.");
        }

        story.assignee = requireText(assignee, "Assignee");
    }

    submitForReview(storyId) {
        this.getStory(storyId).transition(StoryStatus.REVIEW);
    }

    async completeStory(storyId, verifiedCriteria) {
        const story = this.getStory(storyId);

        if (story.status !== StoryStatus.REVIEW) {
            throw new WorkflowError("Story must be in review.");
        }

        if (!(verifiedCriteria instanceof Set)) {
            throw new ValidationError(
                "Verified criteria must be supplied as a Set."
            );
        }

        if (!story.acceptanceCriteria.every(
            criterion => verifiedCriteria.has(criterion)
        )) {
            throw new WorkflowError(
                "Definition of Done has not been satisfied."
            );
        }

        story.transition(StoryStatus.DONE);

        this.record("story.completed", {
            id: story.id,
            title: story.title,
            points: story.points
        });

        await this.eventBus.publish("story.completed", {
            id: story.id,
            title: story.title
        });
    }

    recordDailyScrum(sprintId, remainingPoints) {
        const sprint = this.sprints.get(sprintId);

        if (!sprint || sprint.status !== SprintStatus.ACTIVE) {
            throw new WorkflowError("No active sprint.");
        }

        requireInteger(
            remainingPoints,
            "Remaining points",
            0,
            sprint.capacity
        );

        const unfinished = sprint.storyIds
            .map(id => this.getStory(id))
            .filter(story => story.status !== StoryStatus.DONE)
            .reduce((sum, story) => sum + story.points, 0);

        if (remainingPoints > unfinished) {
            throw new ValidationError(
                "Remaining work exceeds unfinished commitment."
            );
        }

        sprint.dailySnapshots.push({
            date: new Date().toISOString(),
            remainingPoints
        });
    }

    completeSprint(sprintId) {
        const sprint = this.sprints.get(sprintId);

        if (!sprint || sprint.status !== SprintStatus.ACTIVE) {
            throw new WorkflowError("Sprint is not active.");
        }

        sprint.status = SprintStatus.COMPLETED;
        this.record("sprint.completed", { sprintId });
    }

    sprintMetrics(sprintId) {
        const sprint = this.sprints.get(sprintId);

        if (!sprint) {
            throw new ValidationError("Unknown sprint.");
        }

        const stories = sprint.storyIds.map(id => this.getStory(id));

        const committed = stories.reduce(
            (sum, story) => sum + story.points,
            0
        );

        const delivered = stories
            .filter(story => story.status === StoryStatus.DONE)
            .reduce((sum, story) => sum + story.points, 0);

        return Object.freeze({
            sprint: sprint.name,
            committed,
            delivered,
            remaining: committed - delivered,
            completionPercentage: committed
                ? Number((delivered / committed * 100).toFixed(2))
                : 0,
            velocity: delivered,
            burndown: [...sprint.dailySnapshots]
        });
    }

    recordReview(sprintId, feedback) {
        const sprint = this.sprints.get(sprintId);

        if (!sprint || sprint.status !== SprintStatus.COMPLETED) {
            throw new WorkflowError("Sprint review requires completion.");
        }

        this.reviews.push({
            sprintId,
            feedback: requireText(feedback, "Feedback"),
            timestamp: new Date().toISOString()
        });
    }

    recordRetrospective(sprintId, data) {
        const sprint = this.sprints.get(sprintId);

        if (!sprint || sprint.status !== SprintStatus.COMPLETED) {
            throw new WorkflowError(
                "Retrospective requires a completed sprint."
            );
        }

        for (const field of [
            "wentWell",
            "improvements",
            "actions"
        ]) {
            if (
                !Array.isArray(data[field]) ||
                data[field].some(item =>
                    typeof item !== "string" || !item.trim()
                )
            ) {
                throw new ValidationError(`Invalid ${field}.`);
            }
        }

        if (!data.improvements.length || !data.actions.length) {
            throw new ValidationError(
                "Improvements and action items are mandatory."
            );
        }

        this.retrospectives.push({
            sprintId,
            ...structuredClone(data),
            timestamp: new Date().toISOString()
        });
    }

    getAverageVelocity() {
        const completed = [...this.sprints.values()]
            .filter(s => s.status === SprintStatus.COMPLETED);

        if (!completed.length) return 0;

        return completed.reduce(
            (sum, sprint) =>
                sum + this.sprintMetrics(sprint.id).velocity,
            0
        ) / completed.length;
    }

    async exportReport(filename) {
        const report = {
            project: this.name,
            generatedAt: new Date().toISOString(),
            backlog: this.prioritizeBacklog().map(story => ({
                id: story.id,
                title: story.title,
                points: story.points,
                priority: story.priority,
                status: story.status,
                assignee: story.assignee
            })),
            sprints: [...this.sprints.values()].map(sprint =>
                this.sprintMetrics(sprint.id)
            ),
            averageVelocity: this.getAverageVelocity(),
            reviews: this.reviews,
            retrospectives: this.retrospectives
        };

        // Exclusive creation avoids accidental replacement of existing files.
        await fs.writeFile(
            filename,
            JSON.stringify(report, null, 2),
            { encoding: "utf8", flag: "wx" }
        );
    }
}


// ============================================================
// DEMONSTRATION AND VALIDATION
// ============================================================

async function main() {
    const project = new AgileProject(
        "Digital Banking Platform",
        "Product Owner",
        "Scrum Master"
    );

    const authentication = project.addStory({
        title: "Customer Authentication",
        description: "Implement secure login.",
        acceptanceCriteria: [
            "Valid credentials authenticate",
            "Invalid credentials are rejected",
            "Failed attempts are rate limited"
        ],
        points: 8,
        priority: "CRITICAL",
        businessValue: 95
    });

    const dashboard = project.addStory({
        title: "Account Dashboard",
        description: "Show account balances.",
        acceptanceCriteria: [
            "Balances are displayed",
            "Account access is authorized"
        ],
        points: 5,
        priority: "HIGH",
        businessValue: 85
    });

    const history = project.addStory({
        title: "Transaction History",
        description: "Show recent transactions.",
        acceptanceCriteria: [
            "Transactions are sorted",
            "Pagination is supported"
        ],
        points: 8,
        priority: "MEDIUM",
        businessValue: 70
    });

    for (const story of [authentication, dashboard, history]) {
        story.transition(StoryStatus.READY);
    }

    const sprint = project.addSprint({
        name: "Sprint 1",
        startDate: new Date().toISOString(),
        endDate: new Date(
            Date.now() + 13 * 86400000
        ).toISOString(),
        capacity: 20
    });

    project.planSprint(
        sprint.id,
        [authentication.id, dashboard.id]
    );

    await project.startSprint(sprint.id);

    project.assignStory(authentication.id, "Developer A");
    project.submitForReview(authentication.id);

    await project.completeStory(
        authentication.id,
        new Set(authentication.acceptanceCriteria)
    );

    project.recordDailyScrum(sprint.id, 5);

    project.assignStory(dashboard.id, "Developer B");
    project.submitForReview(dashboard.id);

    await project.completeStory(
        dashboard.id,
        new Set(dashboard.acceptanceCriteria)
    );

    project.recordDailyScrum(sprint.id, 0);
    project.completeSprint(sprint.id);

    project.recordReview(
        sprint.id,
        "Authentication and dashboard accepted."
    );

    project.recordRetrospective(sprint.id, {
        wentWell: ["Team collaboration", "Clear sprint goal"],
        improvements: ["Improve integration test coverage"],
        actions: ["Add automated integration tests"]
    });

    console.log("\nAGILE PROJECT REPORT");
    console.log("============================");
    console.log("Project:", project.name);
    console.table(project.prioritizeBacklog().map(story => ({
        title: story.title,
        priority: story.priority,
        points: story.points,
        status: story.status
    })));

    console.log("Sprint metrics:");
    console.log(project.sprintMetrics(sprint.id));

    console.log("Average velocity:", project.getAverageVelocity());

    // Export to a new file. Existing reports are not overwritten.
    try {
        await project.exportReport("agile_report.json");
        console.log("Report saved to agile_report.json");
    } catch (error) {
        if (error.code === "EEXIST") {
            console.error("Report already exists; file was preserved.");
        } else {
            throw error;
        }
    }

    // Demonstrate validation failure.
    try {
        project.planSprint(sprint.id, [history.id]);
    } catch (error) {
        console.log("Expected workflow validation:", error.message);
    }
}


main().catch(error => {
    console.error("Agile project execution failed:", error.message);
    process.exitCode = 1;
});
