// Project Monitoring, Day 111. Compare actual project performance with approved plans, detect deviation early, and trigger evidence-based corrective action.
// Fictional sample data; verify source data and thresholds before real use.
import java.util.List;
import java.util.Locale;
class Day111ProjectMonitoring {
    static final String MODE="standard";
    record Assessment(String id,String label,double actual,double target,String direction,
                      double weight,String unit,String note) {
        Assessment {
            if(id==null||id.isBlank()||label==null||label.isBlank()||
               !Double.isFinite(actual)||!Double.isFinite(target)||actual<0||target<0||
               !Double.isFinite(weight)||weight<=0)
                throw new IllegalArgumentException("Invalid assessment record: "+id);
            if(!List.of("HIGHER","LOWER","COMPARE").contains(direction))
                throw new IllegalArgumentException("Unsupported direction: "+direction);
        }
        boolean passes() {
            if(direction.equals("HIGHER")) return actual>=target;
            if(direction.equals("LOWER")) return actual<=target;
            return actual>target;
        }
        double gap() {
            if(direction.equals("HIGHER")) return Math.max(0,target-actual);
            if(direction.equals("LOWER")) return Math.max(0,actual-target);
            return Math.max(0,target-actual);
        }
    }
    static List<Assessment> sampleData() {
        return List.of(
            new Assessment("M01", "Milestones completed", 78, 80, "HIGHER", 3, "%", "Completion is below the planned percentage."),
            new Assessment("M02", "Budget variance", 3.5, 5, "LOWER", 3, "%", "Cost variance is within the maximum tolerance."),
            new Assessment("M03", "Schedule slippage", 4, 2, "LOWER", 3, "days", "Slippage exceeds the agreed limit."),
            new Assessment("M04", "Risk responses completed", 90, 85, "HIGHER", 2, "%", "Mitigation completion is above target."),
            new Assessment("M05", "Deliverables accepted", 82, 80, "HIGHER", 2, "%", "Accepted deliverables are slightly ahead of plan."),
        );
    }
    static void report(List<Assessment> items) {
        if(items.isEmpty()) throw new IllegalArgumentException("At least one item is required.");
        double total=0,passed=0,aIndex=0,tIndex=0; int count=0;
        System.out.println("PROJECT MONITORING - DAY 111");
        System.out.println("-".repeat(72));
        for(Assessment x:items) {
            total+=x.weight(); aIndex+=x.actual()*x.weight(); tIndex+=x.target()*x.weight();
            boolean ok=x.passes(); if(ok){passed+=x.weight();count++;}
            System.out.printf(Locale.ROOT,"%s | %s: %.2f %s vs %.2f %s [%s, weight %.2f] -> %s%n",
                x.id(),x.label(),x.actual(),x.unit(),x.target(),x.unit(),x.direction(),x.weight(),
                ok?"ON TARGET":"ACTION REQUIRED");
            if(!ok) System.out.printf(Locale.ROOT,"    Gap: %.2f %s%n",x.gap(),x.unit());
            System.out.println("    "+x.note());
        }
        double rate=100*passed/total;
        System.out.printf(Locale.ROOT,"Weighted pass rate: %.1f%% (%d/%d items passed)%n",rate,count,items.size());
        if(MODE.equals("compare")) {
            aIndex/=total;tIndex/=total;
            System.out.printf(Locale.ROOT,"Weighted Agile fit: %.2f; Traditional fit: %.2f%n",aIndex,tIndex);
            System.out.println("Decision signal: "+(aIndex>tIndex?"Agile has higher fit":tIndex>aIndex?"Traditional has higher fit":"Weighted fit is equal"));
            System.out.println("Use the result as decision support, not as an automatic selection.");
        } else if(MODE.equals("rag")) {
            System.out.println("Overall status: "+(rate>=80?"GREEN":rate>=60?"AMBER":"RED"));
            System.out.println("Escalate critical indicators even when the aggregate is favorable.");
        }
        System.out.println("Priority follow-up:");
        for(Assessment x:items) if(!x.passes()) System.out.println(" - "+x.label()+": "+x.note());
    }
    public static void main(String[] args) {
        try { report(sampleData()); }
        catch(IllegalArgumentException e) { System.err.println("Assessment error: "+e.getMessage()); System.exit(1); }
    }
}
