#include <algorithm>
#include <array>
#include <iomanip>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

/*
 * Scrum Events Learning Toolkit
 * C++17 implementation.
 *
 * Features:
 * - Scrum event reference guide
 * - Timeboxes and responsibilities
 * - Interactive knowledge assessment
 * - Input validation and error handling
 */

struct ScrumEvent {
    string name;
    string purpose;
    string participants;
    string timebox;
    string questions;
    string outcome;
};

struct Question {
    string prompt;
    array<string, 4> options;
    int answer;
    string explanation;
};

const vector<ScrumEvent> EVENTS = {
    {
        "Sprint",
        "Create a valuable, usable product Increment.",
        "Scrum Team",
        "One month or less",
        "Why is this Sprint valuable? What can be delivered?",
        "Usable Increment meeting the Definition of Done."
    },
    {
        "Sprint Planning",
        "Establish the work and approach for the upcoming Sprint.",
        "Entire Scrum Team",
        "Maximum 8 hours for a one-month Sprint",
        "Why? What? How?",
        "Sprint Goal and Sprint Backlog."
    },
    {
        "Daily Scrum",
        "Inspect progress toward the Sprint Goal and adapt the Sprint Backlog.",
        "Developers",
        "15 minutes",
        "How are we progressing toward the Sprint Goal?",
        "Actionable plan for the next working day."
    },
    {
        "Sprint Review",
        "Inspect the Sprint outcome and determine future adaptations.",
        "Scrum Team and key stakeholders",
        "Maximum 4 hours for a one-month Sprint",
        "What was accomplished? What changed? What next?",
        "Adapted Product Backlog and future direction."
    },
    {
        "Sprint Retrospective",
        "Plan ways to increase quality and effectiveness.",
        "Scrum Team",
        "Maximum 3 hours for a one-month Sprint",
        "What went well? What problems occurred? How can we improve?",
        "Improvement actions for the next Sprint."
    }
};

const vector<Question> QUESTIONS = {
    {
        "Which event establishes the Sprint Goal?",
        {"Daily Scrum", "Sprint Planning", "Sprint Review", "Retrospective"},
        2,
        "Sprint Planning establishes the Sprint Goal."
    },
    {
        "What is the Daily Scrum timebox?",
        {"15 minutes", "30 minutes", "1 hour", "2 hours"},
        1,
        "The Daily Scrum is a 15-minute event."
    },
    {
        "Who participates in the Daily Scrum?",
        {"Product Owner only", "Scrum Master only", "Developers", "Stakeholders"},
        3,
        "The Daily Scrum is an event for Developers."
    },
    {
        "Which event includes key stakeholders?",
        {"Sprint Planning", "Daily Scrum", "Sprint Review", "Retrospective"},
        3,
        "The Sprint Review includes key stakeholders."
    },
    {
        "Which event improves team effectiveness?",
        {"Sprint", "Retrospective", "Sprint Review", "Daily Scrum"},
        2,
        "The Retrospective focuses on quality and effectiveness."
    },
    {
        "What is the maximum Sprint duration?",
        {"One week", "Two weeks", "One month", "Three months"},
        3,
        "A Sprint is one month or less."
    },
    {
        "Which is an ongoing activity rather than a formal event?",
        {"Sprint Review", "Product Backlog Refinement", "Daily Scrum", "Planning"},
        2,
        "Product Backlog Refinement is an ongoing activity."
    }
};

void displayEvents() {
    cout << "\n" << string(75, '=') << '\n';
    cout << "SCRUM EVENTS REFERENCE GUIDE\n";
    cout << string(75, '=') << '\n';

    for (size_t i = 0; i < EVENTS.size(); ++i) {
        const auto& event = EVENTS[i];

        cout << "\n" << i + 1 << ". " << event.name << '\n';
        cout << "Purpose      : " << event.purpose << '\n';
        cout << "Participants : " << event.participants << '\n';
        cout << "Timebox      : " << event.timebox << '\n';
        cout << "Key Questions: " << event.questions << '\n';
        cout << "Outcome      : " << event.outcome << '\n';
    }

    cout << "\nProduct Backlog Refinement is an ongoing activity, "
         << "not a formal Scrum event.\n";
}

void displaySummary() {
    cout << "\nSCRUM EVENT SUMMARY\n";

    for (size_t i = 0; i < EVENTS.size(); ++i) {
        cout << i + 1 << ". " << EVENTS[i].name
             << ": " << EVENTS[i].purpose << '\n';
    }
}

int readChoice(int minimum, int maximum) {
    string input;

    while (true) {
        cout << "Enter your answer (" << minimum << "-"
             << maximum << "): ";

        if (!getline(cin, input)) {
            throw runtime_error("Input stream closed.");
        }

        if (input.empty() ||
            !all_of(input.begin(), input.end(),
                    [](unsigned char c) { return c >= '0' && c <= '9'; })) {
            cout << "Invalid input. Enter a valid number.\n";
            continue;
        }

        try {
            size_t position = 0;
            int value = stoi(input, &position);

            if (position != input.size() ||
                value < minimum || value > maximum) {
                cout << "Selection is outside the allowed range.\n";
                continue;
            }

            return value;
        } catch (const exception&) {
            cout << "Invalid numeric input.\n";
        }
    }
}

void runQuiz() {
    int score = 0;

    cout << "\n" << string(75, '=') << '\n';
    cout << "SCRUM KNOWLEDGE QUIZ\n";
    cout << string(75, '=') << '\n';

    for (size_t i = 0; i < QUESTIONS.size(); ++i) {
        const auto& question = QUESTIONS[i];

        cout << "\nQuestion " << i + 1 << "/" << QUESTIONS.size()
             << ": " << question.prompt << '\n';

        for (size_t j = 0; j < question.options.size(); ++j) {
            cout << j + 1 << ". " << question.options[j] << '\n';
        }

        int selected = readChoice(1, 4);

        if (selected == question.answer) {
            ++score;
            cout << "Correct!\n";
        } else {
            cout << "Incorrect. Correct answer: "
                 << question.options[question.answer - 1] << '\n';
        }

        cout << "Explanation: " << question.explanation << '\n';
    }

    double percentage =
        100.0 * score / static_cast<double>(QUESTIONS.size());

    cout << "\nQUIZ RESULTS\n";
    cout << "Correct answers: " << score << "/" << QUESTIONS.size() << '\n';
    cout << "Incorrect: " << QUESTIONS.size() - score << '\n';
    cout << fixed << setprecision(2);
    cout << "Percentage: " << percentage << "%\n";

    if (percentage >= 80.0) {
        cout << "Assessment: Excellent understanding!\n";
    } else if (percentage >= 60.0) {
        cout << "Assessment: Good understanding. Review some concepts.\n";
    } else {
        cout << "Assessment: Review the Scrum guide and try again.\n";
    }
}

void runApplication() {
    cout << "\nWELCOME TO THE SCRUM EVENTS LEARNING TOOLKIT\n";

    while (true) {
        cout << "\nMAIN MENU\n";
        cout << "1. View Scrum Events\n";
        cout << "2. Take Scrum Knowledge Quiz\n";
        cout << "3. View Event Summary\n";
        cout << "4. Exit\n";

        int choice = readChoice(1, 4);

        switch (choice) {
            case 1:
                displayEvents();
                break;

            case 2:
                runQuiz();
                break;

            case 3:
                displaySummary();
                break;

            case 4:
                cout << "Thank you for learning Scrum!\n";
                return;

            default:
                throw logic_error("Unexpected menu selection.");
        }
    }
}

int main() {
    try {
        runApplication();
        return 0;
    } catch (const exception& error) {
        cerr << "\nApplication terminated: " << error.what() << '\n';
        return 1;
    }
}
