// Project Handover, Day 117. Transfer deliverables, knowledge, documentation, access, support responsibilities, and operational ownership to the receiving team.
// Fictional learning data. Verify evidence, units, periods and controls before operational use.
import java.util.List;
import java.util.Locale;
class Day117ProjectHandover {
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
            new Assessment("H01", "Operations runbook", 1, 1, "HIGHER", 4, "complete (0/1)", "The receiving team can follow operating and recovery steps."),
            new Assessment("H02", "Architecture and configuration records", 1, 1, "HIGHER", 3, "complete (0/1)", "Current architecture and environment information is transferred."),
            new Assessment("H03", "Support owner and escalation contacts", 0, 1, "HIGHER", 4, "complete (0/1)", "Named operational owners and escalation routes are not confirmed."),
            new Assessment("H04", "Training and knowledge transfer", 0.8, 1, "HIGHER", 3, "proportion", "Training is partly complete and needs remaining evidence."),
            new Assessment("H05", "Access and permissions transferred", 1, 1, "HIGHER", 4, "complete (0/1)", "Access is transferred through the approved identity process."),
 );}
 static void report(List<Assessment> items){
  if(items.isEmpty()) throw new IllegalArgumentException("At least one item is required.");
  double total=0,passed=0; int count=0;
  System.out.println("PROJECT HANDOVER - DAY 117");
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
