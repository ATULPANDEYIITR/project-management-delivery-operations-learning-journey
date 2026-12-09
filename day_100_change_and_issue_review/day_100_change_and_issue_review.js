'use strict';

/**
 * Change and Issue Review Engine
 *
 * Event-driven repository review model.
 * Runtime: Node.js 18+
 *
 * Focus:
 * - Change and issue lifecycle
 * - Review events and discussion threads
 * - Reviewer authorization
 * - Approval freshness
 * - Automated check aggregation
 * - Branch protection evaluation
 * - Concurrent operation protection
 * - Auditable state transitions
 */

const { EventEmitter } = require('node:events');
const crypto = require('node:crypto');

const ChangeState = Object.freeze({
    DRAFT: 'draft',
    OPEN: 'open',
    REVIEW: 'under_review',
    CHANGES_REQUESTED: 'changes_requested',
    APPROVED: 'approved',
    MERGED: 'merged',
    CLOSED: 'closed'
});

const IssueState = Object.freeze({
    OPEN: 'open',
    TRIAGED: 'triaged',
    IN_PROGRESS: 'in_progress',
    REVIEW: 'under_review',
    RESOLVED: 'resolved',
    CLOSED: 'closed'
});

const Decision = Object.freeze({
    COMMENT: 'comment',
    APPROVE: 'approve',
    REQUEST_CHANGES: 'request_changes'
});

const Roles = Object.freeze({
    CONTRIBUTOR: 'contributor',
    REVIEWER: 'reviewer',
    MAINTAINER: 'maintainer',
    ADMIN: 'admin'
});

class DomainError extends Error {
    constructor(message, code = 'DOMAIN_ERROR') {
        super(message);
        this.name = 'DomainError';
        this.code = code;
    }
}

class Mutex {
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

    async runExclusive(operation) {
        const release = await this.acquire();
        try {
            return await operation();
        } finally {
            release();
        }
    }
}

function requireText(value, name, maxLength = 10000) {
    if (
        typeof value !== 'string' ||
        value.trim().length === 0 ||
        value.length > maxLength
    ) {
        throw new DomainError(`Invalid ${name}`, 'VALIDATION_ERROR');
    }

    return value.trim();
}

function requireEnum(value, enumeration, name) {
    if (!Object.values(enumeration).includes(value)) {
        throw new DomainError(`Invalid ${name}`, 'INVALID_ENUM');
    }
}

class RepositoryReviewEngine extends EventEmitter {
    constructor(repositoryName) {
        super();

        this.repositoryName = requireText(
            repositoryName, 'repository name', 200
        );

        this.users = new Map();
        this.changes = new Map();
        this.issues = new Map();
        this.policies = new Map();
        this.auditLog = [];

        this.sequence = 1;
        this.mutex = new Mutex();

        this.defaultPolicy = Object.freeze({
            requiredApprovals: 2,
            requiredChecks: ['tests', 'security', 'lint'],
            maintainerApproval: true,
            resolvedDiscussions: true,
            linearHistory: true,
            directPush: false,
            forcePush: false,
            branchDeletion: false,
            administratorBypass: false
        });
    }

    emitAudit(type, actor, objectId, details = {}) {
        const event = Object.freeze({
            id: crypto.randomUUID(),
            type,
            actor,
            objectId,
            details: structuredClone(details),
            timestamp: new Date().toISOString()
        });

        this.auditLog.push(event);
        this.emit('audit', event);
    }

    addUser(user) {
        const id = requireText(user.id, 'user ID', 100);

        if (this.users.has(id)) {
            throw new DomainError('Duplicate user', 'DUPLICATE_USER');
        }

        requireText(user.name, 'user name', 200);
        requireEnum(user.role, Roles, 'user role');

        this.users.set(id, Object.freeze({
            id,
            name: user.name.trim(),
            role: user.role,
            active: user.active !== false
        }));
    }

    getUser(id) {
        const user = this.users.get(id);

        if (!user || !user.active) {
            throw new DomainError('Inactive or unknown user', 'USER_ERROR');
        }

        return user;
    }

    authorize(id, allowedRoles) {
        const user = this.getUser(id);

        if (!allowedRoles.includes(user.role)) {
            throw new DomainError(
                'Operation not authorized',
                'ACCESS_DENIED'
            );
        }

        return user;
    }

    getChange(id) {
        const change = this.changes.get(id);

        if (!change) {
            throw new DomainError('Change not found', 'NOT_FOUND');
        }

        return change;
    }

    getIssue(id) {
        const issue = this.issues.get(id);

        if (!issue) {
            throw new DomainError('Issue not found', 'NOT_FOUND');
        }

        return issue;
    }

    async createChange(input) {
        const author = this.getUser(input.authorId);
        const title = requireText(input.title, 'title');
        const description = requireText(input.description, 'description');
        const source = requireText(input.sourceBranch, 'source branch');
        const target = requireText(input.targetBranch, 'target branch');

        if (source === target) {
            throw new DomainError(
                'Source and target branches must differ'
            );
        }

        if (
            !Array.isArray(input.commits) ||
            input.commits.length === 0 ||
            input.commits.length > 1000
        ) {
            throw new DomainError('Invalid commit collection');
        }

        const commits = input.commits.map(c =>
            requireText(c, 'commit identifier', 128)
        );

        if (new Set(commits).size !== commits.length) {
            throw new DomainError('Duplicate commits are not permitted');
        }

        return this.mutex.runExclusive(async () => {
            const id = `CHG-${this.sequence++}`;

            const change = {
                id,
                title,
                description,
                authorId: author.id,
                sourceBranch: source,
                targetBranch: target,
                commits,
                currentCommit: commits.at(-1),
                draft: Boolean(input.draft),
                state: input.draft
                    ? ChangeState.DRAFT
                    : ChangeState.OPEN,
                assignedReviewers: new Set(),
                reviews: [],
                discussions: new Map(),
                checks: new Map(),
                requiredApprovals: this.defaultPolicy.requiredApprovals,
                createdAt: new Date().toISOString(),
                version: 1
            };

            this.changes.set(id, change);

            if (!this.policies.has(target)) {
                this.policies.set(target, {
                    ...this.defaultPolicy,
                    requiredChecks: [...this.defaultPolicy.requiredChecks]
                });
            }

            this.emitAudit('change.created', author.id, id);
            return this.getChangeSnapshot(id);
        });
    }

    getChangeSnapshot(id) {
        const change = this.getChange(id);

        return structuredClone({
            ...change,
            assignedReviewers: [...change.assignedReviewers],
            discussions: [...change.discussions.values()],
            checks: [...change.checks.values()]
        });
    }

    async publishChange(id, actorId) {
        return this.mutex.runExclusive(async () => {
            const actor = this.getUser(actorId);
            const change = this.getChange(id);

            if (
                actorId !== change.authorId &&
                ![Roles.MAINTAINER, Roles.ADMIN].includes(actor.role)
            ) {
                throw new DomainError('Cannot publish this change');
            }

            if (!change.draft) {
                throw new DomainError('Change is already published');
            }

            change.draft = false;
            change.state = ChangeState.OPEN;
            change.version++;

            this.emitAudit('change.published', actorId, id);
            return this.getChangeSnapshot(id);
        });
    }

    async assignReviewer(changeId, reviewerId, actorId) {
        return this.mutex.runExclusive(async () => {
            this.authorize(actorId, [Roles.MAINTAINER, Roles.ADMIN]);

            const reviewer = this.getUser(reviewerId);
            const change = this.getChange(changeId);

            if (reviewerId === change.authorId) {
                throw new DomainError('Self-review is prohibited');
            }

            if (![Roles.REVIEWER, Roles.MAINTAINER, Roles.ADMIN]
                .includes(reviewer.role)) {
                throw new DomainError('Reviewer is not eligible');
            }

            change.assignedReviewers.add(reviewerId);
            change.version++;

            this.emitAudit(
                'reviewer.assigned', actorId, changeId, { reviewerId }
            );
        });
    }

    async addCommit(changeId, commitId, actorId) {
        return this.mutex.runExclusive(async () => {
            const actor = this.getUser(actorId);
            const change = this.getChange(changeId);

            if (
                actorId !== change.authorId &&
                ![Roles.MAINTAINER, Roles.ADMIN].includes(actor.role)
            ) {
                throw new DomainError('Cannot update this change');
            }

            if ([ChangeState.MERGED, ChangeState.CLOSED]
                .includes(change.state)) {
                throw new DomainError('Change is terminal');
            }

            const commit = requireText(commitId, 'commit ID', 128);

            if (change.commits.includes(commit)) {
                throw new DomainError('Commit already exists');
            }

            change.commits.push(commit);
            change.currentCommit = commit;

            // Reviews are retained for audit but old approvals are stale.
            change.reviews.forEach(review => {
                if (review.commitId !== commit) {
                    review.stale = true;
                }
            });

            change.state = ChangeState.REVIEW;
            change.version++;

            this.emitAudit('commit.added', actorId, changeId, { commit });
        });
    }

    async submitReview(changeId, input) {
        return this.mutex.runExclusive(async () => {
            const reviewer = this.authorize(
                input.reviewerId,
                [Roles.REVIEWER, Roles.MAINTAINER, Roles.ADMIN]
            );

            const change = this.getChange(changeId);

            if (change.draft ||
                [ChangeState.MERGED, ChangeState.CLOSED]
                    .includes(change.state)) {
                throw new DomainError('Change cannot be reviewed');
            }

            if (reviewer.id === change.authorId) {
                throw new DomainError('Self-review is prohibited');
            }

            if (
                change.assignedReviewers.size > 0 &&
                !change.assignedReviewers.has(reviewer.id)
            ) {
                throw new DomainError('Reviewer is not assigned');
            }

            requireEnum(input.decision, Decision, 'review decision');

            if (input.commitId !== change.currentCommit) {
                throw new DomainError('Review must reference current commit');
            }

            const review = {
                id: crypto.randomUUID(),
                reviewerId: reviewer.id,
                decision: input.decision,
                commitId: input.commitId,
                stale: false,
                dismissed: false,
                createdAt: new Date().toISOString()
            };

            change.reviews.push(review);

            if (input.decision === Decision.REQUEST_CHANGES) {
                change.state = ChangeState.CHANGES_REQUESTED;
            } else {
                change.state = ChangeState.REVIEW;
            }

            change.version++;

            this.emitAudit(
                'review.submitted',
                reviewer.id,
                changeId,
                { decision: input.decision }
            );

            return structuredClone(review);
        });
    }

    async addDiscussion(changeId, input) {
        return this.mutex.runExclusive(async () => {
            this.getUser(input.authorId);
            const change = this.getChange(changeId);

            if ([ChangeState.MERGED, ChangeState.CLOSED]
                .includes(change.state)) {
                throw new DomainError('Change is terminal');
            }

            const body = requireText(input.body, 'discussion body', 5000);

            if (
                input.line !== undefined &&
                (!Number.isSafeInteger(input.line) || input.line < 1)
            ) {
                throw new DomainError('Invalid line number');
            }

            const file = input.filePath
                ? requireText(input.filePath, 'file path', 500)
                : null;

            if (file && (
                file.startsWith('/') ||
                file.split('/').includes('..') ||
                file.includes('\\')
            )) {
                throw new DomainError('Unsafe repository path');
            }

            const discussion = {
                id: crypto.randomUUID(),
                authorId: input.authorId,
                body,
                filePath: file,
                line: input.line ?? null,
                resolved: false,
                createdAt: new Date().toISOString()
            };

            change.discussions.set(discussion.id, discussion);
            change.version++;

            this.emitAudit(
                'discussion.created',
                input.authorId,
                changeId
            );

            return structuredClone(discussion);
        });
    }

    async resolveDiscussion(changeId, discussionId, actorId) {
        return this.mutex.runExclusive(async () => {
            this.authorize(
                actorId,
                [Roles.REVIEWER, Roles.MAINTAINER, Roles.ADMIN]
            );

            const change = this.getChange(changeId);
            const discussion = change.discussions.get(discussionId);

            if (!discussion) {
                throw new DomainError('Discussion not found');
            }

            discussion.resolved = true;
            discussion.resolvedBy = actorId;
            discussion.resolvedAt = new Date().toISOString();
            change.version++;

            this.emitAudit(
                'discussion.resolved',
                actorId,
                changeId
            );
        });
    }

    async updateCheck(changeId, checkName, state, details = '') {
        return this.mutex.runExclusive(async () => {
            const change = this.getChange(changeId);

            requireText(checkName, 'check name', 100);
            requireEnum(
                state,
                { PENDING: 'pending', PASSED: 'passed', FAILED: 'failed' },
                'check state'
            );

            change.checks.set(checkName, {
                name: checkName,
                state,
                details: requireText(details || 'No details', 'details', 2000),
                updatedAt: new Date().toISOString()
            });

            change.version++;
            this.emitAudit('check.updated', 'system', changeId);
        });
    }

    async createIssue(input) {
        const reporter = this.getUser(input.reporterId);

        const title = requireText(input.title, 'issue title');
        const description = requireText(
            input.description, 'issue description'
        );

        const severity = ['low', 'medium', 'high', 'critical'];

        if (!severity.includes(input.severity)) {
            throw new DomainError('Invalid issue severity');
        }

        return this.mutex.runExclusive(async () => {
            const id = `ISS-${this.sequence++}`;

            const issue = {
                id,
                title,
                description,
                reporterId: reporter.id,
                assigneeId: null,
                severity: input.severity,
                state: IssueState.OPEN,
                linkedChangeId: null,
                resolution: null,
                createdAt: new Date().toISOString()
            };

            this.issues.set(id, issue);
            this.emitAudit('issue.created', reporter.id, id);

            return structuredClone(issue);
        });
    }

    async linkIssue(issueId, changeId, actorId) {
        return this.mutex.runExclusive(async () => {
            this.authorize(actorId, [Roles.MAINTAINER, Roles.ADMIN]);

            const issue = this.getIssue(issueId);
            this.getChange(changeId);

            if (issue.linkedChangeId) {
                throw new DomainError('Issue already linked');
            }

            issue.linkedChangeId = changeId;
            this.emitAudit('issue.linked', actorId, issueId);
        });
    }

    async resolveIssue(issueId, resolution, actorId) {
        return this.mutex.runExclusive(async () => {
            this.authorize(actorId, [Roles.MAINTAINER, Roles.ADMIN]);

            const issue = this.getIssue(issueId);
            const text = requireText(resolution, 'resolution', 5000);

            if (issue.state === IssueState.CLOSED ||
                issue.state === IssueState.RESOLVED) {
                throw new DomainError('Issue already resolved');
            }

            if (issue.linkedChangeId) {
                const change = this.getChange(issue.linkedChangeId);

                if (change.state !== ChangeState.MERGED) {
                    throw new DomainError(
                        'Linked change must be merged first'
                    );
                }
            }

            issue.resolution = text;
            issue.state = IssueState.RESOLVED;

            this.emitAudit('issue.resolved', actorId, issueId);
        });
    }

    evaluate(changeId) {
        const change = this.getChange(changeId);
        const policy = this.policies.get(change.targetBranch);
        const failures = [];

        if (change.draft) failures.push('Draft change');
        if ([ChangeState.MERGED, ChangeState.CLOSED].includes(change.state)) {
            failures.push('Change is terminal');
        }

        const approvals = new Map();

        for (const review of change.reviews) {
            const user = this.users.get(review.reviewerId);

            if (
                review.decision === Decision.APPROVE &&
                review.commitId === change.currentCommit &&
                !review.stale &&
                !review.dismissed &&
                user?.active
            ) {
                approvals.set(review.reviewerId, user);
            }
        }

        if (approvals.size < policy.requiredApprovals) {
            failures.push('Insufficient current approvals');
        }

        if (policy.maintainerApproval &&
            ![...approvals.values()].some(user =>
                [Roles.MAINTAINER, Roles.ADMIN].includes(user.role)
            )) {
            failures.push('Maintainer approval required');
        }

        for (const required of policy.requiredChecks) {
            if (change.checks.get(required)?.state !== 'passed') {
                failures.push(`Missing or failed check: ${required}`);
            }
        }

        if (policy.resolvedDiscussions &&
            [...change.discussions.values()].some(d => !d.resolved)) {
            failures.push('Unresolved discussions');
        }

        const requestedChanges = change.reviews.some(review =>
            review.decision === Decision.REQUEST_CHANGES &&
            review.commitId === change.currentCommit &&
            !review.dismissed &&
            !review.stale
        );

        if (requestedChanges) {
            failures.push('Active change request');
        }

        return Object.freeze({
            eligible: failures.length === 0,
            failures,
            approvalCount: approvals.size,
            currentCommit: change.currentCommit,
            targetBranch: change.targetBranch
        });
    }

    async merge(changeId, actorId) {
        return this.mutex.runExclusive(async () => {
            this.authorize(actorId, [Roles.MAINTAINER, Roles.ADMIN]);

            const change = this.getChange(changeId);
            const result = this.evaluate(changeId);

            if (!result.eligible) {
                throw new DomainError(
                    result.failures.join('; '),
                    'MERGE_BLOCKED'
                );
            }

            change.state = ChangeState.MERGED;
            change.version++;

            this.emitAudit('change.merged', actorId, changeId);
            return this.getChangeSnapshot(changeId);
        });
    }

    async closeChange(changeId, actorId) {
        return this.mutex.runExclusive(async () => {
            const actor = this.getUser(actorId);
            const change = this.getChange(changeId);

            if (
                actorId !== change.authorId &&
                ![Roles.MAINTAINER, Roles.ADMIN].includes(actor.role)
            ) {
                throw new DomainError('Cannot close change');
            }

            if (change.state === ChangeState.MERGED) {
                throw new DomainError('Merged changes cannot be closed');
            }

            change.state = ChangeState.CLOSED;
            change.version++;

            this.emitAudit('change.closed', actorId, changeId);
        });
    }

    async reopenChange(changeId, actorId) {
        return this.mutex.runExclusive(async () => {
            const actor = this.getUser(actorId);
            const change = this.getChange(changeId);

            if (
                actorId !== change.authorId &&
                ![Roles.MAINTAINER, Roles.ADMIN].includes(actor.role)
            ) {
                throw new DomainError('Cannot reopen change');
            }

            if (change.state !== ChangeState.CLOSED) {
                throw new DomainError('Change is not closed');
            }

            change.state = ChangeState.OPEN;
            change.version++;

            this.emitAudit('change.reopened', actorId, changeId);
        });
    }

    report() {
        const changes = {};
        const issues = {};

        for (const state of Object.values(ChangeState)) {
            changes[state] = 0;
        }

        for (const state of Object.values(IssueState)) {
            issues[state] = 0;
        }

        for (const change of this.changes.values()) {
            changes[change.state]++;
        }

        for (const issue of this.issues.values()) {
            issues[issue.state]++;
        }

        return {
            repository: this.repositoryName,
            changes,
            issues,
            totalAuditEvents: this.auditLog.length
        };
    }
}

async function main() {
    const engine = new RepositoryReviewEngine('secure-platform');

    engine.on('audit', event => {
        console.log(`[AUDIT] ${event.type}: ${event.objectId}`);
    });

    engine.addUser({
        id: 'alice',
        name: 'Alice',
        role: Roles.CONTRIBUTOR
    });

    engine.addUser({
        id: 'bob',
        name: 'Bob',
        role: Roles.REVIEWER
    });

    engine.addUser({
        id: 'carol',
        name: 'Carol',
        role: Roles.MAINTAINER
    });

    const change = await engine.createChange({
        authorId: 'alice',
        title: 'Introduce security audit events',
        description: 'Add structured security event recording.',
        sourceBranch: 'feature/audit',
        targetBranch: 'main',
        commits: ['commit-a', 'commit-b'],
        draft: false
    });

    await engine.assignReviewer(change.id, 'bob', 'carol');

    const discussion = await engine.addDiscussion(change.id, {
        authorId: 'bob',
        body: 'Ensure that credentials are not included.',
        filePath: 'src/audit.js',
        line: 42
    });

    await engine.resolveDiscussion(
        change.id, discussion.id, 'carol'
    );

    await engine.submitReview(change.id, {
        reviewerId: 'bob',
        decision: Decision.APPROVE,
        commitId: 'commit-b'
    });

    await engine.submitReview(change.id, {
        reviewerId: 'carol',
        decision: Decision.APPROVE,
        commitId: 'commit-b'
    });

    for (const check of ['tests', 'security', 'lint']) {
        await engine.updateCheck(change.id, check, 'passed', 'Validated');
    }

    console.log('Eligibility:', engine.evaluate(change.id));

    await engine.merge(change.id, 'carol');

    const issue = await engine.createIssue({
        reporterId: 'alice',
        title: 'Missing audit correlation ID',
        description: 'Audit events need request correlation identifiers.',
        severity: 'high'
    });

    await engine.linkIssue(issue.id, change.id, 'carol');

    await engine.resolveIssue(
        issue.id,
        'The audit correlation identifier was implemented and merged.',
        'carol'
    );

    console.log('Repository report:', engine.report());
}

main().catch(error => {
    console.error(`[${error.code || 'ERROR'}] ${error.message}`);
    process.exitCode = 1;
});
