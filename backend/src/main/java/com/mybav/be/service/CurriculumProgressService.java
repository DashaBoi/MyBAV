package com.mybav.be.service;

import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.dto.CurriculumProgressResponse;
import com.mybav.be.dto.CurriculumProgressResponse.*;
import com.mybav.be.dto.StudyResultsResponse;
import com.mybav.be.dto.UserResponse;
import org.springframework.stereotype.Service;
import java.time.*;
import java.util.*;
import static com.mybav.be.service.StudyResultsService.await;

@Service
public class CurriculumProgressService {
    private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private final Firestore db;
    private final StudyResultsService results;
    public CurriculumProgressService(FirebaseApp app, StudyResultsService results) {
        this.db = FirestoreClient.getFirestore(app); this.results = results;
    }
    public CurriculumProgressResponse get(UserResponse user) {
        // Reuses the student-only, authenticated, published-result reader.
        var academic = results.get(user);
        var profile = await(db.collection("student_profiles").document(user.uid()).get());
        String curriculumId = text(profile.getData(),"curriculumId","");
        if (curriculumId.isBlank()) return empty();
        var curriculum = await(db.collection("curricula").document(curriculumId).get());
        if (!curriculum.exists()) return empty();
        var plan = curriculum.getData();
        Map<String, Map<String,Object>> requirements = new LinkedHashMap<>();
        for (var r : maps(plan.get("courseRequirements"))) {
            String id = text(r,"courseId",""); if (!id.isBlank()) requirements.putIfAbsent(id,r);
        }
        var catalog = documents("courses", requirements.keySet());
        Set<String> dependencyIds = new LinkedHashSet<>();
        for (var m : catalog.values()) {
            dependencyIds.addAll(strings(m.get("prerequisiteCourseIds")));
            dependencyIds.addAll(strings(m.get("precedingCourseIds")));
        }
        catalog.putAll(documents("courses",dependencyIds));
        Map<String,StudyResultsResponse.Course> grades = new HashMap<>();
        academic.courses().forEach(c -> grades.put(c.courseId(),c));
        Set<String> passed = new HashSet<>();
        grades.values().stream().filter(c -> "passed".equals(c.status())).forEach(c -> passed.add(c.courseId()));
        var enrollments = await(db.collection("enrollments").whereEqualTo("studentId",user.uid()).get());
        List<Map<String,Object>> active = new ArrayList<>(); Set<String> sectionIds = new HashSet<>();
        for (var e : enrollments.getDocuments()) {
            if (!Set.of("official","trial").contains(text(e.getData(),"status",""))) continue;
            String sid = text(e.getData(),"sectionId",""); if (sid.isBlank()) continue;
            active.add(e.getData()); sectionIds.add(sid);
        }
        Map<String,Map<String,Object>> sections = documents("class_sections",sectionIds);
        LocalDate today = LocalDate.now(ZONE);
        Map<String,String> registered = new HashMap<>();
        for (var enrollment : active) {
            var section = sections.get(text(enrollment,"sectionId",""));
            if (section == null || "cancelled".equals(section.get("status"))) continue;
            LocalDate first = date(section.get("startDate")), last = date(section.get("endDate"));
            if (last != null && today.isAfter(last)) continue;
            // Unknown dates prove registration only, not that teaching has started.
            String state = first != null && last != null && !today.isBefore(first) ? "in_progress" : "registered";
            String cid = text(enrollment,"courseId",text(section,"courseId",""));
            if (!"in_progress".equals(registered.get(cid))) registered.put(cid,state);
        }
        int entryYear = integer(profile.get("entryAcademicYear"),0);
        if (entryYear < 1900 && !academic.terms().isEmpty()) {
            var first = academic.terms().getFirst();
            entryYear = Integer.parseInt(first.academicYear().substring(0,4)) - first.studyYear() + 1;
        }
        Map<String,List<Map<String,Object>>> byTerm = new TreeMap<>();
        for (var req : requirements.values()) {
            int year = Math.max(1,integer(req.get("recommendedYear"),1));
            int semester = Math.max(1,integer(req.get("recommendedSemester"),1));
            int y = entryYear + year - 1;
            String id = y+"_"+(y+1)+"_"+semester;
            byTerm.computeIfAbsent(id,k -> new ArrayList<>()).add(req);
        }
        Map<String,Map<String,Object>> electives = new HashMap<>();
        for (var group : maps(plan.get("electiveGroups"))) electives.put(text(group,"groupId",""),group);
        List<Semester> semesters = new ArrayList<>();
        List<ProgressCredits.Item> creditItems = new ArrayList<>();
        for (var term : byTerm.entrySet()) {
            Map<String,List<Map<String,Object>>> grouped = new LinkedHashMap<>();
            for (var req : term.getValue()) {
                boolean elective = "elective".equals(req.get("requirementType"));
                String key = elective ? "elective:"+text(req,"electiveGroupId","ungrouped") : "required";
                grouped.computeIfAbsent(key,k -> new ArrayList<>()).add(req);
            }
            List<Group> groups = new ArrayList<>(); int termDone=0, termTotal=0, failed=0;
            for (var entry : grouped.entrySet()) {
                List<Course> courses = new ArrayList<>(); int done=0,total=0;
                for (var req : entry.getValue()) {
                    String id = text(req,"courseId",""); var meta = catalog.getOrDefault(id,Map.of());
                    var grade = grades.get(id); boolean counts = !Boolean.FALSE.equals(req.get("countsTowardCredits"));
                    int credits = integer(req.get("credits"),integer(meta.get("credits"),0));
                    String state = passed.contains(id) ? "passed" : registered.getOrDefault(id,
                        grade != null && "failed".equals(grade.status()) ? "failed" : "not_started");
                    var prerequisites = dependencies(strings(meta.get("prerequisiteCourseIds")),catalog,grades);
                    if ("not_started".equals(state) && prerequisites.stream().anyMatch(p -> !p.passed())) state="blocked";
                    if ("failed".equals(state)) failed++;
                    if (counts) { total+=credits; if (passed.contains(id)) done+=credits; }
                    String groupId = "elective".equals(req.get("requirementType")) ? text(req,"electiveGroupId","") : "";
                    creditItems.add(new ProgressCredits.Item(id,credits,counts,passed.contains(id),groupId));
                    courses.add(new Course(id,text(meta,"name",id),text(meta,"nameEn",text(req,"nameEn",text(meta,"name",id))),
                        credits,state,counts,grade == null ? null : grade.totalScore(),grade == null ? null : grade.letterGrade(),
                        nullableInt(meta.get("lecturePeriods")),nullableInt(meta.get("practicalPeriods")),
                        text(meta,"department",""),text(meta,"departmentEn",""),
                        dependencies(strings(meta.get("precedingCourseIds")),catalog,grades),prerequisites));
                }
                String gid = entry.getKey().startsWith("elective:") ? entry.getKey().substring(9) : "";
                var eg = electives.getOrDefault(gid,Map.of());
                // Semester cards show credits for listed courses. Overall electives are capped below.
                groups.add(new Group(entry.getKey(),gid.isEmpty()?"required":"elective",text(eg,"name",""),text(eg,"nameEn",""),done,total,courses));
                termDone+=done;termTotal+=total;
            }
            String[] parts=term.getKey().split("_");
            var req = term.getValue().getFirst();
            semesters.add(new Semester(term.getKey(),entryYear>0 ? parts[0]+"-"+parts[1] : "",
                integer(req.get("recommendedYear"),1),integer(req.get("recommendedSemester"),1),termDone,termTotal,failed,groups));
        }
        Map<String,Integer> caps = new HashMap<>();
        electives.forEach((id,g)->caps.put(id,integer(g.get("minimumCredits"),0)));
        int completed = ProgressCredits.earned(creditItems,caps), required=integer(plan.get("requiredCredits"),0);
        String current = currentTerm(byTerm.keySet(),today);
        return new CurriculumProgressResponse(curriculumId,text(plan,"name",""),text(plan,"nameEn",""),
            text(profile.getData(),"department",""),text(profile.getData(),"departmentEn",""),
            completed,required,Math.max(0,required-completed),current,semesters);
    }
    private String currentTerm(Set<String> ids,LocalDate today) {
        var docs=documents("academic_terms",ids);
        return ids.stream().filter(id->{var d=docs.get(id);if(d==null)return false;
            var first=date(d.get("startDate"));var last=date(d.get("endDate"));
            return first!=null&&last!=null&&!today.isBefore(first)&&!today.isAfter(last);
        }).findFirst().orElse("");
    }
    private Map<String,Map<String,Object>> documents(String collection,Collection<String> ids){
        Map<String,Map<String,Object>> data=new HashMap<>();var values=ids.stream().filter(id->id!=null&&!id.isBlank()).distinct().toList();
        for(int i=0;i<values.size();i+=100){var refs=values.subList(i,Math.min(i+100,values.size())).stream()
            .map(id->db.collection(collection).document(id)).toArray(DocumentReference[]::new);
            for(var doc:await(db.getAll(refs)))if(doc.exists())data.put(doc.getId(),doc.getData());}
        return data;
    }
    private static List<Dependency> dependencies(List<String> ids,Map<String,Map<String,Object>> catalog,
        Map<String,StudyResultsResponse.Course> grades){
        return ids.stream().map(id->{var m=catalog.getOrDefault(id,Map.of());var g=grades.get(id);
            return new Dependency(id,text(m,"name",id),text(m,"nameEn",text(m,"name",id)),g!=null&&"passed".equals(g.status()));}).toList();
    }
    private static CurriculumProgressResponse empty(){return new CurriculumProgressResponse("","","","","",0,0,0,"",List.of());}
    private static String text(Map<String,Object> m,String key,String fallback){return StudyResultsService.text(m,key,fallback);}
    private static int integer(Object v,int fallback){return v instanceof Number n?n.intValue():fallback;}
    private static Integer nullableInt(Object v){return v instanceof Number n && n.intValue()>=0?n.intValue():null;}
    private static LocalDate date(Object v){return v instanceof com.google.cloud.Timestamp t?t.toDate().toInstant().atZone(ZONE).toLocalDate():null;}
    @SuppressWarnings("unchecked") private static List<Map<String,Object>> maps(Object raw){return raw instanceof List<?> l?l.stream().filter(x->x instanceof Map).map(x->(Map<String,Object>)x).toList():List.of();}
    private static List<String> strings(Object raw){return raw instanceof List<?> l?l.stream().filter(x->x instanceof String).map(x->(String)x).filter(x->!x.isBlank()).distinct().toList():List.of();}
}
