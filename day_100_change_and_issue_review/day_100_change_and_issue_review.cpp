#include <algorithm>
#include <chrono>
#include <iostream>
#include <map>
#include <set>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <vector>

using namespace std;

enum class Role {
    Contributor,
    Reviewer,
    Maintainer,
    Administrator
};

enum class ChangeState {
    Draft,
    Open,
    UnderReview,
    ChangesRequested,
    Approved,
    Merged,
    Closed
};

enum class ReviewDecision {
    Comment,
    Approve,
    RequestChanges
};

enum class CheckState {
    Pending,
    Passed,
    Failed
};

enum class IssueState {
    Open,
    Triaged,
    InProgress,
    Resolved,
    Closed
};

string toString(ChangeState state) {
    switch (state) {
        case ChangeState::Draft: return "Draft";
        case ChangeState::Open: return "Open";
        case ChangeState::UnderReview: return "Under Review";
        case ChangeState::ChangesRequested: return "Changes Requested";
        case ChangeState::Approved: return "Approved";
        case ChangeState::Merged: return "Merged";
        case ChangeState::Closed: return "Closed";
    }
    return "Unknown";
}

struct User {
    string id;
    string name;
    Role role;
    bool active = true;
};

struct Commit {
    string hash;
    string message;
};

struct Review {
    int id;
    string reviewerId;
    ReviewDecision decision;
    string commitHash;
    bool dismissed = false;
};

struct Discussion {
    int id;
    string authorId;
    string file;
    int line;
    string body;
    bool resolved = false;
};

struct StatusCheck {
    string name;
    CheckState state;
    string details;
};

struct ChangeRequest {
    int id;
    string title;
    string description;
    string authorId;
    string sourceBranch;
    string targetBranch;
    vector<Commit> commits;
    vector<Review> reviews;
    vector<Discussion> discussions;
    unordered_map<string, StatusCheck> checks;
    set<string> assignedReviewers;
    ChangeState state = ChangeState::Draft;
    bool draft = true;
    int requiredApprovals = 2;
    unsigned long version = 1;
};

struct Issue {
    int id;
    string title;
    string description;
    string reporterId;
    string severity;
    string resolution;
    int linkedChangeId = 0;
    IssueState state = IssueState::Open;
};

struct BranchPolicy {
    bool protectedBranch = true;
    bool prohibitDirectPush = true;
    bool prohibitForcePush = true;
    bool prohibitDeletion = true;
    bool requireLinearHistory = true;
    bool requireMaintainerApproval = true;
    bool requireResolvedDiscussions = true;
    bool allowAdministratorBypass = false;
    int requiredApprovals = 2;
    set<string> requiredChecks = {
        "tests", "security", "lint"
    };
};

class GovernanceEngine {
private:
    unordered_map<string, User> users;
    unordered_map<int, ChangeRequest> changes;
    unordered_map<int, Issue> issues;
    unordered_map<string, BranchPolicy> policies;

    vector<string> audit;
    int nextChangeId = 1;
    int nextIssueId = 1;
    int nextReviewId = 1;
    int nextDiscussionId = 1;

    static void validateText(const string& value,
                             const string& field) {
        if (value.empty() || value.size() > 10000) {
            throw invalid_argument("Invalid " + field);
        }
    }

    const User& getUser(const string& id) const {
        auto it = users.find(id);

        if (it == users.end() || !it->second.active) {
            throw runtime_error("Unknown or inactive user");
        }

        return it->second;
    }

    ChangeRequest& getChange(int id) {
        auto it = changes.find(id);

        if (it == changes.end()) {
            throw runtime_error("Change request not found");
        }

        return it->second;
    }

    const ChangeRequest& getChange(int id) const {
        auto it = changes.find(id);

        if (it == changes.end()) {
            throw runtime_error("Change request not found");
        }

        return it->second;
    }

    Issue& getIssue(int id) {
        auto it = issues.find(id);

        if (it == issues.end()) {
            throw runtime_error("Issue not found");
        }

        return it->second;
    }

    static bool canReview(Role role) {
        return role == Role::Reviewer ||
               role == Role::Maintainer ||
               role == Role::Administrator;
    }

    static bool canMaintain(Role role) {
        return role == Role::Maintainer ||
               role == Role::Administrator;
    }

    void log(const string& event) {
        audit.push_back(event);
    }

public:
    void addUser(User user) {
        validateText(user.id, "user ID");
        validateText(user.name, "user name");

        if (users.count(user.id)) {
            throw invalid_argument("Duplicate user");
        }

        users.emplace(user.id, move(user));
    }

    int createChange(
        const string& authorId,
        const string& title,
        const string& description,
        const string& sourceBranch,
        const string& targetBranch,
        const vector<Commit>& commits,
        bool draft = true
    ) {
        const User& author = getUser(authorId);

        validateText(title, "title");
        validateText(description, "description");
        validateText(sourceBranch, "source branch");
        validateText(targetBranch, "target branch");

        if (sourceBranch == targetBranch) {
            throw invalid_argument("Branches must differ");
        }

        if (commits.empty() || commits.size() > 10000) {
            throw invalid_argument("Invalid changeset");
        }

        set<string> hashes;

        for (const auto& commit : commits) {
            validateText(commit.hash, "commit hash");

            if (!hashes.insert(commit.hash).second) {
                throw invalid_argument("Duplicate commit");
            }
        }

        int id = nextChangeId++;

        ChangeRequest change{
            id,
            title,
            description,
            author.id,
            sourceBranch,
            targetBranch,
            commits
        };

        change.draft = draft;
        change.state = draft
            ? ChangeState::Draft
            : ChangeState::Open;

        changes.emplace(id, move(change));
        policies.try_emplace(targetBranch, BranchPolicy{});

        log("CHANGE_CREATED:" + to_string(id));
        return id;
    }

    void assignReviewer(int changeId,
                        const string& reviewerId,
                        const string& actorId) {
        const User& actor = getUser(actorId);
        const User& reviewer = getUser(reviewerId);
        ChangeRequest& change = getChange(changeId);

        if (!canMaintain(actor.role)) {
            throw runtime_error("Reviewer assignment denied");
        }

        if (!canReview(reviewer.role) ||
            reviewerId == change.authorId) {
            throw invalid_argument("Invalid reviewer");
        }

        change.assignedReviewers.insert(reviewerId);
        change.version++;

        log("REVIEWER_ASSIGNED:" + reviewerId);
    }

    void publish(int changeId, const string& actorId) {
        const User& actor = getUser(actorId);
        ChangeRequest& change = getChange(changeId);

        if (actorId != change.authorId && !canMaintain(actor.role)) {
            throw runtime_error("Publish permission denied");
        }

        if (!change.draft) {
            throw logic_error("Already published");
        }

        change.draft = false;
        change.state = ChangeState::Open;
        change.version++;

        log("CHANGE_PUBLISHED:" + to_string(changeId));
    }

    int submitReview(
        int changeId,
        const string& reviewerId,
        ReviewDecision decision,
        const string& commitHash
    ) {
        const User& reviewer = getUser(reviewerId);
        ChangeRequest& change = getChange(changeId);

        if (!canReview(reviewer.role) ||
            reviewerId == change.authorId) {
            throw runtime_error("Review authorization failed");
        }

        if (change.draft ||
            change.state == ChangeState::Merged ||
            change.state == ChangeState::Closed) {
            throw logic_error("Change is not reviewable");
        }

        if (!change.assignedReviewers.empty() &&
            !change.assignedReviewers.count(reviewerId)) {
            throw runtime_error("Reviewer not assigned");
        }

        if (commitHash != change.commits.back().hash) {
            throw logic_error("Review must reference current commit");
        }

        int id = nextReviewId++;

        change.reviews.push_back({
            id, reviewerId, decision, commitHash, false
        });

        if (decision == ReviewDecision::RequestChanges) {
            change.state = ChangeState::ChangesRequested;
        } else {
            change.state = ChangeState::UnderReview;
        }

        change.version++;
        log("REVIEW_SUBMITTED:" + to_string(id));

        return id;
    }

    void addCommit(int changeId,
                   const string& actorId,
                   Commit commit) {
        const User& actor = getUser(actorId);
        ChangeRequest& change = getChange(changeId);

        if (actorId != change.authorId && !canMaintain(actor.role)) {
            throw runtime_error("Commit update denied");
        }

        if (change.state == ChangeState::Merged ||
            change.state == ChangeState::Closed) {
            throw logic_error("Terminal change");
        }

        validateText(commit.hash, "commit hash");

        for (const auto& existing : change.commits) {
            if (existing.hash == commit.hash) {
                throw invalid_argument("Duplicate commit");
            }
        }

        change.commits.push_back(move(commit));

        // Existing reviews remain in history but cannot approve
        // a different current commit.
        change.state = ChangeState::UnderReview;
        change.version++;

        log("COMMIT_ADDED:" + to_string(changeId));
    }

    int addDiscussion(int changeId,
                      const string& authorId,
                      const string& file,
                      int line,
                      const string& body) {
        getUser(authorId);
        ChangeRequest& change = getChange(changeId);

        if (change.state == ChangeState::Merged ||
            change.state == ChangeState::Closed) {
            throw logic_error("Change is terminal");
        }

        validateText(file, "file path");
        validateText(body, "discussion");

        if (file.front() == '/' ||
            file.find("..") != string::npos ||
            line < 1) {
            throw invalid_argument("Invalid discussion location");
        }

        int id = nextDiscussionId++;

        change.discussions.push_back({
            id, authorId, file, line, body, false
        });

        change.version++;
        log("DISCUSSION_CREATED:" + to_string(id));

        return id;
    }

    void resolveDiscussion(int changeId,
                           int discussionId,
                           const string& actorId) {
        const User& actor = getUser(actorId);
        ChangeRequest& change = getChange(changeId);

        if (!canReview(actor.role)) {
            throw runtime_error("Discussion resolution denied");
        }

        auto it = find_if(
            change.discussions.begin(),
            change.discussions.end(),
            [discussionId](const Discussion& d) {
                return d.id == discussionId;
            }
        );

        if (it == change.discussions.end()) {
            throw runtime_error("Discussion not found");
        }

        it->resolved = true;
        change.version++;

        log("DISCUSSION_RESOLVED:" + to_string(discussionId));
    }

    void updateCheck(int changeId,
                     const string& name,
                     CheckState state,
                     const string& details) {
        ChangeRequest& change = getChange(changeId);
        validateText(name, "check name");

        change.checks[name] = {
            name, state, details
        };

        change.version++;
        log("CHECK_UPDATED:" + name);
    }

    int createIssue(const string& reporterId,
                    const string& title,
                    const string& description,
                    const string& severity) {
        getUser(reporterId);
        validateText(title, "issue title");
        validateText(description, "issue description");

        const set<string> validSeverities = {
            "low", "medium", "high", "critical"
        };

        if (!validSeverities.count(severity)) {
            throw invalid_argument("Invalid severity");
        }

        int id = nextIssueId++;

        issues.emplace(id, Issue{
            id, title, description, reporterId, severity
        });

        log("ISSUE_CREATED:" + to_string(id));
        return id;
    }

    void linkIssue(int issueId,
                   int changeId,
                   const string& actorId) {
        const User& actor = getUser(actorId);

        if (!canMaintain(actor.role)) {
            throw runtime_error("Issue linking denied");
        }

        Issue& issue = getIssue(issueId);
        getChange(changeId);

        if (issue.linkedChangeId != 0) {
            throw logic_error("Issue already linked");
        }

        issue.linkedChangeId = changeId;
        log("ISSUE_LINKED:" + to_string(issueId));
    }

    void resolveIssue(int issueId,
                      const string& resolution,
                      const string& actorId) {
        const User& actor = getUser(actorId);

        if (!canMaintain(actor.role)) {
            throw runtime_error("Issue resolution denied");
        }

        Issue& issue = getIssue(issueId);
        validateText(resolution, "resolution");

        if (issue.linkedChangeId != 0 &&
            getChange(issue.linkedChangeId).state != ChangeState::Merged) {
            throw logic_error("Linked change must be merged");
        }

        if (issue.state == IssueState::Resolved ||
            issue.state == IssueState::Closed) {
            throw logic_error("Issue already resolved");
        }

        issue.resolution = resolution;
        issue.state = IssueState::Resolved;

        log("ISSUE_RESOLVED:" + to_string(issueId));
    }

    vector<string> evaluate(int changeId) const {
        const ChangeRequest& change = getChange(changeId);
        auto policyIt = policies.find(change.targetBranch);

        if (policyIt == policies.end()) {
            throw runtime_error("Branch policy not configured");
        }

        const BranchPolicy& policy = policyIt->second;
        vector<string> failures;

        if (change.draft) {
            failures.push_back("Draft change");
        }

        if (change.state == ChangeState::Merged ||
            change.state == ChangeState::Closed) {
            failures.push_back("Terminal change");
        }

        if (change.commits.empty()) {
            failures.push_back("No commits");
            return failures;
        }

        const string& currentHash = change.commits.back().hash;
        set<string> approvals;
        bool maintainerApproved = false;
        bool changesRequested = false;

        for (const auto& review : change.reviews) {
            auto userIt = users.find(review.reviewerId);

            if (userIt == users.end() || !userIt->second.active ||
                review.dismissed || review.commitHash != currentHash) {
                continue;
            }

            if (review.decision == ReviewDecision::Approve) {
                approvals.insert(review.reviewerId);

                if (userIt->second.role == Role::Maintainer ||
                    userIt->second.role == Role::Administrator) {
                    maintainerApproved = true;
                }
            }

            if (review.decision == ReviewDecision::RequestChanges) {
                changesRequested = true;
            }
        }

        if (static_cast<int>(approvals.size()) <
            policy.requiredApprovals) {
            failures.push_back("Insufficient approvals");
        }

        if (policy.requireMaintainerApproval && !maintainerApproved) {
            failures.push_back("Maintainer approval required");
        }

        if (changesRequested) {
            failures.push_back("Changes requested by reviewer");
        }

        for (const auto& name : policy.requiredChecks) {
            auto it = change.checks.find(name);

            if (it == change.checks.end() ||
                it->second.state != CheckState::Passed) {
                failures.push_back("Check not passed: " + name);
            }
        }

        if (policy.requireResolvedDiscussions) {
            for (const auto& discussion : change.discussions) {
                if (!discussion.resolved) {
                    failures.push_back("Unresolved discussion");
                    break;
                }
            }
        }

        return failures;
    }

    void merge(int changeId, const string& actorId) {
        const User& actor = getUser(actorId);

        if (!canMaintain(actor.role)) {
            throw runtime_error("Merge permission denied");
        }

        ChangeRequest& change = getChange(changeId);
        vector<string> failures = evaluate(changeId);

        if (!failures.empty()) {
            string message = "Merge blocked: ";

            for (const auto& failure : failures) {
                message += failure + "; ";
            }

            throw runtime_error(message);
        }

        change.state = ChangeState::Merged;
        change.version++;

        log("CHANGE_MERGED:" + to_string(changeId));
    }

    void closeChange(int changeId, const string& actorId) {
        const User& actor = getUser(actorId);
        ChangeRequest& change = getChange(changeId);

        if (actorId != change.authorId && !canMaintain(actor.role)) {
            throw runtime_error("Close permission denied");
        }

        if (change.state == ChangeState::Merged) {
            throw logic_error("Already merged");
        }

        change.state = ChangeState::Closed;
        change.version++;

        log("CHANGE_CLOSED:" + to_string(changeId));
    }

    void printReport() const {
        map<string, int> counts;

        for (const auto& entry : changes) {
            counts[toString(entry.second.state)]++;
        }

        cout << "\nRepository Governance Report\n";
        cout << "----------------------------\n";

        for (const auto& entry : counts) {
            cout << entry.first << ": " << entry.second << '\n';
        }

        cout << "Issues: " << issues.size() << '\n';
        cout << "Audit events: " << audit.size() << '\n';
    }
};

int main() {
    try {
        GovernanceEngine engine;

        engine.addUser({
            "alice", "Alice", Role::Contributor
        });

        engine.addUser({
            "bob", "Bob", Role::Reviewer
        });

        engine.addUser({
            "carol", "Carol", Role::Maintainer
        });

        int changeId = engine.createChange(
            "alice",
            "Implement security event auditing",
            "Record authentication and authorization events.",
            "feature/security-audit",
            "main",
            {
                {"c001", "Add event model"},
                {"c002", "Add event validation"}
            },
            false
        );

        engine.assignReviewer(changeId, "bob", "carol");

        int discussionId = engine.addDiscussion(
            changeId,
            "bob",
            "src/audit.cpp",
            85,
            "Confirm that access tokens are never logged."
        );

        engine.resolveDiscussion(changeId, discussionId, "carol");

        engine.submitReview(
            changeId, "bob",
            ReviewDecision::Approve, "c002"
        );

        engine.submitReview(
            changeId, "carol",
            ReviewDecision::Approve, "c002"
        );

        engine.updateCheck(
            changeId, "tests", CheckState::Passed, "All tests passed"
        );

        engine.updateCheck(
            changeId, "security", CheckState::Passed, "No findings"
        );

        engine.updateCheck(
            changeId, "lint", CheckState::Passed, "Style verified"
        );

        vector<string> failures = engine.evaluate(changeId);

        cout << "Change eligibility: "
             << (failures.empty() ? "ELIGIBLE" : "BLOCKED")
             << '\n';

        for (const auto& failure : failures) {
            cout << "Blocking condition: " << failure << '\n';
        }

        if (failures.empty()) {
            engine.merge(changeId, "carol");
        }

        int issueId = engine.createIssue(
            "alice",
            "Missing request correlation identifier",
            "Some audit records lack request correlation IDs.",
            "high"
        );

        engine.linkIssue(issueId, changeId, "carol");

        engine.resolveIssue(
            issueId,
            "Correlation identifiers are now recorded.",
            "carol"
        );

        engine.printReport();

    } catch (const exception& error) {
        cerr << "Governance error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
