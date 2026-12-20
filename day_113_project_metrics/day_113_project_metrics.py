#!/usr/bin/env python3
"""Project Metrics, Day 113. Select and interpret quantitative measures for delivery flow, predictability, quality, and customer outcomes.
All values are fictional teaching data. Confirm sources, reporting periods and thresholds before real use.
"""
from dataclasses import dataclass
from math import isfinite

MODE = "standard"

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
        Assessment("P01", "Weekly throughput", 34, 30, "HIGHER", 2, "items per week", "Completed items exceed the operating target."),
        Assessment("P02", "Average cycle time", 4.2, 5, "LOWER", 3, "days", "Work completes within the maximum cycle-time target."),
        Assessment("P03", "Average lead time", 7, 8, "LOWER", 2, "days", "Request-to-delivery time meets target."),
        Assessment("P04", "Escaped defects", 2, 1, "LOWER", 3, "defects", "More defects reached users than permitted."),
        Assessment("P05", "Sprint predictability", 85, 80, "HIGHER", 2, "%", "Delivered work meets the expected proportion."),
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
    print("PROJECT METRICS - DAY 113")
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
