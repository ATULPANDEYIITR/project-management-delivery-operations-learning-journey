#include <algorithm>
#include <chrono>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

enum class RiskCategory {
    Operational,
    Financial,
    Cybersecurity,
    Compliance,
    Strategic,
    Reputational,
    Technological
};

enum class RiskStatus {
    Identified,
    Assessed,
    UnderReview,
    TreatmentPlanned,
    Mitigating,
    Accepted,
    Closed,
    Escalated
};

enum class Treatment {
    Avoid,
    Mitigate,
    Transfer,
    Accept
};

enum class ReviewDecision {
    Approve,
    Reassess,
    Escalate,
    Reject
};

string toString(RiskStatus status) {
    switch (status) {
        case RiskStatus::Identified: return "IDENTIFIED";
        case RiskStatus::Assessed: return "ASSESSED";
        case RiskStatus::UnderReview: return "UNDER_REVIEW";
        case RiskStatus::TreatmentPlanned: return "TREATMENT_PLANNED";
        case RiskStatus::Mitigating: return "MITIGATING";
        case RiskStatus::Accepted: return "ACCEPTED";
        case RiskStatus::Closed: return "CLOSED";
        case RiskStatus::Escalated: return "ESCALATED";
    }
    throw logic_error("Unknown risk status.");
}

string toString(Treatment treatment) {
    switch (treatment) {
        case Treatment::Avoid: return "AVOID";
        case Treatment::Mitigate: return "MITIGATE";
        case Treatment::Transfer: return "TRANSFER";
        case Treatment::Accept: return "ACCEPT";
    }
    throw logic_error("Unknown treatment.");
}

class RiskException : public runtime_error {
public:
    explicit RiskException(const string& message)
        : runtime_error(message) {}
};

struct RiskPolicy {
    int lowMax = 4;
    int mediumMax = 9;
    int highMax = 16;
    int criticalMax = 25;
    int acceptableScore = 9;

    RiskPolicy() {
        if (!(1 <= lowMax && lowMax < mediumMax &&
              mediumMax < highMax && highMax < criticalMax &&
              criticalMax == 25 &&
              acceptableScore >= 1 && acceptableScore <= 25)) {
            throw RiskException("Invalid risk policy.");
        }
    }

    string classify(int score) const {
        if (score < 1 || score > 25) {
            throw RiskException("Invalid risk score.");
        }

        if (score <= lowMax) return "LOW";
        if (score <= mediumMax) return "MEDIUM";
        if (score <= highMax) return "HIGH";
        return "CRITICAL";
    }
};

struct Control {
    string id;
    string description;
    double effectiveness;
    bool implemented;
    bool evidenceAvailable;

    void validate() const {
        if (id.empty() || description.empty()) {
            throw RiskException("Control information is incomplete.");
        }

        if (!isfinite(effectiveness) ||
            effectiveness < 0.0 || effectiveness > 1.0) {
            throw RiskException("Invalid control effectiveness.");
        }
    }

    double effectiveReduction() const {
        return implemented && evidenceAvailable
            ? effectiveness : 0.0;
    }
};

struct Review {
    string reviewer;
    ReviewDecision decision;
    string comments;
    chrono::system_clock::time_point timestamp;
};

struct AuditEvent {
    int riskId;
    string actor;
    string action;
    string details;
    chrono::system_clock::time_point timestamp;
};

struct Risk {
    int id;
    string title;
    string description;
    RiskCategory category;
    int likelihood;
    int impact;
    string owner;

    int inherentScore;
    int residualScore;

    RiskStatus status = RiskStatus::Identified;

    vector<Control> controls;
    vector<Review> reviews;

    optional<Treatment> treatment;
    optional<string> mitigationPlan;

    unsigned int version = 1;
};

class RiskManagementEngine {
private:
    RiskPolicy policy;
    map<int, Risk> risks;
    vector<AuditEvent> auditLog;
    int nextId = 1;

    void audit(
        int riskId,
        const string& actor,
        const string& action,
        const string& details
    ) {
        if (actor.empty()) {
            throw RiskException("Actor is required.");
        }

        auditLog.push_back({
            riskId,
            actor,
            action,
            details,
            chrono::system_clock::now()
        });
    }

    Risk& getRisk(int id) {
        auto it = risks.find(id);

        if (it == risks.end()) {
            throw RiskException("Risk not found.");
        }

        return it->second;
    }

    int calculateResidual(const Risk& risk) const {
        double exposure = risk.inherentScore;

        for (const auto& control : risk.controls) {
            exposure *= 1.0 - control.effectiveReduction();
        }

        return max(1, static_cast<int>(round(exposure)));
    }

public:
    explicit RiskManagementEngine(RiskPolicy p = {})
        : policy(p) {}

    int registerRisk(
        const string& title,
        const string& description,
        RiskCategory category,
        int likelihood,
        int impact,
        const string& owner,
        const string& actor
    ) {
        if (title.empty() || description.empty() || owner.empty()) {
            throw RiskException("Risk fields cannot be empty.");
        }

        if (likelihood < 1 || likelihood > 5 ||
            impact < 1 || impact > 5) {
            throw RiskException("Likelihood and impact must be 1-5.");
        }

        Risk risk{
            nextId++,
            title,
            description,
            category,
            likelihood,
            impact,
            owner,
            likelihood * impact,
            likelihood * impact
        };

        risk.status = RiskStatus::Assessed;

        const int id = risk.id;

        risks.emplace(id, move(risk));

        audit(id, actor, "RISK_REGISTERED", title);

        return id;
    }

    void addControl(
        int riskId,
        Control control,
        const string& actor
    ) {
        control.validate();

        Risk& risk = getRisk(riskId);

        if (risk.status == RiskStatus::Closed ||
            risk.status == RiskStatus::Accepted) {
            throw RiskException("Cannot modify finalized risk.");
        }

        auto duplicate = find_if(
            risk.controls.begin(),
            risk.controls.end(),
            [&](const Control& existing) {
                return existing.id == control.id;
            }
        );

        if (duplicate != risk.controls.end()) {
            throw RiskException("Duplicate control ID.");
        }

        risk.controls.push_back(move(control));
        risk.residualScore = calculateResidual(risk);
        ++risk.version;

        audit(riskId, actor, "CONTROL_ADDED", "Control registered.");
    }

    void assignTreatment(
        int riskId,
        Treatment treatment,
        const string& plan,
        const string& actor
    ) {
        Risk& risk = getRisk(riskId);

        if (plan.empty()) {
            throw RiskException("Treatment plan is required.");
        }

        if (risk.status == RiskStatus::Closed ||
            risk.status == RiskStatus::Accepted) {
            throw RiskException("Risk is finalized.");
        }

        if (treatment == Treatment::Accept &&
            risk.residualScore > policy.acceptableScore) {
            throw RiskException(
                "Risk exceeds the acceptance threshold."
            );
        }

        risk.treatment = treatment;
        risk.mitigationPlan = plan;
        risk.status = RiskStatus::TreatmentPlanned;

        ++risk.version;

        audit(
            riskId,
            actor,
            "TREATMENT_ASSIGNED",
            toString(treatment)
        );
    }

    void startReview(int riskId, const string& actor) {
        Risk& risk = getRisk(riskId);

        if (!(risk.status == RiskStatus::Assessed ||
              risk.status == RiskStatus::TreatmentPlanned ||
              risk.status == RiskStatus::Mitigating ||
              risk.status == RiskStatus::Escalated)) {
            throw RiskException("Invalid review transition.");
        }

        risk.status = RiskStatus::UnderReview;
        ++risk.version;

        audit(riskId, actor, "REVIEW_STARTED", "");
    }

    void submitReview(
        int riskId,
        const string& reviewer,
        ReviewDecision decision,
        const string& comments
    ) {
        Risk& risk = getRisk(riskId);

        if (risk.status != RiskStatus::UnderReview) {
            throw RiskException("Risk is not under review.");
        }

        if (reviewer.empty() || reviewer == risk.owner) {
            throw RiskException("Independent reviewer required.");
        }

        if (comments.empty()) {
            throw RiskException("Review comments are required.");
        }

        risk.reviews.push_back({
            reviewer,
            decision,
            comments,
            chrono::system_clock::now()
        });

        switch (decision) {
            case ReviewDecision::Approve:
                if (risk.residualScore > policy.acceptableScore) {
                    risk.status = RiskStatus::Escalated;
                } else if (risk.treatment == Treatment::Accept) {
                    risk.status = RiskStatus::Accepted;
                } else if (risk.treatment.has_value()) {
                    risk.status = RiskStatus::TreatmentPlanned;
                } else {
                    risk.status = RiskStatus::Assessed;
                }
                break;

            case ReviewDecision::Reassess:
            case ReviewDecision::Reject:
                risk.status = RiskStatus::Assessed;
                break;

            case ReviewDecision::Escalate:
                risk.status = RiskStatus::Escalated;
                break;
        }

        ++risk.version;

        audit(
            riskId,
            reviewer,
            "REVIEW_DECISION",
            comments
        );
    }

    void startMitigation(int riskId, const string& actor) {
        Risk& risk = getRisk(riskId);

        if (risk.status != RiskStatus::TreatmentPlanned ||
            risk.treatment != Treatment::Mitigate) {
            throw RiskException("Mitigation is not permitted.");
        }

        risk.status = RiskStatus::Mitigating;
        ++risk.version;

        audit(riskId, actor, "MITIGATION_STARTED", "");
    }

    void closeRisk(
        int riskId,
        const string& evidence,
        const string& actor
    ) {
        Risk& risk = getRisk(riskId);

        if (evidence.empty()) {
            throw RiskException("Closure evidence is required.");
        }

        if (!(risk.status == RiskStatus::Accepted ||
              risk.status == RiskStatus::Mitigating)) {
            throw RiskException("Risk cannot be closed.");
        }

        if (risk.status == RiskStatus::Mitigating &&
            risk.residualScore > policy.acceptableScore) {
            throw RiskException("Residual risk remains too high.");
        }

        risk.status = RiskStatus::Closed;
        ++risk.version;

        audit(riskId, actor, "RISK_CLOSED", evidence);
    }

    void printAssessment(int riskId) {
        const Risk& risk = getRisk(riskId);

        cout << "\nRisk: " << risk.title << '\n'
             << "Owner: " << risk.owner << '\n'
             << "Inherent score: " << risk.inherentScore << '\n'
             << "Inherent level: "
             << policy.classify(risk.inherentScore) << '\n'
             << "Residual score: " << risk.residualScore << '\n'
             << "Residual level: "
             << policy.classify(risk.residualScore) << '\n'
             << "Status: " << toString(risk.status) << '\n'
             << "Controls: " << risk.controls.size() << '\n'
             << "Version: " << risk.version << '\n';
    }

    void printDashboard() const {
        map<string, int> counts{
            {"LOW", 0},
            {"MEDIUM", 0},
            {"HIGH", 0},
            {"CRITICAL", 0}
        };

        int escalated = 0;
        int underReview = 0;

        for (const auto& entry : risks) {
            const Risk& risk = entry.second;

            ++counts[policy.classify(risk.residualScore)];

            if (risk.status == RiskStatus::Escalated) {
                ++escalated;
            }

            if (risk.status == RiskStatus::UnderReview) {
                ++underReview;
            }
        }

        cout << "\nRISK DASHBOARD\n";

        for (const auto& item : counts) {
            cout << item.first << ": " << item.second << '\n';
        }

        cout << "Total risks: " << risks.size() << '\n'
             << "Escalated: " << escalated << '\n'
             << "Under review: " << underReview << '\n'
             << "Audit events: " << auditLog.size() << '\n';
    }

    void validateInvariants() const {
        for (const auto& entry : risks) {
            const Risk& risk = entry.second;

            if (risk.inherentScore < 1 ||
                risk.inherentScore > 25 ||
                risk.residualScore < 1 ||
                risk.residualScore > risk.inherentScore) {
                throw RiskException("Risk invariant violated.");
            }
        }
    }
};

int main() {
    try {
        RiskManagementEngine engine;

        int riskId = engine.registerRisk(
            "Critical infrastructure access compromise",
            "Unauthorized credentials may compromise operational systems.",
            RiskCategory::Cybersecurity,
            4,
            5,
            "Security Operations Manager",
            "Risk Officer"
        );

        engine.addControl(
            riskId,
            {
                "CTRL-001",
                "Multi-factor authentication",
                0.60,
                true,
                true
            },
            "Security Manager"
        );

        engine.addControl(
            riskId,
            {
                "CTRL-002",
                "Privileged access monitoring",
                0.50,
                true,
                true
            },
            "Security Manager"
        );

        engine.printAssessment(riskId);

        engine.assignTreatment(
            riskId,
            Treatment::Mitigate,
            "Strengthen privileged access certification.",
            "Risk Manager"
        );

        engine.startReview(riskId, "Risk Manager");

        engine.submitReview(
            riskId,
            "Independent Auditor",
            ReviewDecision::Approve,
            "Assessment and treatment plan verified."
        );

        engine.printAssessment(riskId);
        engine.printDashboard();
        engine.validateInvariants();

        cout << "\nAll governance validations passed.\n";

    } catch (const exception& error) {
        cerr << "Risk management error: "
             << error.what() << '\n';

        return 1;
    }

    return 0;
}
