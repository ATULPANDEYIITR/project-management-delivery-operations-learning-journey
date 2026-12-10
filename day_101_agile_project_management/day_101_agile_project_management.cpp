/*
 * INTRODUCTION TO AGILE PROJECT MANAGEMENT
 *
 * C++17 repository-independent Agile governance and
 * sprint execution engine.
 *
 * Features:
 * - Product backlog
 * - User stories
 * - Priority management
 * - Sprint capacity
 * - Scrum workflow
 * - Story state transitions
 * - Definition of Done
 * - Daily Scrum
 * - Sprint review
 * - Sprint retrospective
 * - Velocity and burndown metrics
 *
 * Compile:
 * g++ -std=c++17 -O2 -Wall -Wextra -pedantic agile.cpp -o agile
 */

#include <algorithm>
#include <chrono>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <map>
#include <numeric>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;


// ============================================================
// ENUMERATIONS
// ============================================================

enum class Priority {
    Critical = 1,
    High = 2,
    Medium = 3,
    Low = 4
};

enum class StoryStatus {
    Backlog,
    Ready,
    InProgress,
    Review,
    Done
};

enum class SprintStatus {
    Planned,
    Active,
    Completed,
    Cancelled
};


// ============================================================
// EXCEPTIONS
// ============================================================

class AgileException : public runtime_error {
public:
    explicit AgileException(const string& message)
        : runtime_error(message) {}
};

class ValidationException : public AgileException {
public:
    explicit ValidationException(const string& message)
        : AgileException(message) {}
};

class WorkflowException : public AgileException {
public:
    explicit WorkflowException(const string& message)
        : AgileException(message) {}
};

class CapacityException : public AgileException {
public:
    explicit CapacityException(const string& message)
        : AgileException(message) {}
};


// ============================================================
// UTILITY FUNCTIONS
// ============================================================

bool validText(const string& value) {
    return value.find_first_not_of(" \t\n\r") != string::npos;
}

string statusName(StoryStatus status) {
    switch (status) {
        case StoryStatus::Backlog: return "BACKLOG";
        case StoryStatus::Ready: return "READY";
        case StoryStatus::InProgress: return "IN_PROGRESS";
        case StoryStatus::Review: return "REVIEW";
        case StoryStatus::Done: return "DONE";
    }
    return "UNKNOWN";
}

string priorityName(Priority priority) {
    switch (priority) {
        case Priority::Critical: return "CRITICAL";
        case Priority::High: return "HIGH";
        case Priority::Medium: return "MEDIUM";
        case Priority::Low: return "LOW";
    }
    return "UNKNOWN";
}


// ============================================================
// USER STORY DOMAIN MODEL
// ============================================================

struct UserStory {
    int id;
    string title;
    string description;
    vector<string> acceptanceCriteria;
    int points;
    Priority priority;
    int businessValue;
    StoryStatus status = StoryStatus::Backlog;
    string assignee;

    UserStory(
        int storyId,
        string storyTitle,
        string storyDescription,
        vector<string> criteria,
        int storyPoints,
        Priority storyPriority,
        int value
    )
        : id(storyId),
          title(move(storyTitle)),
          description(move(storyDescription)),
          acceptanceCriteria(move(criteria)),
          points(storyPoints),
          priority(storyPriority),
          businessValue(value) {

        if (id <= 0 || !validText(title) || !validText(description)) {
            throw ValidationException("Invalid story identity or text.");
        }

        if (points < 1 || points > 100) {
            throw ValidationException("Story points must be 1-100.");
        }

        if (businessValue < 1 || businessValue > 100) {
            throw ValidationException("Business value must be 1-100.");
        }

        if (acceptanceCriteria.empty()) {
            throw ValidationException("Acceptance criteria are required.");
        }

        set<string> uniqueCriteria;

        for (const auto& criterion : acceptanceCriteria) {
            if (!validText(criterion)) {
                throw ValidationException("Empty acceptance criterion.");
            }

            if (!uniqueCriteria.insert(criterion).second) {
                throw ValidationException("Duplicate acceptance criterion.");
            }
        }
    }

    void transition(StoryStatus next) {
        bool allowed = false;

        switch (status) {
            case StoryStatus::Backlog:
                allowed = next == StoryStatus::Ready;
                break;

            case StoryStatus::Ready:
                allowed = next == StoryStatus::InProgress;
                break;

            case StoryStatus::InProgress:
                allowed = next == StoryStatus::Review;
                break;

            case StoryStatus::Review:
                allowed =
                    next == StoryStatus::Done ||
                    next == StoryStatus::InProgress;
                break;

            case StoryStatus::Done:
                allowed = false;
                break;
        }

        if (!allowed) {
            throw WorkflowException(
                "Invalid story transition from " +
                statusName(status) + " to " + statusName(next)
            );
        }

        status = next;
    }
};


// ============================================================
// SPRINT DOMAIN MODEL
// ============================================================

struct Sprint {
    int id;
    string name;
    int capacity;
    SprintStatus status = SprintStatus::Planned;
    vector<int> storyIds;
    vector<int> dailyRemaining;

    Sprint(int sprintId, string sprintName, int teamCapacity)
        : id(sprintId),
          name(move(sprintName)),
          capacity(teamCapacity) {

        if (id <= 0 || !validText(name) || capacity <= 0) {
            throw ValidationException("Invalid sprint configuration.");
        }
    }
};


// ============================================================
// METRICS
// ============================================================

struct SprintMetrics {
    int committed = 0;
    int delivered = 0;
    int remaining = 0;
    double completionRate = 0.0;
    int velocity = 0;
};


// ============================================================
// AGILE PROJECT ENGINE
// ============================================================

class AgileProject {
private:
    string name;
    string productOwner;
    string scrumMaster;

    map<int, UserStory> backlog;
    map<int, Sprint> sprints;

    int nextStoryId = 1;
    int nextSprintId = 1;

    vector<string> reviews;
    vector<string> retrospectiveActions;

    UserStory& getStory(int id) {
        auto iterator = backlog.find(id);

        if (iterator == backlog.end()) {
            throw ValidationException("User story does not exist.");
        }

        return iterator->second;
    }

    const UserStory& getStory(int id) const {
        auto iterator = backlog.find(id);

        if (iterator == backlog.end()) {
            throw ValidationException("User story does not exist.");
        }

        return iterator->second;
    }

    Sprint& getSprint(int id) {
        auto iterator = sprints.find(id);

        if (iterator == sprints.end()) {
            throw ValidationException("Sprint does not exist.");
        }

        return iterator->second;
    }

public:
    AgileProject(
        string projectName,
        string owner,
        string master
    )
        : name(move(projectName)),
          productOwner(move(owner)),
          scrumMaster(move(master)) {

        if (
            !validText(name) ||
            !validText(productOwner) ||
            !validText(scrumMaster)
        ) {
            throw ValidationException("Invalid project configuration.");
        }
    }

    int addStory(
        const string& title,
        const string& description,
        const vector<string>& criteria,
        int points,
        Priority priority,
        int businessValue
    ) {
        int id = nextStoryId++;

        backlog.emplace(
            piecewise_construct,
            forward_as_tuple(id),
            forward_as_tuple(
                id,
                title,
                description,
                criteria,
                points,
                priority,
                businessValue
            )
        );

        return id;
    }

    int addSprint(
        const string& sprintName,
        int capacity
    ) {
        int id = nextSprintId++;

        sprints.emplace(
            piecewise_construct,
            forward_as_tuple(id),
            forward_as_tuple(id, sprintName, capacity)
        );

        return id;
    }

    void markReady(int storyId) {
        getStory(storyId).transition(StoryStatus::Ready);
    }

    vector<int> prioritizedBacklog() const {
        vector<int> ids;

        for (const auto& entry : backlog) {
            ids.push_back(entry.first);
        }

        sort(ids.begin(), ids.end(), [this](int a, int b) {
            const auto& first = getStory(a);
            const auto& second = getStory(b);

            if (first.priority != second.priority) {
                return first.priority < second.priority;
            }

            if (first.businessValue != second.businessValue) {
                return first.businessValue > second.businessValue;
            }

            return first.title < second.title;
        });

        return ids;
    }

    void planSprint(int sprintId, const vector<int>& storyIds) {
        Sprint& sprint = getSprint(sprintId);

        if (sprint.status != SprintStatus::Planned) {
            throw WorkflowException("Sprint is not in planned state.");
        }

        if (storyIds.empty()) {
            throw ValidationException("Sprint cannot be empty.");
        }

        set<int> uniqueIds;
        int totalPoints = 0;

        for (int id : storyIds) {
            if (!uniqueIds.insert(id).second) {
                throw ValidationException("Duplicate story selection.");
            }

            const UserStory& story = getStory(id);

            if (story.status != StoryStatus::Ready) {
                throw WorkflowException("Story must be READY.");
            }

            for (const auto& entry : sprints) {
                const Sprint& other = entry.second;

                if (
                    other.status == SprintStatus::Active ||
                    other.status == SprintStatus::Planned
                ) {
                    if (
                        find(
                            other.storyIds.begin(),
                            other.storyIds.end(),
                            id
                        ) != other.storyIds.end()
                    ) {
                        throw WorkflowException(
                            "Story is already allocated."
                        );
                    }
                }
            }

            totalPoints += story.points;
        }

        if (totalPoints > sprint.capacity) {
            throw CapacityException(
                "Sprint commitment exceeds team capacity."
            );
        }

        sprint.storyIds = storyIds;
    }

    void startSprint(int sprintId) {
        Sprint& sprint = getSprint(sprintId);

        if (sprint.status != SprintStatus::Planned) {
            throw WorkflowException("Sprint cannot be started.");
        }

        if (sprint.storyIds.empty()) {
            throw WorkflowException("Cannot start empty sprint.");
        }

        for (const auto& entry : sprints) {
            if (entry.second.status == SprintStatus::Active) {
                throw WorkflowException("Another sprint is active.");
            }
        }

        // Validate all transitions before mutating any story.
        for (int id : sprint.storyIds) {
            if (getStory(id).status != StoryStatus::Ready) {
                throw WorkflowException("Sprint contains invalid work.");
            }
        }

        for (int id : sprint.storyIds) {
            getStory(id).transition(StoryStatus::InProgress);
        }

        sprint.status = SprintStatus::Active;
    }

    void assignStory(int storyId, const string& assignee) {
        UserStory& story = getStory(storyId);

        if (story.status != StoryStatus::InProgress) {
            throw WorkflowException("Story is not in progress.");
        }

        if (!validText(assignee)) {
            throw ValidationException("Assignee cannot be empty.");
        }

        story.assignee = assignee;
    }

    void submitForReview(int storyId) {
        getStory(storyId).transition(StoryStatus::Review);
    }

    void completeStory(
        int storyId,
        const set<string>& verifiedCriteria
    ) {
        UserStory& story = getStory(storyId);

        if (story.status != StoryStatus::Review) {
            throw WorkflowException("Story must be in review.");
        }

        set<string> required(
            story.acceptanceCriteria.begin(),
            story.acceptanceCriteria.end()
        );

        if (!includes(
            verifiedCriteria.begin(),
            verifiedCriteria.end(),
            required.begin(),
            required.end()
        )) {
            throw WorkflowException(
                "Definition of Done criteria are incomplete."
            );
        }

        story.transition(StoryStatus::Done);
    }

    void recordDailyScrum(int sprintId, int remainingPoints) {
        Sprint& sprint = getSprint(sprintId);

        if (sprint.status != SprintStatus::Active) {
            throw WorkflowException("Sprint is not active.");
        }

        if (remainingPoints < 0 || remainingPoints > sprint.capacity) {
            throw ValidationException("Invalid remaining points.");
        }

        int unfinished = 0;

        for (int id : sprint.storyIds) {
            const auto& story = getStory(id);

            if (story.status != StoryStatus::Done) {
                unfinished += story.points;
            }
        }

        if (remainingPoints > unfinished) {
            throw ValidationException(
                "Remaining points exceed unfinished work."
            );
        }

        sprint.dailyRemaining.push_back(remainingPoints);
    }

    void completeSprint(int sprintId) {
        Sprint& sprint = getSprint(sprintId);

        if (sprint.status != SprintStatus::Active) {
            throw WorkflowException("Sprint is not active.");
        }

        sprint.status = SprintStatus::Completed;
    }

    SprintMetrics calculateMetrics(int sprintId) const {
        auto iterator = sprints.find(sprintId);

        if (iterator == sprints.end()) {
            throw ValidationException("Unknown sprint.");
        }

        const Sprint& sprint = iterator->second;
        SprintMetrics metrics;

        for (int id : sprint.storyIds) {
            const UserStory& story = getStory(id);

            metrics.committed += story.points;

            if (story.status == StoryStatus::Done) {
                metrics.delivered += story.points;
            }
        }

        metrics.remaining =
            metrics.committed - metrics.delivered;

        metrics.velocity = metrics.delivered;

        if (metrics.committed > 0) {
            metrics.completionRate =
                100.0 * metrics.delivered / metrics.committed;
        }

        return metrics;
    }

    void recordSprintReview(int sprintId, const string& feedback) {
        const Sprint& sprint = sprints.at(sprintId);

        if (sprint.status != SprintStatus::Completed) {
            throw WorkflowException(
                "Sprint must be completed before review."
            );
        }

        if (!validText(feedback)) {
            throw ValidationException("Review feedback is required.");
        }

        reviews.push_back(feedback);
    }

    void recordRetrospective(
        int sprintId,
        const vector<string>& improvements,
        const vector<string>& actions
    ) {
        const Sprint& sprint = sprints.at(sprintId);

        if (sprint.status != SprintStatus::Completed) {
            throw WorkflowException(
                "Sprint must be completed before retrospective."
            );
        }

        if (improvements.empty() || actions.empty()) {
            throw ValidationException(
                "Improvements and actions are mandatory."
            );
        }

        for (const auto& action : actions) {
            if (!validText(action)) {
                throw ValidationException("Invalid action item.");
            }

            retrospectiveActions.push_back(action);
        }
    }

    double averageVelocity() const {
        vector<int> values;

        for (const auto& entry : sprints) {
            if (entry.second.status == SprintStatus::Completed) {
                values.push_back(
                    calculateMetrics(entry.first).velocity
                );
            }
        }

        if (values.empty()) return 0.0;

        double total = accumulate(values.begin(), values.end(), 0.0);

        return total / values.size();
    }

    void printReport() const {
        cout << "\nAGILE PROJECT REPORT\n";
        cout << "========================================\n";
        cout << "Project: " << name << "\n";
        cout << "Product Owner: " << productOwner << "\n";
        cout << "Scrum Master: " << scrumMaster << "\n";

        cout << "\nPRODUCT BACKLOG\n";

        for (int id : prioritizedBacklog()) {
            const auto& story = getStory(id);

            cout << left << setw(27) << story.title
                 << setw(15) << statusName(story.status)
                 << setw(8) << story.points
                 << priorityName(story.priority)
                 << "\n";
        }

        cout << "\nSPRINT METRICS\n";

        for (const auto& entry : sprints) {
            const auto& metrics = calculateMetrics(entry.first);

            cout << "Sprint " << entry.first
                 << " | Committed: " << metrics.committed
                 << " | Delivered: " << metrics.delivered
                 << " | Remaining: " << metrics.remaining
                 << " | Completion: "
                 << fixed << setprecision(2)
                 << metrics.completionRate << "%\n";
        }

        cout << "\nAverage velocity: "
             << averageVelocity() << " points\n";
    }
};


// ============================================================
// DEMONSTRATION
// ============================================================

int main() {
    try {
        AgileProject project(
            "Digital Banking Platform",
            "Product Owner",
            "Scrum Master"
        );

        int authentication = project.addStory(
            "Authentication",
            "Implement secure customer authentication.",
            {
                "Valid credentials authenticate",
                "Invalid credentials are rejected",
                "Failed attempts are rate limited"
            },
            8,
            Priority::Critical,
            95
        );

        int dashboard = project.addStory(
            "Account Dashboard",
            "Display customer balances.",
            {
                "Balances are displayed",
                "Account access is authorized"
            },
            5,
            Priority::High,
            85
        );

        int history = project.addStory(
            "Transaction History",
            "Display recent transactions.",
            {
                "Transactions are sorted",
                "Pagination is supported"
            },
            8,
            Priority::Medium,
            70
        );

        project.markReady(authentication);
        project.markReady(dashboard);
        project.markReady(history);

        int sprint = project.addSprint("Sprint 1", 20);

        project.planSprint(
            sprint,
            {authentication, dashboard}
        );

        project.startSprint(sprint);

        project.assignStory(authentication, "Developer A");
        project.submitForReview(authentication);

        project.completeStory(
            authentication,
            {
                "Valid credentials authenticate",
                "Invalid credentials are rejected",
                "Failed attempts are rate limited"
            }
        );

        project.recordDailyScrum(sprint, 5);

        project.assignStory(dashboard, "Developer B");
        project.submitForReview(dashboard);

        project.completeStory(
            dashboard,
            {
                "Balances are displayed",
                "Account access is authorized"
            }
        );

        project.recordDailyScrum(sprint, 0);
        project.completeSprint(sprint);

        project.recordSprintReview(
            sprint,
            "Sprint increment accepted by stakeholders."
        );

        project.recordRetrospective(
            sprint,
            {"Clear objectives"},
            {"Improve integration test coverage"}
        );

        project.printReport();

        // Demonstrate invalid state handling.
        try {
            project.submitForReview(history);
        } catch (const AgileException& error) {
            cout << "\nExpected validation failure: "
                 << error.what() << "\n";
        }

        return 0;

    } catch (const exception& error) {
        cerr << "Project execution failed: "
             << error.what() << "\n";

        return 1;
    }
}
