#include <algorithm>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <map>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

enum class ChangeStatus {
    Draft,
    Submitted,
    UnderReview,
    Approved,
    Rejected,
    Implemented,
    Cancelled
};

enum class ReviewDecision {
    Approve,
    Reject
};

enum class MergePolicyResult {
    Eligible,
    Blocked
};

string statusName(ChangeStatus status) {
    switch (status) {
        case ChangeStatus::Draft: return "DRAFT";
        case ChangeStatus::Submitted: return "SUBMITTED";
        case ChangeStatus::UnderReview: return "UNDER_REVIEW";
        case ChangeStatus::Approved: return "APPROVED";
        case ChangeStatus::Rejected: return "REJECTED";
        case ChangeStatus::Implemented: return "IMPLEMENTED";
        case ChangeStatus::Cancelled: return "CANCELLED";
    }
    return "UNKNOWN";
}

struct Task {
    string id;
    string name;
    int startDay;
    int endDay;
    int progress;
    vector<string> dependencies;
    string resource;

    int duration() const {
        return endDay - startDay + 1;
    }

    void validate() const {
        if (id.empty() || name.empty())
            throw invalid_argument("Task identity is required.");

        if (startDay < 0 || endDay < startDay)
            throw invalid_argument("Invalid task date range.");

        if (progress < 0 || progress > 100)
            throw invalid_argument("Progress must be 0-100.");
    }
};

struct Review {
    string reviewer;
    ReviewDecision decision;
    string comments;
};

struct ChangeRequest {
    string id;
    string title;
    string requester;
    string reason;
    ChangeStatus status = ChangeStatus::Draft;

    map<string, pair<int, int>> proposedDates;
    vector<Review> reviews;

    double costImpact = 0.0;
    int maximumDelay = 0;
    int riskScore = 0;
};

struct BranchPolicy {
    int requiredApprovals = 2;
    int maximumDelayDays = 30;
    double maximumBudgetIncrease = 0.10;
    bool requireDependencyValidation = true;
    bool requireBudgetAvailability = true;
    bool allowDirectScheduleChanges = false;
};

struct ImpactReport {
    int maximumDelay = 0;
    double costImpact = 0.0;
    int riskScore = 0;
    vector<string> findings;
};

class ScheduleGovernanceEngine {
private:
    string projectName;
    double approvedBudget;
    double currentCost;
    BranchPolicy policy;

    map<string, Task> tasks;
    map<string, ChangeRequest> changes;

    vector<map<string, Task>> baselines;

    static bool allowed(
        ChangeStatus current,
        ChangeStatus next
    ) {
        switch (current) {
            case ChangeStatus::Draft:
                return next == ChangeStatus::Submitted ||
                       next == ChangeStatus::Cancelled;

            case ChangeStatus::Submitted:
                return next == ChangeStatus::UnderReview ||
                       next == ChangeStatus::Cancelled;

            case ChangeStatus::UnderReview:
                return next == ChangeStatus::Approved ||
                       next == ChangeStatus::Rejected;

            case ChangeStatus::Approved:
                return next == ChangeStatus::Implemented ||
                       next == ChangeStatus::Cancelled;

            default:
                return false;
        }
    }

    void transition(
        ChangeRequest& change,
        ChangeStatus next
    ) {
        if (!allowed(change.status, next)) {
            throw logic_error(
                "Invalid change-state transition: " +
                statusName(change.status) + " -> " +
                statusName(next)
            );
        }
        change.status = next;
    }

    void validateDependencies(
        const map<string, Task>& candidate
    ) const {
        map<string, int> color;

        // 0 = unvisited, 1 = visiting, 2 = completed.
        function<void(const string&)> visit =
            [&](const string& id) {
                if (color[id] == 1)
                    throw invalid_argument("Dependency cycle detected.");

                if (color[id] == 2)
                    return;

                auto it = candidate.find(id);

                if (it == candidate.end())
                    throw invalid_argument("Unknown task.");

                color[id] = 1;

                for (const string& dependency :
                     it->second.dependencies) {
                    auto dep = candidate.find(dependency);

                    if (dep == candidate.end())
                        throw invalid_argument(
                            "Missing dependency: " + dependency
                        );

                    visit(dependency);
                }

                color[id] = 2;
            };

        for (const auto& [id, task] : candidate)
            visit(id);
    }

    void validateSchedule(
        const map<string, Task>& candidate
    ) const {
        for (const auto& [id, task] : candidate) {
            task.validate();

            if (id != task.id)
                throw invalid_argument("Task key mismatch.");

            for (const string& dependency : task.dependencies) {
                const Task& predecessor = candidate.at(dependency);

                if (task.startDay <= predecessor.endDay) {
                    throw invalid_argument(
                        "Dependency overlap between " +
                        dependency + " and " + id
                    );
                }
            }
        }

        validateDependencies(candidate);
    }

    ChangeRequest& getChange(const string& id) {
        auto it = changes.find(id);
        if (it == changes.end())
            throw invalid_argument("Change request not found.");
        return it->second;
    }

public:
    ScheduleGovernanceEngine(
        string name,
        double budget,
        BranchPolicy branchPolicy
    )
        : projectName(move(name)),
          approvedBudget(budget),
          currentCost(0.0),
          policy(branchPolicy) {
        if (projectName.empty() || budget <= 0)
            throw invalid_argument("Invalid project configuration.");
    }

    void addTask(Task task) {
        task.validate();

        if (tasks.count(task.id))
            throw invalid_argument("Duplicate task ID.");

        tasks.emplace(task.id, move(task));
        try {
            validateSchedule(tasks);
        } catch (...) {
            tasks.erase(task.id);
            throw;
        }
    }

    void setCurrentCost(double cost) {
        if (cost < 0 || !isfinite(cost))
            throw invalid_argument("Invalid project cost.");

        currentCost = cost;
    }

    void createBaseline() {
        validateSchedule(tasks);
        baselines.push_back(tasks);
    }

    void createChange(ChangeRequest change) {
        if (change.id.empty() || change.title.empty() ||
            change.requester.empty() || change.reason.empty()) {
            throw invalid_argument("Incomplete change request.");
        }

        if (changes.count(change.id))
            throw invalid_argument("Duplicate change request.");

        if (change.proposedDates.empty())
            throw invalid_argument("No proposed dates supplied.");

        for (const auto& [id, dates] : change.proposedDates) {
            auto task = tasks.find(id);

            if (task == tasks.end())
                throw invalid_argument("Unknown task: " + id);

            if (task->second.progress == 100)
                throw invalid_argument("Completed task cannot be changed.");

            if (dates.first < 0 || dates.second < dates.first)
                throw invalid_argument("Invalid proposed dates.");
        }

        changes.emplace(change.id, move(change));
    }

    void submit(const string& id) {
        ChangeRequest& change = getChange(id);
        transition(change, ChangeStatus::Submitted);
    }

    ImpactReport assess(const string& id) {
        ChangeRequest& change = getChange(id);

        ImpactReport report;
        report.costImpact = change.costImpact;

        for (const auto& [taskId, dates] :
             change.proposedDates) {
            const Task& original = tasks.at(taskId);

            int delay = dates.second - original.endDay;

            report.maximumDelay = max(
                report.maximumDelay,
                delay
            );

            report.findings.push_back(
                taskId + ": end-date shift = " +
                to_string(delay) + " days"
            );
        }

        report.riskScore = min(
            100,
            abs(report.maximumDelay) * 2 +
            static_cast<int>(
                abs(report.costImpact) / approvedBudget * 100
            )
        );

        change.maximumDelay = report.maximumDelay;
        change.riskScore = report.riskScore;

        return report;
    }

    void recordReview(
        const string& id,
        const string& reviewer,
        ReviewDecision decision,
        const string& comments
    ) {
        ChangeRequest& change = getChange(id);

        if (reviewer.empty())
            throw invalid_argument("Reviewer identity required.");

        if (change.status == ChangeStatus::Submitted)
            transition(change, ChangeStatus::UnderReview);

        if (change.status != ChangeStatus::UnderReview)
            throw logic_error("Change is not under review.");

        for (const Review& review : change.reviews) {
            if (review.reviewer == reviewer)
                throw invalid_argument("Duplicate reviewer.");
        }

        change.reviews.push_back({
            reviewer, decision, comments
        });

        if (decision == ReviewDecision::Reject) {
            transition(change, ChangeStatus::Rejected);
            return;
        }

        int approvals = count_if(
            change.reviews.begin(),
            change.reviews.end(),
            [](const Review& review) {
                return review.decision == ReviewDecision::Approve;
            }
        );

        if (approvals >= policy.requiredApprovals)
            transition(change, ChangeStatus::Approved);
    }

    MergePolicyResult evaluateEligibility(
        const string& id,
        vector<string>& reasons
    ) {
        ChangeRequest& change = getChange(id);

        if (change.status != ChangeStatus::Approved) {
            reasons.push_back("Required approvals are incomplete.");
        }

        if (change.maximumDelay > policy.maximumDelayDays) {
            reasons.push_back("Maximum delay policy violated.");
        }

        if (change.costImpact >
            approvedBudget * policy.maximumBudgetIncrease) {
            reasons.push_back("Budget tolerance exceeded.");
        }

        if (policy.requireBudgetAvailability &&
            currentCost + change.costImpact > approvedBudget) {
            reasons.push_back("Insufficient remaining budget.");
        }

        if (change.costImpact < 0 &&
            currentCost + change.costImpact < 0) {
            reasons.push_back("Cost reduction exceeds current cost.");
        }

        return reasons.empty()
            ? MergePolicyResult::Eligible
            : MergePolicyResult::Blocked;
    }

    void implement(const string& id) {
        ChangeRequest& change = getChange(id);

        vector<string> reasons;

        if (evaluateEligibility(id, reasons) ==
            MergePolicyResult::Blocked) {
            string message = "Implementation blocked:";
            for (const string& reason : reasons)
                message += "\n- " + reason;
            throw logic_error(message);
        }

        map<string, Task> candidate = tasks;

        for (const auto& [taskId, dates] :
             change.proposedDates) {
            Task& task = candidate.at(taskId);

            task.startDay = dates.first;
            task.endDay = dates.second;
        }

        // The complete candidate is validated before live state changes.
        if (policy.requireDependencyValidation)
            validateSchedule(candidate);

        double newCost = currentCost + change.costImpact;

        if (newCost < 0)
            throw logic_error("Project cost cannot be negative.");

        map<string, Task> previous = tasks;
        double previousCost = currentCost;

        try {
            tasks = candidate;
            currentCost = newCost;

            baselines.push_back(tasks);
            transition(change, ChangeStatus::Implemented);
        } catch (...) {
            tasks = previous;
            currentCost = previousCost;
            throw;
        }
    }

    void printReport() const {
        cout << "\nPROJECT GOVERNANCE REPORT\n";
        cout << "Project: " << projectName << "\n";
        cout << "Tasks: " << tasks.size() << "\n";
        cout << "Baseline versions: " << baselines.size() << "\n";
        cout << fixed << setprecision(2);
        cout << "Approved budget: " << approvedBudget << "\n";
        cout << "Current cost: " << currentCost << "\n";
        cout << "Remaining budget: "
             << approvedBudget - currentCost << "\n";

        cout << "\nTASKS\n";

        for (const auto& [id, task] : tasks) {
            cout << id << " | " << task.name
                 << " | Days " << task.startDay
                 << "-" << task.endDay
                 << " | Progress " << task.progress
                 << "%\n";
        }

        cout << "\nCHANGE REQUESTS\n";

        for (const auto& [id, change] : changes) {
            cout << id << " | " << change.title
                 << " | " << statusName(change.status)
                 << " | Risk " << change.riskScore
                 << "\n";
        }
    }
};

int main() {
    try {
        BranchPolicy policy;
        policy.requiredApprovals = 2;
        policy.maximumDelayDays = 30;
        policy.maximumBudgetIncrease = 0.10;

        ScheduleGovernanceEngine engine(
            "Enterprise Infrastructure Project",
            500000,
            policy
        );

        engine.setCurrentCost(250000);

        engine.addTask({
            "T1", "Requirements", 0, 4, 100, {}, "Planning"
        });

        engine.addTask({
            "T2", "Architecture", 5, 9, 100, {"T1"}, "Design"
        });

        engine.addTask({
            "T3", "Implementation", 10, 19, 40, {"T2"}, "Engineering"
        });

        engine.addTask({
            "T4", "Testing", 20, 24, 0, {"T3"}, "Quality Assurance"
        });

        engine.createBaseline();

        ChangeRequest change;
        change.id = "CR-2026-001";
        change.title = "Extend implementation timeline";
        change.requester = "Engineering Manager";
        change.reason = "Additional integration testing.";
        change.costImpact = 15000;
        change.proposedDates = {
            {"T3", {10, 22}},
            {"T4", {23, 27}}
        };

        engine.createChange(change);
        engine.submit(change.id);

        ImpactReport impact = engine.assess(change.id);

        cout << "IMPACT ASSESSMENT\n";
        cout << "Maximum delay: "
             << impact.maximumDelay << " days\n";
        cout << "Cost impact: "
             << impact.costImpact << "\n";
        cout << "Risk score: "
             << impact.riskScore << "/100\n";

        for (const string& finding : impact.findings)
            cout << finding << "\n";

        engine.recordReview(
            change.id,
            "Technical Director",
            ReviewDecision::Approve,
            "Technical impact accepted."
        );

        engine.recordReview(
            change.id,
            "Project Sponsor",
            ReviewDecision::Approve,
            "Funding accepted."
        );

        vector<string> reasons;

        if (engine.evaluateEligibility(change.id, reasons) ==
            MergePolicyResult::Eligible) {
            cout << "\nChange is eligible for implementation.\n";
            engine.implement(change.id);
        } else {
            cout << "\nChange is blocked.\n";
            for (const string& reason : reasons)
                cout << reason << "\n";
        }

        engine.printReport();

        cout << "\nAll governance checks passed.\n";

    } catch (const exception& error) {
        cerr << "Schedule governance failure: "
             << error.what() << "\n";
        return 1;
    }

    return 0;
}
