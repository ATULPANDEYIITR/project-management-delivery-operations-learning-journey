#!/usr/bin/env python3
"""
Change and Issue Review Management System

Models:
- Change proposals and issue tracking
- Change and issue review lifecycle
- Reviewer assignment and review decisions
- Inline review comments and discussions
- Approval requirements
- Automated validation checks
- Repository governance
- Merge and issue closure eligibility
"""

from __future__ import annotations

import json
import logging
import unittest
from dataclasses import dataclass, field, asdict
from datetime import datetime, timezone
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)
logger = logging.getLogger("change_review")


class ReviewError(Exception):
    pass


class ValidationError(ReviewError):
    pass


class PermissionError(ReviewError):
    pass


class StateError(ReviewError):
    pass


class ChangeState(str, Enum):
    DRAFT = "draft"
    OPEN = "open"
    UNDER_REVIEW = "under_review"
    CHANGES_REQUESTED = "changes_requested"
    APPROVED = "approved"
    MERGED = "merged"
    CLOSED = "closed"


class IssueState(str, Enum):
    OPEN = "open"
    TRIAGED = "triaged"
    IN_PROGRESS = "in_progress"
    UNDER_REVIEW = "under_review"
    RESOLVED = "resolved"
    CLOSED = "closed"


class ReviewDecision(str, Enum):
    COMMENT = "comment"
    APPROVE = "approve"
    REQUEST_CHANGES = "request_changes"


class CheckState(str, Enum):
    PENDING = "pending"
    PASSED = "passed"
    FAILED = "failed"


class Role(str, Enum):
    CONTRIBUTOR = "contributor"
    REVIEWER = "reviewer"
    MAINTAINER = "maintainer"
    ADMIN = "admin"


@dataclass(frozen=True)
class User:
    user_id: str
    name: str
    role: Role
    active: bool = True


@dataclass
class Comment:
    comment_id: int
    author_id: str
    body: str
    file_path: Optional[str] = None
    line_number: Optional[int] = None
    resolved: bool = False
    created_at: str = field(
        default_factory=lambda: datetime.now(timezone.utc).isoformat()
    )


@dataclass
class Review:
    review_id: int
    reviewer_id: str
    decision: ReviewDecision
    commit_id: str
    comments: list[Comment] = field(default_factory=list)
    dismissed: bool = False
    created_at: str = field(
        default_factory=lambda: datetime.now(timezone.utc).isoformat()
    )


@dataclass
class StatusCheck:
    name: str
    state: CheckState
    details: str = ""


@dataclass
class ChangeRequest:
    change_id: int
    title: str
    description: str
    author_id: str
    source_branch: str
    target_branch: str
    commits: list[str]
    state: ChangeState = ChangeState.DRAFT
    draft: bool = True
    reviews: list[Review] = field(default_factory=list)
    checks: dict[str, StatusCheck] = field(default_factory=dict)
    reviewers: set[str] = field(default_factory=set)
    required_approvals: int = 2
    required_checks: set[str] = field(
        default_factory=lambda: {"tests", "security", "lint"}
    )
    discussions_resolved: bool = True
    updated_at: str = field(
        default_factory=lambda: datetime.now(timezone.utc).isoformat()
    )


@dataclass
class Issue:
    issue_id: int
    title: str
    description: str
    reporter_id: str
    severity: str
    state: IssueState = IssueState.OPEN
    assignee_id: Optional[str] = None
    linked_change_id: Optional[int] = None
    comments: list[Comment] = field(default_factory=list)
    resolution: Optional[str] = None


@dataclass
class BranchPolicy:
    protected: bool = True
    prohibit_direct_push: bool = True
    prohibit_force_push: bool = True
    prohibit_deletion: bool = True
    require_linear_history: bool = True
    require_resolved_discussions: bool = True
    require_approval_from_maintainer: bool = True
    allow_administrator_bypass: bool = False


class ReviewSystem:

    def __init__(self):
        self.users: dict[str, User] = {}
        self.changes: dict[int, ChangeRequest] = {}
        self.issues: dict[int, Issue] = {}
        self.policies: dict[str, BranchPolicy] = {}
        self.events: list[dict] = []
        self.next_change_id = 1
        self.next_issue_id = 1
        self.next_review_id = 1
        self.next_comment_id = 1

    def _record_event(self, action: str, actor: str, object_id: int):
        self.events.append({
            "action": action,
            "actor": actor,
            "object_id": object_id,
            "timestamp": datetime.now(timezone.utc).isoformat()
        })

    def add_user(self, user: User):
        if not user.user_id or user.user_id in self.users:
            raise ValidationError("Invalid or duplicate user ID")
        self.users[user.user_id] = user

    def _user(self, user_id: str) -> User:
        user = self.users.get(user_id)
        if not user or not user.active:
            raise PermissionError("User is missing or inactive")
        return user

    @staticmethod
    def _validate_text(value: str, field_name: str):
        if not isinstance(value, str) or not value.strip():
            raise ValidationError(f"{field_name} cannot be empty")
        if len(value) > 10000:
            raise ValidationError(f"{field_name} exceeds size limit")

    def create_change(
        self,
        author_id: str,
        title: str,
        description: str,
        source_branch: str,
        target_branch: str,
        commits: list[str],
        draft: bool = True
    ) -> ChangeRequest:
        author = self._user(author_id)

        for value, name in [
            (title, "Title"),
            (description, "Description"),
            (source_branch, "Source branch"),
            (target_branch, "Target branch")
        ]:
            self._validate_text(value, name)

        if source_branch == target_branch:
            raise ValidationError("Source and target branches must differ")

        if not commits or any(not c.strip() for c in commits):
            raise ValidationError("At least one valid commit is required")

        if len(set(commits)) != len(commits):
            raise ValidationError("Duplicate commits are not allowed")

        change = ChangeRequest(
            change_id=self.next_change_id,
            title=title.strip(),
            description=description.strip(),
            author_id=author.user_id,
            source_branch=source_branch,
            target_branch=target_branch,
            commits=list(commits),
            draft=draft,
            state=ChangeState.DRAFT if draft else ChangeState.OPEN
        )

        self.changes[change.change_id] = change
        self.policies.setdefault(target_branch, BranchPolicy())
        self.next_change_id += 1

        self._record_event("change_created", author_id, change.change_id)
        return change

    def publish_change(self, change_id: int, actor_id: str):
        user = self._user(actor_id)
        change = self._get_change(change_id)

        if change.author_id != user.user_id and user.role not in (
            Role.MAINTAINER, Role.ADMIN
        ):
            raise PermissionError("Cannot publish another user's change")

        if not change.draft:
            raise StateError("Change is already published")

        change.draft = False
        change.state = ChangeState.OPEN
        self._record_event("change_published", actor_id, change_id)

    def _get_change(self, change_id: int) -> ChangeRequest:
        change = self.changes.get(change_id)
        if not change:
            raise ValidationError("Change request not found")
        return change

    def _get_issue(self, issue_id: int) -> Issue:
        issue = self.issues.get(issue_id)
        if not issue:
            raise ValidationError("Issue not found")
        return issue

    def assign_reviewer(
        self, change_id: int, reviewer_id: str, actor_id: str
    ):
        actor = self._user(actor_id)
        reviewer = self._user(reviewer_id)
        change = self._get_change(change_id)

        if actor.role not in (Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("Only maintainers can assign reviewers")

        if reviewer.role not in (Role.REVIEWER, Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("User is not eligible to review")

        if reviewer_id == change.author_id:
            raise ValidationError("Authors cannot review their own changes")

        change.reviewers.add(reviewer_id)
        self._record_event("reviewer_assigned", actor_id, change_id)

    def update_check(
        self,
        change_id: int,
        check_name: str,
        state: CheckState,
        details: str = ""
    ):
        change = self._get_change(change_id)

        if not check_name.strip():
            raise ValidationError("Check name is required")

        if len(details) > 2000:
            raise ValidationError("Check details exceed size limit")

        change.checks[check_name] = StatusCheck(
            check_name, state, details
        )
        self._record_event("check_updated", "system", change_id)

    def submit_review(
        self,
        change_id: int,
        reviewer_id: str,
        decision: ReviewDecision,
        commit_id: str
    ) -> Review:
        reviewer = self._user(reviewer_id)
        change = self._get_change(change_id)

        if change.draft or change.state in (
            ChangeState.MERGED, ChangeState.CLOSED
        ):
            raise StateError("Change is not available for review")

        if reviewer_id == change.author_id:
            raise PermissionError("Self-review is prohibited")

        if reviewer.role not in (Role.REVIEWER, Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("Insufficient review permissions")

        if change.reviewers and reviewer_id not in change.reviewers:
            raise PermissionError("Reviewer was not assigned")

        if not commit_id.strip() or commit_id not in change.commits:
            raise ValidationError("Review must reference a proposed commit")

        review = Review(
            review_id=self.next_review_id,
            reviewer_id=reviewer_id,
            decision=decision,
            commit_id=commit_id
        )

        change.reviews.append(review)
        self.next_review_id += 1

        if decision == ReviewDecision.REQUEST_CHANGES:
            change.state = ChangeState.CHANGES_REQUESTED
        elif decision == ReviewDecision.APPROVE:
            change.state = ChangeState.UNDER_REVIEW
        else:
            change.state = ChangeState.UNDER_REVIEW

        self._record_event(
            f"review_{decision.value}", reviewer_id, change_id
        )
        return review

    def add_comment(
        self,
        change_id: int,
        review_id: int,
        author_id: str,
        body: str,
        file_path: Optional[str] = None,
        line_number: Optional[int] = None
    ) -> Comment:
        self._user(author_id)
        self._validate_text(body, "Comment")

        change = self._get_change(change_id)
        review = next(
            (r for r in change.reviews if r.review_id == review_id),
            None
        )

        if review is None:
            raise ValidationError("Review not found")

        if file_path is not None and (
            not file_path.strip()
            or file_path.startswith("/")
            or ".." in file_path.split("/")
        ):
            raise ValidationError("Invalid repository file path")

        if line_number is not None and line_number < 1:
            raise ValidationError("Line number must be positive")

        comment = Comment(
            comment_id=self.next_comment_id,
            author_id=author_id,
            body=body.strip(),
            file_path=file_path,
            line_number=line_number
        )

        review.comments.append(comment)
        self.next_comment_id += 1
        self._record_event("comment_created", author_id, change_id)
        return comment

    def resolve_comment(
        self,
        change_id: int,
        review_id: int,
        comment_id: int,
        actor_id: str
    ):
        user = self._user(actor_id)
        change = self._get_change(change_id)

        if user.role not in (Role.REVIEWER, Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("Insufficient permission")

        review = next(
            (r for r in change.reviews if r.review_id == review_id),
            None
        )

        if review is None:
            raise ValidationError("Review not found")

        comment = next(
            (c for c in review.comments if c.comment_id == comment_id),
            None
        )

        if comment is None:
            raise ValidationError("Comment not found")

        comment.resolved = True
        self._record_event("discussion_resolved", actor_id, change_id)

    def record_new_commit(
        self, change_id: int, actor_id: str, commit_id: str
    ):
        change = self._get_change(change_id)
        user = self._user(actor_id)

        if user.user_id != change.author_id and user.role not in (
            Role.MAINTAINER, Role.ADMIN
        ):
            raise PermissionError("Cannot update this change")

        if change.state in (ChangeState.MERGED, ChangeState.CLOSED):
            raise StateError("Terminal changes cannot receive commits")

        if not commit_id.strip() or commit_id in change.commits:
            raise ValidationError("Invalid or duplicate commit")

        change.commits.append(commit_id)

        # Approvals on earlier commits become stale.
        change.reviews = [
            r for r in change.reviews
            if r.decision == ReviewDecision.COMMENT
            or r.dismissed
        ]

        change.state = ChangeState.UNDER_REVIEW
        change.updated_at = datetime.now(timezone.utc).isoformat()

        self._record_event("commit_added", actor_id, change_id)

    def create_issue(
        self,
        reporter_id: str,
        title: str,
        description: str,
        severity: str
    ) -> Issue:
        self._user(reporter_id)
        self._validate_text(title, "Issue title")
        self._validate_text(description, "Issue description")

        if severity not in {"low", "medium", "high", "critical"}:
            raise ValidationError("Invalid severity")

        issue = Issue(
            issue_id=self.next_issue_id,
            title=title.strip(),
            description=description.strip(),
            reporter_id=reporter_id,
            severity=severity
        )

        self.issues[issue.issue_id] = issue
        self.next_issue_id += 1
        self._record_event("issue_created", reporter_id, issue.issue_id)
        return issue

    def assign_issue(
        self, issue_id: int, assignee_id: str, actor_id: str
    ):
        actor = self._user(actor_id)
        self._user(assignee_id)
        issue = self._get_issue(issue_id)

        if actor.role not in (Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("Only maintainers can assign issues")

        if issue.state in (IssueState.RESOLVED, IssueState.CLOSED):
            raise StateError("Cannot assign a resolved issue")

        issue.assignee_id = assignee_id
        issue.state = IssueState.TRIAGED

    def link_issue(self, issue_id: int, change_id: int, actor_id: str):
        user = self._user(actor_id)
        issue = self._get_issue(issue_id)
        change = self._get_change(change_id)

        if user.role not in (Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("Only maintainers can link records")

        if issue.linked_change_id is not None:
            raise StateError("Issue is already linked")

        issue.linked_change_id = change.change_id
        self._record_event("issue_linked", actor_id, issue_id)

    def set_issue_resolution(
        self,
        issue_id: int,
        actor_id: str,
        resolution: str
    ):
        user = self._user(actor_id)
        issue = self._get_issue(issue_id)

        if user.role not in (Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("Only maintainers can resolve issues")

        self._validate_text(resolution, "Resolution")

        if issue.state in (IssueState.RESOLVED, IssueState.CLOSED):
            raise StateError("Issue is already resolved")

        if issue.linked_change_id is not None:
            change = self._get_change(issue.linked_change_id)
            if change.state != ChangeState.MERGED:
                raise StateError("Linked change has not been merged")

        issue.resolution = resolution.strip()
        issue.state = IssueState.RESOLVED
        self._record_event("issue_resolved", actor_id, issue_id)

    def approval_count(self, change: ChangeRequest) -> int:
        current_commit = change.commits[-1]

        return len({
            review.reviewer_id
            for review in change.reviews
            if review.decision == ReviewDecision.APPROVE
            and review.commit_id == current_commit
            and not review.dismissed
            and self.users[review.reviewer_id].active
            and self.users[review.reviewer_id].role
            in (Role.REVIEWER, Role.MAINTAINER, Role.ADMIN)
        })

    def merge_eligibility(self, change_id: int) -> tuple[bool, list[str]]:
        change = self._get_change(change_id)
        policy = self.policies[change.target_branch]
        failures = []

        if change.draft:
            failures.append("Draft changes cannot be merged")

        if change.state in (ChangeState.MERGED, ChangeState.CLOSED):
            failures.append("Change is already terminal")

        if change.source_branch == change.target_branch:
            failures.append("Invalid branch relationship")

        if self.approval_count(change) < change.required_approvals:
            failures.append("Insufficient current approvals")

        if policy.require_approval_from_maintainer:
            current_commit = change.commits[-1]
            if not any(
                r.decision == ReviewDecision.APPROVE
                and r.commit_id == current_commit
                and not r.dismissed
                and self.users[r.reviewer_id].role
                in (Role.MAINTAINER, Role.ADMIN)
                and self.users[r.reviewer_id].active
                for r in change.reviews
            ):
                failures.append("Maintainer approval required")

        for name in change.required_checks:
            check = change.checks.get(name)
            if check is None or check.state != CheckState.PASSED:
                failures.append(f"Required check not passed: {name}")

        if policy.require_resolved_discussions:
            if any(
                not comment.resolved
                for review in change.reviews
                for comment in review.comments
            ):
                failures.append("Unresolved review discussions")

        if not change.commits:
            failures.append("No commits available")

        return not failures, failures

    def merge(self, change_id: int, actor_id: str):
        user = self._user(actor_id)
        change = self._get_change(change_id)

        if user.role not in (Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("Only maintainers can merge")

        eligible, failures = self.merge_eligibility(change_id)

        if not eligible:
            raise StateError("; ".join(failures))

        change.state = ChangeState.MERGED
        self._record_event("change_merged", actor_id, change_id)

    def close_change(self, change_id: int, actor_id: str):
        user = self._user(actor_id)
        change = self._get_change(change_id)

        if user.user_id != change.author_id and user.role not in (
            Role.MAINTAINER, Role.ADMIN
        ):
            raise PermissionError("Cannot close this change")

        if change.state == ChangeState.MERGED:
            raise StateError("Merged change cannot be closed again")

        change.state = ChangeState.CLOSED
        self._record_event("change_closed", actor_id, change_id)

    def reopen_change(self, change_id: int, actor_id: str):
        user = self._user(actor_id)
        change = self._get_change(change_id)

        if user.user_id != change.author_id and user.role not in (
            Role.MAINTAINER, Role.ADMIN
        ):
            raise PermissionError("Cannot reopen this change")

        if change.state != ChangeState.CLOSED:
            raise StateError("Only closed changes can be reopened")

        change.state = ChangeState.OPEN
        self._record_event("change_reopened", actor_id, change_id)

    def report(self) -> dict:
        return {
            "changes": {
                state.value: sum(
                    c.state == state for c in self.changes.values()
                )
                for state in ChangeState
            },
            "issues": {
                state.value: sum(
                    i.state == state for i in self.issues.values()
                )
                for state in IssueState
            },
            "unresolved_issues": sum(
                i.state not in (IssueState.RESOLVED, IssueState.CLOSED)
                for i in self.issues.values()
            ),
            "events": len(self.events)
        }

    def export_json(self, destination: str):
        # Export only to a controlled destination in production.
        payload = {
            "changes": [
                {
                    **asdict(c),
                    "state": c.state.value,
                    "reviewers": sorted(c.reviewers),
                    "reviews": [
                        {
                            **asdict(r),
                            "decision": r.decision.value
                        }
                        for r in c.reviews
                    ],
                    "checks": {
                        k: {
                            **asdict(v),
                            "state": v.state.value
                        }
                        for k, v in c.checks.items()
                    }
                }
                for c in self.changes.values()
            ],
            "issues": [asdict(i) for i in self.issues.values()],
            "events": self.events
        }

        path = Path(destination)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(
            json.dumps(payload, indent=2, default=str),
            encoding="utf-8"
        )


class ReviewSystemTests(unittest.TestCase):

    def setUp(self):
        self.system = ReviewSystem()

        for user in [
            User("alice", "Alice", Role.CONTRIBUTOR),
            User("bob", "Bob", Role.REVIEWER),
            User("carol", "Carol", Role.REVIEWER),
            User("dave", "Dave", Role.MAINTAINER),
        ]:
            self.system.add_user(user)

        self.change = self.system.create_change(
            "alice",
            "Improve authentication validation",
            "Validate session expiration and input boundaries.",
            "feature/auth-validation",
            "main",
            ["commit-001"],
            draft=False
        )

        self.system.assign_reviewer(
            self.change.change_id, "bob", "dave"
        )
        self.system.assign_reviewer(
            self.change.change_id, "carol", "dave"
        )

    def test_merge_workflow(self):
        for reviewer in ("bob", "carol"):
            self.system.submit_review(
                self.change.change_id,
                reviewer,
                ReviewDecision.APPROVE,
                "commit-001"
            )

        self.system.submit_review(
            self.change.change_id,
            "dave",
            ReviewDecision.APPROVE,
            "commit-001"
        )

        for check in ("tests", "security", "lint"):
            self.system.update_check(
                self.change.change_id, check, CheckState.PASSED
            )

        eligible, failures = self.system.merge_eligibility(
            self.change.change_id
        )
        self.assertTrue(eligible, failures)

        self.system.merge(self.change.change_id, "dave")
        self.assertEqual(self.change.state, ChangeState.MERGED)

    def test_stale_approval(self):
        self.system.submit_review(
            self.change.change_id,
            "bob",
            ReviewDecision.APPROVE,
            "commit-001"
        )

        self.system.record_new_commit(
            self.change.change_id, "alice", "commit-002"
        )

        self.assertEqual(
            self.system.approval_count(self.change), 0
        )

    def test_invalid_self_review(self):
        with self.assertRaises(PermissionError):
            self.system.submit_review(
                self.change.change_id,
                "alice",
                ReviewDecision.APPROVE,
                "commit-001"
            )

    def test_issue_resolution_requires_merge(self):
        issue = self.system.create_issue(
            "alice",
            "Authentication timeout",
            "Session expiration is not enforced.",
            "high"
        )
        self.system.link_issue(issue.issue_id, self.change.change_id, "dave")

        with self.assertRaises(StateError):
            self.system.set_issue_resolution(
                issue.issue_id, "dave", "Fixed"
            )


def demonstration():
    system = ReviewSystem()

    system.add_user(User("alice", "Alice", Role.CONTRIBUTOR))
    system.add_user(User("bob", "Bob", Role.REVIEWER))
    system.add_user(User("carol", "Carol", Role.MAINTAINER))

    change = system.create_change(
        "alice",
        "Add audit logging",
        "Introduce structured audit events for authentication.",
        "feature/audit-logging",
        "main",
        ["a100", "a101"],
        draft=False
    )

    system.assign_reviewer(change.change_id, "bob", "carol")

    review = system.submit_review(
        change.change_id,
        "bob",
        ReviewDecision.COMMENT,
        "a101"
    )

    comment = system.add_comment(
        change.change_id,
        review.review_id,
        "bob",
        "Please verify that sensitive tokens are excluded.",
        "src/audit.py",
        42
    )

    system.resolve_comment(
        change.change_id,
        review.review_id,
        comment.comment_id,
        "carol"
    )

    system.submit_review(
        change.change_id,
        "bob",
        ReviewDecision.APPROVE,
        "a101"
    )

    system.submit_review(
        change.change_id,
        "carol",
        ReviewDecision.APPROVE,
        "a101"
    )

    for check in ("tests", "security", "lint"):
        system.update_check(
            change.change_id, check, CheckState.PASSED
        )

    eligible, failures = system.merge_eligibility(change.change_id)

    print("Change:", change.title)
    print("Merge eligible:", eligible)
    print("Blocking conditions:", failures)

    if eligible:
        system.merge(change.change_id, "carol")

    issue = system.create_issue(
        "alice",
        "Audit events missing correlation ID",
        "Some events do not include a request correlation ID.",
        "medium"
    )

    system.assign_issue(issue.issue_id, "bob", "carol")
    print("Issue:", issue.title)
    print("Issue state:", issue.state.value)
    print("Report:", json.dumps(system.report(), indent=2))


if __name__ == "__main__":
    unittest.main(argv=["review_system"], exit=False)
    demonstration()
