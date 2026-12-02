package com.mybav.be.service;
import java.time.*;
import java.util.*;
/** Pure rules shared by display checks and Firestore transaction validation. */
public final class RegistrationRules {
 private RegistrationRules(){}
 public static final Set<String> HOLDS=Set.of("trial","pending_allocation","official");
 public record Window(Instant first,Instant last){public boolean contains(Instant now){return first!=null&&last!=null&&!now.isBefore(first)&&now.isBefore(last);}}
 public record Policy(boolean enabled,Integer min,Integer max,Window trial,Window feedback,Window supplemental,boolean allowPassedRetake){
   public boolean valid(){return enabled&&min!=null&&max!=null&&min>=0&&max>0&&min<=max&&
     trial.first()!=null&&trial.last()!=null&&feedback.first()!=null&&feedback.last()!=null&&supplemental.first()!=null&&supplemental.last()!=null&&
     trial.first().isBefore(trial.last())&&!trial.last().isAfter(feedback.first())&&feedback.first().isBefore(feedback.last())&&
     !feedback.last().isAfter(supplemental.first())&&supplemental.first().isBefore(supplemental.last());}
   public String phase(Instant now){if(!valid())return "closed";return trial.contains(now)?"trial":feedback.contains(now)?"feedback":supplemental.contains(now)?"supplemental":"closed";}
 }
 public record Slot(String date,int shift){}
 public static boolean conflicts(Collection<Slot> first,Collection<Slot> second){Set<Slot> seen=new HashSet<>(first);return second.stream().anyMatch(seen::contains);}
 public static String failure(boolean inCurriculum,boolean activeCourse,boolean open,boolean scheduleReady,boolean prereqs,
   boolean passed,boolean allowRetake,boolean duplicate,boolean conflict,int currentCredits,int courseCredits,int max,int count,int capacity,String phase){
   if(!Set.of("trial","supplemental").contains(phase))return "REGISTRATION_CLOSED";
   if(!inCurriculum)return "NOT_IN_CURRICULUM";
   if(!activeCourse)return "COURSE_UNAVAILABLE";
   if(!open)return "SECTION_CLOSED";
   if(!scheduleReady)return "SCHEDULE_UNAVAILABLE";
   if(duplicate)return "DUPLICATE_COURSE";
   if(passed&&!allowRetake)return "ALREADY_PASSED";
   if(!prereqs)return "PREREQUISITE_MISSING";
   if(conflict)return "SCHEDULE_CONFLICT";
   if(currentCredits+courseCredits>max)return "MAX_CREDITS";
   if(capacity<=0||count>=capacity)return "SECTION_FULL";
   return "";
 }
}
