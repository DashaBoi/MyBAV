package com.mybav.be.config;

import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.auth.*;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.service.RegistrationDemoRules;
import com.mybav.be.service.RegistrationDemoFixtures;
import com.mybav.be.service.RegistrationReferenceData;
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
    private record Course(String id,Map<String,Object> data) {}
    private static String s(Course course,String key){return course.data().get(key) instanceof String value?value:"";}
    private static void ownedEnrollment(DocumentSnapshot document,Scenario scenario){
        if(!document.exists())return;
        if(!(scenario.uid().equals(s(document,"studentId"))||(scenario.uid()+"-reserved-seat").equals(s(document,"studentId")))||!scenario.termId().equals(s(document,"termId"))||!s(document,"sectionId").startsWith(scenario.termId()+"-"))
            throw new IllegalStateException("Enrollment is not owned by this demo account");
        if(document.get("demoOwnerUid")!=null&&!scenario.uid().equals(s(document,"demoOwnerUid")))throw new IllegalStateException("Demo owner mismatch");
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
        var byCode=new HashMap<String,Course>();
        for(String id:courseIds){
            var course=db.collection("courses").document(id).get().get(30,TimeUnit.SECONDS);
            if(!course.exists())continue;
            String code=s(course,"courseCode").isBlank()?course.getId():s(course,"courseCode");
            String baseCode;
            try{baseCode=RegistrationReferenceData.baseCourse(code);}catch(IllegalArgumentException ignored){continue;}
            if(!RegistrationReferenceData.COURSE_ORDER.contains(baseCode))continue;
            if(!Boolean.TRUE.equals(course.getBoolean("isActive"))||!(course.get("credits") instanceof Number n)||n.intValue()!=3)
                throw new IllegalStateException("Expected active 3-credit source course: "+baseCode);
            if(course.get("prerequisiteCourseIds") instanceof List<?> prerequisites&&!prerequisites.isEmpty())
                throw new IllegalStateException("Expected no prerequisites for source course: "+baseCode);
            if(byCode.putIfAbsent(baseCode,new Course(course.getId(),new HashMap<>(course.getData())))!=null)
                throw new IllegalStateException("Duplicate source course: "+baseCode);
        }
        var courses=new ArrayList<Course>();
        for(String code:RegistrationReferenceData.COURSE_ORDER){
            var course=byCode.get(code);if(course==null)throw new IllegalStateException("Missing documented course in source curriculum: "+code);
            courses.add(course);
        }
        courses.add(new Course("MAT12J",Map.of("courseCode","MAT12J","name","Đại số tuyến tính","nameEn","Linear Algebra","credits",3,"isActive",true,"prerequisiteCourseIds",List.of())));
        courses.add(new Course("MAT13J",Map.of("courseCode","MAT13J","name","Giải tích","nameEn","Calculus","credits",3,"isActive",true,"prerequisiteCourseIds",List.of("MAT12J"))));
        var auth=FirebaseAuth.getInstance(app);
        var lecturerPlan=RegistrationLecturerAccounts.plan(db,auth);
        var existingAuth=new HashMap<String,UserRecord>();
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
            if(oldUser.exists()&&!reset&&(!(oldUser.get("demoFixtureVersion") instanceof Number version)||version.intValue()<4))
                throw new IllegalStateException("Existing demo uses the old fixture. Run Setup-RegistrationDemo.ps1 -Reset to upgrade.");
            var account=tagged(scenario,Map.of("fullName",s(person.user(),"fullName"),"email",scenario.email(),"role","student","isActive",true));
            account.put("demoFixtureVersion",4);
            if(!oldUser.exists()){account.put("createdAt",realNow);account.put("preferredLanguage","vi");account.put("notificationPreferences",Map.of("general",true,"scheduleReminders",false,"classChanges",true));}
            plan.add(new Write(userRef,account));
            String planId=scenario.termId()+"-curriculum";
            var profile=tagged(scenario,Map.of("studentCode",scenario.code(),"cohortClassCode",s(person.profile(),"cohortClassCode"),
                "programCode",s(person.profile(),"programCode"),"department",s(person.profile(),"department"),"curriculumId",planId,"entryAcademicYear",2023,"registrationRevision",0));
            plan.add(new Write(profileRef,profile));
            var requirements=new ArrayList<Map<String,Object>>();
            for(var course:courses)requirements.add(Map.of("courseId",course.id(),"credits",3,"requirementType","required","recommendedYear",4,"recommendedSemester",1,"countsTowardCredits",true,"nameEn",s(course,"nameEn")));
            plan.add(new Write(db.collection("curricula").document(planId),tagged(scenario,Map.of("name","CTĐT demo đăng ký","nameEn","Registration demo curriculum","status","active","requiredCredits",24,"courseRequirements",requirements))));
            var registration=new HashMap<String,Object>();registration.putAll(Map.of("enabled",true,"minCredits",RegistrationDemoFixtures.MIN_CREDITS,"maxCredits",RegistrationDemoFixtures.MAX_CREDITS,"allowPassedRetake",false));
            for(var e:Map.of("trialOpensAt",base,"trialClosesAt",base.plusDays(7),"feedbackOpensAt",base.plusDays(7),"feedbackClosesAt",base.plusDays(10),"supplementalOpensAt",base.plusDays(10),"supplementalClosesAt",base.plusDays(13)).entrySet())registration.put(e.getKey(),date(e.getValue()));
            plan.add(new Write(db.collection("registration_demo_terms").document(scenario.termId()),tagged(scenario,Map.of("name","DEMO · "+scenario.phase(),"academicYear","2026-2027","semester",1,"startDate",date(base),"endDate",date(base.plusWeeks(8)),"registration",registration,"demoFrozenAt",time(scenario.now())))));
            // Two alternative classes per course; some intentionally overlap for conflict testing.
            LocalDate lessonBase=scenario.phase().equals("supplemental")?base.plusWeeks(2):base;
            for(int c=0;c<courses.size();c++)for(int variant=0;variant<2;variant++){
                var course=courses.get(c);String sectionId=scenario.termId()+"-c"+c+"-"+variant;
                String courseCode=s(course,"courseCode").isBlank()?course.id():s(course,"courseCode");
                String sectionCode=RegistrationReferenceData.sectionCode(2026,1,courseCode,variant+1);
                String lecturer=lecturerPlan.uid(RegistrationReferenceData.teacherKey(courseCode,variant));
                plan.add(new Write(db.collection("registration_demo_sections").document(sectionId),tagged(scenario,Map.of("sectionCode",sectionCode,"courseId",course.id(),"termId",scenario.termId(),"lecturerId",lecturer,"status",scenario.phase().equals("supplemental")&&c==2&&variant==0?"cancelled":"open","capacity",scenario.phase().equals("supplemental")&&c==1&&variant==1?1:40,"trialCapacity",80,"teachingRounds",List.of(1),"startDate",date(lessonBase),"endDate",date(base.plusWeeks(8))))));
                for(var slot:RegistrationDemoFixtures.slots(c,scenario.phase().equals("supplemental")&&c==1&&variant==0?1:variant,lessonBase)){
                    LocalDate lessonDate=LocalDate.parse(slot.date());
                    String lessonId=sectionId+"-"+lessonDate;
                    plan.add(new Write(db.collection("registration_demo_lessons").document(lessonId),tagged(scenario,Map.of("sectionId",sectionId,"termId",scenario.termId(),"courseId",course.id(),"lecturerId",lecturer,"lessonDate",lessonDate.toString(),"shift",slot.shift(),"room","DEMO.101","deliveryMode","offline","status","scheduled"))));
                }
                if(reset){var sectionWrite=plan.stream().filter(w->w.ref().getId().equals(sectionId)).findFirst().orElseThrow();
                  for(String field:List.of("allocationRunId","allocationCompletedDeadline"))sectionWrite.data().put(field,FieldValue.delete());}
                if(RegistrationDemoFixtures.initial(scenario.phase(),c,variant)||scenario.phase().equals("supplemental")&&((c==0&&variant==0)||(c==1&&variant==1)||(c==2&&variant==0))){
                    var er=db.collection("registration_demo_enrollments").document(enrollmentId(scenario.uid(),sectionId));
                    var old=er.get().get(30,TimeUnit.SECONDS);ownedEnrollment(old,scenario);
                    if(!old.exists()||reset){
                      var enrollment=tagged(scenario,Map.of("studentId",scenario.uid(),"sectionId",sectionId,"courseId",course.id(),"termId",scenario.termId(),"credits",3,"status","trial","registrationPhase","trial","continuationResponse","pending","continuationDeadlineAt",date(base.plusDays(10)),"createdAt",realNow));
                      enrollment.put("respondedAt",null);
                      if(scenario.phase().equals("supplemental")){
                        enrollment.put("status","pending_allocation");enrollment.put("continuationResponse","continue");enrollment.put("respondedAt",date(base.plusDays(8)));
                      }
                      for(String field:List.of("allocationOutcome","allocationLottery","allocationRunId","allocatedAt","officialAt"))enrollment.put(field,FieldValue.delete());
                      plan.add(new Write(er,enrollment));
                    }
                }
            }
            if(scenario.phase().equals("supplemental")){
                var course=courses.get(1);String sid=scenario.termId()+"-c1-1";
                var botRef=db.collection("registration_demo_enrollments").document(scenario.termId()+"-reserved-seat");
                if(reset||!botRef.get().get(30,TimeUnit.SECONDS).exists()){
                var bot=tagged(scenario,Map.of("studentId",scenario.uid()+"-reserved-seat","sectionId",sid,"termId",scenario.termId(),"courseId",course.id(),"credits",3,"registrationPhase","trial","status","pending_allocation","continuationResponse","continue","createdAt",realNow));
                for(String field:List.of("allocationOutcome","allocationLottery","allocationRunId","allocatedAt","officialAt"))bot.put(field,FieldValue.delete());
                plan.add(new Write(botRef,bot));}
            }
            if(reset)for(var audit:db.collection("registration_demo_allocations").whereEqualTo("termId",scenario.termId()).get().get(30,TimeUnit.SECONDS).getDocuments()){
              if(!s(audit,"sectionId").startsWith(scenario.termId()+"-"))throw new IllegalStateException("Invalid demo allocation scope");deletions.add(audit.getReference());
            }
            if(reset)for(var enrollment:db.collection("registration_demo_enrollments").whereEqualTo("studentId",scenario.uid()).get().get(30,TimeUnit.SECONDS).getDocuments()){
                ownedEnrollment(enrollment,scenario);
                if(plan.stream().noneMatch(w->w.ref().equals(enrollment.getReference())))deletions.add(enrollment.getReference());
            }
        }
        for(var course:courses){var data=new HashMap<>(course.data());data.put("registrationDemo",true);data.put("demoOwnerUid","mybav-reg-demo-catalog");data.put("updatedAt",FieldValue.serverTimestamp());
            plan.add(new Write(db.collection("registration_demo_courses").document(course.id()),data));}
        if(reset)for(var scenario:RegistrationDemoRules.SCENARIOS)for(String collection:List.of("registration_demo_lessons","registration_demo_sections"))
            for(var old:db.collection(collection).whereEqualTo("demoOwnerUid",scenario.uid()).get().get(30,TimeUnit.SECONDS).getDocuments()){
                owned(old,scenario.uid());if(plan.stream().noneMatch(w->w.ref().equals(old.getReference())))deletions.add(old.getReference());
            }
        for(var document:lecturerPlan.documents())plan.add(new Write(document.ref(),document.data()));
        if(plan.size()+deletions.size()>480)throw new IllegalStateException("Demo exceeds safe batch size");
        // Validate every target before any Auth creation or Firestore write.
        var owners=new HashMap<String,String>();
        for(var write:plan)owners.put(write.ref().getPath(),Objects.toString(write.data().get("demoOwnerUid")));
        for(int offset=0;offset<plan.size();offset+=100){
            var refs=plan.subList(offset,Math.min(offset+100,plan.size())).stream().map(Write::ref).toArray(DocumentReference[]::new);
            for(var document:db.getAll(refs).get(30,TimeUnit.SECONDS)){
                String owner=owners.get(document.getReference().getPath());
                if(document.getReference().getParent().getId().equals("registration_demo_enrollments"))ownedEnrollment(document,RegistrationDemoRules.scenario(owner).orElseThrow());
                else owned(document,owner);
            }
        }
        System.out.println("Plan: "+plan.size()+" demo documents; reset="+reset+"; no real enrollments, lessons or registration windows will change.");
        if(!apply){System.out.println("PREVIEW ONLY. Add --mybav.demo.apply=true to create. Use MYBAV_DEMO_PASSWORD for new accounts.");return;}
        if((existingAuth.values().stream().anyMatch(Objects::isNull)||lecturerPlan.needsPassword())&&(password.length()<8||!password.matches(".*[A-Za-z].*")||!password.matches(".*[0-9].*")))throw new IllegalStateException("Set MYBAV_DEMO_PASSWORD to at least 8 characters with letters and digits");
        for(int i=0;i<RegistrationDemoRules.SCENARIOS.size();i++){
            var scenario=RegistrationDemoRules.SCENARIOS.get(i);
            if(existingAuth.get(scenario.uid())==null)auth.createUser(new UserRecord.CreateRequest().setUid(scenario.uid()).setEmail(scenario.email()).setDisplayName(s(sources.get(i).user(),"fullName")).setPassword(password).setDisabled(false));
        }
        lecturerPlan.createMissing(auth,password);
        // Auth and Firestore cannot be atomic together. A rerun repairs partial creation without resetting passwords.
        var batch=db.batch();for(var deletion:deletions)batch.delete(deletion);
        for(var write:plan)batch.set(write.ref(),write.data(),SetOptions.merge());batch.commit().get(60,TimeUnit.SECONDS);
        System.out.println("READY: three student demos and 19 referenced lecturers created/checked. Existing passwords preserved. No emails sent.");
        System.out.println("Stop and restart backend normally. Use --mybav.demo.reset=true with this seed profile to reset only the demo registrations.");
    }
}
