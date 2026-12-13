#include <algorithm>
#include <cctype>
#include <iomanip>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

struct ScrumAccountability {
    string name;
    string purpose;
    vector<string> responsibilities;
    vector<string> decisions;
    vector<string> boundaries;
};

const map<string, ScrumAccountability> ACCOUNTABILITIES = {
    {
        "product_owner",
        {
            "Product Owner",
            "Maximize the value of the product resulting from the Scrum Team's work.",
            {
                "Develop and communicate the Product Goal.",
                "Create and clearly communicate Product Backlog items.",
                "Order Product Backlog items.",
                "Ensure the Product Backlog is transparent and understood.",
                "Represent product value and stakeholder needs."
            },
            {
                "Product Goal",
                "Product Backlog ordering",
                "Product priorities"
            },
            {
                "Does not independently assign tasks to Developers.",
                "Does not dictate how Developers implement the work.",
                "Remains accountable for Product Backlog management."
            }
        }
    },
    {
        "scrum_master",
        {
            "Scrum Master",
            "Establish Scrum as defined in the Scrum Guide and improve Scrum Team effectiveness.",
            {
                "Coach team members in self-management and cross-functionality.",
                "Help establish effective Scrum practices.",
                "Remove or facilitate the removal of impediments.",
                "Ensure Scrum events are productive and effective.",
                "Support the Product Owner in Product Backlog management.",
                "Help the organization adopt Scrum."
            },
            {
                "Facilitation approaches",
                "Coaching interventions",
                "Impediment removal strategies",
                "Ways to improve Scrum effectiveness"
            },
            {
                "Is not the team's traditional project manager.",
                "Does not assign tasks to Developers.",
                "Does not own the Product Backlog.",
                "Does not replace the Product Owner's accountability."
            }
        }
    },
    {
        "developers",
        {
            "Developers",
            "Create a usable Increment every Sprint.",
            {
                "Create a plan for the Sprint through the Sprint Backlog.",
                "Ensure quality by adhering to the Definition of Done.",
                "Adapt their plan every day toward the Sprint Goal.",
                "Hold each other accountable as professionals.",
                "Create an Increment that meets the Definition of Done.",
                "Collaborate with the Product Owner when necessary."
            },
            {
                "How to accomplish the Sprint work",
                "Technical implementation",
                "Sprint Backlog adjustments",
                "Work distribution within Developers"
            },
            {
                "Do not operate under a traditional task-assignment hierarchy.",
                "Do not compromise the Definition of Done.",
                "Do not allow changes to reduce Sprint Goal quality.",
                "Remain accountable for creating a usable Increment."
            }
        }
    }
};

const map<string, string> ALIASES = {
    {"po", "product_owner"},
    {"product owner", "product_owner"},
    {"product_owner", "product_owner"},
    {"sm", "scrum_master"},
    {"scrum master", "scrum_master"},
    {"scrum_master", "scrum_master"},
    {"developer", "developers"},
    {"developers", "developers"},
    {"dev", "developers"},
    {"devs", "developers"}
};

struct Question {
    string question;
    vector<string> options;
    char answer;
    string explanation;
};

const vector<Question> QUIZ = {
    {
        "Who is accountable for maximizing product value?",
        {"A. Scrum Master", "B. Product Owner", "C. Developers"},
        'B',
        "The Product Owner is accountable for maximizing product value."
    },
    {
        "Who establishes Scrum as defined in the Scrum Guide?",
        {"A. Scrum Master", "B. Product Owner", "C. Developers"},
        'A',
        "The Scrum Master is accountable for establishing Scrum."
    },
    {
        "Who creates the Sprint Backlog plan?",
        {"A. Product Owner", "B. Scrum Master", "C. Developers"},
        'C',
        "Developers create the Sprint Backlog plan."
    },
    {
        "Who is accountable for Product Backlog management?",
        {"A. Product Owner", "B. Scrum Master", "C. Stakeholders"},
        'A',
        "The Product Owner is accountable for Product Backlog management."
    },
    {
        "Who adheres to the Definition of Done?",
        {"A. Product Owner only", "B. Scrum Master only", "C. Developers"},
        'C',
        "Developers adhere to the Definition of Done."
    }
};

string normalize(const string& input) {
    string result;
    bool previousSpace = true;

    for (unsigned char character : input) {
        if (character == '-') {
            character = ' ';
        }

        if (isspace(character)) {
            if (!previousSpace) {
                result += ' ';
                previousSpace = true;
            }
        } else {
            result += static_cast<char>(tolower(character));
            previousSpace = false;
        }
    }

    if (!result.empty() && result.back() == ' ') {
        result.pop_back();
    }

    return result;
}

string resolveRole(const string& input) {
    const string normalized = normalize(input);

    auto iterator = ALIASES.find(normalized);

    if (iterator == ALIASES.end()) {
        throw invalid_argument(
            "Invalid role. Choose Product Owner, Scrum Master, or Developers."
        );
    }

    return iterator->second;
}

void printSection(const string& title, const vector<string>& items) {
    cout << "\n" << title << ":\n";

    for (const string& item : items) {
        cout << "  - " << item << '\n';
    }
}

void displayRole(const ScrumAccountability& accountability) {
    cout << "\n" << string(65, '=') << '\n';
    cout << "ACCOUNTABILITY: " << accountability.name << '\n';
    cout << string(65, '=') << '\n';

    cout << "\nPurpose:\n" << accountability.purpose << '\n';

    printSection("Responsibilities", accountability.responsibilities);
    printSection("Key Decisions and Areas of Ownership", accountability.decisions);
    printSection("Boundaries and Misconceptions", accountability.boundaries);
}

void displayAll() {
    for (const auto& [key, accountability] : ACCOUNTABILITIES) {
        displayRole(accountability);
    }
}

void compareRoles() {
    const vector<string> headers = {
        "Area", "Product Owner", "Scrum Master", "Developers"
    };

    const vector<vector<string>> rows = {
        {"Primary focus", "Product value", "Scrum effectiveness", "Usable Increment"},
        {"Main accountability", "Product Backlog", "Scrum framework", "Sprint work"},
        {"Product Goal", "Develops and communicates", "Coaches and supports", "Works toward it"},
        {"Sprint Backlog", "Collaborates", "Facilitates when needed", "Creates and adapts"},
        {"Definition of Done", "Understands", "Supports adherence", "Adheres"}
    };

    const vector<int> widths = {22, 22, 22, 22};

    cout << "\nSCRUM ACCOUNTABILITY COMPARISON\n";
    cout << string(95, '=') << '\n';

    for (size_t i = 0; i < headers.size(); ++i) {
        cout << left << setw(widths[i]) << headers[i];
        if (i != headers.size() - 1) cout << " | ";
    }

    cout << '\n' << string(95, '-') << '\n';

    for (const auto& row : rows) {
        for (size_t i = 0; i < row.size(); ++i) {
            cout << left << setw(widths[i]) << row[i];
            if (i != row.size() - 1) cout << " | ";
        }
        cout << '\n';
    }
}

char getAnswer() {
    string input;

    while (true) {
        cout << "Your answer (A/B/C): ";

        if (!getline(cin, input)) {
            throw runtime_error("Input stream closed.");
        }

        input = normalize(input);

        if (input.size() == 1) {
            char answer = static_cast<char>(toupper(
                static_cast<unsigned char>(input[0])
            ));

            if (answer == 'A' || answer == 'B' || answer == 'C') {
                return answer;
            }
        }

        cout << "Invalid answer. Enter A, B, or C.\n";
    }
}

void runQuiz() {
    int score = 0;

    cout << "\nSCRUM ROLES KNOWLEDGE QUIZ\n";
    cout << string(50, '=') << '\n';

    for (size_t i = 0; i < QUIZ.size(); ++i) {
        const Question& question = QUIZ[i];

        cout << "\nQuestion " << i + 1 << ": "
             << question.question << '\n';

        for (const string& option : question.options) {
            cout << "  " << option << '\n';
        }

        const char answer = getAnswer();

        if (answer == question.answer) {
            ++score;
            cout << "Correct!\n";
        } else {
            cout << "Incorrect. Correct answer: "
                 << question.answer << '\n';
        }

        cout << question.explanation << '\n';
    }

    const double percentage =
        static_cast<double>(score) / QUIZ.size() * 100.0;

    cout << "\nQUIZ RESULTS\n";
    cout << string(50, '=') << '\n';
    cout << "Correct answers: " << score << "/" << QUIZ.size() << '\n';
    cout << fixed << setprecision(1);
    cout << "Score: " << percentage << "%\n";

    if (percentage == 100.0) {
        cout << "Excellent understanding of Scrum accountabilities!\n";
    } else if (percentage >= 60.0) {
        cout << "Good progress. Review the missed questions.\n";
    } else {
        cout << "Review Scrum accountabilities and try again.\n";
    }
}

int main(int argc, char* argv[]) {
    try {
        if (argc > 2) {
            throw invalid_argument(
                "Usage: scrum_roles [all|compare|quiz|role]"
            );
        }

        const string command = argc == 2 ? argv[1] : "all";
        const string normalized = normalize(command);

        if (normalized == "all") {
            displayAll();
        } else if (normalized == "compare") {
            compareRoles();
        } else if (normalized == "quiz") {
            runQuiz();
        } else {
            const string key = resolveRole(command);
            displayRole(ACCOUNTABILITIES.at(key));
        }

        return 0;

    } catch (const invalid_argument& error) {
        cerr << "Error: " << error.what() << '\n';
        return 2;

    } catch (const exception& error) {
        cerr << "Error: " << error.what() << '\n';
        return 1;
    }
}
