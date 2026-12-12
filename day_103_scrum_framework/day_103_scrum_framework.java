import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Scanner;

/*
 * SCRUM FRAMEWORK: INTRODUCTION TO SCRUM
 *
 * Java 17 implementation of a searchable Scrum knowledge catalog.
 */

public class ScrumIntroduction {

    record ScrumConcept(
        String category,
        String name,
        String description,
        String details
    ) {}

    private static final List<ScrumConcept> CONCEPTS = List.of(
        new ScrumConcept(
            "Foundation",
            "Scrum Framework",
            "Scrum is a lightweight framework for generating value through adaptive solutions to complex problems.",
            "Scrum uses an iterative and incremental approach based on empiricism and lean thinking."
        ),
        new ScrumConcept(
            "Foundation",
            "Empiricism",
            "Knowledge comes from experience and decisions are based on observations.",
            "Empiricism is supported by transparency, inspection, and adaptation."
        ),
        new ScrumConcept(
            "Foundation",
            "Transparency",
            "The process and work must be visible to those performing the work and those receiving it.",
            "Common standards and shared understanding support transparency."
        ),
        new ScrumConcept(
            "Foundation",
            "Inspection",
            "Scrum artifacts and progress toward agreed goals must be inspected frequently.",
            "Inspection helps identify undesirable deviations."
        ),
        new ScrumConcept(
            "Foundation",
            "Adaptation",
            "Processes and work must be adjusted when inspection identifies unacceptable deviations.",
            "Adaptation should happen as quickly as possible."
        ),
        new ScrumConcept(
            "Accountabilities",
            "Product Owner",
            "The Product Owner is accountable for maximizing the value of the product.",
            "Responsibilities include developing and communicating the Product Goal, managing Product Backlog items, and ordering the Product Backlog."
        ),
        new ScrumConcept(
            "Accountabilities",
            "Scrum Master",
            "The Scrum Master is accountable for establishing Scrum as defined in the Scrum Guide.",
            "The Scrum Master supports Scrum Team effectiveness, coaching, impediment removal, and organizational adoption of Scrum."
        ),
        new ScrumConcept(
            "Accountabilities",
            "Developers",
            "Developers are the people in the Scrum Team committed to creating any aspect of a usable Increment each Sprint.",
            "They create the Sprint Backlog, establish quality through the Definition of Done, and adapt their plan toward the Sprint Goal."
        ),
        new ScrumConcept(
            "Accountabilities",
            "Scrum Team",
            "The Scrum Team consists of one Scrum Master, one Product Owner, and Developers.",
            "It is cross-functional and self-managing, with no internal sub-teams or hierarchies."
        ),
        new ScrumConcept(
            "Events",
            "Sprint",
            "A Sprint is a fixed-length event of one month or less that contains all other Scrum events.",
            "A new Sprint starts immediately after the previous Sprint concludes."
        ),
        new ScrumConcept(
            "Events",
            "Sprint Planning",
            "Sprint Planning initiates the Sprint by defining why the Sprint is valuable, what can be done, and how the work will be accomplished.",
            "The entire Scrum Team collaborates to establish the Sprint Goal and Sprint Backlog."
        ),
        new ScrumConcept(
            "Events",
            "Daily Scrum",
            "A 15-minute event for Developers to inspect progress toward the Sprint Goal and adapt the Sprint Backlog.",
            "It is held every working day of the Sprint. Developers choose its structure and techniques."
        ),
        new ScrumConcept(
            "Events",
            "Sprint Review",
            "The Scrum Team and stakeholders inspect the Sprint outcome and determine future adaptations.",
            "It is a working session, not merely a presentation."
        ),
        new ScrumConcept(
            "Events",
            "Sprint Retrospective",
            "The Scrum Team inspects how the last Sprint went regarding individuals, interactions, processes, tools, and the Definition of Done.",
            "The team identifies improvements to increase quality and effectiveness."
        ),
        new ScrumConcept(
            "Artifacts",
            "Product Backlog",
            "An emergent, ordered list of what is needed to improve the product.",
            "Its commitment is the Product Goal."
        ),
        new ScrumConcept(
            "Artifacts",
            "Sprint Backlog",
            "The Sprint Goal, selected Product Backlog items, and an actionable plan for delivering the Increment.",
            "It is created by and for the Developers. Its commitment is the Sprint Goal."
        ),
        new ScrumConcept(
            "Artifacts",
            "Increment",
            "A concrete stepping stone toward the Product Goal.",
            "An Increment must be usable and meet the Definition of Done. Multiple Increments may be created during a Sprint."
        ),
        new ScrumConcept(
            "Commitments",
            "Product Goal",
            "Describes a future state of the product that serves as a target for the Scrum Team to plan against.",
            "It is the commitment associated with the Product Backlog."
        ),
        new ScrumConcept(
            "Commitments",
            "Sprint Goal",
            "The single objective for the Sprint.",
            "It is the commitment associated with the Sprint Backlog and provides flexibility in the exact work needed."
        ),
        new ScrumConcept(
            "Commitments",
            "Definition of Done",
            "A formal description of the state of the Increment when it meets the quality measures required for the product.",
            "It is the commitment associated with the Increment."
        ),
        new ScrumConcept(
            "Values",
            "Commitment",
            "Scrum Team members commit to achieving their goals and supporting each other.",
            "One of the five Scrum values."
        ),
        new ScrumConcept(
            "Values",
            "Focus",
            "Everyone focuses on the work of the Sprint and the goals of the Scrum Team.",
            "One of the five Scrum values."
        ),
        new ScrumConcept(
            "Values",
            "Openness",
            "The Scrum Team and stakeholders are open about work and challenges.",
            "One of the five Scrum values."
        ),
        new ScrumConcept(
            "Values",
            "Respect",
            "Scrum Team members respect each other as capable and independent people.",
            "One of the five Scrum values."
        ),
        new ScrumConcept(
            "Values",
            "Courage",
            "Scrum Team members have the courage to do the right thing and work on difficult problems.",
            "One of the five Scrum values."
        )
    );

    private static String validateKeyword(String keyword) {
        if (keyword == null) {
            throw new IllegalArgumentException(
                "Search keyword cannot be null."
            );
        }

        String normalized = keyword.strip();

        if (normalized.length() > 100) {
            throw new IllegalArgumentException(
                "Search keyword cannot exceed 100 characters."
            );
        }

        return normalized;
    }

    private static List<ScrumConcept> searchConcepts(String keyword) {
        String term = keyword.toLowerCase(Locale.ROOT);

        if (term.isEmpty()) {
            return CONCEPTS;
        }

        List<ScrumConcept> results = new ArrayList<>();

        for (ScrumConcept concept : CONCEPTS) {
            String searchable = (
                concept.category() + " " +
                concept.name() + " " +
                concept.description() + " " +
                concept.details()
            ).toLowerCase(Locale.ROOT);

            if (searchable.contains(term)) {
                results.add(concept);
            }
        }

        return results;
    }

    private static void displayConcept(ScrumConcept concept) {
        System.out.println(
            "\n[" + concept.category() + "] " + concept.name()
        );

        System.out.println(
            "Description : " + concept.description()
        );

        System.out.println(
            "Details     : " + concept.details()
        );
    }

    private static void displaySummary() {
        Map<String, Integer> categories = new LinkedHashMap<>();

        for (ScrumConcept concept : CONCEPTS) {
            categories.merge(concept.category(), 1, Integer::sum);
        }

        System.out.println("\n" + "=".repeat(60));
        System.out.println("             INTRODUCTION TO SCRUM");
        System.out.println("=".repeat(60));

        System.out.println("Total concepts: " + CONCEPTS.size());

        categories.forEach((category, count) ->
            System.out.printf(
                "%-20s %3d concepts%n",
                category,
                count
            )
        );

        System.out.println("=".repeat(60));
    }

    private static boolean performSearch(String keyword) {
        String normalized = validateKeyword(keyword);
        List<ScrumConcept> results = searchConcepts(normalized);

        System.out.println("\nSearch results: " + results.size());

        if (results.isEmpty()) {
            System.out.println("No matching Scrum concepts found.");
            return false;
        }

        results.forEach(ScrumIntroduction::displayConcept);

        return true;
    }

    private static void interactiveMode() {
        displaySummary();

        System.out.println("\nEnter a keyword to search.");
        System.out.println("Enter 'all' to display everything.");
        System.out.println("Enter 'exit' to quit.");

        try (Scanner scanner = new Scanner(System.in)) {
            while (true) {
                System.out.print("\nSearch: ");

                if (!scanner.hasNextLine()) {
                    System.out.println("\nProgram terminated.");
                    break;
                }

                try {
                    String keyword = validateKeyword(scanner.nextLine());

                    if (keyword.equalsIgnoreCase("exit")) {
                        System.out.println("Goodbye!");
                        break;
                    }

                    if (keyword.equalsIgnoreCase("all")) {
                        keyword = "";
                    }

                    performSearch(keyword);

                } catch (IllegalArgumentException error) {
                    System.err.println("Error: " + error.getMessage());
                }
            }
        }
    }

    public static void main(String[] args) {
        try {
            if (args.length == 0) {
                interactiveMode();
                return;
            }

            if (args.length != 2 || !args[0].equals("--search")) {
                System.err.println(
                    "Usage: java ScrumIntroduction [--search keyword]"
                );
                System.exit(2);
            }

            boolean found = performSearch(args[1]);

            if (!found) {
                System.exit(1);
            }

        } catch (IllegalArgumentException error) {
            System.err.println("Error: " + error.getMessage());
            System.exit(2);
        }
    }
}
