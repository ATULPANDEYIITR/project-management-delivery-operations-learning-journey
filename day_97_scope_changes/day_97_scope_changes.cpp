#include <algorithm>
#include <chrono>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <map>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * Scope Change Governance and Merge-Independent Approval Engine
 * Standard: C++17
 *
 * Models:
 * - Approved scope baseline
 * - Scope change proposals
 * - Impact assessment
 * - Approval and rejection
 * - Role-based authorization
 * - State transitions
 * - Baseline versioning
 * - Dependency validation
 * - Audit records
 */

using namespace std;

enum class ChangeType {
    Addition,
    Modification,
    Removal
};

enum class Status {
    Submitted,
    UnderReview,
    Approved,
    Rejected,
    Implementing,
    Completed,
    Withdrawn
};

enum class Risk {
    Low,
    Medium,
    High,
    Critical
};

enum class Role {
    ProjectManager,
    TechnicalLead,
    Sponsor,
    FinanceManager,
    RiskOfficer
};

enum class Decision {
    Approve,
    Reject
};

string toString(Status status) {
    switch (status) {
        case Status::Submitted: return "SUBMITTED";
        case Status::UnderReview: return "UNDER_REVIEW";
        case Status::Approved: return "APPROVED";
        case Status::Rejected: return "REJECTED";
        case Status::Implementing: return "IMPLEMENTING";
        case Status::Completed: return "COMPLETED";
        case Status::Withdrawn: return "WITHDRAWN";
    }
    throw runtime_error("Unknown status");
}

string toString(Risk risk) {
    switch (risk) {
        case Risk::Low: return "LOW";
        case Risk::Medium: return "MEDIUM";
        case Risk::High: return "HIGH";
        case Risk::Critical: return "CRITICAL";
    }
    throw runtime_error("Unknown risk");
}

string timestamp() {
    auto now = chrono::system_clock::now();
    time_t time = chrono::system_clock::to_time_t(now);

    stringstream stream;
    stream << put_time(gmtime(&time), "%Y-%m-%dT%H:%M:%SZ");
    return stream.str();
}

void requireText(const string& value, const string& field) {
    if (value.empty() ||
        all_of(value.begin(), value.end(),
               [](unsigned char c) { return isspace(c); })) {
        throw invalid_argument(field + " cannot be empty");
    }
}

struct ScopeItem {
    string id;
    string name;
    string deliverable;
    vector<string> acceptanceCriteria;
    set<string> dependencies;

    void validate() const {
        requireText(id, "Item ID");
        requireText(name, "Item name");
        requireText(deliverable, "Deliverable");

        if (acceptanceCriteria.empty()) {
            throw invalid_argument("Acceptance criteria are required");
        }

        for (const auto& criterion : acceptanceCriteria) {
            requireText(criterion, "Acceptance criterion");
        }
    }
};

struct ImpactAssessment {
    double cost = 0;
    int scheduleDays = 0;
    int resources = 0;
    Risk risk = Risk::Low;
    string technicalImpact;
    string operationalImpact;

    void validate() const {
        if (!isfinite(cost) || cost < 0 ||
            scheduleDays < 0 || resources < 0) {
            throw invalid_argument("Invalid impact values");
        }

        requireText(technicalImpact, "Technical impact");
        requireText(operationalImpact, "Operational impact");
    }
};

struct Approval {
    string actor;
    Decision decision;
    string reason;
    string time;
};

struct ChangeRequest {
    int id;
    string title;
    string description;
    string requester;
    string affectedItem;
    ChangeType type;
    Status status = Status::Submitted;
    Risk priority = Risk::Medium;
    int baseVersion = 1;
    bool assessed = false;

    ScopeItem proposedItem;
    ImpactAssessment impact;

    map<string, Approval> approvals;
    vector<string> history;
};

struct Baseline {
    int version;
    map<string, ScopeItem> items;
    string approvedBy;
    string createdAt;
};

struct AuditEvent {
    string actor;
    string action;
    string details;
    string time;
    int baselineVersion;
};

class ScopeGovernance {
private:
    string projectName;
    double projectBudget;
    int maximumScheduleDays;
    double approvalLimit;

    map<string, Role> users;
    vector<Baseline> baselines;
    map<int, ChangeRequest> requests;
    vector<AuditEvent> audit;

    int nextRequestId = 1;

    const Baseline& currentBaseline() const {
        return baselines.back();
    }

    void authorize(const string& actor, const vector<Role>& allowed) const {
        auto it = users.find(actor);

        if (it == users.end()) {
            throw runtime_error("Unknown user");
        }

        if (find(allowed.begin(), allowed.end(), it->second) == allowed.end()) {
            throw runtime_error("User is not authorized");
        }
    }

    void log(
        const string& actor,
        const string& action,
        const string& details
    ) {
        audit.push_back({
            actor,
            action,
            details,
            timestamp(),
            currentBaseline().version
        });
    }

    void transition(
        ChangeRequest& request,
        Status next,
        const string& actor,
        const string& reason
    ) {
        static const map<Status, set<Status>> allowed = {
            {Status::Submitted, {Status::UnderReview, Status::Withdrawn}},
            {Status::UnderReview, {
                Status::Approved,
                Status::Rejected,
                Status::Withdrawn
            }},
            {Status::Approved, {Status::Implementing}},
            {Status::Implementing, {Status::Completed}},
            {Status::Rejected, {}},
            {Status::Completed, {}},
            {Status::Withdrawn, {}}
        };

        if (!allowed.at(request.status).count(next)) {
            throw runtime_error(
                "Invalid transition from " + toString(request.status) +
                " to " + toString(next)
            );
        }

        string event = toString(request.status) + " -> " +
                       toString(next) + ": " + reason;

        request.status = next;
        request.history.push_back(timestamp() + " " + event);

        log(actor, "STATE_TRANSITION", event);
    }

    ChangeRequest& getRequest(int id) {
        auto it = requests.find(id);

        if (it == requests.end()) {
            throw invalid_argument("Change request does not exist");
        }

        return it->second;
    }

    vector<string> evaluate(const ChangeRequest& request) const {
        vector<string> failures;

        if (!request.assessed) {
            failures.push_back("Impact assessment missing");
            return failures;
        }

        const auto& impact = request.impact;

        if (impact.cost > projectBudget) {
            failures.push_back("Project budget exceeded");
        }

        if (impact.scheduleDays > maximumScheduleDays) {
            failures.push_back("Schedule limit exceeded");
        }

        if (impact.cost > approvalLimit) {
            failures.push_back("Additional financial authorization required");
        }

        if (impact.risk == Risk::Critical) {
            failures.push_back("Critical risk requires risk authorization");
        }

        if (request.type == ChangeType::Removal) {
            for (const auto& [id, item] : currentBaseline().items) {
                if (id != request.affectedItem &&
                    item.dependencies.count(request.affectedItem)) {
                    failures.push_back(
                        "Another scope item depends on the removal target"
                    );
                }
            }
        }

        return failures;
    }

public:
    ScopeGovernance(
        string name,
        double budget,
        int maximumDays,
        double authorizationLimit,
        vector<ScopeItem> initialItems
    ) :
        projectName(move(name)),
        projectBudget(budget),
        maximumScheduleDays(maximumDays),
        approvalLimit(authorizationLimit) {

        requireText(projectName, "Project name");

        if (!isfinite(budget) || budget <= 0 ||
            maximumDays <= 0 ||
            !isfinite(authorizationLimit) ||
            authorizationLimit < 0) {
            throw invalid_argument("Invalid project constraints");
        }

        map<string, ScopeItem> items;

        for (const auto& item : initialItems) {
            item.validate();

            if (!items.emplace(item.id, item).second) {
                throw invalid_argument("Duplicate baseline item");
            }
        }

        if (items.empty()) {
            throw invalid_argument("Initial baseline cannot be empty");
        }

        for (const auto& [id, item] : items) {
            for (const auto& dependency : item.dependencies) {
                if (!items.count(dependency)) {
                    throw invalid_argument("Unknown scope dependency");
                }
            }
        }

        baselines.push_back({
            1,
            items,
            "project_sponsor",
            timestamp()
        });

        users = {
            {"pm", Role::ProjectManager},
            {"engineer", Role::TechnicalLead},
            {"sponsor", Role::Sponsor},
            {"finance", Role::FinanceManager},
            {"risk", Role::RiskOfficer}
        };
    }

    int submit(
        const string& actor,
        const string& title,
        const string& description,
        ChangeType type,
        const string& affectedItem,
        const ScopeItem& proposedItem
    ) {
        authorize(actor, {
            Role::ProjectManager,
            Role::TechnicalLead,
            Role::Sponsor
        });

        requireText(title, "Title");
        requireText(description, "Description");
        requireText(affectedItem, "Affected item");

        bool exists = currentBaseline().items.count(affectedItem) != 0;

        if (type == ChangeType::Addition && exists) {
            throw invalid_argument("Item already exists");
        }

        if (type != ChangeType::Addition && !exists) {
            throw invalid_argument("Affected item does not exist");
        }

        if (type != ChangeType::Removal) {
            proposedItem.validate();

            if (proposedItem.id != affectedItem) {
                throw invalid_argument("Proposed item ID mismatch");
            }
        }

        int id = nextRequestId++;

        ChangeRequest request;
        request.id = id;
        request.title = title;
        request.description = description;
        request.requester = actor;
        request.affectedItem = affectedItem;
        request.type = type;
        request.baseVersion = currentBaseline().version;

        if (type != ChangeType::Removal) {
            request.proposedItem = proposedItem;
        }

        requests.emplace(id, move(request));

        log(actor, "CHANGE_SUBMITTED", to_string(id));
        return id;
    }

    void assess(
        int id,
        const string& actor,
        const ImpactAssessment& impact
    ) {
        authorize(actor, {
            Role::ProjectManager,
            Role::TechnicalLead,
            Role::FinanceManager
        });

        ChangeRequest& request = getRequest(id);

        if (request.status != Status::Submitted &&
            request.status != Status::UnderReview) {
            throw runtime_error("Request cannot be assessed");
        }

        impact.validate();

        request.impact = impact;
        request.assessed = true;

        if (request.status == Status::Submitted) {
            transition(
                request,
                Status::UnderReview,
                actor,
                "Impact assessment completed"
            );
        }

        log(actor, "IMPACT_ASSESSED", to_string(id));
    }

    void decide(
        int id,
        const string& actor,
        Decision decision,
        const string& reason
    ) {
        authorize(actor, {
            Role::Sponsor,
            Role::FinanceManager,
            Role::RiskOfficer
        });

        ChangeRequest& request = getRequest(id);

        if (request.status != Status::UnderReview) {
            throw runtime_error("Request is not under review");
        }

        requireText(reason, "Decision reason");

        if (request.approvals.count(actor)) {
            throw runtime_error("Duplicate decision");
        }

        if (decision == Decision::Reject) {
            request.approvals.emplace(
                actor,
                Approval{actor, decision, reason, timestamp()}
            );

            transition(request, Status::Rejected, actor, reason);
            return;
        }

        vector<string> failures = evaluate(request);

        if (!failures.empty()) {
            string message = "Approval denied: ";

            for (const auto& failure : failures) {
                message += failure + "; ";
            }

            throw runtime_error(message);
        }

        if (request.impact.risk == Risk::Critical &&
            users.at(actor) != Role::RiskOfficer) {
            throw runtime_error("Critical risk requires risk officer approval");
        }

        request.approvals.emplace(
            actor,
            Approval{actor, decision, reason, timestamp()}
        );

        transition(
            request,
            Status::Approved,
            actor,
            "Authorized approval recorded"
        );
    }

    void implement(int id, const string& actor) {
        authorize(actor, {
            Role::ProjectManager,
            Role::TechnicalLead
        });

        ChangeRequest& request = getRequest(id);

        if (request.status != Status::Approved) {
            throw runtime_error("Only approved requests can be implemented");
        }

        // Optimistic version check prevents applying a change to an outdated baseline.
        if (request.baseVersion != currentBaseline().version) {
            throw runtime_error("Baseline changed; reassessment required");
        }

        transition(
            request,
            Status::Implementing,
            actor,
            "Implementation started"
        );

        map<string, ScopeItem> updated = currentBaseline().items;

        if (request.type == ChangeType::Addition) {
            updated.emplace(request.affectedItem, request.proposedItem);
        } else if (request.type == ChangeType::Modification) {
            updated.at(request.affectedItem) = request.proposedItem;
        } else {
            for (const auto& [otherId, item] : updated) {
                if (otherId != request.affectedItem &&
                    item.dependencies.count(request.affectedItem)) {
                    throw runtime_error("Cannot remove a required dependency");
                }
            }

            updated.erase(request.affectedItem);
        }

        // Validate the resulting dependency graph before publishing the baseline.
        for (const auto& [itemId, item] : updated) {
            for (const auto& dependency : item.dependencies) {
                if (!updated.count(dependency)) {
                    throw runtime_error("Resulting baseline has broken dependencies");
                }
            }
        }

        baselines.push_back({
            currentBaseline().version + 1,
            move(updated),
            actor,
            timestamp()
        });

        transition(
            request,
            Status::Completed,
            actor,
            "New scope baseline published"
        );

        log(actor, "BASELINE_PUBLISHED", to_string(currentBaseline().version));
    }

    void printReport() const {
        cout << "\nPROJECT: " << projectName << '\n';
        cout << "BASELINE VERSION: " << currentBaseline().version << '\n';
        cout << "APPROVED SCOPE ITEMS: "
             << currentBaseline().items.size() << '\n';

        cout << "\nCHANGE REQUESTS\n";

        for (const auto& [id, request] : requests) {
            cout << "ID: " << id
                 << " | " << request.title
                 << " | " << toString(request.status)
                 << " | Base version: " << request.baseVersion
                 << '\n';
        }

        cout << "\nAUDIT EVENTS: " << audit.size() << '\n';

        for (const auto& event : audit) {
            cout << event.time << " | "
                 << event.actor << " | "
                 << event.action << " | "
                 << event.details << '\n';
        }
    }
};

int main() {
    try {
        ScopeItem authentication{
            "DEL-001",
            "Authentication",
            "Secure authentication service",
            {"MFA enabled", "Audit logging"},
            {}
        };

        ScopeItem reporting{
            "DEL-002",
            "Reporting",
            "Management reporting dashboard",
            {"Export supported", "Validated reports"},
            {"DEL-001"}
        };

        ScopeGovernance engine(
            "Enterprise Security Platform",
            100000,
            60,
            15000,
            {authentication, reporting}
        );

        ScopeItem analytics{
            "DEL-003",
            "Audit Analytics",
            "Audit analytics dashboard",
            {"Searchable audit events", "Export support"},
            {"DEL-001"}
        };

        int requestId = engine.submit(
            "pm",
            "Introduce audit analytics",
            "Add analytics to the approved project scope.",
            ChangeType::Addition,
            "DEL-003",
            analytics
        );

        ImpactAssessment impact{
            8000,
            12,
            2,
            Risk::Medium,
            "New analytics service required",
            "Additional maintenance workload"
        };

        engine.assess(requestId, "engineer", impact);

        engine.decide(
            requestId,
            "sponsor",
            Decision::Approve,
            "Budget and schedule limits satisfied"
        );

        engine.implement(requestId, "pm");

        engine.printReport();

        // A completed request cannot be approved again.
        try {
            engine.decide(
                requestId,
                "sponsor",
                Decision::Approve,
                "Duplicate approval attempt"
            );
        } catch (const exception& error) {
            cout << "\nEXPECTED CONTROL: " << error.what() << '\n';
        }

        cout << "\nScope management execution completed.\n";

    } catch (const exception& error) {
        cerr << "Scope management error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
