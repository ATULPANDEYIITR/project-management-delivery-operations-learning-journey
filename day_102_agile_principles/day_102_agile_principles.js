'use strict';

/*
 * AGILE PRINCIPLES
 *
 * Event-driven Agile workflow and empirical delivery simulator.
 *
 * Demonstrates:
 * - Agile values and principles
 * - Product backlog management
 * - Customer feedback
 * - Iterative delivery
 * - Sprint planning
 * - Team capacity
 * - Daily coordination
 * - Continuous integration and working increments
 * - Definition of Done
 * - Retrospectives
 * - Continuous improvement
 * - Velocity and cycle-time measurement
 *
 * Runtime: Node.js 18+
 * Dependencies: Node.js standard library only.
 */

const fs = require('node:fs/promises');
const path = require('node:path');
const { EventEmitter } = require('node:events');
const { randomUUID } = require('node:crypto');

class AgileError extends Error {
    constructor(message) {
        super(message);
        this.name = 'AgileError';
    }
}

class ValidationError extends AgileError {
    constructor(message) {
        super(message);
        this.name = 'ValidationError';
    }
}

class TransitionError extends AgileError {
    constructor(message) {
        super(message);
        this.name = 'TransitionError';
    }
}

const StoryState = Object.freeze({
    BACKLOG: 'BACKLOG',
    SELECTED: 'SELECTED',
    ACTIVE: 'ACTIVE',
    REVIEW: 'REVIEW',
    DONE: 'DONE',
    BLOCKED: 'BLOCKED'
});

const SprintState = Object.freeze({
    PLANNED: 'PLANNED',
    ACTIVE: 'ACTIVE',
    COMPLETED: 'COMPLETED',
    CANCELLED: 'CANCELLED'
});

const Priority = Object.freeze({
    CRITICAL: 1,
    HIGH: 2,
    MEDIUM: 3,
    LOW: 4
});

function requireText(value, field) {
    if (typeof value !== 'string' || !value.trim()) {
        throw new ValidationError(`${field} must be non-empty text.`);
    }
}

function requirePositiveInteger(value, field) {
    if (!Number.isSafeInteger(value) || value <= 0) {
        throw new ValidationError(`${field} must be a positive integer.`);
    }
}

class UserStory {
    constructor({
        title,
        description,
        value,
        effort,
        priority,
        criteria
    }) {
        requireText(title, 'Title');
        requireText(description, 'Description');
        requirePositiveInteger(value, 'Business value');
        requirePositiveInteger(effort, 'Effort');

        if (!Object.values(Priority).includes(priority)) {
            throw new ValidationError('Invalid priority.');
        }

        if (!Array.isArray(criteria) || criteria.length === 0) {
            throw new ValidationError(
                'Acceptance criteria are required.'
            );
        }

        this.id = randomUUID();
        this.title = title;
        this.description = description;
        this.value = value;
        this.effort = effort;
        this.priority = priority;
        this.criteria = Object.freeze([...criteria]);
        this.state = StoryState.BACKLOG;
        this.assignee = null;
        this.startedAt = null;
        this.completedAt = null;
    }

    get valueRatio() {
        return this.value / this.effort;
    }
}

class AgileSprint {
    constructor(name, goal, startDate, durationDays) {
        requireText(name, 'Sprint name');
        requireText(goal, 'Sprint goal');

        requirePositiveInteger(durationDays, 'Sprint duration');

        if (durationDays > 30) {
            throw new ValidationError(
                'Sprint duration cannot exceed 30 days.'
            );
        }

        const start = new Date(startDate);

        if (Number.isNaN(start.getTime())) {
            throw new ValidationError('Invalid sprint start date.');
        }

        this.id = randomUUID();
        this.name = name;
        this.goal = goal;
        this.startDate = start.toISOString();
        this.endDate = new Date(
            start.getTime() + durationDays * 86400000
        ).toISOString();

        this.durationDays = durationDays;
        this.state = SprintState.PLANNED;
        this.storyIds = [];
        this.feedback = [];
    }
}

class AgileTeam {
    constructor(members) {
        if (!Array.isArray(members) || members.length === 0) {
            throw new ValidationError('A team requires members.');
        }

        this.members = new Map();

        for (const member of members) {
            requireText(member.name, 'Member name');
            requirePositiveInteger(member.capacity, 'Member capacity');

            if (this.members.has(member.name)) {
                throw new ValidationError('Duplicate team member.');
            }

            this.members.set(member.name, Object.freeze({
                name: member.name,
                role: member.role,
                capacity: member.capacity
            }));
        }
    }

    get capacity() {
        return [...this.members.values()].reduce(
            (total, member) => total + member.capacity,
            0
        );
    }

    hasMember(name) {
        return this.members.has(name);
    }
}

class AgileProject extends EventEmitter {
    constructor(name, customer, team) {
        super();

        requireText(name, 'Project name');
        requireText(customer, 'Customer name');

        this.name = name;
        this.customer = customer;
        this.team = team;

        this.backlog = new Map();
        this.sprints = new Map();
        this.feedback = [];
        this.events = [];
        this.retrospectiveActions = [];
        this.processing = Promise.resolve();
    }

    emitEvent(type, payload) {
        const event = Object.freeze({
            id: randomUUID(),
            type,
            timestamp: new Date().toISOString(),
            payload: Object.freeze({ ...payload })
        });

        this.events.push(event);
        this.emit(type, event);
    }

    addStory(story) {
        if (!(story instanceof UserStory)) {
            throw new ValidationError('Expected UserStory instance.');
        }

        if (this.backlog.has(story.id)) {
            throw new ValidationError('Duplicate story identifier.');
        }

        this.backlog.set(story.id, story);

        this.emitEvent('story.created', {
            id: story.id,
            title: story.title
        });

        return story.id;
    }

    prioritizeBacklog() {
        return [...this.backlog.values()].filter(
            story => story.state === StoryState.BACKLOG
        ).sort((a, b) => {
            return (
                a.priority - b.priority ||
                b.valueRatio - a.valueRatio ||
                a.effort - b.effort
            );
        });
    }

    createSprint(name, goal, startDate, durationDays) {
        const sprint = new AgileSprint(
            name,
            goal,
            startDate,
            durationDays
        );

        if (this.sprints.has(sprint.id)) {
            throw new AgileError('Sprint identifier collision.');
        }

        this.sprints.set(sprint.id, sprint);
        return sprint;
    }

    planSprint(sprintId, storyIds) {
        const sprint = this.getSprint(sprintId);

        if (sprint.state !== SprintState.PLANNED) {
            throw new TransitionError('Sprint is not planned.');
        }

        if (!Array.isArray(storyIds) || storyIds.length === 0) {
            throw new ValidationError('Sprint selection is empty.');
        }

        if (new Set(storyIds).size !== storyIds.length) {
            throw new ValidationError('Duplicate story selection.');
        }

        const stories = storyIds.map(id => this.getStory(id));

        if (stories.some(s => s.state !== StoryState.BACKLOG)) {
            throw new TransitionError(
                'All selected stories must be in the backlog.'
            );
        }

        const totalEffort = stories.reduce(
            (sum, story) => sum + story.effort,
            0
        );

        if (totalEffort > this.team.capacity) {
            throw new ValidationError(
                `Effort ${totalEffort} exceeds capacity ${this.team.capacity}.`
            );
        }

        // Validate every story before changing any story state.
        for (const story of stories) {
            story.state = StoryState.SELECTED;
        }

        sprint.storyIds = [...storyIds];

        this.emitEvent('sprint.planned', {
            sprintId,
            storyIds,
            totalEffort
        });
    }

    startSprint(sprintId) {
        const sprint = this.getSprint(sprintId);

        if (sprint.state !== SprintState.PLANNED) {
            throw new TransitionError('Sprint cannot be started.');
        }

        if (sprint.storyIds.length === 0) {
            throw new TransitionError('Sprint has no selected work.');
        }

        sprint.state = SprintState.ACTIVE;

        this.emitEvent('sprint.started', {
            sprintId,
            goal: sprint.goal
        });
    }

    startStory(storyId, assignee) {
        const story = this.getStory(storyId);

        if (story.state !== StoryState.SELECTED) {
            throw new TransitionError('Story is not selected.');
        }

        if (!this.team.hasMember(assignee)) {
            throw new ValidationError('Unknown team member.');
        }

        story.state = StoryState.ACTIVE;
        story.assignee = assignee;
        story.startedAt = new Date().toISOString();

        this.emitEvent('story.started', {
            storyId,
            assignee
        });
    }

    submitForReview(storyId) {
        const story = this.getStory(storyId);

        if (story.state !== StoryState.ACTIVE) {
            throw new TransitionError('Story is not active.');
        }

        story.state = StoryState.REVIEW;

        this.emitEvent('story.review', {
            storyId
        });
    }

    completeStory(storyId, results) {
        const story = this.getStory(storyId);

        if (
            story.state !== StoryState.ACTIVE &&
            story.state !== StoryState.REVIEW
        ) {
            throw new TransitionError('Story cannot be completed.');
        }

        if (!results || typeof results !== 'object') {
            throw new ValidationError('Acceptance results are required.');
        }

        const failures = story.criteria.filter(
            criterion => results[criterion] !== true
        );

        if (failures.length > 0) {
            throw new ValidationError(
                `Acceptance criteria failed: ${failures.join(', ')}`
            );
        }

        story.state = StoryState.DONE;
        story.completedAt = new Date().toISOString();

        this.emitEvent('story.completed', {
            storyId,
            title: story.title,
            effort: story.effort
        });
    }

    blockStory(storyId, reason) {
        const story = this.getStory(storyId);

        requireText(reason, 'Block reason');

        if (
            story.state !== StoryState.ACTIVE &&
            story.state !== StoryState.REVIEW
        ) {
            throw new TransitionError('Story cannot be blocked.');
        }

        story.state = StoryState.BLOCKED;

        this.emitEvent('story.blocked', {
            storyId,
            reason
        });
    }

    unblockStory(storyId) {
        const story = this.getStory(storyId);

        if (story.state !== StoryState.BLOCKED) {
            throw new TransitionError('Story is not blocked.');
        }

        story.state = StoryState.ACTIVE;

        this.emitEvent('story.unblocked', {
            storyId
        });
    }

    recordCustomerFeedback(sprintId, message) {
        const sprint = this.getSprint(sprintId);

        requireText(message, 'Customer feedback');

        if (sprint.state !== SprintState.ACTIVE) {
            throw new TransitionError(
                'Feedback must be associated with an active sprint.'
            );
        }

        const item = Object.freeze({
            sprintId,
            message: message.trim(),
            receivedAt: new Date().toISOString()
        });

        sprint.feedback.push(item);
        this.feedback.push(item);

        this.emitEvent('customer.feedback', item);
    }

    async executeDailyCoordination(updates) {
        /*
         * Serialize concurrent coordination requests.
         * This prevents overlapping updates from silently changing
         * the same story state.
         */
        const operation = this.processing.then(async () => {
            if (!Array.isArray(updates)) {
                throw new ValidationError('Updates must be an array.');
            }

            for (const update of updates) {
                const story = this.getStory(update.storyId);

                requireText(update.progress, 'Progress');

                this.emitEvent('daily.update', {
                    storyId: story.id,
                    assignee: story.assignee,
                    progress: update.progress,
                    blocker: update.blocker || null
                });

                if (update.blocker) {
                    this.blockStory(story.id, update.blocker);
                }
            }
        });

        // Keep the queue usable even when one operation fails.
        this.processing = operation.catch(() => undefined);

        return operation;
    }

    completeSprint(sprintId) {
        const sprint = this.getSprint(sprintId);

        if (sprint.state !== SprintState.ACTIVE) {
            throw new TransitionError('Sprint is not active.');
        }

        const stories = sprint.storyIds.map(
            id => this.getStory(id)
        );

        const completed = stories.filter(
            s => s.state === StoryState.DONE
        );

        const incomplete = stories.filter(
            s => s.state !== StoryState.DONE
        );

        for (const story of incomplete) {
            story.state = StoryState.BACKLOG;
            story.assignee = null;
        }

        sprint.state = SprintState.COMPLETED;

        const committedPoints = stories.reduce(
            (sum, story) => sum + story.effort,
            0
        );

        const completedPoints = completed.reduce(
            (sum, story) => sum + story.effort,
            0
        );

        const result = Object.freeze({
            sprint: sprint.name,
            committedPoints,
            completedPoints,
            completionRate: completed.length / stories.length * 100,
            incompleteStories: incomplete.map(s => s.title)
        });

        this.emitEvent('sprint.completed', result);

        return result;
    }

    addRetrospectiveAction(description, owner) {
        requireText(description, 'Improvement description');

        if (!this.team.hasMember(owner)) {
            throw new ValidationError('Unknown improvement owner.');
        }

        const action = {
            id: randomUUID(),
            description,
            owner,
            completed: false
        };

        this.retrospectiveActions.push(action);

        this.emitEvent('retrospective.action', action);

        return action.id;
    }

    completeRetrospectiveAction(actionId) {
        const action = this.retrospectiveActions.find(
            item => item.id === actionId
        );

        if (!action) {
            throw new ValidationError('Unknown improvement action.');
        }

        action.completed = true;

        this.emitEvent('retrospective.completed', {
            actionId
        });
    }

    getVelocity(lastCount = 3) {
        requirePositiveInteger(lastCount, 'Sprint count');

        const completed = [...this.sprints.values()]
            .filter(s => s.state === SprintState.COMPLETED)
            .slice(-lastCount);

        if (completed.length === 0) {
            return 0;
        }

        const values = completed.map(sprint =>
            sprint.storyIds.reduce((sum, id) => {
                const story = this.getStory(id);

                return sum + (
                    story.state === StoryState.DONE
                        ? story.effort
                        : 0
                );
            }, 0)
        );

        return values.reduce((a, b) => a + b, 0) / values.length;
    }

    getReport() {
        const stories = [...this.backlog.values()];

        return {
            project: this.name,
            customer: this.customer,
            backlogItems: stories.length,
            completedItems: stories.filter(
                s => s.state === StoryState.DONE
            ).length,
            activeItems: stories.filter(
                s => s.state === StoryState.ACTIVE
            ).length,
            blockedItems: stories.filter(
                s => s.state === StoryState.BLOCKED
            ).length,
            customerFeedbackCount: this.feedback.length,
            averageVelocity: this.getVelocity(),
            retrospectiveActions: this.retrospectiveActions.length,
            events: this.events.length
        };
    }

    getStory(id) {
        const story = this.backlog.get(id);

        if (!story) {
            throw new ValidationError(`Unknown story: ${id}`);
        }

        return story;
    }

    getSprint(id) {
        const sprint = this.sprints.get(id);

        if (!sprint) {
            throw new ValidationError(`Unknown sprint: ${id}`);
        }

        return sprint;
    }

    async saveReport(filename = 'agile-report.json') {
        if (path.basename(filename) !== 'agile-report.json') {
            throw new ValidationError('Unexpected report filename.');
        }

        const destination = path.resolve(filename);
        const temporary = `${destination}.${randomUUID()}.tmp`;

        const data = {
            report: this.getReport(),
            events: this.events,
            feedback: this.feedback,
            retrospectiveActions: this.retrospectiveActions
        };

        try {
            await fs.writeFile(
                temporary,
                JSON.stringify(data, null, 2),
                { encoding: 'utf8', flag: 'wx', mode: 0o600 }
            );

            await fs.rename(temporary, destination);
        } catch (error) {
            await fs.rm(temporary, { force: true }).catch(() => {});

            throw new AgileError(
                `Unable to save report: ${error.message}`
            );
        }
    }
}

async function demonstrateAgile() {
    const team = new AgileTeam([
        { name: 'Asha', role: 'Developer', capacity: 12 },
        { name: 'Rahul', role: 'Tester', capacity: 8 },
        { name: 'Meera', role: 'Designer', capacity: 5 }
    ]);

    const project = new AgileProject(
        'Digital Banking Platform',
        'Banking Customer',
        team
    );

    project.on('story.completed', event => {
        console.log('DELIVERY EVENT:', event.payload.title);
    });

    project.on('customer.feedback', event => {
        console.log('CUSTOMER FEEDBACK:', event.payload.message);
    });

    const stories = [
        new UserStory({
            title: 'Secure Login',
            description: 'Build secure authentication.',
            value: 95,
            effort: 5,
            priority: Priority.CRITICAL,
            criteria: ['Login works', 'Invalid credentials rejected']
        }),
        new UserStory({
            title: 'Account Dashboard',
            description: 'Display account information.',
            value: 85,
            effort: 8,
            priority: Priority.HIGH,
            criteria: ['Balances displayed', 'Transactions displayed']
        }),
        new UserStory({
            title: 'Transaction Export',
            description: 'Export account transactions.',
            value: 65,
            effort: 5,
            priority: Priority.MEDIUM,
            criteria: ['CSV export available']
        })
    ];

    stories.forEach(story => project.addStory(story));

    const sprint = project.createSprint(
        'Sprint 1',
        'Deliver authentication and account visibility.',
        new Date(),
        14
    );

    const selected = project.prioritizeBacklog()
        .slice(0, 2)
        .map(story => story.id);

    project.planSprint(sprint.id, selected);
    project.startSprint(sprint.id);

    for (const id of selected) {
        project.startStory(id, 'Asha');

        const story = project.getStory(id);

        await project.executeDailyCoordination([
            {
                storyId: id,
                progress: 'Implementation and automated testing progressing.'
            }
        ]);

        project.submitForReview(id);

        project.completeStory(
            id,
            Object.fromEntries(
                story.criteria.map(criterion => [criterion, true])
            )
        );
    }

    project.recordCustomerFeedback(
        sprint.id,
        'Customers requested clearer transaction descriptions.'
    );

    const result = project.completeSprint(sprint.id);

    project.addRetrospectiveAction(
        'Improve acceptance criteria before sprint planning.',
        'Rahul'
    );

    console.log('\nSPRINT RESULT');
    console.log(result);

    console.log('\nPROJECT REPORT');
    console.log(project.getReport());

    await project.saveReport();
}

async function main() {
    try {
        await demonstrateAgile();
    } catch (error) {
        console.error(`${error.name}: ${error.message}`);
        process.exitCode = 1;
    }
}

if (require.main === module) {
    main();
}

module.exports = {
    AgileProject,
    AgileTeam,
    AgileSprint,
    UserStory,
    Priority,
    StoryState,
    SprintState,
    ValidationError,
    TransitionError
};
