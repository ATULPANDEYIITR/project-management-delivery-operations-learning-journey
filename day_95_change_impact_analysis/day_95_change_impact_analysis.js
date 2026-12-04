"use strict";

/**
 * Event-driven Change Impact Analysis.
 *
 * Models dependency propagation, change events, asynchronous
 * validation tasks, risk prioritization, and analysis snapshots.
 *
 * Runtime: Node.js 18+
 */

const { EventEmitter } = require("node:events");
const { randomUUID } = require("node:crypto");

const Criticality = Object.freeze({
    LOW: "LOW",
    MEDIUM: "MEDIUM",
    HIGH: "HIGH",
    CRITICAL: "CRITICAL"
});

const ChangeType = Object.freeze({
    CODE: "CODE",
    DATABASE: "DATABASE",
    API: "API",
    INFRASTRUCTURE: "INFRASTRUCTURE",
    SECURITY: "SECURITY",
    CONFIGURATION: "CONFIGURATION"
});

const ImpactLevel = Object.freeze({
    LOW: "LOW",
    MEDIUM: "MEDIUM",
    HIGH: "HIGH",
    CRITICAL: "CRITICAL"
});

const VALID_CRITICALITIES = new Set(Object.values(Criticality));
const VALID_CHANGE_TYPES = new Set(Object.values(ChangeType));

class ValidationError extends Error {
    constructor(message) {
        super(message);
        this.name = "ValidationError";
    }
}

class DependencyGraph {
    #components = new Map();
    #reverse = new Map();

    addComponent(component) {
        const {
            id, name, criticality, owner, dependencies = []
        } = component;

        if (!id || typeof id !== "string") {
            throw new ValidationError("Invalid component ID");
        }

        if (!name || !owner) {
            throw new ValidationError(
                "Component name and owner are required"
            );
        }

        if (!VALID_CRITICALITIES.has(criticality)) {
            throw new ValidationError("Invalid criticality");
        }

        if (this.#components.has(id)) {
            throw new ValidationError(`Duplicate component: ${id}`);
        }

        if (!Array.isArray(dependencies)) {
            throw new ValidationError("Dependencies must be an array");
        }

        this.#components.set(id, Object.freeze({
            id,
            name,
            criticality,
            owner,
            dependencies: Object.freeze([...new Set(dependencies)]),
            recoveryHours: component.recoveryHours ?? 1
        }));
    }

    build() {
        this.#reverse.clear();

        for (const [id, component] of this.#components) {
            for (const dependency of component.dependencies) {
                if (!this.#components.has(dependency)) {
                    throw new ValidationError(
                        `${id} references unknown dependency ${dependency}`
                    );
                }

                if (!this.#reverse.has(dependency)) {
                    this.#reverse.set(dependency, new Set());
                }

                this.#reverse.get(dependency).add(id);
            }
        }

        this.#validateCycles();
    }

    #validateCycles() {
        const visited = new Set();
        const active = new Set();

        const visit = (id) => {
            if (active.has(id)) {
                throw new ValidationError(
                    `Circular dependency at ${id}`
                );
            }

            if (visited.has(id)) return;

            active.add(id);

            for (const dependency of this.#components.get(id).dependencies) {
                visit(dependency);
            }

            active.delete(id);
            visited.add(id);
        };

        for (const id of this.#components.keys()) {
            visit(id);
        }
    }

    get(id) {
        return this.#components.get(id);
    }

    get size() {
        return this.#components.size;
    }

    calculateAffected(changedIds) {
        const distance = new Map();
        const queue = [];

        for (const id of changedIds) {
            if (!this.#components.has(id)) {
                throw new ValidationError(
                    `Unknown component: ${id}`
                );
            }

            distance.set(id, 0);
            queue.push(id);
        }

        // Breadth-first traversal computes the shortest dependency distance.
        let head = 0;

        while (head < queue.length) {
            const current = queue[head++];
            const nextDistance = distance.get(current) + 1;

            for (const dependent of this.#reverse.get(current) ?? []) {
                if (!distance.has(dependent)) {
                    distance.set(dependent, nextDistance);
                    queue.push(dependent);
                }
            }
        }

        return distance;
    }
}

class RiskPolicy {
    static weights = Object.freeze({
        LOW: 1,
        MEDIUM: 1.5,
        HIGH: 2,
        CRITICAL: 3
    });

    static evaluate(change, component, distance) {
        const sensitive = new Set([
            ChangeType.DATABASE,
            ChangeType.SECURITY
        ]);

        const categoryFactor = sensitive.has(change.type) ? 1.2 : 1;
        const breakingFactor = change.breaking ? 1.25 : 1;
        const proximity = 1 / (1 + distance);

        const score = Math.min(
            100,
            change.severity *
            10 *
            change.probability *
            RiskPolicy.weights[component.criticality] *
            categoryFactor *
            breakingFactor *
            proximity
        );

        let level = "LOW";

        if (score >= 70) level = "CRITICAL";
        else if (score >= 45) level = "HIGH";
        else if (score >= 25) level = "MEDIUM";

        return {
            score: Number(score.toFixed(2)),
            level
        };
    }
}

class ValidationTask {
    constructor(name, affectedComponents, validator) {
        this.name = name;
        this.affectedComponents = [...affectedComponents];
        this.validator = validator;
    }

    async execute(context) {
        try {
            const passed = await this.validator(context);

            return {
                name: this.name,
                status: passed ? "PASSED" : "FAILED",
                timestamp: new Date().toISOString()
            };
        } catch (error) {
            return {
                name: this.name,
                status: "ERROR",
                error: error.message,
                timestamp: new Date().toISOString()
            };
        }
    }
}

class ChangeImpactEngine extends EventEmitter {
    #graph;
    #history = new Map();
    #tasks = [];

    constructor(graph) {
        super();
        this.#graph = graph;
    }

    registerTask(task) {
        if (!(task instanceof ValidationTask)) {
            throw new ValidationError("Invalid validation task");
        }

        this.#tasks.push(task);
    }

    validateChange(change) {
        if (!change.id || !change.description) {
            throw new ValidationError(
                "Change ID and description are required"
            );
        }

        if (!VALID_CHANGE_TYPES.has(change.type)) {
            throw new ValidationError("Unsupported change type");
        }

        if (
            !Number.isInteger(change.severity) ||
            change.severity < 1 ||
            change.severity > 10
        ) {
            throw new ValidationError(
                "Severity must be an integer from 1 to 10"
            );
        }

        if (
            typeof change.probability !== "number" ||
            !Number.isFinite(change.probability) ||
            change.probability < 0 ||
            change.probability > 1
        ) {
            throw new ValidationError(
                "Probability must be between 0 and 1"
            );
        }

        if (
            !Array.isArray(change.affectedComponents) ||
            change.affectedComponents.length === 0
        ) {
            throw new ValidationError(
                "At least one affected component is required"
            );
        }
    }

    async analyze(change) {
        this.validateChange(change);

        if (this.#history.has(change.id)) {
            throw new ValidationError(
                `Change ${change.id} has already been analyzed`
            );
        }

        const affected = this.#graph.calculateAffected(
            new Set(change.affectedComponents)
        );

        const components = [];

        for (const [id, distance] of affected) {
            const component = this.#graph.get(id);
            const risk = RiskPolicy.evaluate(
                change,
                component,
                distance
            );

            components.push({
                componentId: id,
                componentName: component.name,
                owner: component.owner,
                distance,
                ...risk
            });
        }

        components.sort((a, b) =>
            b.score - a.score ||
            a.componentId.localeCompare(b.componentId)
        );

        const context = Object.freeze({
            changeId: change.id,
            affectedComponents: components
        });

        // Independent validation tasks can execute concurrently.
        const taskResults = await Promise.all(
            this.#tasks.map(task => task.execute(context))
        );

        const report = Object.freeze({
            analysisId: randomUUID(),
            changeId: change.id,
            description: change.description,
            type: change.type,
            analyzedAt: new Date().toISOString(),
            affectedCount: components.length,
            criticalCount: components.filter(
                c => c.level === "CRITICAL"
            ).length,
            highCount: components.filter(
                c => c.level === "HIGH"
            ).length,
            components,
            validationTasks: taskResults
        });

        this.#history.set(change.id, report);

        this.emit("analysisCompleted", report);

        if (report.criticalCount > 0) {
            this.emit("criticalImpactDetected", report);
        }

        return report;
    }

    getHistory(changeId) {
        return this.#history.get(changeId) ?? null;
    }
}

function createExampleGraph() {
    const graph = new DependencyGraph();

    const definitions = [
        {
            id: "database",
            name: "Customer Database",
            criticality: "CRITICAL",
            owner: "Database Team"
        },
        {
            id: "auth",
            name: "Authentication Service",
            criticality: "CRITICAL",
            owner: "Security Team",
            dependencies: ["database"]
        },
        {
            id: "api",
            name: "Customer API",
            criticality: "HIGH",
            owner: "Backend Team",
            dependencies: ["auth", "database"]
        },
        {
            id: "billing",
            name: "Billing Service",
            criticality: "HIGH",
            owner: "Finance Technology",
            dependencies: ["api"]
        },
        {
            id: "web",
            name: "Customer Web Application",
            criticality: "MEDIUM",
            owner: "Frontend Team",
            dependencies: ["api", "auth"]
        },
        {
            id: "analytics",
            name: "Analytics Platform",
            criticality: "MEDIUM",
            owner: "Data Team",
            dependencies: ["database", "billing"]
        }
    ];

    for (const definition of definitions) {
        graph.addComponent(definition);
    }

    graph.build();
    return graph;
}

async function main() {
    const graph = createExampleGraph();
    const engine = new ChangeImpactEngine(graph);

    engine.on("criticalImpactDetected", report => {
        console.log(
            `[ALERT] ${report.criticalCount} critical impacts detected`
        );
    });

    engine.on("analysisCompleted", report => {
        console.log(
            `[EVENT] Analysis ${report.analysisId} completed`
        );
    });

    engine.registerTask(new ValidationTask(
        "API Compatibility Validation",
        ["api", "web"],
        async (context) => {
            return context.affectedComponents.some(
                c => c.componentId === "api"
            );
        }
    ));

    engine.registerTask(new ValidationTask(
        "Database Migration Review",
        ["database"],
        async (context) => {
            return context.affectedComponents.some(
                c => c.componentId === "database"
            );
        }
    ));

    const change = {
        id: "CHG-2026-101",
        description: "Breaking customer database schema modification",
        type: ChangeType.DATABASE,
        affectedComponents: ["database"],
        severity: 9,
        probability: 0.85,
        breaking: true
    };

    const report = await engine.analyze(change);

    console.log("\nCHANGE IMPACT REPORT");
    console.log("====================");
    console.log(`Change: ${report.changeId}`);
    console.log(`Affected components: ${report.affectedCount}`);

    for (const component of report.components) {
        console.log(
            `${component.componentName.padEnd(28)} ` +
            `${component.level.padEnd(10)} ` +
            `Risk: ${component.score} ` +
            `Distance: ${component.distance}`
        );
    }

    console.log("\nVALIDATION RESULTS");

    for (const task of report.validationTasks) {
        console.log(`${task.name}: ${task.status}`);
    }

    console.log(
        "\nStored analysis:",
        engine.getHistory(change.id) !== null
    );

    // Duplicate analysis must fail.
    try {
        await engine.analyze(change);
    } catch (error) {
        console.log("Expected duplicate rejection:", error.message);
    }
}

main().catch(error => {
    console.error("Impact analysis failed:", error.message);
    process.exitCode = 1;
});
