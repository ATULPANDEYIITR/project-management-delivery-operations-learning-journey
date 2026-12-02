"use strict";

/*
 * Event-driven Project Change Management Engine.
 * Runtime: Node.js 18+
 * Dependencies: Node.js standard library.
 */

const { EventEmitter } = require("node:events");
const { randomUUID } = require("node:crypto");
const fs = require("node:fs/promises");

const ChangeType = Object.freeze({
    SCOPE: "SCOPE",
    COST: "COST",
    SCHEDULE: "SCHEDULE",
    TECHNICAL: "TECHNICAL",
    SECURITY: "SECURITY",
    QUALITY: "QUALITY",
    RESOURCE: "RESOURCE"
});

const Priority = Object.freeze({
    LOW: "LOW",
    MEDIUM: "MEDIUM",
    HIGH: "HIGH",
    CRITICAL: "CRITICAL"
});

const Status = Object.freeze({
    SUBMITTED: "SUBMITTED",
    ASSESSED: "ASSESSED",
    UNDER_REVIEW: "UNDER_REVIEW",
    APPROVED: "APPROVED",
    REJECTED: "REJECTED",
    SCHEDULED: "SCHEDULED",
    IMPLEMENTING: "IMPLEMENTING",
    IMPLEMENTED: "IMPLEMENTED",
    VERIFIED: "VERIFIED",
    CLOSED: "CLOSED",
    ROLLED_BACK: "ROLLED_BACK"
});

const transitions = {
    SUBMITTED: ["ASSESSED"],
    ASSESSED: ["UNDER_REVIEW"],
    UNDER_REVIEW: ["APPROVED", "REJECTED", "SUBMITTED"],
    APPROVED: ["SCHEDULED", "ROLLED_BACK"],
    REJECTED: [],
    SCHEDULED: ["IMPLEMENTING", "ROLLED_BACK"],
    IMPLEMENTING: ["IMPLEMENTED", "ROLLED_BACK"],
    IMPLEMENTED: ["VERIFIED", "ROLLED_BACK"],
    VERIFIED: ["CLOSED", "ROLLED_BACK"],
    CLOSED: [],
    ROLLED_BACK: []
};

class ChangeError extends Error {}
class ValidationError extends ChangeError {}
class AuthorizationError extends ChangeError {}
class StateError extends ChangeError {}

function requireText(value, field) {
    if (typeof value !== "string" || !value.trim()) {
        throw new ValidationError(`${field} is required.`);
    }

    return value.trim();
}

function requireNonNegativeNumber(value, field) {
    if (!Number.isFinite(value) || value < 0) {
        throw new ValidationError(`${field} must be non-negative.`);
    }

    return value;
}

function deepFreeze(object) {
    if (object && typeof object === "object" && !Object.isFrozen(object)) {
        Object.freeze(object);

        for (const value of Object.values(object)) {
            deepFreeze(value);
        }
    }

    return object;
}

class ChangeRequest {
    constructor({
        title,
        description,
        type,
        priority,
        requester,
        baselineCost,
        baselineDays
    }) {
        this.id = randomUUID();
        this.title = requireText(title, "Title");
        this.description = requireText(description, "Description");

        if (!Object.values(ChangeType).includes(type)) {
            throw new ValidationError("Unknown change type.");
        }

        if (!Object.values(Priority).includes(priority)) {
            throw new ValidationError("Unknown priority.");
        }

        this.type = type;
        this.priority = priority;
        this.requester = requireText(requester, "Requester");
        this.baselineCost = requireNonNegativeNumber(
            baselineCost, "Baseline cost"
        );

        this.baselineDays = requireNonNegativeNumber(
            baselineDays, "Baseline duration"
        );

        this.status = Status.SUBMITTED;
        this.assessment = null;
        this.reviews = new Map();
        this.implementation = null;
        this.verification = null;
        this.audit = [];

        this.record("SUBMITTED", requester);
    }

    record(event, actor, details = {}) {
        this.audit.push({
            event,
            actor,
            details,
            timestamp: new Date().toISOString()
        });
    }

    transition(next, actor, details = {}) {
        if (!transitions[this.status].includes(next)) {
            throw new StateError(
                `Transition ${this.status} -> ${next} is invalid.`
            );
        }

        const previous = this.status;
        this.status = next;

        this.record("STATE_CHANGED", actor, {
            previous,
            next,
            ...details
        });
    }
}

class PolicyEngine {
    constructor({
        minimumApprovals = 2,
        financialThreshold = 10000,
        highRiskThreshold = 8
    } = {}) {
        if (
            !Number.isInteger(minimumApprovals) ||
            minimumApprovals < 1
        ) {
            throw new ValidationError("Minimum approvals must be positive.");
        }

        requireNonNegativeNumber(
            financialThreshold,
            "Financial threshold"
        );

        this.minimumApprovals = minimumApprovals;
        this.financialThreshold = financialThreshold;
        this.highRiskThreshold = highRiskThreshold;
    }

    evaluate(request) {
        if (!request.assessment) {
            throw new ValidationError("Impact assessment is missing.");
        }

        let required = this.minimumApprovals;

        if (
            request.assessment.costIncrease >
            this.financialThreshold
        ) {
            required++;
        }

        if (
            request.assessment.riskScore >=
            this.highRiskThreshold
        ) {
            required++;
        }

        if (request.type === ChangeType.SECURITY) {
            required++;
        }

        const approved = [...request.reviews.values()].filter(
            review => review.decision === "APPROVE"
        ).length;

        return Object.freeze({
            required,
            approved,
            remaining: Math.max(0, required - approved),
            eligible: approved >= required
        });
    }
}

class ChangeManagementEngine extends EventEmitter {
    constructor(policy = new PolicyEngine()) {
        super();

        this.policy = policy;
        this.users = new Map();
        this.requests = new Map();
    }

    registerUser(user) {
        const id = requireText(user.id, "User ID");

        if (this.users.has(id)) {
            throw new ValidationError("User already exists.");
        }

        if (!Array.isArray(user.roles)) {
            throw new ValidationError("Roles must be an array.");
        }

        this.users.set(id, deepFreeze({
            id,
            name: requireText(user.name, "User name"),
            roles: [...new Set(user.roles)]
        }));
    }

    requireRole(userId, role) {
        const user = this.users.get(userId);

        if (!user || !user.roles.includes(role)) {
            throw new AuthorizationError(
                `User ${userId} lacks role ${role}.`
            );
        }

        return user;
    }

    getRequest(id) {
        const request = this.requests.get(id);

        if (!request) {
            throw new ValidationError("Unknown change request.");
        }

        return request;
    }

    emitChange(request, event) {
        // Listeners receive a detached snapshot, not mutable domain state.
        this.emit("change", deepFreeze({
            requestId: request.id,
            event,
            status: request.status,
            timestamp: new Date().toISOString()
        }));
    }

    submit(userId, data) {
        this.requireRole(userId, "REQUESTER");

        const request = new ChangeRequest({
            ...data,
            requester: userId
        });

        this.requests.set(request.id, request);
        this.emitChange(request, "SUBMITTED");

        return request.id;
    }

    assess(userId, id, data) {
        this.requireRole(userId, "ASSESSOR");

        const request = this.getRequest(id);

        if (request.status !== Status.SUBMITTED) {
            throw new StateError("Request is not awaiting assessment.");
        }

        const costIncrease = requireNonNegativeNumber(
            data.costIncrease, "Cost increase"
        );

        const delayDays = requireNonNegativeNumber(
            data.delayDays, "Schedule delay"
        );

        if (
            !Number.isInteger(data.riskScore) ||
            data.riskScore < 1 ||
            data.riskScore > 10
        ) {
            throw new ValidationError("Risk score must be 1-10.");
        }

        if (
            !Array.isArray(data.affectedTeams) ||
            data.affectedTeams.length === 0
        ) {
            throw new ValidationError("Affected teams are required.");
        }

        request.assessment = deepFreeze({
            costIncrease,
            delayDays,
            riskScore: data.riskScore,
            affectedTeams: [...new Set(data.affectedTeams.map(
                team => requireText(team, "Team name")
            ))],
            technicalImpact: requireText(
                data.technicalImpact, "Technical impact"
            ),
            mitigation: requireText(data.mitigation, "Mitigation")
        });

        request.transition(Status.ASSESSED, userId);
        request.transition(Status.UNDER_REVIEW, userId);

        this.emitChange(request, "ASSESSED");
    }

    review(userId, id, decision, comments) {
        this.requireRole(userId, "REVIEWER");

        const request = this.getRequest(id);

        if (request.status !== Status.UNDER_REVIEW) {
            throw new StateError("Request is not under review.");
        }

        if (request.requester === userId) {
            throw new AuthorizationError(
                "Self-approval is prohibited."
            );
        }

        if (!["APPROVE", "REJECT", "REQUEST_CHANGES"].includes(decision)) {
            throw new ValidationError("Invalid review decision.");
        }

        if (request.reviews.has(userId)) {
            throw new ValidationError("Duplicate reviewer decision.");
        }

        const review = deepFreeze({
            reviewer: userId,
            decision,
            comments: requireText(comments, "Review comments"),
            timestamp: new Date().toISOString()
        });

        request.reviews.set(userId, review);

        request.record("REVIEW_RECORDED", userId, {
            decision,
            comments: review.comments
        });

        if (decision === "REJECT") {
            request.transition(Status.REJECTED, userId);
        } else if (decision === "REQUEST_CHANGES") {
            request.transition(Status.SUBMITTED, userId);
        } else {
            const result = this.policy.evaluate(request);

            if (result.eligible) {
                request.transition(Status.APPROVED, userId, result);
            }
        }

        this.emitChange(request, "REVIEW_RECORDED");

        return this.policy.evaluate(request);
    }

    schedule(userId, id) {
        this.requireRole(userId, "PROJECT_MANAGER");

        const request = this.getRequest(id);

        request.transition(Status.SCHEDULED, userId);
        this.emitChange(request, "SCHEDULED");
    }

    async implement(userId, id, implementationTask) {
        this.requireRole(userId, "ENGINEER");

        const request = this.getRequest(id);

        request.transition(Status.IMPLEMENTING, userId);
        this.emitChange(request, "IMPLEMENTING");

        try {
            if (typeof implementationTask !== "function") {
                throw new ValidationError(
                    "Implementation task must be a function."
                );
            }

            // The external operation is awaited before recording completion.
            const result = await implementationTask(
                Object.freeze({
                    id: request.id,
                    title: request.title,
                    type: request.type
                })
            );

            request.implementation = requireText(
                result, "Implementation result"
            );

            request.transition(Status.IMPLEMENTED, userId);
            this.emitChange(request, "IMPLEMENTED");

        } catch (error) {
            request.record("IMPLEMENTATION_FAILURE", userId, {
                message: error.message
            });

            throw error;
        }
    }

    verify(userId, id, passed, evidence) {
        this.requireRole(userId, "VERIFIER");

        const request = this.getRequest(id);

        if (userId === request.requester) {
            throw new AuthorizationError(
                "Independent verification is required."
            );
        }

        if (request.status !== Status.IMPLEMENTED) {
            throw new StateError("Change has not been implemented.");
        }

        request.verification = deepFreeze({
            passed: Boolean(passed),
            evidence: requireText(evidence, "Verification evidence")
        });

        if (passed) {
            request.transition(Status.VERIFIED, userId);
        } else {
            this.rollback(
                userId,
                id,
                "Post-implementation verification failed."
            );
        }

        this.emitChange(request, "VERIFICATION_COMPLETED");
    }

    close(userId, id) {
        this.requireRole(userId, "PROJECT_MANAGER");

        const request = this.getRequest(id);
        request.transition(Status.CLOSED, userId);

        this.emitChange(request, "CLOSED");
    }

    rollback(userId, id, reason) {
        this.requireRole(userId, "ROLLBACK_OPERATOR");

        const request = this.getRequest(id);

        request.transition(Status.ROLLED_BACK, userId, {
            reason: requireText(reason, "Rollback reason")
        });

        this.emitChange(request, "ROLLED_BACK");
    }

    report() {
        const distribution = Object.fromEntries(
            Object.values(Status).map(status => [status, 0])
        );

        let estimatedCost = 0;

        for (const request of this.requests.values()) {
            distribution[request.status]++;

            estimatedCost += request.assessment?.costIncrease ?? 0;
        }

        return {
            totalRequests: this.requests.size,
            distribution,
            estimatedAdditionalCost: estimatedCost
        };
    }

    async exportAudit(filename) {
        const records = [...this.requests.values()].map(request => ({
            id: request.id,
            title: request.title,
            type: request.type,
            priority: request.priority,
            status: request.status,
            assessment: request.assessment,
            reviews: [...request.reviews.values()],
            implementation: request.implementation,
            verification: request.verification,
            history: request.audit
        }));

        // Exclusive file creation prevents accidental overwrite.
        await fs.writeFile(
            filename,
            JSON.stringify(records, null, 2),
            { encoding: "utf8", flag: "wx", mode: 0o600 }
        );
    }
}

async function main() {
    const engine = new ChangeManagementEngine(
        new PolicyEngine({
            minimumApprovals: 2,
            financialThreshold: 10000,
            highRiskThreshold: 8
        })
    );

    engine.on("change", event => {
        console.log("EVENT:", event.event, event.status);
    });

    const accounts = [
        { id: "P001", name: "Project Owner", roles: ["REQUESTER"] },
        { id: "A001", name: "Technical Assessor", roles: ["ASSESSOR", "VERIFIER"] },
        { id: "R001", name: "Finance Reviewer", roles: ["REVIEWER", "PROJECT_MANAGER"] },
        { id: "R002", name: "Security Reviewer", roles: ["REVIEWER"] },
        { id: "E001", name: "Implementation Engineer", roles: ["ENGINEER"] },
        { id: "O001", name: "Rollback Operator", roles: ["ROLLBACK_OPERATOR"] }
    ];

    for (const account of accounts) {
        engine.registerUser(account);
    }

    const id = engine.submit("P001", {
        title: "Enterprise network infrastructure upgrade",
        description: "Upgrade network infrastructure for resilience.",
        type: ChangeType.TECHNICAL,
        priority: Priority.HIGH,
        baselineCost: 75000,
        baselineDays: 30
    });

    engine.assess("A001", id, {
        costIncrease: 15000,
        delayDays: 4,
        riskScore: 6,
        affectedTeams: ["Infrastructure", "Security", "Operations"],
        technicalImpact: "Temporary service interruption.",
        mitigation: "Staged deployment and backup configuration."
    });

    engine.review(
        "R001", id, "APPROVE",
        "Budget allocation approved."
    );

    engine.review(
        "R002", id, "APPROVE",
        "Security assessment accepted."
    );

    engine.schedule("R001", id);

    await engine.implement("E001", id, async change => {
        await new Promise(resolve => setImmediate(resolve));

        return `Successfully implemented ${change.title}`;
    });

    engine.verify(
        "A001",
        id,
        true,
        "Integration and network resilience tests passed."
    );

    engine.close("R001", id);

    console.log("\nPROJECT REPORT");
    console.log(JSON.stringify(engine.report(), null, 2));

    const exportPath = "change_management_events.json";

    try {
        await engine.exportAudit(exportPath);
        console.log("Audit exported:", exportPath);
    } catch (error) {
        if (error.code === "EEXIST") {
            console.error("Audit export refused: file already exists.");
        } else {
            throw error;
        }
    }
}

main().catch(error => {
    console.error("CHANGE MANAGEMENT ERROR:", error.message);
    process.exitCode = 1;
});
