package com.mybav.be.service;

import com.google.api.core.ApiFuture;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.dto.LecturerResponse.*;
import com.mybav.be.dto.UserResponse;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import java.text.Collator;
import java.util.*;
import java.util.concurrent.TimeUnit;
import static com.mybav.be.service.LecturerFields.*;

@Service
public class LecturerService {
    private final Firestore db;
    public LecturerService(FirebaseApp app){db=FirestoreClient.getFirestore(app);}
    private static void access(UserResponse viewer){
        if(!Set.of("student","lecturer","admin").contains(viewer.role()))throw new ResponseStatusException(HttpStatus.FORBIDDEN);
    }
    public List<Card> list(UserResponse viewer){
        access(viewer);
        var users=await(db.collection("users").whereEqualTo("role","lecturer").get()).getDocuments();
        var profiles=many("staff_profiles",users.stream().map(DocumentSnapshot::getId).toList());
        List<Card> result=new ArrayList<>();
        for(var user:users){
            if(!Boolean.TRUE.equals(user.getBoolean("isActive")))continue;
            result.add(card(user.getId(),user.getData(),profiles.getOrDefault(user.getId(),Map.of())));
        }
        var collator=Collator.getInstance(Locale.forLanguageTag("vi"));
        result.sort((a,b)->{int c=collator.compare(a.fullName(),b.fullName());return c!=0?c:a.uid().compareTo(b.uid());});
        return result;
    }
    public Detail detail(UserResponse viewer,String uid){
        access(viewer);
        if(uid==null||uid.isBlank()||uid.length()>128||uid.contains("/"))throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        var account=await(db.collection("users").document(uid).get());
        if(!account.exists()||!"lecturer".equals(account.getString("role"))||!Boolean.TRUE.equals(account.getBoolean("isActive")))
            throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        var doc=await(db.collection("staff_profiles").document(uid).get());
        var staff=doc.exists()?doc.getData():Map.<String,Object>of();
        Set<String> courseIds=new TreeSet<>(), sectionIds=new HashSet<>();
        for(var section:await(db.collection("class_sections").whereEqualTo("lecturerId",uid).get()).getDocuments()){
            if(!"cancelled".equals(section.getString("status")))courseIds.add(text(section.getData(),"courseId"));
        }
        // Covers a lecturer who only appears on substitute lessons.
        for(var lesson:await(db.collection("lessons").whereEqualTo("lecturerId",uid).get()).getDocuments()){
            if(!"cancelled".equals(lesson.getString("status")))sectionIds.add(text(lesson.getData(),"sectionId"));
        }
        for(var section:many("class_sections",sectionIds).values()){
            if(!"cancelled".equals(section.get("status")))courseIds.add(text(section,"courseId"));
        }
        // Optional explicit responsibility assignments, even if no class has opened yet.
        courseIds.addAll(strings(staff.get("responsibleCourseIds")));courseIds.remove("");
        var coursesById=many("courses",courseIds);
        Map<String,String> englishNames=new HashMap<>();
        if(coursesById.values().stream().anyMatch(c->text(c,"nameEn").isEmpty())) {
            for(var curriculum:await(db.collection("curricula").get()).getDocuments()) {
                for(var requirement:maps(curriculum.get("courseRequirements"))) {
                    String name=text(requirement,"nameEn");
                    if(!name.isEmpty())englishNames.putIfAbsent(text(requirement,"courseId"),name);
                }
            }
        }
        List<Course> courses=new ArrayList<>();
        for(String id:courseIds){var c=coursesById.get(id);if(c==null)continue;
            courses.add(new Course(id,nonempty(text(c,"courseCode"),id),nonempty(text(c,"name"),id),nonempty(text(c,"nameEn"),englishNames.getOrDefault(id,"")),
                c.get("credits") instanceof Number n?n.intValue():0));}
        List<Qualification> qualifications=new ArrayList<>();
        for(var q:maps(staff.get("qualifications")))qualifications.add(new Qualification(text(q,"abbreviation"),text(q,"abbreviationEn"),
            text(q,"degree"),text(q,"degreeEn"),text(q,"field"),text(q,"fieldEn")));
        if(qualifications.isEmpty()&&!text(staff,"academicDegree").isEmpty())qualifications.add(new Qualification("","",
            text(staff,"academicDegree"),text(staff,"academicDegreeEn"),"",""));
        return new Detail(card(uid,account.getData(),staff),text(staff,"bio"),text(staff,"bioEn"),
            text(staff,"academicTitle"),text(staff,"academicTitleEn"),courses,https(text(staff,"researchUrl")),
            publicEmail(staff),publicPhone(staff),text(staff,"office"),text(staff,"officeEn"),qualifications,
            strings(staff.get("specializations")),strings(staff.get("specializationsEn")));
    }
    private static Card card(String uid,Map<String,Object> user,Map<String,Object> staff){
        String updated=staff.get("updatedAt") instanceof com.google.cloud.Timestamp t?t.toDate().toInstant().toString():"";
        return new Card(uid,text(user,"fullName"),https(text(user,"avatarUrl")),text(staff,"department"),text(staff,"departmentEn"),
            text(staff,"position"),text(staff,"positionEn"),updated);
    }
    private Map<String,Map<String,Object>> many(String collection,Collection<String> ids){
        Map<String,Map<String,Object>> result=new HashMap<>();var list=ids.stream().filter(s->s!=null&&!s.isBlank()).distinct().toList();
        for(int i=0;i<list.size();i+=100){var refs=list.subList(i,Math.min(i+100,list.size())).stream()
            .map(id->db.collection(collection).document(id)).toArray(DocumentReference[]::new);
            for(var d:await(db.getAll(refs)))if(d.exists())result.put(d.getId(),d.getData());}
        return result;
    }
    private static String nonempty(String s,String fallback){return s.isBlank()?fallback:s;}
    @SuppressWarnings("unchecked") private static List<Map<String,Object>> maps(Object v){return v instanceof List<?> l?
        l.stream().filter(x->x instanceof Map).map(x->(Map<String,Object>)x).toList():List.of();}
    private static List<String> strings(Object v){return v instanceof List<?> l?l.stream().filter(x->x instanceof String)
        .map(x->((String)x).trim()).filter(x->!x.isEmpty()).distinct().toList():List.of();}
    private static <T>T await(ApiFuture<T> future){
        try{return future.get(30,TimeUnit.SECONDS);}catch(InterruptedException e){Thread.currentThread().interrupt();throw new IllegalStateException(e);}
        catch(Exception e){throw new IllegalStateException(e);}
    }
}
