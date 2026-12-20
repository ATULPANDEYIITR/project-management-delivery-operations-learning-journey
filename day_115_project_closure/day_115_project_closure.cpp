// Project Closure, Day 115. Close a project by confirming deliverables, approvals, financial records, contracts, resources, and retained documentation.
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
        {"CL01", "Final deliverables approved", 1, 1, "HIGHER", 4, "complete (0/1)", "Authoritative deliverable approval is recorded."},
        {"CL02", "Financial reconciliation", 1, 1, "HIGHER", 3, "complete (0/1)", "Final commitments, invoices, and budget are reconciled."},
        {"CL03", "Critical open issues", 0, 0, "LOWER", 4, "issues", "No unresolved critical issue remains without approved disposition."},
        {"CL04", "Contractual obligations closed", 1, 1, "HIGHER", 3, "complete (0/1)", "Required vendor and contract close-out actions are complete."},
        {"CL05", "Project archive completeness", 0.9, 1, "HIGHER", 2, "proportion", "The archive still has records to verify."},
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
        cout<<"PROJECT CLOSURE - DAY 115\n"<<string(72,'-')<<"\n";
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
