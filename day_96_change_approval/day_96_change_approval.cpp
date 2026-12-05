#include <algorithm>
#include <chrono>
#include <iostream>
#include <map>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

enum class Risk {
    LOW,
    MEDIUM,
    HIGH,
    CRITICAL
};

enum class ChangeStatus {
    DRAFT,
    SUBMITTED,
    REVIEW,
    APPROVED,
    REJECTED,
    SCHEDULED,
    IMPLEMENTING,
    COMPLETED,
    FAILED,
    ROLLED_BACK,
    CANCELLED
};

enum class Decision {
    APPROVE,
    REJECT,
    REQUEST_CHANGES
};

enum class CheckStatus {
    PENDING,
    PASSED,
    FAILED
};

struct User {
    string id;
    string name;
    set<string> roles;
    bool active = true;
};

struct Approval {
    string approverId;
    Decision decision;
    string comment;
};

struct StatusCheck {
    string name;
    CheckStatus status;
};

struct ChangeRequest {
    string id;
    string title;
    string description;
    string requesterId;
    string implementationPlan;
    string rollbackPlan;
    string maintenanceWindow;
    Risk risk;
    ChangeStatus status = ChangeStatus::DRAFT;
    bool testingCompleted = false;
    vector<string> affectedServices;
    map<string, Approval> approvals;
    map<string, StatusCheck> checks;
};

struct ApprovalPolicy {
    size_t minimumApprovals;
    set<string> requiredRoles;
    bool requireTesting;
    bool requireRollback;
    bool requireMaintenanceWindow;
};

struct Evaluation {
    bool eligible = false;
    vector<string> reasons;
};

class GovernanceEngine {
private:
    map<string, User> users;
    map<string, ChangeRequest> changes;
    map<Risk, ApprovalPolicy> policies;

    const User& getUser(const string& id) const {
        auto it = users.find(id);

        if (it == users.end() || !it->second.active) {
            throw runtime_error("Unknown or inactive user.");
        }

        return it->second;
    }

    ChangeRequest& getChange(const string& id) {
        auto it = changes.find(id);

        if (it == changes.end()) {
            throw runtime_error("Change request not found.");
        }

        return it->second;
    }

    static void requireTransition(
        const ChangeRequest& change,
        ChangeStatus expected
    ) {
        if (change.status != expected) {
            throw runtime_error("Invalid change state transition.");
        }
    }

public:
    GovernanceEngine() {
        policies[Risk::LOW] = {
            1, {"TEAM_LEAD"}, true, false, true
        };

        policies[Risk::MEDIUM] = {
            2, {"TEAM_LEAD", "SERVICE_OWNER"}, true, true, true
        };

        policies[Risk::HIGH] = {
            2, {"SERVICE_OWNER", "SECURITY_OFFICER"}, true, true, true
        };

        policies[Risk::CRITICAL] = {
            3,
            {"SERVICE_OWNER", "SECURITY_OFFICER", "CHANGE_MANAGER"},
            true, true, true
        };
    }

    void registerUser(const User& user) {
        if (user.id.empty() || user.name.empty()) {
            throw invalid_argument("User identity is required.");
        }

        if (users.count(user.id)) {
            throw invalid_argument("Duplicate user identifier.");
        }

        users.emplace(user.id, user);
    }

    void createChange(const ChangeRequest& change) {
        getUser(change.requesterId);

        if (change.id.empty() || change.title.empty()) {
            throw invalid_argument("Change ID and title are mandatory.");
        }

        if (change.description.size() < 10) {
            throw invalid_argument("Description is too short.");
        }

        if (change.implementationPlan.empty()) {
            throw invalid_argument("Implementation plan is required.");
        }

        if (change.affectedServices.empty()) {
            throw invalid_argument("Affected services are required.");
        }

        const auto& policy = policies.at(change.risk);

        if (policy.requireRollback && change.rollbackPlan.empty()) {
            throw invalid_argument("Rollback plan is required.");
        }

        for (const auto& service : change.affectedServices) {
            if (service.empty()) {
                throw invalid_argument("Invalid service identifier.");
            }
        }

        if (!changes.emplace(change.id, change).second) {
            throw invalid_argument("Duplicate change identifier.");
        }
    }

    void submit(const string& id, const string& actorId) {
        auto& change = getChange(id);
        getUser(actorId);

        if (actorId != change.requesterId) {
            throw runtime_error("Only requester may submit.");
        }

        requireTransition(change, ChangeStatus::DRAFT);
        change.status = ChangeStatus::SUBMITTED;
    }

    void beginReview(const string& id, const string& managerId) {
        auto& change = getChange(id);
        const auto& manager = getUser(managerId);

        if (!manager.roles.count("CHANGE_MANAGER")) {
            throw runtime_error("Change manager role required.");
        }

        requireTransition(change, ChangeStatus::SUBMITTED);
        change.status = ChangeStatus::REVIEW;
    }

    void addCheck(
        const string& id,
        const string& managerId,
        const string& name,
        CheckStatus status
    ) {
        auto& change = getChange(id);
        const auto& manager = getUser(managerId);

        if (!manager.roles.count("CHANGE_MANAGER")) {
            throw runtime_error("Change manager role required.");
        }

        requireTransition(change, ChangeStatus::REVIEW);

        if (name.empty()) {
            throw invalid_argument("Check name is required.");
        }

        change.checks[name] = {name, status};
    }

    void recordDecision(
        const string& id,
        const string& approverId,
        Decision decision,
        const string& comment
    ) {
        auto& change = getChange(id);
        const auto& approver = getUser(approverId);

        requireTransition(change, ChangeStatus::REVIEW);

        if (approverId == change.requesterId) {
            throw runtime_error("Self-approval is prohibited.");
        }

        if (comment.empty()) {
            throw invalid_argument("Decision comment is required.");
        }

        if (change.approvals.count(approverId)) {
            throw runtime_error("Duplicate reviewer decision.");
        }

        const auto& policy = policies.at(change.risk);

        bool eligible = any_of(
            approver.roles.begin(),
            approver.roles.end(),
            [&](const string& role) {
                return policy.requiredRoles.count(role) > 0;
            }
        );

        if (!eligible) {
            throw runtime_error("Approver role is not eligible.");
        }

        change.approvals.emplace(
            approverId,
            Approval{approverId, decision, comment}
        );

        if (decision == Decision::REJECT) {
            change.status = ChangeStatus::REJECTED;
        } else if (decision == Decision::REQUEST_CHANGES) {
            change.status = ChangeStatus::DRAFT;
        }
    }

    Evaluation evaluate(const string& id) const {
        auto it = changes.find(id);

        if (it == changes.end()) {
            throw runtime_error("Change not found.");
        }

        const auto& change = it->second;
        const auto& policy = policies.at(change.risk);

        Evaluation result;

        if (change.status != ChangeStatus::REVIEW) {
            result.reasons.push_back("Change is not under review.");
        }

        size_t approvedCount = 0;
        set<string> approvedRoles;

        for (const auto& entry : change.approvals) {
            const auto& approval = entry.second;

            if (approval.decision != Decision::APPROVE) {
                continue;
            }

            auto userIt = users.find(approval.approverId);

            if (userIt == users.end() || !userIt->second.active) {
                continue;
            }

            ++approvedCount;

            for (const auto& role : userIt->second.roles) {
                if (policy.requiredRoles.count(role)) {
                    approvedRoles.insert(role);
                }
            }
        }

        if (approvedCount < policy.minimumApprovals) {
            result.reasons.push_back("Approval count is insufficient.");
        }

        for (const auto& role : policy.requiredRoles) {
            if (!approvedRoles.count(role)) {
                result.reasons.push_back("Missing role: " + role);
            }
        }

        if (policy.requireTesting && !change.testingCompleted) {
            result.reasons.push_back("Testing is incomplete.");
        }

        if (policy.requireRollback && change.rollbackPlan.empty()) {
            result.reasons.push_back("Rollback plan is missing.");
        }

        if (
            policy.requireMaintenanceWindow &&
            change.maintenanceWindow.empty()
        ) {
            result.reasons.push_back("Maintenance window is missing.");
        }

        if (change.checks.empty()) {
            result.reasons.push_back("No status checks were recorded.");
        }

        for (const auto& entry : change.checks) {
            if (entry.second.status != CheckStatus::PASSED) {
                result.reasons.push_back(
                    "Check not passed: " + entry.first
                );
            }
        }

        result.eligible = result.reasons.empty();
        return result;
    }

    void authorize(const string& id, const string& managerId) {
        auto& change = getChange(id);
        const auto& manager = getUser(managerId);

        if (!manager.roles.count("CHANGE_MANAGER")) {
            throw runtime_error("Change manager role required.");
        }

        const auto result = evaluate(id);

        if (!result.eligible) {
            string message = "Approval denied:";

            for (const auto& reason : result.reasons) {
                message += "\n- " + reason;
            }

            throw runtime_error(message);
        }

        change.status = ChangeStatus::APPROVED;
    }

    void schedule(const string& id, const string& managerId) {
        auto& change = getChange(id);
        const auto& manager = getUser(managerId);

        if (!manager.roles.count("CHANGE_MANAGER")) {
            throw runtime_error("Manager role required.");
        }

        requireTransition(change, ChangeStatus::APPROVED);
        change.status = ChangeStatus::SCHEDULED;
    }

    void deploy(const string& id, const string& implementerId) {
        auto& change = getChange(id);
        const auto& implementer = getUser(implementerId);

        if (!implementer.roles.count("IMPLEMENTER")) {
            throw runtime_error("Implementer role required.");
        }

        requireTransition(change, ChangeStatus::SCHEDULED);
        change.status = ChangeStatus::IMPLEMENTING;
    }

    void complete(const string& id, const string& implementerId) {
        auto& change = getChange(id);
        const auto& implementer = getUser(implementerId);

        if (!implementer.roles.count("IMPLEMENTER")) {
            throw runtime_error("Implementer role required.");
        }

        requireTransition(change, ChangeStatus::IMPLEMENTING);
        change.status = ChangeStatus::COMPLETED;
    }

    void fail(const string& id, const string& implementerId) {
        auto& change = getChange(id);
        const auto& implementer = getUser(implementerId);

        if (!implementer.roles.count("IMPLEMENTER")) {
            throw runtime_error("Implementer role required.");
        }

        requireTransition(change, ChangeStatus::IMPLEMENTING);
        change.status = ChangeStatus::FAILED;
    }

    void rollback(const string& id, const string& implementerId) {
        auto& change = getChange(id);
        const auto& implementer = getUser(implementerId);

        if (!implementer.roles.count("IMPLEMENTER")) {
            throw runtime_error("Implementer role required.");
        }

        requireTransition(change, ChangeStatus::FAILED);

        if (change.rollbackPlan.empty()) {
            throw runtime_error("Rollback plan unavailable.");
        }

        change.status = ChangeStatus::ROLLED_BACK;
    }

    void printReport() const {
        map<ChangeStatus, size_t> counts;

        for (const auto& entry : changes) {
            ++counts[entry.second.status];
        }

        cout << "\nChange Management Report\n";

        for (const auto& entry : counts) {
            cout << static_cast<int>(entry.first)
                 << " : " << entry.second << '\n';
        }
    }

    ChangeStatus getStatus(const string& id) const {
        auto it = changes.find(id);

        if (it == changes.end()) {
            throw runtime_error("Change not found.");
        }

        return it->second.status;
    }
};

int main() {
    try {
        GovernanceEngine engine;

        engine.registerUser({
            "U1", "Ananya", {"REQUESTER"}, true
        });

        engine.registerUser({
            "U2", "Priya", {"SERVICE_OWNER"}, true
        });

        engine.registerUser({
            "U3", "Arjun", {"SECURITY_OFFICER"}, true
        });

        engine.registerUser({
            "U4", "Meera", {"CHANGE_MANAGER"}, true
        });

        engine.registerUser({
            "U5", "Dev", {"IMPLEMENTER"}, true
        });

        ChangeRequest change;

        change.id = "CHG-2026-001";
        change.title = "Database encryption upgrade";
        change.description =
            "Upgrade production database encryption and access controls.";
        change.requesterId = "U1";
        change.implementationPlan = "Apply encryption configuration.";
        change.rollbackPlan = "Restore previous encryption settings.";
        change.maintenanceWindow = "2026-12-08 01:00 UTC";
        change.risk = Risk::HIGH;
        change.testingCompleted = true;
        change.affectedServices = {
            "customer-api",
            "transaction-db"
        };

        engine.createChange(change);
        engine.submit(change.id, "U1");
        engine.beginReview(change.id, "U4");

        engine.addCheck(
            change.id, "U4", "security-test", CheckStatus::PASSED
        );

        engine.addCheck(
            change.id, "U4", "backup-test", CheckStatus::PASSED
        );

        engine.addCheck(
            change.id, "U4", "integration-test", CheckStatus::PASSED
        );

        engine.recordDecision(
            change.id,
            "U2",
            Decision::APPROVE,
            "Service impact assessed."
        );

        engine.recordDecision(
            change.id,
            "U3",
            Decision::APPROVE,
            "Security assessment passed."
        );

        const Evaluation result = engine.evaluate(change.id);

        cout << "Eligible: "
             << (result.eligible ? "YES" : "NO") << '\n';

        for (const auto& reason : result.reasons) {
            cout << "Reason: " << reason << '\n';
        }

        if (!result.eligible) {
            throw runtime_error("Change is not eligible.");
        }

        engine.authorize(change.id, "U4");
        engine.schedule(change.id, "U4");
        engine.deploy(change.id, "U5");
        engine.complete(change.id, "U5");

        if (engine.getStatus(change.id) != ChangeStatus::COMPLETED) {
            throw runtime_error("Unexpected final state.");
        }

        engine.printReport();

        cout << "\nChange successfully completed.\n";

    } catch (const exception& error) {
        cerr << "Governance failure: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
