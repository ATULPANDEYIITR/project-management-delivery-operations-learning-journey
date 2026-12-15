import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Scanner;

/**
 * Product Backlog Management System.
 * Java 17 implementation using persistent CSV storage.
 */
public class ProductBacklog {

    enum Priority {
        CRITICAL, HIGH, MEDIUM, LOW
    }

    enum Status {
        NEW, REFINED, READY, IN_PROGRESS, DONE
    }

    static class BacklogItem {
        final int id;
        String title;
        String description;
        Priority priority;
        Status status;
        int storyPoints;
        String assignee;
        String sprint;

        BacklogItem(
                int id,
                String title,
                String description,
                Priority priority,
                Status status,
                int storyPoints,
                String assignee,
                String sprint) {

            this.id = id;
            this.title = title;
            this.description = description;
            this.priority = priority;
            this.status = status;
            this.storyPoints = storyPoints;
            this.assignee = assignee;
            this.sprint = sprint;
        }

        void display() {
            System.out.println("\nID: " + id);
            System.out.println("Title: " + title);
            System.out.println("Description: " + description);
            System.out.println("Priority: " + priority);
            System.out.println("Status: " + status);
            System.out.println("Story Points: " + storyPoints);
            System.out.println("Assignee: " +
                    (assignee == null ? "Unassigned" : assignee));
            System.out.println("Sprint: " +
                    (sprint == null ? "Unplanned" : sprint));
        }

        String toCsv() {
            return id + "," + title + "," + description + "," +
                    priority + "," + status + "," + storyPoints + "," +
                    (assignee == null ? "" : assignee) + "," +
                    (sprint == null ? "" : sprint);
        }
    }

    private static final Path STORAGE =
            Path.of("product_backlog.csv");

    private static final Map<Integer, BacklogItem> items =
            new LinkedHashMap<>();

    private static int nextId = 1;

    private static final Map<Status, List<Status>> TRANSITIONS =
            Map.of(
                    Status.NEW, List.of(Status.REFINED),
                    Status.REFINED, List.of(Status.READY, Status.NEW),
                    Status.READY, List.of(Status.IN_PROGRESS, Status.NEW),
                    Status.IN_PROGRESS, List.of(Status.DONE, Status.READY),
                    Status.DONE, List.of()
            );

    private static String validateText(
            String value, String field, int maximum) {

        if (value == null) {
            throw new IllegalArgumentException(field + " is required.");
        }

        value = value.strip();

        if (value.isEmpty() || value.length() > maximum) {
            throw new IllegalArgumentException(
                    field + " must contain 1 to " + maximum + " characters."
            );
        }

        if (value.matches(".*[\\p{Cntrl}&&[^\\n\\t]].*")) {
            throw new IllegalArgumentException(
                    field + " contains invalid control characters."
            );
        }

        if (value.contains(",") || value.contains("\r")) {
            throw new IllegalArgumentException(
                    field + " cannot contain commas or carriage returns."
            );
        }

        return value;
    }

    private static void load() throws IOException {
        if (!Files.exists(STORAGE)) {
            return;
        }

        Map<Integer, BacklogItem> loaded = new LinkedHashMap<>();
        int maximumId = 0;

        for (String line : Files.readAllLines(
                STORAGE, StandardCharsets.UTF_8)) {

            if (line.isBlank()) {
                continue;
            }

            String[] fields = line.split(",", -1);

            if (fields.length != 8) {
                throw new IOException("Corrupted backlog record.");
            }

            try {
                int id = Integer.parseInt(fields[0]);
                int points = Integer.parseInt(fields[5]);

                if (id <= 0 || points < 0 || points > 1000 ||
                        loaded.containsKey(id)) {
                    throw new IllegalArgumentException(
                            "Invalid record identifiers or points."
                    );
                }

                BacklogItem item = new BacklogItem(
                        id,
                        validateText(fields[1], "Title", 150),
                        validateText(fields[2], "Description", 2000),
                        Priority.valueOf(fields[3]),
                        Status.valueOf(fields[4]),
                        points,
                        fields[6].isEmpty()
                                ? null : validateText(fields[6], "Assignee", 100),
                        fields[7].isEmpty()
                                ? null : validateText(fields[7], "Sprint", 100)
                );

                loaded.put(id, item);
                maximumId = Math.max(maximumId, id);

            } catch (IllegalArgumentException error) {
                throw new IOException(
                        "Invalid backlog record: " + error.getMessage(),
                        error
                );
            }
        }

        items.putAll(loaded);
        nextId = maximumId + 1;
    }

    private static void save() throws IOException {
        Path temporary = STORAGE.resolveSibling(
                STORAGE.getFileName() + ".tmp"
        );

        List<String> lines = new ArrayList<>();

        for (BacklogItem item : items.values()) {
            lines.add(item.toCsv());
        }

        try {
            Files.write(
                    temporary,
                    lines,
                    StandardCharsets.UTF_8
            );

            try {
                Files.move(
                        temporary,
                        STORAGE,
                        StandardCopyOption.REPLACE_EXISTING,
                        StandardCopyOption.ATOMIC_MOVE
                );
            } catch (IOException atomicFailure) {
                Files.move(
                        temporary,
                        STORAGE,
                        StandardCopyOption.REPLACE_EXISTING
                );
            }

        } finally {
            Files.deleteIfExists(temporary);
        }
    }

    private static BacklogItem getItem(int id) {
        if (id <= 0 || !items.containsKey(id)) {
            throw new IllegalArgumentException(
                    "Backlog item not found."
            );
        }

        return items.get(id);
    }

    private static BacklogItem addItem(
            String title,
            String description,
            String priority,
            int points) throws IOException {

        title = validateText(title, "Title", 150);
        description = validateText(description, "Description", 2000);

        Priority parsedPriority = Priority.valueOf(
                priority.strip().toUpperCase()
        );

        if (points < 0 || points > 1000) {
            throw new IllegalArgumentException(
                    "Story points must be between 0 and 1000."
            );
        }

        BacklogItem item = new BacklogItem(
                nextId,
                title,
                description,
                parsedPriority,
                Status.NEW,
                points,
                null,
                null
        );

        items.put(nextId, item);
        nextId++;

        try {
            save();
        } catch (IOException error) {
            items.remove(item.id);
            nextId--;
            throw error;
        }

        return item;
    }

    private static void updateStatus(
            int id, String status) throws IOException {

        BacklogItem item = getItem(id);
        Status newStatus = Status.valueOf(
                status.strip().toUpperCase()
        );

        if (newStatus != item.status &&
                !TRANSITIONS.get(item.status).contains(newStatus)) {
            throw new IllegalArgumentException(
                    "Invalid status transition."
            );
        }

        Status previous = item.status;
        item.status = newStatus;

        try {
            save();
        } catch (IOException error) {
            item.status = previous;
            throw error;
        }
    }

    private static void updatePriority(
            int id, String priority) throws IOException {

        BacklogItem item = getItem(id);

        Priority previous = item.priority;
        item.priority = Priority.valueOf(
                priority.strip().toUpperCase()
        );

        try {
            save();
        } catch (IOException error) {
            item.priority = previous;
            throw error;
        }
    }

    private static void assignItem(
            int id, String assignee) throws IOException {

        BacklogItem item = getItem(id);
        String value = validateText(assignee, "Assignee", 100);

        String previous = item.assignee;
        item.assignee = value;

        try {
            save();
        } catch (IOException error) {
            item.assignee = previous;
            throw error;
        }
    }

    private static void addToSprint(
            int id, String sprint) throws IOException {

        BacklogItem item = getItem(id);

        if (item.status != Status.READY &&
                item.status != Status.IN_PROGRESS) {
            throw new IllegalArgumentException(
                    "Only ready or in-progress items can enter a sprint."
            );
        }

        String value = validateText(sprint, "Sprint", 100);
        String previous = item.sprint;

        item.sprint = value;

        try {
            save();
        } catch (IOException error) {
            item.sprint = previous;
            throw error;
        }
    }

    private static void removeItem(int id) throws IOException {
        BacklogItem removed = getItem(id);
        items.remove(id);

        try {
            save();
        } catch (IOException error) {
            items.put(id, removed);
            throw error;
        }
    }

    private static void listItems() {
        List<BacklogItem> result = new ArrayList<>(items.values());

        result.sort(
                Comparator
                        .comparingInt(
                                item -> item.priority.ordinal()
                        )
                        .thenComparingInt(item -> item.id)
        );

        result.forEach(BacklogItem::display);
    }

    private static void report() {
        int totalPoints = 0;
        int completedPoints = 0;
        int completedItems = 0;

        for (BacklogItem item : items.values()) {
            totalPoints += item.storyPoints;

            if (item.status == Status.DONE) {
                completedPoints += item.storyPoints;
                completedItems++;
            }
        }

        System.out.println("\n===== BACKLOG REPORT =====");
        System.out.println("Total items: " + items.size());
        System.out.println("Completed items: " + completedItems);
        System.out.println("Total story points: " + totalPoints);
        System.out.println("Completed story points: " + completedPoints);
        System.out.println(
                "Remaining story points: " +
                        (totalPoints - completedPoints)
        );
    }

    private static int readId(Scanner scanner) {
        System.out.print("Item ID: ");
        return Integer.parseInt(scanner.nextLine().strip());
    }

    public static void main(String[] args) {
        try {
            load();

            try (Scanner scanner = new Scanner(System.in)) {
                while (true) {
                    System.out.println("""

                            ===== PRODUCT BACKLOG MANAGEMENT =====
                            1. Add backlog item
                            2. List backlog
                            3. Update status
                            4. Update priority
                            5. Assign item
                            6. Add item to sprint
                            7. Remove item
                            8. View report
                            9. Exit
                            """);

                    System.out.print("Select option: ");

                    if (!scanner.hasNextLine()) {
                        break;
                    }

                    String choice = scanner.nextLine().strip();

                    try {
                        switch (choice) {
                            case "1" -> {
                                System.out.print("Title: ");
                                String title = scanner.nextLine();

                                System.out.print("Description: ");
                                String description = scanner.nextLine();

                                System.out.print("Priority: ");
                                String priority = scanner.nextLine();

                                System.out.print("Story points: ");
                                int points = Integer.parseInt(
                                        scanner.nextLine().strip()
                                );

                                addItem(
                                        title,
                                        description,
                                        priority,
                                        points
                                ).display();
                            }

                            case "2" -> listItems();

                            case "3" -> {
                                int id = readId(scanner);
                                System.out.print("New status: ");
                                updateStatus(id, scanner.nextLine());
                            }

                            case "4" -> {
                                int id = readId(scanner);
                                System.out.print("New priority: ");
                                updatePriority(id, scanner.nextLine());
                            }

                            case "5" -> {
                                int id = readId(scanner);
                                System.out.print("Assignee: ");
                                assignItem(id, scanner.nextLine());
                            }

                            case "6" -> {
                                int id = readId(scanner);
                                System.out.print("Sprint name: ");
                                addToSprint(id, scanner.nextLine());
                            }

                            case "7" -> removeItem(readId(scanner));

                            case "8" -> report();

                            case "9" -> {
                                System.out.println("Exiting backlog manager.");
                                return;
                            }

                            default -> System.out.println(
                                    "Invalid menu option."
                            );
                        }

                    } catch (IllegalArgumentException |
                             IOException error) {
                        System.out.println("Error: " + error.getMessage());
                    }
                }
            }

        } catch (IOException error) {
            System.err.println(
                    "Unable to initialize backlog: " + error.getMessage()
            );
            System.exit(1);
        }
    }
}
