"use strict";
/** Project Closure, Day 115. Close a project by confirming deliverables, approvals, financial records, contracts, resources, and retained documentation.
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
        new Assessment("CL01", "Final deliverables approved", 1, 1, "HIGHER", 4, "complete (0/1)", "Authoritative deliverable approval is recorded."),
        new Assessment("CL02", "Financial reconciliation", 1, 1, "HIGHER", 3, "complete (0/1)", "Final commitments, invoices, and budget are reconciled."),
        new Assessment("CL03", "Critical open issues", 0, 0, "LOWER", 4, "issues", "No unresolved critical issue remains without approved disposition."),
        new Assessment("CL04", "Contractual obligations closed", 1, 1, "HIGHER", 3, "complete (0/1)", "Required vendor and contract close-out actions are complete."),
        new Assessment("CL05", "Project archive completeness", 0.9, 1, "HIGHER", 2, "proportion", "The archive still has records to verify."),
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
    console.log("PROJECT CLOSURE - DAY 115");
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
