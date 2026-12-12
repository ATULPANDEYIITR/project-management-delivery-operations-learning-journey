#!/usr/bin/env python3
"""
SCRUM FRAMEWORK: INTRODUCTION TO SCRUM

A searchable, interactive introduction to the Scrum framework.
Compatible with Python 3.10+.
"""

import argparse
import sys
from dataclasses import dataclass
from typing import List


@dataclass(frozen=True)
class ScrumConcept:
    category: str
    name: str
    description: str
    details: str


SCRUM_CONCEPTS = [
    ScrumConcept(
        "Foundation",
        "Scrum Framework",
        "Scrum is a lightweight framework for generating value through adaptive solutions to complex problems.",
        "Scrum uses an iterative and incremental approach based on empiricism and lean thinking."
    ),
    ScrumConcept(
        "Foundation",
        "Empiricism",
        "Knowledge comes from experience and decisions are based on observations.",
        "Empiricism is supported by transparency, inspection, and adaptation."
    ),
    ScrumConcept(
        "Foundation",
        "Transparency",
        "The process and work must be visible to those performing the work and those receiving it.",
        "Common standards and shared understanding support transparency."
    ),
    ScrumConcept(
        "Foundation",
        "Inspection",
        "Scrum artifacts and progress toward agreed goals must be inspected frequently.",
        "Inspection helps identify undesirable deviations."
    ),
    ScrumConcept(
        "Foundation",
        "Adaptation",
        "Processes and work must be adjusted when inspection identifies unacceptable deviations.",
        "Adaptation should happen as quickly as possible."
    ),
    ScrumConcept(
        "Accountabilities",
        "Product Owner",
        "The Product Owner is accountable for maximizing the value of the product.",
        "Responsibilities include developing and communicating the Product Goal, managing Product Backlog items, and ordering the Product Backlog."
    ),
    ScrumConcept(
        "Accountabilities",
        "Scrum Master",
        "The Scrum Master is accountable for establishing Scrum as defined in the Scrum Guide.",
        "The Scrum Master supports Scrum Team effectiveness, coaching, impediment removal, and organizational adoption of Scrum."
    ),
    ScrumConcept(
        "Accountabilities",
        "Developers",
        "Developers are the people in the Scrum Team committed to creating any aspect of a usable Increment each Sprint.",
        "They create the Sprint Backlog, establish quality through the Definition of Done, and adapt their plan toward the Sprint Goal."
    ),
    ScrumConcept(
        "Accountabilities",
        "Scrum Team",
        "The Scrum Team consists of one Scrum Master, one Product Owner, and Developers.",
        "It is cross-functional and self-managing, with no internal sub-teams or hierarchies."
    ),
    ScrumConcept(
        "Events",
        "Sprint",
        "A Sprint is a fixed-length event of one month or less that contains all other Scrum events.",
        "A new Sprint starts immediately after the previous Sprint concludes."
    ),
    ScrumConcept(
        "Events",
        "Sprint Planning",
        "Sprint Planning initiates the Sprint by defining why the Sprint is valuable, what can be done, and how the work will be accomplished.",
        "The entire Scrum Team collaborates to establish the Sprint Goal and Sprint Backlog."
    ),
    ScrumConcept(
        "Events",
        "Daily Scrum",
        "A 15-minute event for Developers to inspect progress toward the Sprint Goal and adapt the Sprint Backlog.",
        "It is held every working day of the Sprint. Developers choose its structure and techniques."
    ),
    ScrumConcept(
        "Events",
        "Sprint Review",
        "The Scrum Team and stakeholders inspect the Sprint outcome and determine future adaptations.",
        "It is a working session, not merely a presentation."
    ),
    ScrumConcept(
        "Events",
        "Sprint Retrospective",
        "The Scrum Team inspects how the last Sprint went regarding individuals, interactions, processes, tools, and the Definition of Done.",
        "The team identifies improvements to increase quality and effectiveness."
    ),
    ScrumConcept(
        "Artifacts",
        "Product Backlog",
        "An emergent, ordered list of what is needed to improve the product.",
        "Its commitment is the Product Goal."
    ),
    ScrumConcept(
        "Artifacts",
        "Sprint Backlog",
        "The Sprint Goal, selected Product Backlog items, and an actionable plan for delivering the Increment.",
        "It is created by and for the Developers. Its commitment is the Sprint Goal."
    ),
    ScrumConcept(
        "Artifacts",
        "Increment",
        "A concrete stepping stone toward the Product Goal.",
        "An Increment must be usable and meet the Definition of Done. Multiple Increments may be created during a Sprint."
    ),
    ScrumConcept(
        "Commitments",
        "Product Goal",
        "Describes a future state of the product that serves as a target for the Scrum Team to plan against.",
        "It is the commitment associated with the Product Backlog."
    ),
    ScrumConcept(
        "Commitments",
        "Sprint Goal",
        "The single objective for the Sprint.",
        "It is the commitment associated with the Sprint Backlog and provides flexibility in the exact work needed."
    ),
    ScrumConcept(
        "Commitments",
        "Definition of Done",
        "A formal description of the state of the Increment when it meets the quality measures required for the product.",
        "It is the commitment associated with the Increment."
    ),
    ScrumConcept(
        "Values",
        "Commitment",
        "Scrum Team members commit to achieving their goals and supporting each other.",
        "One of the five Scrum values."
    ),
    ScrumConcept(
        "Values",
        "Focus",
        "Everyone focuses on the work of the Sprint and the goals of the Scrum Team.",
        "One of the five Scrum values."
    ),
    ScrumConcept(
        "Values",
        "Openness",
        "The Scrum Team and stakeholders are open about work and challenges.",
        "One of the five Scrum values."
    ),
    ScrumConcept(
        "Values",
        "Respect",
        "Scrum Team members respect each other as capable and independent people.",
        "One of the five Scrum values."
    ),
    ScrumConcept(
        "Values",
        "Courage",
        "Scrum Team members have the courage to do the right thing and work on difficult problems.",
        "One of the five Scrum values."
    ),
]


def validate_keyword(keyword: str) -> str:
    keyword = keyword.strip()

    if len(keyword) > 100:
        raise ValueError("Search keyword cannot exceed 100 characters.")

    return keyword


def display_concept(concept: ScrumConcept) -> None:
    print(f"\n[{concept.category}] {concept.name}")
    print(f"Description : {concept.description}")
    print(f"Details     : {concept.details}")


def search_concepts(keyword: str) -> List[ScrumConcept]:
    if not keyword:
        return SCRUM_CONCEPTS

    keyword = keyword.casefold()

    return [
        concept for concept in SCRUM_CONCEPTS
        if keyword in concept.category.casefold()
        or keyword in concept.name.casefold()
        or keyword in concept.description.casefold()
        or keyword in concept.details.casefold()
    ]


def display_summary() -> None:
    categories = {}

    for concept in SCRUM_CONCEPTS:
        categories[concept.category] = categories.get(concept.category, 0) + 1

    print("\n" + "=" * 60)
    print("             INTRODUCTION TO SCRUM")
    print("=" * 60)
    print(f"Total concepts: {len(SCRUM_CONCEPTS)}")

    for category, count in categories.items():
        print(f"{category:<20} {count:>3} concepts")

    print("=" * 60)


def interactive_mode() -> None:
    display_summary()

    print("\nEnter a keyword to search.")
    print("Enter 'all' to display everything.")
    print("Enter 'exit' to quit.")

    while True:
        try:
            keyword = validate_keyword(input("\nSearch: "))

            if keyword.casefold() == "exit":
                print("Goodbye!")
                break

            results = search_concepts(
                "" if keyword.casefold() == "all" else keyword
            )

            if not results:
                print("No matching Scrum concepts found.")
                continue

            print(f"\nFound {len(results)} matching concept(s).")

            for concept in results:
                display_concept(concept)

        except ValueError as error:
            print(f"Validation error: {error}")

        except (EOFError, KeyboardInterrupt):
            print("\nProgram terminated.")
            break


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Introduction to the Scrum framework."
    )

    parser.add_argument(
        "--search",
        type=str,
        default=None,
        help="Search Scrum concepts using a keyword."
    )

    args = parser.parse_args()

    try:
        if args.search is None:
            interactive_mode()
        else:
            keyword = validate_keyword(args.search)
            results = search_concepts(keyword)

            print(f"Search results: {len(results)}")

            for concept in results:
                display_concept(concept)

            if not results:
                return 1

        return 0

    except ValueError as error:
        print(f"Error: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
