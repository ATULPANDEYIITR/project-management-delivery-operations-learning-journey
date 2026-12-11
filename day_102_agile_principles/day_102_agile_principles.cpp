#include <algorithm>
#include <cmath>
#include <ctime>
#include <iomanip>
#include <iostream>
#include <map>
#include <numeric>
#include <optional>
#include <set>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

/*
 * AGILE PRINCIPLES
 *
 * Repository-independent Agile delivery and governance engine.
 *
 * Implements:
 * 1. Agile values and principles.
 * 2. Product backlog prioritization.
 * 3. Iterative sprint planning.
 * 4. Team capacity validation.
 * 5. Story state transitions.
 * 6. Customer feedback.
 * 7. Definition of Done.
 * 8. Incremental delivery.
 * 9. Retrospective improvement.
 * 10. Empirical performance measurement.
 *
 * C++17, standard library only.
 */

namespace agile {

class AgileException : public std::runtime_error {
public:
    explicit AgileException(const std::string& message)
        : std::runtime_error(message) {}
};

enum class Priority {
    Critical = 1,
    High = 2,
    Medium = 3,
    Low = 4
};

enum class StoryState {
    Backlog,
    Selected,
    InProgress,
    Review,
    Done,
    Blocked
};

enum class SprintState {
    Planned,
    Active,
    Completed,
    Cancelled
};

enum class EventType {
    StoryCreated,
    StoryStarted,
    StoryCompleted,
    CustomerFeedback,
    SprintCompleted,
    ImprovementAdded
};

struct TeamMember {
    std::string name;
    std::string role;
    int capacity;
};

struct UserStory {
    int id;
    std::string title;
    std::string description;
    int businessValue;
    int effort;
    Priority priority;
    std::vector<std::string> acceptanceCriteria;
    StoryState state = StoryState::Backlog;
    std::optional<std::string> assignee;
};

struct Sprint {
    int id;
    std::string name;
    std::string goal;
    int durationDays;
    SprintState state = SprintState::Planned;
    std::vector<int> storyIds;
    std::vector<std::string> feedback;
};

struct AgileEvent {
    int id;
    EventType type;
    std::string description;
};

struct ImprovementAction {
    std::string description;
    std::string owner;
    bool completed = false;
};

struct SprintReport {
    int committedPoints = 0;
    int completedPoints = 0;
    int incompleteStories = 0;
    double completionRate = 0.0;
};

class AgileTeam {
private:
    std::map<std::string, TeamMember> members;

public:
    void addMember(const TeamMember& member) {
        if (member.name.empty()) {
            throw AgileException("Member name is required.");
        }

        if (member.capacity < 0) {
            throw AgileException("Capacity cannot be negative.");
        }

        if (members.count(member.name)) {
            throw AgileException("Duplicate team member.");
        }

        members.emplace(member.name, member);
    }

    int capacity() const {
        int total = 0;

        for (const auto& entry : members) {
            total += entry.second.capacity;
        }

        return total;
    }

    bool contains(const std::string& name) const {
        return members.count(name) > 0;
    }
};

class AgileProject {
private:
    std::string projectName;
    std::string customer;

    std::map<int, UserStory> backlog;
    std::map<int, Sprint> sprints;

    std::vector<AgileEvent> events;
    std::vector<ImprovementAction> improvements;

    AgileTeam team;

    int nextStoryId = 1;
    int nextSprintId = 1;
    int nextEventId = 1;

    void log(EventType type, const std::string& description) {
        events.push_back({
            nextEventId++,
            type,
            description
        });
    }

    UserStory& getStory(int id) {
        auto iterator = backlog.find(id);

        if (iterator == backlog.end()) {
            throw AgileException("Unknown story identifier.");
        }

        return iterator->second;
    }

    const UserStory& getStory(int id) const {
        auto iterator = backlog.find(id);

        if (iterator == backlog.end()) {
            throw AgileException("Unknown story identifier.");
        }

        return iterator->second;
    }

    Sprint& getSprint(int id) {
        auto iterator = sprints.find(id);

        if (iterator == sprints.end()) {
            throw AgileException("Unknown sprint identifier.");
        }

        return iterator->second;
    }

    void validateCriteria(
        const UserStory& story,
        const std::set<std::string>& passed
    ) const {
        for (const auto& criterion : story.acceptanceCriteria) {
            if (!passed.count(criterion)) {
                throw AgileException(
                    "Acceptance criterion failed: " + criterion
                );
            }
        }
    }

public:
    AgileProject(
        std::string name,
        std::string customerName,
        AgileTeam agileTeam
    )
        : projectName(std::move(name)),
          customer(std::move(customerName)),
          team(std::move(agileTeam)) {

        if (projectName.empty() || customer.empty()) {
            throw AgileException(
                "Project and customer names are required."
            );
        }
    }

    int addStory(
        const std::string& title,
        const std::string& description,
        int value,
        int effort,
        Priority priority,
        std::vector<std::string> criteria
    ) {
        if (title.empty() || description.empty()) {
            throw AgileException("Story text cannot be empty.");
        }

        if (value < 1 || value > 100) {
            throw AgileException("Value must be between 1 and 100.");
        }

        if (effort < 1 || effort > 100) {
            throw AgileException("Effort must be between 1 and 100.");
        }

        if (criteria.empty()) {
            throw AgileException(
                "At least one acceptance criterion is required."
            );
        }

        std::set<std::string> uniqueCriteria(
            criteria.begin(),
            criteria.end()
        );

        if (uniqueCriteria.size() != criteria.size()) {
            throw AgileException("Duplicate acceptance criteria.");
        }

        const int id = nextStoryId++;

        backlog.emplace(
            id,
            UserStory{
                id,
                title,
                description,
                value,
                effort,
                priority,
                std::move(criteria)
            }
        );

        log(EventType::StoryCreated, title);

        return id;
    }

    std::vector<int> prioritizeBacklog() const {
        std::vector<int> result;

        for (const auto& entry : backlog) {
            if (entry.second.state == StoryState::Backlog) {
                result.push_back(entry.first);
            }
        }

        std::sort(
            result.begin(),
            result.end(),
            [this](int leftId, int rightId) {
                const auto& left = getStory(leftId);
                const auto& right = getStory(rightId);

                if (left.priority != right.priority) {
                    return static_cast<int>(left.priority)
                        < static_cast<int>(right.priority);
                }

                const double leftRatio =
                    static_cast<double>(left.businessValue)
                    / left.effort;

                const double rightRatio =
                    static_cast<double>(right.businessValue)
                    / right.effort;

                if (std::abs(leftRatio - rightRatio) > 1e-9) {
                    return leftRatio > rightRatio;
                }

                return left.effort < right.effort;
            }
        );

        return result;
    }

    int createSprint(
        const std::string& name,
        const std::string& goal,
        int durationDays
    ) {
        if (name.empty() || goal.empty()) {
            throw AgileException("Sprint name and goal are required.");
        }

        if (durationDays < 1 || durationDays > 30) {
            throw AgileException("Invalid sprint duration.");
        }

        for (const auto& entry : sprints) {
            if (entry.second.name == name) {
                throw AgileException("Duplicate sprint name.");
            }
        }

        const int id = nextSprintId++;

        sprints.emplace(
            id,
            Sprint{
                id,
                name,
                goal,
                durationDays
            }
        );

        return id;
    }

    void planSprint(
        int sprintId,
        const std::vector<int>& storyIds
    ) {
        Sprint& sprint = getSprint(sprintId);

        if (sprint.state != SprintState::Planned) {
            throw AgileException("Sprint is not planned.");
        }

        if (storyIds.empty()) {
            throw AgileException("Sprint selection cannot be empty.");
        }

        std::set<int> uniqueIds(
            storyIds.begin(),
            storyIds.end()
        );

        if (uniqueIds.size() != storyIds.size()) {
            throw AgileException("Duplicate story selection.");
        }

        int totalEffort = 0;

        // Validate all items before modifying state.
        for (int id : storyIds) {
            const UserStory& story = getStory(id);

            if (story.state != StoryState::Backlog) {
                throw AgileException(
                    "Selected story is not in the backlog."
                );
            }

            totalEffort += story.effort;
        }

        if (totalEffort > team.capacity()) {
            throw AgileException(
                "Sprint effort exceeds team capacity."
            );
        }

        for (int id : storyIds) {
            getStory(id).state = StoryState::Selected;
        }

        sprint.storyIds = storyIds;
    }

    void startSprint(int sprintId) {
        Sprint& sprint = getSprint(sprintId);

        if (sprint.state != SprintState::Planned) {
            throw AgileException("Sprint cannot be started.");
        }

        if (sprint.storyIds.empty()) {
            throw AgileException("Cannot start an empty sprint.");
        }

        sprint.state = SprintState::Active;
    }

    void startStory(int storyId, const std::string& assignee) {
        UserStory& story = getStory(storyId);

        if (story.state != StoryState::Selected) {
            throw AgileException("Story must be selected.");
        }

        if (!team.contains(assignee)) {
            throw AgileException("Unknown team member.");
        }

        story.state = StoryState::InProgress;
        story.assignee = assignee;

        log(EventType::StoryStarted, story.title);
    }

    void submitForReview(int storyId) {
        UserStory& story = getStory(storyId);

        if (story.state != StoryState::InProgress) {
            throw AgileException("Story is not in progress.");
        }

        story.state = StoryState::Review;
    }

    void completeStory(
        int storyId,
        const std::set<std::string>& passedCriteria
    ) {
        UserStory& story = getStory(storyId);

        if (
            story.state != StoryState::InProgress &&
            story.state != StoryState::Review
        ) {
            throw AgileException("Story cannot be completed.");
        }

        validateCriteria(story, passedCriteria);

        story.state = StoryState::Done;

        log(EventType::StoryCompleted, story.title);
    }

    void blockStory(int storyId, const std::string& reason) {
        UserStory& story = getStory(storyId);

        if (
            story.state != StoryState::InProgress &&
            story.state != StoryState::Review
        ) {
            throw AgileException("Story cannot be blocked.");
        }

        if (reason.empty()) {
            throw AgileException("Block reason is required.");
        }

        story.state = StoryState::Blocked;
    }

    void unblockStory(int storyId) {
        UserStory& story = getStory(storyId);

        if (story.state != StoryState::Blocked) {
            throw AgileException("Story is not blocked.");
        }

        story.state = StoryState::InProgress;
    }

    void recordFeedback(int sprintId, const std::string& feedback) {
        Sprint& sprint = getSprint(sprintId);

        if (sprint.state != SprintState::Active) {
            throw AgileException("Sprint is not active.");
        }

        if (feedback.empty()) {
            throw AgileException("Feedback cannot be empty.");
        }

        sprint.feedback.push_back(feedback);

        log(EventType::CustomerFeedback, feedback);
    }

    SprintReport completeSprint(int sprintId) {
        Sprint& sprint = getSprint(sprintId);

        if (sprint.state != SprintState::Active) {
            throw AgileException("Sprint is not active.");
        }

        SprintReport report;

        for (int id : sprint.storyIds) {
            UserStory& story = getStory(id);

            report.committedPoints += story.effort;

            if (story.state == StoryState::Done) {
                report.completedPoints += story.effort;
            } else {
                ++report.incompleteStories;

                // Unfinished work is returned to the backlog.
                story.state = StoryState::Backlog;
                story.assignee.reset();
            }
        }

        sprint.state = SprintState::Completed;

        if (report.committedPoints > 0) {
            report.completionRate =
                100.0 * report.completedPoints
                / report.committedPoints;
        }

        log(EventType::SprintCompleted, sprint.name);

        return report;
    }

    void addImprovement(
        const std::string& description,
        const std::string& owner
    ) {
        if (description.empty()) {
            throw AgileException("Improvement description is required.");
        }

        if (!team.contains(owner)) {
            throw AgileException("Unknown improvement owner.");
        }

        improvements.push_back({
            description,
            owner,
            false
        });

        log(EventType::ImprovementAdded, description);
    }

    void completeImprovement(std::size_t index) {
        if (index >= improvements.size()) {
            throw AgileException("Invalid improvement index.");
        }

        improvements[index].completed = true;
    }

    double velocity() const {
        std::vector<int> completedValues;

        for (const auto& entry : sprints) {
            const Sprint& sprint = entry.second;

            if (sprint.state != SprintState::Completed) {
                continue;
            }

            int points = 0;

            for (int id : sprint.storyIds) {
                const UserStory& story = getStory(id);

                if (story.state == StoryState::Done) {
                    points += story.effort;
                }
            }

            completedValues.push_back(points);
        }

        if (completedValues.empty()) {
            return 0.0;
        }

        const std::size_t count = std::min<std::size_t>(
            3,
            completedValues.size()
        );

        const auto begin = completedValues.end() - count;

        const int total = std::accumulate(
            begin,
            completedValues.end(),
            0
        );

        return static_cast<double>(total) / count;
    }

    void printReport() const {
        int completed = 0;
        int blocked = 0;

        for (const auto& entry : backlog) {
            completed += entry.second.state == StoryState::Done;
            blocked += entry.second.state == StoryState::Blocked;
        }

        std::cout << "\nAGILE PROJECT REPORT\n";
        std::cout << "Project: " << projectName << '\n';
        std::cout << "Customer: " << customer << '\n';
        std::cout << "Backlog items: " << backlog.size() << '\n';
        std::cout << "Completed items: " << completed << '\n';
        std::cout << "Blocked items: " << blocked << '\n';
        std::cout << "Team capacity: " << team.capacity() << '\n';
        std::cout << "Average velocity: "
                  << std::fixed << std::setprecision(2)
                  << velocity() << '\n';
        std::cout << "Feedback events: "
                  << std::count_if(
                      events.begin(),
                      events.end(),
                      [](const AgileEvent& event) {
                          return event.type ==
                              EventType::CustomerFeedback;
                      }
                  ) << '\n';

        std::cout << "Retrospective actions: "
                  << improvements.size() << '\n';

        std::cout << "Event records: " << events.size() << '\n';
    }
};

} // namespace agile

int main() {
    using namespace agile;

    try {
        AgileTeam team;

        team.addMember({
            "Asha",
            "Developer",
            12
        });

        team.addMember({
            "Rahul",
            "Tester",
            8
        });

        team.addMember({
            "Meera",
            "Designer",
            5
        });

        AgileProject project(
            "Digital Banking Platform",
            "Banking Customer",
            team
        );

        const int login = project.addStory(
            "Secure Login",
            "Implement secure customer authentication.",
            95,
            5,
            Priority::Critical,
            {
                "Login succeeds",
                "Invalid credentials rejected"
            }
        );

        const int dashboard = project.addStory(
            "Account Dashboard",
            "Display balances and transactions.",
            85,
            8,
            Priority::High,
            {
                "Balances displayed",
                "Transactions displayed"
            }
        );

        project.addStory(
            "Transaction Export",
            "Export customer transactions.",
            65,
            5,
            Priority::Medium,
            {
                "CSV export available"
            }
        );

        const int sprint = project.createSprint(
            "Sprint 1",
            "Deliver authentication and account visibility.",
            14
        );

        std::vector<int> prioritized =
            project.prioritizeBacklog();

        std::vector<int> selected(
            prioritized.begin(),
            prioritized.begin() + 2
        );

        project.planSprint(sprint, selected);
        project.startSprint(sprint);

        project.startStory(login, "Asha");

        project.submitForReview(login);

        project.completeStory(
            login,
            {
                "Login succeeds",
                "Invalid credentials rejected"
            }
        );

        project.startStory(dashboard, "Meera");

        project.completeStory(
            dashboard,
            {
                "Balances displayed",
                "Transactions displayed"
            }
        );

        project.recordFeedback(
            sprint,
            "Customers requested clearer transaction descriptions."
        );

        const SprintReport report =
            project.completeSprint(sprint);

        std::cout << "SPRINT RESULTS\n";
        std::cout << "Committed points: "
                  << report.committedPoints << '\n';

        std::cout << "Completed points: "
                  << report.completedPoints << '\n';

        std::cout << "Completion rate: "
                  << report.completionRate << "%\n";

        std::cout << "Incomplete stories: "
                  << report.incompleteStories << '\n';

        project.addImprovement(
            "Improve acceptance criteria during refinement.",
            "Rahul"
        );

        project.completeImprovement(0);

        project.printReport();

        // Negative test: completing an unknown story must fail.
        try {
            project.startStory(9999, "Asha");
        } catch (const AgileException& error) {
            std::cout << "\nExpected validation failure: "
                      << error.what() << '\n';
        }

        return 0;

    } catch (const std::exception& error) {
        std::cerr << "Agile execution failed: "
                  << error.what() << '\n';

        return 1;
    }
}
