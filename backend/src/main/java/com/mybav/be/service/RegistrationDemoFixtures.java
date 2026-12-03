package com.mybav.be.service;

import java.time.LocalDate;
import java.util.*;

/** Stable demo schedules; class 1 of course 2 overlaps the initial trial class. */
public final class RegistrationDemoFixtures {
    private RegistrationDemoFixtures() {}
    public static final int MIN_CREDITS=9,MAX_CREDITS=20,COURSE_COUNT=8;
    private static final int[][][] DAYS={{{1,3},{2,4}},{{1,3},{1,3}},{{2,4},{3,5}},{{1,2},{4,5}},{{2,4},{1,3}},{{5,6},{5,6}},{{6,7},{6,7}},{{1,3},{2,4}}};
    private static final int[][] SHIFTS={{2,2},{2,3},{3,4},{4,4},{1,1},{1,2},{3,4},{1,2}};
    public static List<RegistrationRules.Slot> slots(int course,int variant,LocalDate monday) {
        if(course<0||course>=COURSE_COUNT||variant<0||variant>1||monday.getDayOfWeek().getValue()!=1)throw new IllegalArgumentException("Invalid demo schedule");
        var out=new ArrayList<RegistrationRules.Slot>();
        for(int week=0;week<3;week++)for(int day:DAYS[course][variant])
            out.add(new RegistrationRules.Slot(monday.plusWeeks(week).plusDays(day-1).toString(),SHIFTS[course][variant]));
        return List.copyOf(out);
    }
    public static boolean initial(String phase,int course,int variant) {
        return (phase.equals("trial")&&course==0&&variant==0)||
            (phase.equals("feedback")&&((course==0&&variant==0)||(course==1&&variant==1)||(course==2&&variant==0)));
    }
}
