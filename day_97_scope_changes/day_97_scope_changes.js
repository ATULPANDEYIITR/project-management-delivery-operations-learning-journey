"use strict";

/**
 * Scope Change Management
 *
 * Event-driven project scope governance using Node.js.
 * Includes change requests, impact analysis, approval policies,
 * baseline versioning, implementation, and audit events.
 *
 * Runtime: Node.js 18+
 * Dependencies: None
 */

const fs = require("node:fs/promises");
const crypto = require("node:crypto");
const EventEmitter = require("node:events");

class ScopeError extends Error {}
class ValidationError extends ScopeError {}
class AuthorizationError extends ScopeError {}
class TransitionError extends ScopeError {}
class ConcurrencyError extends ScopeError {}

const Status = Object.freeze({
    SUBMITTED: "SUBMITTED",
    REVIEW: "UNDER_REVIEW",
    APPROVED: "APPROVED",
    REJECTED: "REJECTED",
    IMPLEMENTING: "IMPLEMENTING",
    COMPLETED: "COMPLETED",
    WITHDRAWN: "WITHDRAWN"
});

const ChangeType = Object.freeze({
    ADD: "ADDITION",
    MODIFY: "MODIFICATION",
    REMOVE: "REMOVAL"
});

const Risk = Object.freeze({
    LOW: "LOW",
    MEDIUM: "MEDIUM",
    HIGH: "HIGH",
    CRITICAL: "CRITICAL"
});

const TRANSITIONS = Object.freeze({
    [Status.SUBMITTED]: [Status.REVIEW, Status.WITHDRAWN],
    [Status.REVIEW]: [
        Status.APPROVED,
        Status.REJECTED,
        Status.WITHDRAWN
    ],
    [Status.APPROVED]: [Status.IMPLEMENTING],
    [Status.IMPLEMENTING]: [Status.COMPLETED],
    [Status.REJECTED]: [],
    [Status.COMPLETED]: [],
    [Status.WITHDRAWN]: []
});

function requireText(value, field) {
    if (typeof value !== "string" || value.trim().length === 0) {
        throw new ValidationError(`${field} must be a non-empty string.`);
    }
    return value.trim();
}

function requireNonNegative(value, field) {
    if (!Number.isFinite(value) || value < 0) {
        throw new ValidationError(`${field} must be non-negative.`);
    }
    return value;
}

function deepFreeze(value) {
    if (value && typeof value === "object" && !Object.isFrozen(value)) {
        Object.freeze(value);
        Object.values(value).forEach(deepFreeze);
    }
    return value;
}

class Baseline {
    constructor(version, items, actor) {
        this.version = version;
        this.items = new Map(
            [...items].map(([id, item]) => [id, deepFreeze({...item})])
        );
        this.actor = actor;
        this.createdAt = new Date().toISOString();
    }

    snapshot() {
        return {
            version: this.version,
            actor: this.actor,
            createdAt: this.createdAt,
            items: [...this.items.values()].map(item => ({...item}))
        };
    }
}

class ApprovalPolicy {
    constructor({
        maximumCost,
        maximumDays,
        requiredRiskApprovals = [],
        minimumApprovals = 1
    }) {
        this.maximumCost = requireNonNegative(maximumCost, "maximumCost");
        this.maximumDays = requireNonNegative(maximumDays, "maximumDays");
        this.requiredRiskApprovals = new Set(requiredRiskApprovals);
        this.minimumApprovals = minimumApprovals;

        if (!Number.isInteger(minimumApprovals) || minimumApprovals < 1) {
            throw new ValidationError("minimumApprovals must be positive.");
        }
    }

    evaluate(request) {
        const failures = [];
        const impact = request.impact;

        if (!impact) {
            return ["Impact assessment is missing."];
        }

        if (impact.cost > this.maximumCost) {
            failures.push("Cost limit exceeded.");
        }

        if (impact.days > this.maximumDays) {
            failures.push("Schedule limit exceeded.");
        }

        if (
            impact.risk === Risk.CRITICAL &&
            this.requiredRiskApprovals.size === 0
        ) {
            failures.push("Critical risk requires designated risk authorization.");
        }

        return failures;
    }
}

class ScopeManager extends EventEmitter {
    constructor(config) {
        super();

        this.project = requireText(config.project, "project");
        this.budget = requireNonNegative(config.budget, "budget");

        if (this.budget === 0) {
            throw new ValidationError("Project budget must be positive.");
        }

        const initialItems = new Map();

        for (const item of config.items) {
            const id = requireText(item.id, "item.id");

            if (initialItems.has(id)) {
                throw new ValidationError(`Duplicate scope item: ${id}`);
            }

            initialItems.set(id, {
                id,
                name: requireText(item.name, "item.name"),
                deliverable: requireText(item.deliverable, "item.deliverable"),
                criteria: item.criteria.map(value =>
                    requireText(value, "acceptance criterion")
                )
            });
        }

        if (initialItems.size === 0) {
            throw new ValidationError("Initial scope cannot be empty.");
        }

        this.roles = new Map(Object.entries(config.roles));
        this.policy = new ApprovalPolicy(config.policy);
        this.baselines = [
            new Baseline(1, initialItems, "project_sponsor")
        ];

        this.requests = new Map();
        this.audit = [];
        this.revision = 0;
        this.eventQueue = Promise.resolve();
    }

    get baseline() {
        return this.baselines[this.baselines.length - 1];
    }

    authorize(actor, allowedRoles) {
        const role = this.roles.get(actor);

        if (!role || !allowedRoles.includes(role)) {
            throw new AuthorizationError(
                `${actor} lacks permission for this operation.`
            );
        }
    }

    log(actor, event, details) {
        const record = Object.freeze({
            id: crypto.randomUUID(),
            time: new Date().toISOString(),
            actor,
            event,
            details,
            baselineVersion: this.baseline.version
        });

        this.audit.push(record);

        // Listeners receive immutable event records.
        this.emit("audit", record);
    }

    transition(request, next, actor, reason) {
        if (!TRANSITIONS[request.status].includes(next)) {
            throw new TransitionError(
                `Invalid transition ${request.status} -> ${next}`
            );
        }

        const previous = request.status;
        request.status = next;
        request.history.push({
            previous,
            next,
            actor,
            reason,
            time: new Date().toISOString()
        });

        this.log(actor, "STATE_CHANGED", {
            requestId: request.id,
            previous,
            next
        });
    }

    submit({
        title,
        description,
        type,
        actor,
        affectedItem,
        proposedItem = null
    }) {
        this.authorize(actor, [
            "PROJECT_MANAGER",
            "TECHNICAL_LEAD",
            "SPONSOR"
        ]);

        requireText(title, "title");
        requireText(description, "description");

        if (!Object.values(ChangeType).includes(type)) {
            throw new ValidationError("Invalid change type.");
        }

        requireText(affectedItem, "affectedItem");

        const exists = this.baseline.items.has(affectedItem);

        if (type === ChangeType.ADD && exists) {
            throw new ValidationError("Scope item already exists.");
        }

        if (type !== ChangeType.ADD && !exists) {
            throw new ValidationError("Scope item does not exist.");
        }

        if (type === ChangeType.REMOVE && proposedItem !== null) {
            throw new ValidationError("Removal cannot contain a proposed item.");
        }

        if (type !== ChangeType.REMOVE) {
            if (!proposedItem || proposedItem.id !== affectedItem) {
                throw new ValidationError("Proposed item ID is invalid.");
            }

            requireText(proposedItem.name, "proposedItem.name");
            requireText(proposedItem.deliverable, "proposedItem.deliverable");

            if (
                !Array.isArray(proposedItem.criteria) ||
                proposedItem.criteria.length === 0
            ) {
                throw new ValidationError("Acceptance criteria are required.");
            }
        }

        const request = {
            id: crypto.randomUUID(),
            title,
            description,
            type,
            actor,
            affectedItem,
            proposedItem: proposedItem ? {...proposedItem} : null,
            status: Status.SUBMITTED,
            impact: null,
            approvals: new Map(),
            history: [],
            createdAt: new Date().toISOString(),
            baseVersion: this.baseline.version
        };

        this.requests.set(request.id, request);
        this.log(actor, "CHANGE_SUBMITTED", {requestId: request.id});

        return request.id;
    }

    assess(requestId, actor, impact) {
        this.authorize(actor, ["PROJECT_MANAGER", "TECHNICAL_LEAD", "FINANCE_MANAGER"]);

        const request = this.getRequest(requestId);

        if (![Status.SUBMITTED, Status.REVIEW].includes(request.status)) {
            throw new TransitionError("Request cannot be assessed in its current state.");
        }

        const assessment = {
            cost: requireNonNegative(impact.cost, "impact.cost"),
            days: requireNonNegative(impact.days, "impact.days"),
            resources: requireNonNegative(impact.resources, "impact.resources"),
            risk: impact.risk,
            dependencies: impact.dependencies ?? [],
            technicalImpact: requireText(
                impact.technicalImpact,
                "technicalImpact"
            ),
            operationalImpact: requireText(
                impact.operationalImpact,
                "operationalImpact"
            )
        };

        if (!Object.values(Risk).includes(assessment.risk)) {
            throw new ValidationError("Invalid risk level.");
        }

        request.impact = assessment;

        if (request.status === Status.SUBMITTED) {
            this.transition(
                request,
                Status.REVIEW,
                actor,
                "Impact assessment completed"
            );
        }

        this.log(actor, "IMPACT_ASSESSED", {requestId});
    }

    approve(requestId, actor, decision, reason) {
        this.authorize(actor, ["SPONSOR", "FINANCE_MANAGER", "RISK_OFFICER"]);

        const request = this.getRequest(requestId);

        if (request.status !== Status.REVIEW) {
            throw new TransitionError("Request is not under review.");
        }

        requireText(reason, "decision reason");

        if (!["APPROVE", "REJECT"].includes(decision)) {
            throw new ValidationError("Invalid approval decision.");
        }

        if (request.approvals.has(actor)) {
            throw new ValidationError("Actor has already recorded a decision.");
        }

        if (decision === "REJECT") {
            request.approvals.set(actor, {decision, reason});
            this.transition(request, Status.REJECTED, actor, reason);
            return;
        }

        const failures = this.policy.evaluate(request);

        if (failures.length) {
            throw new ValidationError(failures.join(" "));
        }

        if (
            request.impact.risk === Risk.CRITICAL &&
            !this.policy.requiredRiskApprovals.has(actor)
        ) {
            throw new AuthorizationError(
                "Critical-risk change requires an authorized risk approver."
            );
        }

        request.approvals.set(actor, {decision, reason});

        const approved = [...request.approvals.values()]
            .filter(entry => entry.decision === "APPROVE").length;

        if (approved >= this.policy.minimumApprovals) {
            this.transition(
                request,
                Status.APPROVED,
                actor,
                "Approval threshold satisfied"
            );
        }

        this.log(actor, "APPROVAL_RECORDED", {requestId, decision});
    }

    async implement(requestId, actor) {
        this.authorize(actor, ["PROJECT_MANAGER", "TECHNICAL_LEAD"]);

        // Serialize baseline writes to avoid concurrent lost updates.
        const operation = this.eventQueue.then(async () => {
            const request = this.getRequest(requestId);

            if (request.status !== Status.APPROVED) {
                throw new TransitionError("Only approved changes can be implemented.");
            }

            if (request.baseVersion !== this.baseline.version) {
                throw new ConcurrencyError(
                    "Baseline changed after submission. Reassessment is required."
                );
            }

            this.transition(
                request,
                Status.IMPLEMENTING,
                actor,
                "Implementation started"
            );

            const updatedItems = new Map(this.baseline.items);

            if (request.type === ChangeType.ADD) {
                updatedItems.set(
                    request.affectedItem,
                    deepFreeze({...request.proposedItem})
                );
            } else if (request.type === ChangeType.MODIFY) {
                updatedItems.set(
                    request.affectedItem,
                    deepFreeze({...request.proposedItem})
                );
            } else {
                updatedItems.delete(request.affectedItem);
            }

            const newBaseline = new Baseline(
                this.baseline.version + 1,
                updatedItems,
                actor
            );

            this.baselines.push(newBaseline);

            this.transition(
                request,
                Status.COMPLETED,
                actor,
                "Implementation and baseline update completed"
            );

            this.log(actor, "BASELINE_CREATED", {
                requestId,
                version: newBaseline.version
            });

            return newBaseline.snapshot();
        });

        // Keep the queue usable after a failed operation.
        this.eventQueue = operation.catch(() => {});
        return operation;
    }

    getRequest(requestId) {
        const request = this.requests.get(requestId);

        if (!request) {
            throw new ValidationError("Unknown change request.");
        }

        return request;
    }

    report() {
        const counts = Object.fromEntries(
            Object.values(Status).map(status => [
                status,
                [...this.requests.values()]
                    .filter(request => request.status === status).length
            ])
        );

        return {
            project: this.project,
            baselineVersion: this.baseline.version,
            scopeItems: this.baseline.items.size,
            requests: this.requests.size,
            statusCounts: counts,
            auditEvents: this.audit.length
        };
    }

    async exportAudit(filename) {
        const data = {
            report: this.report(),
            baseline: this.baseline.snapshot(),
            audit: this.audit
        };

        await fs.writeFile(
            filename,
            JSON.stringify(data, null, 2),
            {encoding: "utf8", mode: 0o600, flag: "wx"}
        );
    }
}

async function main() {
    const manager = new ScopeManager({
        project: "Enterprise Security Platform",
        budget: 100000,
        roles: {
            pm: "PROJECT_MANAGER",
            engineer: "TECHNICAL_LEAD",
            sponsor: "SPONSOR",
            finance: "FINANCE_MANAGER",
            risk: "RISK_OFFICER"
        },
        policy: {
            maximumCost: 15000,
            maximumDays: 30,
            minimumApprovals: 1,
            requiredRiskApprovals: ["risk"]
        },
        items: [
            {
                id: "DEL-001",
                name: "Authentication",
                deliverable: "Secure authentication service",
                criteria: ["MFA", "Audit logging"]
            },
            {
                id: "DEL-002",
                name: "Reporting",
                deliverable: "Project reporting dashboard",
                criteria: ["Export", "Validated reports"]
            }
        ]
    });

    manager.on("audit", event => {
        console.log(`[EVENT] ${event.event}: ${event.actor}`);
    });

    const id = manager.submit({
        title: "Add audit analytics",
        description: "Expand the approved scope with audit analytics.",
        type: ChangeType.ADD,
        actor: "pm",
        affectedItem: "DEL-003",
        proposedItem: {
            id: "DEL-003",
            name: "Audit Analytics",
            deliverable: "Analytics dashboard",
            criteria: ["Searchable events", "Export support"]
        }
    });

    manager.assess(id, "engineer", {
        cost: 8000,
        days: 12,
        resources: 2,
        risk: Risk.MEDIUM,
        technicalImpact: "New analytics service required.",
        operationalImpact: "Additional dashboard maintenance.",
        dependencies: ["DEL-001"]
    });

    manager.approve(
        id,
        "sponsor",
        "APPROVE",
        "Within project cost and schedule limits."
    );

    await manager.implement(id, "pm");

    const request = manager.getRequest(id);

    if (request.status !== Status.COMPLETED) {
        throw new Error("Demonstration failed.");
    }

    console.log("\nFINAL REPORT");
    console.log(JSON.stringify(manager.report(), null, 2));

    try {
        manager.approve(id, "sponsor", "APPROVE", "Duplicate approval");
    } catch (error) {
        console.log(`Expected validation: ${error.message}`);
    }

    try {
        await manager.exportAudit("scope-audit.json");
        console.log("Audit exported to scope-audit.json");
    } catch (error) {
        if (error.code === "EEXIST") {
            console.log("Audit file already exists; export was not overwritten.");
        } else {
            throw error;
        }
    }
}

main().catch(error => {
    console.error("Scope management failure:", error.message);
    process.exitCode = 1;
});
