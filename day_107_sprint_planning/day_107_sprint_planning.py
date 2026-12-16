#!/usr/bin/env python3
"""
Sprint Planning System

Plans sprint work based on team capacity, task estimates,
priorities, dependencies, and available working days.
"""

from dataclasses import dataclass, field
from typing import List, Dict, Optional
import json
import sys


@dataclass
class Task:
    task_id: str
    title: str
    estimate: float
    priority: int
    assignee: str
    dependencies: List[str] = field(default_factory=list)

    def validate(self):
        if not self.task_id.strip():
            raise ValueError("Task ID cannot be empty.")
        if not self.title.strip():
            raise ValueError("Task title cannot be empty.")
        if self.estimate <= 0:
            raise ValueError(f"Invalid estimate for {self.task_id}.")
        if self.priority < 1 or self.priority > 5:
            raise ValueError("Priority must be between 1 and 5.")
        if not self.assignee.strip():
            raise ValueError("Assignee cannot be empty.")


@dataclass
class TeamMember:
    name: str
    capacity: float


class SprintPlanner:
    def __init__(self, sprint_name: str, working_days: int):
        if not sprint_name.strip():
            raise ValueError("Sprint name cannot be empty.")
        if working_days <= 0 or working_days > 30:
            raise ValueError("Working days must be between 1 and 30.")

        self.sprint_name = sprint_name
        self.working_days = working_days
        self.tasks: Dict[str, Task] = {}
        self.members: Dict[str, TeamMember] = {}

    def add_member(self, member: TeamMember):
        if not member.name.strip() or member.capacity <= 0:
            raise ValueError("Invalid team member or capacity.")
        if member.name in self.members:
            raise ValueError("Team member already exists.")

        self.members[member.name] = member

    def add_task(self, task: Task):
        task.validate()

        if task.task_id in self.tasks:
            raise ValueError("Duplicate task ID.")

        self.tasks[task.task_id] = task

    def validate_dependencies(self):
        for task in self.tasks.values():
            for dependency in task.dependencies:
                if dependency not in self.tasks:
                    raise ValueError(
                        f"Unknown dependency {dependency} "
                        f"for task {task.task_id}."
                    )
                if dependency == task.task_id:
                    raise ValueError("A task cannot depend on itself.")

        visited = set()
        active = set()

        def visit(task_id):
            if task_id in active:
                raise ValueError("Circular task dependency detected.")

            if task_id in visited:
                return

            active.add(task_id)

            for dependency in self.tasks[task_id].dependencies:
                visit(dependency)

            active.remove(task_id)
            visited.add(task_id)

        for task_id in self.tasks:
            visit(task_id)

    def plan(self):
        self.validate_dependencies()

        capacity = {
            name: member.capacity * self.working_days
            for name, member in self.members.items()
        }

        assigned = {}
        remaining = set(self.tasks)
        completed = set()

        ordered_tasks = sorted(
            self.tasks.values(),
            key=lambda task: (-task.priority, task.estimate, task.task_id)
        )

        for task in ordered_tasks:
            if task.assignee not in capacity:
                raise ValueError(
                    f"Unknown assignee: {task.assignee}"
                )

        while remaining:
            progress = False

            for task in ordered_tasks:
                if task.task_id not in remaining:
                    continue

                if not set(task.dependencies).issubset(completed):
                    continue

                available = capacity[task.assignee]

                if task.estimate <= available:
                    assigned[task.task_id] = {
                        "title": task.title,
                        "assignee": task.assignee,
                        "estimate": task.estimate,
                        "priority": task.priority,
                        "status": "PLANNED",
                        "dependencies": task.dependencies
                    }

                    capacity[task.assignee] -= task.estimate
                    completed.add(task.task_id)
                    remaining.remove(task.task_id)
                    progress = True

            if not progress:
                break

        backlog = [
            {
                "task_id": task_id,
                "title": self.tasks[task_id].title,
                "reason": (
                    "Dependency not planned"
                    if not set(self.tasks[task_id].dependencies).issubset(
                        completed
                    )
                    else "Insufficient team member capacity"
                )
            }
            for task_id in sorted(remaining)
        ]

        return {
            "sprint": self.sprint_name,
            "working_days": self.working_days,
            "total_capacity": sum(
                member.capacity * self.working_days
                for member in self.members.values()
            ),
            "planned_effort": sum(
                task["estimate"] for task in assigned.values()
            ),
            "remaining_capacity": capacity,
            "planned_tasks": assigned,
            "backlog": backlog
        }


def main():
    planner = SprintPlanner("Sprint 01", 10)

    planner.add_member(TeamMember("Alice", 6))
    planner.add_member(TeamMember("Bob", 5))
    planner.add_member(TeamMember("Charlie", 4))

    planner.add_task(Task(
        "T001", "Design API", 8, 5, "Alice"
    ))

    planner.add_task(Task(
        "T002", "Implement API", 12, 5, "Bob", ["T001"]
    ))

    planner.add_task(Task(
        "T003", "Create database schema", 10, 4, "Charlie"
    ))

    planner.add_task(Task(
        "T004", "Write API tests", 6, 3, "Alice", ["T002"]
    ))

    planner.add_task(Task(
        "T005", "Update documentation", 5, 2, "Bob"
    ))

    try:
        result = planner.plan()
        print(json.dumps(result, indent=4))
    except (ValueError, KeyError) as error:
        print(f"Planning error: {error}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
