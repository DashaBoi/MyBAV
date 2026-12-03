package com.mybav.be.service;

import java.time.*;
import java.util.*;

/** Two independent swap examples on the existing trial/supplemental demo accounts. */
public final class SwapDemoFixtures {
    private SwapDemoFixtures() {}
    public static final String A="mybav-reg-demo-trial",B="mybav-reg-demo-supplemental";
    public static final String TERM="swap-demo-term",MARKER="swap-demo-fixture";
    public record ClassPlan(String id,String course,int number,int weekday,int shift,String initialStudent) {}
    public static final List<ClassPlan> CLASSES=List.of(
        new ClassPlan("swap-demo-is22-01","IS22",1,1,1,A),
        new ClassPlan("swap-demo-is22-02","IS22",2,2,1,B),
        new ClassPlan("swap-demo-law01-01","LAW01",1,3,2,A),
        new ClassPlan("swap-demo-law01-02","LAW01",2,4,2,B),
        new ClassPlan("swap-demo-is21-01","IS21",1,3,2,B));
    public static Set<String> students(){return Set.of(A,B);}
    public static Set<String> sectionIds(){return CLASSES.stream().map(ClassPlan::id).collect(java.util.stream.Collectors.toUnmodifiableSet());}
    public static LocalDate firstMonday(LocalDate today){return today.plusDays(7+(8-today.getDayOfWeek().getValue())%7);}
    public static List<SwapRules.Slot> slots(ClassPlan section,LocalDate monday){
        var out=new ArrayList<SwapRules.Slot>();for(int week=0;week<6;week++)out.add(new SwapRules.Slot(monday.plusWeeks(week).plusDays(section.weekday()-1).toString(),section.shift()));
        return List.copyOf(out);
    }
    public static boolean belongs(String uid,String section,String term){return students().contains(uid)&&sectionIds().contains(section)&&TERM.equals(term);}
}
