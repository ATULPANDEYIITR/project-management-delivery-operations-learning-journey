// Project Handover, Day 117. Transfer deliverables, knowledge, documentation, access, support responsibilities, and operational ownership to the receiving team.
// Fictional learning data. Verify evidence, units, periods and controls before operational use.
#include <algorithm>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>
using namespace std;
struct Assessment {
 string id,label; double actual,target; string direction; double weight; string unit,note;
 bool passes() const {
  if(direction=="HIGHER") return actual>=target;
  if(direction=="LOWER") return actual<=target;
  return actual>target;
 }
 double gap() const {
  if(direction=="HIGHER") return max(0.0,target-actual);
  if(direction=="LOWER") return max(0.0,actual-target);
  return max(0.0,target-actual);
 }
};
vector<Assessment> sampleData(){return {
        {"H01", "Operations runbook", 1, 1, "HIGHER", 4, "complete (0/1)", "The receiving team can follow operating and recovery steps."},
        {"H02", "Architecture and configuration records", 1, 1, "HIGHER", 3, "complete (0/1)", "Current architecture and environment information is transferred."},
        {"H03", "Support owner and escalation contacts", 0, 1, "HIGHER", 4, "complete (0/1)", "Named operational owners and escalation routes are not confirmed."},
        {"H04", "Training and knowledge transfer", 0.8, 1, "HIGHER", 3, "proportion", "Training is partly complete and needs remaining evidence."},
        {"H05", "Access and permissions transferred", 1, 1, "HIGHER", 4, "complete (0/1)", "Access is transferred through the approved identity process."},
};}
int main(){
 try{
  auto items=sampleData(); if(items.empty()) throw invalid_argument("At least one item is required.");
  double total=0,passed=0; int count=0;
  cout<<"PROJECT HANDOVER - DAY 117\n"<<string(72,'-')<<"\n";
  for(const auto& x:items){
   if(!isfinite(x.actual)||!isfinite(x.target)||x.actual<0||x.target<0||x.weight<=0)
    throw invalid_argument("Invalid assessment values: "+x.id);
   if(x.direction!="HIGHER"&&x.direction!="LOWER"&&x.direction!="COMPARE")
    throw invalid_argument("Invalid direction: "+x.direction);
   total+=x.weight; bool ok=x.passes(); if(ok){passed+=x.weight;++count;}
   cout<<x.id<<" | "<<x.label<<": "<<x.actual<<" "<<x.unit<<" vs "<<x.target<<" "<<x.unit
       <<" ["<<x.direction<<"] -> "<<(ok?"ON TARGET":"ACTION REQUIRED")<<"\n";
   if(!ok) cout<<"    Gap: "<<x.gap()<<" "<<x.unit<<"\n";
   cout<<"    "<<x.note<<"\n";
  }
  cout<<string(72,'-')<<fixed<<setprecision(1)<<"\nWeighted pass rate: "<<100*passed/total
      <<"% ("<<count<<"/"<<items.size()<<" rows)\n";
  for(const auto& x:items) if(!x.passes()) cout<<"Follow-up: "<<x.label<<" - "<<x.note<<"\n";
  return 0;
 }catch(const exception& e){cerr<<"Assessment error: "<<e.what()<<"\n";return 1;}
}
