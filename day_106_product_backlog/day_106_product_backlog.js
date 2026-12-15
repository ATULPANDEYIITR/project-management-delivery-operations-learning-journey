"use strict";

/*
 * Product Backlog Management System
 * Requires Node.js 18 or later.
 */

const fs = require("node:fs");
const readline = require("node:readline");

const PRIORITIES = ["critical", "high", "medium", "low"];

const STATUSES = [
    "new",
    "refined",
    "ready",
    "in_progress",
    "done"
];

const TRANSITIONS = {
    new: ["refined"],
    refined: ["ready", "new"],
    ready: ["in_progress", "new"],
    in_progress: ["done", "ready"],
    done: []
};

class ProductBacklog {
    constructor(file = "product_backlog.json") {
        this.file = file;
        this.items = new Map();
        this.nextId = 1;
        this.load();
    }

    validateText(value, field, maximum = 2000) {
        if (typeof value !== "string") {
            throw new Error(`${field} must be text.`);
        }

        const normalized = value.trim();

        if (
            normalized.length === 0 ||
            normalized.length > maximum ||
            /[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/.test(normalized)
        ) {
            throw new Error(`${field} contains invalid text.`);
        }

        return normalized;
    }

    load() {
        if (!fs.existsSync(this.file)) return;

        try {
            const content = fs.readFileSync(this.file, "utf8");
            const data = JSON.parse(content);

            if (!data || !Array.isArray(data.items)) {
                throw new Error("Invalid backlog file structure.");
            }

            const loaded = new Map();

            for (const item of data.items) {
                if (
                    !Number.isSafeInteger(item.id) ||
                    item.id <= 0 ||
                    loaded.has(item.id) ||
                    typeof item.title !== "string" ||
                    typeof item.description !== "string" ||
                    !PRIORITIES.includes(item.priority) ||
                    !STATUSES.includes(item.status) ||
                    !Number.isInteger(item.storyPoints) ||
                    item.storyPoints < 0 ||
                    item.storyPoints > 1000 ||
                    !(item.assignee === null || typeof item.assignee === "string") ||
                    !(item.sprint === null || typeof item.sprint === "string")
                ) {
                    throw new Error("Invalid backlog record.");
                }

                this.validateText(item.title, "Title", 150);
                this.validateText(item.description, "Description");
                if (item.assignee !== null) {
                    this.validateText(item.assignee, "Assignee", 100);
                }
                if (item.sprint !== null) {
                    this.validateText(item.sprint, "Sprint", 100);
                }

                loaded.set(item.id, { ...item });
            }

            this.items = loaded;
            this.nextId = Math.max(0, ...loaded.keys()) + 1;

        } catch (error) {
            throw new Error(`Unable to load backlog: ${error.message}`);
        }
    }

    save() {
        const data = {
            items: [...this.items.values()]
        };

        const temporary = `${this.file}.tmp`;

        try {
            const descriptor = fs.openSync(temporary, "w", 0o600);

            try {
                fs.writeFileSync(
                    descriptor,
                    JSON.stringify(data, null, 4),
                    "utf8"
                );
                fs.fsyncSync(descriptor);
            } finally {
                fs.closeSync(descriptor);
            }

            fs.renameSync(temporary, this.file);

        } catch (error) {
            if (fs.existsSync(temporary)) {
                fs.unlinkSync(temporary);
            }

            throw new Error(`Unable to save backlog: ${error.message}`);
        }
    }

    addItem(title, description, priority, storyPoints) {
        title = this.validateText(title, "Title", 150);
        description = this.validateText(description, "Description");

        priority = priority.toLowerCase();

        if (!PRIORITIES.includes(priority)) {
            throw new Error("Invalid priority.");
        }

        if (
            !Number.isInteger(storyPoints) ||
            storyPoints < 0 ||
            storyPoints > 1000
        ) {
            throw new Error("Story points must be between 0 and 1000.");
        }

        const item = {
            id: this.nextId,
            title,
            description,
            priority,
            status: "new",
            storyPoints,
            assignee: null,
            sprint: null
        };

        this.items.set(item.id, item);
        this.nextId++;

        try {
            this.save();
        } catch (error) {
            this.items.delete(item.id);
            this.nextId--;
            throw error;
        }

        return item;
    }

    getItem(id) {
        if (!Number.isSafeInteger(id) || id <= 0) {
            throw new Error("Invalid item ID.");
        }

        const item = this.items.get(id);

        if (!item) {
            throw new Error("Backlog item not found.");
        }

        return item;
    }

    updateStatus(id, status) {
        const item = this.getItem(id);
        status = status.toLowerCase();

        if (!STATUSES.includes(status)) {
            throw new Error("Invalid status.");
        }

        if (
            status !== item.status &&
            !TRANSITIONS[item.status].includes(status)
        ) {
            throw new Error("Invalid status transition.");
        }

        const previous = item.status;
        item.status = status;

        try {
            this.save();
        } catch (error) {
            item.status = previous;
            throw error;
        }

        return item;
    }

    updatePriority(id, priority) {
        const item = this.getItem(id);
        priority = priority.toLowerCase();

        if (!PRIORITIES.includes(priority)) {
            throw new Error("Invalid priority.");
        }

        const previous = item.priority;
        item.priority = priority;

        try {
            this.save();
        } catch (error) {
            item.priority = previous;
            throw error;
        }

        return item;
    }

    assignItem(id, assignee) {
        const item = this.getItem(id);
        const value = this.validateText(assignee, "Assignee", 100);
        const previous = item.assignee;

        item.assignee = value;

        try {
            this.save();
        } catch (error) {
            item.assignee = previous;
            throw error;
        }

        return item;
    }

    addToSprint(id, sprint) {
        const item = this.getItem(id);

        if (!["ready", "in_progress"].includes(item.status)) {
            throw new Error("Only ready or in-progress items can enter a sprint.");
        }

        const value = this.validateText(sprint, "Sprint", 100);
        const previous = item.sprint;

        item.sprint = value;

        try {
            this.save();
        } catch (error) {
            item.sprint = previous;
            throw error;
        }

        return item;
    }

    removeItem(id) {
        const item = this.getItem(id);

        this.items.delete(id);

        try {
            this.save();
        } catch (error) {
            this.items.set(id, item);
            throw error;
        }

        return item;
    }

    listItems(status = null, priority = null) {
        let results = [...this.items.values()];

        if (status !== null) {
            if (!STATUSES.includes(status)) {
                throw new Error("Invalid status filter.");
            }

            results = results.filter(item => item.status === status);
        }

        if (priority !== null) {
            if (!PRIORITIES.includes(priority)) {
                throw new Error("Invalid priority filter.");
            }

            results = results.filter(item => item.priority === priority);
        }

        const order = {
            critical: 0,
            high: 1,
            medium: 2,
            low: 3
        };

        return results.sort(
            (a, b) =>
                order[a.priority] - order[b.priority] ||
                a.id - b.id
        );
    }

    report() {
        const items = [...this.items.values()];

        const totalPoints = items.reduce(
            (sum, item) => sum + item.storyPoints,
            0
        );

        const completedPoints = items
            .filter(item => item.status === "done")
            .reduce((sum, item) => sum + item.storyPoints, 0);

        return {
            totalItems: items.length,
            completedItems: items.filter(
                item => item.status === "done"
            ).length,
            totalStoryPoints: totalPoints,
            completedStoryPoints: completedPoints,
            remainingStoryPoints: totalPoints - completedPoints
        };
    }
}

function displayItem(item) {
    console.log(JSON.stringify(item, null, 4));
}

async function main() {
    const backlog = new ProductBacklog();

    const rl = readline.createInterface({
        input: process.stdin,
        output: process.stdout
    });

    const ask = question =>
        new Promise(resolve => rl.question(question, resolve));

    try {
        while (true) {
            console.log(`
===== PRODUCT BACKLOG MANAGEMENT =====
1. Add backlog item
2. List backlog
3. Update status
4. Update priority
5. Assign item
6. Add item to sprint
7. Remove item
8. View report
9. Exit
`);

            const choice = (await ask("Select option: ")).trim();

            try {
                let item;
                let id;

                switch (choice) {
                    case "1":
                        item = backlog.addItem(
                            await ask("Title: "),
                            await ask("Description: "),
                            await ask("Priority: "),
                            Number(await ask("Story points: "))
                        );
                        displayItem(item);
                        break;

                    case "2":
                        backlog.listItems().forEach(displayItem);
                        break;

                    case "3":
                        id = Number(await ask("Item ID: "));
                        item = backlog.updateStatus(
                            id,
                            (await ask("New status: ")).trim()
                        );
                        displayItem(item);
                        break;

                    case "4":
                        id = Number(await ask("Item ID: "));
                        item = backlog.updatePriority(
                            id,
                            (await ask("New priority: ")).trim()
                        );
                        displayItem(item);
                        break;

                    case "5":
                        id = Number(await ask("Item ID: "));
                        item = backlog.assignItem(
                            id,
                            await ask("Assignee: ")
                        );
                        displayItem(item);
                        break;

                    case "6":
                        id = Number(await ask("Item ID: "));
                        item = backlog.addToSprint(
                            id,
                            await ask("Sprint name: ")
                        );
                        displayItem(item);
                        break;

                    case "7":
                        id = Number(await ask("Item ID: "));
                        displayItem(backlog.removeItem(id));
                        break;

                    case "8":
                        console.log(JSON.stringify(backlog.report(), null, 4));
                        break;

                    case "9":
                        console.log("Exiting backlog manager.");
                        return;

                    default:
                        console.log("Invalid menu option.");
                }

            } catch (error) {
                console.error(`Error: ${error.message}`);
            }
        }
    } finally {
        rl.close();
    }
}

main().catch(error => {
    console.error(error.message);
    process.exitCode = 1;
});
