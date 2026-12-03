package com.mybav.be.service;
import java.time.LocalDate;
import java.util.*;
public final class AdminMobileRules {
 private AdminMobileRules(){}
 public static boolean enrolled(String status){return Set.of("official","trial","pending_allocation").contains(status);}
 public static int priority(String status){return switch(status){case "official"->3;case "trial"->2;case "pending_allocation"->1;default->0;};}
 public static LocalDate monday(String raw){try{var date=LocalDate.parse(raw);if(!date.toString().equals(raw)||date.getDayOfWeek().getValue()!=1||date.getYear()<1900||date.getYear()>2200)throw new IllegalArgumentException();return date;}catch(Exception e){throw new IllegalArgumentException("INVALID_WEEK");}}
 public static String escape(String value){return value.replace("&","&amp;").replace("<","&lt;").replace(">","&gt;").replace("\"","&quot;").replace("'","&#39;");}
 public static String text(String raw,int max){String value=raw==null?"":raw.trim();if(value.isEmpty()||value.length()>max)throw new IllegalArgumentException("INVALID_NOTICE");return value;}
}
