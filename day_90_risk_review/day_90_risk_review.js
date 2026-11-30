"use strict";

/*
 * Risk Review and Risk Management Engine
 *
 * Event-driven risk register with:
 * - Risk identification and classification
 * - Inherent and residual exposure
 * - Control effectiveness
 * - Independent review decisions
 * - Treatment workflows
 * - Approval and escalation
 * - Audit events
 * - Asynchronous review processing
 */

const { EventEmitter } = require("node:events");
const fs = require("node:fs/promises");
const crypto = require("node:crypto");

const RiskCategory = Object.freeze({
    OPERATIONAL: "operational",
    FINANCIAL: "financial",
    CYBERSECURITY: "cybersecurity",
    COMPLIANCE: "compliance",
    STRATEGIC: "strategic",
    REPUTATIONAL: "reputational",
    TECHNOLOGICAL: "technological"
});

const RiskStatus = Object.freeze({
    IDENTIFIED: "identified",
    ASSESSED: "assessed",
    UNDER_REVIEW: "under_review",
    TREATMENT_PLANNED: "treatment_planned",
    MITIGATING: "mitigating",
    ACCEPTED: "accepted",
    CLOSED: "closed",
    ESCALATED: "escalated"
});

const Treatment = Object.freeze({
    AVOID: "avoid",
    MITIGATE: "mitigate",
    TRANSFER: "transfer",
    ACCEPT: "accept"
});

const Decision = Object.freeze({
    APPROVE: "approve",
    REASSESS: "reassess",
    ESCALATE: "escalate",
    REJECT: "reject"
});

class RiskError extends Error {}
class ValidationError extends RiskError {}
class TransitionError extends RiskError {}
class AuthorizationError extends RiskError {}

function identifier() {
    return crypto.randomUUID();
}

function requireText(value, field) {
    if (typeof value !== "string" || !value.trim()) {
        throw new ValidationError(`${field} is required.`);
    }
}

function validateScore(value, field) {
    if (!Number.isInteger(value) || value < 1 || value > 5) {
        throw new ValidationError(
            `${field} must be an integer between 1 and 5.`
        );
    }
}

class RiskPolicy {
    constructor({
        lowMax = 4,
        mediumMax = 9,
        highMax = 16,
        criticalMax = 25,
        maximumAcceptableScore = 9
    } = {}) {
        if (
            !Number.isInteger(lowMax) ||
            !Number.isInteger(mediumMax) ||
            !Number.isInteger(highMax) ||
            !Number.isInteger(criticalMax) ||
            !(1 <= lowMax && lowMax < mediumMax &&
              mediumMax < highMax && highMax < criticalMax &&
              criticalMax === 25)
        ) {
            throw new ValidationError("Invalid risk policy thresholds.");
        }

        if (
            !Number.isInteger(maximumAcceptableScore) ||
            maximumAcceptableScore < 1 ||
            maximumAcceptableScore > 25
        ) {
            throw new ValidationError(
                "Invalid acceptable-risk threshold."
            );
        }

        this.lowMax = lowMax;
        this.mediumMax = mediumMax;
        this.highMax = highMax;
        this.criticalMax = criticalMax;
        this.maximumAcceptableScore = maximumAcceptableScore;

        Object.freeze(this);
    }

    classify(score) {
        if (!Number.isInteger(score) || score < 1 || score > 25) {
            throw new ValidationError("Risk score must be between 1 and 25.");
        }

        if (score <= this.lowMax) return "LOW";
        if (score <= this.mediumMax) return "MEDIUM";
        if (score <= this.highMax) return "HIGH";
        return "CRITICAL";
    }
}

class Risk {
    constructor({
        title,
        description,
        category,
        likelihood,
        impact,
        owner
    }) {
        requireText(title, "Title");
        requireText(description, "Description");
        requireText(owner, "Owner");

        if (!Object.values(RiskCategory).includes(category)) {
            throw new ValidationError("Invalid risk category.");
        }

        validateScore(likelihood, "Likelihood");
        validateScore(impact, "Impact");

        this.id = identifier();
        this.title = title.trim();
        this.description = description.trim();
        this.category = category;
        this.likelihood = likelihood;
        this.impact = impact;
        this.owner = owner.trim();

        this.inherentScore = likelihood * impact;
        this.residualScore = this.inherentScore;

        this.status = RiskStatus.IDENTIFIED;
        this.controls = new Map();
        this.treatment = null;
        this.mitigationPlan = null;
        this.dueDate = null;
        this.createdAt = new Date();
        this.updatedAt = new Date();
        this.version = 1;
    }
}

class RiskReviewEngine extends EventEmitter {
    constructor(policy = new RiskPolicy()) {
        super();

        this.policy = policy;
        this.risks = new Map();
        this.reviews = [];
        this.auditLog = [];
        this.pendingReviews = new Map();
    }

    audit(risk, actor, action, details = {}) {
        requireText(actor, "Actor");

        const event = Object.freeze({
            id: identifier(),
            riskId: risk.id,
            actor,
            action,
            details: structuredClone(details),
            timestamp: new Date().toISOString(),
            version: risk.version
        });

        this.auditLog.push(event);
        this.emit("audit", event);
    }

    getRisk(id) {
        const risk = this.risks.get(id);

        if (!risk) {
            throw new ValidationError(`Risk ${id} does not exist.`);
        }

        return risk;
    }

    mutate(risk, actor, action, details, callback) {
        const previous = {
            status: risk.status,
            treatment: risk.treatment,
            mitigationPlan: risk.mitigationPlan,
            dueDate: risk.dueDate,
            residualScore: risk.residualScore,
            updatedAt: risk.updatedAt,
            version: risk.version,
            controls: new Map(risk.controls)
        };

        try {
            callback();

            risk.updatedAt = new Date();
            risk.version += 1;

            this.audit(risk, actor, action, details);
            this.emit("riskChanged", {
                riskId: risk.id,
                status: risk.status,
                version: risk.version
            });
        } catch (error) {
            Object.assign(risk, {
                ...previous,
                controls: previous.controls
            });

            throw error;
        }
    }

    registerRisk(input, actor) {
        requireText(actor, "Actor");

        const risk = new Risk(input);

        this.risks.set(risk.id, risk);

        risk.status = RiskStatus.ASSESSED;
        this.audit(
            risk,
            actor,
            "RISK_REGISTERED",
            { inherentScore: risk.inherentScore }
        );

        this.emit("riskRegistered", risk.id);

        return risk;
    }

    calculateResidual(risk) {
        let exposure = risk.inherentScore;

        for (const control of risk.controls.values()) {
            if (
                control.implemented &&
                control.evidenceReference
            ) {
                exposure *= 1 - control.effectiveness;
            }
        }

        return Math.max(1, Math.round(exposure));
    }

    addControl(riskId, input, actor) {
        const risk = this.getRisk(riskId);

        requireText(input.id, "Control ID");
        requireText(input.description, "Control description");
        requireText(input.evidenceReference, "Evidence reference");

        if (
            typeof input.effectiveness !== "number" ||
            !Number.isFinite(input.effectiveness) ||
            input.effectiveness < 0 ||
            input.effectiveness > 1
        ) {
            throw new ValidationError("Invalid control effectiveness.");
        }

        if (typeof input.implemented !== "boolean") {
            throw new ValidationError("Implementation status is required.");
        }

        if (
            risk.controls.has(input.id) ||
            [RiskStatus.CLOSED, RiskStatus.ACCEPTED].includes(risk.status)
        ) {
            throw new TransitionError(
                "Duplicate control or finalized risk."
            );
        }

        const control = Object.freeze({
            ...input,
            id: input.id.trim()
        });

        this.mutate(
            risk,
            actor,
            "CONTROL_ADDED",
            { controlId: control.id },
            () => {
                risk.controls.set(control.id, control);
                risk.residualScore = this.calculateResidual(risk);
            }
        );
    }

    assessment(riskId) {
        const risk = this.getRisk(riskId);

        return Object.freeze({
            riskId,
            inherentScore: risk.inherentScore,
            inherentLevel: this.policy.classify(risk.inherentScore),
            residualScore: risk.residualScore,
            residualLevel: this.policy.classify(risk.residualScore),
            controls: risk.controls.size,
            status: risk.status,
            version: risk.version
        });
    }

    assignTreatment(riskId, treatment, plan, dueDate, actor) {
        const risk = this.getRisk(riskId);

        if (!Object.values(Treatment).includes(treatment)) {
            throw new ValidationError("Invalid treatment strategy.");
        }

        requireText(plan, "Mitigation plan");

        if ([RiskStatus.CLOSED, RiskStatus.ACCEPTED].includes(risk.status)) {
            throw new TransitionError("Risk is finalized.");
        }

        if (dueDate !== null) {
            if (!(dueDate instanceof Date) || Number.isNaN(dueDate.getTime())) {
                throw new ValidationError("Invalid due date.");
            }

            if (dueDate <= new Date()) {
                throw new ValidationError("Due date must be in the future.");
            }
        }

        if (
            treatment === Treatment.ACCEPT &&
            risk.residualScore > this.policy.maximumAcceptableScore
        ) {
            throw new ValidationError(
                "Residual exposure exceeds acceptance threshold."
            );
        }

        this.mutate(
            risk,
            actor,
            "TREATMENT_ASSIGNED",
            { treatment, plan },
            () => {
                risk.treatment = treatment;
                risk.mitigationPlan = plan.trim();
                risk.dueDate = dueDate;
                risk.status = RiskStatus.TREATMENT_PLANNED;
            }
        );
    }

    startReview(riskId, actor) {
        const risk = this.getRisk(riskId);

        const permitted = [
            RiskStatus.ASSESSED,
            RiskStatus.TREATMENT_PLANNED,
            RiskStatus.MITIGATING,
            RiskStatus.ESCALATED
        ];

        if (!permitted.includes(risk.status)) {
            throw new TransitionError("Review cannot start in this state.");
        }

        this.mutate(
            risk,
            actor,
            "REVIEW_STARTED",
            {},
            () => {
                risk.status = RiskStatus.UNDER_REVIEW;
            }
        );
    }

    async submitReview(riskId, reviewer, decision, comments) {
        const risk = this.getRisk(riskId);

        requireText(reviewer, "Reviewer");
        requireText(comments, "Review comments");

        if (reviewer === risk.owner) {
            throw new AuthorizationError(
                "Risk owner cannot independently review the same risk."
            );
        }

        if (!Object.values(Decision).includes(decision)) {
            throw new ValidationError("Invalid review decision.");
        }

        if (risk.status !== RiskStatus.UNDER_REVIEW) {
            throw new TransitionError("Risk is not under review.");
        }

        if (this.pendingReviews.has(riskId)) {
            throw new TransitionError("Another review is being processed.");
        }

        const operation = (async () => {
            await new Promise(resolve => setImmediate(resolve));

            const review = Object.freeze({
                id: identifier(),
                riskId,
                reviewer,
                decision,
                comments,
                timestamp: new Date().toISOString(),
                reviewedVersion: risk.version
            });

            this.reviews.push(review);

            this.mutate(
                risk,
                reviewer,
                "REVIEW_DECISION",
                { decision, reviewId: review.id },
                () => {
                    switch (decision) {
                        case Decision.APPROVE:
                            if (
                                risk.residualScore >
                                this.policy.maximumAcceptableScore
                            ) {
                                risk.status = RiskStatus.ESCALATED;
                            } else if (risk.treatment === Treatment.ACCEPT) {
                                risk.status = RiskStatus.ACCEPTED;
                            } else if (risk.treatment !== null) {
                                risk.status = RiskStatus.TREATMENT_PLANNED;
                            } else {
                                risk.status = RiskStatus.ASSESSED;
                            }
                            break;

                        case Decision.REASSESS:
                        case Decision.REJECT:
                            risk.status = RiskStatus.ASSESSED;
                            break;

                        case Decision.ESCALATE:
                            risk.status = RiskStatus.ESCALATED;
                            break;
                    }
                }
            );

            this.emit("reviewCompleted", review);

            return review;
        })();

        this.pendingReviews.set(riskId, operation);

        try {
            return await operation;
        } finally {
            this.pendingReviews.delete(riskId);
        }
    }

    startMitigation(riskId, actor) {
        const risk = this.getRisk(riskId);

        if (
            risk.status !== RiskStatus.TREATMENT_PLANNED ||
            risk.treatment !== Treatment.MITIGATE
        ) {
            throw new TransitionError("Mitigation is not authorized.");
        }

        this.mutate(
            risk,
            actor,
            "MITIGATION_STARTED",
            {},
            () => {
                risk.status = RiskStatus.MITIGATING;
            }
        );
    }

    closeRisk(riskId, evidence, actor) {
        const risk = this.getRisk(riskId);

        requireText(evidence, "Closure evidence");

        if (
            ![RiskStatus.ACCEPTED, RiskStatus.MITIGATING].includes(risk.status)
        ) {
            throw new TransitionError("Risk is not ready for closure.");
        }

        if (
            risk.status === RiskStatus.MITIGATING &&
            risk.residualScore > this.policy.maximumAcceptableScore
        ) {
            throw new ValidationError(
                "Residual exposure remains above the closure threshold."
            );
        }

        this.mutate(
            risk,
            actor,
            "RISK_CLOSED",
            { evidence },
            () => {
                risk.status = RiskStatus.CLOSED;
            }
        );
    }

    dashboard() {
        const levels = {
            LOW: 0,
            MEDIUM: 0,
            HIGH: 0,
            CRITICAL: 0
        };

        let overdue = 0;
        const now = new Date();

        for (const risk of this.risks.values()) {
            levels[this.policy.classify(risk.residualScore)]++;

            if (
                risk.dueDate &&
                risk.dueDate < now &&
                ![RiskStatus.CLOSED, RiskStatus.ACCEPTED].includes(risk.status)
            ) {
                overdue++;
            }
        }

        return {
            totalRisks: this.risks.size,
            riskLevels: levels,
            overdue,
            escalated: [...this.risks.values()].filter(
                r => r.status === RiskStatus.ESCALATED
            ).length,
            underReview: [...this.risks.values()].filter(
                r => r.status === RiskStatus.UNDER_REVIEW
            ).length
        };
    }

    async exportReport(filePath) {
        const report = {
            generatedAt: new Date().toISOString(),
            dashboard: this.dashboard(),
            risks: [...this.risks.values()].map(risk => ({
                ...risk,
                controls: [...risk.controls.values()]
            })),
            reviews: this.reviews,
            auditLog: this.auditLog
        };

        await fs.writeFile(
            filePath,
            JSON.stringify(report, null, 2),
            { encoding: "utf8", flag: "w" }
        );
    }
}

async function main() {
    const engine = new RiskReviewEngine();

    engine.on("riskRegistered", id => {
        console.log("Risk registered:", id);
    });

    engine.on("reviewCompleted", review => {
        console.log("Review completed:", review.decision);
    });

    engine.on("audit", event => {
        console.log("AUDIT:", event.action, event.actor);
    });

    const risk = engine.registerRisk({
        title: "Critical infrastructure credential compromise",
        description:
            "Unauthorized credentials may compromise critical systems.",
        category: RiskCategory.CYBERSECURITY,
        likelihood: 4,
        impact: 5,
        owner: "Security Manager"
    }, "Risk Officer");

    engine.addControl(risk.id, {
        id: "CTRL-101",
        description: "Multi-factor authentication",
        effectiveness: 0.60,
        implemented: true,
        evidenceReference: "MFA-AUDIT-2026"
    }, "Security Manager");

    engine.addControl(risk.id, {
        id: "CTRL-102",
        description: "Privileged access monitoring",
        effectiveness: 0.50,
        implemented: true,
        evidenceReference: "PAM-AUDIT-2026"
    }, "Security Manager");

    console.log("\nASSESSMENT");
    console.log(engine.assessment(risk.id));

    engine.assignTreatment(
        risk.id,
        Treatment.MITIGATE,
        "Implement privileged access certification and monitoring.",
        new Date(Date.now() + 30 * 86400000),
        "Risk Manager"
    );

    engine.startReview(risk.id, "Risk Manager");

    await engine.submitReview(
        risk.id,
        "Independent Auditor",
        Decision.APPROVE,
        "Controls and residual exposure reviewed."
    );

    console.log("\nDASHBOARD");
    console.log(engine.dashboard());

    await engine.exportReport("risk_review_report.json");

    console.log("\nReport exported successfully.");
}

main().catch(error => {
    console.error("Risk management failure:", error.message);
    process.exitCode = 1;
});
