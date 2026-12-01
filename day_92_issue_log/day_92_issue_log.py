#!/usr/bin/env python3
"""
Issue Log Management System

Records, assigns, prioritizes, tracks, resolves, and audits project issues.
Uses only the Python standard library.
"""

from __future__ import annotations

import json
import logging
import re
import tempfile
from dataclasses import asdict, dataclass, field
from datetime import datetime, timedelta, timezone
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s | %(levelname)s | %(message)s"
)
logger = logging.getLogger("issue_log")


# ---------------------------------------------------------
# Domain types
# ---------------------------------------------------------

class IssueStatus(str, Enum):
    OPEN = "OPEN"
    IN_PROGRESS = "IN_PROGRESS"
    BLOCKED = "BLOCKED"
    RESOLVED = "RESOLVED"
    CLOSED = "CLOSED"
    REOPENED = "REOPENED"


class Priority(str, Enum):
    CRITICAL = "CRITICAL"
    HIGH = "HIGH"
    MEDIUM = "MEDIUM"
    LOW = "LOW"


class Severity(str, Enum):
    CRITICAL = "CRITICAL"
    MAJOR = "MAJOR"
    MINOR = "MINOR"
    TRIVIAL = "TRIVIAL"


class IssueCategory(str, Enum):
    BUG = "BUG"
    SECURITY = "SECURITY"
    PERFORMANCE = "PERFORMANCE"
    INFRASTRUCTURE = "INFRASTRUCTURE"
    REQUIREMENT = "REQUIREMENT"
    DOCUMENTATION = "DOCUMENTATION"
    OTHER = "OTHER"


class IssueError(Exception):
    """Base exception for issue management."""


class IssueNotFoundError(IssueError):
    pass


class InvalidTransitionError(IssueError):
    pass


class ValidationError(IssueError):
    pass


# ---------------------------------------------------------
# Utility functions
# ---------------------------------------------------------

def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def validate_text(value: str, field_name: str, maximum: int) -> str:
    if not isinstance(value, str):
        raise ValidationError(f"{field_name} must be a string")

    value = value.strip()

    if not value:
        raise ValidationError(f"{field_name} cannot be empty")

    if len(value) > maximum:
        raise ValidationError(
            f"{field_name} exceeds {maximum} characters"
        )

    return value


def validate_email(email: str) -> str:
    email = validate_text(email, "Email", 254)

    if not re.fullmatch(
        r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}",
        email
    ):
        raise ValidationError("Invalid email address")

    return email.lower()


# ---------------------------------------------------------
# Data models
# ---------------------------------------------------------

@dataclass
class IssueComment:
    author: str
    message: str
    created_at: str = field(
        default_factory=lambda: utc_now().isoformat()
    )


@dataclass
class AuditEntry:
    actor: str
    action: str
    old_value: Optional[str]
    new_value: Optional[str]
    timestamp: str = field(
        default_factory=lambda: utc_now().isoformat()
    )


@dataclass
class Issue:
    issue_id: int
    title: str
    description: str
    category: IssueCategory
    priority: Priority
    severity: Severity
    reporter: str
    assignee: Optional[str] = None
    status: IssueStatus = IssueStatus.OPEN
    project: str = "GENERAL"
    due_at: Optional[str] = None
    created_at: str = field(
        default_factory=lambda: utc_now().isoformat()
    )
    updated_at: str = field(
        default_factory=lambda: utc_now().isoformat()
    )
    resolved_at: Optional[str] = None
    closed_at: Optional[str] = None
    comments: list[IssueComment] = field(default_factory=list)
    history: list[AuditEntry] = field(default_factory=list)
    tags: set[str] = field(default_factory=set)
    version: int = 1

    def overdue(self) -> bool:
        if self.status in {
            IssueStatus.RESOLVED,
            IssueStatus.CLOSED
        }:
            return False

        if not self.due_at:
            return False

        return utc_now() > datetime.fromisoformat(self.due_at)

    def age_in_days(self) -> int:
        created = datetime.fromisoformat(self.created_at)
        return max(0, (utc_now() - created).days)


# ---------------------------------------------------------
# Issue management service
# ---------------------------------------------------------

class IssueLog:
    ALLOWED_TRANSITIONS = {
        IssueStatus.OPEN: {
            IssueStatus.IN_PROGRESS,
            IssueStatus.BLOCKED,
            IssueStatus.CLOSED,
        },
        IssueStatus.IN_PROGRESS: {
            IssueStatus.BLOCKED,
            IssueStatus.RESOLVED,
            IssueStatus.OPEN,
        },
        IssueStatus.BLOCKED: {
            IssueStatus.IN_PROGRESS,
            IssueStatus.OPEN,
            IssueStatus.CLOSED,
        },
        IssueStatus.RESOLVED: {
            IssueStatus.CLOSED,
            IssueStatus.REOPENED,
        },
        IssueStatus.CLOSED: {
            IssueStatus.REOPENED,
        },
        IssueStatus.REOPENED: {
            IssueStatus.IN_PROGRESS,
            IssueStatus.BLOCKED,
            IssueStatus.CLOSED,
        },
    }

    def __init__(self):
        self._issues: dict[int, Issue] = {}
        self._next_id = 1

    def create_issue(
        self,
        title: str,
        description: str,
        category: IssueCategory,
        priority: Priority,
        severity: Severity,
        reporter: str,
        assignee: Optional[str] = None,
        project: str = "GENERAL",
        due_in_days: Optional[int] = None,
        tags: Optional[set[str]] = None
    ) -> Issue:

        title = validate_text(title, "Title", 200)
        description = validate_text(
            description, "Description", 5000
        )
        reporter = validate_email(reporter)

        if assignee:
            assignee = validate_email(assignee)

        project = validate_text(project, "Project", 100)

        if due_in_days is not None:
            if not isinstance(due_in_days, int) or due_in_days < 0:
                raise ValidationError(
                    "Due days must be a non-negative integer"
                )

        issue_id = self._next_id

        due_at = None
        if due_in_days is not None:
            due_at = (
                utc_now() + timedelta(days=due_in_days)
            ).isoformat()

        issue = Issue(
            issue_id=issue_id,
            title=title,
            description=description,
            category=category,
            priority=priority,
            severity=severity,
            reporter=reporter,
            assignee=assignee,
            project=project,
            due_at=due_at,
            tags={
                validate_text(tag, "Tag", 50).lower()
                for tag in (tags or set())
            }
        )

        self._next_id += 1

        issue.history.append(
            AuditEntry(
                actor=reporter,
                action="ISSUE_CREATED",
                old_value=None,
                new_value=IssueStatus.OPEN.value
            )
        )

        self._issues[issue_id] = issue

        logger.info("Created issue %s", issue_id)

        return issue

    def get_issue(self, issue_id: int) -> Issue:
        issue = self._issues.get(issue_id)

        if issue is None:
            raise IssueNotFoundError(
                f"Issue {issue_id} does not exist"
            )

        return issue

    def assign_issue(
        self,
        issue_id: int,
        assignee: str,
        actor: str
    ) -> Issue:

        issue = self.get_issue(issue_id)

        assignee = validate_email(assignee)
        actor = validate_email(actor)

        previous = issue.assignee
        issue.assignee = assignee

        self._record(
            issue,
            actor,
            "ASSIGNED",
            previous,
            assignee
        )

        return issue

    def change_priority(
        self,
        issue_id: int,
        priority: Priority,
        actor: str
    ) -> Issue:

        issue = self.get_issue(issue_id)
        actor = validate_email(actor)

        previous = issue.priority
        issue.priority = priority

        self._record(
            issue,
            actor,
            "PRIORITY_CHANGED",
            previous.value,
            priority.value
        )

        return issue

    def transition(
        self,
        issue_id: int,
        new_status: IssueStatus,
        actor: str
    ) -> Issue:

        issue = self.get_issue(issue_id)
        actor = validate_email(actor)

        previous = issue.status

        if new_status not in self.ALLOWED_TRANSITIONS[previous]:
            raise InvalidTransitionError(
                f"Cannot transition from {previous.value} "
                f"to {new_status.value}"
            )

        if new_status == IssueStatus.RESOLVED:
            issue.resolved_at = utc_now().isoformat()

        elif new_status == IssueStatus.REOPENED:
            issue.resolved_at = None
            issue.closed_at = None

        elif new_status == IssueStatus.CLOSED:
            issue.closed_at = utc_now().isoformat()

        issue.status = new_status

        self._record(
            issue,
            actor,
            "STATUS_CHANGED",
            previous.value,
            new_status.value
        )

        return issue

    def add_comment(
        self,
        issue_id: int,
        author: str,
        message: str
    ) -> IssueComment:

        issue = self.get_issue(issue_id)

        author = validate_email(author)
        message = validate_text(message, "Comment", 3000)

        comment = IssueComment(author, message)
        issue.comments.append(comment)

        self._record(
            issue,
            author,
            "COMMENT_ADDED",
            None,
            message[:100]
        )

        return comment

    def add_tag(
        self,
        issue_id: int,
        tag: str,
        actor: str
    ) -> None:

        issue = self.get_issue(issue_id)
        tag = validate_text(tag, "Tag", 50).lower()

        if tag in issue.tags:
            return

        issue.tags.add(tag)

        self._record(
            issue,
            validate_email(actor),
            "TAG_ADDED",
            None,
            tag
        )

    def _record(
        self,
        issue: Issue,
        actor: str,
        action: str,
        old_value: Optional[str],
        new_value: Optional[str]
    ) -> None:

        issue.updated_at = utc_now().isoformat()
        issue.version += 1

        issue.history.append(
            AuditEntry(
                actor=actor,
                action=action,
                old_value=old_value,
                new_value=new_value
            )
        )

    # -----------------------------------------------------
    # Searching and reporting
    # -----------------------------------------------------

    def search(
        self,
        status: Optional[IssueStatus] = None,
        priority: Optional[Priority] = None,
        category: Optional[IssueCategory] = None,
        assignee: Optional[str] = None,
        project: Optional[str] = None,
        overdue_only: bool = False,
        keyword: Optional[str] = None
    ) -> list[Issue]:

        results = list(self._issues.values())

        if status:
            results = [
                i for i in results if i.status == status
            ]

        if priority:
            results = [
                i for i in results if i.priority == priority
            ]

        if category:
            results = [
                i for i in results if i.category == category
            ]

        if assignee:
            email = validate_email(assignee)
            results = [
                i for i in results if i.assignee == email
            ]

        if project:
            results = [
                i for i in results if i.project == project
            ]

        if overdue_only:
            results = [i for i in results if i.overdue()]

        if keyword:
            keyword = validate_text(keyword, "Keyword", 100).lower()

            results = [
                i for i in results
                if keyword in i.title.lower()
                or keyword in i.description.lower()
            ]

        return sorted(
            results,
            key=lambda i: (
                list(Priority).index(i.priority),
                i.created_at
            )
        )

    def dashboard(self) -> dict:
        issues = list(self._issues.values())

        return {
            "total": len(issues),
            "by_status": {
                status.value: sum(
                    i.status == status for i in issues
                )
                for status in IssueStatus
            },
            "by_priority": {
                priority.value: sum(
                    i.priority == priority for i in issues
                )
                for priority in Priority
            },
            "overdue": sum(i.overdue() for i in issues),
            "unassigned": sum(
                i.assignee is None for i in issues
            ),
            "average_age_days": (
                round(
                    sum(i.age_in_days() for i in issues)
                    / len(issues), 2
                )
                if issues else 0
            )
        }

    # -----------------------------------------------------
    # Persistence
    # -----------------------------------------------------

    @staticmethod
    def _serialize(issue: Issue) -> dict:
        data = asdict(issue)

        for field_name in (
            "category",
            "priority",
            "severity",
            "status"
        ):
            data[field_name] = getattr(
                issue, field_name
            ).value

        data["tags"] = sorted(issue.tags)

        return data

    def save(self, filename: str) -> None:
        path = Path(filename)
        path.parent.mkdir(parents=True, exist_ok=True)

        data = {
            "schema_version": 1,
            "next_id": self._next_id,
            "issues": [
                self._serialize(issue)
                for issue in self._issues.values()
            ]
        }

        # Atomic replacement prevents a partially written JSON file.
        with tempfile.NamedTemporaryFile(
            mode="w",
            encoding="utf-8",
            dir=path.parent,
            delete=False
        ) as temporary:

            json.dump(data, temporary, indent=2)
            temporary.flush()

            import os
            os.fsync(temporary.fileno())
            temporary_path = Path(temporary.name)

        temporary_path.replace(path)

    def load(self, filename: str) -> None:
        path = Path(filename)

        with path.open("r", encoding="utf-8") as file:
            data = json.load(file)

        if data.get("schema_version") != 1:
            raise ValidationError("Unsupported data schema")

        restored: dict[int, Issue] = {}

        for item in data.get("issues", []):
            issue = Issue(
                issue_id=int(item["issue_id"]),
                title=validate_text(item["title"], "Title", 200),
                description=validate_text(
                    item["description"], "Description", 5000
                ),
                category=IssueCategory(item["category"]),
                priority=Priority(item["priority"]),
                severity=Severity(item["severity"]),
                reporter=validate_email(item["reporter"]),
                assignee=item["assignee"],
                status=IssueStatus(item["status"]),
                project=item["project"],
                due_at=item["due_at"],
                created_at=item["created_at"],
                updated_at=item["updated_at"],
                resolved_at=item["resolved_at"],
                closed_at=item["closed_at"],
                comments=[
                    IssueComment(**c)
                    for c in item["comments"]
                ],
                history=[
                    AuditEntry(**h)
                    for h in item["history"]
                ],
                tags=set(item["tags"]),
                version=item["version"]
            )

            if issue.issue_id in restored:
                raise ValidationError("Duplicate issue ID")

            restored[issue.issue_id] = issue

        next_id = int(data["next_id"])

        if next_id <= max(restored, default=0):
            raise ValidationError("Invalid next issue ID")

        self._issues = restored
        self._next_id = next_id

        logger.info("Loaded %d issues", len(restored))


# ---------------------------------------------------------
# Demonstration and automated assertions
# ---------------------------------------------------------

def main() -> None:
    manager = IssueLog()

    reporter = "manager@example.com"
    developer = "developer@example.com"
    security_officer = "security@example.com"

    issue1 = manager.create_issue(
        title="Authentication service exposes sensitive errors",
        description=(
            "The authentication endpoint returns internal "
            "exception details to unauthenticated users."
        ),
        category=IssueCategory.SECURITY,
        priority=Priority.CRITICAL,
        severity=Severity.CRITICAL,
        reporter=reporter,
        assignee=developer,
        project="SECURITY_PLATFORM",
        due_in_days=2,
        tags={"authentication", "api", "security"}
    )

    issue2 = manager.create_issue(
        title="Dashboard response time is excessive",
        description="Dashboard requests exceed the expected latency.",
        category=IssueCategory.PERFORMANCE,
        priority=Priority.HIGH,
        severity=Severity.MAJOR,
        reporter=reporter,
        project="ANALYTICS"
    )

    manager.add_comment(
        issue1.issue_id,
        security_officer,
        "Reproduction confirmed. Internal stack traces are exposed."
    )

    manager.transition(
        issue1.issue_id,
        IssueStatus.IN_PROGRESS,
        developer
    )

    manager.change_priority(
        issue2.issue_id,
        Priority.MEDIUM,
        reporter
    )

    manager.assign_issue(
        issue2.issue_id,
        developer,
        reporter
    )

    manager.transition(
        issue1.issue_id,
        IssueStatus.RESOLVED,
        developer
    )

    manager.transition(
        issue1.issue_id,
        IssueStatus.CLOSED,
        reporter
    )

    manager.transition(
        issue1.issue_id,
        IssueStatus.REOPENED,
        security_officer
    )

    print("\nISSUE DASHBOARD")
    print(json.dumps(manager.dashboard(), indent=2))

    print("\nOPEN SECURITY ISSUES")

    for issue in manager.search(
        status=IssueStatus.REOPENED,
        category=IssueCategory.SECURITY
    ):
        print(
            issue.issue_id,
            issue.title,
            issue.status.value,
            issue.priority.value
        )

    print("\nAUDIT HISTORY")

    for entry in issue1.history:
        print(
            entry.timestamp,
            entry.actor,
            entry.action,
            entry.old_value,
            "->",
            entry.new_value
        )

    # Validate invalid state transitions.
    try:
        manager.transition(
            issue2.issue_id,
            IssueStatus.RESOLVED,
            reporter
        )
    except InvalidTransitionError as error:
        print("\nExpected transition rejection:", error)

    # Validate missing records.
    try:
        manager.get_issue(9999)
    except IssueNotFoundError as error:
        print("Expected missing issue rejection:", error)

    # Validate persistence and restoration.
    with tempfile.TemporaryDirectory() as directory:
        filename = str(Path(directory) / "issues.json")

        manager.save(filename)

        restored = IssueLog()
        restored.load(filename)

        assert len(restored.search()) == 2
        assert restored.get_issue(1).status == IssueStatus.REOPENED
        assert restored.get_issue(1).version == issue1.version

        print("\nPersistence verification passed.")

    # Validate required workflow behavior.
    assert issue1.status == IssueStatus.REOPENED
    assert issue2.assignee == developer
    assert len(issue1.comments) == 1
    assert len(issue1.history) >= 4

    print("All issue management assertions passed.")


if __name__ == "__main__":
    main()
