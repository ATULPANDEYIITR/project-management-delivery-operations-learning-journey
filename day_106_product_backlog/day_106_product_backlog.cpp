#include <algorithm>
#include <fstream>
#include <iostream>
#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <vector>
#include <limits>
#include <cstdio>

using namespace std;

enum class Priority {
    CRITICAL,
    HIGH,
    MEDIUM,
    LOW
};

enum class Status {
    NEW,
    REFINED,
    READY,
    IN_PROGRESS,
    DONE
};

struct BacklogItem {
    int id;
    string title;
    string description;
    Priority priority;
    Status status;
    int storyPoints;
    optional<string> assignee;
    optional<string> sprint;
};

string toString(Priority p) {
    switch (p) {
        case Priority::CRITICAL: return "critical";
        case Priority::HIGH: return "high";
        case Priority::MEDIUM: return "medium";
        case Priority::LOW: return "low";
    }
    throw runtime_error("Invalid priority.");
}

string toString(Status s) {
    switch (s) {
        case Status::NEW: return "new";
        case Status::REFINED: return "refined";
        case Status::READY: return "ready";
        case Status::IN_PROGRESS: return "in_progress";
        case Status::DONE: return "done";
    }
    throw runtime_error("Invalid status.");
}

Priority parsePriority(const string& value) {
    if (value == "critical") return Priority::CRITICAL;
    if (value == "high") return Priority::HIGH;
    if (value == "medium") return Priority::MEDIUM;
    if (value == "low") return Priority::LOW;

    throw invalid_argument("Invalid priority.");
}

Status parseStatus(const string& value) {
    if (value == "new") return Status::NEW;
    if (value == "refined") return Status::REFINED;
    if (value == "ready") return Status::READY;
    if (value == "in_progress") return Status::IN_PROGRESS;
    if (value == "done") return Status::DONE;

    throw invalid_argument("Invalid status.");
}

string validateText(string value, const string& field, size_t maximum) {
    if (value.empty() || value.size() > maximum) {
        throw invalid_argument(field + " length is invalid.");
    }

    if (value.find_first_not_of(" \t\n\r") == string::npos) {
        throw invalid_argument(field + " cannot be empty.");
    }

    for (unsigned char c : value) {
        if (c < 32 && c != '\t' && c != '\n') {
            throw invalid_argument(field + " contains invalid characters.");
        }
    }

    size_t first = value.find_first_not_of(" \t\n\r");
    size_t last = value.find_last_not_of(" \t\n\r");

    return value.substr(first, last - first + 1);
}

class ProductBacklog {
private:
    map<int, BacklogItem> items;
    int nextId = 1;
    string filename;

    static int priorityOrder(Priority p) {
        switch (p) {
            case Priority::CRITICAL: return 0;
            case Priority::HIGH: return 1;
            case Priority::MEDIUM: return 2;
            case Priority::LOW: return 3;
        }
        return 4;
    }

    bool validTransition(Status oldStatus, Status newStatus) {
        switch (oldStatus) {
            case Status::NEW:
                return newStatus == Status::REFINED;

            case Status::REFINED:
                return newStatus == Status::READY ||
                       newStatus == Status::NEW;

            case Status::READY:
                return newStatus == Status::IN_PROGRESS ||
                       newStatus == Status::NEW;

            case Status::IN_PROGRESS:
                return newStatus == Status::DONE ||
                       newStatus == Status::READY;

            case Status::DONE:
                return false;
        }

        return false;
    }

public:
    explicit ProductBacklog(string file = "product_backlog.csv")
        : filename(move(file)) {
        load();
    }

    void load() {
        ifstream file(filename);

        if (!file.is_open()) {
            return;
        }

        map<int, BacklogItem> loaded;
        string line;
        int maximumId = 0;

        while (getline(file, line)) {
            if (line.empty()) continue;

            // CSV import is deliberately restricted to a simple,
            // quoted-field-free storage format.
            vector<string> fields;
            size_t start = 0;

            while (true) {
                size_t position = line.find(',', start);
                fields.push_back(
                    line.substr(start, position == string::npos
                        ? string::npos : position - start)
                );

                if (position == string::npos) break;
                start = position + 1;
            }

            if (fields.size() != 8) {
                throw runtime_error("Corrupted backlog CSV record.");
            }

            int id = stoi(fields[0]);
            int points = stoi(fields[5]);

            if (id <= 0 || points < 0 || points > 1000 ||
                loaded.count(id)) {
                throw runtime_error("Invalid backlog record.");
            }

            BacklogItem item{
                id,
                validateText(fields[1], "Title", 150),
                validateText(fields[2], "Description", 2000),
                parsePriority(fields[3]),
                parseStatus(fields[4]),
                points,
                fields[6].empty()
                    ? nullopt : optional<string>(fields[6]),
                fields[7].empty()
                    ? nullopt : optional<string>(fields[7])
            };

            loaded.emplace(id, move(item));
            maximumId = max(maximumId, id);
        }

        items = move(loaded);
        nextId = maximumId + 1;
    }

    void save() const {
        string temporary = filename + ".tmp";
        ofstream file(temporary, ios::trunc);

        if (!file.is_open()) {
            throw runtime_error("Cannot open backlog storage.");
        }

        for (const auto& [id, item] : items) {
            // Commas and newlines are prohibited in stored fields.
            file << id << ','
                 << item.title << ','
                 << item.description << ','
                 << toString(item.priority) << ','
                 << toString(item.status) << ','
                 << item.storyPoints << ','
                 << item.assignee.value_or("") << ','
                 << item.sprint.value_or("") << '\n';
        }

        file.flush();

        if (!file.good()) {
            file.close();
            remove(temporary.c_str());
            throw runtime_error("Backlog storage write failed.");
        }

        file.close();

        if (rename(temporary.c_str(), filename.c_str()) != 0) {
            remove(temporary.c_str());
            throw runtime_error("Cannot replace backlog storage.");
        }
    }

    BacklogItem addItem(
        string title,
        string description,
        Priority priority,
        int points
    ) {
        title = validateText(title, "Title", 150);
        description = validateText(description, "Description", 2000);

        if (title.find_first_of(",\r\n") != string::npos ||
            description.find_first_of(",\r\n") != string::npos) {
            throw invalid_argument("CSV fields cannot contain commas or newlines.");
        }

        if (points < 0 || points > 1000) {
            throw invalid_argument("Story points must be 0 to 1000.");
        }

        BacklogItem item{
            nextId, title, description, priority,
            Status::NEW, points, nullopt, nullopt
        };

        items.emplace(nextId, item);
        nextId++;

        try {
            save();
        } catch (...) {
            items.erase(item.id);
            nextId--;
            throw;
        }

        return item;
    }

    BacklogItem& getItem(int id) {
        auto iterator = items.find(id);

        if (iterator == items.end()) {
            throw out_of_range("Backlog item not found.");
        }

        return iterator->second;
    }

    void updateStatus(int id, Status status) {
        BacklogItem& item = getItem(id);

        if (status != item.status &&
            !validTransition(item.status, status)) {
            throw invalid_argument("Invalid status transition.");
        }

        Status previous = item.status;
        item.status = status;

        try {
            save();
        } catch (...) {
            item.status = previous;
            throw;
        }
    }

    void updatePriority(int id, Priority priority) {
        BacklogItem& item = getItem(id);
        Priority previous = item.priority;

        item.priority = priority;

        try {
            save();
        } catch (...) {
            item.priority = previous;
            throw;
        }
    }

    void assignItem(int id, string assignee) {
        BacklogItem& item = getItem(id);

        assignee = validateText(assignee, "Assignee", 100);

        if (assignee.find_first_of(",\r\n") != string::npos) {
            throw invalid_argument("Invalid assignee.");
        }

        auto previous = item.assignee;
        item.assignee = assignee;

        try {
            save();
        } catch (...) {
            item.assignee = previous;
            throw;
        }
    }

    void addToSprint(int id, string sprint) {
        BacklogItem& item = getItem(id);

        if (item.status != Status::READY &&
            item.status != Status::IN_PROGRESS) {
            throw invalid_argument(
                "Only ready or in-progress items can enter a sprint."
            );
        }

        sprint = validateText(sprint, "Sprint", 100);

        if (sprint.find_first_of(",\r\n") != string::npos) {
            throw invalid_argument("Invalid sprint name.");
        }

        auto previous = item.sprint;
        item.sprint = sprint;

        try {
            save();
        } catch (...) {
            item.sprint = previous;
            throw;
        }
    }

    void removeItem(int id) {
        BacklogItem item = getItem(id);
        items.erase(id);

        try {
            save();
        } catch (...) {
            items.emplace(id, item);
            throw;
        }
    }

    vector<BacklogItem> listItems() const {
        vector<BacklogItem> result;

        for (const auto& [id, item] : items) {
            result.push_back(item);
        }

        sort(result.begin(), result.end(),
            [](const BacklogItem& a, const BacklogItem& b) {
                if (priorityOrder(a.priority) != priorityOrder(b.priority)) {
                    return priorityOrder(a.priority) <
                           priorityOrder(b.priority);
                }
                return a.id < b.id;
            });

        return result;
    }

    void report() const {
        int total = 0;
        int completed = 0;
        int completedItems = 0;

        for (const auto& [id, item] : items) {
            total += item.storyPoints;

            if (item.status == Status::DONE) {
                completed += item.storyPoints;
                completedItems++;
            }
        }

        cout << "\n===== BACKLOG REPORT =====\n"
             << "Total items: " << items.size() << '\n'
             << "Completed items: " << completedItems << '\n'
             << "Total story points: " << total << '\n'
             << "Completed points: " << completed << '\n'
             << "Remaining points: " << total - completed << '\n';
    }
};

void displayItem(const BacklogItem& item) {
    cout << "\nID: " << item.id
         << "\nTitle: " << item.title
         << "\nDescription: " << item.description
         << "\nPriority: " << toString(item.priority)
         << "\nStatus: " << toString(item.status)
         << "\nStory Points: " << item.storyPoints
         << "\nAssignee: " << item.assignee.value_or("Unassigned")
         << "\nSprint: " << item.sprint.value_or("Unplanned")
         << '\n';
}

int main() {
    try {
        ProductBacklog backlog;

        while (true) {
            cout << "\n===== PRODUCT BACKLOG MANAGEMENT =====\n"
                 << "1. Add backlog item\n"
                 << "2. List backlog\n"
                 << "3. Update status\n"
                 << "4. Update priority\n"
                 << "5. Assign item\n"
                 << "6. Add item to sprint\n"
                 << "7. Remove item\n"
                 << "8. View report\n"
                 << "9. Exit\n"
                 << "Select option: ";

            string choice;

            if (!getline(cin, choice)) break;

            try {
                int id;

                if (choice == "1") {
                    string title, description, priority;
                    int points;

                    cout << "Title: ";
                    getline(cin, title);

                    cout << "Description: ";
                    getline(cin, description);

                    cout << "Priority: ";
                    getline(cin, priority);

                    cout << "Story points: ";

                    string pointsInput;
                    getline(cin, pointsInput);

                    size_t position = 0;
                    points = stoi(pointsInput, &position);

                    if (position != pointsInput.size()) {
                        throw invalid_argument("Invalid story points.");
                    }

                    displayItem(backlog.addItem(
                        title, description,
                        parsePriority(priority), points
                    ));
                }
                else if (choice == "2") {
                    for (const auto& item : backlog.listItems()) {
                        displayItem(item);
                    }
                }
                else if (choice == "3") {
                    string value;
                    cout << "Item ID: ";
                    cin >> id;
                    cin.ignore(numeric_limits<streamsize>::max(), '\n');

                    cout << "New status: ";
                    getline(cin, value);

                    backlog.updateStatus(id, parseStatus(value));
                }
                else if (choice == "4") {
                    string value;
                    cout << "Item ID: ";
                    cin >> id;
                    cin.ignore(numeric_limits<streamsize>::max(), '\n');

                    cout << "New priority: ";
                    getline(cin, value);

                    backlog.updatePriority(id, parsePriority(value));
                }
                else if (choice == "5") {
                    cout << "Item ID: ";
                    cin >> id;
                    cin.ignore(numeric_limits<streamsize>::max(), '\n');

                    string assignee;
                    cout << "Assignee: ";
                    getline(cin, assignee);

                    backlog.assignItem(id, assignee);
                }
                else if (choice == "6") {
                    cout << "Item ID: ";
                    cin >> id;
                    cin.ignore(numeric_limits<streamsize>::max(), '\n');

                    string sprint;
                    cout << "Sprint name: ";
                    getline(cin, sprint);

                    backlog.addToSprint(id, sprint);
                }
                else if (choice == "7") {
                    cout << "Item ID: ";
                    cin >> id;
                    cin.ignore(numeric_limits<streamsize>::max(), '\n');

                    backlog.removeItem(id);
                }
                else if (choice == "8") {
                    backlog.report();
                }
                else if (choice == "9") {
                    break;
                }
                else {
                    cout << "Invalid option.\n";
                }

            } catch (const exception& error) {
                cout << "Error: " << error.what() << '\n';
            }
        }

    } catch (const exception& error) {
        cerr << "Fatal error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
