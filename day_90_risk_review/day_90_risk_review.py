#!/usr/bin/env python3
"""
Risk Review and Risk Management System

Implements:
- Risk identification and classification
- Inherent and residual risk assessment
- Likelihood and impact scoring
- Control effectiveness evaluation
- Risk ownership and accountability
- Risk review lifecycle
- Treatment planning
- Mitigation tracking
- Risk acceptance and escalation
- Audit history and reporting
"""

from __future__ import annotations

import json
import logging
import uuid

from dataclasses import dataclass, field, asdict
from datetime import datetime, timezone, timedelta
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)

logger = logging.getLogger("risk_review")


class RiskCategory(str, Enum):
    OPERATIONAL = "operational"
    FINANCIAL = "financial"
    CYBERSECURITY = "cybersecurity"
    COMPLIANCE = "compliance"
    STRATEGIC = "strategic"
    REPUTATIONAL = "reputational"
    TECHNOLOGICAL = "technological"


class RiskStatus(str, Enum):
    IDENTIFIED = "identified"
    ASSESSED = "assessed"
    UNDER_REVIEW = "under_review"
    TREATMENT_PLANNED = "treatment_planned"
    MITIGATING = "mitigating"
    ACCEPTED = "accepted"
    CLOSED = "closed"
    ESCALATED = "escalated"


class Treatment(str, Enum):
    AVOID = "avoid"
    MITIGATE = "mitigate"
    TRANSFER = "transfer"
    ACCEPT = "accept"


class ReviewDecision(str, Enum):
    APPROVE = "approve"
    REASSESS = "reassess"
    ESCALATE = "escalate"
    REJECT = "reject"


class ReviewError(Exception):
    """Base exception for risk review operations."""


class ValidationError(ReviewError):
    pass


class StateTransitionError(ReviewError):
    pass


class AuthorizationError(ReviewError):
    pass


@dataclass(frozen=True)
class RiskPolicy:
    low_max: int = 4
    medium_max: int = 9
    high_max: int = 16
    critical_max: int = 25
    maximum_acceptable_score: int = 9
    minimum_control_effectiveness: float = 0.70

    def __post_init__(self):
        if not (
            1 <= self.low_max < self.medium_max
            < self.high_max < self.critical_max <= 25
        ):
            raise ValidationError("Invalid risk classification thresholds.")

        if not 1 <= self.maximum_acceptable_score <= 25:
            raise ValidationError("Invalid acceptance threshold.")

        if not 0 <= self.minimum_control_effectiveness <= 1:
            raise ValidationError("Control effectiveness must be between 0 and 1.")

    def classify(self, score: int) -> str:
        if score <= self.low_max:
            return "LOW"
        if score <= self.medium_max:
            return "MEDIUM"
        if score <= self.high_max:
            return "HIGH"
        return "CRITICAL"


@dataclass
class Control:
    control_id: str
    description: str
    effectiveness: float
    implemented: bool
    evidence_reference: str

    def __post_init__(self):
        if not 0 <= self.effectiveness <= 1:
            raise ValidationError("Control effectiveness must be between 0 and 1.")

        if not self.description.strip():
            raise ValidationError("Control description is required.")

        if not self.control_id.strip():
            raise ValidationError("Control ID is required.")

    def effective_score(self, policy: RiskPolicy) -> float:
        if not self.implemented:
            return 0.0

        if not self.evidence_reference.strip():
            return 0.0

        return self.effectiveness


@dataclass
class Risk:
    title: str
    description: str
    category: RiskCategory
    likelihood: int
    impact: int
    owner: str
    risk_id: str = field(default_factory=lambda: str(uuid.uuid4()))
    status: RiskStatus = RiskStatus.IDENTIFIED
    controls: list[Control] = field(default_factory=list)
    treatment: Optional[Treatment] = None
    mitigation_plan: str = ""
    due_date: Optional[datetime] = None
    inherent_score: int = 0
    residual_score: int = 0
    created_at: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
    )
    updated_at: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
    )

    def __post_init__(self):
        if not self.title.strip() or not self.description.strip():
            raise ValidationError("Risk title and description are required.")

        if not self.owner.strip():
            raise ValidationError("Risk owner is required.")

        if not 1 <= self.likelihood <= 5:
            raise ValidationError("Likelihood must be between 1 and 5.")

        if not 1 <= self.impact <= 5:
            raise ValidationError("Impact must be between 1 and 5.")

        if self.due_date is not None and self.due_date.tzinfo is None:
            raise ValidationError("Due date must include a timezone.")


@dataclass
class Review:
    risk_id: str
    reviewer: str
    decision: ReviewDecision
    comments: str
    review_id: str = field(default_factory=lambda: str(uuid.uuid4()))
    reviewed_at: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
    )


@dataclass
class AuditEvent:
    event_id: str
    risk_id: str
    actor: str
    action: str
    details: str
    timestamp: datetime


class RiskManagementSystem:

    def __init__(self, policy: Optional[RiskPolicy] = None):
        self.policy = policy or RiskPolicy()
        self.risks: dict[str, Risk] = {}
        self.reviews: list[Review] = []
        self.audit_log: list[AuditEvent] = []

    def _audit(self, risk_id, actor, action, details):
        self.audit_log.append(
            AuditEvent(
                event_id=str(uuid.uuid4()),
                risk_id=risk_id,
                actor=actor,
                action=action,
                details=details,
                timestamp=datetime.now(timezone.utc)
            )
        )

    def register_risk(self, risk: Risk, actor: str) -> Risk:
        if risk.risk_id in self.risks:
            raise ValidationError("Duplicate risk identifier.")

        if not actor.strip():
            raise ValidationError("Actor is required.")

        risk.inherent_score = risk.likelihood * risk.impact
        risk.residual_score = risk.inherent_score
        risk.status = RiskStatus.ASSESSED

        self.risks[risk.risk_id] = risk

        self._audit(
            risk.risk_id,
            actor,
            "RISK_REGISTERED",
            f"Inherent score: {risk.inherent_score}"
        )

        return risk

    def add_control(
        self,
        risk_id: str,
        control: Control,
        actor: str
    ):
        risk = self._get_risk(risk_id)

        if risk.status in (RiskStatus.CLOSED, RiskStatus.ACCEPTED):
            raise StateTransitionError("Cannot modify a finalized risk.")

        if any(c.control_id == control.control_id for c in risk.controls):
            raise ValidationError("Duplicate control identifier.")

        risk.controls.append(control)
        risk.updated_at = datetime.now(timezone.utc)

        self._recalculate(risk)

        self._audit(
            risk_id,
            actor,
            "CONTROL_ADDED",
            control.description
        )

    def _recalculate(self, risk: Risk):
        """
        Multiple independent controls are modeled as sequential
        reductions in remaining exposure.

        This is a simulation assumption, not a universal risk formula.
        """
        remaining_exposure = float(risk.inherent_score)

        for control in risk.controls:
            effectiveness = control.effective_score(self.policy)
            remaining_exposure *= (1 - effectiveness)

        risk.residual_score = max(
            1 if risk.inherent_score > 0 else 0,
            round(remaining_exposure)
        )

        risk.updated_at = datetime.now(timezone.utc)

    def calculate_assessment(self, risk_id: str) -> dict:
        risk = self._get_risk(risk_id)

        return {
            "risk_id": risk.risk_id,
            "inherent_score": risk.inherent_score,
            "inherent_level": self.policy.classify(
                risk.inherent_score
            ),
            "residual_score": risk.residual_score,
            "residual_level": self.policy.classify(
                risk.residual_score
            ),
            "control_count": len(risk.controls),
            "effective_controls": sum(
                1 for c in risk.controls
                if c.effective_score(self.policy) >=
                self.policy.minimum_control_effectiveness
            )
        }

    def start_review(self, risk_id: str, actor: str):
        risk = self._get_risk(risk_id)

        if risk.status not in (
            RiskStatus.ASSESSED,
            RiskStatus.MITIGATING,
            RiskStatus.TREATMENT_PLANNED,
            RiskStatus.ESCALATED
        ):
            raise StateTransitionError(
                f"Cannot review risk in state {risk.status.value}."
            )

        risk.status = RiskStatus.UNDER_REVIEW
        risk.updated_at = datetime.now(timezone.utc)

        self._audit(
            risk_id, actor, "REVIEW_STARTED",
            "Risk assessment submitted for independent review."
        )

    def submit_review(
        self,
        risk_id: str,
        reviewer: str,
        decision: ReviewDecision,
        comments: str
    ) -> Review:

        risk = self._get_risk(risk_id)

        if risk.status != RiskStatus.UNDER_REVIEW:
            raise StateTransitionError("Risk is not under review.")

        if not reviewer.strip() or reviewer == risk.owner:
            raise AuthorizationError(
                "A non-owner reviewer is required."
            )

        if not comments.strip():
            raise ValidationError("Review comments are required.")

        review = Review(
            risk_id=risk_id,
            reviewer=reviewer,
            decision=decision,
            comments=comments
        )

        self.reviews.append(review)

        if decision == ReviewDecision.APPROVE:
            if (
                risk.residual_score >
                self.policy.maximum_acceptable_score
            ):
                risk.status = RiskStatus.ESCALATED
            elif risk.treatment is None:
                risk.status = RiskStatus.ASSESSED
            elif risk.treatment == Treatment.ACCEPT:
                risk.status = RiskStatus.ACCEPTED
            else:
                risk.status = RiskStatus.TREATMENT_PLANNED

        elif decision == ReviewDecision.REASSESS:
            risk.status = RiskStatus.ASSESSED

        elif decision == ReviewDecision.ESCALATE:
            risk.status = RiskStatus.ESCALATED

        elif decision == ReviewDecision.REJECT:
            risk.status = RiskStatus.ASSESSED

        risk.updated_at = datetime.now(timezone.utc)

        self._audit(
            risk_id,
            reviewer,
            "REVIEW_DECISION",
            decision.value
        )

        return review

    def assign_treatment(
        self,
        risk_id: str,
        treatment: Treatment,
        plan: str,
        due_date: Optional[datetime],
        actor: str
    ):
        risk = self._get_risk(risk_id)

        if risk.status in (RiskStatus.CLOSED, RiskStatus.ACCEPTED):
            raise StateTransitionError("Risk is finalized.")

        if not plan.strip():
            raise ValidationError("Treatment plan is required.")

        if due_date is not None:
            if due_date.tzinfo is None:
                raise ValidationError("Due date must be timezone-aware.")

            if due_date <= datetime.now(timezone.utc):
                raise ValidationError("Due date must be in the future.")

        risk.treatment = treatment
        risk.mitigation_plan = plan
        risk.due_date = due_date

        if treatment == Treatment.ACCEPT:
            if (
                risk.residual_score >
                self.policy.maximum_acceptable_score
            ):
                raise ValidationError(
                    "Residual exposure exceeds acceptance threshold."
                )
            risk.status = RiskStatus.TREATMENT_PLANNED

        elif treatment == Treatment.MITIGATE:
            risk.status = RiskStatus.TREATMENT_PLANNED

        elif treatment == Treatment.TRANSFER:
            risk.status = RiskStatus.TREATMENT_PLANNED

        elif treatment == Treatment.AVOID:
            risk.status = RiskStatus.TREATMENT_PLANNED

        risk.updated_at = datetime.now(timezone.utc)

        self._audit(
            risk_id, actor, "TREATMENT_ASSIGNED",
            f"{treatment.value}: {plan}"
        )

    def start_mitigation(self, risk_id: str, actor: str):
        risk = self._get_risk(risk_id)

        if risk.status != RiskStatus.TREATMENT_PLANNED:
            raise StateTransitionError("Treatment is not planned.")

        if risk.treatment != Treatment.MITIGATE:
            raise StateTransitionError(
                "Only mitigation treatment can enter this state."
            )

        risk.status = RiskStatus.MITIGATING
        risk.updated_at = datetime.now(timezone.utc)

        self._audit(risk_id, actor, "MITIGATION_STARTED", "")

    def close_risk(self, risk_id: str, actor: str, evidence: str):
        risk = self._get_risk(risk_id)

        if risk.status not in (
            RiskStatus.ACCEPTED,
            RiskStatus.MITIGATING
        ):
            raise StateTransitionError(
                "Risk must be accepted or under mitigation before closure."
            )

        if not evidence.strip():
            raise ValidationError("Closure evidence is required.")

        if (
            risk.status == RiskStatus.MITIGATING
            and risk.residual_score >
            self.policy.maximum_acceptable_score
        ):
            raise ValidationError(
                "Residual exposure remains above the closure threshold."
            )

        risk.status = RiskStatus.CLOSED
        risk.updated_at = datetime.now(timezone.utc)

        self._audit(
            risk_id, actor, "RISK_CLOSED", evidence
        )

    def _get_risk(self, risk_id: str) -> Risk:
        try:
            return self.risks[risk_id]
        except KeyError:
            raise ValidationError("Risk does not exist.") from None

    def overdue_risks(self) -> list[Risk]:
        now = datetime.now(timezone.utc)

        return [
            risk for risk in self.risks.values()
            if risk.due_date is not None
            and risk.due_date < now
            and risk.status not in (
                RiskStatus.CLOSED,
                RiskStatus.ACCEPTED
            )
        ]

    def dashboard(self) -> dict:
        counts = {
            level: 0
            for level in ("LOW", "MEDIUM", "HIGH", "CRITICAL")
        }

        for risk in self.risks.values():
            level = self.policy.classify(risk.residual_score)
            counts[level] += 1

        return {
            "total_risks": len(self.risks),
            "risk_levels": counts,
            "open_risks": sum(
                r.status != RiskStatus.CLOSED
                for r in self.risks.values()
            ),
            "under_review": sum(
                r.status == RiskStatus.UNDER_REVIEW
                for r in self.risks.values()
            ),
            "escalated": sum(
                r.status == RiskStatus.ESCALATED
                for r in self.risks.values()
            ),
            "overdue": len(self.overdue_risks())
        }

    def export_json(self, destination: Path):
        """
        Write a consistent snapshot using atomic replacement.
        """
        data = {
            "generated_at": datetime.now(timezone.utc).isoformat(),
            "policy": asdict(self.policy),
            "risks": [
                {
                    **asdict(risk),
                    "category": risk.category.value,
                    "status": risk.status.value,
                    "treatment": (
                        risk.treatment.value
                        if risk.treatment else None
                    )
                }
                for risk in self.risks.values()
            ],
            "reviews": [
                {
                    **asdict(review),
                    "decision": review.decision.value
                }
                for review in self.reviews
            ],
            "audit_log": [
                asdict(event)
                for event in self.audit_log
            ]
        }

        destination.parent.mkdir(parents=True, exist_ok=True)
        temporary = destination.with_suffix(
            destination.suffix + ".tmp"
        )

        try:
            temporary.write_text(
                json.dumps(data, indent=2, default=str),
                encoding="utf-8"
            )
            temporary.replace(destination)
        except OSError:
            temporary.unlink(missing_ok=True)
            raise

    def run_tests(self):
        assert len(self.risks) > 0

        for risk in self.risks.values():
            assert 1 <= risk.inherent_score <= 25
            assert 1 <= risk.residual_score <= 25
            assert risk.residual_score <= risk.inherent_score

        assert len(self.audit_log) > 0


def main():
    system = RiskManagementSystem()

    cybersecurity_risk = Risk(
        title="Unauthorized access to operational systems",
        description=(
            "Compromised credentials may provide unauthorized "
            "access to sensitive operational systems."
        ),
        category=RiskCategory.CYBERSECURITY,
        likelihood=4,
        impact=5,
        owner="Security Operations Manager"
    )

    system.register_risk(
        cybersecurity_risk,
        "Risk Management Officer"
    )

    system.add_control(
        cybersecurity_risk.risk_id,
        Control(
            control_id="CTRL-001",
            description="Multi-factor authentication",
            effectiveness=0.60,
            implemented=True,
            evidence_reference="AUDIT-MFA-2026-001"
        ),
        "Security Operations Manager"
    )

    system.add_control(
        cybersecurity_risk.risk_id,
        Control(
            control_id="CTRL-002",
            description="Privileged access monitoring",
            effectiveness=0.50,
            implemented=True,
            evidence_reference="AUDIT-PAM-2026-002"
        ),
        "Security Operations Manager"
    )

    assessment = system.calculate_assessment(
        cybersecurity_risk.risk_id
    )

    print("\nRISK ASSESSMENT")
    print(json.dumps(assessment, indent=2))

    system.assign_treatment(
        cybersecurity_risk.risk_id,
        Treatment.MITIGATE,
        "Strengthen privileged access monitoring and conduct "
        "periodic access certification.",
        datetime.now(timezone.utc) + timedelta(days=30),
        "Risk Manager"
    )

    system.start_review(
        cybersecurity_risk.risk_id,
        "Risk Manager"
    )

    system.submit_review(
        cybersecurity_risk.risk_id,
        "Independent Auditor",
        ReviewDecision.APPROVE,
        "Assessment and treatment plan reviewed. "
        "Residual exposure requires continued monitoring."
    )

    print("\nRISK DASHBOARD")
    print(json.dumps(system.dashboard(), indent=2))

    print("\nRISK REGISTER")
    for risk in system.risks.values():
        print(
            risk.title,
            "|",
            risk.status.value,
            "|",
            system.policy.classify(risk.residual_score)
        )

    system.run_tests()

    system.export_json(Path("risk_review_report.json"))

    print("\nValidation successful.")
    print("Report exported to risk_review_report.json")


if __name__ == "__main__":
    main()
