"use strict";
/** Lessons Learned, Day 118. Capture evidence-based project experience and turn it into practical recommendations that improve future work.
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
        new Assessment("L01", "Late stakeholder feedback", 4, 1, "LOWER", 3, "repeat events", "Repeated late feedback suggests earlier review checkpoints."),
        new Assessment("L02", "Incomplete environment documentation", 3, 1, "LOWER", 2, "repeat events", "Documentation gaps have appeared in several releases."),
        new Assessment("L03", "Early prototype reduced rework", 1, 2, "LOWER", 2, "repeat events", "Retain the useful practice and identify where it can be reused."),
        new Assessment("L04", "Vendor dependency not tracked", 3, 1, "LOWER", 3, "repeat events", "External dependencies need an owner and regular review."),
];}
function main(){
 const items=sampleData();
 if(!items.length) throw new Error("At least one item is required.");
 const total=items.reduce((n,x)=>n+x.weight,0);
 const passed=items.filter(x=>x.passes()).reduce((n,x)=>n+x.weight,0);
 console.log("LESSONS LEARNED - DAY 118");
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
