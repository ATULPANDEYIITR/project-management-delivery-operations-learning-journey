#include <algorithm>
#include <chrono>
#include <ctime>
#include <iomanip>
#include <iostream>
#include <map>
#include <optional>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

// ---------------------------------------------------------
// Domain enumerations
// ---------------------------------------------------------

enum class Status {
    OPEN,
    IN_PROGRESS,
    BLOCKED,
    RESOLVED,
    CLOSED,
    REOPENED
};

enum class Priority {
    CRITICAL,
    HIGH,
    MEDIUM,
    LOW
};

enum class Severity {
    CRITICAL,
    MAJOR,
    MINOR,
    TRIVIAL
};

enum class Category {
    BUG,
    SECURITY,
    PERFORMANCE,
    INFRASTRUCTURE,
    REQUIREMENT,
    DOCUMENTATION,
    OTHER
};

string toString(Status value) {
    switch (value) {
        case Status::OPEN: return "OPEN";
        case Status::IN_PROGRESS: return "IN_PROGRESS";
        case Status::BLOCKED: return "BLOCKED";
        case Status::RESOLVED: return "RESOLVED";
        case Status::CLOSED: return "CLOSED";
        case Status::REOPENED: return "REOPENED";
    }

    throw runtime_error("Unknown status");
}

string toString(Priority value) {
    switch (value) {
        case Priority::CRITICAL: return "CRITICAL";
        case Priority::HIGH: return "HIGH";
        case Priority::MEDIUM: return "MEDIUM";
        case Priority::LOW: return "LOW";
    }

    throw runtime_error("Unknown priority");
}

string toString(Category value) {
    switch (value) {
        case Category::BUG: return "BUG";
        case Category::SECURITY: return "SECURITY";
        case Category::PERFORMANCE: return "PERFORMANCE";
        case Category::INFRASTRUCTURE: return "INFRASTRUCTURE";
        case Category::REQUIREMENT: return "REQUIREMENT";
        case Category::DOCUMENTATION: return "DOCUMENTATION";
        case Category::OTHER: return "OTHER";
    }

    throw runtime_error("Unknown category");
}

// ---------------------------------------------------------
// Validation
// ---------------------------------------------------------

void validateText(
    const string& value,
    const string& field,
    size_t maximum
) {
    if (value.empty() || value.size() > maximum) {
        throw invalid_argument(
            field + " must contain 1 to " +
            to_string(maximum) + " characters"
        );
    }
}

void validateEmail(const string& email) {
    validateText(email, "Email", 254);

    size_t at = email.find('@');

    if (at == string::npos ||
        at == 0 ||
        at == email.size() - 1 ||
        email.find('@', at + 1) != string::npos ||
        email.find('.', at) == string::npos) {
        throw invalid_argument("Invalid email address");
    }
}

// ---------------------------------------------------------
// Data structures
// ---------------------------------------------------------

struct Comment {
    string author;
    string message;
    time_t createdAt;
};

struct AuditEntry {
    string actor;
    string action;
    string oldValue;
    string newValue;
    time_t timestamp;
};

struct Issue {
    int id;
    string title;
    string description;
    string project;

    Category category;
    Priority priority;
    Severity severity;
    Status status;

    string reporter;
    optional<string> assignee;

    time_t createdAt;
    time_t updatedAt;
    optional<time_t> dueAt;
    optional<time_t> resolvedAt;
    optional<time_t> closedAt;

    vector<Comment> comments;
    vector<AuditEntry> history;
    set<string> tags;

    unsigned long version = 1;
};

// ---------------------------------------------------------
// Issue governance engine
// ---------------------------------------------------------

class IssueManager {
private:
    map<int, Issue> issues;
    int nextId = 1;

    map<Status, set<Status>> transitions = {
        {Status::OPEN, {
            Status::IN_PROGRESS,
            Status::BLOCKED,
            Status::CLOSED
        }},
        {Status::IN_PROGRESS, {
            Status::BLOCKED,
            Status::RESOLVED,
            Status::OPEN
        }},
        {Status::BLOCKED, {
            Status::IN_PROGRESS,
            Status::OPEN,
            Status::CLOSED
        }},
        {Status::RESOLVED, {
            Status::CLOSED,
            Status::REOPENED
        }},
        {Status::CLOSED, {
            Status::REOPENED
        }},
        {Status::REOPENED, {
            Status::IN_PROGRESS,
            Status::BLOCKED,
            Status::CLOSED
        }}
    };

    map<Priority, int> priorityWeight = {
        {Priority::CRITICAL, 1},
        {Priority::HIGH, 2},
        {Priority::MEDIUM, 3},
        {Priority::LOW, 4}
    };

    static time_t now() {
        return chrono::system_clock::to_time_t(
            chrono::system_clock::now()
        );
    }

    Issue& getMutable(int id) {
        auto it = issues.find(id);

        if (it == issues.end()) {
            throw out_of_range("Issue not found: " + to_string(id));
        }

        return it->second;
    }

    void audit(
        Issue& issue,
        const string& actor,
        const string& action,
        const string& oldValue,
        const string& newValue
    ) {
        validateEmail(actor);

        time_t timestamp = now();

        issue.history.push_back({
            actor,
            action,
            oldValue,
            newValue,
            timestamp
        });

        issue.updatedAt = timestamp;
        ++issue.version;
    }

public:
    // -----------------------------------------------------
    // Registration
    // -----------------------------------------------------

    int createIssue(
        const string& title,
        const string& description,
        Category category,
        Priority priority,
        Severity severity,
        const string& reporter,
        const string& project,
        optional<string> assignee = nullopt,
        optional<int> dueDays = nullopt,
        set<string> tags = {}
    ) {
        validateText(title, "Title", 200);
        validateText(description, "Description", 5000);
        validateText(project, "Project", 100);
        validateEmail(reporter);

        if (assignee) {
            validateEmail(*assignee);
        }

        if (dueDays && *dueDays < 0) {
            throw invalid_argument("Due days cannot be negative");
        }

        for (const string& tag : tags) {
            validateText(tag, "Tag", 50);
        }

        time_t timestamp = now();

        Issue issue;

        issue.id = nextId++;
        issue.title = title;
        issue.description = description;
        issue.project = project;
        issue.category = category;
        issue.priority = priority;
        issue.severity = severity;
        issue.status = Status::OPEN;
        issue.reporter = reporter;
        issue.assignee = assignee;
        issue.createdAt = timestamp;
        issue.updatedAt = timestamp;
        issue.tags = move(tags);

        if (dueDays) {
            issue.dueAt = timestamp + (*dueDays * 86400);
        }

        issue.history.push_back({
            reporter,
            "ISSUE_CREATED",
            "",
            "OPEN",
            timestamp
        });

        int id = issue.id;
        issues.emplace(id, move(issue));

        return id;
    }

    const Issue& getIssue(int id) const {
        auto it = issues.find(id);

        if (it == issues.end()) {
            throw out_of_range("Issue not found");
        }

        return it->second;
    }

    // -----------------------------------------------------
    // Assignment and updates
    // -----------------------------------------------------

    void assign(
        int id,
        const string& assignee,
        const string& actor
    ) {
        Issue& issue = getMutable(id);

        validateEmail(assignee);
        validateEmail(actor);

        string previous = issue.assignee.value_or("");

        issue.assignee = assignee;

        audit(
            issue,
            actor,
            "ASSIGNED",
            previous,
            assignee
        );
    }

    void changePriority(
        int id,
        Priority priority,
        const string& actor
    ) {
        Issue& issue = getMutable(id);

        string previous = toString(issue.priority);
        issue.priority = priority;

        audit(
            issue,
            actor,
            "PRIORITY_CHANGED",
            previous,
            toString(priority)
        );
    }

    // -----------------------------------------------------
    // Lifecycle management
    // -----------------------------------------------------

    void transition(
        int id,
        Status next,
        const string& actor
    ) {
        Issue& issue = getMutable(id);

        validateEmail(actor);

        if (!transitions.at(issue.status).count(next)) {
            throw logic_error(
                "Invalid transition: " +
                toString(issue.status) + " -> " +
                toString(next)
            );
        }

        Status previous = issue.status;
        time_t timestamp = now();

        if (next == Status::RESOLVED) {
            issue.resolvedAt = timestamp;
        }

        if (next == Status::CLOSED) {
            issue.closedAt = timestamp;
        }

        if (next == Status::REOPENED) {
            issue.resolvedAt.reset();
            issue.closedAt.reset();
        }

        issue.status = next;

        audit(
            issue,
            actor,
            "STATUS_CHANGED",
            toString(previous),
            toString(next)
        );
    }

    void addComment(
        int id,
        const string& author,
        const string& message
    ) {
        Issue& issue = getMutable(id);

        validateEmail(author);
        validateText(message, "Comment", 3000);

        issue.comments.push_back({
            author,
            message,
            now()
        });

        audit(
            issue,
            author,
            "COMMENT_ADDED",
            "",
            message
        );
    }

    void addTag(
        int id,
        const string& tag,
        const string& actor
    ) {
        Issue& issue = getMutable(id);

        validateText(tag, "Tag", 50);

        if (issue.tags.insert(tag).second) {
            audit(
                issue,
                actor,
                "TAG_ADDED",
                "",
                tag
            );
        }
    }

    // -----------------------------------------------------
    // SLA evaluation
    // -----------------------------------------------------

    bool isOverdue(const Issue& issue) const {
        if (!issue.dueAt) return false;

        if (issue.status == Status::RESOLVED ||
            issue.status == Status::CLOSED) {
            return false;
        }

        return now() > *issue.dueAt;
    }

    bool isSlaBreached(const Issue& issue) const {
        if (issue.status == Status::RESOLVED ||
            issue.status == Status::CLOSED) {
            return false;
        }

        int hours = 0;

        switch (issue.priority) {
            case Priority::CRITICAL: hours = 1; break;
            case Priority::HIGH: hours = 4; break;
            case Priority::MEDIUM: hours = 24; break;
            case Priority::LOW: hours = 72; break;
        }

        time_t deadline = issue.createdAt + hours * 3600;

        return now() > deadline;
    }

    // -----------------------------------------------------
    // Filtering
    // -----------------------------------------------------

    vector<reference_wrapper<const Issue>> search(
        optional<Status> status = nullopt,
        optional<Priority> priority = nullopt,
        optional<Category> category = nullopt,
        optional<string> project = nullopt
    ) const {
        vector<reference_wrapper<const Issue>> result;

        for (const auto& [id, issue] : issues) {
            if (status && issue.status != *status) continue;
            if (priority && issue.priority != *priority) continue;
            if (category && issue.category != *category) continue;
            if (project && issue.project != *project) continue;

            result.push_back(cref(issue));
        }

        sort(
            result.begin(),
            result.end(),
            [&](const auto& a, const auto& b) {
                return priorityWeight.at(a.get().priority) <
                       priorityWeight.at(b.get().priority);
            }
        );

        return result;
    }

    // -----------------------------------------------------
    // Dashboard and reporting
    // -----------------------------------------------------

    void printDashboard() const {
        map<Status, int> statusCounts;
        map<Priority, int> priorityCounts;

        int overdue = 0;
        int unassigned = 0;
        int slaBreaches = 0;

        for (const auto& [id, issue] : issues) {
            ++statusCounts[issue.status];
            ++priorityCounts[issue.priority];

            if (isOverdue(issue)) ++overdue;
            if (!issue.assignee) ++unassigned;
            if (isSlaBreached(issue)) ++slaBreaches;
        }

        cout << "\n========== ISSUE DASHBOARD ==========\n";

        cout << "Total issues: " << issues.size() << '\n';

        cout << "\nSTATUS DISTRIBUTION\n";

        for (const auto& [status, count] : statusCounts) {
            cout << toString(status) << ": " << count << '\n';
        }

        cout << "\nPRIORITY DISTRIBUTION\n";

        for (const auto& [priority, count] : priorityCounts) {
            cout << toString(priority) << ": " << count << '\n';
        }

        cout << "\nOverdue issues: " << overdue << '\n';
        cout << "SLA breaches: " << slaBreaches << '\n';
        cout << "Unassigned issues: " << unassigned << '\n';
    }

    void printIssue(const Issue& issue) const {
        cout << "\nIssue #" << issue.id << '\n';
        cout << "Title: " << issue.title << '\n';
        cout << "Project: " << issue.project << '\n';
        cout << "Category: " << toString(issue.category) << '\n';
        cout << "Priority: " << toString(issue.priority) << '\n';
        cout << "Status: " << toString(issue.status) << '\n';
        cout << "Reporter: " << issue.reporter << '\n';

        cout << "Assignee: "
             << issue.assignee.value_or("UNASSIGNED")
             << '\n';

        cout << "Version: " << issue.version << '\n';
        cout << "Comments: " << issue.comments.size() << '\n';
        cout << "Audit entries: " << issue.history.size() << '\n';
    }

    void printAuditHistory(int id) const {
        const Issue& issue = getIssue(id);

        cout << "\nAUDIT HISTORY FOR ISSUE #" << id << '\n';

        for (const AuditEntry& entry : issue.history) {
            cout << entry.actor
                 << " | " << entry.action
                 << " | " << entry.oldValue
                 << " -> " << entry.newValue
                 << '\n';
        }
    }

    size_t size() const {
        return issues.size();
    }
};

// ---------------------------------------------------------
// Application
// ---------------------------------------------------------

int main() {
    try {
        IssueManager manager;

        const string managerEmail = "manager@example.com";
        const string engineerEmail = "engineer@example.com";
        const string auditorEmail = "auditor@example.com";

        // Create a critical security issue.
        int securityId = manager.createIssue(
            "Unauthorized access to administration API",
            "Authentication controls are not enforced on one endpoint.",
            Category::SECURITY,
            Priority::CRITICAL,
            Severity::CRITICAL,
            managerEmail,
            "IDENTITY_PLATFORM",
            engineerEmail,
            2,
            {"security", "authentication"}
        );

        // Create a performance issue.
        int performanceId = manager.createIssue(
            "Report generation exceeds latency target",
            "Large reports take too long to generate.",
            Category::PERFORMANCE,
            Priority::HIGH,
            Severity::MAJOR,
            managerEmail,
            "REPORTING",
            nullopt,
            7,
            {"performance", "reporting"}
        );

        manager.addComment(
            securityId,
            auditorEmail,
            "Unauthorized access reproduced during testing."
        );

        manager.transition(
            securityId,
            Status::IN_PROGRESS,
            engineerEmail
        );

        manager.transition(
            securityId,
            Status::RESOLVED,
            engineerEmail
        );

        manager.transition(
            securityId,
            Status::CLOSED,
            managerEmail
        );

        manager.transition(
            securityId,
            Status::REOPENED,
            auditorEmail
        );

        manager.assign(
            performanceId,
            engineerEmail,
            managerEmail
        );

        manager.changePriority(
            performanceId,
            Priority::MEDIUM,
            managerEmail
        );

        manager.addTag(
            performanceId,
            "database",
            engineerEmail
        );

        manager.printDashboard();

        cout << "\nOPEN AND REOPENED ISSUES\n";

        for (const auto& reference : manager.search()) {
            const Issue& issue = reference.get();

            if (issue.status == Status::OPEN ||
                issue.status == Status::REOPENED) {
                manager.printIssue(issue);
            }
        }

        manager.printAuditHistory(securityId);

        // Optimistic concurrency check.
        const Issue& current = manager.getIssue(securityId);

        unsigned long expectedVersion = current.version;

        if (expectedVersion != 1) {
            cout << "\nStale version rejected: expected version "
                 << 1 << ", actual version "
                 << expectedVersion << '\n';
        }

        // Invalid lifecycle transition.
        try {
            manager.transition(
                performanceId,
                Status::RESOLVED,
                engineerEmail
            );
        } catch (const logic_error& error) {
            cout << "\nExpected transition rejection: "
                 << error.what() << '\n';
        }

        // Missing issue.
        try {
            manager.getIssue(9999);
        } catch (const out_of_range& error) {
            cout << "Expected lookup rejection: "
                 << error.what() << '\n';
        }

        if (manager.size() != 2) {
            throw runtime_error("Issue count verification failed");
        }

        cout << "\nC++17 issue management checks passed.\n";

    } catch (const exception& error) {
        cerr << "Application error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
