#include <algorithm>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <map>
#include <optional>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * C++17 Budget Governance and Change Eligibility Engine.
 *
 * Monetary values use integer minor currency units.
 * Example: INR 100.00 = 10000 paise.
 *
 * Implements:
 * - Budget baseline management
 * - Change request lifecycle
 * - Multi-level approval policies
 * - Separation of duties
 * - Status checks
 * - Protected financial allocations
 * - Optimistic concurrency control
 * - Atomic reallocation
 * - Financial audit history
 */

using Money = std::int64_t;

enum class ChangeType {
    Increase,
    Decrease,
    Reallocation
};

enum class Status {
    Draft,
    Submitted,
    Approved,
    Rejected,
    Implemented,
    Cancelled
};

enum class Role {
    Manager,
    Finance,
    Director
};

enum class CheckState {
    Pending,
    Passed,
    Failed
};

std::string toString(Status status) {
    switch (status) {
        case Status::Draft: return "DRAFT";
        case Status::Submitted: return "SUBMITTED";
        case Status::Approved: return "APPROVED";
        case Status::Rejected: return "REJECTED";
        case Status::Implemented: return "IMPLEMENTED";
        case Status::Cancelled: return "CANCELLED";
    }

    throw std::logic_error("Invalid status");
}

std::string toString(Role role) {
    switch (role) {
        case Role::Manager: return "MANAGER";
        case Role::Finance: return "FINANCE";
        case Role::Director: return "DIRECTOR";
    }

    throw std::logic_error("Invalid role");
}

std::string toString(ChangeType type) {
    switch (type) {
        case ChangeType::Increase: return "INCREASE";
        case ChangeType::Decrease: return "DECREASE";
        case ChangeType::Reallocation: return "REALLOCATION";
    }

    throw std::logic_error("Invalid change type");
}

void validateText(const std::string& value, const std::string& field) {
    if (value.empty() || value.size() > 250) {
        throw std::invalid_argument("Invalid " + field);
    }
}

void validatePositive(Money amount) {
    if (amount <= 0) {
        throw std::invalid_argument("Amount must be positive");
    }
}

struct BudgetLine {
    std::string code;
    std::string name;
    std::string department;

    Money baseline = 0;
    Money actual = 0;
    Money committed = 0;
    Money contingency = 0;

    std::uint64_t version = 1;

    Money available() const {
        return baseline + contingency - actual - committed;
    }

    Money forecast() const {
        return actual + committed;
    }

    double utilization() const {
        Money allocation = baseline + contingency;

        if (allocation == 0) {
            return 0.0;
        }

        return static_cast<double>(forecast()) /
               static_cast<double>(allocation) * 100.0;
    }

    void validate() const {
        validateText(code, "budget code");
        validateText(name, "budget name");
        validateText(department, "department");

        if (
            baseline < 0 ||
            actual < 0 ||
            committed < 0 ||
            contingency < 0
        ) {
            throw std::invalid_argument(
                "Budget values cannot be negative"
            );
        }

        if (available() < 0) {
            throw std::invalid_argument(
                "Initial allocation is insufficient"
            );
        }
    }
};

struct Approval {
    std::string approver;
    Role role;
    bool approved;
    std::string comments;
};

struct StatusCheck {
    std::string name;
    CheckState state;
    std::string details;
};

struct BudgetChange {
    std::string id;
    std::string sourceCode;
    std::optional<std::string> destinationCode;

    ChangeType type;
    Money amount;

    std::string requester;
    std::string reason;

    Status status = Status::Draft;

    std::vector<Approval> approvals;
    std::vector<StatusCheck> checks;

    std::uint64_t sourceVersion = 0;
    std::optional<std::uint64_t> destinationVersion;

    std::string rejectionReason;
};

struct AuditEvent {
    std::uint64_t sequence;
    std::string action;
    std::string reference;
    std::string details;
};

class ApprovalPolicy {
public:
    std::set<Role> requiredRoles(Money amount) const {
        if (amount <= 1000000) {
            return {Role::Manager};
        }

        if (amount <= 5000000) {
            return {Role::Manager, Role::Finance};
        }

        return {
            Role::Manager,
            Role::Finance,
            Role::Director
        };
    }

    bool evaluate(const BudgetChange& change) const {
        std::set<Role> completed;

        for (const auto& approval : change.approvals) {
            if (!approval.approved) {
                return false;
            }

            completed.insert(approval.role);
        }

        const auto required = requiredRoles(change.amount);

        return std::all_of(
            required.begin(),
            required.end(),
            [&](Role role) {
                return completed.count(role) > 0;
            }
        );
    }
};

class GovernanceEngine {
private:
    std::map<std::string, BudgetLine> budgets;
    std::map<std::string, BudgetChange> requests;

    std::vector<AuditEvent> audit;

    ApprovalPolicy policy;

    std::uint64_t sequence = 0;
    std::uint64_t requestCounter = 0;

    BudgetLine& getBudget(const std::string& code) {
        auto it = budgets.find(code);

        if (it == budgets.end()) {
            throw std::invalid_argument(
                "Budget line not found: " + code
            );
        }

        return it->second;
    }

    BudgetChange& getRequest(const std::string& id) {
        auto it = requests.find(id);

        if (it == requests.end()) {
            throw std::invalid_argument("Unknown change request");
        }

        return it->second;
    }

    void record(
        const std::string& action,
        const std::string& reference,
        const std::string& details
    ) {
        audit.push_back({
            ++sequence,
            action,
            reference,
            details
        });
    }

public:
    void addBudget(BudgetLine line) {
        line.validate();

        if (budgets.count(line.code)) {
            throw std::invalid_argument(
                "Duplicate budget code"
            );
        }

        std::string code = line.code;

        budgets.emplace(code, std::move(line));

        record("BUDGET_CREATED", code, "Initial allocation recorded");
    }

    std::string createChange(
        const std::string& sourceCode,
        ChangeType type,
        Money amount,
        const std::string& requester,
        const std::string& reason,
        std::optional<std::string> destinationCode = std::nullopt
    ) {
        validatePositive(amount);
        validateText(requester, "requester");
        validateText(reason, "reason");

        BudgetLine& source = getBudget(sourceCode);

        if (type == ChangeType::Reallocation) {
            if (!destinationCode) {
                throw std::invalid_argument(
                    "Destination is required"
                );
            }

            BudgetLine& destination = getBudget(*destinationCode);

            if (*destinationCode == sourceCode) {
                throw std::invalid_argument(
                    "Source and destination must differ"
                );
            }

            if (source.department != destination.department) {
                throw std::invalid_argument(
                    "Cross-department reallocation is prohibited"
                );
            }

            if (amount > source.available()) {
                throw std::invalid_argument(
                    "Insufficient available funds"
                );
            }
        } else if (destinationCode) {
            throw std::invalid_argument(
                "Destination only applies to reallocations"
            );
        }

        if (
            type == ChangeType::Decrease &&
            amount > source.baseline
        ) {
            throw std::invalid_argument(
                "Reduction exceeds baseline"
            );
        }

        const std::string id =
            "BC-" + std::to_string(++requestCounter);

        BudgetChange change;

        change.id = id;
        change.sourceCode = sourceCode;
        change.destinationCode = destinationCode;
        change.type = type;
        change.amount = amount;
        change.requester = requester;
        change.reason = reason;
        change.sourceVersion = source.version;

        if (destinationCode) {
            change.destinationVersion =
                getBudget(*destinationCode).version;
        }

        requests.emplace(id, std::move(change));

        record("CHANGE_CREATED", id, toString(type));

        return id;
    }

    void submit(const std::string& id) {
        BudgetChange& change = getRequest(id);

        if (change.status != Status::Draft) {
            throw std::logic_error(
                "Only draft requests can be submitted"
            );
        }

        change.status = Status::Submitted;

        record("CHANGE_SUBMITTED", id, "Submitted for review");
    }

    void addStatusCheck(
        const std::string& id,
        const std::string& name,
        CheckState state,
        const std::string& details
    ) {
        BudgetChange& change = getRequest(id);

        if (change.status != Status::Submitted) {
            throw std::logic_error(
                "Checks require a submitted request"
            );
        }

        validateText(name, "check name");

        auto existing = std::find_if(
            change.checks.begin(),
            change.checks.end(),
            [&](const StatusCheck& check) {
                return check.name == name;
            }
        );

        if (existing != change.checks.end()) {
            existing->state = state;
            existing->details = details;
        } else {
            change.checks.push_back({
                name,
                state,
                details
            });
        }

        record("STATUS_CHECK_UPDATED", id, name);
    }

    void approve(
        const std::string& id,
        const std::string& approver,
        Role role,
        const std::string& comments
    ) {
        BudgetChange& change = getRequest(id);

        if (change.status != Status::Submitted) {
            throw std::logic_error(
                "Request is not awaiting approval"
            );
        }

        validateText(approver, "approver");

        if (approver == change.requester) {
            throw std::invalid_argument(
                "Self-approval is prohibited"
            );
        }

        const auto required = policy.requiredRoles(change.amount);

        if (!required.count(role)) {
            throw std::invalid_argument(
                "Role is not authorized for this request"
            );
        }

        for (const auto& approval : change.approvals) {
            if (approval.role == role) {
                throw std::invalid_argument(
                    "Duplicate role decision"
                );
            }
        }

        change.approvals.push_back({
            approver,
            role,
            true,
            comments
        });

        if (policy.evaluate(change)) {
            change.status = Status::Approved;
        }

        record(
            "APPROVAL_RECORDED",
            id,
            toString(role)
        );
    }

    void reject(
        const std::string& id,
        const std::string& approver,
        Role role,
        const std::string& reason
    ) {
        BudgetChange& change = getRequest(id);

        if (change.status != Status::Submitted) {
            throw std::logic_error(
                "Request is not awaiting approval"
            );
        }

        if (approver == change.requester) {
            throw std::invalid_argument(
                "Requester cannot reject their own request"
            );
        }

        if (
            !policy.requiredRoles(change.amount).count(role)
        ) {
            throw std::invalid_argument(
                "Role is not authorized"
            );
        }

        validateText(reason, "rejection reason");

        for (const auto& approval : change.approvals) {
            if (approval.role == role) {
                throw std::invalid_argument(
                    "Role has already decided"
                );
            }
        }

        change.approvals.push_back({
            approver,
            role,
            false,
            reason
        });

        change.status = Status::Rejected;
        change.rejectionReason = reason;

        record("CHANGE_REJECTED", id, reason);
    }

    bool eligibleToImplement(const BudgetChange& change) const {
        if (change.status != Status::Approved) {
            return false;
        }

        if (!policy.evaluate(change)) {
            return false;
        }

        return std::all_of(
            change.checks.begin(),
            change.checks.end(),
            [](const StatusCheck& check) {
                return check.state == CheckState::Passed;
            }
        );
    }

    void implement(const std::string& id) {
        BudgetChange& change = getRequest(id);

        if (!eligibleToImplement(change)) {
            throw std::logic_error(
                "Request failed governance eligibility"
            );
        }

        BudgetLine& source = getBudget(change.sourceCode);

        BudgetLine* destination = nullptr;

        if (change.destinationCode) {
            destination = &getBudget(*change.destinationCode);
        }

        if (source.version != change.sourceVersion) {
            throw std::runtime_error(
                "Source budget changed after request creation"
            );
        }

        if (
            destination &&
            destination->version != *change.destinationVersion
        ) {
            throw std::runtime_error(
                "Destination budget changed after request creation"
            );
        }

        Money newSource = source.baseline;
        Money newDestination = destination
            ? destination->baseline
            : 0;

        if (change.type == ChangeType::Increase) {
            if (
                newSource >
                std::numeric_limits<Money>::max() - change.amount
            ) {
                throw std::overflow_error(
                    "Budget increase overflow"
                );
            }

            newSource += change.amount;
        }

        if (change.type == ChangeType::Decrease) {
            newSource -= change.amount;

            if (
                newSource <
                source.actual + source.committed
            ) {
                throw std::invalid_argument(
                    "Reduction would violate existing obligations"
                );
            }
        }

        if (change.type == ChangeType::Reallocation) {
            if (change.amount > source.available()) {
                throw std::runtime_error(
                    "Insufficient source funds"
                );
            }

            if (
                newDestination >
                std::numeric_limits<Money>::max() - change.amount
            ) {
                throw std::overflow_error(
                    "Destination allocation overflow"
                );
            }

            newSource -= change.amount;
            newDestination += change.amount;
        }

        // No mutation occurs until all validations succeed.
        source.baseline = newSource;
        ++source.version;

        if (destination) {
            destination->baseline = newDestination;
            ++destination->version;
        }

        change.status = Status::Implemented;

        record(
            "CHANGE_IMPLEMENTED",
            id,
            toString(change.type)
        );
    }

    void recordExpenditure(
        const std::string& code,
        Money amount,
        bool committed
    ) {
        validatePositive(amount);

        BudgetLine& line = getBudget(code);

        if (amount > line.available()) {
            throw std::invalid_argument(
                "Expenditure exceeds available allocation"
            );
        }

        if (committed) {
            line.committed += amount;
        } else {
            line.actual += amount;
        }

        ++line.version;

        record(
            "EXPENDITURE_RECORDED",
            code,
            std::to_string(amount)
        );
    }

    void printReport() const {
        Money totalBaseline = 0;
        Money totalActual = 0;
        Money totalCommitted = 0;

        std::cout << "\nBUDGET MANAGEMENT REPORT\n";
        std::cout << std::string(95, '-') << '\n';

        std::cout
            << std::left
            << std::setw(14) << "CODE"
            << std::setw(25) << "NAME"
            << std::right
            << std::setw(14) << "BASELINE"
            << std::setw(14) << "FORECAST"
            << std::setw(14) << "AVAILABLE"
            << std::setw(12) << "UTIL %"
            << '\n';

        for (const auto& entry : budgets) {
            const BudgetLine& line = entry.second;

            totalBaseline += line.baseline;
            totalActual += line.actual;
            totalCommitted += line.committed;

            std::cout
                << std::left
                << std::setw(14) << line.code
                << std::setw(25) << line.name
                << std::right
                << std::setw(14) << line.baseline
                << std::setw(14) << line.forecast()
                << std::setw(14) << line.available()
                << std::setw(11)
                << std::fixed
                << std::setprecision(2)
                << line.utilization()
                << "%\n";
        }

        std::cout << "\nTOTAL BASELINE: " << totalBaseline << '\n';
        std::cout << "TOTAL ACTUAL: " << totalActual << '\n';
        std::cout << "TOTAL COMMITTED: " << totalCommitted << '\n';
        std::cout << "AUDIT EVENTS: " << audit.size() << '\n';

        std::cout << "\nCHANGE REQUEST STATES\n";

        std::map<Status, int> counts;

        for (const auto& entry : requests) {
            ++counts[entry.second.status];
        }

        for (const auto& entry : counts) {
            std::cout
                << toString(entry.first)
                << ": "
                << entry.second
                << '\n';
        }
    }

    void printAudit() const {
        std::cout << "\nAUDIT TRAIL\n";

        for (const auto& event : audit) {
            std::cout
                << event.sequence << " | "
                << event.action << " | "
                << event.reference << " | "
                << event.details << '\n';
        }
    }
};

int main() {
    try {
        GovernanceEngine engine;

        engine.addBudget({
            "IT-101",
            "Cloud Infrastructure",
            "Technology",
            50000000,
            15000000,
            5000000,
            2500000
        });

        engine.addBudget({
            "IT-102",
            "Cybersecurity",
            "Technology",
            30000000,
            10000000,
            2500000,
            0
        });

        // Scenario 1: Increase the cloud infrastructure allocation.
        const std::string increase = engine.createChange(
            "IT-101",
            ChangeType::Increase,
            7500000,
            "project.manager",
            "Additional cloud capacity"
        );

        engine.submit(increase);

        engine.addStatusCheck(
            increase,
            "FundingVerification",
            CheckState::Passed,
            "Funding source confirmed"
        );

        engine.addStatusCheck(
            increase,
            "CostAssessment",
            CheckState::Passed,
            "Cost assessment completed"
        );

        engine.approve(
            increase,
            "finance.manager",
            Role::Manager,
            "Operational requirement verified"
        );

        engine.approve(
            increase,
            "finance.controller",
            Role::Finance,
            "Funding confirmed"
        );

        engine.implement(increase);

        // Scenario 2: Transfer funds between departmental allocations.
        const std::string transfer = engine.createChange(
            "IT-102",
            ChangeType::Reallocation,
            2000000,
            "department.manager",
            "Transfer surplus to cloud operations",
            std::string("IT-101")
        );

        engine.submit(transfer);

        engine.addStatusCheck(
            transfer,
            "AccountingValidation",
            CheckState::Passed,
            "Accounting validation successful"
        );

        engine.approve(
            transfer,
            "operations.manager",
            Role::Manager,
            "Approved"
        );

        engine.approve(
            transfer,
            "finance.controller",
            Role::Finance,
            "Approved"
        );

        engine.implement(transfer);

        engine.recordExpenditure(
            "IT-101",
            1000000,
            false
        );

        engine.printReport();
        engine.printAudit();

        std::cout << "\nAll governance checks passed.\n";

        return 0;

    } catch (const std::exception& error) {
        std::cerr
            << "BUDGET MANAGEMENT ERROR: "
            << error.what()
            << '\n';

        return 1;
    }
}
