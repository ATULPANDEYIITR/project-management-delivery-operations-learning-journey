// Project Simulation, Day 119. Use a simplified project model to explore how uncertain duration, cost, and contingency assumptions may affect delivery outcomes.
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
        {"S01", "PERT expected duration", 24.2, 25, "LOWER", 4, "days", "Expected duration based on three-point estimates."},
        {"S02", "Risk-adjusted duration", 28.5, 30, "LOWER", 4, "days", "Expected duration after identified schedule exposure."},
        {"S03", "Contingency reserve", 6, 7, "HIGHER", 3, "days", "Available reserve is below the planned contingency target."},
        {"S04", "Forecast final cost", 118, 125, "LOWER", 3, "thousand currency units", "Expected cost remains within the planning limit."},
};}
int main(){
 try{
  auto items=sampleData(); if(items.empty()) throw invalid_argument("At least one item is required.");
  double total=0,passed=0; int count=0;
  cout<<"PROJECT SIMULATION - DAY 119\n"<<string(72,'-')<<"\n";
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
