package com.mybav.be.service;

import java.util.*;

/** Unique courses only; exclusions do not earn curriculum credit; elective groups are capped. */
public final class ProgressCredits {
    private ProgressCredits() {}
    public record Item(String courseId,int credits,boolean counts,boolean passed,String electiveGroupId) {}
    public static int earned(List<Item> items,Map<String,Integer> electiveCaps) {
        Set<String> seen=new HashSet<>();Map<String,Integer> grouped=new HashMap<>();int required=0;
        for(var c:items){
            if(!c.counts()||!c.passed()||!seen.add(c.courseId()))continue;
            if(c.electiveGroupId()==null||c.electiveGroupId().isBlank())required+=c.credits();
            else grouped.merge(c.electiveGroupId(),c.credits(),Integer::sum);
        }
        for(var e:grouped.entrySet())required+=Math.min(e.getValue(),electiveCaps.getOrDefault(e.getKey(),e.getValue()));
        return required;
    }
}
