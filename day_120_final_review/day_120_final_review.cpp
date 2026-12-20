// Final Review, Day 120. Review the project management learning journey and assess whether core practices can be explained and applied consistently.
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
        {"F01", "Initiation and business justification", 4.2, 3, "HIGHER", 2, "score / 5", "Business need, charter, and feasibility are understood."},
        {"F02", "Scope, schedule, and cost planning", 3.8, 3, "HIGHER", 3, "score / 5", "Baselines and estimates are documented and traceable."},
        {"F03", "Quality, team, and communication", 3.4, 3, "HIGHER", 2, "score / 5", "Roles, quality checks, and communication practices are defined."},
        {"F04", "Risk, issue, and change control", 2.6, 3, "HIGHER", 3, "score / 5", "Risk responses and controlled changes need more practice."},
        {"F05", "Agile delivery and project monitoring", 3.7, 3, "HIGHER", 3, "score / 5", "Iteration planning and progress measures are applied."},
        {"F06", "Acceptance, handover, and closure", 3.1, 3, "HIGHER", 2, "score / 5", "Evidence and ownership transfer are close to target."},
};}
int main(){
 try{
  auto items=sampleData(); if(items.empty()) throw invalid_argument("At least one item is required.");
  double total=0,passed=0; int count=0;
  cout<<"FINAL REVIEW - DAY 120\n"<<string(72,'-')<<"\n";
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
