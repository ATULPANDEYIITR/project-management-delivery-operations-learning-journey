#!/usr/bin/env python3
"""
Change Impact Analysis Engine

Evaluates the potential impact of proposed changes across software
components, dependencies, services, tests, teams, and business processes.

Uses only Python standard-library modules.
"""

from __future__ import annotations

import json
import logging
from collections import defaultdict, deque
from dataclasses import asdict, dataclass, field
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)
logger = logging.getLogger("change_impact")


class ChangeType(str, Enum):
    CODE = "code"
    DATABASE = "database"
    API = "api"
    INFRASTRUCTURE = "infrastructure"
    CONFIGURATION = "configuration"
    SECURITY = "security"


class Criticality(str, Enum):
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    CRITICAL = "critical"


class ImpactLevel(str, Enum):
    NONE = "none"
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    CRITICAL = "critical"


@dataclass
class Component:
    component_id: str
    name: str
    category: str
    criticality: Criticality
    owner: str
    dependencies: set[str] = field(default_factory=set)
    estimated_recovery_hours: float = 1.0

    def validate(self) -> None:
        if not self.component_id.strip():
            raise ValueError("Component ID cannot be empty")
        if not self.name.strip():
            raise ValueError("Component name cannot be empty")
        if not self.owner.strip():
            raise ValueError("Component owner cannot be empty")
        if self.estimated_recovery_hours < 0:
            raise ValueError("Recovery time cannot be negative")


@dataclass
class ChangeRequest:
    change_id: str
    description: str
    change_type: ChangeType
    affected_components: set[str]
    severity: int
    probability: float
    breaking_change: bool = False

    def validate(self) -> None:
        if not self.change_id.strip():
            raise ValueError("Change ID is required")
        if not self.description.strip():
            raise ValueError("Change description is required")
        if not 1 <= self.severity <= 10:
            raise ValueError("Severity must be between 1 and 10")
        if not 0 <= self.probability <= 1:
            raise ValueError("Probability must be between 0 and 1")
        if not self.affected_components:
            raise ValueError("At least one affected component is required")


@dataclass
class ImpactResult:
    component_id: str
    component_name: str
    impact_level: ImpactLevel
    dependency_distance: int
    risk_score: float
    reasons: list[str]
    owner: str


class DependencyGraph:
    """Directed graph in which A -> B means A depends on B."""

    def __init__(self) -> None:
        self.components: dict[str, Component] = {}
        self.reverse_dependencies: dict[str, set[str]] = defaultdict(set)

    def add_component(self, component: Component) -> None:
        component.validate()
        if component.component_id in self.components:
            raise ValueError(
                f"Duplicate component: {component.component_id}"
            )
        self.components[component.component_id] = component

    def build(self) -> None:
        """Validate references and construct reverse dependency indexes."""
        self.reverse_dependencies.clear()

        for component in self.components.values():
            for dependency in component.dependencies:
                if dependency not in self.components:
                    raise ValueError(
                        f"{component.component_id} references "
                        f"unknown dependency {dependency}"
                    )
                self.reverse_dependencies[dependency].add(
                    component.component_id
                )

        self._validate_cycles()

    def _validate_cycles(self) -> None:
        """Detect dependency cycles using depth-first traversal."""
        visited: set[str] = set()
        active: set[str] = set()

        def visit(node: str) -> None:
            if node in active:
                raise ValueError(
                    f"Circular dependency detected at {node}"
                )
            if node in visited:
                return

            active.add(node)
            for dependency in self.components[node].dependencies:
                visit(dependency)
            active.remove(node)
            visited.add(node)

        for node in self.components:
            visit(node)

    def find_affected(self, changed: set[str]) -> dict[str, int]:
        """
        Find directly and indirectly affected components.

        Traversal follows reverse dependencies because a change in a
        dependency can affect the components that consume it.
        """
        distances: dict[str, int] = {}
        queue = deque()

        for component_id in changed:
            if component_id not in self.components:
                raise ValueError(
                    f"Unknown changed component: {component_id}"
                )
            distances[component_id] = 0
            queue.append(component_id)

        while queue:
            current = queue.popleft()
            next_distance = distances[current] + 1

            for dependent in self.reverse_dependencies[current]:
                if dependent not in distances:
                    distances[dependent] = next_distance
                    queue.append(dependent)

        return distances


class ImpactAnalyzer:
    """Combines dependency reachability and risk characteristics."""

    CRITICALITY_WEIGHT = {
        Criticality.LOW: 1.0,
        Criticality.MEDIUM: 1.5,
        Criticality.HIGH: 2.0,
        Criticality.CRITICAL: 3.0,
    }

    def __init__(self, graph: DependencyGraph):
        self.graph = graph

    @staticmethod
    def classify(score: float) -> ImpactLevel:
        if score >= 70:
            return ImpactLevel.CRITICAL
        if score >= 45:
            return ImpactLevel.HIGH
        if score >= 25:
            return ImpactLevel.MEDIUM
        if score > 0:
            return ImpactLevel.LOW
        return ImpactLevel.NONE

    def analyze(self, change: ChangeRequest) -> list[ImpactResult]:
        change.validate()

        distances = self.graph.find_affected(
            change.affected_components
        )

        results = []

        for component_id, distance in distances.items():
            component = self.graph.components[component_id]
            reasons = []

            if distance == 0:
                reasons.append("Directly modified component")
            else:
                reasons.append(
                    f"Dependent component at distance {distance}"
                )

            if component.criticality in (
                Criticality.HIGH,
                Criticality.CRITICAL
            ):
                reasons.append(
                    f"{component.criticality.value} business criticality"
                )

            if change.breaking_change:
                reasons.append("Breaking change")

            if change.change_type in (
                ChangeType.DATABASE,
                ChangeType.SECURITY,
                ChangeType.INFRASTRUCTURE
            ):
                reasons.append(
                    f"Sensitive change category: {change.change_type.value}"
                )

            # Risk score is a screening indicator, not a probability
            # of failure or a statistically calibrated prediction.
            proximity = 1.0 / (1.0 + distance)
            category_factor = (
                1.2 if change.change_type in (
                    ChangeType.SECURITY,
                    ChangeType.DATABASE
                ) else 1.0
            )
            breaking_factor = 1.25 if change.breaking_change else 1.0

            raw_score = (
                change.severity
                * 10
                * change.probability
                * proximity
                * self.CRITICALITY_WEIGHT[component.criticality]
                * category_factor
                * breaking_factor
            )

            score = round(min(100.0, raw_score), 2)

            results.append(
                ImpactResult(
                    component_id=component_id,
                    component_name=component.name,
                    impact_level=self.classify(score),
                    dependency_distance=distance,
                    risk_score=score,
                    reasons=reasons,
                    owner=component.owner
                )
            )

        return sorted(
            results,
            key=lambda result: (
                -result.risk_score,
                result.component_id
            )
        )


class ChangeImpactWorkflow:
    """Coordinates analysis, reporting, and persistence."""

    def __init__(self, analyzer: ImpactAnalyzer):
        self.analyzer = analyzer

    def execute(self, change: ChangeRequest) -> dict:
        results = self.analyzer.analyze(change)

        summary = {
            "change_id": change.change_id,
            "change_type": change.change_type.value,
            "total_affected_components": len(results),
            "critical_impacts": sum(
                r.impact_level == ImpactLevel.CRITICAL for r in results
            ),
            "high_impacts": sum(
                r.impact_level == ImpactLevel.HIGH for r in results
            ),
            "results": [
                {
                    **asdict(result),
                    "impact_level": result.impact_level.value
                }
                for result in results
            ]
        }

        return summary

    @staticmethod
    def save_report(report: dict, destination: str) -> None:
        path = Path(destination)

        # Refuse to overwrite an existing report accidentally.
        if path.exists():
            raise FileExistsError(
                f"Report already exists: {path}"
            )

        path.parent.mkdir(parents=True, exist_ok=True)

        temporary = path.with_suffix(path.suffix + ".tmp")

        try:
            temporary.write_text(
                json.dumps(report, indent=2),
                encoding="utf-8"
            )
            temporary.replace(path)
        except OSError:
            temporary.unlink(missing_ok=True)
            raise


def build_example_graph() -> DependencyGraph:
    graph = DependencyGraph()

    components = [
        Component(
            "database", "Customer Database", "database",
            Criticality.CRITICAL, "Database Team",
            estimated_recovery_hours=8
        ),
        Component(
            "auth", "Authentication Service", "service",
            Criticality.CRITICAL, "Security Team",
            {"database"}, 6
        ),
        Component(
            "customer_api", "Customer API", "api",
            Criticality.HIGH, "Backend Team",
            {"auth", "database"}, 4
        ),
        Component(
            "billing", "Billing Service", "service",
            Criticality.HIGH, "Finance Technology",
            {"customer_api"}, 5
        ),
        Component(
            "web", "Customer Web Application", "frontend",
            Criticality.MEDIUM, "Frontend Team",
            {"customer_api", "auth"}, 2
        ),
        Component(
            "analytics", "Analytics Platform", "data",
            Criticality.MEDIUM, "Data Team",
            {"database", "billing"}, 3
        ),
        Component(
            "notifications", "Notification Service", "service",
            Criticality.LOW, "Platform Team",
            {"customer_api"}, 1
        ),
    ]

    for component in components:
        graph.add_component(component)

    graph.build()
    return graph


def run_tests() -> None:
    graph = build_example_graph()
    analyzer = ImpactAnalyzer(graph)

    affected = graph.find_affected({"database"})

    assert affected["database"] == 0
    assert affected["auth"] == 1
    assert affected["customer_api"] == 1
    assert "billing" in affected
    assert "analytics" in affected

    change = ChangeRequest(
        change_id="CHG-2026-001",
        description="Modify customer database schema",
        change_type=ChangeType.DATABASE,
        affected_components={"database"},
        severity=9,
        probability=0.8,
        breaking_change=True
    )

    results = analyzer.analyze(change)
    assert len(results) == len(affected)
    assert results[0].risk_score >= results[-1].risk_score

    try:
        ChangeRequest(
            "INVALID", "Invalid severity", ChangeType.CODE,
            {"database"}, 11, 0.5
        ).validate()
    except ValueError:
        pass
    else:
        raise AssertionError("Invalid severity was accepted")

    # Unknown dependency detection.
    invalid_graph = DependencyGraph()
    invalid_graph.add_component(
        Component(
            "service_x", "Service X", "service",
            Criticality.LOW, "Team X", {"missing"}
        )
    )

    try:
        invalid_graph.build()
    except ValueError:
        pass
    else:
        raise AssertionError("Unknown dependency was accepted")

    logger.info("All tests passed")


def main() -> None:
    run_tests()

    graph = build_example_graph()
    analyzer = ImpactAnalyzer(graph)
    workflow = ChangeImpactWorkflow(analyzer)

    change = ChangeRequest(
        change_id="CHG-2026-002",
        description="Introduce a breaking database schema modification",
        change_type=ChangeType.DATABASE,
        affected_components={"database"},
        severity=9,
        probability=0.85,
        breaking_change=True
    )

    report = workflow.execute(change)

    print("\nCHANGE IMPACT ANALYSIS")
    print("=" * 65)
    print(f"Change: {change.change_id}")
    print(f"Description: {change.description}")
    print(f"Affected components: {report['total_affected_components']}")
    print(f"Critical impacts: {report['critical_impacts']}")
    print(f"High impacts: {report['high_impacts']}")

    print("\nCOMPONENT ANALYSIS")
    print("-" * 65)

    for result in report["results"]:
        print(
            f"{result['component_name']:<30} "
            f"{result['impact_level'].value:<10} "
            f"Risk: {result['risk_score']:>6.2f} "
            f"Distance: {result['dependency_distance']}"
        )
        for reason in result["reasons"]:
            print(f"    - {reason}")

    print("\nRECOMMENDED INVESTIGATION")
    owners = sorted({
        result["owner"]
        for result in report["results"]
        if result["impact_level"] in (
            ImpactLevel.HIGH,
            ImpactLevel.CRITICAL
        )
    })

    for owner in owners:
        print(f"- Coordinate validation with {owner}")

    print("\nAnalysis completed successfully.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, FileExistsError) as error:
        logger.error("Execution failed: %s", error)
        raise SystemExit(1)
