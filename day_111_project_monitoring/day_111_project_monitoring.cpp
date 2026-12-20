// Project Monitoring, Day 111. Compare actual project performance with approved plans, detect deviation early, and trigger evidence-based corrective action.
// Fictional sample data. Confirm real sources, periods and thresholds before use.
#include <algorithm>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>
using namespace std;
const string MODE="standard";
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
vector<Assessment> sampleData() {
    return {
        {"M01", "Milestones completed", 78, 80, "HIGHER", 3, "%", "Completion is below the planned percentage."},
        {"M02", "Budget variance", 3.5, 5, "LOWER", 3, "%", "Cost variance is within the maximum tolerance."},
        {"M03", "Schedule slippage", 4, 2, "LOWER", 3, "days", "Slippage exceeds the agreed limit."},
        {"M04", "Risk responses completed", 90, 85, "HIGHER", 2, "%", "Mitigation completion is above target."},
        {"M05", "Deliverables accepted", 82, 80, "HIGHER", 2, "%", "Accepted deliverables are slightly ahead of plan."},
    };
}
void validate(const vector<Assessment>& items) {
    if(items.empty()) throw invalid_argument("At least one item is required.");
    for(const auto& x:items) {
        if(x.id.empty()||x.label.empty()||!isfinite(x.actual)||!isfinite(x.target)||
           x.actual<0||x.target<0||!isfinite(x.weight)||x.weight<=0)
            throw invalid_argument("Invalid assessment record: "+x.id);
        if(x.direction!="HIGHER"&&x.direction!="LOWER"&&x.direction!="COMPARE")
            throw invalid_argument("Unsupported direction: "+x.direction);
    }
}
int main() {
    try {
        auto items=sampleData(); validate(items);
        double total=0,passed=0,actualIndex=0,targetIndex=0; int count=0;
        cout<<"PROJECT MONITORING - DAY 111\n"<<string(72,'-')<<"\n";
        for(const auto& x:items) {
            total+=x.weight; actualIndex+=x.actual*x.weight; targetIndex+=x.target*x.weight;
            bool ok=x.passes(); if(ok){passed+=x.weight;++count;}
            cout<<x.id<<" | "<<x.label<<": "<<x.actual<<" "<<x.unit<<" vs "<<x.target<<" "<<x.unit
                <<" ["<<x.direction<<", weight "<<x.weight<<"] -> "<<(ok?"ON TARGET":"ACTION REQUIRED")<<"\n";
            if(!ok) cout<<"    Gap: "<<x.gap()<<" "<<x.unit<<"\n";
            cout<<"    "<<x.note<<"\n";
        }
        if(total<=0) throw invalid_argument("Total weight must be positive.");
        double rate=100*passed/total;
        cout<<string(72,'-')<<"\n"<<fixed<<setprecision(1)
            <<"Weighted pass rate: "<<rate<<"% ("<<count<<"/"<<items.size()<<" items passed)\n";
        if(MODE=="compare") {
            actualIndex/=total; targetIndex/=total;
            cout<<setprecision(2)<<"Weighted Agile fit: "<<actualIndex<<"; Traditional fit: "<<targetIndex<<"\n";
            cout<<"Decision signal: "<<(actualIndex>targetIndex?"Agile has higher fit":targetIndex>actualIndex?"Traditional has higher fit":"Weighted fit is equal")<<"\n";
            cout<<"Use the result as decision support, not as an automatic selection.\n";
        } else if(MODE=="rag") {
            cout<<"Overall status: "<<(rate>=80?"GREEN":rate>=60?"AMBER":"RED")<<"\n";
            cout<<"Escalate critical indicators even when the aggregate is favorable.\n";
        }
        cout<<"Priority follow-up:\n";
        for(const auto& x:items) if(!x.passes()) cout<<" - "<<x.label<<": "<<x.note<<"\n";
        return 0;
    } catch(const exception& e) { cerr<<"Assessment error: "<<e.what()<<"\n"; return 1; }
}
