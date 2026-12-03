package com.mybav.be.service;
import java.time.*;
import java.util.*;
public final class SwapRules {
 private SwapRules(){}
 public static final Duration TTL=Duration.ofDays(7);
 public static final ZoneId ZONE=ZoneId.of("Asia/Ho_Chi_Minh");
 private static final LocalTime[] START={LocalTime.of(7,30),LocalTime.of(9,45),LocalTime.of(13,0),LocalTime.of(15,15)};
 public static final class Rejected extends RuntimeException{private static final long serialVersionUID=1L;public final String code;public Rejected(String code){super(code);this.code=code;}}
 public static void require(boolean ok,String code){if(!ok)throw new Rejected(code);}
 public static String id(String s){require(s!=null&&!s.isBlank()&&s.length()<=180&&!s.contains("/"),"INVALID_REQUEST");return s;}
 public static boolean expired(Instant deadline,Instant now){return deadline==null||!now.isBefore(deadline);}
 public static String effective(String status,Instant deadline,Instant now){return Set.of("open","pending").contains(status)&&expired(deadline,now)?"expired":status;}
 public record Slot(String date,int shift){}
 public static boolean future(String day,int shift,Instant now){require(shift>=1&&shift<=4,"SCHEDULE_UNAVAILABLE");try{return LocalDate.parse(day).atTime(START[shift-1]).atZone(ZONE).toInstant().isAfter(now);}catch(Exception e){throw new Rejected("SCHEDULE_UNAVAILABLE");}}
 public static boolean conflicts(Collection<Slot> first,Collection<Slot> second){var seen=new HashSet<>(first);return second.stream().anyMatch(seen::contains);}
 public static boolean holds(String status){return Set.of("official","trial","pending_allocation").contains(status);}
 public static String pairReason(String fromId,String toId,String fromCourse,String toCourse,String fromTerm,String toTerm){
  if(fromId.equals(toId))return "SAME_SECTION";
  if(!fromCourse.equals(toCourse))return "DIFFERENT_COURSE";
  if(!fromTerm.equals(toTerm))return "DIFFERENT_TERM";
  return "";
 }
 public static boolean neutralCapacity(int enrolled,int capacity){return capacity>0&&enrolled>=1&&enrolled<=capacity;}
 public static String escape(String s){return s.replace("&","&amp;").replace("<","&lt;").replace(">","&gt;").replace("\"","&quot;");}
}
