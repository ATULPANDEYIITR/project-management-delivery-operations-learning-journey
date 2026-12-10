"""
INTRODUCTION TO AGILE PROJECT MANAGEMENT
A self-contained Agile project management simulator.

Features:
- Agile principles and Scrum workflow
- Product backlog management
- User stories and acceptance criteria
- Story point estimation
- Sprint planning and capacity management
- Daily Scrum tracking
- Sprint execution
- Increment delivery
- Sprint reviews and retrospectives
- Velocity calculation
- Burndown reporting
- Definition of Done validation
- Automated tests and JSON persistence
"""

from __future__ import annotations

import json
import logging
import statistics
import uuid

from dataclasses import dataclass, field, asdict
from datetime import date, datetime, timedelta
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s | %(message)s"
)

logger = logging.getLogger("agile_project")


# ============================================================
# DOMAIN ENUMERATIONS
# ============================================================

class Priority(Enum):
    CRITICAL = 1
    HIGH = 2
    MEDIUM = 3
    LOW = 4


class WorkStatus(Enum):
    BACKLOG = "backlog"
    READY = "ready"
    IN_PROGRESS = "in_progress"
    REVIEW = "review"
    DONE = "done"


class SprintStatus(Enum):
    PLANNED = "planned"
    ACTIVE = "active"
    COMPLETED = "completed"
    CANCELLED = "cancelled"


class EventType(Enum):
    STORY_CREATED = "story_created"
    STORY_STARTED = "story_started"
    STORY_COMPLETED = "story_completed"
    SPRINT_STARTED = "sprint_started"
    SPRINT_COMPLETED = "sprint_completed"
    CAPACITY_UPDATED = "capacity_updated"


# ============================================================
# EXCEPTIONS
# ============================================================

class AgileError(Exception):
    """Base exception for Agile workflow failures."""


class ValidationError(AgileError):
    pass


class WorkflowError(AgileError):
    pass


class CapacityError(AgileError):
    pass


# ============================================================
# DATA MODELS
# ============================================================

@dataclass
class UserStory:
    title: str
    description: str
    acceptance_criteria: list[str]
    story_points: int
    priority: Priority
    business_value: int
    id: str = field(default_factory=lambda: str(uuid.uuid4()))
    status: WorkStatus = WorkStatus.BACKLOG
    assignee: Optional[str] = None
    created_at: str = field(
        default_factory=lambda: datetime.now().isoformat()
    )
    completed_at: Optional[str] = None

    def __post_init__(self):
        self.title = self.title.strip()
        self.description = self.description.strip()

        if not self.title:
            raise ValidationError("Story title cannot be empty.")

        if not self.description:
            raise ValidationError("Story description cannot be empty.")

        if not self.acceptance_criteria:
            raise ValidationError(
                "At least one acceptance criterion is required."
            )

        if any(not item.strip() for item in self.acceptance_criteria):
            raise ValidationError("Acceptance criteria cannot be empty.")

        if not 1 <= self.story_points <= 100:
            raise ValidationError("Story points must be between 1 and 100.")

        if not 1 <= self.business_value <= 100:
            raise ValidationError("Business value must be between 1 and 100.")

    def transition(self, new_status: WorkStatus):
        allowed = {
            WorkStatus.BACKLOG: {WorkStatus.READY},
            WorkStatus.READY: {WorkStatus.IN_PROGRESS},
            WorkStatus.IN_PROGRESS: {WorkStatus.REVIEW},
            WorkStatus.REVIEW: {
                WorkStatus.DONE,
                WorkStatus.IN_PROGRESS
            },
            WorkStatus.DONE: set()
        }

        if new_status not in allowed[self.status]:
            raise WorkflowError(
                f"Invalid transition: {self.status.value} "
                f"to {new_status.value}"
            )

        self.status = new_status

        if new_status == WorkStatus.DONE:
            self.completed_at = datetime.now().isoformat()


@dataclass
class Sprint:
    name: str
    start_date: date
    end_date: date
    team_capacity: int
    id: str = field(default_factory=lambda: str(uuid.uuid4()))
    status: SprintStatus = SprintStatus.PLANNED
    story_ids: list[str] = field(default_factory=list)
    daily_remaining: list[int] = field(default_factory=list)

    def __post_init__(self):
        if not self.name.strip():
            raise ValidationError("Sprint name is required.")

        if self.end_date <= self.start_date:
            raise ValidationError("Sprint end date must follow start date.")

        if self.team_capacity <= 0:
            raise CapacityError("Team capacity must be positive.")

    @property
    def duration_days(self) -> int:
        return (self.end_date - self.start_date).days + 1


@dataclass
class AgileEvent:
    event_type: EventType
    entity_id: str
    description: str
    timestamp: str = field(
        default_factory=lambda: datetime.now().isoformat()
    )


# ============================================================
# PRODUCT BACKLOG
# ============================================================

class ProductBacklog:

    def __init__(self):
        self.stories: dict[str, UserStory] = {}

    def add_story(self, story: UserStory):
        if story.id in self.stories:
            raise ValidationError("Duplicate story identifier.")

        self.stories[story.id] = story

    def get_story(self, story_id: str) -> UserStory:
        try:
            return self.stories[story_id]
        except KeyError:
            raise ValidationError("User story not found.")

    def prioritize(self):
        return sorted(
            self.stories.values(),
            key=lambda story: (
                story.priority.value,
                -story.business_value,
                story.title.lower()
            )
        )

    def ready_stories(self):
        return [
            story for story in self.prioritize()
            if story.status == WorkStatus.READY
        ]

    def total_points(self):
        return sum(
            story.story_points
            for story in self.stories.values()
        )


# ============================================================
# AGILE PROJECT
# ============================================================

class AgileProject:

    def __init__(self, name: str, product_owner: str, scrum_master: str):
        if not name.strip():
            raise ValidationError("Project name is required.")

        self.name = name
        self.product_owner = product_owner
        self.scrum_master = scrum_master
        self.backlog = ProductBacklog()
        self.sprints: dict[str, Sprint] = {}
        self.events: list[AgileEvent] = []
        self.reviews: list[dict] = []
        self.retrospectives: list[dict] = []

    def record(self, event_type, entity_id, description):
        self.events.append(
            AgileEvent(event_type, entity_id, description)
        )

    def create_story(self, **kwargs):
        story = UserStory(**kwargs)
        self.backlog.add_story(story)

        self.record(
            EventType.STORY_CREATED,
            story.id,
            story.title
        )
        return story

    def create_sprint(self, sprint: Sprint):
        if sprint.id in self.sprints:
            raise ValidationError("Sprint already exists.")

        for existing in self.sprints.values():
            if (
                existing.status == SprintStatus.ACTIVE
                and sprint.status == SprintStatus.ACTIVE
            ):
                raise WorkflowError("Only one sprint may be active.")

        self.sprints[sprint.id] = sprint

    def plan_sprint(self, sprint_id: str, story_ids: list[str]):
        sprint = self.sprints[sprint_id]

        if sprint.status != SprintStatus.PLANNED:
            raise WorkflowError("Only planned sprints can be scheduled.")

        if len(story_ids) != len(set(story_ids)):
            raise ValidationError("Duplicate story in sprint selection.")

        selected = [
            self.backlog.get_story(story_id)
            for story_id in story_ids
        ]

        if not selected:
            raise ValidationError("A sprint must contain selected work.")

        total = sum(story.story_points for story in selected)

        if total > sprint.team_capacity:
            raise CapacityError(
                f"Selected work requires {total} points; "
                f"capacity is {sprint.team_capacity}."
            )

        if any(story.status != WorkStatus.READY for story in selected):
            raise WorkflowError("Only ready stories can enter a sprint.")

        for story in selected:
            if any(
                story.id in other.story_ids
                and other.status in (
                    SprintStatus.PLANNED,
                    SprintStatus.ACTIVE
                )
                for other in self.sprints.values()
            ):
                raise WorkflowError(
                    f"Story {story.title} is already allocated."
                )

        sprint.story_ids = list(story_ids)

    def start_sprint(self, sprint_id: str):
        sprint = self.sprints[sprint_id]

        if sprint.status != SprintStatus.PLANNED:
            raise WorkflowError("Sprint cannot be started.")

        if not sprint.story_ids:
            raise WorkflowError("Cannot start an empty sprint.")

        if date.today() < sprint.start_date:
            raise WorkflowError("Sprint start date has not arrived.")

        if date.today() > sprint.end_date:
            raise WorkflowError("Sprint has already expired.")

        if any(
            item.status == SprintStatus.ACTIVE
            for item in self.sprints.values()
        ):
            raise WorkflowError("Another sprint is already active.")

        sprint.status = SprintStatus.ACTIVE

        for story_id in sprint.story_ids:
            story = self.backlog.get_story(story_id)
            story.transition(WorkStatus.IN_PROGRESS)

        self.record(
            EventType.SPRINT_STARTED,
            sprint.id,
            sprint.name
        )

    def start_story(self, story_id: str, assignee: str):
        story = self.backlog.get_story(story_id)

        if story.status != WorkStatus.IN_PROGRESS:
            raise WorkflowError("Story is not in an active sprint.")

        if not assignee.strip():
            raise ValidationError("Assignee is required.")

        story.assignee = assignee

        self.record(
            EventType.STORY_STARTED,
            story.id,
            f"Assigned to {assignee}"
        )

    def submit_for_review(self, story_id: str):
        story = self.backlog.get_story(story_id)
        story.transition(WorkStatus.REVIEW)

    def complete_story(self, story_id: str, verified_criteria: set[str]):
        story = self.backlog.get_story(story_id)

        required = set(story.acceptance_criteria)

        if story.status != WorkStatus.REVIEW:
            raise WorkflowError("Story must be in review.")

        if not required.issubset(verified_criteria):
            raise WorkflowError(
                "Definition of Done failed: "
                "not all acceptance criteria are verified."
            )

        story.transition(WorkStatus.DONE)

        self.record(
            EventType.STORY_COMPLETED,
            story.id,
            story.title
        )

    def record_daily_scrum(
        self,
        sprint_id: str,
        remaining_points: int
    ):
        sprint = self.sprints[sprint_id]

        if sprint.status != SprintStatus.ACTIVE:
            raise WorkflowError("Daily Scrum requires an active sprint.")

        total = sum(
            self.backlog.get_story(story_id).story_points
            for story_id in sprint.story_ids
            if self.backlog.get_story(story_id).status != WorkStatus.DONE
        )

        if not 0 <= remaining_points <= sprint.team_capacity:
            raise ValidationError("Invalid remaining work.")

        if remaining_points > total:
            raise ValidationError(
                "Remaining work cannot exceed unfinished commitment."
            )

        sprint.daily_remaining.append(remaining_points)

    def complete_sprint(self, sprint_id: str):
        sprint = self.sprints[sprint_id]

        if sprint.status != SprintStatus.ACTIVE:
            raise WorkflowError("Only active sprints can be completed.")

        sprint.status = SprintStatus.COMPLETED

        self.record(
            EventType.SPRINT_COMPLETED,
            sprint.id,
            sprint.name
        )

    def sprint_metrics(self, sprint_id: str):
        sprint = self.sprints[sprint_id]

        stories = [
            self.backlog.get_story(story_id)
            for story_id in sprint.story_ids
        ]

        committed = sum(s.story_points for s in stories)

        completed = sum(
            s.story_points
            for s in stories
            if s.status == WorkStatus.DONE
        )

        return {
            "sprint": sprint.name,
            "committed_points": committed,
            "completed_points": completed,
            "remaining_points": committed - completed,
            "completion_rate": round(
                completed / committed * 100, 2
            ) if committed else 0,
            "velocity": completed,
            "daily_remaining": list(sprint.daily_remaining)
        }

    def record_review(self, sprint_id: str, feedback: str):
        sprint = self.sprints[sprint_id]

        if sprint.status != SprintStatus.COMPLETED:
            raise WorkflowError("Sprint review requires a completed sprint.")

        self.reviews.append({
            "sprint_id": sprint_id,
            "feedback": feedback.strip(),
            "recorded_at": datetime.now().isoformat()
        })

    def record_retrospective(
        self,
        sprint_id: str,
        went_well: list[str],
        improvements: list[str],
        actions: list[str]
    ):
        sprint = self.sprints[sprint_id]

        if sprint.status != SprintStatus.COMPLETED:
            raise WorkflowError(
                "Retrospective requires a completed sprint."
            )

        if not improvements or not actions:
            raise ValidationError(
                "Improvement areas and action items are required."
            )

        self.retrospectives.append({
            "sprint_id": sprint_id,
            "went_well": went_well,
            "improvements": improvements,
            "actions": actions,
            "recorded_at": datetime.now().isoformat()
        })

    def average_velocity(self):
        velocities = [
            self.sprint_metrics(s.id)["velocity"]
            for s in self.sprints.values()
            if s.status == SprintStatus.COMPLETED
        ]

        return statistics.mean(velocities) if velocities else 0

    def save(self, filename: str):
        """Persist a JSON snapshot using atomic replacement."""
        path = Path(filename)
        temporary = path.with_suffix(path.suffix + ".tmp")

        data = {
            "project": self.name,
            "product_owner": self.product_owner,
            "scrum_master": self.scrum_master,
            "stories": [
                {
                    **asdict(story),
                    "priority": story.priority.name,
                    "status": story.status.value
                }
                for story in self.backlog.stories.values()
            ],
            "sprints": [
                {
                    **asdict(sprint),
                    "start_date": sprint.start_date.isoformat(),
                    "end_date": sprint.end_date.isoformat(),
                    "status": sprint.status.value
                }
                for sprint in self.sprints.values()
            ],
            "events": [
                {
                    **asdict(event),
                    "event_type": event.event_type.value
                }
                for event in self.events
            ]
        }

        try:
            temporary.write_text(
                json.dumps(data, indent=2),
                encoding="utf-8"
            )
            temporary.replace(path)
        except OSError:
            temporary.unlink(missing_ok=True)
            raise


# ============================================================
# DEMONSTRATION
# ============================================================

def run_demo():
    project = AgileProject(
        "Digital Banking Platform",
        "Product Owner",
        "Scrum Master"
    )

    stories = [
        project.create_story(
            title="User Authentication",
            description="Enable secure customer login.",
            acceptance_criteria=[
                "Valid credentials authenticate",
                "Invalid credentials are rejected",
                "Failed attempts are rate limited"
            ],
            story_points=8,
            priority=Priority.CRITICAL,
            business_value=95
        ),
        project.create_story(
            title="Account Dashboard",
            description="Display customer account balances.",
            acceptance_criteria=[
                "Balances are displayed",
                "Account information is authorized"
            ],
            story_points=5,
            priority=Priority.HIGH,
            business_value=85
        ),
        project.create_story(
            title="Transaction History",
            description="Display recent account transactions.",
            acceptance_criteria=[
                "Transactions are sorted by date",
                "Pagination is supported"
            ],
            story_points=8,
            priority=Priority.MEDIUM,
            business_value=70
        )
    ]

    for story in stories:
        story.transition(WorkStatus.READY)

    sprint = Sprint(
        name="Sprint 1",
        start_date=date.today(),
        end_date=date.today() + timedelta(days=13),
        team_capacity=20
    )

    project.create_sprint(sprint)

    project.plan_sprint(
        sprint.id,
        [stories[0].id, stories[1].id]
    )

    project.start_sprint(sprint.id)

    project.start_story(stories[0].id, "Developer A")
    project.submit_for_review(stories[0].id)
    project.complete_story(
        stories[0].id,
        set(stories[0].acceptance_criteria)
    )

    project.record_daily_scrum(sprint.id, 5)

    project.start_story(stories[1].id, "Developer B")
    project.submit_for_review(stories[1].id)
    project.complete_story(
        stories[1].id,
        set(stories[1].acceptance_criteria)
    )

    project.record_daily_scrum(sprint.id, 0)
    project.complete_sprint(sprint.id)

    project.record_review(
        sprint.id,
        "Authentication and dashboard demonstrated successfully."
    )

    project.record_retrospective(
        sprint.id,
        ["Clear sprint goals", "Good collaboration"],
        ["Improve automated testing"],
        ["Add integration tests in the next sprint"]
    )

    print("\nAGILE PROJECT REPORT")
    print("=" * 55)
    print("Project:", project.name)
    print("Product Owner:", project.product_owner)
    print("Scrum Master:", project.scrum_master)

    print("\nPRODUCT BACKLOG")
    for story in project.backlog.prioritize():
        print(
            f"{story.title:25} "
            f"{story.status.value:15} "
            f"{story.story_points} points"
        )

    print("\nSPRINT METRICS")
    print(json.dumps(
        project.sprint_metrics(sprint.id),
        indent=2
    ))

    print("\nAVERAGE VELOCITY:", project.average_velocity())

    project.save("agile_project.json")
    print("\nProject saved to agile_project.json")


def run_tests():
    """Basic executable domain tests."""
    assert Priority.CRITICAL.value < Priority.LOW.value

    story = UserStory(
        title="Test story",
        description="Validate transitions.",
        acceptance_criteria=["Test passes"],
        story_points=3,
        priority=Priority.HIGH,
        business_value=80
    )

    story.transition(WorkStatus.READY)
    story.transition(WorkStatus.IN_PROGRESS)

    try:
        story.transition(WorkStatus.DONE)
    except WorkflowError:
        pass
    else:
        raise AssertionError("Invalid transition was accepted.")

    try:
        UserStory(
            title="",
            description="Invalid",
            acceptance_criteria=["Criterion"],
            story_points=2,
            priority=Priority.LOW,
            business_value=20
        )
    except ValidationError:
        pass
    else:
        raise AssertionError("Empty title was accepted.")

    print("All domain tests passed.")


if __name__ == "__main__":
    run_tests()
    run_demo()
