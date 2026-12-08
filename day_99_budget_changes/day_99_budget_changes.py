#!/usr/bin/env python3
"""
Budget Change Management System

Models budget baselines, cost change requests, financial approvals,
forecast revisions, spending controls, audit history, and budget reporting.

Python 3.10+
Standard library only.
"""

from __future__ import annotations

import json
import logging
import uuid

from dataclasses import dataclass, field
from datetime import datetime, timezone
from decimal import Decimal, InvalidOperation
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)

logger = logging.getLogger("budget_management")


class BudgetError(Exception):
    """Base exception for budget management."""


class ValidationError(BudgetError):
    pass


class AuthorizationError(BudgetError):
    pass


class StateTransitionError(BudgetError):
    pass


class BudgetStatus(Enum):
    DRAFT = "draft"
    SUBMITTED = "submitted"
    APPROVED = "approved"
    REJECTED = "rejected"
    IMPLEMENTED = "implemented"
    CANCELLED = "cancelled"


class ChangeType(Enum):
    INCREASE = "increase"
    DECREASE = "decrease"
    REALLOCATION = "reallocation"


class ApprovalRole(Enum):
    MANAGER = "manager"
    FINANCE = "finance"
    DIRECTOR = "director"


@dataclass
class BudgetLine:
    code: str
    name: str
    department: str
    baseline: Decimal
    actual: Decimal = Decimal("0")
    committed: Decimal = Decimal("0")
    contingency: Decimal = Decimal("0")

    def __post_init__(self):
        for field_name in (
            "baseline", "actual", "committed", "contingency"
        ):
            value = getattr(self, field_name)
            if not isinstance(value, Decimal):
                setattr(self, field_name, Decimal(str(value)))
            if getattr(self, field_name) < 0:
                raise ValidationError(
                    f"{field_name} cannot be negative"
                )

        if not self.code.strip() or not self.name.strip():
            raise ValidationError("Budget code and name are required")

        if self.actual + self.committed > self.baseline + self.contingency:
            raise ValidationError(
                f"Initial spending exceeds allocation for {self.code}"
            )

    @property
    def available(self) -> Decimal:
        return (
            self.baseline + self.contingency
            - self.actual - self.committed
        )

    @property
    def forecast(self) -> Decimal:
        return self.actual + self.committed

    @property
    def utilization(self) -> Decimal:
        allocation = self.baseline + self.contingency
        if allocation == 0:
            return Decimal("0")
        return self.forecast / allocation * Decimal("100")


@dataclass(frozen=True)
class Approval:
    approver: str
    role: ApprovalRole
    approved: bool
    comments: str
    timestamp: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
    )


@dataclass
class BudgetChange:
    change_id: str
    line_code: str
    change_type: ChangeType
    amount: Decimal
    reason: str
    requested_by: str
    status: BudgetStatus = BudgetStatus.DRAFT
    approvals: list[Approval] = field(default_factory=list)
    rejection_reason: Optional[str] = None
    created_at: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
    )

    def __post_init__(self):
        if self.amount <= 0:
            raise ValidationError("Change amount must be positive")
        if not self.reason.strip():
            raise ValidationError("Change justification is required")
        if not self.requested_by.strip():
            raise ValidationError("Requester is required")


class ApprovalPolicy:
    """Defines approval thresholds and separation of duties."""

    def __init__(self):
        self.thresholds = [
            (Decimal("10000"), {ApprovalRole.MANAGER}),
            (Decimal("50000"), {
                ApprovalRole.MANAGER,
                ApprovalRole.FINANCE
            }),
            (Decimal("1000000000000"), {
                ApprovalRole.MANAGER,
                ApprovalRole.FINANCE,
                ApprovalRole.DIRECTOR
            })
        ]

    def required_roles(self, amount: Decimal) -> set[ApprovalRole]:
        for threshold, roles in self.thresholds:
            if amount <= threshold:
                return set(roles)
        raise ValidationError("Unsupported change amount")

    def validate(
        self,
        change: BudgetChange,
        requester: str
    ) -> bool:
        required = self.required_roles(change.amount)

        valid_roles = {
            approval.role
            for approval in change.approvals
            if approval.approved
            and approval.approver != requester
        }

        rejected = any(
            not approval.approved
            for approval in change.approvals
        )

        return not rejected and required.issubset(valid_roles)


class BudgetManager:

    def __init__(
        self,
        organization: str,
        currency: str = "INR",
        audit_file: Optional[str] = None
    ):
        if not organization.strip():
            raise ValidationError("Organization is required")

        self.organization = organization
        self.currency = currency
        self.lines: dict[str, BudgetLine] = {}
        self.changes: dict[str, BudgetChange] = {}
        self.policy = ApprovalPolicy()
        self.audit_log: list[dict] = []
        self.audit_file = Path(audit_file) if audit_file else None

    def _audit(self, action: str, details: dict):
        event = {
            "event_id": str(uuid.uuid4()),
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "action": action,
            "details": details
        }

        self.audit_log.append(event)

        if self.audit_file:
            with self.audit_file.open("a", encoding="utf-8") as file:
                file.write(json.dumps(event, default=str) + "\n")

    def add_budget_line(self, line: BudgetLine):
        if line.code in self.lines:
            raise ValidationError("Budget code already exists")

        self.lines[line.code] = line

        self._audit("BUDGET_LINE_CREATED", {
            "code": line.code,
            "baseline": str(line.baseline)
        })

    def create_change(
        self,
        line_code: str,
        change_type: ChangeType,
        amount: Decimal,
        reason: str,
        requester: str,
        destination_code: Optional[str] = None
    ) -> BudgetChange:

        if line_code not in self.lines:
            raise ValidationError("Unknown budget line")

        if not isinstance(amount, Decimal):
            amount = Decimal(str(amount))

        change = BudgetChange(
            change_id=str(uuid.uuid4()),
            line_code=line_code,
            change_type=change_type,
            amount=amount,
            reason=reason,
            requested_by=requester
        )

        if change_type == ChangeType.REALLOCATION:
            if not destination_code or destination_code not in self.lines:
                raise ValidationError(
                    "Reallocation requires a valid destination"
                )
            if destination_code == line_code:
                raise ValidationError(
                    "Source and destination must differ"
                )

        if change_type != ChangeType.REALLOCATION and destination_code:
            raise ValidationError(
                "Destination is only valid for reallocations"
            )

        if change_type == ChangeType.DECREASE:
            if amount > self.lines[line_code].baseline:
                raise ValidationError(
                    "Reduction exceeds baseline"
                )

        if change_type == ChangeType.REALLOCATION:
            destination = self.lines[destination_code]
            source = self.lines[line_code]

            if amount > source.available:
                raise ValidationError(
                    "Insufficient available funds for reallocation"
                )

            if destination.department != source.department:
                raise ValidationError(
                    "Cross-department transfers require a separate "
                    "interdepartmental authorization workflow"
                )

        change_destination = destination_code

        self.changes[change.change_id] = change

        if change_destination:
            setattr(
                change,
                "_destination_code",
                change_destination
            )

        self._audit("CHANGE_CREATED", {
            "change_id": change.change_id,
            "line_code": line_code,
            "type": change_type.value,
            "amount": str(amount)
        })

        return change

    def submit(self, change_id: str):
        change = self._get_change(change_id)

        if change.status != BudgetStatus.DRAFT:
            raise StateTransitionError("Only draft changes can be submitted")

        change.status = BudgetStatus.SUBMITTED

        self._audit("CHANGE_SUBMITTED", {
            "change_id": change_id
        })

    def approve(
        self,
        change_id: str,
        approver: str,
        role: ApprovalRole,
        comments: str = ""
    ):
        change = self._get_change(change_id)

        if change.status != BudgetStatus.SUBMITTED:
            raise StateTransitionError(
                "Only submitted changes can receive approvals"
            )

        if approver == change.requested_by:
            raise AuthorizationError(
                "Requester cannot approve their own change"
            )

        if any(
            item.role == role
            for item in change.approvals
        ):
            raise AuthorizationError(
                f"Role {role.value} has already submitted a decision"
            )

        required = self.policy.required_roles(change.amount)

        if role not in required:
            raise AuthorizationError(
                "This role is not part of the required approval policy"
            )

        approval = Approval(
            approver=approver,
            role=role,
            approved=True,
            comments=comments
        )

        change.approvals.append(approval)

        self._audit("CHANGE_APPROVED", {
            "change_id": change_id,
            "approver": approver,
            "role": role.value
        })

        if self.policy.validate(change, change.requested_by):
            change.status = BudgetStatus.APPROVED

            self._audit("CHANGE_FULLY_APPROVED", {
                "change_id": change_id
            })

    def reject(
        self,
        change_id: str,
        approver: str,
        role: ApprovalRole,
        reason: str
    ):
        change = self._get_change(change_id)

        if change.status != BudgetStatus.SUBMITTED:
            raise StateTransitionError(
                "Only submitted changes can be rejected"
            )

        if approver == change.requested_by:
            raise AuthorizationError(
                "Requester cannot approve or reject their own change"
            )

        required = self.policy.required_roles(change.amount)

        if role not in required:
            raise AuthorizationError("Reviewer role is not authorized")

        if any(a.role == role for a in change.approvals):
            raise AuthorizationError("Role has already decided")

        if not reason.strip():
            raise ValidationError("Rejection reason is required")

        change.approvals.append(
            Approval(
                approver,
                role,
                False,
                reason
            )
        )

        change.status = BudgetStatus.REJECTED
        change.rejection_reason = reason

        self._audit("CHANGE_REJECTED", {
            "change_id": change_id,
            "approver": approver,
            "reason": reason
        })

    def implement(self, change_id: str):
        change = self._get_change(change_id)

        if change.status != BudgetStatus.APPROVED:
            raise StateTransitionError(
                "Only approved changes can be implemented"
            )

        source = self.lines[change.line_code]
        destination_code = getattr(
            change,
            "_destination_code",
            None
        )

        # Revalidate against the current budget state.
        if change.change_type == ChangeType.INCREASE:
            source.baseline += change.amount

        elif change.change_type == ChangeType.DECREASE:
            if (
                source.baseline - change.amount
                < source.actual + source.committed
            ):
                raise ValidationError(
                    "Reduction would leave insufficient allocation"
                )
            source.baseline -= change.amount

        elif change.change_type == ChangeType.REALLOCATION:
            destination = self.lines[destination_code]

            if change.amount > source.available:
                raise ValidationError(
                    "Source funds are no longer available"
                )

            source.baseline -= change.amount
            destination.baseline += change.amount

        change.status = BudgetStatus.IMPLEMENTED

        self._audit("CHANGE_IMPLEMENTED", {
            "change_id": change_id,
            "line_code": change.line_code,
            "amount": str(change.amount)
        })

    def record_expenditure(
        self,
        line_code: str,
        amount: Decimal,
        committed: bool = False
    ):
        if line_code not in self.lines:
            raise ValidationError("Unknown budget line")

        amount = Decimal(str(amount))

        if amount <= 0:
            raise ValidationError("Expenditure must be positive")

        line = self.lines[line_code]

        if amount > line.available:
            raise ValidationError(
                "Expenditure exceeds available allocation"
            )

        if committed:
            line.committed += amount
        else:
            line.actual += amount

        self._audit("EXPENDITURE_RECORDED", {
            "line_code": line_code,
            "amount": str(amount),
            "committed": committed
        })

    def report(self) -> dict:
        lines = []

        for line in self.lines.values():
            lines.append({
                "code": line.code,
                "name": line.name,
                "department": line.department,
                "baseline": str(line.baseline),
                "actual": str(line.actual),
                "committed": str(line.committed),
                "available": str(line.available),
                "forecast": str(line.forecast),
                "utilization_percent": str(
                    line.utilization.quantize(Decimal("0.01"))
                )
            })

        return {
            "organization": self.organization,
            "currency": self.currency,
            "budget_lines": lines,
            "change_counts": {
                status.value: sum(
                    c.status == status
                    for c in self.changes.values()
                )
                for status in BudgetStatus
            },
            "total_baseline": str(
                sum(
                    (x.baseline for x in self.lines.values()),
                    Decimal("0")
                )
            ),
            "audit_events": len(self.audit_log)
        }

    def _get_change(self, change_id: str) -> BudgetChange:
        try:
            return self.changes[change_id]
        except KeyError:
            raise ValidationError("Change request not found") from None


def run_demo():
    manager = BudgetManager(
        organization="Enterprise Technology Division",
        currency="INR"
    )

    manager.add_budget_line(
        BudgetLine(
            "IT-001",
            "Cloud Infrastructure",
            "Technology",
            Decimal("500000"),
            actual=Decimal("150000"),
            committed=Decimal("50000"),
            contingency=Decimal("25000")
        )
    )

    manager.add_budget_line(
        BudgetLine(
            "IT-002",
            "Cybersecurity Operations",
            "Technology",
            Decimal("300000"),
            actual=Decimal("100000"),
            committed=Decimal("25000")
        )
    )

    # Scenario 1: Additional cloud infrastructure allocation.
    increase = manager.create_change(
        line_code="IT-001",
        change_type=ChangeType.INCREASE,
        amount=Decimal("75000"),
        reason="Additional cloud storage and compute requirements",
        requester="project_manager"
    )

    manager.submit(increase.change_id)

    manager.approve(
        increase.change_id,
        "finance_manager",
        ApprovalRole.MANAGER,
        "Operational requirement verified"
    )

    manager.approve(
        increase.change_id,
        "finance_controller",
        ApprovalRole.FINANCE,
        "Funding available"
    )

    manager.implement(increase.change_id)

    # Scenario 2: Reallocate funds within the same department.
    transfer = manager.create_change(
        line_code="IT-002",
        change_type=ChangeType.REALLOCATION,
        amount=Decimal("20000"),
        reason="Transfer surplus to cloud operations",
        requester="department_manager",
        destination_code="IT-001"
    )

    manager.submit(transfer.change_id)

    manager.approve(
        transfer.change_id,
        "operations_manager",
        ApprovalRole.MANAGER
    )

    manager.approve(
        transfer.change_id,
        "finance_controller",
        ApprovalRole.FINANCE
    )

    manager.implement(transfer.change_id)

    # Record actual expenditure after approved allocation changes.
    manager.record_expenditure(
        "IT-001",
        Decimal("10000")
    )

    print(json.dumps(
        manager.report(),
        indent=4
    ))

    print("\nAll budget management checks passed.")


if __name__ == "__main__":
    run_demo()
