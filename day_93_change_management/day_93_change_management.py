#!/usr/bin/env python3
"""
Project Change Management System

Models the lifecycle of project changes:
submission, classification, impact assessment, approval,
scheduling, implementation, validation, closure, and rollback.

Python 3.10+
Standard library only.
"""

from __future__ import annotations

import json
import logging
import uuid

from dataclasses import dataclass, field, asdict
from datetime import datetime, timezone
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)

logger = logging.getLogger("change_management")


class ChangeError(Exception):
    """Base exception for change management failures."""


class ValidationError(ChangeError):
    pass


class TransitionError(ChangeError):
    pass


class AuthorizationError(ChangeError):
    pass


class ChangeType(Enum):
    SCOPE = "scope"
    SCHEDULE = "schedule"
    COST = "cost"
    QUALITY = "quality"
    TECHNICAL = "technical"
    SECURITY = "security"
    RESOURCE = "resource"


class Priority(Enum):
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    CRITICAL = "critical"


class ChangeStatus(Enum):
    SUBMITTED = "submitted"
    UNDER_REVIEW = "under_review"
    APPROVED = "approved"
    REJECTED = "rejected"
    SCHEDULED = "scheduled"
    IMPLEMENTING = "implementing"
    IMPLEMENTED = "implemented"
    VERIFIED = "verified"
    CLOSED = "closed"
    ROLLED_BACK = "rolled_back"


class Decision(Enum):
    APPROVE = "approve"
    REJECT = "reject"
    REQUEST_CHANGES = "request_changes"


ALLOWED_TRANSITIONS = {
    ChangeStatus.SUBMITTED: {
        ChangeStatus.UNDER_REVIEW
    },
    ChangeStatus.UNDER_REVIEW: {
        ChangeStatus.APPROVED,
        ChangeStatus.REJECTED,
        ChangeStatus.SUBMITTED
    },
    ChangeStatus.APPROVED: {
        ChangeStatus.SCHEDULED,
        ChangeStatus.ROLLED_BACK
    },
    ChangeStatus.REJECTED: set(),
    ChangeStatus.SCHEDULED: {
        ChangeStatus.IMPLEMENTING,
        ChangeStatus.ROLLED_BACK
    },
    ChangeStatus.IMPLEMENTING: {
        ChangeStatus.IMPLEMENTED,
        ChangeStatus.ROLLED_BACK
    },
    ChangeStatus.IMPLEMENTED: {
        ChangeStatus.VERIFIED,
        ChangeStatus.ROLLED_BACK
    },
    ChangeStatus.VERIFIED: {
        ChangeStatus.CLOSED,
        ChangeStatus.ROLLED_BACK
    },
    ChangeStatus.CLOSED: set(),
    ChangeStatus.ROLLED_BACK: set()
}


@dataclass(frozen=True)
class User:
    user_id: str
    name: str
    role: str
    permissions: frozenset[str]


@dataclass
class ImpactAssessment:
    cost_increase: float
    schedule_delay_days: int
    risk_score: int
    affected_teams: list[str]
    technical_impact: str
    mitigation_plan: str

    def validate(self) -> None:
        if self.cost_increase < 0:
            raise ValidationError("Cost increase cannot be negative.")

        if self.schedule_delay_days < 0:
            raise ValidationError("Schedule delay cannot be negative.")

        if not 1 <= self.risk_score <= 10:
            raise ValidationError("Risk score must be between 1 and 10.")

        if not self.affected_teams:
            raise ValidationError("At least one affected team is required.")

        if not self.technical_impact.strip():
            raise ValidationError("Technical impact is required.")

        if not self.mitigation_plan.strip():
            raise ValidationError("Mitigation plan is required.")


@dataclass
class Approval:
    reviewer_id: str
    decision: Decision
    comments: str
    timestamp: str


@dataclass
class ChangeRequest:
    change_id: str
    title: str
    description: str
    change_type: ChangeType
    priority: Priority
    requester_id: str
    baseline_cost: float
    baseline_duration_days: int

    status: ChangeStatus = ChangeStatus.SUBMITTED
    assessment: Optional[ImpactAssessment] = None
    approvals: list[Approval] = field(default_factory=list)
    history: list[dict] = field(default_factory=list)
    implementation_result: Optional[str] = None
    verification_result: Optional[str] = None
    rollback_reason: Optional[str] = None

    created_at: str = field(
        default_factory=lambda: datetime.now(timezone.utc).isoformat()
    )

    def record(self, action: str, actor: str, details: str = "") -> None:
        self.history.append({
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "action": action,
            "actor": actor,
            "details": details
        })


class ChangeManagementSystem:

    def __init__(
        self,
        project_name: str,
        approval_threshold: float = 10000,
        required_approvals: int = 2
    ):
        if not project_name.strip():
            raise ValidationError("Project name is required.")

        if approval_threshold < 0 or required_approvals < 1:
            raise ValidationError("Invalid governance configuration.")

        self.project_name = project_name
        self.approval_threshold = approval_threshold
        self.required_approvals = required_approvals

        self.users: dict[str, User] = {}
        self.requests: dict[str, ChangeRequest] = {}

    def register_user(self, user: User) -> None:
        if user.user_id in self.users:
            raise ValidationError("Duplicate user ID.")

        if not user.name.strip() or not user.role.strip():
            raise ValidationError("User name and role are required.")

        self.users[user.user_id] = user

    def authorize(self, user_id: str, permission: str) -> User:
        user = self.users.get(user_id)

        if user is None or permission not in user.permissions:
            raise AuthorizationError(
                f"User {user_id} lacks permission: {permission}"
            )

        return user

    def submit_change(
        self,
        requester_id: str,
        title: str,
        description: str,
        change_type: ChangeType,
        priority: Priority,
        baseline_cost: float,
        baseline_duration_days: int
    ) -> ChangeRequest:

        self.authorize(requester_id, "submit_change")

        if not title.strip() or not description.strip():
            raise ValidationError("Title and description are required.")

        if baseline_cost < 0 or baseline_duration_days < 0:
            raise ValidationError("Baseline values cannot be negative.")

        change_id = str(uuid.uuid4())

        request = ChangeRequest(
            change_id=change_id,
            title=title.strip(),
            description=description.strip(),
            change_type=change_type,
            priority=priority,
            requester_id=requester_id,
            baseline_cost=baseline_cost,
            baseline_duration_days=baseline_duration_days
        )

        request.record("submitted", requester_id)
        self.requests[change_id] = request

        logger.info("Change request submitted: %s", change_id)
        return request

    def get_request(self, change_id: str) -> ChangeRequest:
        request = self.requests.get(change_id)

        if request is None:
            raise ValidationError("Change request does not exist.")

        return request

    def transition(
        self,
        request: ChangeRequest,
        new_status: ChangeStatus,
        actor: str,
        details: str = ""
    ) -> None:

        if new_status not in ALLOWED_TRANSITIONS[request.status]:
            raise TransitionError(
                f"Invalid transition: {request.status.value} "
                f"to {new_status.value}"
            )

        previous = request.status
        request.status = new_status

        request.record(
            "status_transition",
            actor,
            f"{previous.value} -> {new_status.value}. {details}"
        )

    def assess_impact(
        self,
        change_id: str,
        assessor_id: str,
        assessment: ImpactAssessment
    ) -> None:

        self.authorize(assessor_id, "assess_impact")

        request = self.get_request(change_id)

        if request.status != ChangeStatus.SUBMITTED:
            raise TransitionError("Impact assessment requires submission state.")

        assessment.validate()
        request.assessment = assessment

        self.transition(
            request,
            ChangeStatus.UNDER_REVIEW,
            assessor_id,
            "Impact assessment completed."
        )

    def evaluate_approval_requirements(
        self,
        request: ChangeRequest
    ) -> int:

        if request.assessment is None:
            raise ValidationError("Impact assessment is missing.")

        required = self.required_approvals

        if request.assessment.cost_increase > self.approval_threshold:
            required += 1

        if request.assessment.risk_score >= 8:
            required += 1

        if request.change_type == ChangeType.SECURITY:
            required += 1

        return required

    def record_approval(
        self,
        change_id: str,
        reviewer_id: str,
        decision: Decision,
        comments: str
    ) -> None:

        reviewer = self.authorize(reviewer_id, "review_change")
        request = self.get_request(change_id)

        if request.status != ChangeStatus.UNDER_REVIEW:
            raise TransitionError("Request is not under review.")

        if reviewer_id == request.requester_id:
            raise AuthorizationError("Requesters cannot approve their own changes.")

        if any(a.reviewer_id == reviewer_id for a in request.approvals):
            raise ValidationError("Reviewer has already submitted a decision.")

        if not comments.strip():
            raise ValidationError("Review comments are required.")

        approval = Approval(
            reviewer_id=reviewer_id,
            decision=decision,
            comments=comments.strip(),
            timestamp=datetime.now(timezone.utc).isoformat()
        )

        request.approvals.append(approval)

        request.record(
            "review_decision",
            reviewer_id,
            decision.value
        )

        if decision == Decision.REJECT:
            self.transition(
                request,
                ChangeStatus.REJECTED,
                reviewer_id,
                comments
            )

        elif decision == Decision.REQUEST_CHANGES:
            self.transition(
                request,
                ChangeStatus.SUBMITTED,
                reviewer_id,
                comments
            )

        else:
            eligible_approvals = sum(
                1 for a in request.approvals
                if a.decision == Decision.APPROVE
            )

            required = self.evaluate_approval_requirements(request)

            if eligible_approvals >= required:
                self.transition(
                    request,
                    ChangeStatus.APPROVED,
                    reviewer_id,
                    f"{eligible_approvals} approvals obtained."
                )

    def schedule_change(
        self,
        change_id: str,
        manager_id: str
    ) -> None:

        self.authorize(manager_id, "schedule_change")
        request = self.get_request(change_id)

        if request.status != ChangeStatus.APPROVED:
            raise TransitionError("Only approved changes can be scheduled.")

        self.transition(
            request,
            ChangeStatus.SCHEDULED,
            manager_id
        )

    def implement_change(
        self,
        change_id: str,
        engineer_id: str,
        result: str
    ) -> None:

        self.authorize(engineer_id, "implement_change")
        request = self.get_request(change_id)

        if request.status != ChangeStatus.SCHEDULED:
            raise TransitionError("Change must be scheduled before implementation.")

        if not result.strip():
            raise ValidationError("Implementation result is required.")

        self.transition(
            request,
            ChangeStatus.IMPLEMENTING,
            engineer_id
        )

        request.implementation_result = result.strip()

        self.transition(
            request,
            ChangeStatus.IMPLEMENTED,
            engineer_id,
            result
        )

    def verify_change(
        self,
        change_id: str,
        verifier_id: str,
        passed: bool,
        evidence: str
    ) -> None:

        self.authorize(verifier_id, "verify_change")
        request = self.get_request(change_id)

        if request.status != ChangeStatus.IMPLEMENTED:
            raise TransitionError("Only implemented changes can be verified.")

        if verifier_id == request.requester_id:
            raise AuthorizationError(
                "Independent verification is required."
            )

        if not evidence.strip():
            raise ValidationError("Verification evidence is required.")

        request.verification_result = evidence.strip()

        if passed:
            self.transition(
                request,
                ChangeStatus.VERIFIED,
                verifier_id,
                evidence
            )
        else:
            self.rollback_change(
                change_id,
                verifier_id,
                "Verification failed: " + evidence
            )

    def close_change(self, change_id: str, manager_id: str) -> None:
        self.authorize(manager_id, "close_change")
        request = self.get_request(change_id)

        if request.status != ChangeStatus.VERIFIED:
            raise TransitionError("Only verified changes can be closed.")

        self.transition(
            request,
            ChangeStatus.CLOSED,
            manager_id
        )

    def rollback_change(
        self,
        change_id: str,
        operator_id: str,
        reason: str
    ) -> None:

        self.authorize(operator_id, "rollback_change")
        request = self.get_request(change_id)

        if request.status not in {
            ChangeStatus.APPROVED,
            ChangeStatus.SCHEDULED,
            ChangeStatus.IMPLEMENTING,
            ChangeStatus.IMPLEMENTED,
            ChangeStatus.VERIFIED
        }:
            raise TransitionError("Rollback is not permitted in this state.")

        if not reason.strip():
            raise ValidationError("Rollback reason is required.")

        request.rollback_reason = reason.strip()

        self.transition(
            request,
            ChangeStatus.ROLLED_BACK,
            operator_id,
            reason
        )

    def project_report(self) -> dict:
        counts = {
            status.value: 0
            for status in ChangeStatus
        }

        for request in self.requests.values():
            counts[request.status.value] += 1

        total_cost = sum(
            request.assessment.cost_increase
            for request in self.requests.values()
            if request.assessment is not None
        )

        return {
            "project": self.project_name,
            "total_requests": len(self.requests),
            "status_distribution": counts,
            "assessed_cost_increase": round(total_cost, 2)
        }

    def export_json(self, filename: str) -> None:
        """Export an audit snapshot without exposing user credentials."""

        data = []

        for request in self.requests.values():
            record = asdict(request)

            record["change_type"] = request.change_type.value
            record["priority"] = request.priority.value
            record["status"] = request.status.value

            record["approvals"] = [
                {
                    **asdict(approval),
                    "decision": approval.decision.value
                }
                for approval in request.approvals
            ]

            data.append(record)

        path = Path(filename)
        path.write_text(
            json.dumps(data, indent=2),
            encoding="utf-8"
        )


def run_demo() -> None:

    system = ChangeManagementSystem(
        project_name="Enterprise Infrastructure Modernization",
        approval_threshold=10000,
        required_approvals=2
    )

    users = [
        User(
            "U001", "Project Coordinator", "requester",
            frozenset({"submit_change"})
        ),
        User(
            "U002", "Technical Lead", "reviewer",
            frozenset({"assess_impact", "review_change", "verify_change"})
        ),
        User(
            "U003", "Finance Manager", "reviewer",
            frozenset({"review_change", "schedule_change", "close_change"})
        ),
        User(
            "U004", "Security Manager", "reviewer",
            frozenset({"review_change", "rollback_change"})
        ),
        User(
            "U005", "Implementation Engineer", "engineer",
            frozenset({"implement_change", "rollback_change"})
        )
    ]

    for user in users:
        system.register_user(user)

    request = system.submit_change(
        requester_id="U001",
        title="Upgrade enterprise database infrastructure",
        description="Upgrade database infrastructure to improve resilience.",
        change_type=ChangeType.TECHNICAL,
        priority=Priority.HIGH,
        baseline_cost=50000,
        baseline_duration_days=20
    )

    system.assess_impact(
        request.change_id,
        "U002",
        ImpactAssessment(
            cost_increase=12000,
            schedule_delay_days=3,
            risk_score=6,
            affected_teams=["Database", "Infrastructure", "Security"],
            technical_impact="Database downtime during migration.",
            mitigation_plan="Phased migration with tested backups."
        )
    )

    system.record_approval(
        request.change_id,
        "U003",
        Decision.APPROVE,
        "Financial allocation reviewed and accepted."
    )

    system.record_approval(
        request.change_id,
        "U004",
        Decision.APPROVE,
        "Security controls and migration risks reviewed."
    )

    system.schedule_change(request.change_id, "U003")

    system.implement_change(
        request.change_id,
        "U005",
        "Database upgrade completed successfully."
    )

    system.verify_change(
        request.change_id,
        "U002",
        True,
        "Integration, recovery and performance tests passed."
    )

    system.close_change(request.change_id, "U003")

    print("\nCHANGE REQUEST")
    print(json.dumps({
        "id": request.change_id,
        "title": request.title,
        "status": request.status.value,
        "approvals": len(request.approvals)
    }, indent=2))

    print("\nPROJECT REPORT")
    print(json.dumps(system.project_report(), indent=2))

    system.export_json("change_management_audit.json")


if __name__ == "__main__":
    try:
        run_demo()
    except ChangeError as error:
        logger.error("Change management failure: %s", error)
        raise SystemExit(1)
