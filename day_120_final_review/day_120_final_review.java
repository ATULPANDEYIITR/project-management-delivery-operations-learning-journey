// Final Review, Day 120. Review the project management learning journey and assess whether core practices can be explained and applied consistently.
// Fictional learning data. Verify evidence, units, periods and controls before operational use.
import java.util.List;
import java.util.Locale;
class Day120FinalReview {
 record Assessment(String id,String label,double actual,double target,String direction,
                    double weight,String unit,String note) {
  Assessment {
   if(id==null||id.isBlank()||label==null||label.isBlank()||
      !Double.isFinite(actual)||!Double.isFinite(target)||actual<0||target<0||
      !Double.isFinite(weight)||weight<=0)
    throw new IllegalArgumentException("Invalid assessment values: "+id);
   if(!List.of("HIGHER","LOWER","COMPARE").contains(direction))
    throw new IllegalArgumentException("Unsupported direction: "+direction);
  }
  boolean passes(){
   if(direction.equals("HIGHER")) return actual>=target;
   if(direction.equals("LOWER")) return actual<=target;
   return actual>target;
  }
  double gap(){
   if(direction.equals("HIGHER")) return Math.max(0,target-actual);
   if(direction.equals("LOWER")) return Math.max(0,actual-target);
   return Math.max(0,target-actual);
  }
 }
 static List<Assessment> sampleData(){return List.of(
            new Assessment("F01", "Initiation and business justification", 4.2, 3, "HIGHER", 2, "score / 5", "Business need, charter, and feasibility are understood."),
            new Assessment("F02", "Scope, schedule, and cost planning", 3.8, 3, "HIGHER", 3, "score / 5", "Baselines and estimates are documented and traceable."),
            new Assessment("F03", "Quality, team, and communication", 3.4, 3, "HIGHER", 2, "score / 5", "Roles, quality checks, and communication practices are defined."),
            new Assessment("F04", "Risk, issue, and change control", 2.6, 3, "HIGHER", 3, "score / 5", "Risk responses and controlled changes need more practice."),
            new Assessment("F05", "Agile delivery and project monitoring", 3.7, 3, "HIGHER", 3, "score / 5", "Iteration planning and progress measures are applied."),
            new Assessment("F06", "Acceptance, handover, and closure", 3.1, 3, "HIGHER", 2, "score / 5", "Evidence and ownership transfer are close to target."),
 );}
 static void report(List<Assessment> items){
  if(items.isEmpty()) throw new IllegalArgumentException("At least one item is required.");
  double total=0,passed=0; int count=0;
  System.out.println("FINAL REVIEW - DAY 120");
  System.out.println("-".repeat(72));
  for(Assessment x:items){
   total+=x.weight();
   boolean ok=x.passes(); if(ok){passed+=x.weight();count++;}
   System.out.printf(Locale.ROOT,"%s | %s: %.2f %s vs %.2f %s [%s] -> %s%n",
       x.id(),x.label(),x.actual(),x.unit(),x.target(),x.unit(),x.direction(),
       ok?"ON TARGET":"ACTION REQUIRED");
   if(!ok) System.out.printf(Locale.ROOT,"    Gap: %.2f %s%n",x.gap(),x.unit());
   System.out.println("    "+x.note());
  }
  System.out.printf(Locale.ROOT,"Weighted pass rate: %.1f%% (%d/%d rows)%n",100*passed/total,count,items.size());
  for(Assessment x:items) if(!x.passes()) System.out.println("Follow-up: "+x.label()+" - "+x.note());
 }
 public static void main(String[] args){
  try{report(sampleData());}
  catch(IllegalArgumentException e){System.err.println("Assessment error: "+e.getMessage());System.exit(1);}
 }
}
