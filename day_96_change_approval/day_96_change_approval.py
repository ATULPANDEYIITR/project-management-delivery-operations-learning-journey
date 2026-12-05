#!/usr/bin/env python3
"""
Change Approval Management System

Models IT change requests, risk assessment, approval policies,
review decisions, deployment controls, audit history, and rollback.
Uses only the Python standard library.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timezone
from enum import Enum
from typing import Optional
from uuid import uuid4
import json


class ChangeType(Enum):
    STANDARD = "standard"
    NORMAL = "normal"
    EMERGENCY = "emergency"


class RiskLevel(Enum):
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
    ROLLED_BACK = "rolled_back"


class Decision(Enum):
    APPROVE = "approve"
    REJECT = "reject"
    REQUEST_CHANGES = "request_changes"


@dataclass(frozen=True)
class User:
    user_id: str
    name: str
    roles: frozenset[str]
    active: bool = True


@dataclass
class Approval:
    approver_id: str
    decision: Decision
    comment: str
    created_at: datetime


@dataclass
class ChangeRequest:
    title: str
    description: str
    change_type: ChangeType
    requester_id: str
    affected_services: list[str]
    implementation_plan: str
    rollback_plan: str
    risk: RiskLevel
    impact: str
    testing_completed: bool
    maintenance_window: Optional[str] = None
    change_id: str = field(default_factory=lambda: str(uuid4()))
    status: ChangeStatus = ChangeStatus.DRAFT
    approvals: dict[str, Approval] = field(default_factory=dict)
    required_checks: set[str] = field(default_factory=set)
    passed_checks: set[str] = field(default_factory=set)
    history: list[dict] = field(default_factory=list)
    created_at: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
    )

    def record(self, action: str, actor: str, details: str = "") -> None:
        self.history.append({
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "action": action,
            "actor": actor,
            "details": details
        })


@dataclass(frozen=True)
class ApprovalPolicy:
    required_roles: frozenset[str]
    minimum_approvals: int
    separation_of_duties: bool = True
    require_testing: bool = True
    require_rollback_plan: bool = True
    require_checks: bool = True


class ChangeError(Exception):
    """Base exception for change-management failures."""


class ValidationError(ChangeError):
    pass


class AuthorizationError(ChangeError):
    pass


class InvalidTransitionError(ChangeError):
    pass


class ChangeManagementSystem:
    def __init__(self, users: list[User]):
        self.users = {user.user_id: user for user in users}
        self.changes: dict[str, ChangeRequest] = {}

        if len(self.users) != len(users):
            raise ValidationError("Duplicate user identifiers.")

        self.policies = {
            RiskLevel.LOW: ApprovalPolicy(
                frozenset({"team_lead"}), 1
            ),
            RiskLevel.MEDIUM: ApprovalPolicy(
                frozenset({"team_lead", "service_owner"}), 2
            ),
            RiskLevel.HIGH: ApprovalPolicy(
                frozenset({"service_owner", "security_officer"}),
                2
            ),
            RiskLevel.CRITICAL: ApprovalPolicy(
                frozenset({
                    "service_owner",
                    "security_officer",
                    "change_manager"
                }),
                3
            )
        }

    def get_user(self, user_id: str) -> User:
        user = self.users.get(user_id)
        if user is None or not user.active:
            raise AuthorizationError("User is missing or inactive.")
        return user

    def create_change(self, request: ChangeRequest) -> str:
        requester = self.get_user(request.requester_id)

        if not request.title.strip():
            raise ValidationError("Change title is required.")

        if len(request.description.strip()) < 10:
            raise ValidationError("Description is too short.")

        if not request.affected_services:
            raise ValidationError("At least one service is required.")

        if any(not service.strip() for service in request.affected_services):
            raise ValidationError("Service names cannot be empty.")

        if not request.implementation_plan.strip():
            raise ValidationError("Implementation plan is required.")

        if request.risk in {RiskLevel.HIGH, RiskLevel.CRITICAL}:
            if not request.rollback_plan.strip():
                raise ValidationError(
                    "High-risk changes require a rollback plan."
                )

        if request.requester_id not in self.users:
            raise AuthorizationError("Unknown requester.")

        request.record("created", requester.name)
        self.changes[request.change_id] = request
        return request.change_id

    def submit(self, change_id: str, actor_id: str) -> None:
        request = self._get_change(change_id)
        actor = self.get_user(actor_id)

        if actor_id != request.requester_id:
            raise AuthorizationError("Only the requester can submit.")

        self._transition(request, ChangeStatus.DRAFT,
                         ChangeStatus.SUBMITTED, actor.name)

        request.record("submitted", actor.name)

    def start_review(self, change_id: str, actor_id: str) -> None:
        request = self._get_change(change_id)
        actor = self.get_user(actor_id)

        if "change_manager" not in actor.roles:
            raise AuthorizationError("Change manager role required.")

        self._transition(
            request,
            ChangeStatus.SUBMITTED,
            ChangeStatus.UNDER_REVIEW,
            actor.name
        )

    def add_check(
        self,
        change_id: str,
        check_name: str,
        passed: bool,
        actor_id: str
    ) -> None:
        request = self._get_change(change_id)
        actor = self.get_user(actor_id)

        if request.status not in {
            ChangeStatus.SUBMITTED,
            ChangeStatus.UNDER_REVIEW
        }:
            raise InvalidTransitionError(
                "Checks cannot be changed in this state."
            )

        if not check_name.strip():
            raise ValidationError("Check name is required.")

        request.required_checks.add(check_name)

        if passed:
            request.passed_checks.add(check_name)
        else:
            request.passed_checks.discard(check_name)

        request.record(
            "status_check",
            actor.name,
            f"{check_name}: {'passed' if passed else 'failed'}"
        )

    def approve(
        self,
        change_id: str,
        approver_id: str,
        decision: Decision,
        comment: str
    ) -> None:
        request = self._get_change(change_id)
        approver = self.get_user(approver_id)

        if request.status != ChangeStatus.UNDER_REVIEW:
            raise InvalidTransitionError("Change is not under review.")

        if approver_id == request.requester_id:
            raise AuthorizationError(
                "Requesters cannot approve their own changes."
            )

        policy = self.policies[request.risk]

        if not (approver.roles & policy.required_roles):
            raise AuthorizationError(
                "Approver does not have an eligible role."
            )

        if approver_id in request.approvals:
            raise ValidationError(
                "This approver has already submitted a decision."
            )

        if not isinstance(decision, Decision):
            raise ValidationError("Invalid approval decision.")

        if not comment.strip():
            raise ValidationError("An approval comment is required.")

        request.approvals[approver_id] = Approval(
            approver_id=approver_id,
            decision=decision,
            comment=comment.strip(),
            created_at=datetime.now(timezone.utc)
        )

        request.record(
            "approval_decision",
            approver.name,
            decision.value
        )

        if decision == Decision.REJECT:
            request.status = ChangeStatus.REJECTED
            request.record("rejected", approver.name, comment)

        elif decision == Decision.REQUEST_CHANGES:
            request.status = ChangeStatus.DRAFT
            request.record("changes_requested", approver.name, comment)

    def evaluate(self, change_id: str) -> tuple[bool, list[str]]:
        request = self._get_change(change_id)
        policy = self.policies[request.risk]
        reasons = []

        if request.status != ChangeStatus.UNDER_REVIEW:
            reasons.append("Change is not under review.")

        if request.requester_id in request.approvals:
            reasons.append("Requester approval is invalid.")

        approvals = [
            approval
            for approval in request.approvals.values()
            if approval.decision == Decision.APPROVE
        ]

        eligible_roles = set()

        for approval in approvals:
            user = self.users.get(approval.approver_id)

            if user and user.active:
                eligible_roles.update(
                    user.roles & policy.required_roles
                )

        if len(approvals) < policy.minimum_approvals:
            reasons.append("Insufficient approval count.")

        missing_roles = policy.required_roles - eligible_roles

        if missing_roles:
            reasons.append(
                "Missing approval roles: " + ", ".join(sorted(missing_roles))
            )

        if policy.require_testing and not request.testing_completed:
            reasons.append("Testing has not been completed.")

        if policy.require_rollback_plan and not request.rollback_plan.strip():
            reasons.append("Rollback plan is missing.")

        if policy.require_checks:
            missing_checks = (
                request.required_checks - request.passed_checks
            )
            if missing_checks:
                reasons.append(
                    "Failed or missing checks: "
                    + ", ".join(sorted(missing_checks))
                )

        if not request.maintenance_window:
            reasons.append("Maintenance window is not defined.")

        return not reasons, reasons

    def finalize_approval(
        self, change_id: str, manager_id: str
    ) -> None:
        request = self._get_change(change_id)
        manager = self.get_user(manager_id)

        if "change_manager" not in manager.roles:
            raise AuthorizationError("Change manager role required.")

        eligible, reasons = self.evaluate(change_id)

        if not eligible:
            raise ValidationError("; ".join(reasons))

        request.status = ChangeStatus.APPROVED
        request.record("approved", manager.name)

    def schedule(self, change_id: str, actor_id: str) -> None:
        request = self._get_change(change_id)
        actor = self.get_user(actor_id)

        if "change_manager" not in actor.roles:
            raise AuthorizationError("Change manager role required.")

        self._transition(
            request,
            ChangeStatus.APPROVED,
            ChangeStatus.SCHEDULED,
            actor.name
        )

    def implement(self, change_id: str, actor_id: str) -> None:
        request = self._get_change(change_id)
        actor = self.get_user(actor_id)

        if "change_implementer" not in actor.roles:
            raise AuthorizationError("Implementer role required.")

        self._transition(
            request,
            ChangeStatus.SCHEDULED,
            ChangeStatus.IMPLEMENTING,
            actor.name
        )

    def complete(self, change_id: str, actor_id: str) -> None:
        request = self._get_change(change_id)
        actor = self.get_user(actor_id)

        if "change_implementer" not in actor.roles:
            raise AuthorizationError("Implementer role required.")

        self._transition(
            request,
            ChangeStatus.IMPLEMENTING,
            ChangeStatus.COMPLETED,
            actor.name
        )

    def fail(self, change_id: str, actor_id: str, reason: str) -> None:
        request = self._get_change(change_id)
        actor = self.get_user(actor_id)

        if "change_implementer" not in actor.roles:
            raise AuthorizationError("Implementer role required.")

        if request.status != ChangeStatus.IMPLEMENTING:
            raise InvalidTransitionError("Change is not being implemented.")

        if not reason.strip():
            raise ValidationError("Failure reason is required.")

        request.status = ChangeStatus.FAILED
        request.record("failed", actor.name, reason)

    def rollback(self, change_id: str, actor_id: str) -> None:
        request = self._get_change(change_id)
        actor = self.get_user(actor_id)

        if "change_implementer" not in actor.roles:
            raise AuthorizationError("Implementer role required.")

        if request.status != ChangeStatus.FAILED:
            raise InvalidTransitionError("Only failed changes can roll back.")

        if not request.rollback_plan.strip():
            raise ValidationError("Rollback plan is unavailable.")

        request.status = ChangeStatus.ROLLED_BACK
        request.record("rolled_back", actor.name)

    def cancel(self, change_id: str, actor_id: str) -> None:
        request = self._get_change(change_id)
        actor = self.get_user(actor_id)

        if actor_id != request.requester_id and (
            "change_manager" not in actor.roles
        ):
            raise AuthorizationError("Cancellation is not authorized.")

        if request.status not in {
            ChangeStatus.DRAFT,
            ChangeStatus.SUBMITTED,
            ChangeStatus.UNDER_REVIEW,
            ChangeStatus.APPROVED,
            ChangeStatus.SCHEDULED
        }:
            raise InvalidTransitionError("Change cannot be cancelled.")

        request.status = ChangeStatus.CANCELLED
        request.record("cancelled", actor.name)

    def _get_change(self, change_id: str) -> ChangeRequest:
        request = self.changes.get(change_id)
        if request is None:
            raise ValidationError("Change request does not exist.")
        return request

    @staticmethod
    def _transition(
        request: ChangeRequest,
        expected: ChangeStatus,
        target: ChangeStatus,
        actor: str
    ) -> None:
        if request.status != expected:
            raise InvalidTransitionError(
                f"Expected {expected.value}, got {request.status.value}."
            )

        request.status = target
        request.record("status_transition", actor, target.value)

    def report(self) -> dict:
        result = {
            status.value: 0 for status in ChangeStatus
        }

        for request in self.changes.values():
            result[request.status.value] += 1

        return {
            "total_changes": len(self.changes),
            "status_distribution": result
        }

    def export_audit(self, change_id: str, filename: str) -> None:
        request = self._get_change(change_id)

        # Prevent arbitrary directory traversal through the filename.
        if not filename.endswith(".json"):
            raise ValidationError("Audit export must use JSON.")

        data = {
            "change_id": request.change_id,
            "title": request.title,
            "status": request.status.value,
            "risk": request.risk.value,
            "history": request.history,
            "approvals": [
                {
                    "approver_id": approval.approver_id,
                    "decision": approval.decision.value,
                    "comment": approval.comment,
                    "created_at": approval.created_at.isoformat()
                }
                for approval in request.approvals.values()
            ]
        }

        with open(filename, "w", encoding="utf-8") as file:
            json.dump(data, file, indent=2)


def demonstration() -> None:
    users = [
        User("U01", "Ananya", frozenset({"requester"})),
        User("U02", "Rahul", frozenset({"team_lead"})),
        User("U03", "Priya", frozenset({"service_owner"})),
        User("U04", "Arjun", frozenset({"security_officer"})),
        User("U05", "Meera", frozenset({"change_manager"})),
        User("U06", "Dev", frozenset({"change_implementer"}))
    ]

    system = ChangeManagementSystem(users)

    change = ChangeRequest(
        title="Production database security upgrade",
        description="Upgrade database encryption and access controls.",
        change_type=ChangeType.NORMAL,
        requester_id="U01",
        affected_services=["customer-api", "transaction-db"],
        implementation_plan="Apply encryption configuration and validate.",
        rollback_plan="Restore the previous configuration and keys.",
        risk=RiskLevel.HIGH,
        impact="Temporary database maintenance.",
        testing_completed=True,
        maintenance_window="2026-12-08 01:00-03:00 UTC"
    )

    change_id = system.create_change(change)
    system.submit(change_id, "U01")
    system.start_review(change_id, "U05")

    system.add_check(change_id, "security_test", True, "U05")
    system.add_check(change_id, "integration_test", True, "U05")
    system.add_check(change_id, "backup_verification", True, "U05")

    system.approve(
        change_id, "U03", Decision.APPROVE,
        "Service impact and recovery plan reviewed."
    )
    system.approve(
        change_id, "U04", Decision.APPROVE,
        "Security controls validated."
    )

    eligible, reasons = system.evaluate(change_id)
    print("Merge/deployment approval eligibility:", eligible)
    print("Evaluation:", reasons)

    system.finalize_approval(change_id, "U05")
    system.schedule(change_id, "U05")
    system.implement(change_id, "U06")
    system.complete(change_id, "U06")

    print("Final status:", change.status.value)
    print("Report:", json.dumps(system.report(), indent=2))

    assert change.status == ChangeStatus.COMPLETED
    assert eligible
    assert len(change.approvals) == 2

    try:
        system.approve(
            change_id, "U02", Decision.APPROVE, "Late approval."
        )
    except ChangeError as error:
        print("Expected validation:", error)


if __name__ == "__main__":
    demonstration()
