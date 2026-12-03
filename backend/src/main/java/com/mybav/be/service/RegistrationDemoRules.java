package com.mybav.be.service;

import com.google.cloud.Timestamp;
import java.time.Instant;
import java.util.*;

/** Fixed registration scenarios for three dedicated demo UIDs only. */
public final class RegistrationDemoRules {
    private RegistrationDemoRules() {}
    public record Scenario(String phase,String code,String uid,String termId,Instant now) {
        public String email() { return code.toLowerCase(Locale.ROOT)+"@mybav.example"; }
    }
    public static final List<Scenario> SCENARIOS=List.of(
        new Scenario("trial","26A4045832","mybav-reg-demo-trial","demo-reg-trial",Instant.parse("2026-12-07T00:00:00Z")),
        new Scenario("feedback","26A4046941","mybav-reg-demo-feedback","demo-reg-feedback",Instant.parse("2026-12-15T03:00:00Z")),
        new Scenario("supplemental","26A4048276","mybav-reg-demo-supplemental","demo-reg-supplemental",Instant.parse("2026-12-18T00:00:00Z")));
    public static Optional<Scenario> scenario(String uid) { return SCENARIOS.stream().filter(s->s.uid().equals(uid)).findFirst(); }
    private static final Map<String,String> COLLECTIONS=Map.of(
        "academic_terms","registration_demo_terms","class_sections","registration_demo_sections",
        "lessons","registration_demo_lessons","enrollments","registration_demo_enrollments","courses","registration_demo_courses","registration_allocations","registration_demo_allocations");
    public static String collection(String name,String uid) {
        return scenario(uid).isPresent()?COLLECTIONS.getOrDefault(name,name):name;
    }
    public static boolean access(String termId,Map<String,Object> term,String uid) {
        var demo=scenario(uid);
        if(demo.isEmpty()) return !termId.startsWith("demo-reg-")&&!Boolean.TRUE.equals(term.get("registrationDemo"));
        return demo.get().termId().equals(termId)&&Boolean.TRUE.equals(term.get("registrationDemo"))&&uid.equals(term.get("demoOwnerUid"));
    }
    public static Instant now(String termId,Map<String,Object> term,String uid,Instant actual) {
        if(!access(termId,term,uid))throw new IllegalArgumentException("Invalid registration demo scope");
        var demo=scenario(uid);
        if(demo.isEmpty())return actual;
        Object value=term.get("demoFrozenAt");
        Instant frozen=value instanceof Timestamp t?t.toDate().toInstant():null;
        if(!demo.get().now().equals(frozen))throw new IllegalArgumentException("Invalid demo clock");
        return frozen;
    }
}
