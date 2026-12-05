"use strict";

/*
 * Event-driven Change Approval and Governance Engine.
 * Runtime: Node.js 18+
 *
 * Focus:
 * - Event-driven approval decisions
 * - Risk-based policy evaluation
 * - Separation of duties
 * - Asynchronous validation
 * - Deployment authorization
 * - Immutable audit events
 */

const { EventEmitter } = require("node:events");
const { randomUUID } = require("node:crypto");
const fs = require("node:fs/promises");

const ChangeType = Object.freeze({
    STANDARD: "STANDARD",
    NORMAL: "NORMAL",
    EMERGENCY: "EMERGENCY"
});

const Status = Object.freeze({
    DRAFT: "DRAFT",
    SUBMITTED: "SUBMITTED",
    REVIEW: "UNDER_REVIEW",
    APPROVED: "APPROVED",
    REJECTED: "REJECTED",
    SCHEDULED: "SCHEDULED",
    IMPLEMENTING: "IMPLEMENTING",
    COMPLETED: "COMPLETED",
    FAILED: "FAILED",
    ROLLED_BACK: "ROLLED_BACK",
    CANCELLED: "CANCELLED"
});

const Risk = Object.freeze({
    LOW: "LOW",
    MEDIUM: "MEDIUM",
    HIGH: "HIGH",
    CRITICAL: "CRITICAL"
});

const Decision = Object.freeze({
    APPROVE: "APPROVE",
    REJECT: "REJECT",
    REQUEST_CHANGES: "REQUEST_CHANGES"
});

class ChangeError extends Error {}
class ValidationError extends ChangeError {}
class AuthorizationError extends ChangeError {}
class StateError extends ChangeError {}

const POLICIES = Object.freeze({
    LOW: {
        minimum: 1,
        roles: ["TEAM_LEAD"],
        testing: true,
        rollback: false
    },
    MEDIUM: {
        minimum: 2,
        roles: ["TEAM_LEAD", "SERVICE_OWNER"],
        testing: true,
        rollback: true
    },
    HIGH: {
        minimum: 2,
        roles: ["SERVICE_OWNER", "SECURITY_OFFICER"],
        testing: true,
        rollback: true
    },
    CRITICAL: {
        minimum: 3,
        roles: [
            "SERVICE_OWNER",
            "SECURITY_OFFICER",
            "CHANGE_MANAGER"
        ],
        testing: true,
        rollback: true
    }
});

class ChangeRepository {
    #records = new Map();

    save(change) {
        if (this.#records.has(change.id)) {
            throw new ValidationError("Duplicate change identifier.");
        }
        this.#records.set(change.id, change);
    }

    get(id) {
        const change = this.#records.get(id);
        if (!change) throw new ValidationError("Change not found.");
        return change;
    }

    all() {
        return [...this.#records.values()];
    }
}

class ApprovalEngine extends EventEmitter {
    constructor(users) {
        super();

        this.users = new Map();
        this.repository = new ChangeRepository();
        this.events = [];

        for (const user of users) {
            if (!user.id || !user.name || !Array.isArray(user.roles)) {
                throw new ValidationError("Invalid user definition.");
            }

            if (this.users.has(user.id)) {
                throw new ValidationError("Duplicate user identifier.");
            }

            this.users.set(user.id, Object.freeze({
                ...user,
                roles: Object.freeze([...user.roles])
            }));
        }

        this.on("change.event", event => {
            this.events.push(Object.freeze({ ...event }));
        });
    }

    user(id) {
        const user = this.users.get(id);

        if (!user || !user.active) {
            throw new AuthorizationError("Inactive or unknown user.");
        }

        return user;
    }

    emitAudit(change, action, actor, details = "") {
        this.emit("change.event", {
            eventId: randomUUID(),
            changeId: change.id,
            action,
            actor,
            details,
            timestamp: new Date().toISOString()
        });
    }

    create(input) {
        const requester = this.user(input.requesterId);

        if (!input.title?.trim()) {
            throw new ValidationError("Title is mandatory.");
        }

        if (!input.description || input.description.trim().length < 10) {
            throw new ValidationError("Description must contain 10 characters.");
        }

        if (!Object.values(ChangeType).includes(input.type)) {
            throw new ValidationError("Invalid change type.");
        }

        if (!Object.values(Risk).includes(input.risk)) {
            throw new ValidationError("Invalid risk classification.");
        }

        if (!Array.isArray(input.services) || input.services.length === 0) {
            throw new ValidationError("Affected services are required.");
        }

        if (!input.plan?.trim()) {
            throw new ValidationError("Implementation plan is mandatory.");
        }

        if (
            POLICIES[input.risk].rollback &&
            !input.rollbackPlan?.trim()
        ) {
            throw new ValidationError("Rollback plan is mandatory.");
        }

        const change = {
            id: randomUUID(),
            title: input.title.trim(),
            description: input.description.trim(),
            type: input.type,
            risk: input.risk,
            requesterId: requester.id,
            services: [...new Set(input.services)],
            plan: input.plan,
            rollbackPlan: input.rollbackPlan || "",
            testingCompleted: Boolean(input.testingCompleted),
            maintenanceWindow: input.maintenanceWindow || null,
            status: Status.DRAFT,
            approvals: new Map(),
            checks: new Map(),
            history: []
        };

        if (change.services.some(s => !s.trim())) {
            throw new ValidationError("Invalid service name.");
        }

        this.repository.save(change);
        this.emitAudit(change, "CREATED", requester.id);
        return change.id;
    }

    transition(change, expected, target, actor) {
        if (change.status !== expected) {
            throw new StateError(
                `Expected ${expected}; received ${change.status}.`
            );
        }

        change.status = target;
        this.emitAudit(change, "STATE_CHANGED", actor, target);
    }

    submit(id, actorId) {
        const change = this.repository.get(id);
        const actor = this.user(actorId);

        if (actor.id !== change.requesterId) {
            throw new AuthorizationError("Only requester can submit.");
        }

        this.transition(change, Status.DRAFT, Status.SUBMITTED, actorId);
    }

    beginReview(id, actorId) {
        const change = this.repository.get(id);
        const actor = this.user(actorId);

        if (!actor.roles.includes("CHANGE_MANAGER")) {
            throw new AuthorizationError("Change manager required.");
        }

        this.transition(
            change,
            Status.SUBMITTED,
            Status.REVIEW,
            actorId
        );
    }

    async runCheck(id, actorId, name, operation) {
        const change = this.repository.get(id);
        this.user(actorId);

        if (change.status !== Status.REVIEW) {
            throw new StateError("Checks require review state.");
        }

        if (!name.trim() || typeof operation !== "function") {
            throw new ValidationError("Invalid check definition.");
        }

        // Asynchronous checks can represent security scans,
        // backup verification, and integration tests.
        let passed = false;
        let error = null;

        try {
            passed = Boolean(await operation());
        } catch (exception) {
            error = exception.message;
        }

        change.checks.set(name, {
            passed,
            error,
            completedAt: new Date().toISOString()
        });

        this.emitAudit(
            change,
            "CHECK_EXECUTED",
            actorId,
            `${name}: ${passed ? "PASSED" : "FAILED"}`
        );

        return passed;
    }

    decide(id, approverId, decision, comment) {
        const change = this.repository.get(id);
        const approver = this.user(approverId);

        if (change.status !== Status.REVIEW) {
            throw new StateError("Change is not under review.");
        }

        if (approverId === change.requesterId) {
            throw new AuthorizationError("Self-approval is prohibited.");
        }

        if (!Object.values(Decision).includes(decision)) {
            throw new ValidationError("Unknown decision.");
        }

        if (!comment?.trim()) {
            throw new ValidationError("Decision rationale is required.");
        }

        if (change.approvals.has(approverId)) {
            throw new ValidationError("Duplicate approval decision.");
        }

        const policy = POLICIES[change.risk];

        if (!approver.roles.some(role => policy.roles.includes(role))) {
            throw new AuthorizationError("Approver is not eligible.");
        }

        const record = Object.freeze({
            approverId,
            decision,
            comment: comment.trim(),
            roles: [...approver.roles],
            timestamp: new Date().toISOString()
        });

        change.approvals.set(approverId, record);

        this.emitAudit(change, "DECISION_RECORDED", approverId, decision);

        if (decision === Decision.REJECT) {
            change.status = Status.REJECTED;
            this.emitAudit(change, "REJECTED", approverId, comment);
        }

        if (decision === Decision.REQUEST_CHANGES) {
            change.status = Status.DRAFT;
            this.emitAudit(change, "CHANGES_REQUESTED", approverId, comment);
        }
    }

    evaluate(id) {
        const change = this.repository.get(id);
        const policy = POLICIES[change.risk];
        const errors = [];

        if (change.status !== Status.REVIEW) {
            errors.push("Change must be under review.");
        }

        if (change.approvals.has(change.requesterId)) {
            errors.push("Requester cannot approve their own change.");
        }

        const approvals = [...change.approvals.values()].filter(
            a => a.decision === Decision.APPROVE
        );

        const roles = new Set(
            approvals.flatMap(a => a.roles)
        );

        if (approvals.length < policy.minimum) {
            errors.push("Approval threshold not reached.");
        }

        const missingRoles = policy.roles.filter(
            role => !roles.has(role)
        );

        if (missingRoles.length) {
            errors.push(`Missing roles: ${missingRoles.join(", ")}`);
        }

        if (policy.testing && !change.testingCompleted) {
            errors.push("Testing is incomplete.");
        }

        if (policy.rollback && !change.rollbackPlan.trim()) {
            errors.push("Rollback plan missing.");
        }

        if (!change.maintenanceWindow) {
            errors.push("Maintenance window missing.");
        }

        for (const [name, check] of change.checks) {
            if (!check.passed) errors.push(`Check failed: ${name}`);
        }

        return Object.freeze({
            eligible: errors.length === 0,
            errors
        });
    }

    authorize(id, managerId) {
        const change = this.repository.get(id);
        const manager = this.user(managerId);

        if (!manager.roles.includes("CHANGE_MANAGER")) {
            throw new AuthorizationError("Change manager required.");
        }

        const result = this.evaluate(id);

        if (!result.eligible) {
            throw new ValidationError(result.errors.join("; "));
        }

        this.transition(
            change,
            Status.REVIEW,
            Status.APPROVED,
            managerId
        );
    }

    schedule(id, managerId) {
        const manager = this.user(managerId);

        if (!manager.roles.includes("CHANGE_MANAGER")) {
            throw new AuthorizationError("Change manager required.");
        }

        const change = this.repository.get(id);

        this.transition(
            change,
            Status.APPROVED,
            Status.SCHEDULED,
            managerId
        );
    }

    deploy(id, implementerId) {
        const implementer = this.user(implementerId);

        if (!implementer.roles.includes("IMPLEMENTER")) {
            throw new AuthorizationError("Implementer role required.");
        }

        const change = this.repository.get(id);

        this.transition(
            change,
            Status.SCHEDULED,
            Status.IMPLEMENTING,
            implementerId
        );
    }

    finish(id, implementerId, success, reason = "") {
        const implementer = this.user(implementerId);

        if (!implementer.roles.includes("IMPLEMENTER")) {
            throw new AuthorizationError("Implementer role required.");
        }

        const change = this.repository.get(id);

        if (change.status !== Status.IMPLEMENTING) {
            throw new StateError("Change is not implementing.");
        }

        if (success) {
            change.status = Status.COMPLETED;
            this.emitAudit(change, "COMPLETED", implementerId);
        } else {
            if (!reason.trim()) {
                throw new ValidationError("Failure reason required.");
            }

            change.status = Status.FAILED;
            this.emitAudit(change, "FAILED", implementerId, reason);
        }
    }

    rollback(id, implementerId) {
        const change = this.repository.get(id);
        const implementer = this.user(implementerId);

        if (!implementer.roles.includes("IMPLEMENTER")) {
            throw new AuthorizationError("Implementer role required.");
        }

        if (change.status !== Status.FAILED) {
            throw new StateError("Only failed changes can be rolled back.");
        }

        if (!change.rollbackPlan.trim()) {
            throw new ValidationError("Rollback plan unavailable.");
        }

        change.status = Status.ROLLED_BACK;
        this.emitAudit(change, "ROLLED_BACK", implementerId);
    }

    report() {
        return this.repository.all().reduce((report, change) => {
            report[change.status] = (report[change.status] || 0) + 1;
            return report;
        }, {});
    }

    async exportAudit(filename) {
        if (!filename || filename.includes("..")) {
            throw new ValidationError("Unsafe export path.");
        }

        await fs.writeFile(
            filename,
            JSON.stringify(this.events, null, 2),
            { encoding: "utf8", flag: "wx", mode: 0o600 }
        );
    }
}

async function main() {
    const users = [
        { id: "U1", name: "Ananya", roles: ["REQUESTER"], active: true },
        { id: "U2", name: "Rahul", roles: ["TEAM_LEAD"], active: true },
        { id: "U3", name: "Priya", roles: ["SERVICE_OWNER"], active: true },
        { id: "U4", name: "Arjun", roles: ["SECURITY_OFFICER"], active: true },
        { id: "U5", name: "Meera", roles: ["CHANGE_MANAGER"], active: true },
        { id: "U6", name: "Dev", roles: ["IMPLEMENTER"], active: true }
    ];

    const engine = new ApprovalEngine(users);

    engine.on("change.event", event => {
        console.log(`[AUDIT] ${event.action}: ${event.changeId}`);
    });

    const id = engine.create({
        title: "Production database security upgrade",
        description: "Upgrade database encryption and access controls.",
        type: ChangeType.NORMAL,
        risk: Risk.HIGH,
        requesterId: "U1",
        services: ["customer-api", "transaction-db"],
        plan: "Apply new encryption configuration.",
        rollbackPlan: "Restore previous database configuration.",
        testingCompleted: true,
        maintenanceWindow: "2026-12-08 01:00 UTC"
    });

    engine.submit(id, "U1");
    engine.beginReview(id, "U5");

    await Promise.all([
        engine.runCheck(id, "U5", "security-test", async () => true),
        engine.runCheck(id, "U5", "backup-test", async () => true),
        engine.runCheck(id, "U5", "integration-test", async () => true)
    ]);

    engine.decide(
        id, "U3", Decision.APPROVE,
        "Service owner validated impact."
    );

    engine.decide(
        id, "U4", Decision.APPROVE,
        "Security assessment passed."
    );

    const result = engine.evaluate(id);
    console.log("Eligibility:", result);

    if (!result.eligible) {
        throw new ValidationError(result.errors.join("; "));
    }

    engine.authorize(id, "U5");
    engine.schedule(id, "U5");
    engine.deploy(id, "U6");
    engine.finish(id, "U6", true);

    console.log("Report:", engine.report());

    if (engine.repository.get(id).status !== Status.COMPLETED) {
        throw new Error("Workflow did not complete.");
    }
}

main().catch(error => {
    console.error("Workflow failure:", error.message);
    process.exitCode = 1;
});
