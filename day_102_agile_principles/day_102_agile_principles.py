#!/usr/bin/env python3
"""
AGILE PRINCIPLES: ITERATIVE DELIVERY AND CONTINUOUS IMPROVEMENT

A self-contained Agile project simulation demonstrating:
- Agile values and principles
- Customer collaboration
- Iterative and incremental delivery
- Product backlog prioritization
- Sprint planning and execution
- Daily coordination
- Working software and incremental delivery
- Continuous feedback
- Retrospectives and adaptation
- Sustainable development
- Empirical process control
- Team autonomy and transparency
- Agile performance measurement

Python 3.10+
Standard library only.
"""

from __future__ import annotations

import json
import logging
import statistics
import unittest

from dataclasses import dataclass, field, asdict
from datetime import date, datetime, timedelta, timezone
from enum import Enum
from pathlib import Path
from typing import Optional
from uuid import uuid4


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s | %(levelname)s | %(message)s",
)
logger = logging.getLogger("agile")


class AgileError(Exception):
    """Base exception for Agile workflow errors."""


class ValidationError(AgileError):
    """Raised when project information is invalid."""


class WorkflowError(AgileError):
    """Raised when an invalid workflow transition occurs."""


class StoryStatus(str, Enum):
    BACKLOG = "backlog"
    SELECTED = "selected"
    IN_PROGRESS = "in_progress"
    REVIEW = "review"
    DONE = "done"
    BLOCKED = "blocked"


class SprintStatus(str, Enum):
    PLANNED = "planned"
    ACTIVE = "active"
    COMPLETED = "completed"
    CANCELLED = "cancelled"


class Priority(int, Enum):
    CRITICAL = 1
    HIGH = 2
    MEDIUM = 3
    LOW = 4


class EventType(str, Enum):
    STORY_CREATED = "story_created"
    STORY_SELECTED = "story_selected"
    STORY_STARTED = "story_started"
    STORY_COMPLETED = "story_completed"
    FEEDBACK_RECEIVED = "feedback_received"
    IMPROVEMENT_ADDED = "improvement_added"


@dataclass
class AgileEvent:
    event_id: str
    event_type: EventType
    timestamp: str
    description: str
    entity_id: str


@dataclass
class UserStory:
    title: str
    description: str
    business_value: int
    effort: int
    priority: Priority
    story_id: str = field(default_factory=lambda: str(uuid4()))
    status: StoryStatus = StoryStatus.BACKLOG
    acceptance_criteria: list[str] = field(default_factory=list)
    assignee: Optional[str] = None
    completed_at: Optional[str] = None

    def __post_init__(self):
        if not self.title.strip():
            raise ValidationError("Story title cannot be empty.")

        if not self.description.strip():
            raise ValidationError("Story description cannot be empty.")

        if not 1 <= self.business_value <= 100:
            raise ValidationError("Business value must be between 1 and 100.")

        if not 1 <= self.effort <= 100:
            raise ValidationError("Effort must be between 1 and 100.")

        if not self.acceptance_criteria:
            raise ValidationError("At least one acceptance criterion is required.")

    @property
    def value_ratio(self) -> float:
        return self.business_value / self.effort


@dataclass
class TeamMember:
    name: str
    role: str
    capacity_points: int

    def __post_init__(self):
        if not self.name.strip():
            raise ValidationError("Team member name is required.")

        if self.capacity_points < 0:
            raise ValidationError("Capacity cannot be negative.")


@dataclass
class Sprint:
    name: str
    start_date: date
    end_date: date
    sprint_id: str = field(default_factory=lambda: str(uuid4()))
    status: SprintStatus = SprintStatus.PLANNED
    story_ids: list[str] = field(default_factory=list)
    goal: str = ""
    feedback: list[str] = field(default_factory=list)

    def __post_init__(self):
        if not self.name.strip():
            raise ValidationError("Sprint name is required.")

        if self.end_date <= self.start_date:
            raise ValidationError("Sprint end date must follow start date.")

        if (self.end_date - self.start_date).days > 30:
            raise ValidationError("Sprint duration cannot exceed 30 days.")


@dataclass
class Improvement:
    description: str
    owner: str
    completed: bool = False


class AgileProject:
    """
    Domain service for managing an Agile project.

    The product backlog represents desired work.
    A sprint represents a time-boxed delivery commitment.
    Completed stories represent accepted increments.
    """

    def __init__(self, name: str, customer: str):
        if not name.strip() or not customer.strip():
            raise ValidationError("Project and customer names are required.")

        self.name = name
        self.customer = customer
        self.backlog: dict[str, UserStory] = {}
        self.members: dict[str, TeamMember] = {}
        self.sprints: dict[str, Sprint] = {}
        self.events: list[AgileEvent] = []
        self.improvements: list[Improvement] = []
        self.customer_feedback: list[dict] = []

    def record_event(
        self,
        event_type: EventType,
        description: str,
        entity_id: str,
    ) -> None:
        self.events.append(
            AgileEvent(
                event_id=str(uuid4()),
                event_type=event_type,
                timestamp=datetime.now(timezone.utc).isoformat(),
                description=description,
                entity_id=entity_id,
            )
        )

    def add_member(self, member: TeamMember) -> None:
        if member.name in self.members:
            raise ValidationError("Team member already exists.")

        self.members[member.name] = member

    def add_story(self, story: UserStory) -> None:
        if story.story_id in self.backlog:
            raise ValidationError("Duplicate story identifier.")

        self.backlog[story.story_id] = story

        self.record_event(
            EventType.STORY_CREATED,
            f"Created story: {story.title}",
            story.story_id,
        )

    def prioritize_backlog(self) -> list[UserStory]:
        """Order work using priority, value, and estimated effort."""
        return sorted(
            self.backlog.values(),
            key=lambda story: (
                story.priority.value,
                -story.value_ratio,
                story.effort,
            ),
        )

    def create_sprint(
        self,
        name: str,
        start: date,
        end: date,
        goal: str,
    ) -> Sprint:
        sprint = Sprint(
            name=name,
            start_date=start,
            end_date=end,
            goal=goal,
        )

        if any(
            existing.name == name
            for existing in self.sprints.values()
        ):
            raise ValidationError("Sprint name already exists.")

        self.sprints[sprint.sprint_id] = sprint
        return sprint

    def plan_sprint(self, sprint_id: str, story_ids: list[str]) -> None:
        sprint = self._get_sprint(sprint_id)

        if sprint.status != SprintStatus.PLANNED:
            raise WorkflowError("Only planned sprints can be populated.")

        if not story_ids:
            raise ValidationError("A sprint must contain at least one story.")

        if len(story_ids) != len(set(story_ids)):
            raise ValidationError("Duplicate story selection.")

        available = sum(
            member.capacity_points
            for member in self.members.values()
        )

        selected = []

        for story_id in story_ids:
            story = self._get_story(story_id)

            if story.status != StoryStatus.BACKLOG:
                raise WorkflowError(
                    f"Story {story.title} is not available."
                )

            selected.append(story)

        estimated = sum(story.effort for story in selected)

        if estimated > available:
            raise ValidationError(
                f"Selected effort {estimated} exceeds "
                f"team capacity {available}."
            )

        for story in selected:
            story.status = StoryStatus.SELECTED
            self.record_event(
                EventType.STORY_SELECTED,
                f"Selected {story.title}",
                story.story_id,
            )

        sprint.story_ids = list(story_ids)

    def start_sprint(self, sprint_id: str) -> None:
        sprint = self._get_sprint(sprint_id)

        if sprint.status != SprintStatus.PLANNED:
            raise WorkflowError("Sprint cannot be started.")

        if not sprint.story_ids:
            raise WorkflowError("Cannot start an empty sprint.")

        sprint.status = SprintStatus.ACTIVE

    def start_story(self, story_id: str, assignee: str) -> None:
        story = self._get_story(story_id)

        if assignee not in self.members:
            raise ValidationError("Assignee is not a team member.")

        if story.status != StoryStatus.SELECTED:
            raise WorkflowError("Story must be selected first.")

        story.status = StoryStatus.IN_PROGRESS
        story.assignee = assignee

        self.record_event(
            EventType.STORY_STARTED,
            f"{assignee} started {story.title}",
            story_id,
        )

    def complete_story(
        self,
        story_id: str,
        acceptance_results: dict[str, bool],
    ) -> None:
        story = self._get_story(story_id)

        if story.status not in (
            StoryStatus.IN_PROGRESS,
            StoryStatus.REVIEW,
        ):
            raise WorkflowError("Story is not ready for completion.")

        missing = [
            criterion
            for criterion in story.acceptance_criteria
            if acceptance_results.get(criterion) is not True
        ]

        if missing:
            raise ValidationError(
                f"Acceptance criteria not satisfied: {missing}"
            )

        story.status = StoryStatus.DONE
        story.completed_at = datetime.now(timezone.utc).isoformat()

        self.record_event(
            EventType.STORY_COMPLETED,
            f"Completed {story.title}",
            story_id,
        )

    def record_feedback(self, sprint_id: str, feedback: str) -> None:
        sprint = self._get_sprint(sprint_id)

        if not feedback.strip():
            raise ValidationError("Feedback cannot be empty.")

        sprint.feedback.append(feedback.strip())

        self.customer_feedback.append({
            "sprint_id": sprint_id,
            "feedback": feedback.strip(),
            "recorded_at": datetime.now(timezone.utc).isoformat(),
        })

        self.record_event(
            EventType.FEEDBACK_RECEIVED,
            feedback,
            sprint_id,
        )

    def complete_sprint(self, sprint_id: str) -> dict:
        sprint = self._get_sprint(sprint_id)

        if sprint.status != SprintStatus.ACTIVE:
            raise WorkflowError("Only active sprints can be completed.")

        completed = [
            self._get_story(story_id)
            for story_id in sprint.story_ids
            if self._get_story(story_id).status == StoryStatus.DONE
        ]

        incomplete = [
            self._get_story(story_id)
            for story_id in sprint.story_ids
            if self._get_story(story_id).status != StoryStatus.DONE
        ]

        # Incomplete work returns to the product backlog.
        for story in incomplete:
            story.status = StoryStatus.BACKLOG
            story.assignee = None

        sprint.status = SprintStatus.COMPLETED

        return {
            "sprint": sprint.name,
            "committed_points": sum(
                self._get_story(story_id).effort
                for story_id in sprint.story_ids
            ),
            "completed_points": sum(
                story.effort for story in completed
            ),
            "incomplete_stories": [
                story.title for story in incomplete
            ],
            "completion_rate": (
                len(completed) / len(sprint.story_ids) * 100
            ),
        }

    def add_improvement(self, description: str, owner: str) -> None:
        if not description.strip():
            raise ValidationError("Improvement description is required.")

        if owner not in self.members:
            raise ValidationError("Improvement owner must be a team member.")

        improvement = Improvement(description, owner)
        self.improvements.append(improvement)

        self.record_event(
            EventType.IMPROVEMENT_ADDED,
            description,
            owner,
        )

    def calculate_velocity(self, last_n: int = 3) -> float:
        if last_n < 1:
            raise ValidationError("Period must be positive.")

        completed_sprints = [
            sprint
            for sprint in self.sprints.values()
            if sprint.status == SprintStatus.COMPLETED
        ]

        completed_sprints.sort(key=lambda item: item.end_date)

        recent = completed_sprints[-last_n:]

        if not recent:
            return 0.0

        values = [
            sum(
                self._get_story(story_id).effort
                for story_id in sprint.story_ids
                if self._get_story(story_id).status == StoryStatus.DONE
            )
            for sprint in recent
        ]

        return statistics.mean(values)

    def report(self) -> dict:
        stories = list(self.backlog.values())

        return {
            "project": self.name,
            "customer": self.customer,
            "backlog_size": len(stories),
            "completed_stories": sum(
                story.status == StoryStatus.DONE
                for story in stories
            ),
            "remaining_stories": sum(
                story.status != StoryStatus.DONE
                for story in stories
            ),
            "average_velocity": self.calculate_velocity(),
            "feedback_count": len(self.customer_feedback),
            "improvements": len(self.improvements),
            "event_count": len(self.events),
        }

    def save_report(self, filename: str = "agile_report.json") -> None:
        path = Path(filename).resolve()

        if path.name != "agile_report.json":
            raise ValidationError("Unexpected report filename.")

        data = {
            "report": self.report(),
            "events": [asdict(event) for event in self.events],
            "feedback": self.customer_feedback,
            "improvements": [
                asdict(item) for item in self.improvements
            ],
        }

        temporary = path.with_suffix(".tmp")

        try:
            temporary.write_text(
                json.dumps(data, indent=2),
                encoding="utf-8",
            )
            temporary.replace(path)
        except OSError:
            temporary.unlink(missing_ok=True)
            raise

    def _get_story(self, story_id: str) -> UserStory:
        try:
            return self.backlog[story_id]
        except KeyError:
            raise ValidationError(f"Unknown story: {story_id}") from None

    def _get_sprint(self, sprint_id: str) -> Sprint:
        try:
            return self.sprints[sprint_id]
        except KeyError:
            raise ValidationError(f"Unknown sprint: {sprint_id}") from None


class AgileTests(unittest.TestCase):

    def test_invalid_story(self):
        with self.assertRaises(ValidationError):
            UserStory(
                title="",
                description="Invalid",
                business_value=10,
                effort=2,
                priority=Priority.HIGH,
                acceptance_criteria=["Works"],
            )

    def test_capacity_validation(self):
        project = AgileProject("Test", "Customer")
        project.add_member(TeamMember("Asha", "Developer", 3))

        story = UserStory(
            title="Feature",
            description="Implement feature",
            business_value=50,
            effort=5,
            priority=Priority.HIGH,
            acceptance_criteria=["Feature works"],
        )
        project.add_story(story)

        sprint = project.create_sprint(
            "Sprint 1",
            date.today(),
            date.today() + timedelta(days=14),
            "Deliver feature",
        )

        with self.assertRaises(ValidationError):
            project.plan_sprint(sprint.sprint_id, [story.story_id])

    def test_acceptance_criteria(self):
        project = AgileProject("Test", "Customer")
        project.add_member(TeamMember("Asha", "Developer", 5))

        story = UserStory(
            title="Login",
            description="Implement secure login",
            business_value=90,
            effort=3,
            priority=Priority.CRITICAL,
            acceptance_criteria=["Login succeeds"],
        )
        project.add_story(story)

        sprint = project.create_sprint(
            "Sprint 1",
            date.today(),
            date.today() + timedelta(days=14),
            "Implement login",
        )

        project.plan_sprint(sprint.sprint_id, [story.story_id])
        project.start_sprint(sprint.sprint_id)
        project.start_story(story.story_id, "Asha")

        with self.assertRaises(ValidationError):
            project.complete_story(story.story_id, {})

        project.complete_story(
            story.story_id,
            {"Login succeeds": True},
        )

        self.assertEqual(story.status, StoryStatus.DONE)


def demonstrate_agile() -> AgileProject:
    project = AgileProject(
        "Digital Banking Platform",
        "Banking Customer",
    )

    project.add_member(TeamMember("Asha", "Developer", 12))
    project.add_member(TeamMember("Rahul", "Tester", 8))
    project.add_member(TeamMember("Meera", "Designer", 5))

    stories = [
        UserStory(
            "Secure Login",
            "Implement secure customer authentication.",
            95,
            5,
            Priority.CRITICAL,
            acceptance_criteria=[
                "Login succeeds",
                "Invalid credentials rejected",
            ],
        ),
        UserStory(
            "Account Dashboard",
            "Display account balances and transactions.",
            85,
            8,
            Priority.HIGH,
            acceptance_criteria=[
                "Balances displayed",
                "Transactions displayed",
            ],
        ),
        UserStory(
            "Transaction Export",
            "Allow customers to export transactions.",
            65,
            5,
            Priority.MEDIUM,
            acceptance_criteria=[
                "CSV export available",
            ],
        ),
    ]

    for story in stories:
        project.add_story(story)

    sprint = project.create_sprint(
        "Sprint 1",
        date.today(),
        date.today() + timedelta(days=14),
        "Deliver secure authentication and account visibility.",
    )

    selected = [
        story.story_id
        for story in project.prioritize_backlog()[:2]
    ]

    project.plan_sprint(sprint.sprint_id, selected)
    project.start_sprint(sprint.sprint_id)

    for story_id in selected:
        project.start_story(story_id, "Asha")

        story = project._get_story(story_id)

        project.complete_story(
            story_id,
            {criterion: True for criterion in story.acceptance_criteria},
        )

    project.record_feedback(
        sprint.sprint_id,
        "Customers requested clearer transaction descriptions.",
    )

    project.add_improvement(
        "Improve acceptance criteria before sprint planning.",
        "Rahul",
    )

    result = project.complete_sprint(sprint.sprint_id)

    logger.info("Sprint result: %s", result)
    logger.info("Project report: %s", project.report())

    project.save_report()

    return project


if __name__ == "__main__":
    unittest.main(exit=False, verbosity=2)

    try:
        demonstrate_agile()
    except (AgileError, OSError) as error:
        logger.exception("Agile execution failed: %s", error)
        raise SystemExit(1)
