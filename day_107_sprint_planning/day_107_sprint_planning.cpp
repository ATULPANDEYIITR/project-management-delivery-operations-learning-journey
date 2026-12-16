#include <algorithm>
#include <iostream>
#include <iomanip>
#include <map>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>
#include <functional>

using namespace std;

struct TeamMember {
    string name;
    double dailyCapacity;
};

struct Task {
    string id;
    string title;
    double estimate;
    int priority;
    string assignee;
    vector<string> dependencies;
};

class SprintPlanner {
private:
    string sprintName;
    int workingDays;

    map<string, TeamMember> members;
    map<string, Task> tasks;

    void validateDependencies() const {
        for (const auto& [id, task] : tasks) {
            for (const string& dependency : task.dependencies) {
                if (!tasks.count(dependency)) {
                    throw invalid_argument(
                        "Unknown dependency: " + dependency
                    );
                }

                if (dependency == id) {
                    throw invalid_argument(
                        "Task cannot depend on itself."
                    );
                }
            }
        }

        set<string> visited;
        set<string> active;

        function<void(const string&)> visit =
            [&](const string& id) {
                if (active.count(id)) {
                    throw invalid_argument(
                        "Circular dependency detected."
                    );
                }

                if (visited.count(id)) return;

                active.insert(id);

                for (const string& dependency :
                     tasks.at(id).dependencies) {
                    visit(dependency);
                }

                active.erase(id);
                visited.insert(id);
            };

        for (const auto& [id, task] : tasks) {
            visit(id);
        }
    }

public:
    SprintPlanner(string name, int days)
        : sprintName(move(name)), workingDays(days) {

        if (sprintName.empty()) {
            throw invalid_argument("Sprint name is required.");
        }

        if (workingDays < 1 || workingDays > 30) {
            throw invalid_argument(
                "Working days must be between 1 and 30."
            );
        }
    }

    void addMember(const TeamMember& member) {
        if (member.name.empty() || member.dailyCapacity <= 0) {
            throw invalid_argument("Invalid team member.");
        }

        if (members.count(member.name)) {
            throw invalid_argument("Duplicate team member.");
        }

        members.emplace(member.name, member);
    }

    void addTask(const Task& task) {
        if (task.id.empty() || task.title.empty() ||
            task.assignee.empty() || task.estimate <= 0 ||
            task.priority < 1 || task.priority > 5) {
            throw invalid_argument("Invalid task information.");
        }

        if (tasks.count(task.id)) {
            throw invalid_argument("Duplicate task ID.");
        }

        set<string> uniqueDependencies;

        for (const auto& dependency : task.dependencies) {
            if (!uniqueDependencies.insert(dependency).second) {
                throw invalid_argument(
                    "Duplicate task dependency."
                );
            }
        }

        tasks.emplace(task.id, task);
    }

    void plan() const {
        validateDependencies();

        map<string, double> capacity;

        double totalCapacity = 0;

        for (const auto& [name, member] : members) {
            double available =
                member.dailyCapacity * workingDays;

            capacity[name] = available;
            totalCapacity += available;
        }

        vector<Task> ordered;

        for (const auto& [id, task] : tasks) {
            if (!members.count(task.assignee)) {
                throw invalid_argument(
                    "Unknown assignee: " + task.assignee
                );
            }

            ordered.push_back(task);
        }

        sort(ordered.begin(), ordered.end(),
            [](const Task& a, const Task& b) {
                if (a.priority != b.priority)
                    return a.priority > b.priority;

                if (a.estimate != b.estimate)
                    return a.estimate < b.estimate;

                return a.id < b.id;
            }
        );

        set<string> completed;
        set<string> remaining;

        for (const auto& task : ordered) {
            remaining.insert(task.id);
        }

        map<string, Task> planned;

        while (!remaining.empty()) {
            bool progress = false;

            for (const auto& task : ordered) {
                if (!remaining.count(task.id)) continue;

                bool ready = true;

                for (const string& dependency :
                     task.dependencies) {
                    if (!completed.count(dependency)) {
                        ready = false;
                        break;
                    }
                }

                if (!ready) continue;

                double available = capacity.at(task.assignee);

                if (task.estimate <= available) {
                    planned.emplace(task.id, task);

                    capacity[task.assignee] -= task.estimate;

                    completed.insert(task.id);
                    remaining.erase(task.id);
                    progress = true;
                }
            }

            if (!progress) break;
        }

        double plannedEffort = 0;

        cout << fixed << setprecision(2);

        cout << "\nSPRINT PLANNING REPORT\n";
        cout << "Sprint: " << sprintName << '\n';
        cout << "Working days: " << workingDays << '\n';
        cout << "Total capacity: " << totalCapacity << '\n';

        cout << "\nPLANNED TASKS\n";

        for (const auto& [id, task] : planned) {
            cout << id << " | " << task.title
                 << " | " << task.assignee
                 << " | Estimate: " << task.estimate
                 << " | Priority: " << task.priority << '\n';

            plannedEffort += task.estimate;
        }

        cout << "\nBACKLOG\n";

        for (const string& id : remaining) {
            const Task& task = tasks.at(id);

            bool dependencyBlocked = false;

            for (const string& dependency : task.dependencies) {
                if (!completed.count(dependency)) {
                    dependencyBlocked = true;
                    break;
                }
            }

            cout << id << " | " << task.title << " | "
                 << (dependencyBlocked
                    ? "Dependency not planned"
                    : "Insufficient capacity")
                 << '\n';
        }

        cout << "\nPLANNED EFFORT: " << plannedEffort << '\n';

        cout << "\nREMAINING CAPACITY\n";

        for (const auto& [name, available] : capacity) {
            cout << name << ": " << available << '\n';
        }
    }
};

int main() {
    try {
        SprintPlanner planner("Sprint 01", 10);

        planner.addMember({"Alice", 6});
        planner.addMember({"Bob", 5});
        planner.addMember({"Charlie", 4});

        planner.addTask({
            "T001", "Design API", 8, 5, "Alice", {}
        });

        planner.addTask({
            "T002", "Implement API", 12, 5, "Bob", {"T001"}
        });

        planner.addTask({
            "T003", "Create database schema", 10, 4,
            "Charlie", {}
        });

        planner.addTask({
            "T004", "Write API tests", 6, 3,
            "Alice", {"T002"}
        });

        planner.addTask({
            "T005", "Update documentation", 5, 2, "Bob", {}
        });

        planner.plan();

    } catch (const exception& error) {
        cerr << "Planning error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
