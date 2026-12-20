"use strict";
/** Project Handover, Day 117. Transfer deliverables, knowledge, documentation, access, support responsibilities, and operational ownership to the receiving team.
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
        new Assessment("H01", "Operations runbook", 1, 1, "HIGHER", 4, "complete (0/1)", "The receiving team can follow operating and recovery steps."),
        new Assessment("H02", "Architecture and configuration records", 1, 1, "HIGHER", 3, "complete (0/1)", "Current architecture and environment information is transferred."),
        new Assessment("H03", "Support owner and escalation contacts", 0, 1, "HIGHER", 4, "complete (0/1)", "Named operational owners and escalation routes are not confirmed."),
        new Assessment("H04", "Training and knowledge transfer", 0.8, 1, "HIGHER", 3, "proportion", "Training is partly complete and needs remaining evidence."),
        new Assessment("H05", "Access and permissions transferred", 1, 1, "HIGHER", 4, "complete (0/1)", "Access is transferred through the approved identity process."),
];}
function main(){
 const items=sampleData();
 if(!items.length) throw new Error("At least one item is required.");
 const total=items.reduce((n,x)=>n+x.weight,0);
 const passed=items.filter(x=>x.passes()).reduce((n,x)=>n+x.weight,0);
 console.log("PROJECT HANDOVER - DAY 117");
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
