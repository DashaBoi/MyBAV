package com.mybav.be.service;
import java.time.*;
import java.util.Set;
public final class TeachingLeaveRules {
 private TeachingLeaveRules() {}
 public static final ZoneId ZONE=ZoneId.of("Asia/Ho_Chi_Minh");
 private static final LocalTime[] START={LocalTime.of(7,30),LocalTime.of(9,45),LocalTime.of(13,0),LocalTime.of(15,15)};
 public static final class Rejected extends RuntimeException {
  private static final long serialVersionUID=1L;
  public final String code;
  public Rejected(String code){super(code);this.code=code;}
 }
 public static void require(boolean condition,String code){if(!condition)throw new Rejected(code);}
 public static String id(String raw){require(raw!=null&&!raw.isBlank()&&raw.length()<=180&&!raw.contains("/"),"INVALID_REQUEST");return raw;}
 public static LocalDate date(String raw){try{var d=LocalDate.parse(raw);require(d.toString().equals(raw),"INVALID_DATE");return d;}catch(Exception e){throw new Rejected("INVALID_DATE");}}
 public static int shift(Integer n){require(n!=null&&n>=1&&n<=4,"INVALID_SHIFT");return n;}
 public static boolean future(String date,int shift,Instant now){return date(date).atTime(START[shift(shift)-1]).atZone(ZONE).toInstant().isAfter(now);}
 public static String reason(String code,String detail){
  require(code!=null&&Set.of("busy","sick").contains(code),"INVALID_REASON");
  return "";
 }
 public static String room(String room,String mode){
  require(mode!=null&&Set.of("online","offline").contains(mode),"INVALID_MODE");
  if(mode.equals("online"))return "Online";
  String text=room==null?"":room.trim();require(!text.isEmpty()&&text.length()<=80,"ROOM_REQUIRED");return text;
 }
}
