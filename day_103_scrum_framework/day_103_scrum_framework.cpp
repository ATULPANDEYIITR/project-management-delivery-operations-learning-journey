#include <algorithm>
#include <cctype>
#include <cstdlib>
#include <iomanip>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * SCRUM FRAMEWORK: INTRODUCTION TO SCRUM
 *
 * C++17 implementation of a searchable Scrum knowledge catalog.
 */

struct ScrumConcept {
    std::string category;
    std::string name;
    std::string description;
    std::string details;
};

std::string toLower(std::string value) {
    std::transform(
        value.begin(),
        value.end(),
        value.begin(),
        [](unsigned char c) {
            return static_cast<char>(std::tolower(c));
        }
    );

    return value;
}

std::string trim(const std::string& value) {
    const auto start = value.find_first_not_of(" \t\r\n");

    if (start == std::string::npos) {
        return "";
    }

    const auto end = value.find_last_not_of(" \t\r\n");

    return value.substr(start, end - start + 1);
}

std::string validateKeyword(const std::string& input) {
    std::string keyword = trim(input);

    if (keyword.size() > 100) {
        throw std::invalid_argument(
            "Search keyword cannot exceed 100 characters."
        );
    }

    return keyword;
}

const std::vector<ScrumConcept> concepts = {
    {
        "Foundation",
        "Scrum Framework",
        "Scrum is a lightweight framework for generating value through adaptive solutions to complex problems.",
        "Scrum uses an iterative and incremental approach based on empiricism and lean thinking."
    },
    {
        "Foundation",
        "Empiricism",
        "Knowledge comes from experience and decisions are based on observations.",
        "Empiricism is supported by transparency, inspection, and adaptation."
    },
    {
        "Foundation",
        "Transparency",
        "The process and work must be visible to those performing the work and those receiving it.",
        "Common standards and shared understanding support transparency."
    },
    {
        "Foundation",
        "Inspection",
        "Scrum artifacts and progress toward agreed goals must be inspected frequently.",
        "Inspection helps identify undesirable deviations."
    },
    {
        "Foundation",
        "Adaptation",
        "Processes and work must be adjusted when inspection identifies unacceptable deviations.",
        "Adaptation should happen as quickly as possible."
    },
    {
        "Accountabilities",
        "Product Owner",
        "The Product Owner is accountable for maximizing the value of the product.",
        "Responsibilities include developing and communicating the Product Goal, managing Product Backlog items, and ordering the Product Backlog."
    },
    {
        "Accountabilities",
        "Scrum Master",
        "The Scrum Master is accountable for establishing Scrum as defined in the Scrum Guide.",
        "The Scrum Master supports Scrum Team effectiveness, coaching, impediment removal, and organizational adoption of Scrum."
    },
    {
        "Accountabilities",
        "Developers",
        "Developers are the people in the Scrum Team committed to creating any aspect of a usable Increment each Sprint.",
        "They create the Sprint Backlog, establish quality through the Definition of Done, and adapt their plan toward the Sprint Goal."
    },
    {
        "Accountabilities",
        "Scrum Team",
        "The Scrum Team consists of one Scrum Master, one Product Owner, and Developers.",
        "It is cross-functional and self-managing, with no internal sub-teams or hierarchies."
    },
    {
        "Events",
        "Sprint",
        "A Sprint is a fixed-length event of one month or less that contains all other Scrum events.",
        "A new Sprint starts immediately after the previous Sprint concludes."
    },
    {
        "Events",
        "Sprint Planning",
        "Sprint Planning initiates the Sprint by defining why the Sprint is valuable, what can be done, and how the work will be accomplished.",
        "The entire Scrum Team collaborates to establish the Sprint Goal and Sprint Backlog."
    },
    {
        "Events",
        "Daily Scrum",
        "A 15-minute event for Developers to inspect progress toward the Sprint Goal and adapt the Sprint Backlog.",
        "It is held every working day of the Sprint. Developers choose its structure and techniques."
    },
    {
        "Events",
        "Sprint Review",
        "The Scrum Team and stakeholders inspect the Sprint outcome and determine future adaptations.",
        "It is a working session, not merely a presentation."
    },
    {
        "Events",
        "Sprint Retrospective",
        "The Scrum Team inspects how the last Sprint went regarding individuals, interactions, processes, tools, and the Definition of Done.",
        "The team identifies improvements to increase quality and effectiveness."
    },
    {
        "Artifacts",
        "Product Backlog",
        "An emergent, ordered list of what is needed to improve the product.",
        "Its commitment is the Product Goal."
    },
    {
        "Artifacts",
        "Sprint Backlog",
        "The Sprint Goal, selected Product Backlog items, and an actionable plan for delivering the Increment.",
        "It is created by and for the Developers. Its commitment is the Sprint Goal."
    },
    {
        "Artifacts",
        "Increment",
        "A concrete stepping stone toward the Product Goal.",
        "An Increment must be usable and meet the Definition of Done. Multiple Increments may be created during a Sprint."
    },
    {
        "Commitments",
        "Product Goal",
        "Describes a future state of the product that serves as a target for the Scrum Team to plan against.",
        "It is the commitment associated with the Product Backlog."
    },
    {
        "Commitments",
        "Sprint Goal",
        "The single objective for the Sprint.",
        "It is the commitment associated with the Sprint Backlog and provides flexibility in the exact work needed."
    },
    {
        "Commitments",
        "Definition of Done",
        "A formal description of the state of the Increment when it meets the quality measures required for the product.",
        "It is the commitment associated with the Increment."
    },
    {
        "Values",
        "Commitment",
        "Scrum Team members commit to achieving their goals and supporting each other.",
        "One of the five Scrum values."
    },
    {
        "Values",
        "Focus",
        "Everyone focuses on the work of the Sprint and the goals of the Scrum Team.",
        "One of the five Scrum values."
    },
    {
        "Values",
        "Openness",
        "The Scrum Team and stakeholders are open about work and challenges.",
        "One of the five Scrum values."
    },
    {
        "Values",
        "Respect",
        "Scrum Team members respect each other as capable and independent people.",
        "One of the five Scrum values."
    },
    {
        "Values",
        "Courage",
        "Scrum Team members have the courage to do the right thing and work on difficult problems.",
        "One of the five Scrum values."
    }
};

std::vector<ScrumConcept> searchConcepts(const std::string& keyword) {
    std::vector<ScrumConcept> results;
    const std::string term = toLower(keyword);

    for (const auto& concept : concepts) {
        const std::string searchable =
            toLower(
                concept.category + " " +
                concept.name + " " +
                concept.description + " " +
                concept.details
            );

        if (term.empty() || searchable.find(term) != std::string::npos) {
            results.push_back(concept);
        }
    }

    return results;
}

void displayConcept(const ScrumConcept& concept) {
    std::cout << "\n[" << concept.category << "] "
              << concept.name << '\n';

    std::cout << "Description : "
              << concept.description << '\n';

    std::cout << "Details     : "
              << concept.details << '\n';
}

void displaySummary() {
    std::map<std::string, int> categories;

    for (const auto& concept : concepts) {
        ++categories[concept.category];
    }

    std::cout << "\n" << std::string(60, '=') << '\n';
    std::cout << "             INTRODUCTION TO SCRUM\n";
    std::cout << std::string(60, '=') << '\n';

    std::cout << "Total concepts: " << concepts.size() << '\n';

    for (const auto& [category, count] : categories) {
        std::cout << std::left << std::setw(20)
                  << category << count << " concepts\n";
    }

    std::cout << std::string(60, '=') << '\n';
}

void performSearch(const std::string& input) {
    const std::string keyword = validateKeyword(input);
    const auto results = searchConcepts(keyword);

    std::cout << "\nSearch results: " << results.size() << '\n';

    if (results.empty()) {
        std::cout << "No matching Scrum concepts found.\n";
        return;
    }

    for (const auto& concept : results) {
        displayConcept(concept);
    }
}

void interactiveMode() {
    displaySummary();

    std::cout << "\nEnter a keyword to search.\n";
    std::cout << "Enter 'all' to display everything.\n";
    std::cout << "Enter 'exit' to quit.\n";

    std::string input;

    while (true) {
        std::cout << "\nSearch: ";

        if (!std::getline(std::cin, input)) {
            std::cout << "\nProgram terminated.\n";
            break;
        }

        try {
            std::string keyword = validateKeyword(input);

            if (toLower(keyword) == "exit") {
                std::cout << "Goodbye!\n";
                break;
            }

            if (toLower(keyword) == "all") {
                keyword.clear();
            }

            performSearch(keyword);

        } catch (const std::exception& error) {
            std::cerr << "Error: " << error.what() << '\n';
        }
    }
}

int main(int argc, char* argv[]) {
    try {
        if (argc == 1) {
            interactiveMode();
            return 0;
        }

        if (argc != 3 || std::string(argv[1]) != "--search") {
            std::cerr << "Usage: scrum [--search keyword]\n";
            return 2;
        }

        performSearch(argv[2]);

        if (searchConcepts(validateKeyword(argv[2])).empty()) {
            return 1;
        }

        return 0;

    } catch (const std::exception& error) {
        std::cerr << "Error: " << error.what() << '\n';
        return 2;
    }
}
