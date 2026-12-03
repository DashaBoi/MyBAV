package com.mybav.be.config;

import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.auth.*;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.service.RegistrationDemoRules;
import com.mybav.be.service.RegistrationDemoRules.Scenario;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.*;
import java.util.*;
import java.util.concurrent.TimeUnit;

/** Explicit, repeatable fixture creation. Real students and classes are read-only. */
@Component
@Profile("seed-registration-demo")
public class RegistrationDemoSeed implements CommandLineRunner {
    private static final List<String> SOURCE_CODES=List.of("26A4040710","26A4041167","26A4040716","26A4041176",
        "26A4041179","26A4041178","26A4041194","26A4041644");
    private static final ZoneId ZONE=ZoneId.of("Asia/Ho_Chi_Minh");
    private final FirebaseApp app;
    private final boolean apply,reset;
    private final String password;
    public RegistrationDemoSeed(FirebaseApp app,@Value("${mybav.demo.apply:false}") boolean apply,
        @Value("${mybav.demo.reset:false}") boolean reset,@Value("${MYBAV_DEMO_PASSWORD:}") String password) {
        this.app=app;this.apply=apply;this.reset=reset;this.password=password;
    }
    private record Source(DocumentSnapshot profile,DocumentSnapshot user) {}
    private record Write(DocumentReference ref,Map<String,Object> data) {}
    private static String s(DocumentSnapshot d,String key){return d!=null&&d.exists()&&d.get(key) instanceof String v?v:"";}
    private static Timestamp time(Instant i){return Timestamp.ofTimeSecondsAndNanos(i.getEpochSecond(),i.getNano());}
    private static Timestamp date(LocalDate d){return time(d.atStartOfDay(ZONE).toInstant());}
    private static String enrollmentId(String uid,String section)throws Exception {
        return "reg_"+HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest((uid+"\u0000"+section).getBytes(StandardCharsets.UTF_8)));
    }
    private static UserRecord find(FirebaseAuth auth,String value,boolean email)throws FirebaseAuthException {
        try{return email?auth.getUserByEmail(value):auth.getUser(value);}
        catch(FirebaseAuthException e){if(e.getAuthErrorCode()==AuthErrorCode.USER_NOT_FOUND)return null;throw e;}
    }
    private static void owned(DocumentSnapshot document,String uid) {
        if(document.exists()&&(!Boolean.TRUE.equals(document.getBoolean("registrationDemo"))||!uid.equals(s(document,"demoOwnerUid"))))
            throw new IllegalStateException("Refusing to overwrite non-demo document: "+document.getReference().getPath());
    }
    private static Map<String,Object> tagged(Scenario scenario,Map<String,Object> fields) {
        var out=new HashMap<>(fields);out.put("registrationDemo",true);out.put("demoOwnerUid",scenario.uid());
        out.put("updatedAt",FieldValue.serverTimestamp());return out;
    }
    @Override public void run(String...args)throws Exception {
        var db=FirestoreClient.getFirestore(app);
        if(!"mybav-7d5fb".equals(db.getOptions().getProjectId()))throw new IllegalStateException("Expected Firebase project mybav-7d5fb");
        var sources=new ArrayList<Source>();
        for(String code:SOURCE_CODES){
            var profiles=db.collection("student_profiles").whereEqualTo("studentCode",code).limit(2).get().get(30,TimeUnit.SECONDS).getDocuments();
            if(profiles.isEmpty())profiles=db.collection("student_profiles").whereEqualTo("studentCode",code.toLowerCase(Locale.ROOT)).limit(2).get().get(30,TimeUnit.SECONDS).getDocuments();
            if(profiles.size()>1)throw new IllegalStateException("Duplicate studentCode: "+code);
            if(profiles.isEmpty())continue;
            var profile=profiles.getFirst();var user=db.collection("users").document(profile.getId()).get().get(30,TimeUnit.SECONDS);
            if("student".equals(s(user,"role"))&&!s(user,"fullName").isBlank())sources.add(new Source(profile,user));
        }
        if(sources.size()<3)throw new IllegalStateException("Need at least 3 of the existing 8 CNTT students. No writes were made.");
        // Use existing curriculum/course records rather than inventing names or credits.
        var source=sources.getFirst();String curriculumId=s(source.profile(),"curriculumId");
        if(curriculumId.isBlank())throw new IllegalStateException("Source student has no curriculumId");
        var curriculum=db.collection("curricula").document(curriculumId).get().get(30,TimeUnit.SECONDS);
        var courseIds=new LinkedHashSet<String>();
        if(curriculum.exists()&&curriculum.get("courseRequirements") instanceof List<?> requirements)
            for(Object raw:requirements)if(raw instanceof Map<?,?> m&&m.get("courseId") instanceof String id&&!id.isBlank())courseIds.add(id);
        var courses=new ArrayList<DocumentSnapshot>();
        for(String id:courseIds){
            var course=db.collection("courses").document(id).get().get(30,TimeUnit.SECONDS);
            if(!course.exists()||!Boolean.TRUE.equals(course.getBoolean("isActive"))||!(course.get("credits") instanceof Number n)||n.intValue()!=3)continue;
            if(course.get("prerequisiteCourseIds") instanceof List<?> prerequisites&&!prerequisites.isEmpty())continue;
            courses.add(course);if(courses.size()==4)break;
        }
        if(courses.size()!=4)throw new IllegalStateException("Need 4 active 3-credit courses without prerequisites in the source curriculum. No writes were made.");
        var teachers=db.collection("users").whereEqualTo("role","lecturer").get().get(30,TimeUnit.SECONDS).getDocuments().stream()
            .filter(d->Boolean.TRUE.equals(d.getBoolean("isActive"))).sorted(Comparator.comparing(DocumentSnapshot::getId)).toList();
        if(teachers.isEmpty())throw new IllegalStateException("Need an active lecturer. No writes were made.");
        var auth=FirebaseAuth.getInstance(app);var existingAuth=new HashMap<String,UserRecord>();
        var plan=new ArrayList<Write>();var deletions=new ArrayList<DocumentReference>();
        LocalDate base=LocalDate.of(2026,12,7);Timestamp realNow=Timestamp.now();
        for(int index=0;index<RegistrationDemoRules.SCENARIOS.size();index++){
            var scenario=RegistrationDemoRules.SCENARIOS.get(index);var person=sources.get(index);
            System.out.println("DEMO "+scenario.phase()+" | "+s(person.user(),"fullName")+" | "+scenario.code()+" | "+scenario.email());
            var byUid=find(auth,scenario.uid(),false);var byEmail=find(auth,scenario.email(),true);
            if(byEmail!=null&&!scenario.uid().equals(byEmail.getUid()))throw new IllegalStateException("Demo email already belongs to another account");
            if(byUid!=null&&(!scenario.email().equalsIgnoreCase(byUid.getEmail())||byUid.isDisabled()))throw new IllegalStateException("Demo UID is occupied or disabled");
            existingAuth.put(scenario.uid(),byUid);
            for(String code:List.of(scenario.code(),scenario.code().toLowerCase(Locale.ROOT)))
                for(var p:db.collection("student_profiles").whereEqualTo("studentCode",code).get().get(30,TimeUnit.SECONDS).getDocuments())
                    if(!p.getId().equals(scenario.uid()))throw new IllegalStateException("Student code is already in use: "+code);
            var userRef=db.collection("users").document(scenario.uid());var profileRef=db.collection("student_profiles").document(scenario.uid());
            var oldUser=userRef.get().get(30,TimeUnit.SECONDS);var oldProfile=profileRef.get().get(30,TimeUnit.SECONDS);owned(oldUser,scenario.uid());owned(oldProfile,scenario.uid());
            if(oldUser.exists()&&!"student".equals(s(oldUser,"role")))throw new IllegalStateException("Demo account has a different role");
            var account=tagged(scenario,Map.of("fullName",s(person.user(),"fullName"),"email",scenario.email(),"role","student","isActive",true));
            if(!oldUser.exists()){account.put("createdAt",realNow);account.put("preferredLanguage","vi");account.put("notificationPreferences",Map.of("general",true,"scheduleReminders",false,"classChanges",true));}
            plan.add(new Write(userRef,account));
            String planId=scenario.termId()+"-curriculum";
            var profile=tagged(scenario,Map.of("studentCode",scenario.code(),"cohortClassCode",s(person.profile(),"cohortClassCode"),
                "programCode",s(person.profile(),"programCode"),"department",s(person.profile(),"department"),"curriculumId",planId,"entryAcademicYear",2023,"registrationRevision",0));
            plan.add(new Write(profileRef,profile));
            var requirements=new ArrayList<Map<String,Object>>();
            for(var course:courses)requirements.add(Map.of("courseId",course.getId(),"credits",3,"requirementType","required","recommendedYear",4,"recommendedSemester",1,"countsTowardCredits",true,"nameEn",s(course,"nameEn")));
            plan.add(new Write(db.collection("curricula").document(planId),tagged(scenario,Map.of("name","CTĐT demo đăng ký","nameEn","Registration demo curriculum","status","active","requiredCredits",12,"courseRequirements",requirements))));
            var registration=new HashMap<String,Object>();registration.putAll(Map.of("enabled",true,"minCredits",6,"maxCredits",9,"allowPassedRetake",false));
            for(var e:Map.of("trialOpensAt",base,"trialClosesAt",base.plusDays(7),"feedbackOpensAt",base.plusDays(7),"feedbackClosesAt",base.plusDays(10),"supplementalOpensAt",base.plusDays(10),"supplementalClosesAt",base.plusDays(13)).entrySet())registration.put(e.getKey(),date(e.getValue()));
            plan.add(new Write(db.collection("registration_demo_terms").document(scenario.termId()),tagged(scenario,Map.of("name","DEMO · "+scenario.phase(),"academicYear","2026-2027","semester",1,"startDate",date(base),"endDate",date(base.plusWeeks(8)),"registration",registration,"demoFrozenAt",time(scenario.now())))));
            // Two alternative classes per course; some intentionally overlap for conflict testing.
            int[][][] days={{{1,3},{2,4}},{{1,3},{1,3}},{{2,4},{3,5}},{{3,5},{4,5}}};
            int[][] shifts={{2,2},{2,3},{3,4},{3,4}};
            LocalDate lessonBase=scenario.phase().equals("supplemental")?base.plusWeeks(2):base;
            for(int c=0;c<courses.size();c++)for(int variant=0;variant<2;variant++){
                var course=courses.get(c);String sectionId=scenario.termId()+"-c"+c+"-"+variant;
                String sectionCode="DEMO-"+s(course,"courseCode")+"-"+(variant+1);String lecturer=teachers.get(c%teachers.size()).getId();
                plan.add(new Write(db.collection("registration_demo_sections").document(sectionId),tagged(scenario,Map.of("sectionCode",sectionCode,"courseId",course.getId(),"termId",scenario.termId(),"lecturerId",lecturer,"status","open","capacity",40,"trialCapacity",80,"teachingRounds",List.of(1),"startDate",date(lessonBase),"endDate",date(base.plusWeeks(8))))));
                for(int week=0;week<4;week++)for(int day:days[c][variant]){
                    LocalDate lessonDate=lessonBase.plusWeeks(week).plusDays(day-1);
                    String lessonId=sectionId+"-"+lessonDate;
                    plan.add(new Write(db.collection("registration_demo_lessons").document(lessonId),tagged(scenario,Map.of("sectionId",sectionId,"termId",scenario.termId(),"courseId",course.getId(),"lecturerId",lecturer,"lessonDate",lessonDate.toString(),"shift",shifts[c][variant],"room","DEMO.101","deliveryMode","offline","status","scheduled"))));
                }
                if(scenario.phase().equals("feedback")&&((c==0&&variant==0)||(c==1&&variant==1))){
                    var er=db.collection("registration_demo_enrollments").document(enrollmentId(scenario.uid(),sectionId));
                    var old=er.get().get(30,TimeUnit.SECONDS);owned(old,scenario.uid());
                    if(!old.exists()||reset){var enrollment=tagged(scenario,Map.of("studentId",scenario.uid(),"sectionId",sectionId,"courseId",course.getId(),"termId",scenario.termId(),"credits",3,"status","trial","registrationPhase","trial","continuationResponse","pending","continuationDeadlineAt",date(base.plusDays(10)),"createdAt",realNow));enrollment.put("respondedAt",null);plan.add(new Write(er,enrollment));}
                }
            }
            if(reset)for(var enrollment:db.collection("registration_demo_enrollments").whereEqualTo("studentId",scenario.uid()).get().get(30,TimeUnit.SECONDS).getDocuments()){
                owned(enrollment,scenario.uid());
                if(plan.stream().noneMatch(w->w.ref().equals(enrollment.getReference())))deletions.add(enrollment.getReference());
            }
        }
        if(plan.size()+deletions.size()>450)throw new IllegalStateException("Demo exceeds safe batch size");
        // Validate every target before any Auth creation or Firestore write.
        var owners=new HashMap<String,String>();
        for(var write:plan)owners.put(write.ref().getPath(),Objects.toString(write.data().get("demoOwnerUid")));
        for(int offset=0;offset<plan.size();offset+=100){
            var refs=plan.subList(offset,Math.min(offset+100,plan.size())).stream().map(Write::ref).toArray(DocumentReference[]::new);
            for(var document:db.getAll(refs).get(30,TimeUnit.SECONDS))owned(document,owners.get(document.getReference().getPath()));
        }
        System.out.println("Plan: "+plan.size()+" demo documents; reset="+reset+"; no real enrollments, lessons or registration windows will change.");
        if(!apply){System.out.println("PREVIEW ONLY. Add --mybav.demo.apply=true to create. Use MYBAV_DEMO_PASSWORD for new accounts.");return;}
        if(existingAuth.values().stream().anyMatch(Objects::isNull)&&(password.length()<8||!password.matches(".*[A-Za-z].*")||!password.matches(".*[0-9].*")))throw new IllegalStateException("Set MYBAV_DEMO_PASSWORD to at least 8 characters with letters and digits");
        for(int i=0;i<RegistrationDemoRules.SCENARIOS.size();i++){
            var scenario=RegistrationDemoRules.SCENARIOS.get(i);
            if(existingAuth.get(scenario.uid())==null)auth.createUser(new UserRecord.CreateRequest().setUid(scenario.uid()).setEmail(scenario.email()).setDisplayName(s(sources.get(i).user(),"fullName")).setPassword(password).setDisabled(false));
        }
        // Auth and Firestore cannot be atomic together. A rerun repairs partial creation without resetting passwords.
        var batch=db.batch();for(var deletion:deletions)batch.delete(deletion);
        for(var write:plan)batch.set(write.ref(),write.data(),SetOptions.merge());batch.commit().get(60,TimeUnit.SECONDS);
        System.out.println("READY: three demo accounts created/repaired. Existing passwords preserved. No emails sent.");
        System.out.println("Stop and restart backend normally. Use --mybav.demo.reset=true with this seed profile to reset only the demo registrations.");
    }
}
