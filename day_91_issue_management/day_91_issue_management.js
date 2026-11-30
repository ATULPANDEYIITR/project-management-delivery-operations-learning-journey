"use strict";

const { EventEmitter } = require("node:events");
const fs = require("node:fs/promises");
const path = require("node:path");
const crypto = require("node:crypto");

const Status = Object.freeze({
    OPEN: "OPEN",
    IN_PROGRESS: "IN_PROGRESS",
    BLOCKED: "BLOCKED",
    RESOLVED: "RESOLVED",
    CLOSED: "CLOSED",
    REOPENED: "REOPENED"
});

const Priority = Object.freeze({
    CRITICAL: "CRITICAL",
    HIGH: "HIGH",
    MEDIUM: "MEDIUM",
    LOW: "LOW"
});

const Roles = Object.freeze({
    REPORTER: "REPORTER",
    DEVELOPER: "DEVELOPER",
    MANAGER: "MANAGER",
    ADMIN: "ADMIN"
});

const IssueTypes = Object.freeze({
    BUG: "BUG",
    TASK: "TASK",
    RISK: "RISK",
    INCIDENT: "INCIDENT",
    CHANGE: "CHANGE",
    DEPENDENCY: "DEPENDENCY"
});

const TRANSITIONS = Object.freeze({
    OPEN: [Status.IN_PROGRESS, Status.BLOCKED, Status.CLOSED],
    IN_PROGRESS: [Status.BLOCKED, Status.RESOLVED, Status.OPEN],
    BLOCKED: [Status.IN_PROGRESS, Status.OPEN, Status.CLOSED],
    RESOLVED: [Status.CLOSED, Status.REOPENED],
    CLOSED: [Status.REOPENED],
    REOPENED: [Status.IN_PROGRESS, Status.BLOCKED, Status.CLOSED]
});

class IssueError extends Error {}
class ValidationError extends IssueError {}
class AuthorizationError extends IssueError {}
class TransitionError extends IssueError {}
class ConcurrencyError extends IssueError {}

function validateEnum(value, enumeration, field) {
    if (!Object.values(enumeration).includes(value)) {
        throw new ValidationError(`Invalid ${field}: ${value}`);
    }
}

class Issue {
    constructor({
        id,
        title,
        description,
        type,
        priority,
        reporterId,
        dueDate = null
    }) {
        if (typeof title !== "string" || !title.trim() || title.length > 200) {
            throw new ValidationError("Invalid issue title.");
        }

        if (typeof description !== "string" || !description.trim()) {
            throw new ValidationError("Description is required.");
        }

        validateEnum(type, IssueTypes, "issue type");
        validateEnum(priority, Priority, "priority");

        if (dueDate !== null && !Number.isFinite(Date.parse(dueDate))) {
            throw new ValidationError("Invalid due date.");
        }

        this.id = id;
        this.title = title.trim();
        this.description = description.trim();
        this.type = type;
        this.priority = priority;
        this.reporterId = reporterId;
        this.assigneeId = null;
        this.status = Status.OPEN;
        this.dueDate = dueDate;
        this.dependencies = new Set();
        this.comments = [];
        this.history = [];
        this.version = 1;
        this.createdAt = new Date().toISOString();
        this.updatedAt = this.createdAt;
        this.resolvedAt = null;
    }
}

class IssueManagementService extends EventEmitter {
    #users = new Map();
    #issues = new Map();
    #nextId = 1;
    #nextCommentId = 1;
    #eventQueue = Promise.resolve();

    registerUser(user) {
        if (!user || typeof user.id !== "string" || !user.id.trim()) {
            throw new ValidationError("Invalid user identifier.");
        }

        if (this.#users.has(user.id)) {
            throw new ValidationError("User already exists.");
        }

        validateEnum(user.role, Roles, "role");

        this.#users.set(user.id, Object.freeze({
            id: user.id,
            name: String(user.name).trim(),
            role: user.role,
            active: user.active !== false
        }));
    }

    #user(id) {
        const user = this.#users.get(id);

        if (!user || !user.active) {
            throw new AuthorizationError("User is unavailable.");
        }

        return user;
    }

    #issue(id) {
        const issue = this.#issues.get(id);

        if (!issue) {
            throw new ValidationError(`Issue ${id} not found.`);
        }

        return issue;
    }

    #authorize(actorId, allowedRoles) {
        const actor = this.#user(actorId);

        if (!allowedRoles.includes(actor.role)) {
            throw new AuthorizationError("Insufficient permissions.");
        }

        return actor;
    }

    #record(issue, actorId, action, details = {}) {
        issue.history.push(Object.freeze({
            eventId: crypto.randomUUID(),
            actorId,
            action,
            details: structuredClone(details),
            timestamp: new Date().toISOString()
        }));

        issue.updatedAt = new Date().toISOString();
        issue.version++;
    }

    #checkVersion(issue, expectedVersion) {
        if (
            expectedVersion !== undefined &&
            issue.version !== expectedVersion
        ) {
            throw new ConcurrencyError("Stale issue version.");
        }
    }

    async #publish(eventName, payload) {
        // Serialize asynchronous event delivery.
        this.#eventQueue = this.#eventQueue.then(async () => {
            this.emit(eventName, structuredClone(payload));
        });

        return this.#eventQueue;
    }

    async createIssue(actorId, input) {
        this.#user(actorId);

        const issue = new Issue({
            id: this.#nextId++,
            ...input,
            reporterId: actorId
        });

        this.#issues.set(issue.id, issue);

        this.#record(issue, actorId, "CREATED");

        await this.#publish("issue.created", this.snapshot(issue.id));

        return this.snapshot(issue.id);
    }

    async assignIssue(
        actorId,
        issueId,
        assigneeId,
        expectedVersion
    ) {
        this.#authorize(actorId, [Roles.MANAGER, Roles.ADMIN]);

        const issue = this.#issue(issueId);
        const assignee = this.#user(assigneeId);

        this.#checkVersion(issue, expectedVersion);

        if (![Roles.DEVELOPER, Roles.MANAGER].includes(assignee.role)) {
            throw new ValidationError("Invalid assignee role.");
        }

        if ([Status.CLOSED, Status.RESOLVED].includes(issue.status)) {
            throw new TransitionError("Completed issues cannot be assigned.");
        }

        issue.assigneeId = assigneeId;

        this.#record(issue, actorId, "ASSIGNED", { assigneeId });

        await this.#publish("issue.assigned", this.snapshot(issueId));

        return this.snapshot(issueId);
    }

    #hasCircularDependency(issueId, dependencyId) {
        const visited = new Set();

        function visit(currentId, service) {
            if (currentId === issueId) return true;
            if (visited.has(currentId)) return false;

            visited.add(currentId);

            const current = service.#issue(currentId);

            for (const child of current.dependencies) {
                if (visit(child, service)) return true;
            }

            return false;
        }

        return visit(dependencyId, this);
    }

    async addDependency(actorId, issueId, dependencyId) {
        this.#authorize(actorId, [Roles.MANAGER, Roles.ADMIN]);

        const issue = this.#issue(issueId);
        this.#issue(dependencyId);

        if (issueId === dependencyId) {
            throw new ValidationError("Self-dependency is prohibited.");
        }

        if (this.#hasCircularDependency(issueId, dependencyId)) {
            throw new ValidationError("Circular dependency detected.");
        }

        issue.dependencies.add(dependencyId);

        this.#record(issue, actorId, "DEPENDENCY_ADDED", {
            dependencyId
        });

        await this.#publish("issue.dependencyAdded", this.snapshot(issueId));
    }

    async changeStatus(
        actorId,
        issueId,
        newStatus,
        expectedVersion
    ) {
        const actor = this.#user(actorId);
        const issue = this.#issue(issueId);

        validateEnum(newStatus, Status, "status");
        this.#checkVersion(issue, expectedVersion);

        if (!TRANSITIONS[issue.status].includes(newStatus)) {
            throw new TransitionError(
                `Cannot change ${issue.status} to ${newStatus}.`
            );
        }

        if (newStatus === Status.IN_PROGRESS) {
            if (!issue.assigneeId) {
                throw new ValidationError("Issue must be assigned.");
            }

            for (const dependencyId of issue.dependencies) {
                const dependency = this.#issue(dependencyId);

                if (![Status.RESOLVED, Status.CLOSED].includes(dependency.status)) {
                    throw new ValidationError(
                        `Dependency ${dependencyId} is unresolved.`
                    );
                }
            }
        }

        const oldStatus = issue.status;
        issue.status = newStatus;

        if (newStatus === Status.RESOLVED) {
            issue.resolvedAt = new Date().toISOString();
        }

        if (newStatus === Status.REOPENED) {
            issue.resolvedAt = null;
        }

        this.#record(issue, actor.id, "STATUS_CHANGED", {
            oldStatus,
            newStatus
        });

        await this.#publish("issue.statusChanged", this.snapshot(issueId));

        return this.snapshot(issueId);
    }

    async addComment(actorId, issueId, message) {
        this.#user(actorId);

        const issue = this.#issue(issueId);

        if (issue.status === Status.CLOSED) {
            throw new TransitionError("Closed issue cannot receive comments.");
        }

        if (
            typeof message !== "string" ||
            !message.trim() ||
            message.length > 5000
        ) {
            throw new ValidationError("Invalid comment.");
        }

        const comment = Object.freeze({
            id: this.#nextCommentId++,
            authorId: actorId,
            message: message.trim(),
            createdAt: new Date().toISOString()
        });

        issue.comments.push(comment);

        this.#record(issue, actorId, "COMMENT_ADDED", {
            commentId: comment.id
        });

        await this.#publish("issue.commentAdded", this.snapshot(issueId));

        return comment;
    }

    snapshot(issueId) {
        const issue = this.#issue(issueId);

        return structuredClone({
            ...issue,
            dependencies: [...issue.dependencies]
        });
    }

    listIssues(filter = {}) {
        return [...this.#issues.values()]
            .filter(issue =>
                (!filter.status || issue.status === filter.status) &&
                (!filter.priority || issue.priority === filter.priority) &&
                (!filter.assigneeId || issue.assigneeId === filter.assigneeId)
            )
            .map(issue => this.snapshot(issue.id));
    }

    report() {
        const issues = [...this.#issues.values()];

        const count = key => issues.reduce((result, issue) => {
            result[issue[key]] = (result[issue[key]] || 0) + 1;
            return result;
        }, {});

        const now = Date.now();

        return {
            total: issues.length,
            statuses: count("status"),
            priorities: count("priority"),
            overdue: issues.filter(issue =>
                issue.dueDate &&
                Date.parse(issue.dueDate) < now &&
                ![Status.RESOLVED, Status.CLOSED].includes(issue.status)
            ).length
        };
    }

    async exportJSON(filename) {
        const data = [...this.#issues.values()].map(issue =>
            this.snapshot(issue.id)
        );

        const destination = path.resolve(filename);
        const temporary = `${destination}.${crypto.randomUUID()}.tmp`;

        try {
            await fs.writeFile(
                temporary,
                JSON.stringify(data, null, 2),
                { encoding: "utf8", flag: "wx", mode: 0o600 }
            );

            await fs.rename(temporary, destination);
        } catch (error) {
            await fs.unlink(temporary).catch(() => {});
            throw error;
        }
    }
}

async function main() {
    const service = new IssueManagementService();

    service.registerUser({
        id: "M01",
        name: "Project Manager",
        role: Roles.MANAGER
    });

    service.registerUser({
        id: "D01",
        name: "Developer",
        role: Roles.DEVELOPER
    });

    service.registerUser({
        id: "R01",
        name: "Reporter",
        role: Roles.REPORTER
    });

    service.on("issue.created", event => {
        console.log("Event: Issue created:", event.id);
    });

    service.on("issue.statusChanged", event => {
        console.log("Event: Status changed:", event.id, event.status);
    });

    const first = await service.createIssue("R01", {
        title: "Payment service unavailable",
        description: "Payment API returns connection errors.",
        type: IssueTypes.INCIDENT,
        priority: Priority.CRITICAL
    });

    const second = await service.createIssue("R01", {
        title: "Implement payment monitoring",
        description: "Introduce service health monitoring.",
        type: IssueTypes.TASK,
        priority: Priority.HIGH
    });

    await service.assignIssue("M01", first.id, "D01");
    await service.assignIssue("M01", second.id, "D01");

    await service.addDependency("M01", second.id, first.id);

    await service.changeStatus("D01", first.id, Status.IN_PROGRESS);

    await service.addComment(
        "D01",
        first.id,
        "Investigating the payment gateway connection."
    );

    await service.changeStatus("D01", first.id, Status.RESOLVED);
    await service.changeStatus("D01", first.id, Status.CLOSED);

    await service.changeStatus("D01", second.id, Status.IN_PROGRESS);

    await service.changeStatus("D01", second.id, Status.RESOLVED);

    console.log("\nIssue report:");
    console.log(JSON.stringify(service.report(), null, 2));

    console.log("\nFiltered critical issues:");
    console.log(
        service.listIssues({ priority: Priority.CRITICAL })
    );

    try {
        await service.changeStatus("D01", second.id, Status.OPEN);
    } catch (error) {
        console.log("Expected transition failure:", error.message);
    }

    try {
        await service.assignIssue("M01", second.id, "D01", 1);
    } catch (error) {
        console.log("Expected concurrency failure:", error.message);
    }

    await service.exportJSON("issues_export.json");
}

main().catch(error => {
    console.error("Issue management failure:", error.message);
    process.exitCode = 1;
});
