#!/usr/bin/env python3
"""Project Status Dashboard, Day 112. Combine schedule, cost, scope, and risk measures into a transparent status view for delivery teams and sponsors.
All values are fictional teaching data. Confirm sources, reporting periods and thresholds before real use.
"""
from dataclasses import dataclass
from math import isfinite

MODE = "rag"

@dataclass(frozen=True)
class Assessment:
    item_id: str
    label: str
    actual: float
    target: float
    direction: str
    weight: float
    unit: str
    note: str

    def __post_init__(self):
        if not self.item_id.strip() or not self.label.strip():
            raise ValueError("Item ID and label are required.")
        if not isfinite(self.actual) or not isfinite(self.target) or self.actual < 0 or self.target < 0:
            raise ValueError(f"Values must be finite and non-negative: {self.item_id}")
        if not isfinite(self.weight) or self.weight <= 0:
            raise ValueError(f"Weight must be positive: {self.item_id}")
        if self.direction not in {"HIGHER", "LOWER", "COMPARE"}:
            raise ValueError(f"Unsupported direction: {self.direction}")

    def passes(self):
        if self.direction == "HIGHER": return self.actual >= self.target
        if self.direction == "LOWER": return self.actual <= self.target
        return self.actual > self.target

    def gap(self):
        if self.direction == "HIGHER": return max(0.0, self.target - self.actual)
        if self.direction == "LOWER": return max(0.0, self.actual - self.target)
        return max(0.0, self.target - self.actual)

def sample_data():
    """Create the example records for this topic."""
    return [
        Assessment("D01", "Schedule adherence", 92, 95, "HIGHER", 3, "%", "Share of planned work completed by the reporting cut-off."),
        Assessment("D02", "Cost variance", 7, 5, "LOWER", 3, "%", "Cost variance exceeds its maximum threshold."),
        Assessment("D03", "Scope deliverables completed", 88, 85, "HIGHER", 2, "%", "Accepted scope completion is above target."),
        Assessment("D04", "Open critical risks", 4, 3, "LOWER", 3, "risks", "Unresolved critical risk count exceeds the threshold."),
        Assessment("D05", "Milestones with clear owners", 100, 100, "HIGHER", 1, "%", "Every tracked milestone has an accountable owner."),
    ]

def evaluate(items):
    """Return item counts and an importance-weighted pass percentage."""
    if not items: raise ValueError("At least one assessment item is required.")
    total = sum(x.weight for x in items)
    passed = sum(x.weight for x in items if x.passes())
    result = {"total": total, "passed": passed, "rate": 100 * passed / total,
              "passed_count": sum(x.passes() for x in items)}
    if MODE == "compare":
        result["actual_index"] = sum(x.actual*x.weight for x in items)/total
        result["target_index"] = sum(x.target*x.weight for x in items)/total
    return result

def main():
    items = sample_data()
    result = evaluate(items)
    print("PROJECT STATUS DASHBOARD - DAY 112")
    print("-" * 72)
    for x in items:
        status = "ON TARGET" if x.passes() else "ACTION REQUIRED"
        print(f"{x.item_id} | {x.label}: {x.actual:g} {x.unit} vs {x.target:g} {x.unit} "
              f"[{x.direction}, weight {x.weight:g}] -> {status}")
        if not x.passes(): print(f"    Gap: {x.gap():g} {x.unit}")
        print(f"    {x.note}")
    print("-" * 72)
    print(f"Weighted pass rate: {result['rate']:.1f}% "
          f"({result['passed_count']}/{len(items)} items passed)")
    if MODE == "compare":
        a, b = result["actual_index"], result["target_index"]
        print(f"Weighted Agile fit: {a:.2f}; Traditional fit: {b:.2f}")
        print("Decision signal:", "Agile has higher fit" if a>b else
              "Traditional has higher fit" if b>a else "Weighted fit is equal")
        print("Use the result as decision support, not as an automatic selection.")
    elif MODE == "rag":
        print("Overall status:", "GREEN" if result["rate"]>=80 else
              "AMBER" if result["rate"]>=60 else "RED")
        print("Escalate critical indicators even when the aggregate is favorable.")
    gaps = [x for x in items if not x.passes()]
    if gaps:
        print("Priority follow-up:")
        for x in gaps: print(f"  - {x.label}: {x.note}")
    else: print("All assessed items meet their targets.")

if __name__ == "__main__":
    try: main()
    except (ValueError, TypeError) as exc: raise SystemExit(f"Assessment error: {exc}")
