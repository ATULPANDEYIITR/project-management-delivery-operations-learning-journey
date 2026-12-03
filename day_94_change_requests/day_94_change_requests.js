"use strict";

/**
 * Change Request Documentation and Workflow Engine.
 *
 * Node.js 18+
 * Uses only built-in modules.
 *
 * Features:
 * - Structured change request documentation
 * - Event-driven workflow processing
 * - Version-controlled document updates
 * - Review and approval separation
 * - Implementation evidence
 * - Immutable audit events
 * - JSON export
 */

const fs = require("node:fs/promises");
const crypto = require("node:crypto");
const EventEmitter = require("node:events");

// ---------------------------------------------------------
// Enumerations
// ---------------------------------------------------------

const ChangeType = Object.freeze({
    STANDARD: "standard",
    NORMAL: "normal",
    EMERGENCY: "emergency"
});

const Priority = Object.freeze({
    LOW: "low",
    MEDIUM: "medium",
    HIGH: "high",
    CRITICAL: "critical"
});

const Status = Object.freeze({
    DRAFT: "draft",
    SUBMITTED: "submitted",
    UNDER_REVIEW: "under_review",
    APPROVED: "approved",
    REJECTED: "rejected",
    SCHEDULED: "scheduled",
    IMPLEMENTING: "implementing",
    COMPLETED: "completed",
    FAILED: "failed",
    CANCELLED: "cancelled"
});

const Decision = Object.freeze({
    APPROVED: "approved",
    REJECTED: "rejected",
    NEEDS_INFORMATION: "needs_information"
});

const transitions = Object.freeze({
    draft: ["submitted", "cancelled"],
    submitted: ["under_review", "cancelled"],
    under_review: [
        "approved",
        "rejected",
        "submitted",
        "cancelled"
    ],
    approved: ["scheduled", "cancelled"],
    scheduled: ["implementing", "cancelled"],
    implementing: ["completed", "failed"],
    failed: ["scheduled", "cancelled"],
    rejected: [],
    completed: [],
    cancelled: []
});

// ---------------------------------------------------------
// Custom errors
// ---------------------------------------------------------

class DomainError extends Error {}
class ValidationError extends DomainError {}
class AuthorizationError extends DomainError {}
class ConflictError extends DomainError {}
class TransitionError extends DomainError {}

// ---------------------------------------------------------
// Validation utilities
// ---------------------------------------------------------

function requireText(value, field, maximum = 5000) {
    if (
        typeof value !== "string" ||
        value.trim().length === 0 ||
        value.length > maximum
    ) {
        throw new ValidationError(
            `Invalid or missing field: ${field}`
        );
    }

    return value.trim();
}

function validateRequest(data) {
    requireText(data.title, "title", 200);
    requireText(data.description, "description");
    requireText(data.justification, "justification");
    requireText(data.implementationPlan, "implementationPlan");
    requireText(data.rollbackPlan, "rollbackPlan");
    requireText(data.riskAssessment, "riskAssessment");

    if (!Object.values(ChangeType).includes(data.type)) {
        throw new ValidationError("Unsupported change type.");
    }

    if (!Object.values(Priority).includes(data.priority)) {
        throw new ValidationError("Unsupported priority.");
    }

    if (!Array.isArray(data.affectedSystems)) {
        throw new ValidationError("Affected systems must be an array.");
    }

    if (
        data.affectedSystems.length === 0 ||
        data.affectedSystems.length > 30
    ) {
        throw new ValidationError("Invalid affected systems count.");
    }

    const normalized = data.affectedSystems.map(system => {
        if (typeof system !== "string" || !system.trim()) {
            throw new ValidationError("Invalid affected system.");
        }
        return system.trim().toLowerCase();
    });

    if (new Set(normalized).size !== normalized.length) {
        throw new ValidationError("Duplicate affected systems.");
    }

    if (
        data.type === ChangeType.EMERGENCY &&
        ![Priority.HIGH, Priority.CRITICAL].includes(data.priority)
    ) {
        throw new ValidationError(
            "Emergency changes require high or critical priority."
        );
    }

    return true;
}

// ---------------------------------------------------------
// Role authorization
// ---------------------------------------------------------

const permissions = Object.freeze({
    requester: ["create", "edit", "submit"],
    reviewer: ["review"],
    change_manager: ["review", "approve", "schedule"],
    implementer: ["implement"],
    administrator: [
        "create",
        "edit",
        "submit",
        "review",
        "approve",
        "schedule",
        "cancel"
    ]
});

// ---------------------------------------------------------
// Event-driven management engine
// ---------------------------------------------------------

class ChangeRequestManager extends EventEmitter {

    #requests = new Map();
    #users = new Map();
    #processing = Promise.resolve();

    constructor() {
        super();

        this.on("request.created", event => {
            console.log(`[EVENT] Created: ${event.changeId}`);
        });

        this.on("request.status", event => {
            console.log(
                `[EVENT] ${event.changeId}: ` +
                `${event.previous} -> ${event.current}`
            );
        });
    }

    registerUser(username, role) {
        requireText(username, "username", 100);

        if (!permissions[role]) {
            throw new ValidationError("Invalid user role.");
        }

        if (this.#users.has(username)) {
            throw new ConflictError("User already exists.");
        }

        this.#users.set(username, {
            username,
            role,
            active: true
        });
    }

    authorize(username, permission) {
        const user = this.#users.get(username);

        if (!user || !user.active) {
            throw new AuthorizationError("Inactive or unknown user.");
        }

        if (!permissions[user.role].includes(permission)) {
            throw new AuthorizationError(
                `${user.role} cannot perform ${permission}.`
            );
        }

        return user;
    }

    getRequest(changeId) {
        const request = this.#requests.get(changeId);

        if (!request) {
            throw new DomainError("Change request not found.");
        }

        return request;
    }

    snapshot(request) {
        // Prevent callers from directly modifying stored workflow state.
        return structuredClone(request);
    }

    recordAudit(request, actor, action, details) {
        const event = Object.freeze({
            eventId: crypto.randomUUID(),
            actor,
            action,
            details,
            version: request.version,
            timestamp: new Date().toISOString()
        });

        request.audit.push(event);
    }

    create(username, data) {
        this.authorize(username, "create");

        if (data.requester !== username) {
            throw new AuthorizationError(
                "Requester must match the authenticated identity."
            );
        }

        validateRequest(data);

        const changeId = crypto.randomUUID();

        const request = {
            changeId,
            ...structuredClone(data),
            status: Status.DRAFT,
            version: 1,
            createdAt: new Date().toISOString(),
            updatedAt: new Date().toISOString(),
            reviews: [],
            documentationHistory: [],
            implementationEvidence: [],
            audit: []
        };

        this.#requests.set(changeId, request);

        this.recordAudit(
            request,
            username,
            "CREATED",
            "Change request documented."
        );

        this.emit("request.created", { changeId });

        return this.snapshot(request);
    }

    updateDocumentation(
        changeId,
        username,
        field,
        newValue,
        expectedVersion
    ) {
        this.authorize(username, "edit");

        const request = this.getRequest(changeId);

        if (request.requester !== username) {
            throw new AuthorizationError(
                "Only the requester can edit this documentation."
            );
        }

        if (request.status !== Status.DRAFT) {
            throw new TransitionError(
                "Only draft documentation can be edited."
            );
        }

        if (request.version !== expectedVersion) {
            throw new ConflictError(
                "Version conflict. Refresh the request."
            );
        }

        const editable = new Set([
            "title",
            "description",
            "justification",
            "implementationPlan",
            "rollbackPlan",
            "riskAssessment"
        ]);

        if (!editable.has(field)) {
            throw new ValidationError("Field is not editable.");
        }

        requireText(newValue, field);

        const previousValue = request[field];
        request[field] = newValue;

        try {
            validateRequest(request);
        } catch (error) {
            request[field] = previousValue;
            throw error;
        }

        request.documentationHistory.push({
            field,
            previousValue,
            newValue,
            editor: username,
            timestamp: new Date().toISOString()
        });

        request.version++;
        request.updatedAt = new Date().toISOString();

        this.recordAudit(
            request,
            username,
            "DOCUMENTATION_UPDATED",
            `Updated ${field}.`
        );

        return this.snapshot(request);
    }

    transition(request, actor, nextStatus, details) {
        const allowed = transitions[request.status];

        if (!allowed || !allowed.includes(nextStatus)) {
            throw new TransitionError(
                `Invalid transition: ${request.status} -> ${nextStatus}`
            );
        }

        const previous = request.status;
        request.status = nextStatus;
        request.version++;
        request.updatedAt = new Date().toISOString();

        this.recordAudit(
            request,
            actor,
            "STATUS_CHANGED",
            details
        );

        this.emit("request.status", {
            changeId: request.changeId,
            previous,
            current: nextStatus
        });
    }

    submit(changeId, username) {
        this.authorize(username, "submit");

        const request = this.getRequest(changeId);

        if (request.requester !== username) {
            throw new AuthorizationError("Submission not authorized.");
        }

        validateRequest(request);

        this.transition(
            request,
            username,
            Status.SUBMITTED,
            "Documentation submitted."
        );

        return this.snapshot(request);
    }

    startReview(changeId, username) {
        this.authorize(username, "review");

        const request = this.getRequest(changeId);

        this.transition(
            request,
            username,
            Status.UNDER_REVIEW,
            "Review initiated."
        );

        return this.snapshot(request);
    }

    review(changeId, username, decision, comments) {
        this.authorize(username, "review");

        const request = this.getRequest(changeId);

        if (request.status !== Status.UNDER_REVIEW) {
            throw new TransitionError("Request is not under review.");
        }

        if (request.requester === username) {
            throw new AuthorizationError(
                "Self-review is prohibited."
            );
        }

        if (!Object.values(Decision).includes(decision)) {
            throw new ValidationError("Invalid review decision.");
        }

        requireText(comments, "comments", 3000);

        if (request.reviews.some(item => item.reviewer === username)) {
            throw new ConflictError(
                "Reviewer has already submitted a decision."
            );
        }

        request.reviews.push({
            reviewer: username,
            decision,
            comments,
            timestamp: new Date().toISOString()
        });

        request.version++;

        this.recordAudit(
            request,
            username,
            "REVIEW_RECORDED",
            decision
        );

        if (decision === Decision.REJECTED) {
            this.transition(
                request,
                username,
                Status.REJECTED,
                "Review rejected the proposed change."
            );
        } else if (decision === Decision.NEEDS_INFORMATION) {
            this.transition(
                request,
                username,
                Status.SUBMITTED,
                "Additional documentation requested."
            );
        }

        return this.snapshot(request);
    }

    approve(changeId, username, requiredApprovals = 2) {
        this.authorize(username, "approve");

        const request = this.getRequest(changeId);

        if (request.status !== Status.UNDER_REVIEW) {
            throw new TransitionError(
                "Request must be under review."
            );
        }

        if (!Number.isInteger(requiredApprovals) || requiredApprovals < 1) {
            throw new ValidationError("Invalid approval threshold.");
        }

        const approvals = new Set(
            request.reviews
                .filter(item => item.decision === Decision.APPROVED)
                .map(item => item.reviewer)
        );

        if (approvals.size < requiredApprovals) {
            throw new ConflictError(
                `Approvals insufficient: ${approvals.size}/${requiredApprovals}`
            );
        }

        this.transition(
            request,
            username,
            Status.APPROVED,
            "Approval threshold satisfied."
        );

        return this.snapshot(request);
    }

    schedule(changeId, username) {
        this.authorize(username, "schedule");

        const request = this.getRequest(changeId);

        this.transition(
            request,
            username,
            Status.SCHEDULED,
            "Implementation scheduled."
        );

        return this.snapshot(request);
    }

    implement(changeId, username) {
        this.authorize(username, "implement");

        const request = this.getRequest(changeId);

        this.transition(
            request,
            username,
            Status.IMPLEMENTING,
            "Implementation started."
        );

        return this.snapshot(request);
    }

    complete(changeId, username, successful, evidence) {
        this.authorize(username, "implement");

        const request = this.getRequest(changeId);

        requireText(evidence, "implementation evidence", 5000);

        request.implementationEvidence.push({
            implementer: username,
            evidence,
            successful,
            timestamp: new Date().toISOString()
        });

        this.transition(
            request,
            username,
            successful ? Status.COMPLETED : Status.FAILED,
            evidence
        );

        return this.snapshot(request);
    }

    search({ status, priority, system } = {}) {
        return [...this.#requests.values()]
            .filter(request => !status || request.status === status)
            .filter(request => !priority || request.priority === priority)
            .filter(request =>
                !system ||
                request.affectedSystems.some(
                    item => item.toLowerCase() === system.toLowerCase()
                )
            )
            .sort((a, b) =>
                b.createdAt.localeCompare(a.createdAt)
            )
            .map(request => this.snapshot(request));
    }

    async exportJSON(changeId, filename) {
        const request = this.getRequest(changeId);

        if (!filename.endsWith(".json")) {
            throw new ValidationError("JSON extension required.");
        }

        await fs.writeFile(
            filename,
            JSON.stringify(request, null, 2),
            {
                encoding: "utf8",
                mode: 0o600,
                flag: "wx"
            }
        );
    }

    // Serialize asynchronous state-changing operations to avoid
    // concurrent updates overwriting one another in this process.
    executeExclusive(operation) {
        const result = this.#processing.then(operation);

        this.#processing = result.catch(() => undefined);

        return result;
    }
}

// ---------------------------------------------------------
// Demonstration
// ---------------------------------------------------------

async function main() {
    const manager = new ChangeRequestManager();

    manager.registerUser("alice", "requester");
    manager.registerUser("bob", "reviewer");
    manager.registerUser("carol", "reviewer");
    manager.registerUser("david", "change_manager");
    manager.registerUser("eric", "implementer");

    const request = manager.create("alice", {
        requester: "alice",
        title: "Production database security patch",
        description: "Document and apply a PostgreSQL security patch.",
        justification: "Reduce exposure to a documented vulnerability.",
        type: ChangeType.NORMAL,
        priority: Priority.HIGH,
        affectedSystems: [
            "PostgreSQL Production",
            "Application API"
        ],
        implementationPlan:
            "Verify backup, install patch, restart and test services.",
        rollbackPlan:
            "Restore verified backup and previous package version.",
        riskAssessment:
            "Temporary database unavailability during maintenance."
    });

    const id = request.changeId;

    manager.updateDocumentation(
        id,
        "alice",
        "description",
        "Apply the approved security patch after backup verification.",
        1
    );

    manager.submit(id, "alice");
    manager.startReview(id, "bob");

    manager.review(
        id,
        "bob",
        Decision.APPROVED,
        "Implementation and rollback plans are sufficient."
    );

    manager.review(
        id,
        "carol",
        Decision.APPROVED,
        "Risk assessment and validation procedures are acceptable."
    );

    manager.approve(id, "david", 2);
    manager.schedule(id, "david");
    manager.implement(id, "eric");

    manager.complete(
        id,
        "eric",
        true,
        "Patch installed and database health checks passed."
    );

    const results = manager.search({
        status: Status.COMPLETED
    });

    console.log("\nFINAL CHANGE REPORT");
    console.log(JSON.stringify(results, null, 2));

    console.log("\nDOCUMENTATION AUDIT");
    console.log(
        JSON.stringify(
            results[0].documentationHistory,
            null,
            2
        )
    );

    try {
        await manager.exportJSON(
            id,
            "change_request_report.json"
        );

        console.log("\nJSON export completed.");
    } catch (error) {
        console.error("Export failure:", error.message);
    }

    try {
        manager.implement(id, "eric");
    } catch (error) {
        console.log("\nExpected failure:", error.message);
    }
}

main().catch(error => {
    console.error("Application failure:", error.message);
    process.exitCode = 1;
});
