package com.mybav.be.service;

import java.net.URI;
import java.util.Map;

/** Only HTTPS web links are returned to the client; account-private contacts are not fallback values. */
public final class LecturerFields {
    private LecturerFields() {}
    public static String text(Map<String,Object> m,String key){
        return m!=null && m.get(key) instanceof String s?s.trim():"";
    }
    public static String https(String raw){
        try{var uri=URI.create(raw);return "https".equalsIgnoreCase(uri.getScheme()) && uri.getHost()!=null
            && uri.getUserInfo()==null ? uri.toASCIIString():"";}catch(Exception ignored){return "";}
    }
    public static String publicEmail(Map<String,Object> staff){
        String email=text(staff,"publicEmail");
        return email.matches("[^\\s@]+@[^\\s@]+\\.[^\\s@]+")?email:"";
    }
    public static String publicPhone(Map<String,Object> staff){
        String phone=text(staff,"publicPhoneNumber");
        return phone.matches("[+0-9 ()-]{3,30}")?phone:"";
    }
}
