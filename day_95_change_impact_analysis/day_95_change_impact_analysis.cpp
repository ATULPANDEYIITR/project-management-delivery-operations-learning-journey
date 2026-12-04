#include <algorithm>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <map>
#include <queue>
#include <set>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <vector>

using namespace std;

enum class Criticality {
    Low,
    Medium,
    High,
    Critical
};

enum class ChangeType {
    Code,
    Database,
    API,
    Infrastructure,
    Security,
    Configuration
};

enum class ImpactLevel {
    Low,
    Medium,
    High,
    Critical
};

struct Component {
    string id;
    string name;
    Criticality criticality;
    string owner;
    vector<string> dependencies;
    double recoveryHours;
};

struct ChangeRequest {
    string id;
    string description;
    ChangeType type;
    vector<string> changedComponents;
    int severity;
    double probability;
    bool breaking;
};

struct ImpactRecord {
    string componentId;
    string componentName;
    string owner;
    int distance;
    double riskScore;
    ImpactLevel level;
    vector<string> reasons;
};

class DependencyGraph {
private:
    unordered_map<string, Component> components;
    unordered_map<string, vector<string>> reverseDependencies;

    void detectCycles() const {
        map<string, int> state;

        function<void(const string&)> visit =
            [&](const string& id) {
                if (state[id] == 1) {
                    throw runtime_error(
                        "Circular dependency detected: " + id
                    );
                }

                if (state[id] == 2) return;

                state[id] = 1;

                for (const auto& dependency :
                     components.at(id).dependencies) {
                    visit(dependency);
                }

                state[id] = 2;
            };

        for (const auto& entry : components) {
            visit(entry.first);
        }
    }

public:
    void addComponent(const Component& component) {
        if (component.id.empty() || component.name.empty()) {
            throw invalid_argument(
                "Component ID and name are required"
            );
        }

        if (component.owner.empty()) {
            throw invalid_argument("Component owner is required");
        }

        if (component.recoveryHours < 0) {
            throw invalid_argument(
                "Recovery hours cannot be negative"
            );
        }

        if (components.count(component.id)) {
            throw invalid_argument(
                "Duplicate component: " + component.id
            );
        }

        components.emplace(component.id, component);
    }

    void build() {
        reverseDependencies.clear();

        for (const auto& entry : components) {
            const string& id = entry.first;

            for (const auto& dependency :
                 entry.second.dependencies) {
                if (!components.count(dependency)) {
                    throw invalid_argument(
                        id + " references unknown dependency " +
                        dependency
                    );
                }

                reverseDependencies[dependency].push_back(id);
            }
        }

        detectCycles();
    }

    const Component& getComponent(const string& id) const {
        auto it = components.find(id);

        if (it == components.end()) {
            throw invalid_argument(
                "Unknown component: " + id
            );
        }

        return it->second;
    }

    map<string, int> findAffected(
        const vector<string>& changed
    ) const {
        map<string, int> distance;
        queue<string> pending;

        for (const auto& id : changed) {
            getComponent(id);

            if (!distance.count(id)) {
                distance[id] = 0;
                pending.push(id);
            }
        }

        while (!pending.empty()) {
            string current = pending.front();
            pending.pop();

            auto it = reverseDependencies.find(current);

            if (it == reverseDependencies.end()) continue;

            for (const auto& dependent : it->second) {
                if (!distance.count(dependent)) {
                    distance[dependent] = distance[current] + 1;
                    pending.push(dependent);
                }
            }
        }

        return distance;
    }
};

class ImpactEngine {
private:
    const DependencyGraph& graph;

    static double criticalityWeight(Criticality criticality) {
        switch (criticality) {
            case Criticality::Low: return 1.0;
            case Criticality::Medium: return 1.5;
            case Criticality::High: return 2.0;
            case Criticality::Critical: return 3.0;
        }

        throw logic_error("Invalid criticality");
    }

    static ImpactLevel classify(double score) {
        if (score >= 70) return ImpactLevel::Critical;
        if (score >= 45) return ImpactLevel::High;
        if (score >= 25) return ImpactLevel::Medium;
        return ImpactLevel::Low;
    }

    static string levelName(ImpactLevel level) {
        switch (level) {
            case ImpactLevel::Low: return "LOW";
            case ImpactLevel::Medium: return "MEDIUM";
            case ImpactLevel::High: return "HIGH";
            case ImpactLevel::Critical: return "CRITICAL";
        }

        return "UNKNOWN";
    }

    static string typeName(ChangeType type) {
        switch (type) {
            case ChangeType::Code: return "CODE";
            case ChangeType::Database: return "DATABASE";
            case ChangeType::API: return "API";
            case ChangeType::Infrastructure:
                return "INFRASTRUCTURE";
            case ChangeType::Security: return "SECURITY";
            case ChangeType::Configuration:
                return "CONFIGURATION";
        }

        return "UNKNOWN";
    }

public:
    explicit ImpactEngine(const DependencyGraph& dependencyGraph)
        : graph(dependencyGraph) {}

    vector<ImpactRecord> analyze(
        const ChangeRequest& change
    ) const {
        if (change.id.empty() || change.description.empty()) {
            throw invalid_argument(
                "Change ID and description are required"
            );
        }

        if (change.severity < 1 || change.severity > 10) {
            throw invalid_argument(
                "Severity must be between 1 and 10"
            );
        }

        if (
            !isfinite(change.probability) ||
            change.probability < 0 ||
            change.probability > 1
        ) {
            throw invalid_argument(
                "Probability must be between 0 and 1"
            );
        }

        if (change.changedComponents.empty()) {
            throw invalid_argument(
                "At least one changed component is required"
            );
        }

        auto affected = graph.findAffected(
            change.changedComponents
        );

        vector<ImpactRecord> results;

        for (const auto& entry : affected) {
            const string& id = entry.first;
            int distance = entry.second;

            const Component& component =
                graph.getComponent(id);

            double categoryFactor = 1.0;

            if (
                change.type == ChangeType::Database ||
                change.type == ChangeType::Security
            ) {
                categoryFactor = 1.2;
            }

            double breakingFactor = change.breaking ? 1.25 : 1.0;
            double proximity = 1.0 / (1 + distance);

            double rawScore =
                change.severity *
                10.0 *
                change.probability *
                criticalityWeight(component.criticality) *
                categoryFactor *
                breakingFactor *
                proximity;

            double score = min(100.0, rawScore);

            vector<string> reasons;

            if (distance == 0) {
                reasons.push_back("Directly changed component");
            } else {
                reasons.push_back(
                    "Indirect dependency at distance " +
                    to_string(distance)
                );
            }

            if (component.criticality == Criticality::High ||
                component.criticality == Criticality::Critical) {
                reasons.push_back("High business criticality");
            }

            if (change.breaking) {
                reasons.push_back("Breaking change");
            }

            if (categoryFactor > 1) {
                reasons.push_back("Sensitive change category");
            }

            results.push_back({
                id,
                component.name,
                component.owner,
                distance,
                score,
                classify(score),
                reasons
            });
        }

        sort(
            results.begin(),
            results.end(),
            [](const ImpactRecord& a, const ImpactRecord& b) {
                if (a.riskScore != b.riskScore) {
                    return a.riskScore > b.riskScore;
                }
                return a.componentId < b.componentId;
            }
        );

        return results;
    }

    void printReport(
        const ChangeRequest& change,
        const vector<ImpactRecord>& results
    ) const {
        cout << "\nCHANGE IMPACT ANALYSIS\n";
        cout << "======================\n";

        cout << "Change ID: " << change.id << '\n';
        cout << "Description: " << change.description << '\n';
        cout << "Type: " << typeName(change.type) << '\n';
        cout << "Affected components: " << results.size() << '\n';

        int critical = 0;
        int high = 0;

        for (const auto& result : results) {
            if (result.level == ImpactLevel::Critical) critical++;
            if (result.level == ImpactLevel::High) high++;
        }

        cout << "Critical impacts: " << critical << '\n';
        cout << "High impacts: " << high << "\n\n";

        cout << left
             << setw(25) << "COMPONENT"
             << setw(12) << "IMPACT"
             << setw(12) << "RISK"
             << setw(10) << "DISTANCE"
             << "OWNER\n";

        cout << string(85, '-') << '\n';

        for (const auto& result : results) {
            cout << left
                 << setw(25) << result.componentName
                 << setw(12) << levelName(result.level)
                 << setw(12) << fixed << setprecision(2)
                 << result.riskScore
                 << setw(10) << result.distance
                 << result.owner << '\n';
        }

        cout << "\nINVESTIGATION DETAILS\n";

        for (const auto& result : results) {
            cout << "\n" << result.componentName << ":\n";

            for (const auto& reason : result.reasons) {
                cout << "  - " << reason << '\n';
            }
        }
    }
};

DependencyGraph createExampleGraph() {
    DependencyGraph graph;

    graph.addComponent({
        "database",
        "Customer Database",
        Criticality::Critical,
        "Database Team",
        {},
        8
    });

    graph.addComponent({
        "auth",
        "Authentication Service",
        Criticality::Critical,
        "Security Team",
        {"database"},
        6
    });

    graph.addComponent({
        "api",
        "Customer API",
        Criticality::High,
        "Backend Team",
        {"auth", "database"},
        4
    });

    graph.addComponent({
        "billing",
        "Billing Service",
        Criticality::High,
        "Finance Team",
        {"api"},
        5
    });

    graph.addComponent({
        "web",
        "Customer Web Application",
        Criticality::Medium,
        "Frontend Team",
        {"api", "auth"},
        2
    });

    graph.addComponent({
        "analytics",
        "Analytics Platform",
        Criticality::Medium,
        "Data Team",
        {"database", "billing"},
        3
    });

    graph.addComponent({
        "notifications",
        "Notification Service",
        Criticality::Low,
        "Platform Team",
        {"api"},
        1
    });

    graph.build();
    return graph;
}

void runTests() {
    DependencyGraph graph = createExampleGraph();

    auto affected = graph.findAffected({"database"});

    if (!affected.count("auth") ||
        !affected.count("api") ||
        !affected.count("billing") ||
        !affected.count("analytics")) {
        throw runtime_error("Dependency traversal test failed");
    }

    if (affected.at("database") != 0) {
        throw runtime_error("Direct impact distance test failed");
    }

    ImpactEngine engine(graph);

    ChangeRequest change{
        "CHG-2026-201",
        "Modify customer database schema",
        ChangeType::Database,
        {"database"},
        9,
        0.85,
        true
    };

    auto results = engine.analyze(change);

    if (results.size() != affected.size()) {
        throw runtime_error("Impact count test failed");
    }

    if (results.front().riskScore < results.back().riskScore) {
        throw runtime_error("Risk ordering test failed");
    }

    cout << "All C++17 validation tests passed.\n";
}

int main() {
    try {
        runTests();

        DependencyGraph graph = createExampleGraph();
        ImpactEngine engine(graph);

        ChangeRequest change{
            "CHG-2026-202",
            "Breaking database schema modification",
            ChangeType::Database,
            {"database"},
            9,
            0.85,
            true
        };

        auto results = engine.analyze(change);
        engine.printReport(change, results);

    } catch (const exception& error) {
        cerr << "Execution error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
