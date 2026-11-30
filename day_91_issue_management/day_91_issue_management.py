from __future__ import annotations

import json
import logging
from dataclasses import asdict, dataclass, field
from datetime import datetime, timezone, timedelta
from enum import Enum
from pathlib import Path
from typing import Optional
from collections import Counter


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)
logger = logging.getLogger("issue_management")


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


class IssueType(str, Enum):
    BUG = "BUG"
    TASK = "TASK"
    RISK = "RISK"
    DEPENDENCY = "DEPENDENCY"
    CHANGE = "CHANGE"
    INCIDENT = "INCIDENT"


class Role(str, Enum):
    REPORTER = "REPORTER"
    DEVELOPER = "DEVELOPER"
    MANAGER = "MANAGER"
    ADMIN = "ADMIN"


class IssueError(Exception):
    pass


class ValidationError(IssueError):
    pass


class TransitionError(IssueError):
    pass


class AuthorizationError(IssueError):
    pass


class ConcurrencyError(IssueError):
    pass


@dataclass
class User:
    user_id: str
    name: str
    role: Role
    active: bool = True


@dataclass
class Comment:
    comment_id: int
    author_id: str
    message: str
    created_at: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
    )


@dataclass
class AuditEntry:
    action: str
    actor_id: str
    old_status: Optional[str]
    new_status: Optional[str]
    timestamp: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
    )


@dataclass
class Issue:
    issue_id: int
    title: str
    description: str
    issue_type: IssueType
    priority: Priority
    reporter_id: str
    assignee_id: Optional[str] = None
    status: IssueStatus = IssueStatus.OPEN
    due_date: Optional[datetime] = None
    dependencies: set[int] = field(default_factory=set)
    labels: set[str] = field(default_factory=set)
    comments: list[Comment] = field(default_factory=list)
    audit_log: list[AuditEntry] = field(default_factory=list)
    created_at: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
    )
    updated_at: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
    )
    resolved_at: Optional[datetime] = None
    version: int = 1


ALLOWED_TRANSITIONS = {
    IssueStatus.OPEN: {
        IssueStatus.IN_PROGRESS,
        IssueStatus.BLOCKED,
        IssueStatus.CLOSED
    },
    IssueStatus.IN_PROGRESS: {
        IssueStatus.BLOCKED,
        IssueStatus.RESOLVED,
        IssueStatus.OPEN
    },
    IssueStatus.BLOCKED: {
        IssueStatus.IN_PROGRESS,
        IssueStatus.OPEN,
        IssueStatus.CLOSED
    },
    IssueStatus.RESOLVED: {
        IssueStatus.CLOSED,
        IssueStatus.REOPENED
    },
    IssueStatus.CLOSED: {
        IssueStatus.REOPENED
    },
    IssueStatus.REOPENED: {
        IssueStatus.IN_PROGRESS,
        IssueStatus.BLOCKED,
        IssueStatus.CLOSED
    }
}


@dataclass
class IssueManagementSystem:
    users: dict[str, User] = field(default_factory=dict)
    issues: dict[int, Issue] = field(default_factory=dict)
    next_issue_id: int = 1
    next_comment_id: int = 1

    def register_user(self, user: User) -> None:
        if not user.user_id or not user.name.strip():
            raise ValidationError("Invalid user details.")

        if user.user_id in self.users:
            raise ValidationError("User already exists.")

        self.users[user.user_id] = user

    def _get_user(self, user_id: str) -> User:
        user = self.users.get(user_id)

        if user is None or not user.active:
            raise AuthorizationError("User is unavailable.")

        return user

    def _get_issue(self, issue_id: int) -> Issue:
        issue = self.issues.get(issue_id)

        if issue is None:
            raise ValidationError(f"Issue {issue_id} does not exist.")

        return issue

    def _record(
        self,
        issue: Issue,
        actor_id: str,
        action: str,
        old_status: Optional[IssueStatus],
        new_status: Optional[IssueStatus]
    ) -> None:
        issue.audit_log.append(
            AuditEntry(
                action=action,
                actor_id=actor_id,
                old_status=old_status.value if old_status else None,
                new_status=new_status.value if new_status else None
            )
        )
        issue.updated_at = datetime.now(timezone.utc)
        issue.version += 1

    def create_issue(
        self,
        actor_id: str,
        title: str,
        description: str,
        issue_type: IssueType,
        priority: Priority,
        due_date: Optional[datetime] = None,
        labels: Optional[set[str]] = None
    ) -> Issue:

        self._get_user(actor_id)

        if not title.strip():
            raise ValidationError("Issue title cannot be empty.")

        if not description.strip():
            raise ValidationError("Description cannot be empty.")

        if len(title) > 200:
            raise ValidationError("Title exceeds 200 characters.")

        if due_date and due_date.tzinfo is None:
            raise ValidationError("Due date must include a timezone.")

        issue = Issue(
            issue_id=self.next_issue_id,
            title=title.strip(),
            description=description.strip(),
            issue_type=issue_type,
            priority=priority,
            reporter_id=actor_id,
            due_date=due_date,
            labels=labels or set()
        )

        self.next_issue_id += 1
        self.issues[issue.issue_id] = issue

        self._record(issue, actor_id, "CREATED", None, issue.status)

        logger.info("Created issue %s", issue.issue_id)
        return issue

    def assign_issue(
        self,
        actor_id: str,
        issue_id: int,
        assignee_id: str,
        expected_version: Optional[int] = None
    ) -> Issue:

        actor = self._get_user(actor_id)
        issue = self._get_issue(issue_id)
        assignee = self._get_user(assignee_id)

        if actor.role not in {Role.MANAGER, Role.ADMIN}:
            raise AuthorizationError("Assignment requires manager privileges.")

        if expected_version is not None and issue.version != expected_version:
            raise ConcurrencyError("Issue was modified by another operation.")

        if issue.status in {IssueStatus.CLOSED, IssueStatus.RESOLVED}:
            raise TransitionError("Cannot assign a completed issue.")

        if assignee.role not in {Role.DEVELOPER, Role.MANAGER}:
            raise ValidationError("Assignee is not eligible.")

        issue.assignee_id = assignee_id

        self._record(
            issue, actor_id, "ASSIGNED", issue.status, issue.status
        )
        return issue

    def add_dependency(
        self,
        actor_id: str,
        issue_id: int,
        dependency_id: int
    ) -> None:

        self._get_user(actor_id)
        issue = self._get_issue(issue_id)
        self._get_issue(dependency_id)

        if issue_id == dependency_id:
            raise ValidationError("An issue cannot depend on itself.")

        if dependency_id in issue.dependencies:
            return

        # Prevent circular dependency chains.
        def reaches(current: int, target: int, visited: set[int]) -> bool:
            if current == target:
                return True

            if current in visited:
                return False

            visited.add(current)

            return any(
                reaches(child, target, visited)
                for child in self._get_issue(current).dependencies
            )

        if reaches(dependency_id, issue_id, set()):
            raise ValidationError("Circular dependency detected.")

        issue.dependencies.add(dependency_id)

        self._record(
            issue, actor_id, "DEPENDENCY_ADDED",
            issue.status, issue.status
        )

    def transition(
        self,
        actor_id: str,
        issue_id: int,
        new_status: IssueStatus,
        expected_version: Optional[int] = None
    ) -> Issue:

        self._get_user(actor_id)
        issue = self._get_issue(issue_id)

        if expected_version is not None and issue.version != expected_version:
            raise ConcurrencyError("Stale issue version.")

        if new_status not in ALLOWED_TRANSITIONS[issue.status]:
            raise TransitionError(
                f"Invalid transition: {issue.status.value} "
                f"to {new_status.value}"
            )

        if new_status == IssueStatus.IN_PROGRESS:
            if not issue.assignee_id:
                raise ValidationError("An assignee is required.")

            unresolved = [
                dependency_id
                for dependency_id in issue.dependencies
                if self._get_issue(dependency_id).status
                not in {IssueStatus.RESOLVED, IssueStatus.CLOSED}
            ]

            if unresolved:
                raise ValidationError(
                    f"Unresolved dependencies: {unresolved}"
                )

        old_status = issue.status
        issue.status = new_status

        if new_status == IssueStatus.RESOLVED:
            issue.resolved_at = datetime.now(timezone.utc)

        if new_status == IssueStatus.REOPENED:
            issue.resolved_at = None

        self._record(
            issue, actor_id, "STATUS_CHANGED",
            old_status, new_status
        )

        logger.info(
            "Issue %s transitioned from %s to %s",
            issue_id, old_status.value, new_status.value
        )

        return issue

    def add_comment(
        self,
        actor_id: str,
        issue_id: int,
        message: str
    ) -> Comment:

        self._get_user(actor_id)
        issue = self._get_issue(issue_id)

        message = message.strip()

        if not message or len(message) > 5000:
            raise ValidationError("Invalid comment length.")

        if issue.status == IssueStatus.CLOSED:
            raise TransitionError("Cannot comment on a closed issue.")

        comment = Comment(
            comment_id=self.next_comment_id,
            author_id=actor_id,
            message=message
        )

        self.next_comment_id += 1
        issue.comments.append(comment)

        self._record(
            issue, actor_id, "COMMENT_ADDED",
            issue.status, issue.status
        )

        return comment

    def close_issue(self, actor_id: str, issue_id: int) -> Issue:
        return self.transition(
            actor_id, issue_id, IssueStatus.CLOSED
        )

    def reopen_issue(self, actor_id: str, issue_id: int) -> Issue:
        return self.transition(
            actor_id, issue_id, IssueStatus.REOPENED
        )

    def overdue_issues(self) -> list[Issue]:
        now = datetime.now(timezone.utc)

        return [
            issue
            for issue in self.issues.values()
            if issue.due_date
            and issue.due_date < now
            and issue.status not in {
                IssueStatus.RESOLVED,
                IssueStatus.CLOSED
            }
        ]

    def report(self) -> dict:
        status_counts = Counter(
            issue.status.value for issue in self.issues.values()
        )

        priority_counts = Counter(
            issue.priority.value for issue in self.issues.values()
        )

        return {
            "total_issues": len(self.issues),
            "status_distribution": dict(status_counts),
            "priority_distribution": dict(priority_counts),
            "overdue_count": len(self.overdue_issues()),
            "unassigned_count": sum(
                issue.assignee_id is None
                for issue in self.issues.values()
                if issue.status not in {
                    IssueStatus.CLOSED,
                    IssueStatus.RESOLVED
                }
            )
        }

    def export_json(self, filename: str) -> None:
        data = []

        for issue in self.issues.values():
            record = asdict(issue)
            record["status"] = issue.status.value
            record["priority"] = issue.priority.value
            record["issue_type"] = issue.issue_type.value
            record["created_at"] = issue.created_at.isoformat()
            record["updated_at"] = issue.updated_at.isoformat()
            record["resolved_at"] = (
                issue.resolved_at.isoformat()
                if issue.resolved_at else None
            )
            record["due_date"] = (
                issue.due_date.isoformat()
                if issue.due_date else None
            )
            record["dependencies"] = sorted(issue.dependencies)
            data.append(record)

        # Use a temporary file and atomic replacement.
        destination = Path(filename)
        temporary = destination.with_suffix(destination.suffix + ".tmp")

        try:
            temporary.write_text(
                json.dumps(data, indent=2, default=str),
                encoding="utf-8"
            )
            temporary.replace(destination)
        except OSError:
            temporary.unlink(missing_ok=True)
            raise


def demonstrate() -> None:
    system = IssueManagementSystem()

    system.register_user(
        User("U001", "Project Manager", Role.MANAGER)
    )
    system.register_user(
        User("U002", "Developer One", Role.DEVELOPER)
    )
    system.register_user(
        User("U003", "Project Reporter", Role.REPORTER)
    )

    first = system.create_issue(
        actor_id="U003",
        title="Database connection failure",
        description="Application cannot connect to PostgreSQL.",
        issue_type=IssueType.BUG,
        priority=Priority.CRITICAL,
        labels={"database", "production"}
    )

    second = system.create_issue(
        actor_id="U003",
        title="Improve database monitoring",
        description="Introduce connection health monitoring.",
        issue_type=IssueType.TASK,
        priority=Priority.MEDIUM
    )

    system.assign_issue("U001", first.issue_id, "U002")
    system.assign_issue("U001", second.issue_id, "U002")

    system.add_dependency(
        "U001", second.issue_id, first.issue_id
    )

    system.transition(
        "U002", first.issue_id, IssueStatus.IN_PROGRESS
    )

    system.add_comment(
        "U002", first.issue_id,
        "Investigating connection pool configuration."
    )

    system.transition(
        "U002", first.issue_id, IssueStatus.RESOLVED
    )

    system.transition(
        "U002", first.issue_id, IssueStatus.CLOSED
    )

    system.transition(
        "U002", second.issue_id, IssueStatus.IN_PROGRESS
    )

    system.transition(
        "U002", second.issue_id, IssueStatus.RESOLVED
    )

    print("\nISSUE MANAGEMENT REPORT")
    print(json.dumps(system.report(), indent=2))

    print("\nISSUE DETAILS")

    for issue in system.issues.values():
        print(
            issue.issue_id,
            issue.title,
            issue.status.value,
            issue.priority.value,
            "Version:", issue.version
        )

    try:
        system.transition(
            "U002", second.issue_id, IssueStatus.OPEN
        )
    except TransitionError as error:
        print("\nExpected validation failure:", error)

    try:
        system.assign_issue(
            "U001",
            second.issue_id,
            "U002",
            expected_version=1
        )
    except ConcurrencyError as error:
        print("Expected concurrency failure:", error)

    system.export_json("issue_management_export.json")


if __name__ == "__main__":
    demonstrate()
