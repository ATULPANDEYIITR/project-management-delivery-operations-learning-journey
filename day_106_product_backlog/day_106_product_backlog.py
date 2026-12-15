#!/usr/bin/env python3
"""
Product Backlog Management System
Manage project work through backlog creation, prioritization,
estimation, assignment, status tracking, and sprint planning.
"""

from dataclasses import dataclass, asdict
from enum import Enum
from typing import Optional
import json
import os
import sys


class Priority(str, Enum):
    CRITICAL = "critical"
    HIGH = "high"
    MEDIUM = "medium"
    LOW = "low"


class Status(str, Enum):
    NEW = "new"
    REFINED = "refined"
    READY = "ready"
    IN_PROGRESS = "in_progress"
    DONE = "done"


@dataclass
class BacklogItem:
    item_id: int
    title: str
    description: str
    priority: Priority
    status: Status
    story_points: int
    assignee: Optional[str] = None
    sprint: Optional[str] = None


class ProductBacklog:
    def __init__(self, storage_file="product_backlog.json"):
        self.storage_file = storage_file
        self.items = {}
        self.next_id = 1
        self.load()

    def load(self):
        if not os.path.exists(self.storage_file):
            return

        try:
            with open(self.storage_file, "r", encoding="utf-8") as file:
                data = json.load(file)

            self.items = {}
            for record in data.get("items", []):
                item = BacklogItem(
                    item_id=int(record["item_id"]),
                    title=record["title"],
                    description=record["description"],
                    priority=Priority(record["priority"]),
                    status=Status(record["status"]),
                    story_points=int(record["story_points"]),
                    assignee=record.get("assignee"),
                    sprint=record.get("sprint")
                )
                self.items[item.item_id] = item

            self.next_id = max(self.items, default=0) + 1

        except (OSError, ValueError, TypeError, KeyError) as error:
            raise RuntimeError(
                f"Unable to load backlog: {error}"
            ) from error

    def save(self):
        data = {
            "items": [
                {
                    **asdict(item),
                    "priority": item.priority.value,
                    "status": item.status.value
                }
                for item in self.items.values()
            ]
        }

        temporary_file = self.storage_file + ".tmp"

        try:
            with open(temporary_file, "w", encoding="utf-8") as file:
                json.dump(data, file, indent=4)
                file.flush()
                os.fsync(file.fileno())

            os.replace(temporary_file, self.storage_file)

        except OSError as error:
            if os.path.exists(temporary_file):
                os.remove(temporary_file)
            raise RuntimeError(
                f"Unable to save backlog: {error}"
            ) from error

    @staticmethod
    def validate_text(value, field, maximum=2000):
        if not isinstance(value, str):
            raise ValueError(f"{field} must be text.")

        value = value.strip()

        if not value or len(value) > maximum:
            raise ValueError(
                f"{field} must contain 1 to {maximum} characters."
            )

        if any(ord(character) < 32 and character not in "\n\t"
               for character in value):
            raise ValueError(f"{field} contains invalid characters.")

        return value

    def add_item(self, title, description, priority, story_points):
        title = self.validate_text(title, "Title", 150)
        description = self.validate_text(description, "Description", 2000)

        priority = Priority(priority.lower())

        if not isinstance(story_points, int) or isinstance(story_points, bool):
            raise ValueError("Story points must be an integer.")

        if not 0 <= story_points <= 1000:
            raise ValueError("Story points must be between 0 and 1000.")

        item = BacklogItem(
            item_id=self.next_id,
            title=title,
            description=description,
            priority=priority,
            status=Status.NEW,
            story_points=story_points
        )

        self.items[item.item_id] = item
        self.next_id += 1
        self.save()

        return item

    def get_item(self, item_id):
        if item_id not in self.items:
            raise KeyError("Backlog item not found.")
        return self.items[item_id]

    def update_status(self, item_id, status):
        item = self.get_item(item_id)
        new_status = Status(status.lower())

        allowed_transitions = {
            Status.NEW: {Status.REFINED},
            Status.REFINED: {Status.READY, Status.NEW},
            Status.READY: {Status.IN_PROGRESS, Status.NEW},
            Status.IN_PROGRESS: {Status.DONE, Status.READY},
            Status.DONE: set()
        }

        if new_status != item.status and new_status not in allowed_transitions[item.status]:
            raise ValueError(
                f"Invalid transition: {item.status.value} "
                f"to {new_status.value}"
            )

        item.status = new_status
        self.save()
        return item

    def update_priority(self, item_id, priority):
        item = self.get_item(item_id)
        item.priority = Priority(priority.lower())
        self.save()
        return item

    def assign_item(self, item_id, assignee):
        item = self.get_item(item_id)
        item.assignee = self.validate_text(
            assignee, "Assignee", 100
        )
        self.save()
        return item

    def add_to_sprint(self, item_id, sprint):
        item = self.get_item(item_id)

        if item.status not in (Status.READY, Status.IN_PROGRESS):
            raise ValueError(
                "Only ready or in-progress items can enter a sprint."
            )

        item.sprint = self.validate_text(sprint, "Sprint", 100)
        self.save()
        return item

    def remove_item(self, item_id):
        if item_id not in self.items:
            raise KeyError("Backlog item not found.")

        removed = self.items.pop(item_id)
        self.save()
        return removed

    def list_items(self, status=None, priority=None):
        results = list(self.items.values())

        if status:
            status = Status(status.lower())
            results = [item for item in results if item.status == status]

        if priority:
            priority = Priority(priority.lower())
            results = [
                item for item in results if item.priority == priority
            ]

        priority_order = {
            Priority.CRITICAL: 0,
            Priority.HIGH: 1,
            Priority.MEDIUM: 2,
            Priority.LOW: 3
        }

        return sorted(
            results,
            key=lambda item: (
                priority_order[item.priority],
                item.item_id
            )
        )

    def report(self):
        total_points = sum(
            item.story_points for item in self.items.values()
        )

        completed_points = sum(
            item.story_points
            for item in self.items.values()
            if item.status == Status.DONE
        )

        return {
            "total_items": len(self.items),
            "total_story_points": total_points,
            "completed_story_points": completed_points,
            "remaining_story_points": total_points - completed_points,
            "completed_items": sum(
                item.status == Status.DONE
                for item in self.items.values()
            )
        }


def display_item(item):
    print(
        f"\nID: {item.item_id}"
        f"\nTitle: {item.title}"
        f"\nDescription: {item.description}"
        f"\nPriority: {item.priority.value}"
        f"\nStatus: {item.status.value}"
        f"\nStory Points: {item.story_points}"
        f"\nAssignee: {item.assignee or 'Unassigned'}"
        f"\nSprint: {item.sprint or 'Unplanned'}"
    )


def main():
    backlog = ProductBacklog()

    while True:
        print("\n===== PRODUCT BACKLOG MANAGEMENT =====")
        print("1. Add backlog item")
        print("2. List backlog")
        print("3. Update status")
        print("4. Update priority")
        print("5. Assign item")
        print("6. Add item to sprint")
        print("7. Remove item")
        print("8. View report")
        print("9. Exit")

        choice = input("Select option: ").strip()

        try:
            if choice == "1":
                item = backlog.add_item(
                    input("Title: "),
                    input("Description: "),
                    input("Priority (critical/high/medium/low): "),
                    int(input("Story points: "))
                )
                display_item(item)

            elif choice == "2":
                for item in backlog.list_items():
                    display_item(item)

            elif choice == "3":
                item = backlog.update_status(
                    int(input("Item ID: ")),
                    input("New status: ")
                )
                display_item(item)

            elif choice == "4":
                item = backlog.update_priority(
                    int(input("Item ID: ")),
                    input("New priority: ")
                )
                display_item(item)

            elif choice == "5":
                item = backlog.assign_item(
                    int(input("Item ID: ")),
                    input("Assignee: ")
                )
                display_item(item)

            elif choice == "6":
                item = backlog.add_to_sprint(
                    int(input("Item ID: ")),
                    input("Sprint name: ")
                )
                display_item(item)

            elif choice == "7":
                item = backlog.remove_item(
                    int(input("Item ID: "))
                )
                print(f"Removed: {item.title}")

            elif choice == "8":
                print(json.dumps(backlog.report(), indent=4))

            elif choice == "9":
                print("Exiting backlog manager.")
                break

            else:
                print("Invalid menu option.")

        except (ValueError, KeyError, RuntimeError) as error:
            print(f"Error: {error}")


if __name__ == "__main__":
    try:
        main()
    except (EOFError, KeyboardInterrupt):
        print("\nApplication terminated.")
        sys.exit(0)
