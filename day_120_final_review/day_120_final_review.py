#!/usr/bin/env python3
"""Final Review, Day 120. Review the project management learning journey and assess whether core practices can be explained and applied consistently.
Fictional teaching data only. Confirm real sources, units, periods and approval rules before use.
"""
from dataclasses import dataclass
from math import isfinite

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
            raise ValueError("Values must be finite and non-negative.")
        if not isfinite(self.weight) or self.weight <= 0:
            raise ValueError("Weight must be positive.")
        if self.direction not in {"HIGHER","LOWER","COMPARE"}:
            raise ValueError("Unsupported direction.")
    def passes(self):
        if self.direction=="HIGHER": return self.actual >= self.target
        if self.direction=="LOWER": return self.actual <= self.target
        return self.actual > self.target
    def gap(self):
        if self.direction=="HIGHER": return max(0.0,self.target-self.actual)
        if self.direction=="LOWER": return max(0.0,self.actual-self.target)
        return max(0.0,self.target-self.actual)

def sample_data():
    return [
        Assessment("F01", "Initiation and business justification", 4.2, 3, "HIGHER", 2, "score / 5", "Business need, charter, and feasibility are understood."),
        Assessment("F02", "Scope, schedule, and cost planning", 3.8, 3, "HIGHER", 3, "score / 5", "Baselines and estimates are documented and traceable."),
        Assessment("F03", "Quality, team, and communication", 3.4, 3, "HIGHER", 2, "score / 5", "Roles, quality checks, and communication practices are defined."),
        Assessment("F04", "Risk, issue, and change control", 2.6, 3, "HIGHER", 3, "score / 5", "Risk responses and controlled changes need more practice."),
        Assessment("F05", "Agile delivery and project monitoring", 3.7, 3, "HIGHER", 3, "score / 5", "Iteration planning and progress measures are applied."),
        Assessment("F06", "Acceptance, handover, and closure", 3.1, 3, "HIGHER", 2, "score / 5", "Evidence and ownership transfer are close to target."),
    ]

def main():
    items=sample_data()
    if not items: raise ValueError("At least one item is required.")
    total=sum(x.weight for x in items)
    passed=sum(x.weight for x in items if x.passes())
    print("FINAL REVIEW - DAY 120")
    print("-"*72)
    for x in items:
        print(f"{x.item_id} | {x.label}: {x.actual:g} {x.unit} vs {x.target:g} {x.unit} "
              f"[{x.direction}] -> {'ON TARGET' if x.passes() else 'ACTION REQUIRED'}")
        if not x.passes(): print(f"    Gap: {x.gap():g} {x.unit}")
        print(f"    {x.note}")
    print("-"*72)
    print(f"Weighted pass rate: {100*passed/total:.1f}% ({sum(x.passes() for x in items)}/{len(items)} rows)")
    for x in items:
        if not x.passes(): print(f"Follow-up: {x.label} - {x.note}")

if __name__=="__main__":
    try: main()
    except (ValueError,TypeError) as error: raise SystemExit(f"Assessment error: {error}")
