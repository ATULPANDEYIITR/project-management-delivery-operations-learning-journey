#!/usr/bin/env python3
"""
Scrum Events Learning Toolkit
Python 3 implementation.

Provides:
1. Scrum event reference guide.
2. Event objectives, participants, and timeboxes.
3. Interactive knowledge assessment.
4. Input validation and error handling.
"""

from dataclasses import dataclass
from typing import List, Tuple


@dataclass(frozen=True)
class ScrumEvent:
    name: str
    purpose: str
    participants: str
    timebox: str
    key_questions: str
    outcome: str


EVENTS: Tuple[ScrumEvent, ...] = (
    ScrumEvent(
        "Sprint",
        "Create a valuable, usable product increment.",
        "Scrum Team",
        "One month or less",
        "Why is this Sprint valuable? What can be delivered?",
        "A usable Increment meeting the Definition of Done."
    ),
    ScrumEvent(
        "Sprint Planning",
        "Establish the work and approach for the upcoming Sprint.",
        "Entire Scrum Team",
        "Maximum 8 hours for a one-month Sprint",
        "Why is this Sprint valuable? What can be done? How will the work be done?",
        "Sprint Goal and Sprint Backlog."
    ),
    ScrumEvent(
        "Daily Scrum",
        "Inspect progress toward the Sprint Goal and adapt the Sprint Backlog.",
        "Developers",
        "15 minutes",
        "How are we progressing toward the Sprint Goal?",
        "An actionable plan for the next working day."
    ),
    ScrumEvent(
        "Sprint Review",
        "Inspect the Sprint outcome and determine future adaptations.",
        "Scrum Team and key stakeholders",
        "Maximum 4 hours for a one-month Sprint",
        "What was accomplished? What has changed? What should happen next?",
        "Adapted Product Backlog and future direction."
    ),
    ScrumEvent(
        "Sprint Retrospective",
        "Plan ways to increase quality and effectiveness.",
        "Scrum Team",
        "Maximum 3 hours for a one-month Sprint",
        "What went well? What problems occurred? How can we improve?",
        "Improvement actions for the next Sprint."
    )
)


@dataclass(frozen=True)
class Question:
    prompt: str
    options: Tuple[str, ...]
    answer: int
    explanation: str


QUESTIONS: Tuple[Question, ...] = (
    Question(
        "Which Scrum event establishes the Sprint Goal?",
        ("Daily Scrum", "Sprint Planning", "Sprint Review", "Retrospective"),
        2,
        "Sprint Planning establishes the Sprint Goal."
    ),
    Question(
        "What is the timebox of the Daily Scrum?",
        ("15 minutes", "30 minutes", "1 hour", "2 hours"),
        1,
        "The Daily Scrum is a 15-minute event."
    ),
    Question(
        "Who participates in the Daily Scrum?",
        ("Product Owner only", "Scrum Master only",
         "Developers", "External stakeholders"),
        3,
        "The Daily Scrum is an event for Developers."
    ),
    Question(
        "Which event involves stakeholders inspecting the product outcome?",
        ("Sprint Planning", "Daily Scrum",
         "Sprint Review", "Sprint Retrospective"),
        3,
        "The Sprint Review involves the Scrum Team and key stakeholders."
    ),
    Question(
        "Which event focuses on improving team effectiveness?",
        ("Sprint", "Sprint Retrospective",
         "Sprint Review", "Daily Scrum"),
        2,
        "The Sprint Retrospective identifies improvements to quality and effectiveness."
    ),
    Question(
        "What is the maximum duration of a Sprint?",
        ("One week", "Two weeks", "One month", "Three months"),
        3,
        "A Sprint is one month or less."
    ),
    Question(
        "Which is an ongoing Scrum activity rather than a formal Scrum event?",
        ("Sprint Review", "Product Backlog Refinement",
         "Daily Scrum", "Sprint Planning"),
        2,
        "Product Backlog Refinement is an ongoing activity."
    )
)


def display_events() -> None:
    """Display the Scrum events reference guide."""
    print("\n" + "=" * 75)
    print("                 SCRUM EVENTS REFERENCE GUIDE")
    print("=" * 75)

    for index, event in enumerate(EVENTS, start=1):
        print(f"\n{index}. {event.name}")
        print(f"   Purpose      : {event.purpose}")
        print(f"   Participants : {event.participants}")
        print(f"   Timebox      : {event.timebox}")
        print(f"   Key Questions: {event.key_questions}")
        print(f"   Outcome      : {event.outcome}")

    print("\nNOTE:")
    print("Product Backlog Refinement is an ongoing activity,")
    print("not one of the five formal Scrum events.")


def run_quiz() -> None:
    """Run an interactive Scrum knowledge assessment."""
    score = 0
    total = len(QUESTIONS)

    print("\n" + "=" * 75)
    print("                    SCRUM KNOWLEDGE QUIZ")
    print("=" * 75)

    for index, question in enumerate(QUESTIONS, start=1):
        print(f"\nQuestion {index}/{total}: {question.prompt}")

        for option_index, option in enumerate(question.options, start=1):
            print(f"  {option_index}. {option}")

        while True:
            try:
                choice = input("Enter your answer (1-4): ").strip()

                if not choice.isdigit():
                    raise ValueError("Enter a numeric option.")

                selected = int(choice)

                if not 1 <= selected <= len(question.options):
                    raise ValueError("Select an option between 1 and 4.")

                break

            except ValueError as error:
                print(f"Invalid input: {error}")

        if selected == question.answer:
            score += 1
            print("Correct!")
        else:
            print(
                f"Incorrect. Correct answer: "
                f"{question.options[question.answer - 1]}"
            )

        print(f"Explanation: {question.explanation}")

    percentage = (score / total) * 100

    print("\n" + "=" * 75)
    print("                     QUIZ RESULTS")
    print("=" * 75)
    print(f"Correct answers : {score}/{total}")
    print(f"Incorrect       : {total - score}/{total}")
    print(f"Percentage      : {percentage:.2f}%")

    if percentage >= 80:
        print("Assessment      : Excellent understanding!")
    elif percentage >= 60:
        print("Assessment      : Good understanding. Review some concepts.")
    else:
        print("Assessment      : Review the Scrum events guide and try again.")


def main() -> None:
    """Application entry point."""
    print("\nWELCOME TO THE SCRUM EVENTS LEARNING TOOLKIT")

    while True:
        print("\nMAIN MENU")
        print("1. View Scrum Events")
        print("2. Take Scrum Knowledge Quiz")
        print("3. View Event Summary")
        print("4. Exit")

        choice = input("Choose an option (1-4): ").strip()

        if choice == "1":
            display_events()

        elif choice == "2":
            run_quiz()

        elif choice == "3":
            print("\nSCRUM EVENT SUMMARY")
            for event in EVENTS:
                print(f"- {event.name}: {event.purpose}")

        elif choice == "4":
            print("Thank you for learning Scrum!")
            break

        else:
            print("Invalid selection. Enter a number between 1 and 4.")


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, EOFError):
        print("\nApplication terminated safely.")
