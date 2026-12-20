"use strict";
/** Final Review, Day 120. Review the project management learning journey and assess whether core practices can be explained and applied consistently.
 * Fictional learning data. Validate evidence, units, dates and controls before operational use.
 */
class Assessment {
 constructor(id,label,actual,target,direction,weight,unit,note) {
  if(!id.trim()||!label.trim()) throw new Error("Item ID and label are required.");
  if(![actual,target,weight].every(Number.isFinite)||actual<0||target<0||weight<=0)
   throw new Error("Values must be finite and non-negative; weight must be positive.");
  if(!["HIGHER","LOWER","COMPARE"].includes(direction)) throw new Error("Unsupported direction.");
  Object.assign(this,{id,label,actual,target,direction,weight,unit,note});
 }
 passes() {
  if(this.direction==="HIGHER") return this.actual>=this.target;
  if(this.direction==="LOWER") return this.actual<=this.target;
  return this.actual>this.target;
 }
 gap() {
  if(this.direction==="HIGHER") return Math.max(0,this.target-this.actual);
  if(this.direction==="LOWER") return Math.max(0,this.actual-this.target);
  return Math.max(0,this.target-this.actual);
 }
}
function sampleData(){return [
        new Assessment("F01", "Initiation and business justification", 4.2, 3, "HIGHER", 2, "score / 5", "Business need, charter, and feasibility are understood."),
        new Assessment("F02", "Scope, schedule, and cost planning", 3.8, 3, "HIGHER", 3, "score / 5", "Baselines and estimates are documented and traceable."),
        new Assessment("F03", "Quality, team, and communication", 3.4, 3, "HIGHER", 2, "score / 5", "Roles, quality checks, and communication practices are defined."),
        new Assessment("F04", "Risk, issue, and change control", 2.6, 3, "HIGHER", 3, "score / 5", "Risk responses and controlled changes need more practice."),
        new Assessment("F05", "Agile delivery and project monitoring", 3.7, 3, "HIGHER", 3, "score / 5", "Iteration planning and progress measures are applied."),
        new Assessment("F06", "Acceptance, handover, and closure", 3.1, 3, "HIGHER", 2, "score / 5", "Evidence and ownership transfer are close to target."),
];}
function main(){
 const items=sampleData();
 if(!items.length) throw new Error("At least one item is required.");
 const total=items.reduce((n,x)=>n+x.weight,0);
 const passed=items.filter(x=>x.passes()).reduce((n,x)=>n+x.weight,0);
 console.log("FINAL REVIEW - DAY 120");
 console.log("-".repeat(72));
 for(const x of items){
  console.log(`${x.id} | ${x.label}: ${x.actual} ${x.unit} vs ${x.target} ${x.unit} [${x.direction}] -> ${x.passes()?"ON TARGET":"ACTION REQUIRED"}`);
  if(!x.passes()) console.log(`    Gap: ${x.gap()} ${x.unit}`);
  console.log(`    ${x.note}`);
 }
 console.log("-".repeat(72));
 console.log(`Weighted pass rate: ${(100*passed/total).toFixed(1)}% (${items.filter(x=>x.passes()).length}/${items.length} rows)`);
 items.filter(x=>!x.passes()).forEach(x=>console.log(`Follow-up: ${x.label} - ${x.note}`));
}
try{main();}catch(error){console.error("Assessment error:",error.message);process.exitCode=1;}
