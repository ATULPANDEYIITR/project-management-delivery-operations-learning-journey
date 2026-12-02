#include <algorithm>
#include <chrono>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <map>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

class ChangeException : public runtime_error {
public:
    explicit ChangeException(const string& message)
        : runtime_error(message) {}
};

enum class ChangeType {
    Scope,
    Cost,
    Schedule,
    Technical,
    Security,
    Quality,
    Resource
};

enum class Priority {
    Low,
    Medium,
    High,
    Critical
};

enum class Status {
    Submitted,
    UnderReview,
    Approved,
    Rejected,
    Scheduled,
    Implementing,
    Implemented,
    Verified,
    Closed,
    RolledBack
};

enum class ReviewDecision {
    Approve,
    Reject,
    RequestChanges
};

string toString(Status status) {
    static const map<Status, string> names = {
        {Status::Submitted, "SUBMITTED"},
        {Status::UnderReview, "UNDER_REVIEW"},
        {Status::Approved, "APPROVED"},
        {Status::Rejected, "REJECTED"},
        {Status::Scheduled, "SCHEDULED"},
        {Status::Implementing, "IMPLEMENTING"},
        {Status::Implemented, "IMPLEMENTED"},
        {Status::Verified, "VERIFIED"},
        {Status::Closed, "CLOSED"},
        {Status::RolledBack, "ROLLED_BACK"}
    };

    return names.at(status);
}

string toString(ReviewDecision decision) {
    switch (decision) {
        case ReviewDecision::Approve:
            return "APPROVE";
        case ReviewDecision::Reject:
            return "REJECT";
        case ReviewDecision::RequestChanges:
            return "REQUEST_CHANGES";
    }

    throw ChangeException("Unknown review decision.");
}

struct User {
    string id;
    string name;
    set<string> roles;
};

struct ImpactAssessment {
    double costIncrease;
    int scheduleDelayDays;
    int riskScore;
    vector<string> affectedTeams;
    string technicalImpact;
    string mitigationPlan;

    void validate() const {
        if (!isfinite(costIncrease) || costIncrease < 0) {
            throw ChangeException("Invalid cost increase.");
        }

        if (scheduleDelayDays < 0) {
            throw ChangeException("Invalid schedule delay.");
        }

        if (riskScore < 1 || riskScore > 10) {
            throw ChangeException("Risk score must be 1-10.");
        }

        if (affectedTeams.empty()) {
            throw ChangeException("Affected teams are required.");
        }

        if (technicalImpact.empty() || mitigationPlan.empty()) {
            throw ChangeException("Impact and mitigation are required.");
        }
    }
};

struct Review {
    string reviewerId;
    ReviewDecision decision;
    string comments;
};

struct AuditEntry {
    string event;
    string actor;
    string details;
};

struct ChangeRequest {
    string id;
    string title;
    string description;
    ChangeType type;
    Priority priority;
    string requesterId;

    double baselineCost;
    int baselineDuration;

    Status status = Status::Submitted;

    ImpactAssessment assessment{};
    bool hasAssessment = false;

    map<string, Review> reviews;
    vector<AuditEntry> audit;

    string implementationResult;
    string verificationEvidence;
    string rollbackReason;

    void record(
        const string& event,
        const string& actor,
        const string& details = ""
    ) {
        audit.push_back({event, actor, details});
    }
};

class GovernancePolicy {
private:
    int minimumApprovals;
    double financialThreshold;
    int highRiskThreshold;

public:
    GovernancePolicy(
        int approvals = 2,
        double threshold = 10000,
        int riskThreshold = 8
    )
        : minimumApprovals(approvals),
          financialThreshold(threshold),
          highRiskThreshold(riskThreshold) {

        if (approvals < 1 || !isfinite(threshold) ||
            threshold < 0 || riskThreshold < 1 ||
            riskThreshold > 10) {
            throw ChangeException("Invalid governance policy.");
        }
    }

    int requiredApprovals(const ChangeRequest& request) const {
        if (!request.hasAssessment) {
            throw ChangeException("Impact assessment missing.");
        }

        int required = minimumApprovals;

        if (request.assessment.costIncrease > financialThreshold) {
            ++required;
        }

        if (request.assessment.riskScore >= highRiskThreshold) {
            ++required;
        }

        if (request.type == ChangeType::Security) {
            ++required;
        }

        return required;
    }
};

class ChangeManagementEngine {
private:
    map<string, User> users;
    map<string, ChangeRequest> requests;
    GovernancePolicy policy;

    static bool canTransition(Status from, Status to) {
        static const map<Status, set<Status>> allowed = {
            {Status::Submitted, {Status::UnderReview}},
            {Status::UnderReview, {
                Status::Approved,
                Status::Rejected,
                Status::Submitted
            }},
            {Status::Approved, {
                Status::Scheduled,
                Status::RolledBack
            }},
            {Status::Rejected, {}},
            {Status::Scheduled, {
                Status::Implementing,
                Status::RolledBack
            }},
            {Status::Implementing, {
                Status::Implemented,
                Status::RolledBack
            }},
            {Status::Implemented, {
                Status::Verified,
                Status::RolledBack
            }},
            {Status::Verified, {
                Status::Closed,
                Status::RolledBack
            }},
            {Status::Closed, {}},
            {Status::RolledBack, {}}
        };

        auto it = allowed.find(from);

        return it != allowed.end() && it->second.count(to) > 0;
    }

    const User& authorize(
        const string& userId,
        const string& role
    ) const {
        auto it = users.find(userId);

        if (it == users.end() ||
            it->second.roles.count(role) == 0) {
            throw ChangeException("Authorization failed: " + role);
        }

        return it->second;
    }

    ChangeRequest& getRequest(const string& id) {
        auto it = requests.find(id);

        if (it == requests.end()) {
            throw ChangeException("Unknown change request.");
        }

        return it->second;
    }

    void transition(
        ChangeRequest& request,
        Status next,
        const string& actor,
        const string& details = ""
    ) {
        if (!canTransition(request.status, next)) {
            throw ChangeException(
                "Invalid transition from " +
                toString(request.status) + " to " +
                toString(next)
            );
        }

        Status previous = request.status;
        request.status = next;

        request.record(
            "STATE_CHANGED",
            actor,
            toString(previous) + " -> " +
            toString(next) + " " + details
        );
    }

public:
    explicit ChangeManagementEngine(
        GovernancePolicy governance = GovernancePolicy{}
    ) : policy(governance) {}

    void registerUser(const User& user) {
        if (user.id.empty() || user.name.empty() ||
            user.roles.empty()) {
            throw ChangeException("Invalid user.");
        }

        if (users.count(user.id)) {
            throw ChangeException("Duplicate user.");
        }

        users.emplace(user.id, user);
    }

    void submit(
        const string& id,
        const string& title,
        const string& description,
        ChangeType type,
        Priority priority,
        const string& requester,
        double baselineCost,
        int baselineDays
    ) {
        authorize(requester, "REQUESTER");

        if (id.empty() || title.empty() || description.empty()) {
            throw ChangeException("Required fields are missing.");
        }

        if (requests.count(id)) {
            throw ChangeException("Duplicate request ID.");
        }

        if (!isfinite(baselineCost) || baselineCost < 0 ||
            baselineDays < 0) {
            throw ChangeException("Invalid project baseline.");
        }

        ChangeRequest request;

        request.id = id;
        request.title = title;
        request.description = description;
        request.type = type;
        request.priority = priority;
        request.requesterId = requester;
        request.baselineCost = baselineCost;
        request.baselineDuration = baselineDays;

        request.record("SUBMITTED", requester);

        requests.emplace(id, move(request));
    }

    void assess(
        const string& id,
        const string& assessor,
        const ImpactAssessment& assessment
    ) {
        authorize(assessor, "ASSESSOR");

        ChangeRequest& request = getRequest(id);

        if (request.status != Status::Submitted) {
            throw ChangeException("Request is not awaiting assessment.");
        }

        assessment.validate();

        request.assessment = assessment;
        request.hasAssessment = true;

        transition(
            request,
            Status::UnderReview,
            assessor,
            "Impact assessment completed."
        );
    }

    void review(
        const string& id,
        const string& reviewer,
        ReviewDecision decision,
        const string& comments
    ) {
        authorize(reviewer, "REVIEWER");

        ChangeRequest& request = getRequest(id);

        if (request.status != Status::UnderReview) {
            throw ChangeException("Request is not under review.");
        }

        if (reviewer == request.requesterId) {
            throw ChangeException("Self-approval prohibited.");
        }

        if (comments.empty()) {
            throw ChangeException("Review comments are required.");
        }

        if (request.reviews.count(reviewer)) {
            throw ChangeException("Duplicate reviewer decision.");
        }

        request.reviews.emplace(
            reviewer,
            Review{reviewer, decision, comments}
        );

        request.record(
            "REVIEW_RECORDED",
            reviewer,
            toString(decision)
        );

        if (decision == ReviewDecision::Reject) {
            transition(
                request,
                Status::Rejected,
                reviewer,
                comments
            );
            return;
        }

        if (decision == ReviewDecision::RequestChanges) {
            transition(
                request,
                Status::Submitted,
                reviewer,
                comments
            );
            return;
        }

        int approved = 0;

        for (const auto& [id, review] : request.reviews) {
            if (review.decision == ReviewDecision::Approve) {
                ++approved;
            }
        }

        int required = policy.requiredApprovals(request);

        if (approved >= required) {
            transition(
                request,
                Status::Approved,
                reviewer,
                "Approval policy satisfied."
            );
        }
    }

    void schedule(const string& id, const string& manager) {
        authorize(manager, "PROJECT_MANAGER");

        ChangeRequest& request = getRequest(id);

        transition(request, Status::Scheduled, manager);
    }

    void implement(
        const string& id,
        const string& engineer,
        const string& result
    ) {
        authorize(engineer, "ENGINEER");

        ChangeRequest& request = getRequest(id);

        if (result.empty()) {
            throw ChangeException("Implementation evidence required.");
        }

        transition(request, Status::Implementing, engineer);

        request.implementationResult = result;

        transition(
            request,
            Status::Implemented,
            engineer,
            result
        );
    }

    void verify(
        const string& id,
        const string& verifier,
        bool passed,
        const string& evidence
    ) {
        authorize(verifier, "VERIFIER");

        ChangeRequest& request = getRequest(id);

        if (verifier == request.requesterId) {
            throw ChangeException("Independent verification required.");
        }

        if (evidence.empty()) {
            throw ChangeException("Verification evidence required.");
        }

        request.verificationEvidence = evidence;

        if (passed) {
            transition(
                request,
                Status::Verified,
                verifier,
                evidence
            );
        } else {
            rollback(
                id,
                verifier,
                "Verification failed: " + evidence
            );
        }
    }

    void close(const string& id, const string& manager) {
        authorize(manager, "PROJECT_MANAGER");

        ChangeRequest& request = getRequest(id);

        transition(request, Status::Closed, manager);
    }

    void rollback(
        const string& id,
        const string& operatorId,
        const string& reason
    ) {
        authorize(operatorId, "ROLLBACK_OPERATOR");

        ChangeRequest& request = getRequest(id);

        if (reason.empty()) {
            throw ChangeException("Rollback reason required.");
        }

        request.rollbackReason = reason;

        transition(
            request,
            Status::RolledBack,
            operatorId,
            reason
        );
    }

    void printReport() const {
        map<Status, int> counts;

        double additionalCost = 0;

        for (const auto& [id, request] : requests) {
            counts[request.status]++;

            if (request.hasAssessment) {
                additionalCost += request.assessment.costIncrease;
            }
        }

        cout << "\nPROJECT CHANGE REPORT\n";
        cout << "Total requests: " << requests.size() << '\n';
        cout << fixed << setprecision(2);
        cout << "Estimated additional cost: "
             << additionalCost << '\n';

        cout << "\nSTATUS DISTRIBUTION\n";

        for (const auto& [status, count] : counts) {
            cout << toString(status) << ": " << count << '\n';
        }
    }

    void printRequest(const string& id) {
        const ChangeRequest& request = getRequest(id);

        cout << "\nCHANGE REQUEST: " << request.id << '\n';
        cout << "Title: " << request.title << '\n';
        cout << "Status: " << toString(request.status) << '\n';
        cout << "Review decisions: " << request.reviews.size() << '\n';
        cout << "Audit events: " << request.audit.size() << '\n';
    }
};

int main() {
    try {
        GovernancePolicy policy(2, 10000, 8);
        ChangeManagementEngine engine(policy);

        engine.registerUser({
            "U001", "Project Owner", {"REQUESTER"}
        });

        engine.registerUser({
            "U002", "Technical Assessor",
            {"ASSESSOR", "VERIFIER"}
        });

        engine.registerUser({
            "U003", "Finance Manager",
            {"REVIEWER", "PROJECT_MANAGER"}
        });

        engine.registerUser({
            "U004", "Security Reviewer", {"REVIEWER"}
        });

        engine.registerUser({
            "U005", "Engineer", {"ENGINEER"}
        });

        engine.registerUser({
            "U006", "Operations Controller",
            {"ROLLBACK_OPERATOR"}
        });

        engine.submit(
            "CR-2026-001",
            "Cloud infrastructure modernization",
            "Upgrade enterprise cloud infrastructure.",
            ChangeType::Technical,
            Priority::High,
            "U001",
            100000,
            45
        );

        engine.assess(
            "CR-2026-001",
            "U002",
            {
                15000,
                5,
                7,
                {"Cloud", "Security", "Operations"},
                "Temporary service interruption.",
                "Phased migration and backup restoration."
            }
        );

        engine.review(
            "CR-2026-001",
            "U003",
            ReviewDecision::Approve,
            "Financial impact accepted."
        );

        engine.review(
            "CR-2026-001",
            "U004",
            ReviewDecision::Approve,
            "Security assessment accepted."
        );

        engine.schedule("CR-2026-001", "U003");

        engine.implement(
            "CR-2026-001",
            "U005",
            "Infrastructure migration completed."
        );

        engine.verify(
            "CR-2026-001",
            "U002",
            true,
            "Performance and recovery tests passed."
        );

        engine.close("CR-2026-001", "U003");

        engine.printRequest("CR-2026-001");
        engine.printReport();

    } catch (const ChangeException& error) {
        cerr << "CHANGE MANAGEMENT ERROR: "
             << error.what() << '\n';

        return 1;
    }

    return 0;
}
