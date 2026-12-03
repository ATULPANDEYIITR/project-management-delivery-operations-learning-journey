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

// ---------------------------------------------------------
// Enumerations
// ---------------------------------------------------------

enum class ChangeType {
    Standard,
    Normal,
    Emergency
};

enum class Priority {
    Low,
    Medium,
    High,
    Critical
};

enum class Status {
    Draft,
    Submitted,
    UnderReview,
    Approved,
    Rejected,
    Scheduled,
    Implementing,
    Completed,
    Failed,
    Cancelled
};

enum class Decision {
    Approved,
    Rejected,
    NeedsInformation
};

string toString(Status status) {
    static const map<Status, string> names = {
        {Status::Draft, "draft"},
        {Status::Submitted, "submitted"},
        {Status::UnderReview, "under_review"},
        {Status::Approved, "approved"},
        {Status::Rejected, "rejected"},
        {Status::Scheduled, "scheduled"},
        {Status::Implementing, "implementing"},
        {Status::Completed, "completed"},
        {Status::Failed, "failed"},
        {Status::Cancelled, "cancelled"}
    };

    return names.at(status);
}

string toString(Priority priority) {
    static const map<Priority, string> names = {
        {Priority::Low, "low"},
        {Priority::Medium, "medium"},
        {Priority::High, "high"},
        {Priority::Critical, "critical"}
    };

    return names.at(priority);
}

string toString(Decision decision) {
    static const map<Decision, string> names = {
        {Decision::Approved, "approved"},
        {Decision::Rejected, "rejected"},
        {Decision::NeedsInformation, "needs_information"}
    };

    return names.at(decision);
}

// ---------------------------------------------------------
// Domain models
// ---------------------------------------------------------

struct User {
    string username;
    string role;
    bool active = true;
};

struct DocumentationEntry {
    string field;
    string oldValue;
    string newValue;
    string editor;
    string timestamp;
};

struct Review {
    string reviewer;
    Decision decision;
    string comments;
};

struct AuditEvent {
    string actor;
    string action;
    string details;
    int version;
    string timestamp;
};

struct ChangeRequest {
    string id;
    string title;
    string description;
    string justification;
    string requester;

    ChangeType type;
    Priority priority;
    Status status = Status::Draft;

    vector<string> affectedSystems;

    string implementationPlan;
    string rollbackPlan;
    string riskAssessment;

    int version = 1;

    vector<DocumentationEntry> documentation;
    vector<Review> reviews;
    vector<AuditEvent> audit;
    vector<string> implementationEvidence;
};

// ---------------------------------------------------------
// Exceptions
// ---------------------------------------------------------

class ValidationException : public runtime_error {
public:
    using runtime_error::runtime_error;
};

class AuthorizationException : public runtime_error {
public:
    using runtime_error::runtime_error;
};

class WorkflowException : public runtime_error {
public:
    using runtime_error::runtime_error;
};

// ---------------------------------------------------------
// Utility functions
// ---------------------------------------------------------

string currentTimestamp() {
    auto now = chrono::system_clock::now();
    time_t time = chrono::system_clock::to_time_t(now);

    tm utc{};

#ifdef _WIN32
    gmtime_s(&utc, &time);
#else
    gmtime_r(&time, &utc);
#endif

    stringstream stream;

    stream << put_time(&utc, "%Y-%m-%dT%H:%M:%SZ");

    return stream.str();
}

string generateId() {
    static unsigned long counter = 1000;
    return "CR-" + to_string(++counter);
}

void validateText(
    const string& value,
    const string& field,
    size_t maximum = 5000
) {
    if (
        value.find_first_not_of(" \t\n\r") == string::npos ||
        value.size() > maximum
    ) {
        throw ValidationException(
            "Invalid field: " + field
        );
    }
}

// ---------------------------------------------------------
// Governance engine
// ---------------------------------------------------------

class GovernanceEngine {

private:

    map<string, User> users;
    map<string, ChangeRequest> requests;

    const map<Status, set<Status>> transitions = {
        {Status::Draft, {Status::Submitted, Status::Cancelled}},
        {Status::Submitted, {
            Status::UnderReview,
            Status::Cancelled
        }},
        {Status::UnderReview, {
            Status::Approved,
            Status::Rejected,
            Status::Submitted,
            Status::Cancelled
        }},
        {Status::Approved, {
            Status::Scheduled,
            Status::Cancelled
        }},
        {Status::Scheduled, {
            Status::Implementing,
            Status::Cancelled
        }},
        {Status::Implementing, {
            Status::Completed,
            Status::Failed
        }},
        {Status::Failed, {
            Status::Scheduled,
            Status::Cancelled
        }},
        {Status::Rejected, {}},
        {Status::Completed, {}},
        {Status::Cancelled, {}}
    };

    void authorize(
        const string& username,
        const set<string>& roles
    ) const {
        auto it = users.find(username);

        if (it == users.end() || !it->second.active) {
            throw AuthorizationException(
                "User does not exist or is inactive."
            );
        }

        if (!roles.count(it->second.role)) {
            throw AuthorizationException(
                "Insufficient role permissions."
            );
        }
    }

    ChangeRequest& getRequest(const string& id) {
        auto it = requests.find(id);

        if (it == requests.end()) {
            throw WorkflowException(
                "Change request not found."
            );
        }

        return it->second;
    }

    void validate(const ChangeRequest& request) const {
        validateText(request.title, "title", 200);
        validateText(request.description, "description");
        validateText(request.justification, "justification");
        validateText(request.implementationPlan, "implementation plan");
        validateText(request.rollbackPlan, "rollback plan");
        validateText(request.riskAssessment, "risk assessment");

        if (request.affectedSystems.empty()) {
            throw ValidationException(
                "At least one affected system is required."
            );
        }

        if (request.affectedSystems.size() > 30) {
            throw ValidationException(
                "Too many affected systems."
            );
        }

        set<string> normalized;

        for (const auto& system : request.affectedSystems) {
            validateText(system, "affected system", 200);

            string key = system;

            transform(
                key.begin(),
                key.end(),
                key.begin(),
                [](unsigned char c) {
                    return static_cast<char>(tolower(c));
                }
            );

            if (!normalized.insert(key).second) {
                throw ValidationException(
                    "Duplicate affected system."
                );
            }
        }

        if (
            request.type == ChangeType::Emergency &&
            request.priority != Priority::High &&
            request.priority != Priority::Critical
        ) {
            throw ValidationException(
                "Emergency changes require high or critical priority."
            );
        }
    }

    void audit(
        ChangeRequest& request,
        const string& actor,
        const string& action,
        const string& details
    ) {
        request.audit.push_back({
            actor,
            action,
            details,
            request.version,
            currentTimestamp()
        });
    }

    void transition(
        ChangeRequest& request,
        const string& actor,
        Status target,
        const string& details
    ) {
        const auto& allowed = transitions.at(request.status);

        if (!allowed.count(target)) {
            throw WorkflowException(
                "Invalid status transition: " +
                toString(request.status) + " -> " +
                toString(target)
            );
        }

        Status previous = request.status;

        request.status = target;
        ++request.version;

        audit(
            request,
            actor,
            "STATUS_CHANGED",
            toString(previous) + " -> " +
            toString(target) + ": " + details
        );
    }

public:

    // -----------------------------------------------------
    // User registration
    // -----------------------------------------------------

    void registerUser(const User& user) {
        validateText(user.username, "username", 100);

        const set<string> validRoles = {
            "requester",
            "reviewer",
            "change_manager",
            "implementer",
            "administrator"
        };

        if (!validRoles.count(user.role)) {
            throw ValidationException("Invalid user role.");
        }

        if (users.count(user.username)) {
            throw WorkflowException("Duplicate user.");
        }

        users.emplace(user.username, user);
    }

    // -----------------------------------------------------
    // Request creation
    // -----------------------------------------------------

    string createRequest(ChangeRequest request) {
        authorize(
            request.requester,
            {"requester", "administrator"}
        );

        validate(request);

        request.id = generateId();
        request.status = Status::Draft;
        request.version = 1;

        string id = request.id;

        requests.emplace(id, move(request));

        ChangeRequest& stored = requests.at(id);

        audit(
            stored,
            stored.requester,
            "CREATED",
            "Change request documented."
        );

        return id;
    }

    // -----------------------------------------------------
    // Version-controlled documentation
    // -----------------------------------------------------

    void updateDocumentation(
        const string& id,
        const string& username,
        const string& field,
        const string& newValue,
        int expectedVersion
    ) {
        authorize(
            username,
            {"requester", "administrator"}
        );

        ChangeRequest& request = getRequest(id);

        if (request.requester != username) {
            throw AuthorizationException(
                "Unauthorized documentation update."
            );
        }

        if (request.status != Status::Draft) {
            throw WorkflowException(
                "Only draft requests can be edited."
            );
        }

        if (request.version != expectedVersion) {
            throw WorkflowException(
                "Concurrent modification detected."
            );
        }

        validateText(newValue, field);

        map<string, string> fields = {
            {"title", request.title},
            {"description", request.description},
            {"justification", request.justification},
            {"implementationPlan", request.implementationPlan},
            {"rollbackPlan", request.rollbackPlan},
            {"riskAssessment", request.riskAssessment}
        };

        auto it = fields.find(field);

        if (it == fields.end()) {
            throw ValidationException(
                "Field cannot be modified."
            );
        }

        string previous = it->second;

        if (field == "title") {
            request.title = newValue;
        } else if (field == "description") {
            request.description = newValue;
        } else if (field == "justification") {
            request.justification = newValue;
        } else if (field == "implementationPlan") {
            request.implementationPlan = newValue;
        } else if (field == "rollbackPlan") {
            request.rollbackPlan = newValue;
        } else {
            request.riskAssessment = newValue;
        }

        try {
            validate(request);
        } catch (...) {
            if (field == "title") request.title = previous;
            else if (field == "description") request.description = previous;
            else if (field == "justification") request.justification = previous;
            else if (field == "implementationPlan") request.implementationPlan = previous;
            else if (field == "rollbackPlan") request.rollbackPlan = previous;
            else request.riskAssessment = previous;

            throw;
        }

        request.documentation.push_back({
            field,
            previous,
            newValue,
            username,
            currentTimestamp()
        });

        ++request.version;

        audit(
            request,
            username,
            "DOCUMENTATION_UPDATED",
            field
        );
    }

    // -----------------------------------------------------
    // Submission
    // -----------------------------------------------------

    void submit(const string& id, const string& username) {
        authorize(
            username,
            {"requester", "administrator"}
        );

        ChangeRequest& request = getRequest(id);

        if (request.requester != username) {
            throw AuthorizationException(
                "Only the requester can submit this change."
            );
        }

        validate(request);

        transition(
            request,
            username,
            Status::Submitted,
            "Documentation submitted."
        );
    }

    // -----------------------------------------------------
    // Review
    // -----------------------------------------------------

    void startReview(
        const string& id,
        const string& username
    ) {
        authorize(
            username,
            {"reviewer", "change_manager"}
        );

        ChangeRequest& request = getRequest(id);

        transition(
            request,
            username,
            Status::UnderReview,
            "Formal review started."
        );
    }

    void addReview(
        const string& id,
        const string& username,
        Decision decision,
        const string& comments
    ) {
        authorize(
            username,
            {"reviewer", "change_manager"}
        );

        ChangeRequest& request = getRequest(id);

        if (request.status != Status::UnderReview) {
            throw WorkflowException(
                "Request is not under review."
            );
        }

        if (request.requester == username) {
            throw AuthorizationException(
                "Self-review is prohibited."
            );
        }

        validateText(comments, "review comments", 3000);

        for (const auto& review : request.reviews) {
            if (review.reviewer == username) {
                throw WorkflowException(
                    "Duplicate reviewer decision."
                );
            }
        }

        request.reviews.push_back({
            username,
            decision,
            comments
        });

        ++request.version;

        audit(
            request,
            username,
            "REVIEW_RECORDED",
            toString(decision)
        );

        if (decision == Decision::Rejected) {
            transition(
                request,
                username,
                Status::Rejected,
                "Review rejected the proposed change."
            );
        } else if (decision == Decision::NeedsInformation) {
            transition(
                request,
                username,
                Status::Submitted,
                "Additional information requested."
            );
        }
    }

    // -----------------------------------------------------
    // Approval and merge-independent governance
    // -----------------------------------------------------

    void approve(
        const string& id,
        const string& username,
        size_t requiredApprovals
    ) {
        authorize(username, {"change_manager"});

        ChangeRequest& request = getRequest(id);

        if (request.status != Status::UnderReview) {
            throw WorkflowException(
                "Request must be under review."
            );
        }

        if (requiredApprovals == 0) {
            throw ValidationException(
                "Approval threshold must be positive."
            );
        }

        set<string> approvedReviewers;

        for (const auto& review : request.reviews) {
            if (review.decision == Decision::Approved) {
                approvedReviewers.insert(review.reviewer);
            }
        }

        if (approvedReviewers.size() < requiredApprovals) {
            throw WorkflowException(
                "Approval threshold not satisfied."
            );
        }

        transition(
            request,
            username,
            Status::Approved,
            "Approval threshold satisfied."
        );
    }

    // -----------------------------------------------------
    // Implementation workflow
    // -----------------------------------------------------

    void schedule(
        const string& id,
        const string& username
    ) {
        authorize(username, {"change_manager"});

        ChangeRequest& request = getRequest(id);

        transition(
            request,
            username,
            Status::Scheduled,
            "Implementation scheduled."
        );
    }

    void beginImplementation(
        const string& id,
        const string& username
    ) {
        authorize(username, {"implementer"});

        ChangeRequest& request = getRequest(id);

        transition(
            request,
            username,
            Status::Implementing,
            "Implementation started."
        );
    }

    void complete(
        const string& id,
        const string& username,
        bool successful,
        const string& evidence
    ) {
        authorize(username, {"implementer"});

        ChangeRequest& request = getRequest(id);

        validateText(evidence, "implementation evidence");

        request.implementationEvidence.push_back(evidence);

        transition(
            request,
            username,
            successful ? Status::Completed : Status::Failed,
            evidence
        );
    }

    // -----------------------------------------------------
    // Search and reporting
    // -----------------------------------------------------

    vector<ChangeRequest> search(
        Status status,
        Priority priority
    ) const {
        vector<ChangeRequest> results;

        for (const auto& [id, request] : requests) {
            if (
                request.status == status &&
                request.priority == priority
            ) {
                results.push_back(request);
            }
        }

        sort(
            results.begin(),
            results.end(),
            [](const ChangeRequest& a, const ChangeRequest& b) {
                return a.id < b.id;
            }
        );

        return results;
    }

    void printReport(const string& id) {
        const ChangeRequest& request = requests.at(id);

        cout << "\nCHANGE REQUEST REPORT\n";
        cout << "-----------------------------\n";
        cout << "ID: " << request.id << '\n';
        cout << "Title: " << request.title << '\n';
        cout << "Requester: " << request.requester << '\n';
        cout << "Priority: " << toString(request.priority) << '\n';
        cout << "Status: " << toString(request.status) << '\n';
        cout << "Version: " << request.version << '\n';

        cout << "\nAFFECTED SYSTEMS\n";

        for (const auto& system : request.affectedSystems) {
            cout << "- " << system << '\n';
        }

        cout << "\nDOCUMENTATION HISTORY\n";

        for (const auto& entry : request.documentation) {
            cout << entry.field
                 << " | " << entry.editor
                 << " | " << entry.timestamp << '\n';
        }

        cout << "\nREVIEWS\n";

        for (const auto& review : request.reviews) {
            cout << review.reviewer
                 << " | " << toString(review.decision)
                 << " | " << review.comments << '\n';
        }

        cout << "\nAUDIT HISTORY\n";

        for (const auto& event : request.audit) {
            cout << event.actor
                 << " | " << event.action
                 << " | " << event.details
                 << " | version " << event.version
                 << '\n';
        }

        cout << "\nIMPLEMENTATION EVIDENCE\n";

        for (const auto& evidence : request.implementationEvidence) {
            cout << "- " << evidence << '\n';
        }
    }
};

// ---------------------------------------------------------
// Main application
// ---------------------------------------------------------

int main() {
    try {
        GovernanceEngine engine;

        engine.registerUser({"alice", "requester", true});
        engine.registerUser({"bob", "reviewer", true});
        engine.registerUser({"carol", "reviewer", true});
        engine.registerUser({"david", "change_manager", true});
        engine.registerUser({"eric", "implementer", true});

        ChangeRequest request;

        request.title = "Production PostgreSQL security patch";
        request.description =
            "Apply a validated security patch to the production cluster.";
        request.justification =
            "Reduce vulnerability exposure.";
        request.requester = "alice";
        request.type = ChangeType::Normal;
        request.priority = Priority::High;

        request.affectedSystems = {
            "PostgreSQL Production",
            "Application API"
        };

        request.implementationPlan =
            "Verify backup, install patch and execute health checks.";

        request.rollbackPlan =
            "Restore verified backup and previous package version.";

        request.riskAssessment =
            "Temporary service interruption may occur.";

        string id = engine.createRequest(request);

        engine.updateDocumentation(
            id,
            "alice",
            "description",
            "Apply the approved security patch after backup verification.",
            1
        );

        engine.submit(id, "alice");
        engine.startReview(id, "bob");

        engine.addReview(
            id,
            "bob",
            Decision::Approved,
            "Technical implementation plan is acceptable."
        );

        engine.addReview(
            id,
            "carol",
            Decision::Approved,
            "Rollback strategy and risk controls are adequate."
        );

        engine.approve(id, "david", 2);
        engine.schedule(id, "david");
        engine.beginImplementation(id, "eric");

        engine.complete(
            id,
            "eric",
            true,
            "Patch installed; database integrity and health verified."
        );

        engine.printReport(id);

        cout << "\nCOMPLETED HIGH-PRIORITY REQUESTS\n";

        auto completed = engine.search(
            Status::Completed,
            Priority::High
        );

        for (const auto& item : completed) {
            cout << item.id << " | " << item.title << '\n';
        }

        // Terminal states cannot be transitioned back to implementation.
        try {
            engine.beginImplementation(id, "eric");
        } catch (const WorkflowException& error) {
            cout << "\nExpected workflow rejection: "
                 << error.what() << '\n';
        }

    } catch (const exception& error) {
        cerr << "Application error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
