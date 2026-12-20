// Lessons Learned, Day 118. Capture evidence-based project experience and turn it into practical recommendations that improve future work.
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
        {"L01", "Late stakeholder feedback", 4, 1, "LOWER", 3, "repeat events", "Repeated late feedback suggests earlier review checkpoints."},
        {"L02", "Incomplete environment documentation", 3, 1, "LOWER", 2, "repeat events", "Documentation gaps have appeared in several releases."},
        {"L03", "Early prototype reduced rework", 1, 2, "LOWER", 2, "repeat events", "Retain the useful practice and identify where it can be reused."},
        {"L04", "Vendor dependency not tracked", 3, 1, "LOWER", 3, "repeat events", "External dependencies need an owner and regular review."},
};}
int main(){
 try{
  auto items=sampleData(); if(items.empty()) throw invalid_argument("At least one item is required.");
  double total=0,passed=0; int count=0;
  cout<<"LESSONS LEARNED - DAY 118\n"<<string(72,'-')<<"\n";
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
