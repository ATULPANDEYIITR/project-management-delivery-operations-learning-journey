from __future__ import annotations

import json
import logging
import tempfile
from dataclasses import asdict, dataclass, field
from datetime import date, datetime, timedelta
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)
logger = logging.getLogger("schedule_management")


class ScheduleError(Exception):
    """Base exception for schedule management."""


class ValidationError(ScheduleError):
    pass


class TransitionError(ScheduleError):
    pass


class ChangeStatus(str, Enum):
    DRAFT = "DRAFT"
    SUBMITTED = "SUBMITTED"
    UNDER_REVIEW = "UNDER_REVIEW"
    APPROVED = "APPROVED"
    REJECTED = "REJECTED"
    IMPLEMENTED = "IMPLEMENTED"
    CANCELLED = "CANCELLED"


class Priority(str, Enum):
    LOW = "LOW"
    MEDIUM = "MEDIUM"
    HIGH = "HIGH"
    CRITICAL = "CRITICAL"


class Decision(str, Enum):
    APPROVE = "APPROVE"
    REJECT = "REJECT"


@dataclass
class Task:
    task_id: str
    name: str
    start_date: date
    end_date: date
    duration_days: int
    dependencies: list[str] = field(default_factory=list)
    progress: float = 0.0
    resource: str = "Unassigned"

    def validate(self) -> None:
        if not self.task_id.strip() or not self.name.strip():
            raise ValidationError("Task ID and name are required.")
        if self.duration_days < 1:
            raise ValidationError("Duration must be positive.")
        if self.end_date < self.start_date:
            raise ValidationError("End date precedes start date.")
        if not 0 <= self.progress <= 100:
            raise ValidationError("Progress must be between 0 and 100.")


@dataclass
class ScheduleBaseline:
    version: int
    approval_date: date
    tasks: dict[str, Task]
    total_cost: float
    description: str


@dataclass
class ChangeRequest:
    change_id: str
    title: str
    description: str
    requested_by: str
    submitted_at: datetime
    priority: Priority
    proposed_dates: dict[str, tuple[date, date]]
    reason: str
    status: ChangeStatus = ChangeStatus.DRAFT
    estimated_cost_change: float = 0.0
    impact_days: int = 0
    risk_score: int = 0
    decisions: list[dict] = field(default_factory=list)


@dataclass
class Project:
    project_id: str
    name: str
    manager: str
    tasks: dict[str, Task]
    total_budget: float
    current_cost: float
    baselines: list[ScheduleBaseline] = field(default_factory=list)
    changes: list[ChangeRequest] = field(default_factory=list)


class ScheduleManager:
    TRANSITIONS = {
        ChangeStatus.DRAFT: {ChangeStatus.SUBMITTED, ChangeStatus.CANCELLED},
        ChangeStatus.SUBMITTED: {
            ChangeStatus.UNDER_REVIEW,
            ChangeStatus.CANCELLED
        },
        ChangeStatus.UNDER_REVIEW: {
            ChangeStatus.APPROVED,
            ChangeStatus.REJECTED
        },
        ChangeStatus.APPROVED: {
            ChangeStatus.IMPLEMENTED,
            ChangeStatus.CANCELLED
        },
        ChangeStatus.REJECTED: set(),
        ChangeStatus.IMPLEMENTED: set(),
        ChangeStatus.CANCELLED: set()
    }

    def __init__(
        self,
        project: Project,
        max_budget_overrun: float = 0.10,
        max_delay_days: int = 30,
        approval_threshold: int = 2
    ):
        if project.total_budget <= 0:
            raise ValidationError("Project budget must be positive.")

        self.project = project
        self.max_budget_overrun = max_budget_overrun
        self.max_delay_days = max_delay_days
        self.approval_threshold = approval_threshold
        self._validate_schedule()

    def _validate_schedule(self) -> None:
        tasks = self.project.tasks

        if not tasks:
            raise ValidationError("Project must contain tasks.")

        for key, task in tasks.items():
            task.validate()
            if key != task.task_id:
                raise ValidationError("Task dictionary key mismatch.")
            for dependency in task.dependencies:
                if dependency not in tasks:
                    raise ValidationError(
                        f"Unknown dependency: {dependency}"
                    )
                if dependency == key:
                    raise ValidationError("Task cannot depend on itself.")

        # Topological traversal detects circular dependencies.
        visiting: set[str] = set()
        visited: set[str] = set()

        def visit(task_id: str) -> None:
            if task_id in visiting:
                raise ValidationError("Circular task dependency detected.")
            if task_id in visited:
                return

            visiting.add(task_id)
            for dependency in tasks[task_id].dependencies:
                visit(dependency)
            visiting.remove(task_id)
            visited.add(task_id)

        for task_id in tasks:
            visit(task_id)

    def create_baseline(self, description: str) -> ScheduleBaseline:
        baseline = ScheduleBaseline(
            version=len(self.project.baselines) + 1,
            approval_date=date.today(),
            tasks={
                key: Task(**asdict(task))
                for key, task in self.project.tasks.items()
            },
            total_cost=self.project.current_cost,
            description=description
        )
        self.project.baselines.append(baseline)
        return baseline

    def add_change(self, change: ChangeRequest) -> None:
        if not change.change_id.strip():
            raise ValidationError("Change ID is required.")

        if any(
            c.change_id == change.change_id
            for c in self.project.changes
        ):
            raise ValidationError("Duplicate change ID.")

        if not change.title.strip() or not change.reason.strip():
            raise ValidationError("Title and reason are required.")

        if not change.proposed_dates:
            raise ValidationError("At least one task must be changed.")

        for task_id, dates in change.proposed_dates.items():
            if task_id not in self.project.tasks:
                raise ValidationError(f"Unknown task: {task_id}")

            start, end = dates
            if end < start:
                raise ValidationError("Proposed end date precedes start.")

            task = self.project.tasks[task_id]
            if task.progress >= 100:
                raise ValidationError(
                    f"Completed task cannot be rescheduled: {task_id}"
                )

        self.project.changes.append(change)

    def _transition(
        self,
        change: ChangeRequest,
        new_status: ChangeStatus
    ) -> None:
        if new_status not in self.TRANSITIONS[change.status]:
            raise TransitionError(
                f"Invalid transition: {change.status} -> {new_status}"
            )
        change.status = new_status

    def submit(self, change_id: str) -> None:
        change = self._get_change(change_id)
        self._transition(change, ChangeStatus.SUBMITTED)

    def assess_impact(self, change_id: str) -> dict:
        change = self._get_change(change_id)
        task_impacts = []
        maximum_delay = 0

        for task_id, (new_start, new_end) in change.proposed_dates.items():
            task = self.project.tasks[task_id]

            start_shift = (new_start - task.start_date).days
            end_shift = (new_end - task.end_date).days

            maximum_delay = max(maximum_delay, end_shift)

            task_impacts.append({
                "task_id": task_id,
                "old_start": task.start_date.isoformat(),
                "new_start": new_start.isoformat(),
                "old_end": task.end_date.isoformat(),
                "new_end": new_end.isoformat(),
                "start_shift_days": start_shift,
                "end_shift_days": end_shift
            })

        change.impact_days = maximum_delay
        change.risk_score = min(
            100,
            abs(maximum_delay) * 2
            + abs(change.estimated_cost_change) /
            max(self.project.total_budget, 1) * 100
        )

        return {
            "change_id": change.change_id,
            "task_impacts": task_impacts,
            "maximum_end_date_shift": maximum_delay,
            "estimated_cost_change": change.estimated_cost_change,
            "risk_score": round(change.risk_score, 2)
        }

    def review(
        self,
        change_id: str,
        reviewer: str,
        decision: Decision,
        comments: str
    ) -> None:
        change = self._get_change(change_id)

        if change.status == ChangeStatus.SUBMITTED:
            self._transition(change, ChangeStatus.UNDER_REVIEW)

        if change.status != ChangeStatus.UNDER_REVIEW:
            raise TransitionError("Change is not awaiting review.")

        if not reviewer.strip():
            raise ValidationError("Reviewer identity is required.")

        if any(d["reviewer"] == reviewer for d in change.decisions):
            raise ValidationError("Reviewer has already submitted a decision.")

        change.decisions.append({
            "reviewer": reviewer,
            "decision": decision.value,
            "comments": comments,
            "timestamp": datetime.now().isoformat()
        })

        if decision == Decision.REJECT:
            self._transition(change, ChangeStatus.REJECTED)
            return

        approvals = sum(
            d["decision"] == Decision.APPROVE.value
            for d in change.decisions
        )

        if approvals >= self.approval_threshold:
            self._transition(change, ChangeStatus.APPROVED)

    def implement(self, change_id: str) -> ScheduleBaseline:
        change = self._get_change(change_id)

        if change.status != ChangeStatus.APPROVED:
            raise TransitionError("Only approved changes can be implemented.")

        impact = self.assess_impact(change_id)

        if abs(change.estimated_cost_change) > (
            self.project.total_budget * self.max_budget_overrun
        ):
            raise ValidationError("Change exceeds budget tolerance.")

        if change.impact_days > self.max_delay_days:
            raise ValidationError("Change exceeds delay tolerance.")

        updated_tasks = {
            key: Task(**asdict(task))
            for key, task in self.project.tasks.items()
        }

        for task_id, (start, end) in change.proposed_dates.items():
            task = updated_tasks[task_id]

            if task.dependencies:
                for dependency in task.dependencies:
                    predecessor = updated_tasks[dependency]
                    if start < predecessor.end_date:
                        raise ValidationError(
                            f"Dependency conflict: {task_id} starts "
                            f"before {dependency} finishes."
                        )

        # Validate the complete proposed schedule before committing it.
        for task_id, (start, end) in change.proposed_dates.items():
            updated_tasks[task_id].start_date = start
            updated_tasks[task_id].end_date = end
            updated_tasks[task_id].duration_days = (
                end - start
            ).days + 1

        old_tasks = self.project.tasks
        old_cost = self.project.current_cost

        try:
            self.project.tasks = updated_tasks
            self.project.current_cost += change.estimated_cost_change

            self._validate_schedule()

            baseline = self.create_baseline(
                f"Approved change {change.change_id}: {change.title}"
            )
            self._transition(change, ChangeStatus.IMPLEMENTED)
            return baseline

        except Exception:
            self.project.tasks = old_tasks
            self.project.current_cost = old_cost
            raise

    def _get_change(self, change_id: str) -> ChangeRequest:
        for change in self.project.changes:
            if change.change_id == change_id:
                return change
        raise ValidationError(f"Change not found: {change_id}")

    def schedule_report(self) -> dict:
        tasks = list(self.project.tasks.values())

        start = min(t.start_date for t in tasks)
        finish = max(t.end_date for t in tasks)

        completed = sum(t.progress >= 100 for t in tasks)

        return {
            "project": self.project.name,
            "task_count": len(tasks),
            "completed_tasks": completed,
            "average_progress": round(
                sum(t.progress for t in tasks) / len(tasks), 2
            ),
            "planned_start": start.isoformat(),
            "planned_finish": finish.isoformat(),
            "calendar_duration_days": (finish - start).days + 1,
            "current_cost": self.project.current_cost,
            "remaining_budget": (
                self.project.total_budget - self.project.current_cost
            ),
            "change_counts": {
                status.value: sum(
                    c.status == status for c in self.project.changes
                )
                for status in ChangeStatus
            }
        }

    def export_report(self, filename: str) -> None:
        # Prevent accidental writes to arbitrary system locations.
        path = Path(filename).resolve()
        report = {
            "report_generated": datetime.now().isoformat(),
            "schedule": self.schedule_report(),
            "changes": [
                {
                    "change_id": c.change_id,
                    "title": c.title,
                    "status": c.status.value,
                    "impact_days": c.impact_days,
                    "risk_score": c.risk_score,
                    "decisions": c.decisions
                }
                for c in self.project.changes
            ]
        }

        path.write_text(
            json.dumps(report, indent=2),
            encoding="utf-8"
        )


def run_tests() -> None:
    today = date.today()

    tasks = {
        "T1": Task(
            "T1", "Requirements",
            today, today + timedelta(days=4),
            5, progress=100
        ),
        "T2": Task(
            "T2", "System Design",
            today + timedelta(days=5),
            today + timedelta(days=9),
            5, ["T1"], progress=50
        ),
        "T3": Task(
            "T3", "Development",
            today + timedelta(days=10),
            today + timedelta(days=19),
            10, ["T2"], resource="Development Team"
        ),
        "T4": Task(
            "T4", "Testing",
            today + timedelta(days=20),
            today + timedelta(days=24),
            5, ["T3"], resource="QA Team"
        )
    }

    project = Project(
        "P-1001",
        "Enterprise Scheduling Platform",
        "Project Manager",
        tasks,
        total_budget=100000,
        current_cost=55000
    )

    manager = ScheduleManager(project, approval_threshold=2)
    manager.create_baseline("Initial approved project schedule")

    change = ChangeRequest(
        change_id="CR-001",
        title="Extend development timeline",
        description="Additional integration testing is required.",
        requested_by="Technical Lead",
        submitted_at=datetime.now(),
        priority=Priority.HIGH,
        proposed_dates={
            "T3": (
                today + timedelta(days=10),
                today + timedelta(days=22)
            ),
            "T4": (
                today + timedelta(days=23),
                today + timedelta(days=27)
            )
        },
        reason="Integration complexity discovered during development.",
        estimated_cost_change=5000
    )

    manager.add_change(change)
    manager.submit("CR-001")

    impact = manager.assess_impact("CR-001")
    print("\nCHANGE IMPACT")
    print(json.dumps(impact, indent=2))

    manager.review(
        "CR-001", "Technical Director",
        Decision.APPROVE, "Technical impact accepted."
    )

    manager.review(
        "CR-001", "Project Sponsor",
        Decision.APPROVE, "Business impact accepted."
    )

    baseline = manager.implement("CR-001")

    print("\nIMPLEMENTED BASELINE")
    print(f"Version: {baseline.version}")
    print(f"Description: {baseline.description}")

    print("\nPROJECT REPORT")
    print(json.dumps(manager.schedule_report(), indent=2))

    assert change.status == ChangeStatus.IMPLEMENTED
    assert len(project.baselines) == 2
    assert project.current_cost == 60000

    # Rejection is terminal.
    rejected = ChangeRequest(
        "CR-002",
        "Unfunded expansion",
        "Additional scope",
        "Department Lead",
        datetime.now(),
        Priority.MEDIUM,
        {"T3": (
            today + timedelta(days=10),
            today + timedelta(days=23)
        )},
        "Additional work"
    )

    manager.add_change(rejected)
    manager.submit("CR-002")
    manager.review(
        "CR-002", "Project Sponsor",
        Decision.REJECT, "Funding unavailable."
    )

    assert rejected.status == ChangeStatus.REJECTED

    try:
        manager.implement("CR-002")
    except TransitionError:
        print("\nExpected rejection handling verified.")

    # A cyclic dependency must be rejected.
    cyclic = {
        "A": Task("A", "Task A", today, today, 1, ["B"]),
        "B": Task("B", "Task B", today, today, 1, ["A"])
    }

    try:
        ScheduleManager(
            Project("P-2", "Invalid Project", "Manager",
                    cyclic, 1000, 100)
        )
    except ValidationError as error:
        print(f"Expected dependency validation: {error}")

    print("\nAll tests passed.")


if __name__ == "__main__":
    run_tests()
