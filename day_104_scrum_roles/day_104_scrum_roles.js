"use strict";

/**
 * Scrum Events Learning Toolkit
 * JavaScript implementation.
 *
 * Run: node scrum_events.js
 *
 * Features:
 * - Scrum event reference guide
 * - Event timeboxes and responsibilities
 * - Interactive knowledge assessment
 * - Input validation and error handling
 */

const readline = require("node:readline");

const events = Object.freeze([
    {
        name: "Sprint",
        purpose: "Create a valuable, usable product Increment.",
        participants: "Scrum Team",
        timebox: "One month or less",
        questions: "Why is this Sprint valuable? What can be delivered?",
        outcome: "A usable Increment meeting the Definition of Done."
    },
    {
        name: "Sprint Planning",
        purpose: "Establish the work and approach for the upcoming Sprint.",
        participants: "Entire Scrum Team",
        timebox: "Maximum 8 hours for a one-month Sprint",
        questions:
            "Why is this Sprint valuable? What can be done? How will the work be done?",
        outcome: "Sprint Goal and Sprint Backlog."
    },
    {
        name: "Daily Scrum",
        purpose: "Inspect progress toward the Sprint Goal and adapt the Sprint Backlog.",
        participants: "Developers",
        timebox: "15 minutes",
        questions: "How are we progressing toward the Sprint Goal?",
        outcome: "An actionable plan for the next working day."
    },
    {
        name: "Sprint Review",
        purpose: "Inspect the Sprint outcome and determine future adaptations.",
        participants: "Scrum Team and key stakeholders",
        timebox: "Maximum 4 hours for a one-month Sprint",
        questions: "What was accomplished? What has changed? What should happen next?",
        outcome: "Adapted Product Backlog and future direction."
    },
    {
        name: "Sprint Retrospective",
        purpose: "Plan ways to increase quality and effectiveness.",
        participants: "Scrum Team",
        timebox: "Maximum 3 hours for a one-month Sprint",
        questions: "What went well? What problems occurred? How can we improve?",
        outcome: "Improvement actions for the next Sprint."
    }
]);

const questions = Object.freeze([
    {
        prompt: "Which event establishes the Sprint Goal?",
        options: [
            "Daily Scrum",
            "Sprint Planning",
            "Sprint Review",
            "Sprint Retrospective"
        ],
        answer: 1,
        explanation: "Sprint Planning establishes the Sprint Goal."
    },
    {
        prompt: "What is the Daily Scrum timebox?",
        options: ["15 minutes", "30 minutes", "1 hour", "2 hours"],
        answer: 0,
        explanation: "The Daily Scrum is a 15-minute event."
    },
    {
        prompt: "Who participates in the Daily Scrum?",
        options: [
            "Product Owner only",
            "Scrum Master only",
            "Developers",
            "External stakeholders"
        ],
        answer: 2,
        explanation: "The Daily Scrum is an event for Developers."
    },
    {
        prompt: "Which event involves key stakeholders?",
        options: [
            "Sprint Planning",
            "Daily Scrum",
            "Sprint Review",
            "Sprint Retrospective"
        ],
        answer: 2,
        explanation: "The Sprint Review includes key stakeholders."
    },
    {
        prompt: "Which event focuses on team improvement?",
        options: [
            "Sprint",
            "Sprint Retrospective",
            "Sprint Review",
            "Daily Scrum"
        ],
        answer: 1,
        explanation: "The Sprint Retrospective improves quality and effectiveness."
    },
    {
        prompt: "What is the maximum Sprint duration?",
        options: ["One week", "Two weeks", "One month", "Three months"],
        answer: 2,
        explanation: "A Sprint is one month or less."
    },
    {
        prompt: "Which is an ongoing activity, not a formal Scrum event?",
        options: [
            "Sprint Review",
            "Product Backlog Refinement",
            "Daily Scrum",
            "Sprint Planning"
        ],
        answer: 1,
        explanation: "Product Backlog Refinement is an ongoing activity."
    }
]);

const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
    terminal: Boolean(process.stdin.isTTY)
});

function ask(prompt) {
    return new Promise((resolve, reject) => {
        if (rl.closed) {
            reject(new Error("Input interface is closed."));
            return;
        }

        rl.question(prompt, resolve);
    });
}

function displayEvents() {
    console.log("\n" + "=".repeat(75));
    console.log("SCRUM EVENTS REFERENCE GUIDE");
    console.log("=".repeat(75));

    events.forEach((event, index) => {
        console.log(`\n${index + 1}. ${event.name}`);
        console.log(`Purpose      : ${event.purpose}`);
        console.log(`Participants : ${event.participants}`);
        console.log(`Timebox      : ${event.timebox}`);
        console.log(`Key Questions: ${event.questions}`);
        console.log(`Outcome      : ${event.outcome}`);
    });

    console.log("\nProduct Backlog Refinement is an ongoing activity,");
    console.log("not one of the five formal Scrum events.");
}

function displaySummary() {
    console.log("\nSCRUM EVENT SUMMARY");

    events.forEach((event, index) => {
        console.log(`${index + 1}. ${event.name}: ${event.purpose}`);
    });
}

async function runQuiz() {
    let score = 0;

    console.log("\n" + "=".repeat(75));
    console.log("SCRUM KNOWLEDGE QUIZ");
    console.log("=".repeat(75));

    for (let i = 0; i < questions.length; i++) {
        const question = questions[i];

        console.log(`\nQuestion ${i + 1}/${questions.length}`);
        console.log(question.prompt);

        question.options.forEach((option, index) => {
            console.log(`${index + 1}. ${option}`);
        });

        let selected;

        while (true) {
            const raw = (await ask("Enter your answer (1-4): ")).trim();

            if (!/^[1-4]$/.test(raw)) {
                console.log("Invalid input. Enter a number between 1 and 4.");
                continue;
            }

            selected = Number(raw) - 1;
            break;
        }

        if (selected === question.answer) {
            score++;
            console.log("Correct!");
        } else {
            console.log(
                `Incorrect. Correct answer: ${question.options[question.answer]}`
            );
        }

        console.log(`Explanation: ${question.explanation}`);
    }

    const percentage = (score / questions.length) * 100;

    console.log("\nQUIZ RESULTS");
    console.log(`Correct answers: ${score}/${questions.length}`);
    console.log(`Incorrect: ${questions.length - score}`);
    console.log(`Percentage: ${percentage.toFixed(2)}%`);

    if (percentage >= 80) {
        console.log("Assessment: Excellent understanding!");
    } else if (percentage >= 60) {
        console.log("Assessment: Good understanding. Review some concepts.");
    } else {
        console.log("Assessment: Review the guide and try again.");
    }
}

async function main() {
    console.log("\nWELCOME TO THE SCRUM EVENTS LEARNING TOOLKIT");

    try {
        while (true) {
            console.log("\nMAIN MENU");
            console.log("1. View Scrum Events");
            console.log("2. Take Scrum Knowledge Quiz");
            console.log("3. View Event Summary");
            console.log("4. Exit");

            const choice = (await ask("Choose an option (1-4): ")).trim();

            switch (choice) {
                case "1":
                    displayEvents();
                    break;

                case "2":
                    await runQuiz();
                    break;

                case "3":
                    displaySummary();
                    break;

                case "4":
                    console.log("Thank you for learning Scrum!");
                    return;

                default:
                    console.log("Invalid selection. Choose 1, 2, 3, or 4.");
            }
        }
    } finally {
        rl.close();
    }
}

main().catch((error) => {
    console.error(`Application error: ${error.message}`);
    rl.close();
    process.exitCode = 1;
});
