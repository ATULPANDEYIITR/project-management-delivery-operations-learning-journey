#!/usr/bin/env python3
"""
Scope Change Management System

Models project scope baselines, change requests, impact assessments,
approval workflows, implementation tracking, version control, and audit logs.

Python 3.10+
Standard library only.
"""

from __future__ import annotations

import json
import logging
import uuid
from dataclasses import asdict, dataclass, field
from datetime import datetime, timezone
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)
logger = logging.getLogger("scope_management")


class ScopeError(Exception):
    """Base exception for scope management failures."""


class ValidationError(ScopeError):
    pass


class StateTransitionError(ScopeError):
    pass


class AuthorizationError(ScopeError):
    pass


class RequestStatus(str, Enum):
    SUBMITTED = "submitted"
    UNDER_REVIEW = "under_review"
    APPROVED = "approved"
    REJECTED = "rejected"
    IMPLEMENTING = "implementing"
    COMPLETED = "completed"
    WITHDRAWN = "withdrawn"


class Decision(str, Enum):
    APPROVE = "approve"
    REJECT = "reject"


class ChangeType(str, Enum):
    ADDITION = "addition"
    MODIFICATION = "modification"
    REMOVAL = "removal"


class Priority(str, Enum):
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    CRITICAL = "critical"


@dataclass(frozen=True)
class ScopeItem:
    item_id: str
    name: str
    description: str
    deliverable: str
    acceptance_criteria: tuple[str, ...]

    def __post_init__(self):
        for value in (
            self.item_id,
            self.name,
            self.description,
            self.deliverable
        ):
            if not value.strip():
                raise ValidationError("Scope item fields cannot be empty.")

        if not self.acceptance_criteria:
            raise ValidationError("Acceptance criteria are required.")


@dataclass
class ScopeBaseline:
    version: int
    items: dict[str, ScopeItem]
    approved_at: str
    approved_by: str

    def __post_init__(self):
        if self.version < 1 or not self.items:
            raise ValidationError("A baseline requires a positive version and scope items.")


@dataclass(frozen=True)
class ImpactAssessment:
    cost_change: float
    schedule_change_days: int
    resource_change: int
    risk_level: Priority
    technical_impact: str
    operational_impact: str
    dependencies: tuple[str, ...] = ()

    def __post_init__(self):
        if self.cost_change < 0:
            raise ValidationError("Cost change cannot be negative.")
        if self.schedule_change_days < 0:
            raise ValidationError("Schedule change cannot be negative.")
        if self.resource_change < 0:
            raise ValidationError("Resource change cannot be negative.")
        if not self.technical_impact.strip() or not self.operational_impact.strip():
            raise ValidationError("Impact descriptions are required.")


@dataclass
class ChangeRequest:
    request_id: str
    title: str
    description: str
    change_type: ChangeType
    priority: Priority
    requested_by: str
    affected_item_id: str
    proposed_item: Optional[ScopeItem] = None
    impact: Optional[ImpactAssessment] = None
    status: RequestStatus = RequestStatus.SUBMITTED
    decision_by: Optional[str] = None
    decision_reason: Optional[str] = None
    created_at: str = field(
        default_factory=lambda: datetime.now(timezone.utc).isoformat()
    )
    history: list[dict] = field(default_factory=list)

    def __post_init__(self):
        if not self.title.strip() or not self.description.strip():
            raise ValidationError("Request title and description are required.")
        if not self.requested_by.strip():
            raise ValidationError("Requester is required.")
        if self.change_type == ChangeType.ADDITION and self.proposed_item is None:
            raise ValidationError("An addition requires a proposed scope item.")


@dataclass(frozen=True)
class User:
    user_id: str
    role: str


class ScopeManager:
    ALLOWED_TRANSITIONS = {
        RequestStatus.SUBMITTED: {
            RequestStatus.UNDER_REVIEW,
            RequestStatus.WITHDRAWN
        },
        RequestStatus.UNDER_REVIEW: {
            RequestStatus.APPROVED,
            RequestStatus.REJECTED,
            RequestStatus.WITHDRAWN
        },
        RequestStatus.APPROVED: {
            RequestStatus.IMPLEMENTING
        },
        RequestStatus.IMPLEMENTING: {
            RequestStatus.COMPLETED
        },
        RequestStatus.REJECTED: set(),
        RequestStatus.COMPLETED: set(),
        RequestStatus.WITHDRAWN: set()
    }

    def __init__(
        self,
        project_name: str,
        baseline_items: list[ScopeItem],
        approved_budget: float,
        maximum_schedule_days: int,
        approval_limit: float = 10000.0
    ):
        if not project_name.strip():
            raise ValidationError("Project name is required.")
        if approved_budget <= 0 or maximum_schedule_days <= 0:
            raise ValidationError("Budget and schedule must be positive.")
        if approval_limit < 0:
            raise ValidationError("Approval limit cannot be negative.")

        self.project_name = project_name
        self.approved_budget = approved_budget
        self.maximum_schedule_days = maximum_schedule_days
        self.approval_limit = approval_limit

        items = {item.item_id: item for item in baseline_items}
        if not items or len(items) != len(baseline_items):
            raise ValidationError("Baseline must contain unique scope items.")

        self.baselines = [
            ScopeBaseline(
                1,
                items,
                datetime.now(timezone.utc).isoformat(),
                "project_sponsor"
            )
        ]
        self.requests: dict[str, ChangeRequest] = {}
        self.audit_log: list[dict] = []
        self.users: dict[str, User] = {
            "project_manager": User("project_manager", "project_manager"),
            "project_sponsor": User("project_sponsor", "sponsor"),
            "technical_lead": User("technical_lead", "technical_lead"),
            "finance_manager": User("finance_manager", "finance_manager")
        }

    @property
    def baseline(self) -> ScopeBaseline:
        return self.baselines[-1]

    def _audit(self, actor: str, action: str, details: str):
        self.audit_log.append({
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "actor": actor,
            "action": action,
            "details": details,
            "baseline_version": self.baseline.version
        })

    def _require_role(self, actor: str, *roles: str):
        user = self.users.get(actor)
        if user is None or user.role not in roles:
            raise AuthorizationError(
                f"{actor} is not authorized for this operation."
            )

    def submit_change(
        self,
        title: str,
        description: str,
        change_type: ChangeType,
        requested_by: str,
        affected_item_id: str,
        priority: Priority = Priority.MEDIUM,
        proposed_item: Optional[ScopeItem] = None
    ) -> ChangeRequest:
        self._require_role(
            requested_by,
            "project_manager",
            "technical_lead",
            "sponsor"
        )

        if change_type == ChangeType.ADDITION:
            if affected_item_id in self.baseline.items:
                raise ValidationError("New item already exists.")
            if proposed_item is None:
                raise ValidationError("Addition requires proposed details.")
            if proposed_item.item_id != affected_item_id:
                raise ValidationError("Proposed item ID must match affected item ID.")
        elif affected_item_id not in self.baseline.items:
            raise ValidationError("Affected scope item does not exist.")

        if change_type != ChangeType.ADDITION and proposed_item is not None:
            if proposed_item.item_id != affected_item_id:
                raise ValidationError("Modified item ID must match affected item.")

        request = ChangeRequest(
            request_id=str(uuid.uuid4()),
            title=title,
            description=description,
            change_type=change_type,
            priority=priority,
            requested_by=requested_by,
            affected_item_id=affected_item_id,
            proposed_item=proposed_item
        )

        self.requests[request.request_id] = request
        self._audit(requested_by, "SUBMIT", request.request_id)
        logger.info("Change request submitted: %s", request.request_id)
        return request

    def assess_impact(
        self,
        request_id: str,
        assessor: str,
        assessment: ImpactAssessment
    ):
        self._require_role(
            assessor,
            "project_manager",
            "technical_lead",
            "finance_manager"
        )

        request = self._get_request(request_id)

        if request.status not in (
            RequestStatus.SUBMITTED,
            RequestStatus.UNDER_REVIEW
        ):
            raise StateTransitionError("Impact assessment is closed.")

        request.impact = assessment
        self._transition(
            request,
            RequestStatus.UNDER_REVIEW,
            assessor,
            "Impact assessment completed"
        )

    def evaluate_change(self, request: ChangeRequest) -> list[str]:
        failures = []

        if request.impact is None:
            failures.append("Impact assessment missing")
            return failures

        impact = request.impact

        if impact.cost_change > self.approved_budget:
            failures.append("Change exceeds approved project budget")

        if impact.schedule_change_days > self.maximum_schedule_days:
            failures.append("Schedule extension exceeds project limit")

        if impact.risk_level == Priority.CRITICAL:
            failures.append("Critical risk requires separate risk authorization")

        if request.change_type == ChangeType.REMOVAL:
            item = self.baseline.items[request.affected_item_id]
            if any(
                dependency == item.item_id
                for other in self.baseline.items.values()
                for dependency in other.acceptance_criteria
            ):
                failures.append("Removal may affect dependent scope")

        return failures

    def decide_change(
        self,
        request_id: str,
        approver: str,
        decision: Decision,
        reason: str
    ):
        self._require_role(approver, "sponsor")

        request = self._get_request(request_id)

        if request.status != RequestStatus.UNDER_REVIEW:
            raise StateTransitionError("Request is not ready for a decision.")

        if not reason.strip():
            raise ValidationError("A decision reason is required.")

        if decision == Decision.APPROVE:
            failures = self.evaluate_change(request)
            if failures:
                raise ValidationError("; ".join(failures))

            if request.impact.cost_change > self.approval_limit:
                raise AuthorizationError(
                    "Change requires higher financial authorization."
                )

            new_status = RequestStatus.APPROVED
        else:
            new_status = RequestStatus.REJECTED

        request.decision_by = approver
        request.decision_reason = reason
        self._transition(request, new_status, approver, reason)

    def implement_change(self, request_id: str, actor: str):
        self._require_role(actor, "project_manager", "technical_lead")

        request = self._get_request(request_id)

        if request.status != RequestStatus.APPROVED:
            raise StateTransitionError("Only approved changes can be implemented.")

        if request.impact is None:
            raise ValidationError("Impact assessment is missing.")

        self._transition(
            request,
            RequestStatus.IMPLEMENTING,
            actor,
            "Implementation started"
        )

        self._transition(
            request,
            RequestStatus.COMPLETED,
            actor,
            "Implementation completed"
        )

        # Construct a new immutable-in-practice baseline snapshot.
        updated_items = dict(self.baseline.items)

        if request.change_type == ChangeType.ADDITION:
            updated_items[request.affected_item_id] = request.proposed_item

        elif request.change_type == ChangeType.MODIFICATION:
            updated_items[request.affected_item_id] = request.proposed_item

        elif request.change_type == ChangeType.REMOVAL:
            del updated_items[request.affected_item_id]

        self.baselines.append(
            ScopeBaseline(
                version=self.baseline.version + 1,
                items=updated_items,
                approved_at=datetime.now(timezone.utc).isoformat(),
                approved_by=actor
            )
        )

        self._audit(
            actor,
            "BASELINE_UPDATED",
            f"Request {request_id}; version {self.baseline.version}"
        )

    def withdraw_change(self, request_id: str, actor: str):
        request = self._get_request(request_id)

        if actor != request.requested_by:
            self._require_role(actor, "sponsor")

        self._transition(
            request,
            RequestStatus.WITHDRAWN,
            actor,
            "Request withdrawn"
        )

    def _transition(
        self,
        request: ChangeRequest,
        new_status: RequestStatus,
        actor: str,
        reason: str
    ):
        if new_status not in self.ALLOWED_TRANSITIONS[request.status]:
            raise StateTransitionError(
                f"Invalid transition: {request.status.value} "
                f"to {new_status.value}"
            )

        old_status = request.status
        request.status = new_status

        event = {
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "from": old_status.value,
            "to": new_status.value,
            "actor": actor,
            "reason": reason
        }

        request.history.append(event)
        self._audit(actor, "STATE_CHANGE", request.request_id)

    def _get_request(self, request_id: str) -> ChangeRequest:
        try:
            return self.requests[request_id]
        except KeyError:
            raise ValidationError("Unknown change request.") from None

    def report(self) -> dict:
        counts = {
            status.value: sum(
                request.status == status
                for request in self.requests.values()
            )
            for status in RequestStatus
        }

        return {
            "project": self.project_name,
            "baseline_version": self.baseline.version,
            "scope_item_count": len(self.baseline.items),
            "approved_budget": self.approved_budget,
            "change_requests": len(self.requests),
            "status_counts": counts,
            "audit_events": len(self.audit_log)
        }

    def export_json(self, destination: Path):
        data = {
            "report": self.report(),
            "baseline": {
                "version": self.baseline.version,
                "items": [
                    {
                        **asdict(item),
                        "acceptance_criteria": list(item.acceptance_criteria)
                    }
                    for item in self.baseline.items.values()
                ]
            },
            "requests": [
                {
                    "request_id": request.request_id,
                    "title": request.title,
                    "status": request.status.value,
                    "change_type": request.change_type.value,
                    "priority": request.priority.value,
                    "requested_by": request.requested_by,
                    "affected_item_id": request.affected_item_id,
                    "decision_reason": request.decision_reason,
                    "history": request.history
                }
                for request in self.requests.values()
            ],
            "audit_log": self.audit_log
        }

        # Exclusive file permissions are preferable for sensitive production exports.
        destination.write_text(
            json.dumps(data, indent=2),
            encoding="utf-8"
        )


def run_demo():
    baseline = [
        ScopeItem(
            "DEL-001",
            "Authentication Module",
            "User authentication and access control",
            "Secure login service",
            ("MFA enabled", "Access logging enabled")
        ),
        ScopeItem(
            "DEL-002",
            "Reporting Module",
            "Project reporting functionality",
            "Management dashboard",
            ("Reports generated", "Data validated")
        )
    ]

    manager = ScopeManager(
        project_name="Enterprise Security Platform",
        baseline_items=baseline,
        approved_budget=50000,
        maximum_schedule_days=60,
        approval_limit=10000
    )

    new_item = ScopeItem(
        "DEL-003",
        "Audit Analytics",
        "Additional audit analytics functionality",
        "Audit analytics dashboard",
        ("Audit events searchable", "Export available")
    )

    request = manager.submit_change(
        title="Add audit analytics",
        description="Introduce an analytics dashboard for audit events.",
        change_type=ChangeType.ADDITION,
        requested_by="project_manager",
        affected_item_id="DEL-003",
        priority=Priority.HIGH,
        proposed_item=new_item
    )

    manager.assess_impact(
        request.request_id,
        "technical_lead",
        ImpactAssessment(
            cost_change=8000,
            schedule_change_days=12,
            resource_change=2,
            risk_level=Priority.MEDIUM,
            technical_impact="Requires additional reporting service.",
            operational_impact="Adds dashboard maintenance."
        )
    )

    manager.decide_change(
        request.request_id,
        "project_sponsor",
        Decision.APPROVE,
        "Within approved financial and schedule limits."
    )

    manager.implement_change(
        request.request_id,
        "project_manager"
    )

    assert request.status == RequestStatus.COMPLETED
    assert manager.baseline.version == 2
    assert "DEL-003" in manager.baseline.items

    print("\nPROJECT SCOPE REPORT")
    print(json.dumps(manager.report(), indent=2))

    output = Path("scope_management_report.json")
    manager.export_json(output)
    print(f"\nReport exported to: {output.resolve()}")

    # Invalid transitions and unauthorized decisions are rejected.
    try:
        manager.decide_change(
            request.request_id,
            "technical_lead",
            Decision.APPROVE,
            "Unauthorized approval"
        )
    except (AuthorizationError, StateTransitionError) as exc:
        print(f"Expected control: {exc}")


if __name__ == "__main__":
    run_demo()
