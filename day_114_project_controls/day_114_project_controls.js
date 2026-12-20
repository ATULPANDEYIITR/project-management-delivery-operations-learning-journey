"use strict";
/** Project Controls, Day 114. Apply control thresholds, approval points, and corrective actions to keep project changes and performance within authorized limits.
 * Fictional teaching data only. Confirm sources, periods and thresholds before real use.
 */
const MODE = "standard";
class Assessment {
    constructor(itemId,label,actual,target,direction,weight,unit,note) {
        if (!itemId.trim() || !label.trim()) throw new Error("Item ID and label are required.");
        if (![actual,target,weight].every(Number.isFinite) || actual<0 || target<0 || weight<=0)
            throw new Error("Values must be finite and non-negative; weight must be positive.");
        if (!["HIGHER","LOWER","COMPARE"].includes(direction)) throw new Error("Invalid direction.");
        Object.assign(this,{itemId,label,actual,target,direction,weight,unit,note});
    }
    passes() {
        if (this.direction==="HIGHER") return this.actual>=this.target;
        if (this.direction==="LOWER") return this.actual<=this.target;
        return this.actual>this.target;
    }
    gap() {
        if (this.direction==="HIGHER") return Math.max(0,this.target-this.actual);
        if (this.direction==="LOWER") return Math.max(0,this.actual-this.target);
        return Math.max(0,this.target-this.actual);
    }
}
function sampleData() {
    return [
        new Assessment("C01", "Unapproved scope changes", 3, 0, "LOWER", 4, "changes", "Any unapproved scope change breaches the governance rule."),
        new Assessment("C02", "Budget variance", 8, 5, "LOWER", 3, "%", "Cost variance is beyond the authorized tolerance."),
        new Assessment("C03", "Schedule slippage", 2, 2, "LOWER", 2, "days", "The schedule is exactly at the allowed limit."),
        new Assessment("C04", "Open high-severity defects", 3, 3, "LOWER", 3, "defects", "The defect count is at the quality control limit."),
    ];
}
function evaluate(items) {
    if (!items.length) throw new Error("At least one assessment item is required.");
    const total=items.reduce((v,x)=>v+x.weight,0);
    const passed=items.filter(x=>x.passes()).reduce((v,x)=>v+x.weight,0);
    const result={rate:100*passed/total,passedCount:items.filter(x=>x.passes()).length};
    if (MODE==="compare") {
        result.actualIndex=items.reduce((v,x)=>v+x.actual*x.weight,0)/total;
        result.targetIndex=items.reduce((v,x)=>v+x.target*x.weight,0)/total;
    }
    return result;
}
function main() {
    const items=sampleData(), result=evaluate(items);
    console.log("PROJECT CONTROLS - DAY 114");
    console.log("-".repeat(72));
    for (const x of items) {
        console.log(`${x.itemId} | ${x.label}: ${x.actual} ${x.unit} vs ${x.target} ${x.unit} [${x.direction}, weight ${x.weight}] -> ${x.passes()?"ON TARGET":"ACTION REQUIRED"}`);
        if (!x.passes()) console.log(`    Gap: ${x.gap()} ${x.unit}`);
        console.log(`    ${x.note}`);
    }
    console.log("-".repeat(72));
    console.log(`Weighted pass rate: ${result.rate.toFixed(1)}% (${result.passedCount}/${items.length} items passed)`);
    if (MODE==="compare") {
        console.log(`Weighted Agile fit: ${result.actualIndex.toFixed(2)}; Traditional fit: ${result.targetIndex.toFixed(2)}`);
        console.log("Decision signal:",result.actualIndex>result.targetIndex?"Agile has higher fit":result.targetIndex>result.actualIndex?"Traditional has higher fit":"Weighted fit is equal");
        console.log("Use the result as decision support, not as an automatic selection.");
    } else if (MODE==="rag") {
        console.log("Overall status:",result.rate>=80?"GREEN":result.rate>=60?"AMBER":"RED");
        console.log("Escalate critical indicators even when the aggregate is favorable.");
    }
    const gaps=items.filter(x=>!x.passes());
    if (gaps.length) { console.log("Priority follow-up:"); gaps.forEach(x=>console.log(` - ${x.label}: ${x.note}`)); }
    else console.log("All assessed items meet their targets.");
}
try { main(); } catch (error) { console.error("Assessment error:",error.message); process.exitCode=1; }
