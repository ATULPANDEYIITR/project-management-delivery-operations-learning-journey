#!/usr/bin/env python3
"""
Understanding Scrum Roles
A command-line reference tool for the three Scrum accountabilities.

Compatible with Python 3.9+
No external dependencies required.
"""

import argparse
import sys
from dataclasses import dataclass
from typing import Dict, List


@dataclass(frozen=True)
class ScrumAccountability:
    name: str
    purpose: str
    responsibilities: List[str]
    key_decisions: List[str]
    boundaries: List[str]


SCRUM_ACCOUNTABILITIES: Dict[str, ScrumAccountability] = {
    "product_owner": ScrumAccountability(
        name="Product Owner",
        purpose="Maximize the value of the product resulting from the Scrum Team's work.",
        responsibilities=[
            "Develop and communicate the Product Goal.",
            "Create and clearly communicate Product Backlog items.",
            "Order Product Backlog items.",
            "Ensure the Product Backlog is transparent and understood.",
            "Represent product value and stakeholder needs.",
        ],
        key_decisions=[
            "Product Goal",
            "Product Backlog ordering",
            "Product priorities",
        ],
        boundaries=[
            "Does not independently assign tasks to Developers.",
            "Does not dictate how Developers implement the work.",
            "Remains accountable for Product Backlog management.",
        ],
    ),
    "scrum_master": ScrumAccountability(
        name="Scrum Master",
        purpose="Establish Scrum as defined in the Scrum Guide and improve Scrum Team effectiveness.",
        responsibilities=[
            "Coach team members in self-management and cross-functionality.",
            "Help establish effective Scrum practices.",
            "Remove or facilitate the removal of impediments.",
            "Ensure Scrum events are productive and effective.",
            "Support the Product Owner in Product Backlog management.",
            "Help the organization adopt Scrum.",
        ],
        key_decisions=[
            "Facilitation approaches",
            "Coaching interventions",
            "Impediment removal strategies",
            "Ways to improve Scrum effectiveness",
        ],
        boundaries=[
            "Is not the team's traditional project manager.",
            "Does not assign tasks to Developers.",
            "Does not own the Product Backlog.",
            "Does not replace the Product Owner's accountability.",
        ],
    ),
    "developers": ScrumAccountability(
        name="Developers",
        purpose="Create a usable Increment every Sprint.",
        responsibilities=[
            "Create a plan for the Sprint through the Sprint Backlog.",
            "Ensure quality by adhering to the Definition of Done.",
            "Adapt their plan every day toward the Sprint Goal.",
            "Hold each other accountable as professionals.",
            "Create an Increment that meets the Definition of Done.",
            "Collaborate with the Product Owner when necessary.",
        ],
        key_decisions=[
            "How to accomplish the Sprint work",
            "Technical implementation",
            "Sprint Backlog adjustments",
            "Work distribution within the Developers",
        ],
        boundaries=[
            "Do not work under a traditional task-assignment hierarchy.",
            "Do not compromise the Definition of Done.",
            "Do not allow changes to reduce Sprint Goal quality.",
            "Remain accountable for creating a usable Increment.",
        ],
    ),
}

ALIASES = {
    "po": "product_owner",
    "product owner": "product_owner",
    "product_owner": "product_owner",
    "sm": "scrum_master",
    "scrum master": "scrum_master",
    "scrum_master": "scrum_master",
    "developer": "developers",
    "developers": "developers",
    "dev": "developers",
    "devs": "developers",
}

QUIZ = [
    {
        "question": "Who is accountable for maximizing product value?",
        "options": [
            "A. Scrum Master",
            "B. Product Owner",
            "C. Developers",
        ],
        "answer": "B",
        "explanation": "The Product Owner is accountable for maximizing product value.",
    },
    {
        "question": "Who is accountable for establishing Scrum as defined in the Scrum Guide?",
        "options": [
            "A. Scrum Master",
            "B. Product Owner",
            "C. Developers",
        ],
        "answer": "A",
        "explanation": "The Scrum Master is accountable for establishing Scrum.",
    },
    {
        "question": "Who creates the Sprint Backlog plan?",
        "options": [
            "A. Product Owner",
            "B. Scrum Master",
            "C. Developers",
        ],
        "answer": "C",
        "explanation": "Developers create the Sprint Backlog plan.",
    },
    {
        "question": "Who is accountable for Product Backlog management?",
        "options": [
            "A. Product Owner",
            "B. Scrum Master",
            "C. Stakeholders",
        ],
        "answer": "A",
        "explanation": "The Product Owner is accountable for Product Backlog management.",
    },
    {
        "question": "Who is responsible for adhering to the Definition of Done?",
        "options": [
            "A. Product Owner only",
            "B. Scrum Master only",
            "C. Developers",
        ],
        "answer": "C",
        "explanation": "Developers adhere to the Definition of Done.",
    },
]


def normalize_role(role: str) -> str:
    """Normalize and validate a role name."""
    normalized = " ".join(role.strip().lower().replace("-", " ").split())
    normalized = ALIASES.get(normalized, ALIASES.get(role.strip().lower()))

    if normalized is None:
        raise ValueError(
            "Invalid role. Choose Product Owner, Scrum Master, or Developers."
        )

    return normalized


def display_role(accountability: ScrumAccountability) -> None:
    """Display detailed accountability information."""
    print(f"\n{'=' * 65}")
    print(f"ACCOUNTABILITY: {accountability.name}")
    print("=" * 65)

    print(f"\nPurpose:\n{accountability.purpose}")

    sections = [
        ("Responsibilities", accountability.responsibilities),
        ("Key Decisions and Areas of Ownership", accountability.key_decisions),
        ("Boundaries and Misconceptions", accountability.boundaries),
    ]

    for heading, items in sections:
        print(f"\n{heading}:")
        for item in items:
            print(f"  - {item}")

    print()


def display_all() -> None:
    """Display all three Scrum accountabilities."""
    for accountability in SCRUM_ACCOUNTABILITIES.values():
        display_role(accountability)


def compare_roles() -> None:
    """Display a comparison of Scrum accountabilities."""
    print("\nSCRUM ACCOUNTABILITY COMPARISON")
    print("=" * 75)

    rows = [
        ("Primary focus", [
            "Product value",
            "Scrum effectiveness",
            "Usable Increment",
        ]),
        ("Main accountability", [
            "Product Backlog",
            "Scrum framework",
            "Sprint work",
        ]),
        ("Product Goal", [
            "Develops and communicates",
            "Coaches and supports",
            "Works toward it",
        ]),
        ("Sprint Backlog", [
            "Collaborates",
            "Facilitates when needed",
            "Creates and adapts",
        ]),
        ("Definition of Done", [
            "Understands",
            "Supports adherence",
            "Adheres",
        ]),
    ]

    headers = ["Area", "Product Owner", "Scrum Master", "Developers"]
    widths = [22, 22, 22, 22]

    print(" | ".join(h.ljust(w) for h, w in zip(headers, widths)))
    print("-" * 95)

    for label, values in rows:
        print(
            " | ".join(
                value.ljust(width)
                for value, width in zip([label] + values, widths)
            )
        )


def run_quiz() -> None:
    """Run a five-question knowledge assessment."""
    score = 0
    total = len(QUIZ)

    print("\nSCRUM ROLES KNOWLEDGE QUIZ")
    print("=" * 50)

    for index, question in enumerate(QUIZ, start=1):
        print(f"\nQuestion {index}: {question['question']}")

        for option in question["options"]:
            print(f"  {option}")

        while True:
            answer = input("Your answer (A/B/C): ").strip().upper()

            if answer in {"A", "B", "C"}:
                break

            print("Invalid answer. Enter A, B, or C.")

        if answer == question["answer"]:
            score += 1
            print("Correct!")
        else:
            print(f"Incorrect. Correct answer: {question['answer']}")

        print(question["explanation"])

    percentage = score / total * 100

    print("\nQUIZ RESULTS")
    print("=" * 50)
    print(f"Correct answers: {score}/{total}")
    print(f"Score: {percentage:.1f}%")

    if percentage == 100:
        print("Excellent understanding of Scrum accountabilities!")
    elif percentage >= 60:
        print("Good progress. Review the missed questions.")
    else:
        print("Review the Scrum accountabilities and try again.")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Learn and compare the three Scrum accountabilities.",
        epilog=(
            "Examples: python scrum_roles.py all | "
            "python scrum_roles.py po | "
            "python scrum_roles.py compare | "
            "python scrum_roles.py quiz"
        ),
    )

    parser.add_argument(
        "command",
        nargs="?",
        default="all",
        help="Role name, all, compare, or quiz.",
    )

    args = parser.parse_args()
    command = args.command.strip().lower()

    try:
        if command == "all":
            display_all()
        elif command == "compare":
            compare_roles()
        elif command == "quiz":
            run_quiz()
        else:
            role_key = normalize_role(args.command)
            display_role(SCRUM_ACCOUNTABILITIES[role_key])

        return 0

    except ValueError as error:
        print(f"Error: {error}", file=sys.stderr)
        return 2
    except (EOFError, KeyboardInterrupt):
        print("\nOperation cancelled.", file=sys.stderr)
        return 130


if __name__ == "__main__":
    sys.exit(main())
