#!/usr/bin/env python3
"""
Change Request Management System
Documenting, validating, reviewing, approving, and tracking requested changes.

Python 3.10+
Uses only the Python standard library.
"""

from __future__ import annotations

import json
import logging
import re
import uuid

from dataclasses import asdict, dataclass, field
from datetime import datetime, timezone
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)
logger = logging.getLogger("change_management")


# ---------------------------------------------------------
# Domain definitions
# ---------------------------------------------------------

class ChangeType(Enum):
    STANDARD = "standard"
    NORMAL = "normal"
    EMERGENCY = "emergency"


class Priority(Enum):
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    CRITICAL = "critical"


class ChangeStatus(Enum):
    DRAFT = "draft"
    SUBMITTED = "submitted"
    UNDER_REVIEW = "under_review"
    APPROVED = "approved"
    REJECTED = "rejected"
    SCHEDULED = "scheduled"
    IMPLEMENTING = "implementing"
    COMPLETED = "completed"
    FAILED = "failed"
    CANCELLED = "cancelled"


class Decision(Enum):
    APPROVED = "approved"
    REJECTED = "rejected"
    NEEDS_INFORMATION = "needs_information"


ALLOWED_TRANSITIONS = {
    ChangeStatus.DRAFT: {ChangeStatus.SUBMITTED, ChangeStatus.CANCELLED},
    ChangeStatus.SUBMITTED: {
        ChangeStatus.UNDER_REVIEW,
        ChangeStatus.CANCELLED
    },
    ChangeStatus.UNDER_REVIEW: {
        ChangeStatus.APPROVED,
        ChangeStatus.REJECTED,
        ChangeStatus.SUBMITTED,
        ChangeStatus.CANCELLED
    },
    ChangeStatus.APPROVED: {
        ChangeStatus.SCHEDULED,
        ChangeStatus.CANCELLED
    },
    ChangeStatus.SCHEDULED: {
        ChangeStatus.IMPLEMENTING,
        ChangeStatus.CANCELLED
    },
    ChangeStatus.IMPLEMENTING: {
        ChangeStatus.COMPLETED,
        ChangeStatus.FAILED
    },
    ChangeStatus.FAILED: {
        ChangeStatus.SCHEDULED,
        ChangeStatus.CANCELLED
    },
    ChangeStatus.REJECTED: set(),
    ChangeStatus.COMPLETED: set(),
    ChangeStatus.CANCELLED: set(),
}


# ---------------------------------------------------------
# Exceptions
# ---------------------------------------------------------

class ChangeManagementError(Exception):
    """Base exception for change management operations."""


class ValidationError(ChangeManagementError):
    pass


class InvalidTransitionError(ChangeManagementError):
    pass


class AuthorizationError(ChangeManagementError):
    pass


class DuplicateChangeError(ChangeManagementError):
    pass


# ---------------------------------------------------------
# Data models
# ---------------------------------------------------------

@dataclass
class ChangeRequest:
    title: str
    description: str
    justification: str
    requester: str
    change_type: ChangeType
    priority: Priority
    affected_systems: list[str]
    implementation_plan: str
    rollback_plan: str
    risk_assessment: str
    planned_start: Optional[str] = None

    change_id: str = field(
        default_factory=lambda: str(uuid.uuid4())
    )
    status: ChangeStatus = ChangeStatus.DRAFT
    created_at: str = field(
        default_factory=lambda: datetime.now(
            timezone.utc
        ).isoformat()
    )
    updated_at: str = field(
        default_factory=lambda: datetime.now(
            timezone.utc
        ).isoformat()
    )

    version: int = 1
    history: list[dict] = field(default_factory=list)
    review_decisions: list[dict] = field(default_factory=list)
    documentation: list[dict] = field(default_factory=list)


@dataclass(frozen=True)
class User:
    username: str
    role: str
    active: bool = True


# ---------------------------------------------------------
# Validation
# ---------------------------------------------------------

class ChangeValidator:

    @staticmethod
    def validate(request: ChangeRequest) -> None:
        required_fields = {
            "title": request.title,
            "description": request.description,
            "justification": request.justification,
            "requester": request.requester,
            "implementation_plan": request.implementation_plan,
            "rollback_plan": request.rollback_plan,
            "risk_assessment": request.risk_assessment,
        }

        for name, value in required_fields.items():
            if not isinstance(value, str) or not value.strip():
                raise ValidationError(
                    f"Required field is missing: {name}"
                )

        if len(request.title) > 200:
            raise ValidationError("Title exceeds 200 characters.")

        if len(request.description) > 5000:
            raise ValidationError("Description exceeds 5000 characters.")

        if not request.affected_systems:
            raise ValidationError(
                "At least one affected system is required."
            )

        if len(request.affected_systems) > 30:
            raise ValidationError("Too many affected systems.")

        normalized = [
            system.strip().lower()
            for system in request.affected_systems
        ]

        if any(not system for system in normalized):
            raise ValidationError("Affected system names cannot be empty.")

        if len(set(normalized)) != len(normalized):
            raise ValidationError("Duplicate affected systems detected.")

        if request.planned_start:
            try:
                datetime.fromisoformat(
                    request.planned_start.replace("Z", "+00:00")
                )
            except ValueError as exc:
                raise ValidationError(
                    "Invalid planned start date."
                ) from exc

        if request.change_type == ChangeType.EMERGENCY:
            if request.priority not in {
                Priority.HIGH,
                Priority.CRITICAL
            }:
                raise ValidationError(
                    "Emergency changes require high or critical priority."
                )

    @staticmethod
    def validate_document(content: str) -> None:
        if not isinstance(content, str) or not content.strip():
            raise ValidationError(
                "Documentation content cannot be empty."
            )

        if len(content) > 10000:
            raise ValidationError(
                "Documentation exceeds the maximum size."
            )


# ---------------------------------------------------------
# Change request management service
# ---------------------------------------------------------

class ChangeManagementService:

    def __init__(self):
        self.requests: dict[str, ChangeRequest] = {}
        self.users: dict[str, User] = {}

    def register_user(self, user: User) -> None:
        if not user.username.strip():
            raise ValidationError("Username cannot be empty.")

        if user.username in self.users:
            raise DuplicateChangeError("User already registered.")

        if user.role not in {
            "requester",
            "reviewer",
            "change_manager",
            "implementer",
            "administrator"
        }:
            raise ValidationError("Unsupported user role.")

        self.users[user.username] = user

    def _authorize(
        self,
        username: str,
        allowed_roles: set[str]
    ) -> User:
        user = self.users.get(username)

        if user is None or not user.active:
            raise AuthorizationError("User is unavailable or inactive.")

        if user.role not in allowed_roles:
            raise AuthorizationError(
                f"Role '{user.role}' is not authorized."
            )

        return user

    def _get_request(self, change_id: str) -> ChangeRequest:
        request = self.requests.get(change_id)

        if request is None:
            raise ChangeManagementError(
                f"Change request not found: {change_id}"
            )

        return request

    @staticmethod
    def _record_history(
        request: ChangeRequest,
        actor: str,
        action: str,
        details: str
    ) -> None:
        request.history.append({
            "actor": actor,
            "action": action,
            "details": details,
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "version": request.version
        })

        request.updated_at = datetime.now(timezone.utc).isoformat()

    def create_request(
        self,
        username: str,
        request: ChangeRequest
    ) -> str:
        self._authorize(username, {"requester", "administrator"})

        if request.requester != username:
            raise AuthorizationError(
                "Requester identity must match the authenticated user."
            )

        ChangeValidator.validate(request)

        if request.change_id in self.requests:
            raise DuplicateChangeError("Duplicate change request ID.")

        request.version = 1
        self.requests[request.change_id] = request

        self._record_history(
            request,
            username,
            "CREATED",
            "Change request documented."
        )

        logger.info("Created change request %s", request.change_id)
        return request.change_id

    def update_documentation(
        self,
        change_id: str,
        username: str,
        field_name: str,
        new_value: str,
        expected_version: int
    ) -> None:
        self._authorize(username, {"requester", "administrator"})

        request = self._get_request(change_id)

        if request.requester != username:
            raise AuthorizationError(
                "Only the requester or administrator may update documentation."
            )

        if request.status != ChangeStatus.DRAFT:
            raise InvalidTransitionError(
                "Documentation editing is restricted to draft requests."
            )

        if request.version != expected_version:
            raise ChangeManagementError(
                "Version conflict. Reload the latest request before editing."
            )

        editable_fields = {
            "title",
            "description",
            "justification",
            "implementation_plan",
            "rollback_plan",
            "risk_assessment",
        }

        if field_name not in editable_fields:
            raise ValidationError("Field cannot be edited.")

        if not isinstance(new_value, str) or not new_value.strip():
            raise ValidationError("New documentation value is invalid.")

        old_value = getattr(request, field_name)
        setattr(request, field_name, new_value)

        try:
            ChangeValidator.validate(request)
        except Exception:
            setattr(request, field_name, old_value)
            raise

        request.version += 1

        request.documentation.append({
            "field": field_name,
            "previous_value": old_value,
            "new_value": new_value,
            "updated_by": username,
            "timestamp": datetime.now(timezone.utc).isoformat()
        })

        self._record_history(
            request,
            username,
            "DOCUMENTATION_UPDATED",
            f"Updated field: {field_name}"
        )

    def submit_request(
        self,
        change_id: str,
        username: str
    ) -> None:
        self._authorize(username, {"requester", "administrator"})

        request = self._get_request(change_id)

        if request.requester != username:
            raise AuthorizationError("Unauthorized submission.")

        ChangeValidator.validate(request)

        self._transition(
            request,
            username,
            ChangeStatus.SUBMITTED,
            "Documentation submitted for review."
        )

    def start_review(
        self,
        change_id: str,
        username: str
    ) -> None:
        self._authorize(username, {"reviewer", "change_manager"})

        request = self._get_request(change_id)

        self._transition(
            request,
            username,
            ChangeStatus.UNDER_REVIEW,
            "Formal review started."
        )

    def add_review_decision(
        self,
        change_id: str,
        username: str,
        decision: Decision,
        comments: str
    ) -> None:
        self._authorize(username, {"reviewer", "change_manager"})

        request = self._get_request(change_id)

        if request.status != ChangeStatus.UNDER_REVIEW:
            raise InvalidTransitionError(
                "Review decisions require an active review."
            )

        if request.requester == username:
            raise AuthorizationError(
                "A requester cannot review their own change."
            )

        if not comments.strip():
            raise ValidationError("Review comments are required.")

        # A reviewer may submit only one decision per request.
        if any(
            item["reviewer"] == username
            for item in request.review_decisions
        ):
            raise ChangeManagementError(
                "Reviewer has already submitted a decision."
            )

        request.review_decisions.append({
            "reviewer": username,
            "decision": decision.value,
            "comments": comments,
            "timestamp": datetime.now(timezone.utc).isoformat()
        })

        request.version += 1

        self._record_history(
            request,
            username,
            "REVIEW_RECORDED",
            f"Review decision: {decision.value}"
        )

        if decision == Decision.REJECTED:
            self._transition(
                request,
                username,
                ChangeStatus.REJECTED,
                "Change request rejected."
            )

        elif decision == Decision.NEEDS_INFORMATION:
            self._transition(
                request,
                username,
                ChangeStatus.SUBMITTED,
                "Additional information requested."
            )

    def approve_request(
        self,
        change_id: str,
        username: str,
        required_approvals: int = 2
    ) -> None:
        self._authorize(username, {"change_manager"})

        request = self._get_request(change_id)

        if request.status != ChangeStatus.UNDER_REVIEW:
            raise InvalidTransitionError(
                "Request must be under review."
            )

        if required_approvals < 1:
            raise ValidationError("At least one approval is required.")

        approvals = {
            item["reviewer"]
            for item in request.review_decisions
            if item["decision"] == Decision.APPROVED.value
        }

        if request.requester in approvals:
            raise AuthorizationError(
                "Requester approval is not eligible."
            )

        if len(approvals) < required_approvals:
            raise ChangeManagementError(
                f"Insufficient approvals: {len(approvals)}/"
                f"{required_approvals}"
            )

        self._transition(
            request,
            username,
            ChangeStatus.APPROVED,
            "Approval requirements satisfied."
        )

    def schedule_request(
        self,
        change_id: str,
        username: str
    ) -> None:
        self._authorize(username, {"change_manager"})

        request = self._get_request(change_id)

        self._transition(
            request,
            username,
            ChangeStatus.SCHEDULED,
            "Change scheduled for implementation."
        )

    def begin_implementation(
        self,
        change_id: str,
        username: str
    ) -> None:
        self._authorize(username, {"implementer"})

        request = self._get_request(change_id)

        self._transition(
            request,
            username,
            ChangeStatus.IMPLEMENTING,
            "Implementation started."
        )

    def complete_implementation(
        self,
        change_id: str,
        username: str,
        successful: bool,
        evidence: str
    ) -> None:
        self._authorize(username, {"implementer"})

        request = self._get_request(change_id)

        if not evidence.strip():
            raise ValidationError(
                "Implementation evidence is required."
            )

        target = (
            ChangeStatus.COMPLETED
            if successful
            else ChangeStatus.FAILED
        )

        self._transition(
            request,
            username,
            target,
            evidence
        )

    def _transition(
        self,
        request: ChangeRequest,
        actor: str,
        target: ChangeStatus,
        details: str
    ) -> None:
        allowed = ALLOWED_TRANSITIONS.get(request.status, set())

        if target not in allowed:
            raise InvalidTransitionError(
                f"Cannot transition from {request.status.value} "
                f"to {target.value}."
            )

        previous = request.status
        request.status = target
        request.version += 1

        self._record_history(
            request,
            actor,
            "STATUS_CHANGED",
            f"{previous.value} -> {target.value}: {details}"
        )

        logger.info(
            "Change %s transitioned from %s to %s",
            request.change_id,
            previous.value,
            target.value
        )

    def search_requests(
        self,
        status: Optional[ChangeStatus] = None,
        priority: Optional[Priority] = None,
        system: Optional[str] = None
    ) -> list[ChangeRequest]:
        results = self.requests.values()

        if status:
            results = [
                request for request in results
                if request.status == status
            ]

        if priority:
            results = [
                request for request in results
                if request.priority == priority
            ]

        if system:
            results = [
                request for request in results
                if system.lower() in {
                    item.lower()
                    for item in request.affected_systems
                }
            ]

        return sorted(
            results,
            key=lambda item: item.created_at,
            reverse=True
        )

    def export_request(
        self,
        change_id: str,
        output_file: str
    ) -> None:
        request = self._get_request(change_id)

        destination = Path(output_file)

        if destination.suffix.lower() != ".json":
            raise ValidationError("Export must use a JSON file.")

        payload = asdict(request)

        payload["change_type"] = request.change_type.value
        payload["priority"] = request.priority.value
        payload["status"] = request.status.value

        # JSON export is suitable for reports, not as a replacement
        # for an access-controlled authoritative database.
        destination.write_text(
            json.dumps(payload, indent=4, ensure_ascii=False),
            encoding="utf-8"
        )


# ---------------------------------------------------------
# Demonstration
# ---------------------------------------------------------

def main() -> None:

    service = ChangeManagementService()

    service.register_user(User("alice", "requester"))
    service.register_user(User("bob", "reviewer"))
    service.register_user(User("carol", "reviewer"))
    service.register_user(User("david", "change_manager"))
    service.register_user(User("eric", "implementer"))

    request = ChangeRequest(
        title="Database security patch deployment",
        description=(
            "Apply a security patch to the production PostgreSQL "
            "database cluster."
        ),
        justification=(
            "Address a documented vulnerability and reduce exposure."
        ),
        requester="alice",
        change_type=ChangeType.NORMAL,
        priority=Priority.HIGH,
        affected_systems=[
            "PostgreSQL Production",
            "Application API"
        ],
        implementation_plan=(
            "Verify backups, apply patch, restart services, "
            "and run application health checks."
        ),
        rollback_plan=(
            "Restore the verified database backup and previous "
            "database package if validation fails."
        ),
        risk_assessment=(
            "Possible temporary application downtime and connection "
            "re-establishment."
        ),
        planned_start="2026-12-05T22:00:00+05:30"
    )

    change_id = service.create_request("alice", request)

    service.update_documentation(
        change_id,
        "alice",
        "description",
        (
            "Apply the approved security patch to the production "
            "PostgreSQL cluster after backup verification."
        ),
        expected_version=1
    )

    service.submit_request(change_id, "alice")
    service.start_review(change_id, "bob")

    service.add_review_decision(
        change_id,
        "bob",
        Decision.APPROVED,
        "Implementation and rollback plans are technically adequate."
    )

    service.add_review_decision(
        change_id,
        "carol",
        Decision.APPROVED,
        "Risk assessment and testing requirements are acceptable."
    )

    service.approve_request(
        change_id,
        "david",
        required_approvals=2
    )

    service.schedule_request(change_id, "david")
    service.begin_implementation(change_id, "eric")

    service.complete_implementation(
        change_id,
        "eric",
        successful=True,
        evidence="Patch verified; database and application health checks passed."
    )

    completed = service.search_requests(
        status=ChangeStatus.COMPLETED
    )

    print("\nCHANGE REQUEST REPORT")
    print("=" * 65)

    for item in completed:
        print(f"ID: {item.change_id}")
        print(f"Title: {item.title}")
        print(f"Priority: {item.priority.value}")
        print(f"Status: {item.status.value}")
        print(f"Version: {item.version}")
        print(f"Approvals: {len(item.review_decisions)}")
        print(f"History entries: {len(item.history)}")

    print("\nDOCUMENTATION HISTORY")
    for entry in request.documentation:
        print(
            f"{entry['field']}: "
            f"updated by {entry['updated_by']}"
        )

    print("\nWORKFLOW HISTORY")
    for entry in request.history:
        print(
            f"{entry['actor']} | "
            f"{entry['action']} | "
            f"{entry['details']}"
        )

    # Demonstrate invalid transition handling.
    try:
        service.begin_implementation(change_id, "eric")
    except InvalidTransitionError as error:
        print(f"\nExpected validation failure: {error}")

    # Demonstrate JSON export.
    service.export_request(
        change_id,
        "change_request_report.json"
    )

    print("\nJSON report exported successfully.")


if __name__ == "__main__":
    main()
