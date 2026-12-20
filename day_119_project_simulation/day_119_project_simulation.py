#!/usr/bin/env python3
"""Project Simulation, Day 119. Use a simplified project model to explore how uncertain duration, cost, and contingency assumptions may affect delivery outcomes.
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
        Assessment("S01", "PERT expected duration", 24.2, 25, "LOWER", 4, "days", "Expected duration based on three-point estimates."),
        Assessment("S02", "Risk-adjusted duration", 28.5, 30, "LOWER", 4, "days", "Expected duration after identified schedule exposure."),
        Assessment("S03", "Contingency reserve", 6, 7, "HIGHER", 3, "days", "Available reserve is below the planned contingency target."),
        Assessment("S04", "Forecast final cost", 118, 125, "LOWER", 3, "thousand currency units", "Expected cost remains within the planning limit."),
    ]

def main():
    items=sample_data()
    if not items: raise ValueError("At least one item is required.")
    total=sum(x.weight for x in items)
    passed=sum(x.weight for x in items if x.passes())
    print("PROJECT SIMULATION - DAY 119")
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
