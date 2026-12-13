import java.util.List;
import java.util.Map;
import java.util.Scanner;

/**
 * Understanding Scrum Roles
 *
 * Scrum accountability reference and knowledge assessment.
 * Java 17 compatible.
 *
 * Execution:
 * javac ScrumRoles.java
 * java ScrumRoles all
 */
public class ScrumRoles {

    record Accountability(
        String name,
        String purpose,
        List<String> responsibilities,
        List<String> decisions,
        List<String> boundaries
    ) {}

    record Question(
        String question,
        List<String> options,
        String answer,
        String explanation
    ) {}

    private static final Map<String, Accountability> ACCOUNTABILITIES =
        Map.of(
            "product_owner",
            new Accountability(
                "Product Owner",
                "Maximize the value of the product resulting from the Scrum Team's work.",
                List.of(
                    "Develop and communicate the Product Goal.",
                    "Create and clearly communicate Product Backlog items.",
                    "Order Product Backlog items.",
                    "Ensure the Product Backlog is transparent and understood.",
                    "Represent product value and stakeholder needs."
                ),
                List.of(
                    "Product Goal",
                    "Product Backlog ordering",
                    "Product priorities"
                ),
                List.of(
                    "Does not independently assign tasks to Developers.",
                    "Does not dictate how Developers implement the work.",
                    "Remains accountable for Product Backlog management."
                )
            ),

            "scrum_master",
            new Accountability(
                "Scrum Master",
                "Establish Scrum as defined in the Scrum Guide and improve Scrum Team effectiveness.",
                List.of(
                    "Coach team members in self-management and cross-functionality.",
                    "Help establish effective Scrum practices.",
                    "Remove or facilitate the removal of impediments.",
                    "Ensure Scrum events are productive and effective.",
                    "Support the Product Owner in Product Backlog management.",
                    "Help the organization adopt Scrum."
                ),
                List.of(
                    "Facilitation approaches",
                    "Coaching interventions",
                    "Impediment removal strategies",
                    "Ways to improve Scrum effectiveness"
                ),
                List.of(
                    "Is not the team's traditional project manager.",
                    "Does not assign tasks to Developers.",
                    "Does not own the Product Backlog.",
                    "Does not replace Product Owner accountability."
                )
            ),

            "developers",
            new Accountability(
                "Developers",
                "Create a usable Increment every Sprint.",
                List.of(
                    "Create a plan for the Sprint through the Sprint Backlog.",
                    "Ensure quality by adhering to the Definition of Done.",
                    "Adapt their plan every day toward the Sprint Goal.",
                    "Hold each other accountable as professionals.",
                    "Create an Increment that meets the Definition of Done.",
                    "Collaborate with the Product Owner when necessary."
                ),
                List.of(
                    "How to accomplish the Sprint work",
                    "Technical implementation",
                    "Sprint Backlog adjustments",
                    "Work distribution within Developers"
                ),
                List.of(
                    "Do not operate under a traditional task-assignment hierarchy.",
                    "Do not compromise the Definition of Done.",
                    "Do not allow changes to reduce Sprint Goal quality.",
                    "Remain accountable for creating a usable Increment."
                )
            )
        );

    private static final Map<String, String> ALIASES = Map.ofEntries(
        Map.entry("po", "product_owner"),
        Map.entry("product owner", "product_owner"),
        Map.entry("product_owner", "product_owner"),
        Map.entry("sm", "scrum_master"),
        Map.entry("scrum master", "scrum_master"),
        Map.entry("scrum_master", "scrum_master"),
        Map.entry("developer", "developers"),
        Map.entry("developers", "developers"),
        Map.entry("dev", "developers"),
        Map.entry("devs", "developers")
    );

    private static final List<Question> QUIZ = List.of(
        new Question(
            "Who is accountable for maximizing product value?",
            List.of("A. Scrum Master", "B. Product Owner", "C. Developers"),
            "B",
            "The Product Owner is accountable for maximizing product value."
        ),
        new Question(
            "Who establishes Scrum as defined in the Scrum Guide?",
            List.of("A. Scrum Master", "B. Product Owner", "C. Developers"),
            "A",
            "The Scrum Master is accountable for establishing Scrum."
        ),
        new Question(
            "Who creates the Sprint Backlog plan?",
            List.of("A. Product Owner", "B. Scrum Master", "C. Developers"),
            "C",
            "Developers create the Sprint Backlog plan."
        ),
        new Question(
            "Who is accountable for Product Backlog management?",
            List.of("A. Product Owner", "B. Scrum Master", "C. Stakeholders"),
            "A",
            "The Product Owner is accountable for Product Backlog management."
        ),
        new Question(
            "Who adheres to the Definition of Done?",
            List.of("A. Product Owner only", "B. Scrum Master only", "C. Developers"),
            "C",
            "Developers adhere to the Definition of Done."
        )
    );

    private static String normalize(String input) {
        if (input == null || input.isBlank()) {
            throw new IllegalArgumentException(
                "A Scrum accountability must be supplied."
            );
        }

        return input.trim()
            .toLowerCase()
            .replace('-', ' ')
            .replaceAll("\\s+", " ");
    }

    private static String resolveRole(String input) {
        String key = ALIASES.get(normalize(input));

        if (key == null) {
            throw new IllegalArgumentException(
                "Invalid role. Choose Product Owner, Scrum Master, or Developers."
            );
        }

        return key;
    }

    private static void printSection(String heading, List<String> items) {
        System.out.println("\n" + heading + ":");

        for (String item : items) {
            System.out.println("  - " + item);
        }
    }

    private static void displayRole(Accountability accountability) {
        System.out.println("\n" + "=".repeat(65));
        System.out.println("ACCOUNTABILITY: " + accountability.name());
        System.out.println("=".repeat(65));

        System.out.println("\nPurpose:\n" + accountability.purpose());

        printSection("Responsibilities", accountability.responsibilities());
        printSection(
            "Key Decisions and Areas of Ownership",
            accountability.decisions()
        );
        printSection(
            "Boundaries and Misconceptions",
            accountability.boundaries()
        );
    }

    private static void displayAll() {
        for (Accountability accountability : ACCOUNTABILITIES.values()) {
            displayRole(accountability);
        }
    }

    private static void compareRoles() {
        String[] headers = {
            "Area",
            "Product Owner",
            "Scrum Master",
            "Developers"
        };

        String[][] rows = {
            {"Primary focus", "Product value", "Scrum effectiveness", "Usable Increment"},
            {"Main accountability", "Product Backlog", "Scrum framework", "Sprint work"},
            {"Product Goal", "Develops and communicates", "Coaches and supports", "Works toward it"},
            {"Sprint Backlog", "Collaborates", "Facilitates when needed", "Creates and adapts"},
            {"Definition of Done", "Understands", "Supports adherence", "Adheres"}
        };

        int[] widths = {22, 22, 22, 22};

        System.out.println("\nSCRUM ACCOUNTABILITY COMPARISON");
        System.out.println("=".repeat(95));

        for (int i = 0; i < headers.length; i++) {
            System.out.printf("%-" + widths[i] + "s", headers[i]);
            if (i < headers.length - 1) {
                System.out.print(" | ");
            }
        }

        System.out.println();
        System.out.println("-".repeat(95));

        for (String[] row : rows) {
            for (int i = 0; i < row.length; i++) {
                System.out.printf("%-" + widths[i] + "s", row[i]);
                if (i < row.length - 1) {
                    System.out.print(" | ");
                }
            }
            System.out.println();
        }
    }

    private static String readAnswer(Scanner scanner) {
        while (true) {
            System.out.print("Your answer (A/B/C): ");

            if (!scanner.hasNextLine()) {
                throw new IllegalStateException("Input stream closed.");
            }

            String answer = scanner.nextLine().trim().toUpperCase();

            if (answer.matches("[ABC]")) {
                return answer;
            }

            System.out.println("Invalid answer. Enter A, B, or C.");
        }
    }

    private static void runQuiz(Scanner scanner) {
        int score = 0;

        System.out.println("\nSCRUM ROLES KNOWLEDGE QUIZ");
        System.out.println("=".repeat(50));

        for (int i = 0; i < QUIZ.size(); i++) {
            Question question = QUIZ.get(i);

            System.out.println(
                "\nQuestion " + (i + 1) + ": " + question.question()
            );

            for (String option : question.options()) {
                System.out.println("  " + option);
            }

            String answer = readAnswer(scanner);

            if (answer.equals(question.answer())) {
                score++;
                System.out.println("Correct!");
            } else {
                System.out.println(
                    "Incorrect. Correct answer: " + question.answer()
                );
            }

            System.out.println(question.explanation());
        }

        double percentage = score * 100.0 / QUIZ.size();

        System.out.println("\nQUIZ RESULTS");
        System.out.println("=".repeat(50));
        System.out.println("Correct answers: " + score + "/" + QUIZ.size());
        System.out.printf("Score: %.1f%%%n", percentage);

        if (percentage == 100.0) {
            System.out.println("Excellent understanding of Scrum accountabilities!");
        } else if (percentage >= 60.0) {
            System.out.println("Good progress. Review the missed questions.");
        } else {
            System.out.println("Review Scrum accountabilities and try again.");
        }
    }

    public static void main(String[] args) {
        if (args.length > 1) {
            System.err.println(
                "Usage: java ScrumRoles [all|compare|quiz|role]"
            );
            System.exit(2);
        }

        String command = args.length == 0 ? "all" : args[0];

        try (Scanner scanner = new Scanner(System.in)) {
            String normalized = normalize(command);

            switch (normalized) {
                case "all" -> displayAll();
                case "compare" -> compareRoles();
                case "quiz" -> runQuiz(scanner);
                default -> {
                    String key = resolveRole(command);
                    displayRole(ACCOUNTABILITIES.get(key));
                }
            }
        } catch (IllegalArgumentException error) {
            System.err.println("Error: " + error.getMessage());
            System.exit(2);
        } catch (IllegalStateException error) {
            System.err.println("Error: " + error.getMessage());
            System.exit(1);
        }
    }
}
