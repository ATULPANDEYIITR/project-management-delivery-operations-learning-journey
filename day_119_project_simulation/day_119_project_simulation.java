// Project Simulation, Day 119. Use a simplified project model to explore how uncertain duration, cost, and contingency assumptions may affect delivery outcomes.
// Fictional learning data. Verify evidence, units, periods and controls before operational use.
import java.util.List;
import java.util.Locale;
class Day119ProjectSimulation {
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
            new Assessment("S01", "PERT expected duration", 24.2, 25, "LOWER", 4, "days", "Expected duration based on three-point estimates."),
            new Assessment("S02", "Risk-adjusted duration", 28.5, 30, "LOWER", 4, "days", "Expected duration after identified schedule exposure."),
            new Assessment("S03", "Contingency reserve", 6, 7, "HIGHER", 3, "days", "Available reserve is below the planned contingency target."),
            new Assessment("S04", "Forecast final cost", 118, 125, "LOWER", 3, "thousand currency units", "Expected cost remains within the planning limit."),
 );}
 static void report(List<Assessment> items){
  if(items.isEmpty()) throw new IllegalArgumentException("At least one item is required.");
  double total=0,passed=0; int count=0;
  System.out.println("PROJECT SIMULATION - DAY 119");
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
