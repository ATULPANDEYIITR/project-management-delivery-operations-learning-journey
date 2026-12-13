import java.util.List;
import java.util.Scanner;

/**
 * Scrum Events Learning Toolkit
 *
 * Java 17 implementation.
 *
 * Features:
 * - Scrum event reference guide
 * - Event timeboxes and responsibilities
 * - Interactive knowledge assessment
 * - Input validation and error handling
 */
public class ScrumEvents {

    private static final class ScrumEvent {
        final String name;
        final String purpose;
        final String participants;
        final String timebox;
        final String questions;
        final String outcome;

        ScrumEvent(
                String name,
                String purpose,
                String participants,
                String timebox,
                String questions,
                String outcome) {

            this.name = name;
            this.purpose = purpose;
            this.participants = participants;
            this.timebox = timebox;
            this.questions = questions;
            this.outcome = outcome;
        }
    }

    private static final class Question {
        final String prompt;
        final List<String> options;
        final int answer;
        final String explanation;

        Question(
                String prompt,
                List<String> options,
                int answer,
                String explanation) {

            if (options.size() != 4 || answer < 1 || answer > 4) {
                throw new IllegalArgumentException("Invalid question configuration.");
            }

            this.prompt = prompt;
            this.options = List.copyOf(options);
            this.answer = answer;
            this.explanation = explanation;
        }
    }

    private static final List<ScrumEvent> EVENTS = List.of(
        new ScrumEvent(
            "Sprint",
            "Create a valuable, usable product Increment.",
            "Scrum Team",
            "One month or less",
            "Why is this Sprint valuable? What can be delivered?",
            "Usable Increment meeting the Definition of Done."
        ),
        new ScrumEvent(
            "Sprint Planning",
            "Establish the work and approach for the upcoming Sprint.",
            "Entire Scrum Team",
            "Maximum 8 hours for a one-month Sprint",
            "Why? What? How?",
            "Sprint Goal and Sprint Backlog."
        ),
        new ScrumEvent(
            "Daily Scrum",
            "Inspect progress toward the Sprint Goal and adapt the Sprint Backlog.",
            "Developers",
            "15 minutes",
            "How are we progressing toward the Sprint Goal?",
            "Actionable plan for the next working day."
        ),
        new ScrumEvent(
            "Sprint Review",
            "Inspect the Sprint outcome and determine future adaptations.",
            "Scrum Team and key stakeholders",
            "Maximum 4 hours for a one-month Sprint",
            "What was accomplished? What changed? What next?",
            "Adapted Product Backlog and future direction."
        ),
        new ScrumEvent(
            "Sprint Retrospective",
            "Plan ways to increase quality and effectiveness.",
            "Scrum Team",
            "Maximum 3 hours for a one-month Sprint",
            "What went well? What problems occurred? How can we improve?",
            "Improvement actions for the next Sprint."
        )
    );

    private static final List<Question> QUESTIONS = List.of(
        new Question(
            "Which event establishes the Sprint Goal?",
            List.of("Daily Scrum", "Sprint Planning", "Sprint Review", "Retrospective"),
            2,
            "Sprint Planning establishes the Sprint Goal."
        ),
        new Question(
            "What is the Daily Scrum timebox?",
            List.of("15 minutes", "30 minutes", "1 hour", "2 hours"),
            1,
            "The Daily Scrum is a 15-minute event."
        ),
        new Question(
            "Who participates in the Daily Scrum?",
            List.of("Product Owner only", "Scrum Master only", "Developers", "Stakeholders"),
            3,
            "The Daily Scrum is an event for Developers."
        ),
        new Question(
            "Which event includes key stakeholders?",
            List.of("Sprint Planning", "Daily Scrum", "Sprint Review", "Retrospective"),
            3,
            "The Sprint Review includes key stakeholders."
        ),
        new Question(
            "Which event improves team effectiveness?",
            List.of("Sprint", "Retrospective", "Sprint Review", "Daily Scrum"),
            2,
            "The Retrospective focuses on quality and effectiveness."
        ),
        new Question(
            "What is the maximum Sprint duration?",
            List.of("One week", "Two weeks", "One month", "Three months"),
            3,
            "A Sprint is one month or less."
        ),
        new Question(
            "Which is an ongoing activity rather than a formal event?",
            List.of("Sprint Review", "Product Backlog Refinement", "Daily Scrum", "Planning"),
            2,
            "Product Backlog Refinement is an ongoing activity."
        )
    );

    private final Scanner scanner;

    public ScrumEvents() {
        scanner = new Scanner(System.in);
    }

    private void displayEvents() {
        System.out.println("\n" + "=".repeat(75));
        System.out.println("SCRUM EVENTS REFERENCE GUIDE");
        System.out.println("=".repeat(75));

        for (int i = 0; i < EVENTS.size(); i++) {
            ScrumEvent event = EVENTS.get(i);

            System.out.println("\n" + (i + 1) + ". " + event.name);
            System.out.println("Purpose      : " + event.purpose);
            System.out.println("Participants : " + event.participants);
            System.out.println("Timebox      : " + event.timebox);
            System.out.println("Key Questions: " + event.questions);
            System.out.println("Outcome      : " + event.outcome);
        }

        System.out.println("\nProduct Backlog Refinement is an ongoing activity,");
        System.out.println("not one of the five formal Scrum events.");
    }

    private void displaySummary() {
        System.out.println("\nSCRUM EVENT SUMMARY");

        for (int i = 0; i < EVENTS.size(); i++) {
            ScrumEvent event = EVENTS.get(i);
            System.out.printf("%d. %s: %s%n",
                    i + 1, event.name, event.purpose);
        }
    }

    private int readChoice(int minimum, int maximum) {
        while (true) {
            System.out.printf("Enter your answer (%d-%d): ", minimum, maximum);

            if (!scanner.hasNextLine()) {
                throw new IllegalStateException("Input stream closed.");
            }

            String input = scanner.nextLine().trim();

            if (!input.matches("[0-9]+")) {
                System.out.println("Invalid input. Enter a numeric value.");
                continue;
            }

            try {
                int value = Integer.parseInt(input);

                if (value < minimum || value > maximum) {
                    System.out.println("Selection outside the allowed range.");
                    continue;
                }

                return value;

            } catch (NumberFormatException exception) {
                System.out.println("Number is outside the supported range.");
            }
        }
    }

    private void runQuiz() {
        int score = 0;

        System.out.println("\n" + "=".repeat(75));
        System.out.println("SCRUM KNOWLEDGE QUIZ");
        System.out.println("=".repeat(75));

        for (int i = 0; i < QUESTIONS.size(); i++) {
            Question question = QUESTIONS.get(i);

            System.out.printf("%nQuestion %d/%d: %s%n",
                    i + 1, QUESTIONS.size(), question.prompt);

            for (int j = 0; j < question.options.size(); j++) {
                System.out.printf("%d. %s%n",
                        j + 1, question.options.get(j));
            }

            int selected = readChoice(1, 4);

            if (selected == question.answer) {
                score++;
                System.out.println("Correct!");
            } else {
                System.out.println(
                    "Incorrect. Correct answer: "
                    + question.options.get(question.answer - 1)
                );
            }

            System.out.println("Explanation: " + question.explanation);
        }

        double percentage = score * 100.0 / QUESTIONS.size();

        System.out.println("\nQUIZ RESULTS");
        System.out.printf("Correct answers: %d/%d%n", score, QUESTIONS.size());
        System.out.printf("Incorrect: %d%n", QUESTIONS.size() - score);
        System.out.printf("Percentage: %.2f%%%n", percentage);

        if (percentage >= 80.0) {
            System.out.println("Assessment: Excellent understanding!");
        } else if (percentage >= 60.0) {
            System.out.println("Assessment: Good understanding. Review some concepts.");
        } else {
            System.out.println("Assessment: Review the guide and try again.");
        }
    }

    private void start() {
        System.out.println("\nWELCOME TO THE SCRUM EVENTS LEARNING TOOLKIT");

        while (true) {
            System.out.println("\nMAIN MENU");
            System.out.println("1. View Scrum Events");
            System.out.println("2. Take Scrum Knowledge Quiz");
            System.out.println("3. View Event Summary");
            System.out.println("4. Exit");

            int choice = readChoice(1, 4);

            switch (choice) {
                case 1 -> displayEvents();
                case 2 -> runQuiz();
                case 3 -> displaySummary();
                case 4 -> {
                    System.out.println("Thank you for learning Scrum!");
                    return;
                }
                default -> throw new IllegalStateException("Unexpected selection.");
            }
        }
    }

    public static void main(String[] args) {
        try {
            new ScrumEvents().start();
        } catch (IllegalStateException exception) {
            System.err.println("\nApplication terminated: " + exception.getMessage());
            System.exit(1);
        }
    }
}
