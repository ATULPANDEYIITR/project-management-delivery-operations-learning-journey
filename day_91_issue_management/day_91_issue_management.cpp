#include <algorithm>
#include <chrono>
#include <ctime>
#include <iomanip>
#include <iostream>
#include <map>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

enum class Status {
    Open,
    InProgress,
    Blocked,
    Resolved,
    Closed,
    Reopened
};

enum class Priority {
    Critical,
    High,
    Medium,
    Low
};

enum class IssueType {
    Bug,
    Task,
    Risk,
    Incident,
    Change,
    Dependency
};

enum class Role {
    Reporter,
    Developer,
    Manager,
    Administrator
};

string toString(Status value) {
    switch (value) {
        case Status::Open: return "OPEN";
        case Status::InProgress: return "IN_PROGRESS";
        case Status::Blocked: return "BLOCKED";
        case Status::Resolved: return "RESOLVED";
        case Status::Closed: return "CLOSED";
        case Status::Reopened: return "REOPENED";
    }
    throw logic_error("Unknown status.");
}

string toString(Priority value) {
    switch (value) {
        case Priority::Critical: return "CRITICAL";
        case Priority::High: return "HIGH";
        case Priority::Medium: return "MEDIUM";
        case Priority::Low: return "LOW";
    }
    throw logic_error("Unknown priority.");
}

string toString(IssueType value) {
    switch (value) {
        case IssueType::Bug: return "BUG";
        case IssueType::Task: return "TASK";
        case IssueType::Risk: return "RISK";
        case IssueType::Incident: return "INCIDENT";
        case IssueType::Change: return "CHANGE";
        case IssueType::Dependency: return "DEPENDENCY";
    }
    throw logic_error("Unknown issue type.");
}

string toString(Role value) {
    switch (value) {
        case Role::Reporter: return "REPORTER";
        case Role::Developer: return "DEVELOPER";
        case Role::Manager: return "MANAGER";
        case Role::Administrator: return "ADMINISTRATOR";
    }
    throw logic_error("Unknown role.");
}

using Clock = chrono::system_clock;
using TimePoint = Clock::time_point;

string formatTime(TimePoint time) {
    time_t raw = Clock::to_time_t(time);
    tm* value = localtime(&raw);

    stringstream output;
    output << put_time(value, "%Y-%m-%d %H:%M:%S");
    return output.str();
}

struct User {
    string id;
    string name;
    Role role;
    bool active = true;
};

struct Comment {
    int id;
    string authorId;
    string message;
    TimePoint createdAt = Clock::now();
};

struct AuditRecord {
    string actorId;
    string action;
    string oldStatus;
    string newStatus;
    TimePoint timestamp = Clock::now();
};

struct Issue {
    int id;
    string title;
    string description;
    IssueType type;
    Priority priority;
    string reporterId;
    string assigneeId;
    Status status = Status::Open;
    set<int> dependencies;
    vector<Comment> comments;
    vector<AuditRecord> audit;
    TimePoint createdAt = Clock::now();
    TimePoint updatedAt = Clock::now();
    TimePoint dueDate{};
    bool hasDueDate = false;
    int version = 1;
};

class IssueError : public runtime_error {
public:
    using runtime_error::runtime_error;
};

class GovernanceEngine {
private:
    map<string, User> users;
    map<int, Issue> issues;

    int nextIssueId = 1;
    int nextCommentId = 1;

    map<Status, set<Status>> transitions = {
        {Status::Open, {
            Status::InProgress, Status::Blocked, Status::Closed
        }},
        {Status::InProgress, {
            Status::Blocked, Status::Resolved, Status::Open
        }},
        {Status::Blocked, {
            Status::InProgress, Status::Open, Status::Closed
        }},
        {Status::Resolved, {
            Status::Closed, Status::Reopened
        }},
        {Status::Closed, {
            Status::Reopened
        }},
        {Status::Reopened, {
            Status::InProgress, Status::Blocked, Status::Closed
        }}
    };

    const User& getUser(const string& id) const {
        auto iterator = users.find(id);

        if (iterator == users.end() || !iterator->second.active) {
            throw IssueError("User unavailable.");
        }

        return iterator->second;
    }

    Issue& getIssue(int id) {
        auto iterator = issues.find(id);

        if (iterator == issues.end()) {
            throw IssueError("Issue not found.");
        }

        return iterator->second;
    }

    const Issue& getIssue(int id) const {
        auto iterator = issues.find(id);

        if (iterator == issues.end()) {
            throw IssueError("Issue not found.");
        }

        return iterator->second;
    }

    void requireManager(const string& actorId) const {
        Role role = getUser(actorId).role;

        if (role != Role::Manager && role != Role::Administrator) {
            throw IssueError("Manager permission required.");
        }
    }

    void record(
        Issue& issue,
        const string& actor,
        const string& action,
        Status oldStatus,
        Status newStatus
    ) {
        issue.audit.push_back({
            actor,
            action,
            toString(oldStatus),
            toString(newStatus),
            Clock::now()
        });

        issue.updatedAt = Clock::now();
        ++issue.version;
    }

    bool circularDependency(
        int current,
        int target,
        set<int>& visited
    ) const {
        if (current == target) return true;
        if (visited.count(current)) return false;

        visited.insert(current);

        for (int dependency : getIssue(current).dependencies) {
            if (circularDependency(dependency, target, visited)) {
                return true;
            }
        }

        return false;
    }

public:
    void registerUser(const User& user) {
        if (user.id.empty() || user.name.empty()) {
            throw IssueError("Invalid user.");
        }

        if (users.count(user.id)) {
            throw IssueError("Duplicate user.");
        }

        users.emplace(user.id, user);
    }

    int createIssue(
        const string& actorId,
        const string& title,
        const string& description,
        IssueType type,
        Priority priority
    ) {
        getUser(actorId);

        if (title.empty() || description.empty()) {
            throw IssueError("Title and description are required.");
        }

        if (title.size() > 200) {
            throw IssueError("Title exceeds permitted length.");
        }

        Issue issue;
        issue.id = nextIssueId++;
        issue.title = title;
        issue.description = description;
        issue.type = type;
        issue.priority = priority;
        issue.reporterId = actorId;

        int id = issue.id;

        issues.emplace(id, move(issue));

        record(
            getIssue(id),
            actorId,
            "CREATED",
            Status::Open,
            Status::Open
        );

        return id;
    }

    void assign(
        const string& actorId,
        int issueId,
        const string& assigneeId,
        int expectedVersion
    ) {
        requireManager(actorId);

        const User& assignee = getUser(assigneeId);
        Issue& issue = getIssue(issueId);

        if (issue.version != expectedVersion) {
            throw IssueError("Concurrency conflict.");
        }

        if (
            assignee.role != Role::Developer &&
            assignee.role != Role::Manager
        ) {
            throw IssueError("Ineligible assignee.");
        }

        if (
            issue.status == Status::Closed ||
            issue.status == Status::Resolved
        ) {
            throw IssueError("Cannot assign completed issue.");
        }

        issue.assigneeId = assigneeId;

        record(
            issue, actorId, "ASSIGNED",
            issue.status, issue.status
        );
    }

    void addDependency(
        const string& actorId,
        int issueId,
        int dependencyId
    ) {
        requireManager(actorId);

        Issue& issue = getIssue(issueId);
        getIssue(dependencyId);

        if (issueId == dependencyId) {
            throw IssueError("Self-dependency prohibited.");
        }

        set<int> visited;

        if (circularDependency(dependencyId, issueId, visited)) {
            throw IssueError("Circular dependency detected.");
        }

        if (issue.dependencies.insert(dependencyId).second) {
            record(
                issue, actorId, "DEPENDENCY_ADDED",
                issue.status, issue.status
            );
        }
    }

    void changeStatus(
        const string& actorId,
        int issueId,
        Status newStatus,
        int expectedVersion
    ) {
        getUser(actorId);

        Issue& issue = getIssue(issueId);

        if (issue.version != expectedVersion) {
            throw IssueError("Stale issue version.");
        }

        if (!transitions[issue.status].count(newStatus)) {
            throw IssueError(
                "Invalid transition from " +
                toString(issue.status) + " to " +
                toString(newStatus)
            );
        }

        if (newStatus == Status::InProgress) {
            if (issue.assigneeId.empty()) {
                throw IssueError("Issue requires an assignee.");
            }

            for (int dependencyId : issue.dependencies) {
                Status dependencyStatus = getIssue(dependencyId).status;

                if (
                    dependencyStatus != Status::Resolved &&
                    dependencyStatus != Status::Closed
                ) {
                    throw IssueError("Unresolved dependency.");
                }
            }
        }

        Status oldStatus = issue.status;
        issue.status = newStatus;

        record(
            issue,
            actorId,
            "STATUS_CHANGED",
            oldStatus,
            newStatus
        );
    }

    void addComment(
        const string& actorId,
        int issueId,
        const string& message
    ) {
        getUser(actorId);

        Issue& issue = getIssue(issueId);

        if (message.empty() || message.size() > 5000) {
            throw IssueError("Invalid comment.");
        }

        if (issue.status == Status::Closed) {
            throw IssueError("Closed issue cannot receive comments.");
        }

        issue.comments.push_back({
            nextCommentId++,
            actorId,
            message,
            Clock::now()
        });

        record(
            issue, actorId, "COMMENT_ADDED",
            issue.status, issue.status
        );
    }

    vector<const Issue*> overdueIssues() const {
        vector<const Issue*> result;
        TimePoint now = Clock::now();

        for (const auto& [id, issue] : issues) {
            if (
                issue.hasDueDate &&
                issue.dueDate < now &&
                issue.status != Status::Resolved &&
                issue.status != Status::Closed
            ) {
                result.push_back(&issue);
            }
        }

        return result;
    }

    void report() const {
        map<Status, int> statusCounts;
        map<Priority, int> priorityCounts;

        int unassigned = 0;

        for (const auto& [id, issue] : issues) {
            statusCounts[issue.status]++;
            priorityCounts[issue.priority]++;

            if (
                issue.assigneeId.empty() &&
                issue.status != Status::Closed &&
                issue.status != Status::Resolved
            ) {
                ++unassigned;
            }
        }

        cout << "\nISSUE MANAGEMENT REPORT\n";
        cout << "Total issues: " << issues.size() << '\n';

        cout << "\nStatus distribution:\n";

        for (const auto& [status, count] : statusCounts) {
            cout << toString(status) << ": " << count << '\n';
        }

        cout << "\nPriority distribution:\n";

        for (const auto& [priority, count] : priorityCounts) {
            cout << toString(priority) << ": " << count << '\n';
        }

        cout << "Unassigned issues: " << unassigned << '\n';
        cout << "Overdue issues: " << overdueIssues().size() << '\n';
    }

    void displayIssues() const {
        cout << "\nISSUE REGISTER\n";

        for (const auto& [id, issue] : issues) {
            cout
                << "#" << id
                << " | " << issue.title
                << " | " << toString(issue.type)
                << " | " << toString(issue.priority)
                << " | " << toString(issue.status)
                << " | Assignee: "
                << (issue.assigneeId.empty()
                    ? "Unassigned"
                    : issue.assigneeId)
                << " | Version: " << issue.version
                << '\n';
        }
    }
};

int main() {
    try {
        GovernanceEngine engine;

        engine.registerUser({
            "M01", "Project Manager", Role::Manager, true
        });

        engine.registerUser({
            "D01", "Developer", Role::Developer, true
        });

        engine.registerUser({
            "R01", "Reporter", Role::Reporter, true
        });

        int first = engine.createIssue(
            "R01",
            "Production database outage",
            "Application cannot establish database connections.",
            IssueType::Incident,
            Priority::Critical
        );

        int second = engine.createIssue(
            "R01",
            "Improve database monitoring",
            "Implement connection monitoring and alerts.",
            IssueType::Task,
            Priority::High
        );

        engine.assign("M01", first, "D01", 2);
        engine.assign("M01", second, "D01", 2);

        engine.addDependency("M01", second, first);

        engine.changeStatus(
            "D01", first, Status::InProgress, 3
        );

        engine.addComment(
            "D01", first,
            "Investigating connection pool exhaustion."
        );

        engine.changeStatus(
            "D01", first, Status::Resolved, 4
        );

        engine.changeStatus(
            "D01", first, Status::Closed, 5
        );

        engine.changeStatus(
            "D01", second, Status::InProgress, 4
        );

        engine.changeStatus(
            "D01", second, Status::Resolved, 5
        );

        engine.displayIssues();
        engine.report();

        try {
            engine.changeStatus(
                "D01", second, Status::Open, 6
            );
        } catch (const IssueError& error) {
            cerr << "\nExpected validation failure: "
                 << error.what() << '\n';
        }

        try {
            engine.assign("M01", second, "D01", 1);
        } catch (const IssueError& error) {
            cerr << "Expected concurrency failure: "
                 << error.what() << '\n';
        }

    } catch (const exception& error) {
        cerr << "System error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
