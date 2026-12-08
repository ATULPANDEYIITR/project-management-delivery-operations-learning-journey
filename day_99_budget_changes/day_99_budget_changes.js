'use strict';

/*
 * Event-driven Budget Change Management Engine.
 *
 * Runtime: Node.js 18+
 * Dependencies: Node.js standard library only.
 *
 * Focus:
 * - Event-driven budget processing
 * - Immutable audit events
 * - Approval policy evaluation
 * - Concurrent request protection
 * - Optimistic version checking
 * - Budget change implementation
 * - Financial reporting
 */

const { randomUUID } = require('node:crypto');
const { EventEmitter } = require('node:events');
const fs = require('node:fs/promises');

const ChangeStatus = Object.freeze({
    DRAFT: 'DRAFT',
    SUBMITTED: 'SUBMITTED',
    APPROVED: 'APPROVED',
    REJECTED: 'REJECTED',
    IMPLEMENTED: 'IMPLEMENTED',
    CANCELLED: 'CANCELLED'
});

const ChangeType = Object.freeze({
    INCREASE: 'INCREASE',
    DECREASE: 'DECREASE',
    REALLOCATION: 'REALLOCATION'
});

const Roles = Object.freeze({
    MANAGER: 'MANAGER',
    FINANCE: 'FINANCE',
    DIRECTOR: 'DIRECTOR'
});

class BudgetError extends Error {}
class ValidationError extends BudgetError {}
class AuthorizationError extends BudgetError {}
class ConflictError extends BudgetError {}
class InvalidTransitionError extends BudgetError {}

/*
 * Financial values are represented as integer minor currency units.
 * For INR, one unit represents one paise.
 * This avoids floating-point rounding errors.
 */

function money(value) {
    if (!Number.isSafeInteger(value) || value < 0) {
        throw new ValidationError(
            'Money must be a non-negative safe integer in minor units'
        );
    }

    return value;
}

function positiveMoney(value) {
    money(value);

    if (value === 0) {
        throw new ValidationError('Amount must be positive');
    }

    return value;
}

function validateText(value, field) {
    if (
        typeof value !== 'string' ||
        value.trim().length === 0 ||
        value.length > 500
    ) {
        throw new ValidationError(`Invalid ${field}`);
    }

    return value.trim();
}

class AsyncMutex {
    constructor() {
        this.locked = false;
        this.waiters = [];
    }

    async acquire() {
        if (!this.locked) {
            this.locked = true;
            return this.release.bind(this);
        }

        return new Promise(resolve => {
            this.waiters.push(resolve);
        });
    }

    release() {
        const next = this.waiters.shift();

        if (next) {
            next(this.release.bind(this));
        } else {
            this.locked = false;
        }
    }

    async runExclusive(callback) {
        const release = await this.acquire();

        try {
            return await callback();
        } finally {
            release();
        }
    }
}

class ApprovalPolicy {
    constructor() {
        this.rules = [
            {
                maximum: 1000000,
                roles: [Roles.MANAGER]
            },
            {
                maximum: 5000000,
                roles: [Roles.MANAGER, Roles.FINANCE]
            },
            {
                maximum: Number.MAX_SAFE_INTEGER,
                roles: [
                    Roles.MANAGER,
                    Roles.FINANCE,
                    Roles.DIRECTOR
                ]
            }
        ];
    }

    requiredRoles(amount) {
        const rule = this.rules.find(
            item => amount <= item.maximum
        );

        if (!rule) {
            throw new ValidationError(
                'No applicable approval policy'
            );
        }

        return new Set(rule.roles);
    }

    evaluate(request) {
        const required = this.requiredRoles(request.amount);

        const decisions = request.approvals;

        if (decisions.some(item => !item.approved)) {
            return {
                eligible: false,
                reason: 'An authorized reviewer rejected the request'
            };
        }

        const completedRoles = new Set(
            decisions
                .filter(item => item.approved)
                .map(item => item.role)
        );

        const missing = [...required].filter(
            role => !completedRoles.has(role)
        );

        return {
            eligible: missing.length === 0,
            missingRoles: missing
        };
    }
}

class BudgetEngine extends EventEmitter {
    constructor(options = {}) {
        super();

        this.organization = validateText(
            options.organization || 'Enterprise',
            'organization'
        );

        this.lines = new Map();
        this.requests = new Map();
        this.audit = [];
        this.policy = new ApprovalPolicy();
        this.mutex = new AsyncMutex();

        this.sequence = 0;
    }

    appendAudit(action, details) {
        const event = Object.freeze({
            id: randomUUID(),
            sequence: ++this.sequence,
            timestamp: new Date().toISOString(),
            action,
            details: Object.freeze({ ...details })
        });

        this.audit.push(event);
        this.emit('audit', event);

        return event;
    }

    addBudgetLine({
        code,
        department,
        name,
        baseline,
        actual = 0,
        committed = 0,
        contingency = 0
    }) {
        code = validateText(code, 'budget code');
        name = validateText(name, 'budget name');
        department = validateText(department, 'department');

        if (this.lines.has(code)) {
            throw new ValidationError('Duplicate budget code');
        }

        money(baseline);
        money(actual);
        money(committed);
        money(contingency);

        if (actual + committed > baseline + contingency) {
            throw new ValidationError(
                'Initial allocation is insufficient'
            );
        }

        const line = {
            code,
            name,
            department,
            baseline,
            actual,
            committed,
            contingency,
            version: 1
        };

        this.lines.set(code, line);

        this.appendAudit('BUDGET_CREATED', {
            code,
            baseline
        });

        return structuredClone(line);
    }

    async createChange(input) {
        return this.mutex.runExclusive(async () => {
            const {
                sourceCode,
                destinationCode = null,
                type,
                amount,
                requester,
                reason
            } = input;

            const source = this.lines.get(sourceCode);

            if (!source) {
                throw new ValidationError('Source budget not found');
            }

            positiveMoney(amount);
            validateText(requester, 'requester');
            validateText(reason, 'justification');

            if (!Object.values(ChangeType).includes(type)) {
                throw new ValidationError('Unsupported change type');
            }

            if (type === ChangeType.REALLOCATION) {
                const destination = this.lines.get(destinationCode);

                if (!destination) {
                    throw new ValidationError(
                        'Destination budget not found'
                    );
                }

                if (destinationCode === sourceCode) {
                    throw new ValidationError(
                        'Source and destination must differ'
                    );
                }

                if (destination.department !== source.department) {
                    throw new ValidationError(
                        'Cross-department transfers require a separate policy'
                    );
                }

                if (
                    amount >
                    source.baseline + source.contingency -
                    source.actual - source.committed
                ) {
                    throw new ValidationError(
                        'Insufficient source allocation'
                    );
                }
            }

            if (
                type === ChangeType.DECREASE &&
                amount > source.baseline
            ) {
                throw new ValidationError(
                    'Reduction exceeds baseline'
                );
            }

            const request = {
                id: randomUUID(),
                sourceCode,
                destinationCode,
                type,
                amount,
                requester,
                reason,
                status: ChangeStatus.DRAFT,
                approvals: [],
                sourceVersion: source.version,
                destinationVersion: destinationCode
                    ? this.lines.get(destinationCode).version
                    : null,
                createdAt: new Date().toISOString()
            };

            this.requests.set(request.id, request);

            this.appendAudit('CHANGE_CREATED', {
                requestId: request.id,
                sourceCode,
                type,
                amount
            });

            return structuredClone(request);
        });
    }

    async submit(id) {
        return this.mutex.runExclusive(async () => {
            const request = this.getRequest(id);

            if (request.status !== ChangeStatus.DRAFT) {
                throw new InvalidTransitionError(
                    'Request must be in DRAFT state'
                );
            }

            request.status = ChangeStatus.SUBMITTED;

            this.appendAudit('CHANGE_SUBMITTED', {
                requestId: id
            });

            return structuredClone(request);
        });
    }

    async recordDecision({
        id,
        approver,
        role,
        approved,
        comments = ''
    }) {
        return this.mutex.runExclusive(async () => {
            const request = this.getRequest(id);

            if (request.status !== ChangeStatus.SUBMITTED) {
                throw new InvalidTransitionError(
                    'Request is not awaiting review'
                );
            }

            validateText(approver, 'approver');

            if (approver === request.requester) {
                throw new AuthorizationError(
                    'Self-approval is prohibited'
                );
            }

            if (!Object.values(Roles).includes(role)) {
                throw new AuthorizationError('Invalid reviewer role');
            }

            const required = this.policy.requiredRoles(request.amount);

            if (!required.has(role)) {
                throw new AuthorizationError(
                    'Role is not authorized for this request'
                );
            }

            if (request.approvals.some(a => a.role === role)) {
                throw new AuthorizationError(
                    'Duplicate role decision'
                );
            }

            if (typeof approved !== 'boolean') {
                throw new ValidationError(
                    'Decision must be boolean'
                );
            }

            if (!approved) {
                validateText(comments, 'rejection reason');
            }

            const decision = Object.freeze({
                approver,
                role,
                approved,
                comments: String(comments),
                timestamp: new Date().toISOString()
            });

            request.approvals.push(decision);

            if (!approved) {
                request.status = ChangeStatus.REJECTED;
            } else {
                const result = this.policy.evaluate(request);

                if (result.eligible) {
                    request.status = ChangeStatus.APPROVED;
                }
            }

            this.appendAudit('APPROVAL_DECISION', {
                requestId: id,
                approver,
                role,
                approved,
                resultingStatus: request.status
            });

            return structuredClone(request);
        });
    }

    async implement(id) {
        return this.mutex.runExclusive(async () => {
            const request = this.getRequest(id);

            if (request.status !== ChangeStatus.APPROVED) {
                throw new InvalidTransitionError(
                    'Request is not approved'
                );
            }

            const source = this.lines.get(request.sourceCode);

            const destination = request.destinationCode
                ? this.lines.get(request.destinationCode)
                : null;

            // Prevent a stale decision from silently changing a newer budget.
            if (source.version !== request.sourceVersion) {
                throw new ConflictError(
                    'Source budget changed after request creation'
                );
            }

            if (
                destination &&
                destination.version !== request.destinationVersion
            ) {
                throw new ConflictError(
                    'Destination budget changed after request creation'
                );
            }

            const amount = request.amount;

            let newSourceBaseline = source.baseline;
            let newDestinationBaseline = destination
                ? destination.baseline
                : null;

            if (request.type === ChangeType.INCREASE) {
                newSourceBaseline += amount;
            }

            if (request.type === ChangeType.DECREASE) {
                newSourceBaseline -= amount;

                if (
                    newSourceBaseline <
                    source.actual + source.committed
                ) {
                    throw new ValidationError(
                        'New baseline would be below existing obligations'
                    );
                }
            }

            if (request.type === ChangeType.REALLOCATION) {
                const available =
                    source.baseline + source.contingency -
                    source.actual - source.committed;

                if (amount > available) {
                    throw new ConflictError(
                        'Insufficient funds at implementation time'
                    );
                }

                newSourceBaseline -= amount;
                newDestinationBaseline += amount;
            }

            // Apply both sides only after all validations succeed.
            source.baseline = newSourceBaseline;
            source.version++;

            if (destination) {
                destination.baseline = newDestinationBaseline;
                destination.version++;
            }

            request.status = ChangeStatus.IMPLEMENTED;
            request.implementedAt = new Date().toISOString();

            this.appendAudit('CHANGE_IMPLEMENTED', {
                requestId: id,
                sourceCode: source.code,
                destinationCode: destination?.code || null,
                amount
            });

            this.emit('budgetChanged', {
                requestId: id,
                sourceCode: source.code
            });

            return structuredClone(request);
        });
    }

    async cancel(id, actor) {
        return this.mutex.runExclusive(async () => {
            const request = this.getRequest(id);

            if (
                ![
                    ChangeStatus.DRAFT,
                    ChangeStatus.SUBMITTED
                ].includes(request.status)
            ) {
                throw new InvalidTransitionError(
                    'This request cannot be cancelled'
                );
            }

            validateText(actor, 'actor');

            request.status = ChangeStatus.CANCELLED;

            this.appendAudit('CHANGE_CANCELLED', {
                requestId: id,
                actor
            });
        });
    }

    getRequest(id) {
        const request = this.requests.get(id);

        if (!request) {
            throw new ValidationError('Unknown change request');
        }

        return request;
    }

    getReport() {
        const lines = [...this.lines.values()].map(line => ({
            ...line,
            forecast: line.actual + line.committed,
            available:
                line.baseline + line.contingency -
                line.actual - line.committed,
            utilizationPercent:
                line.baseline + line.contingency === 0
                    ? 0
                    : Number((
                        (line.actual + line.committed) /
                        (line.baseline + line.contingency) *
                        100
                    ).toFixed(2))
        }));

        const totals = lines.reduce(
            (result, line) => {
                result.baseline += line.baseline;
                result.actual += line.actual;
                result.committed += line.committed;
                result.available += line.available;
                return result;
            },
            {
                baseline: 0,
                actual: 0,
                committed: 0,
                available: 0
            }
        );

        const statuses = Object.values(ChangeStatus).reduce(
            (result, status) => {
                result[status] = [...this.requests.values()].filter(
                    request => request.status === status
                ).length;

                return result;
            },
            {}
        );

        return {
            organization: this.organization,
            totals,
            lines,
            statuses,
            auditEvents: this.audit.length
        };
    }

    async exportAudit(filePath) {
        if (typeof filePath !== 'string' || !filePath.trim()) {
            throw new ValidationError('Invalid export path');
        }

        const content = this.audit
            .map(event => JSON.stringify(event))
            .join('\n') + '\n';

        await fs.writeFile(filePath, content, {
            encoding: 'utf8',
            flag: 'wx',
            mode: 0o600
        });
    }
}

async function main() {
    const engine = new BudgetEngine({
        organization: 'Enterprise Technology Division'
    });

    engine.on('audit', event => {
        console.log(
            `[AUDIT ${event.sequence}] ${event.action}`
        );
    });

    engine.on('budgetChanged', event => {
        console.log(
            `[EVENT] Budget changed: ${event.sourceCode}`
        );
    });

    engine.addBudgetLine({
        code: 'IT-101',
        name: 'Cloud Infrastructure',
        department: 'Technology',
        baseline: 50000000,
        actual: 15000000,
        committed: 5000000,
        contingency: 2500000
    });

    engine.addBudgetLine({
        code: 'IT-102',
        name: 'Cybersecurity',
        department: 'Technology',
        baseline: 30000000,
        actual: 10000000,
        committed: 2500000
    });

    const request = await engine.createChange({
        sourceCode: 'IT-101',
        type: ChangeType.INCREASE,
        amount: 7500000,
        requester: 'project.manager',
        reason: 'Additional cloud capacity'
    });

    await engine.submit(request.id);

    await engine.recordDecision({
        id: request.id,
        approver: 'finance.manager',
        role: Roles.MANAGER,
        approved: true,
        comments: 'Operational justification accepted'
    });

    await engine.recordDecision({
        id: request.id,
        approver: 'finance.controller',
        role: Roles.FINANCE,
        approved: true,
        comments: 'Funding confirmed'
    });

    await engine.implement(request.id);

    console.log('\nFINANCIAL REPORT');

    console.log(
        JSON.stringify(engine.getReport(), null, 2)
    );

    console.log('\nAll processing completed successfully.');
}

main().catch(error => {
    console.error(
        `Budget processing failed: ${error.name}: ${error.message}`
    );

    process.exitCode = 1;
});
