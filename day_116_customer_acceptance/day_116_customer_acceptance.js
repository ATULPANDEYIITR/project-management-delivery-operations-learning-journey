"use strict";
/** Customer Acceptance, Day 116. Demonstrate that completed deliverables satisfy agreed acceptance criteria and obtain an authorized customer decision.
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
        new Assessment("AC01", "Core workflow operates as agreed", 1, 1, "HIGHER", 4, "pass (0/1)", "End-to-end test evidence is attached to the acceptance record."),
        new Assessment("AC02", "Role-based access behaves correctly", 1, 1, "HIGHER", 3, "pass (0/1)", "Positive and negative access tests are recorded."),
        new Assessment("AC03", "Performance target is achieved", 0, 1, "HIGHER", 4, "pass (0/1)", "Measured response time is outside the agreed criterion."),
        new Assessment("AC04", "User documentation is supplied", 1, 1, "HIGHER", 2, "pass (0/1)", "The approved user guide is included with the release."),
        new Assessment("AC05", "Customer representative signs acceptance", 0, 1, "HIGHER", 4, "pass (0/1)", "Formal customer authorization has not been recorded."),
];}
function main(){
 const items=sampleData();
 if(!items.length) throw new Error("At least one item is required.");
 const total=items.reduce((n,x)=>n+x.weight,0);
 const passed=items.filter(x=>x.passes()).reduce((n,x)=>n+x.weight,0);
 console.log("CUSTOMER ACCEPTANCE - DAY 116");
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
