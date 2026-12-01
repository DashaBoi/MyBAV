package com.mybav.be.service;

import com.google.api.core.ApiFuture;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.dto.StudyResultsResponse;
import com.mybav.be.dto.StudyResultsResponse.*;
import com.mybav.be.dto.UserResponse;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import java.util.*;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.concurrent.TimeUnit;

@Service
public class StudyResultsService {
    private final Firestore db;
    public StudyResultsService(FirebaseApp app) { db = FirestoreClient.getFirestore(app); }

    public StudyResultsResponse get(UserResponse user) {
        if (!"student".equals(user.role())) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        var profile = await(db.collection("student_profiles").document(user.uid()).get());
        String curriculumId = text(profile.getData(), "curriculumId", "");
        DocumentSnapshot curriculum = curriculumId.isBlank() ? null
            : await(db.collection("curricula").document(curriculumId).get());
        Map<String,Object> plan = curriculum == null || !curriculum.exists() ? Map.of() : curriculum.getData();
        var requirements = maps(plan.get("courseRequirements"));
        // One equality filter: no composite Firestore index is required.
        var rows = await(db.collection("study_results").whereEqualTo("studentId", user.uid()).get());
        Map<String, Map<String,Object>> results = new HashMap<>();
        for (var doc : rows.getDocuments()) {
            var r = doc.getData();
            if (!"published".equals(r.get("publicationStatus"))) continue;
            String key = text(r,"courseId","");
            if (key.isBlank()) continue;
            // Best published attempt per course. F remains visible and contributes zero to GPA.
            var old = results.get(key);
            boolean passed = "passed".equals(r.get("resultStatus"));
            boolean oldPassed = old != null && "passed".equals(old.get("resultStatus"));
            if (old == null || (passed && !oldPassed) || (passed == oldPassed &&
                number(r.get("gradePoint"),-1) > number(old.get("gradePoint"),-1))) results.put(key,r);
        }
        LinkedHashSet<String> ids = new LinkedHashSet<>();
        requirements.forEach(r -> ids.add(text(r,"courseId","")));
        ids.addAll(results.keySet()); ids.remove("");
        Map<String,Map<String,Object>> catalog = new HashMap<>();
        if (!ids.isEmpty()) {
            var refs = ids.stream().map(id -> db.collection("courses").document(id)).toArray(DocumentReference[]::new);
            for (var doc : await(db.getAll(refs))) if (doc.exists()) catalog.put(doc.getId(),doc.getData());
        }
        Map<String,Map<String,Object>> reqByCourse = new LinkedHashMap<>();
        requirements.forEach(r -> reqByCourse.putIfAbsent(text(r,"courseId",""),r));
        int entryYear = (int) number(profile.get("entryAcademicYear"),0);
        if (entryYear < 1900 || entryYear > 2200) throw new IllegalStateException("Missing valid entryAcademicYear");
        List<Course> courses = new ArrayList<>();
        for (String id : ids) {
            var req = reqByCourse.getOrDefault(id,Map.of());
            var r = results.get(id);
            var meta = catalog.getOrDefault(id,Map.of());
            int year = (int) number(req.get("recommendedYear"),1);
            int semester = (int) number(req.get("recommendedSemester"),1);
            int startYear = entryYear + year - 1;
            String term = startYear + "_" + (startYear+1) + "_" + semester;
            if (r != null) term = text(r,"termId",term);
            String[] parts = term.split("_");
            if (parts.length == 3) { year = Integer.parseInt(parts[0])-entryYear+1; semester=Integer.parseInt(parts[2]); }
            int credits = (int) number(r == null ? req.get("credits") : r.get("credits"),number(meta.get("credits"),0));
            boolean gpa = r == null ? !id.startsWith("SPT") : !Boolean.FALSE.equals(r.get("countsTowardGpa"));
            courses.add(new Course(id,text(meta,"name",id),text(meta,"nameEn",text(req,"nameEn",text(meta,"name",id))),credits,
                term,year,semester,r == null ? null : nullable(r.get("totalScore")),
                r == null ? null : text(r,"letterGrade",null), r == null ? null : nullable(r.get("gradePoint")),
                r == null ? "pending" : text(r,"resultStatus","pending"), gpa,
                r == null ? List.of() : maps(r.get("componentScores"))));
        }
        courses.sort(Comparator.comparing(Course::termId).thenComparingInt(c -> idsIndex(requirements,c.courseId())));
        List<Term> terms = new ArrayList<>();
        for (String term : courses.stream().map(Course::termId).distinct().sorted().toList()) {
            var inTerm = courses.stream().filter(c -> term.equals(c.termId())).toList();
            var first = inTerm.getFirst(); String[] p = term.split("_");
            terms.add(new Term(term,p[0]+"-"+p[1],first.semester(),first.studyYear(),gpa(inTerm,false),earned(inTerm)));
        }
        String defaultTerm = courses.stream().filter(c -> !"pending".equals(c.status())).map(Course::termId)
            .max(String::compareTo).orElse(null);
        if (defaultTerm == null) {
            Map<String, AcademicTermDefaults.Period> periods = new HashMap<>();
            if (!terms.isEmpty()) {
                var refs = terms.stream().map(t -> db.collection("academic_terms").document(t.id())).toArray(DocumentReference[]::new);
                for (var doc : await(db.getAll(refs))) {
                    if (!doc.exists()) continue;
                    var first = doc.getTimestamp("startDate"); var last = doc.getTimestamp("endDate");
                    if (first != null && last != null) periods.put(doc.getId(), new AcademicTermDefaults.Period(
                        first.toDate().toInstant().atZone(ZoneId.of("Asia/Ho_Chi_Minh")).toLocalDate(),
                        last.toDate().toInstant().atZone(ZoneId.of("Asia/Ho_Chi_Minh")).toLocalDate()));
                }
            }
            defaultTerm = AcademicTermDefaults.choose(terms.stream().map(Term::id).toList(), periods,
                LocalDate.now(ZoneId.of("Asia/Ho_Chi_Minh")));
        }
        Double gpa4 = gpa(courses,false);
        var summary = new Summary(gpa4,gpa(courses,true),classification(gpa4),earned(courses),
            (int)number(plan.get("requiredCredits"),0),text(plan,"name",""),Boolean.TRUE.equals(plan.get("isSample")));
        return new StudyResultsResponse(summary,terms,defaultTerm,courses);
    }
    private static int idsIndex(List<Map<String,Object>> requirements,String id) {
        for(int i=0;i<requirements.size();i++) if(id.equals(requirements.get(i).get("courseId"))) return i;
        return Integer.MAX_VALUE;
    }
    static int earned(List<Course> courses) {
        return courses.stream().filter(c -> "passed".equals(c.status())).mapToInt(Course::credits).sum();
    }
    static Double gpa(List<Course> courses, boolean ten) {
        double sum=0; int credits=0;
        for(var c:courses) {
            Double score = ten ? c.totalScore() : c.gradePoint();
            if(!c.countsTowardGpa() || score==null || "pending".equals(c.status()) || "incomplete".equals(c.status())) continue;
            sum+=score*c.credits();credits+=c.credits();
        }
        return credits==0 ? null : Math.round(sum/credits*100.0)/100.0;
    }
    private static String classification(Double g) {
        return g==null ? "unknown" : g>=3.6 ? "excellent" : g>=3.2 ? "good" : g>=2.5 ? "fair" : g>=2 ? "average" : "weak";
    }
    public static String text(Map<String,Object> d,String key,String fallback) {
        return d!=null && d.get(key) instanceof String s && !s.isBlank() ? s : fallback;
    }
    private static double number(Object o,double fallback) {return o instanceof Number n?n.doubleValue():fallback;}
    private static Double nullable(Object o) {return o instanceof Number n?n.doubleValue():null;}
    @SuppressWarnings("unchecked")
    private static List<Map<String,Object>> maps(Object raw) {
        return raw instanceof List<?> l ? l.stream().filter(v -> v instanceof Map).map(v -> (Map<String,Object>)v).toList() : List.of();
    }
    public static <T> T await(ApiFuture<T> f) {
        try {return f.get(30,TimeUnit.SECONDS);}
        catch(InterruptedException e){Thread.currentThread().interrupt();throw new IllegalStateException(e);}
        catch(Exception e){throw new IllegalStateException(e);}
    }
}
