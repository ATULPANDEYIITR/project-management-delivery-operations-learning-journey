"use strict";

/*
 * Event-driven Issue Log Management System.
 * Runtime: Node.js 18+
 *
 * Implements issue registration, assignment, lifecycle management,
 * event subscriptions, SLA evaluation, filtering, reporting,
 * audit history, and atomic JSON persistence.
 */

const fs = require("node:fs/promises");
const path = require("node:path");
const { EventEmitter } = require("node:events");
const crypto = require("node:crypto");

// ---------------------------------------------------------
// Enumerations
// ---------------------------------------------------------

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

const Severity = Object.freeze({
    CRITICAL: "CRITICAL",
    MAJOR: "MAJOR",
    MINOR: "MINOR",
    TRIVIAL: "TRIVIAL"
});

const Category = Object.freeze({
    BUG: "BUG",
    SECURITY: "SECURITY",
    PERFORMANCE: "PERFORMANCE",
    INFRASTRUCTURE: "INFRASTRUCTURE",
    REQUIREMENT: "REQUIREMENT",
    DOCUMENTATION: "DOCUMENTATION",
    OTHER: "OTHER"
});

const TRANSITIONS = Object.freeze({
    OPEN: [
        Status.IN_PROGRESS,
        Status.BLOCKED,
        Status.CLOSED
    ],
    IN_PROGRESS: [
        Status.BLOCKED,
        Status.RESOLVED,
        Status.OPEN
    ],
    BLOCKED: [
        Status.IN_PROGRESS,
        Status.OPEN,
        Status.CLOSED
    ],
    RESOLVED: [
        Status.CLOSED,
        Status.REOPENED
    ],
    CLOSED: [
        Status.REOPENED
    ],
    REOPENED: [
        Status.IN_PROGRESS,
        Status.BLOCKED,
        Status.CLOSED
    ]
});

const PRIORITY_WEIGHT = Object.freeze({
    CRITICAL: 1,
    HIGH: 2,
    MEDIUM: 3,
    LOW: 4
});

// ---------------------------------------------------------
// Errors and validation
// ---------------------------------------------------------

class IssueError extends Error {}
class NotFoundError extends IssueError {}
class ValidationError extends IssueError {}
class TransitionError extends IssueError {}
class ConcurrencyError extends IssueError {}

function validateText(value, field, maxLength) {
    if (typeof value !== "string") {
        throw new ValidationError(`${field} must be a string`);
    }

    const normalized = value.trim();

    if (!normalized || normalized.length > maxLength) {
        throw new ValidationError(
            `${field} must contain 1-${maxLength} characters`
        );
    }

    return normalized;
}

function validateEmail(email) {
    email = validateText(email, "Email", 254);

    if (!/^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$/i.test(email)) {
        throw new ValidationError("Invalid email address");
    }

    return email.toLowerCase();
}

function validateEnum(value, enumeration, field) {
    if (!Object.values(enumeration).includes(value)) {
        throw new ValidationError(`Invalid ${field}: ${value}`);
    }

    return value;
}

// ---------------------------------------------------------
// Issue entity
// ---------------------------------------------------------

class Issue {
    constructor(data) {
        this.id = data.id || crypto.randomUUID();
        this.title = validateText(data.title, "Title", 200);
        this.description = validateText(
            data.description,
            "Description",
            5000
        );

        this.category = validateEnum(
            data.category,
            Category,
            "category"
        );

        this.priority = validateEnum(
            data.priority,
            Priority,
            "priority"
        );

        this.severity = validateEnum(
            data.severity,
            Severity,
            "severity"
        );

        this.reporter = validateEmail(data.reporter);

        this.assignee = data.assignee
            ? validateEmail(data.assignee)
            : null;

        this.project = validateText(
            data.project || "GENERAL",
            "Project",
            100
        );

        this.status = data.status || Status.OPEN;

        this.createdAt = data.createdAt || new Date().toISOString();
        this.updatedAt = data.updatedAt || this.createdAt;

        this.dueAt = data.dueAt || null;
        this.resolvedAt = data.resolvedAt || null;
        this.closedAt = data.closedAt || null;

        this.tags = new Set(data.tags || []);
        this.comments = data.comments || [];
        this.history = data.history || [];

        this.version = data.version || 1;

        this.validateDates();
    }

    validateDates() {
        for (const value of [
            this.createdAt,
            this.updatedAt,
            this.dueAt,
            this.resolvedAt,
            this.closedAt
        ]) {
            if (value !== null && !Number.isFinite(Date.parse(value))) {
                throw new ValidationError("Invalid issue date");
            }
        }
    }

    isOverdue(now = new Date()) {
        if (!this.dueAt) return false;

        if ([Status.RESOLVED, Status.CLOSED].includes(this.status)) {
            return false;
        }

        return now > new Date(this.dueAt);
    }

    toJSON() {
        return {
            ...this,
            tags: [...this.tags]
        };
    }
}

// ---------------------------------------------------------
// Issue log service
// ---------------------------------------------------------

class IssueLogService extends EventEmitter {
    #issues = new Map();
    #nextNumber = 1;
    #actor = "system";

    constructor() {
        super();
        this.setMaxListeners(50);
    }

    get count() {
        return this.#issues.size;
    }

    get(id) {
        const issue = this.#issues.get(id);

        if (!issue) {
            throw new NotFoundError(`Issue ${id} not found`);
        }

        return issue;
    }

    #audit(issue, action, oldValue, newValue, actor) {
        const entry = Object.freeze({
            actor: validateEmail(actor),
            action,
            oldValue,
            newValue,
            timestamp: new Date().toISOString()
        });

        issue.history.push(entry);
        issue.updatedAt = entry.timestamp;
        issue.version += 1;
    }

    #emitSafely(event, payload) {
        // A failing observer must not undo a committed issue change.
        for (const listener of this.listeners(event)) {
            try {
                listener(payload);
            } catch (error) {
                console.error(
                    `Event listener failure for ${event}:`,
                    error.message
                );
            }
        }
    }

    create(data) {
        const issue = new Issue(data);

        if (this.#issues.has(issue.id)) {
            throw new ValidationError("Duplicate issue identifier");
        }

        const number = this.#nextNumber++;

        issue.number = number;

        this.#audit(
            issue,
            "CREATED",
            null,
            Status.OPEN,
            issue.reporter
        );

        this.#issues.set(issue.id, issue);

        this.#emitSafely("issue:created", issue);

        return issue;
    }

    assign(id, assignee, actor) {
        const issue = this.get(id);

        const normalizedAssignee = validateEmail(assignee);
        actor = validateEmail(actor);

        const previous = issue.assignee;

        issue.assignee = normalizedAssignee;

        this.#audit(
            issue,
            "ASSIGNED",
            previous,
            normalizedAssignee,
            actor
        );

        this.#emitSafely("issue:assigned", issue);

        return issue;
    }

    transition(id, nextStatus, actor) {
        const issue = this.get(id);

        if (!Object.values(Status).includes(nextStatus)) {
            throw new ValidationError("Unknown issue status");
        }

        if (!TRANSITIONS[issue.status].includes(nextStatus)) {
            throw new TransitionError(
                `Transition ${issue.status} -> ${nextStatus} rejected`
            );
        }

        const previous = issue.status;
        const timestamp = new Date().toISOString();

        issue.status = nextStatus;

        if (nextStatus === Status.RESOLVED) {
            issue.resolvedAt = timestamp;
        }

        if (nextStatus === Status.CLOSED) {
            issue.closedAt = timestamp;
        }

        if (nextStatus === Status.REOPENED) {
            issue.resolvedAt = null;
            issue.closedAt = null;
        }

        this.#audit(
            issue,
            "STATUS_CHANGED",
            previous,
            nextStatus,
            actor
        );

        this.#emitSafely("issue:status-changed", {
            id: issue.id,
            previous,
            current: nextStatus,
            version: issue.version
        });

        return issue;
    }

    addComment(id, author, message) {
        const issue = this.get(id);

        const comment = Object.freeze({
            id: crypto.randomUUID(),
            author: validateEmail(author),
            message: validateText(message, "Comment", 3000),
            createdAt: new Date().toISOString()
        });

        issue.comments.push(comment);

        this.#audit(
            issue,
            "COMMENT_ADDED",
            null,
            comment.id,
            author
        );

        this.#emitSafely("issue:comment-added", comment);

        return comment;
    }

    changePriority(id, priority, actor) {
        const issue = this.get(id);

        validateEnum(priority, Priority, "priority");

        const previous = issue.priority;
        issue.priority = priority;

        this.#audit(
            issue,
            "PRIORITY_CHANGED",
            previous,
            priority,
            actor
        );

        this.#emitSafely("issue:priority-changed", issue);

        return issue;
    }

    addTag(id, tag, actor) {
        const issue = this.get(id);
        tag = validateText(tag, "Tag", 50).toLowerCase();

        if (issue.tags.has(tag)) return false;

        issue.tags.add(tag);

        this.#audit(
            issue,
            "TAG_ADDED",
            null,
            tag,
            actor
        );

        return true;
    }

    // -----------------------------------------------------
    // Optimistic concurrency
    // -----------------------------------------------------

    transitionWithVersion(id, expectedVersion, nextStatus, actor) {
        const issue = this.get(id);

        if (issue.version !== expectedVersion) {
            throw new ConcurrencyError(
                `Expected version ${expectedVersion}, ` +
                `found ${issue.version}`
            );
        }

        return this.transition(id, nextStatus, actor);
    }

    // -----------------------------------------------------
    // Search and filtering
    // -----------------------------------------------------

    search(filters = {}) {
        let result = [...this.#issues.values()];

        if (filters.status) {
            result = result.filter(
                i => i.status === filters.status
            );
        }

        if (filters.priority) {
            result = result.filter(
                i => i.priority === filters.priority
            );
        }

        if (filters.category) {
            result = result.filter(
                i => i.category === filters.category
            );
        }

        if (filters.project) {
            result = result.filter(
                i => i.project === filters.project
            );
        }

        if (filters.assignee) {
            const email = validateEmail(filters.assignee);

            result = result.filter(
                i => i.assignee === email
            );
        }

        if (filters.overdue) {
            result = result.filter(i => i.isOverdue());
        }

        if (filters.keyword) {
            const keyword = validateText(
                filters.keyword,
                "Keyword",
                100
            ).toLowerCase();

            result = result.filter(
                i =>
                    i.title.toLowerCase().includes(keyword) ||
                    i.description.toLowerCase().includes(keyword)
            );
        }

        return result.sort(
            (a, b) =>
                PRIORITY_WEIGHT[a.priority] -
                PRIORITY_WEIGHT[b.priority]
        );
    }

    // -----------------------------------------------------
    // SLA evaluation
    // -----------------------------------------------------

    evaluateSLA(issue) {
        const responseHours = {
            CRITICAL: 1,
            HIGH: 4,
            MEDIUM: 24,
            LOW: 72
        };

        const deadline = new Date(issue.createdAt);

        deadline.setHours(
            deadline.getHours() + responseHours[issue.priority]
        );

        const completed = [
            Status.RESOLVED,
            Status.CLOSED
        ].includes(issue.status);

        return {
            issueId: issue.id,
            responseDeadline: deadline.toISOString(),
            breached: !completed && new Date() > deadline,
            priority: issue.priority
        };
    }

    // -----------------------------------------------------
    // Reporting
    // -----------------------------------------------------

    dashboard() {
        const issues = [...this.#issues.values()];

        const countBy = (field, values) =>
            Object.fromEntries(
                values.map(value => [
                    value,
                    issues.filter(i => i[field] === value).length
                ])
            );

        return {
            total: issues.length,
            status: countBy("status", Object.values(Status)),
            priority: countBy("priority", Object.values(Priority)),
            categories: countBy(
                "category",
                Object.values(Category)
            ),
            overdue: issues.filter(i => i.isOverdue()).length,
            unassigned: issues.filter(i => !i.assignee).length
        };
    }

    // -----------------------------------------------------
    // Asynchronous persistence
    // -----------------------------------------------------

    async save(filename) {
        const target = path.resolve(filename);

        await fs.mkdir(path.dirname(target), {
            recursive: true
        });

        const snapshot = {
            schemaVersion: 1,
            nextNumber: this.#nextNumber,
            issues: [...this.#issues.values()].map(
                issue => issue.toJSON()
            )
        };

        const temporary = `${target}.${crypto.randomUUID()}.tmp`;

        try {
            await fs.writeFile(
                temporary,
                JSON.stringify(snapshot, null, 2),
                { encoding: "utf8", flag: "wx", mode: 0o600 }
            );

            await fs.rename(temporary, target);
        } catch (error) {
            await fs.rm(temporary, { force: true }).catch(() => {});
            throw error;
        }
    }

    async load(filename) {
        const content = await fs.readFile(filename, "utf8");
        const data = JSON.parse(content);

        if (data.schemaVersion !== 1 ||
            !Array.isArray(data.issues) ||
            !Number.isInteger(data.nextNumber)) {
            throw new ValidationError("Invalid persistence format");
        }

        const restored = new Map();

        for (const item of data.issues) {
            const issue = new Issue(item);

            if (restored.has(issue.id)) {
                throw new ValidationError("Duplicate issue ID");
            }

            if (!Number.isInteger(issue.version) ||
                issue.version < 1) {
                throw new ValidationError("Invalid issue version");
            }

            restored.set(issue.id, issue);
        }

        this.#issues = restored;
        this.#nextNumber = data.nextNumber;

        if (this.#nextNumber <= 0) {
            throw new ValidationError("Invalid issue sequence");
        }
    }
}

// ---------------------------------------------------------
// Event observers
// ---------------------------------------------------------

function registerObservers(service) {
    service.on("issue:created", issue => {
        console.log(
            `[EVENT] New issue #${issue.number}: ${issue.title}`
        );
    });

    service.on("issue:status-changed", event => {
        console.log(
            `[EVENT] ${event.id}: ${event.previous} -> ${event.current}`
        );
    });

    service.on("issue:assigned", issue => {
        console.log(
            `[EVENT] Assigned ${issue.number} to ${issue.assignee}`
        );
    });
}

// ---------------------------------------------------------
// Demonstration
// ---------------------------------------------------------

async function main() {
    const service = new IssueLogService();

    registerObservers(service);

    const manager = "manager@example.com";
    const engineer = "engineer@example.com";
    const auditor = "auditor@example.com";

    const securityIssue = service.create({
        title: "Unauthorized access to audit endpoint",
        description: "An endpoint permits access without proper authorization.",
        category: Category.SECURITY,
        priority: Priority.CRITICAL,
        severity: Severity.CRITICAL,
        reporter: manager,
        assignee: engineer,
        project: "IDENTITY_PLATFORM",
        tags: ["security", "access-control"]
    });

    const performanceIssue = service.create({
        title: "Slow report generation",
        description: "Large reports take longer than the permitted duration.",
        category: Category.PERFORMANCE,
        priority: Priority.HIGH,
        severity: Severity.MAJOR,
        reporter: manager,
        project: "REPORTING"
    });

    service.addComment(
        securityIssue.id,
        auditor,
        "The authorization failure has been reproduced."
    );

    service.transition(
        securityIssue.id,
        Status.IN_PROGRESS,
        engineer
    );

    service.transition(
        securityIssue.id,
        Status.RESOLVED,
        engineer
    );

    service.transition(
        securityIssue.id,
        Status.REOPENED,
        auditor
    );

    service.assign(
        performanceIssue.id,
        engineer,
        manager
    );

    service.changePriority(
        performanceIssue.id,
        Priority.MEDIUM,
        manager
    );

    console.log("\nSECURITY ISSUES");

    for (const issue of service.search({
        category: Category.SECURITY
    })) {
        console.log(issue.number, issue.title, issue.status);
    }

    console.log("\nDASHBOARD");
    console.log(JSON.stringify(service.dashboard(), null, 2));

    console.log("\nSLA");
    console.log(service.evaluateSLA(securityIssue));

    // Demonstrate optimistic concurrency rejection.
    try {
        service.transitionWithVersion(
            securityIssue.id,
            1,
            Status.CLOSED,
            manager
        );
    } catch (error) {
        console.log("Expected concurrency rejection:", error.message);
    }

    // Demonstrate invalid transition rejection.
    try {
        service.transition(
            performanceIssue.id,
            Status.RESOLVED,
            engineer
        );
    } catch (error) {
        console.log("Expected transition rejection:", error.message);
    }

    const filename = path.join(
        process.cwd(),
        "issue-log-data.json"
    );

    await service.save(filename);

    const restored = new IssueLogService();
    await restored.load(filename);

    console.log("\nRESTORED ISSUE COUNT:", restored.count);

    if (restored.count !== 2) {
        throw new Error("Persistence verification failed");
    }

    console.log("All JavaScript checks passed.");
}

main().catch(error => {
    console.error("Application failure:", error.message);
    process.exitCode = 1;
});
