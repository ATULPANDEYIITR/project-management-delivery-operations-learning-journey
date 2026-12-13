"use strict";

/**
 * Understanding Scrum Roles
 * Independent Scrum accountability reference and quiz application.
 *
 * Requirements: Node.js 18+
 * No external dependencies.
 */

const readline = require("node:readline");

const ACCOUNTABILITIES = Object.freeze({
    product_owner: {
        name: "Product Owner",
        purpose:
            "Maximize the value of the product resulting from the Scrum Team's work.",
        responsibilities: [
            "Develop and communicate the Product Goal.",
            "Create and clearly communicate Product Backlog items.",
            "Order Product Backlog items.",
            "Ensure the Product Backlog is transparent and understood.",
            "Represent product value and stakeholder needs."
        ],
        decisions: [
            "Product Goal",
            "Product Backlog ordering",
            "Product priorities"
        ],
        boundaries: [
            "Does not independently assign tasks to Developers.",
            "Does not dictate how Developers implement work.",
            "Remains accountable for Product Backlog management."
        ]
    },

    scrum_master: {
        name: "Scrum Master",
        purpose:
            "Establish Scrum as defined in the Scrum Guide and improve Scrum Team effectiveness.",
        responsibilities: [
            "Coach team members in self-management and cross-functionality.",
            "Help establish effective Scrum practices.",
            "Remove or facilitate the removal of impediments.",
            "Ensure Scrum events are productive and effective.",
            "Support Product Backlog management.",
            "Help the organization adopt Scrum."
        ],
        decisions: [
            "Facilitation approaches",
            "Coaching interventions",
            "Impediment removal strategies",
            "Ways to improve Scrum effectiveness"
        ],
        boundaries: [
            "Is not the team's traditional project manager.",
            "Does not assign tasks to Developers.",
            "Does not own the Product Backlog.",
            "Does not replace Product Owner accountability."
        ]
    },

    developers: {
        name: "Developers",
        purpose: "Create a usable Increment every Sprint.",
        responsibilities: [
            "Create a plan for the Sprint through the Sprint Backlog.",
            "Ensure quality by adhering to the Definition of Done.",
            "Adapt their plan every day toward the Sprint Goal.",
            "Hold each other accountable as professionals.",
            "Create an Increment that meets the Definition of Done.",
            "Collaborate with the Product Owner when necessary."
        ],
        decisions: [
            "How to accomplish Sprint work",
            "Technical implementation",
            "Sprint Backlog adjustments",
            "Work distribution within Developers"
        ],
        boundaries: [
            "Do not operate under a traditional task-assignment hierarchy.",
            "Do not compromise the Definition of Done.",
            "Do not allow changes to reduce Sprint Goal quality.",
            "Remain accountable for creating a usable Increment."
        ]
    }
});

const ALIASES = Object.freeze({
    "po": "product_owner",
    "product owner": "product_owner",
    "product_owner": "product_owner",
    "sm": "scrum_master",
    "scrum master": "scrum_master",
    "scrum_master": "scrum_master",
    "developer": "developers",
    "developers": "developers",
    "dev": "developers",
    "devs": "developers"
});

const QUESTIONS = [
    {
        question: "Who is accountable for maximizing product value?",
        options: ["A. Scrum Master", "B. Product Owner", "C. Developers"],
        answer: "B",
        explanation:
            "The Product Owner is accountable for maximizing product value."
    },
    {
        question: "Who establishes Scrum as defined in the Scrum Guide?",
        options: ["A. Scrum Master", "B. Product Owner", "C. Developers"],
        answer: "A",
        explanation:
            "The Scrum Master is accountable for establishing Scrum."
    },
    {
        question: "Who creates the Sprint Backlog plan?",
        options: ["A. Product Owner", "B. Scrum Master", "C. Developers"],
        answer: "C",
        explanation: "Developers create the Sprint Backlog plan."
    },
    {
        question: "Who is accountable for Product Backlog management?",
        options: ["A. Product Owner", "B. Scrum Master", "C. Stakeholders"],
        answer: "A",
        explanation:
            "The Product Owner is accountable for Product Backlog management."
    },
    {
        question: "Who adheres to the Definition of Done?",
        options: ["A. Product Owner only", "B. Scrum Master only", "C. Developers"],
        answer: "C",
        explanation: "Developers adhere to the Definition of Done."
    }
];

function normalizeRole(input) {
    if (typeof input !== "string" || input.trim().length === 0) {
        throw new Error("A valid Scrum accountability must be supplied.");
    }

    const normalized = input.trim().toLowerCase().replace(/-/g, " ").replace(/\s+/g, " ");
    const key = ALIASES[normalized];

    if (!key) {
        throw new Error(
            "Invalid role. Choose Product Owner, Scrum Master, or Developers."
        );
    }

    return key;
}

function printSection(title, items) {
    console.log(`\n${title}:`);

    for (const item of items) {
        console.log(`  - ${item}`);
    }
}

function displayRole(accountability) {
    console.log("\n" + "=".repeat(65));
    console.log(`ACCOUNTABILITY: ${accountability.name}`);
    console.log("=".repeat(65));

    console.log(`\nPurpose:\n${accountability.purpose}`);

    printSection("Responsibilities", accountability.responsibilities);
    printSection("Key Decisions and Areas of Ownership", accountability.decisions);
    printSection("Boundaries and Misconceptions", accountability.boundaries);
}

function displayAll() {
    for (const accountability of Object.values(ACCOUNTABILITIES)) {
        displayRole(accountability);
    }
}

function compareRoles() {
    const headers = [
        "Area",
        "Product Owner",
        "Scrum Master",
        "Developers"
    ];

    const rows = [
        ["Primary focus", "Product value", "Scrum effectiveness", "Usable Increment"],
        ["Main accountability", "Product Backlog", "Scrum framework", "Sprint work"],
        ["Product Goal", "Develops and communicates", "Coaches and supports", "Works toward it"],
        ["Sprint Backlog", "Collaborates", "Facilitates when needed", "Creates and adapts"],
        ["Definition of Done", "Understands", "Supports adherence", "Adheres"]
    ];

    console.log("\nSCRUM ACCOUNTABILITY COMPARISON");
    console.log("=".repeat(95));

    const widths = [22, 22, 22, 22];

    console.log(headers.map((h, i) => h.padEnd(widths[i])).join(" | "));
    console.log("-".repeat(95));

    for (const row of rows) {
        console.log(row.map((v, i) => v.padEnd(widths[i])).join(" | "));
    }
}

function askQuestion(rl, prompt) {
    return new Promise((resolve, reject) => {
        rl.question(prompt, (answer) => {
            resolve(answer);
        });

        rl.once("close", () => {
            reject(new Error("Input stream closed."));
        });
    });
}

async function runQuiz() {
    const rl = readline.createInterface({
        input: process.stdin,
        output: process.stdout
    });

    let score = 0;

    try {
        console.log("\nSCRUM ROLES KNOWLEDGE QUIZ");
        console.log("=".repeat(50));

        for (let i = 0; i < QUESTIONS.length; i++) {
            const question = QUESTIONS[i];

            console.log(`\nQuestion ${i + 1}: ${question.question}`);

            for (const option of question.options) {
                console.log(`  ${option}`);
            }

            let answer;

            while (true) {
                answer = (await askQuestion(rl, "Your answer (A/B/C): "))
                    .trim()
                    .toUpperCase();

                if (["A", "B", "C"].includes(answer)) {
                    break;
                }

                console.log("Invalid answer. Enter A, B, or C.");
            }

            if (answer === question.answer) {
                score++;
                console.log("Correct!");
            } else {
                console.log(`Incorrect. Correct answer: ${question.answer}`);
            }

            console.log(question.explanation);
        }

        const percentage = (score / QUESTIONS.length) * 100;

        console.log("\nQUIZ RESULTS");
        console.log("=".repeat(50));
        console.log(`Correct answers: ${score}/${QUESTIONS.length}`);
        console.log(`Score: ${percentage.toFixed(1)}%`);

        if (percentage === 100) {
            console.log("Excellent understanding of Scrum accountabilities!");
        } else if (percentage >= 60) {
            console.log("Good progress. Review the missed questions.");
        } else {
            console.log("Review Scrum accountabilities and try again.");
        }
    } finally {
        rl.close();
    }
}

async function main() {
    const command = process.argv[2] || "all";

    try {
        const normalized = command.trim().toLowerCase();

        if (normalized === "all") {
            displayAll();
        } else if (normalized === "compare") {
            compareRoles();
        } else if (normalized === "quiz") {
            await runQuiz();
        } else {
            const key = normalizeRole(command);
            displayRole(ACCOUNTABILITIES[key]);
        }
    } catch (error) {
        console.error(`Error: ${error.message}`);
        process.exitCode = 2;
    }
}

process.on("SIGINT", () => {
    console.error("\nOperation cancelled.");
    process.exit(130);
});

main().catch((error) => {
    console.error(`Unexpected error: ${error.message}`);
    process.exitCode = 1;
});
