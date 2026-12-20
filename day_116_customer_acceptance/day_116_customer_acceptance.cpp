// Customer Acceptance, Day 116. Demonstrate that completed deliverables satisfy agreed acceptance criteria and obtain an authorized customer decision.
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
        {"AC01", "Core workflow operates as agreed", 1, 1, "HIGHER", 4, "pass (0/1)", "End-to-end test evidence is attached to the acceptance record."},
        {"AC02", "Role-based access behaves correctly", 1, 1, "HIGHER", 3, "pass (0/1)", "Positive and negative access tests are recorded."},
        {"AC03", "Performance target is achieved", 0, 1, "HIGHER", 4, "pass (0/1)", "Measured response time is outside the agreed criterion."},
        {"AC04", "User documentation is supplied", 1, 1, "HIGHER", 2, "pass (0/1)", "The approved user guide is included with the release."},
        {"AC05", "Customer representative signs acceptance", 0, 1, "HIGHER", 4, "pass (0/1)", "Formal customer authorization has not been recorded."},
};}
int main(){
 try{
  auto items=sampleData(); if(items.empty()) throw invalid_argument("At least one item is required.");
  double total=0,passed=0; int count=0;
  cout<<"CUSTOMER ACCEPTANCE - DAY 116\n"<<string(72,'-')<<"\n";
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
