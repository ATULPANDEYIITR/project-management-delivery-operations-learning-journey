"use strict";

/*
 * SCRUM FRAMEWORK: INTRODUCTION TO SCRUM
 *
 * A searchable, interactive introduction to Scrum.
 * Requirements: Node.js 18+
 */

const readline = require("node:readline");

const concepts = [
    {
        category: "Foundation",
        name: "Scrum Framework",
        description:
            "Scrum is a lightweight framework for generating value through adaptive solutions to complex problems.",
        details:
            "Scrum uses an iterative and incremental approach based on empiricism and lean thinking."
    },
    {
        category: "Foundation",
        name: "Empiricism",
        description:
            "Knowledge comes from experience and decisions are based on observations.",
        details:
            "Empiricism is supported by transparency, inspection, and adaptation."
    },
    {
        category: "Foundation",
        name: "Transparency",
        description:
            "The process and work must be visible to those performing the work and those receiving it.",
        details:
            "Common standards and shared understanding support transparency."
    },
    {
        category: "Foundation",
        name: "Inspection",
        description:
            "Scrum artifacts and progress toward agreed goals must be inspected frequently.",
        details:
            "Inspection helps identify undesirable deviations."
    },
    {
        category: "Foundation",
        name: "Adaptation",
        description:
            "Processes and work must be adjusted when inspection identifies unacceptable deviations.",
        details:
            "Adaptation should happen as quickly as possible."
    },
    {
        category: "Accountabilities",
        name: "Product Owner",
        description:
            "The Product Owner is accountable for maximizing the value of the product.",
        details:
            "Responsibilities include developing and communicating the Product Goal, managing Product Backlog items, and ordering the Product Backlog."
    },
    {
        category: "Accountabilities",
        name: "Scrum Master",
        description:
            "The Scrum Master is accountable for establishing Scrum as defined in the Scrum Guide.",
        details:
            "The Scrum Master supports Scrum Team effectiveness, coaching, impediment removal, and organizational adoption of Scrum."
    },
    {
        category: "Accountabilities",
        name: "Developers",
        description:
            "Developers are the people in the Scrum Team committed to creating any aspect of a usable Increment each Sprint.",
        details:
            "They create the Sprint Backlog, establish quality through the Definition of Done, and adapt their plan toward the Sprint Goal."
    },
    {
        category: "Accountabilities",
        name: "Scrum Team",
        description:
            "The Scrum Team consists of one Scrum Master, one Product Owner, and Developers.",
        details:
            "It is cross-functional and self-managing, with no internal sub-teams or hierarchies."
    },
    {
        category: "Events",
        name: "Sprint",
        description:
            "A Sprint is a fixed-length event of one month or less that contains all other Scrum events.",
        details:
            "A new Sprint starts immediately after the previous Sprint concludes."
    },
    {
        category: "Events",
        name: "Sprint Planning",
        description:
            "Sprint Planning initiates the Sprint by defining why the Sprint is valuable, what can be done, and how the work will be accomplished.",
        details:
            "The entire Scrum Team collaborates to establish the Sprint Goal and Sprint Backlog."
    },
    {
        category: "Events",
        name: "Daily Scrum",
        description:
            "A 15-minute event for Developers to inspect progress toward the Sprint Goal and adapt the Sprint Backlog.",
        details:
            "It is held every working day of the Sprint. Developers choose its structure and techniques."
    },
    {
        category: "Events",
        name: "Sprint Review",
        description:
            "The Scrum Team and stakeholders inspect the Sprint outcome and determine future adaptations.",
        details:
            "It is a working session, not merely a presentation."
    },
    {
        category: "Events",
        name: "Sprint Retrospective",
        description:
            "The Scrum Team inspects how the last Sprint went regarding individuals, interactions, processes, tools, and the Definition of Done.",
        details:
            "The team identifies improvements to increase quality and effectiveness."
    },
    {
        category: "Artifacts",
        name: "Product Backlog",
        description:
            "An emergent, ordered list of what is needed to improve the product.",
        details:
            "Its commitment is the Product Goal."
    },
    {
        category: "Artifacts",
        name: "Sprint Backlog",
        description:
            "The Sprint Goal, selected Product Backlog items, and an actionable plan for delivering the Increment.",
        details:
            "It is created by and for the Developers. Its commitment is the Sprint Goal."
    },
    {
        category: "Artifacts",
        name: "Increment",
        description:
            "A concrete stepping stone toward the Product Goal.",
        details:
            "An Increment must be usable and meet the Definition of Done. Multiple Increments may be created during a Sprint."
    },
    {
        category: "Commitments",
        name: "Product Goal",
        description:
            "Describes a future state of the product that serves as a target for the Scrum Team to plan against.",
        details:
            "It is the commitment associated with the Product Backlog."
    },
    {
        category: "Commitments",
        name: "Sprint Goal",
        description:
            "The single objective for the Sprint.",
        details:
            "It is the commitment associated with the Sprint Backlog and provides flexibility in the exact work needed."
    },
    {
        category: "Commitments",
        name: "Definition of Done",
        description:
            "A formal description of the state of the Increment when it meets the quality measures required for the product.",
        details:
            "It is the commitment associated with the Increment."
    },
    {
        category: "Values",
        name: "Commitment",
        description:
            "Scrum Team members commit to achieving their goals and supporting each other.",
        details: "One of the five Scrum values."
    },
    {
        category: "Values",
        name: "Focus",
        description:
            "Everyone focuses on the work of the Sprint and the goals of the Scrum Team.",
        details: "One of the five Scrum values."
    },
    {
        category: "Values",
        name: "Openness",
        description:
            "The Scrum Team and stakeholders are open about work and challenges.",
        details: "One of the five Scrum values."
    },
    {
        category: "Values",
        name: "Respect",
        description:
            "Scrum Team members respect each other as capable and independent people.",
        details: "One of the five Scrum values."
    },
    {
        category: "Values",
        name: "Courage",
        description:
            "Scrum Team members have the courage to do the right thing and work on difficult problems.",
        details: "One of the five Scrum values."
    }
];

function validateKeyword(keyword) {
    if (typeof keyword !== "string") {
        throw new TypeError("Search keyword must be a string.");
    }

    const normalized = keyword.trim();

    if (normalized.length > 100) {
        throw new RangeError("Search keyword cannot exceed 100 characters.");
    }

    return normalized;
}

function searchConcepts(keyword) {
    const term = keyword.toLocaleLowerCase();

    if (!term) {
        return concepts;
    }

    return concepts.filter((concept) => {
        const searchableText = [
            concept.category,
            concept.name,
            concept.description,
            concept.details
        ].join(" ").toLocaleLowerCase();

        return searchableText.includes(term);
    });
}

function displayConcept(concept) {
    console.log(`\n[${concept.category}] ${concept.name}`);
    console.log(`Description : ${concept.description}`);
    console.log(`Details     : ${concept.details}`);
}

function displaySummary() {
    const categories = new Map();

    for (const concept of concepts) {
        categories.set(
            concept.category,
            (categories.get(concept.category) || 0) + 1
        );
    }

    console.log("\n" + "=".repeat(60));
    console.log("             INTRODUCTION TO SCRUM");
    console.log("=".repeat(60));
    console.log(`Total concepts: ${concepts.length}`);

    for (const [category, count] of categories) {
        console.log(`${category.padEnd(20)} ${count} concepts`);
    }

    console.log("=".repeat(60));
}

function runSearch(keyword) {
    const normalized = validateKeyword(keyword);
    const results = searchConcepts(normalized);

    console.log(`\nSearch results: ${results.length}`);

    for (const concept of results) {
        displayConcept(concept);
    }

    if (results.length === 0) {
        console.log("No matching Scrum concepts found.");
    }

    return results.length > 0;
}

function interactiveMode() {
    displaySummary();

    console.log("\nEnter a keyword to search.");
    console.log("Enter 'all' to display everything.");
    console.log("Enter 'exit' to quit.");

    const rl = readline.createInterface({
        input: process.stdin,
        output: process.stdout,
        terminal: Boolean(process.stdin.isTTY)
    });

    function ask() {
        rl.question("\nSearch: ", (answer) => {
            try {
                const keyword = validateKeyword(answer);

                if (keyword.toLowerCase() === "exit") {
                    console.log("Goodbye!");
                    rl.close();
                    return;
                }

                runSearch(keyword.toLowerCase() === "all" ? "" : keyword);
            } catch (error) {
                console.error(`Error: ${error.message}`);
            }

            ask();
        });
    }

    rl.on("close", () => {
        if (process.stdin.isTTY) {
            console.log("Program terminated.");
        }
    });

    ask();
}

function main() {
    const args = process.argv.slice(2);

    if (args.length > 0) {
        if (args[0] !== "--search" || args.length !== 2) {
            console.error("Usage: node scrum.js [--search keyword]");
            process.exitCode = 2;
            return;
        }

        try {
            const found = runSearch(args[1]);

            if (!found) {
                process.exitCode = 1;
            }
        } catch (error) {
            console.error(`Error: ${error.message}`);
            process.exitCode = 2;
        }

        return;
    }

    interactiveMode();
}

if (require.main === module) {
    main();
}

module.exports = {
    concepts,
    validateKeyword,
    searchConcepts
};
