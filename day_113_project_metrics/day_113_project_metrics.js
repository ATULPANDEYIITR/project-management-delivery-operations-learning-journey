"use strict";
/** Project Metrics, Day 113. Select and interpret quantitative measures for delivery flow, predictability, quality, and customer outcomes.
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
        new Assessment("P01", "Weekly throughput", 34, 30, "HIGHER", 2, "items per week", "Completed items exceed the operating target."),
        new Assessment("P02", "Average cycle time", 4.2, 5, "LOWER", 3, "days", "Work completes within the maximum cycle-time target."),
        new Assessment("P03", "Average lead time", 7, 8, "LOWER", 2, "days", "Request-to-delivery time meets target."),
        new Assessment("P04", "Escaped defects", 2, 1, "LOWER", 3, "defects", "More defects reached users than permitted."),
        new Assessment("P05", "Sprint predictability", 85, 80, "HIGHER", 2, "%", "Delivered work meets the expected proportion."),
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
    console.log("PROJECT METRICS - DAY 113");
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
