package com.mybav.be.service;
import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.mybav.be.dto.AttendanceHistoryDto.*;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.repository.AttendanceRepository;
import org.springframework.stereotype.Service;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import java.time.*;
import java.time.temporal.TemporalAdjusters;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;

@Service
public class AttendanceHistoryService {
    private static final ZoneId ZONE=ZoneId.of("Asia/Ho_Chi_Minh");
    private static final LocalTime[] START={LocalTime.of(7,30),LocalTime.of(9,45),LocalTime.of(13,0),LocalTime.of(15,15)};
    private static final LocalTime[] END={START[1],START[2],START[3],LocalTime.of(17,15)};
    private final AttendanceRepository repo;
    private final Firestore db;
    public AttendanceHistoryService(AttendanceRepository repo){this.repo=repo;db=repo.db();}
    private static String s(DocumentSnapshot d,String k){return Objects.toString(d.get(k),"");}
    private static void lecturer(UserResponse u){if(!"lecturer".equals(u.role()))throw rejected(HttpStatus.FORBIDDEN,"Không có quyền truy cập.");}
    private static ResponseStatusException rejected(HttpStatus status,String m){return new ResponseStatusException(status,m);}
    private DocumentReference ref(String c,String id){
        if(id==null||!id.matches("[A-Za-z0-9_-]{1,320}"))throw rejected(HttpStatus.BAD_REQUEST,"ID không hợp lệ.");
        return db.collection(c).document(id);
    }
    private static int shift(DocumentSnapshot l){return ((Number)l.get("shift")).intValue();}
    private static LocalDate date(DocumentSnapshot l){return LocalDate.parse(s(l,"lessonDate"));}
    private static boolean visible(DocumentSnapshot l){
        return !"cancelled".equals(s(l,"status")) && !date(l).isAfter(LocalDate.now(ZONE).with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY)));
    }
    private static boolean started(DocumentSnapshot l){return !Instant.now().isBefore(date(l).atTime(START[shift(l)-1]).atZone(ZONE).toInstant());}
    private static void owner(UserResponse u,DocumentSnapshot l){
        lecturer(u);
        if(!l.exists()||!u.uid().equals(s(l,"lecturerId")))throw rejected(HttpStatus.FORBIDDEN,"Không có quyền truy cập buổi học.");
        if(!visible(l))throw rejected(HttpStatus.CONFLICT,"Buổi học chưa đến tuần hoặc đã bị hủy.");
    }
    private static boolean active(DocumentSnapshot e){return Set.of("official","trial").contains(s(e,"status"));}
    private Map<String,DocumentSnapshot> many(String collection,Collection<String> ids){
        Map<String,DocumentSnapshot> result=new HashMap<>(); if(ids.isEmpty())return result;
        List<DocumentReference> refs=ids.stream().filter(x->!x.isBlank()).distinct().map(x->ref(collection,x)).toList();
        if(refs.isEmpty())return result;
        for(var d:repo.await(db.getAll(refs.toArray(DocumentReference[]::new))))if(d.exists())result.put(d.getId(),d);
        return result;
    }
    private static String val(Map<String,DocumentSnapshot> docs,String id,String key){var d=docs.get(id);return d==null?"":s(d,key);}
    public List<Section> sections(UserResponse u){
        lecturer(u);
        var lessons=repo.await(db.collection("lessons").whereEqualTo("lecturerId",u.uid()).get()).getDocuments();
        Set<String> ids=new TreeSet<>(); for(var l:lessons)if(visible(l))ids.add(s(l,"sectionId"));
        var sections=many("class_sections",ids);
        var courses=many("courses",sections.values().stream().map(d->s(d,"courseId")).toList());
        var terms=many("academic_terms",sections.values().stream().map(d->s(d,"termId")).toList());
        List<Section> result=new ArrayList<>();
        for(var section:sections.values()){
            Set<String> students=new TreeSet<>();
            for(var e:repo.await(db.collection("enrollments").whereEqualTo("sectionId",section.getId()).get()).getDocuments())if(active(e))students.add(s(e,"studentId"));
            var profiles=many("student_profiles",students); Set<String> classes=new TreeSet<>();
            for(var p:profiles.values())if(!s(p,"cohortClassCode").isBlank())classes.add(s(p,"cohortClassCode"));
            var term=terms.get(s(section,"termId")); String label="";
            if(term!=null){String semester=s(term,"semester");label=s(term,"academicYear")+" · "+("3".equals(semester)?"Học kỳ hè":"Học kỳ "+semester);}
            result.add(new Section(section.getId(),s(section,"sectionCode"),DisplayLanguage.field(courses.get(s(section,"courseId")),"name","nameEn"),String.join(", ",classes),label));
        }
        result.sort(Comparator.comparing(Section::sectionCode));return result;
    }
    public List<Lesson> lessons(UserResponse u,String sectionId){
        lecturer(u); ref("class_sections",sectionId);
        List<Lesson> result=new ArrayList<>();
        for(var l:repo.await(db.collection("lessons").whereEqualTo("sectionId",sectionId).get()).getDocuments()){
            if(!u.uid().equals(s(l,"lecturerId"))||!visible(l))continue;
            var data=snapshot(null,l);
            int count=(int)data.records().values().stream().filter(d->Set.of("present","late").contains(s(d,"status"))).count();
            boolean confirmed=confirmed(data);
            var session=data.session();
            var end=date(l).atTime(END[shift(l)-1]).atZone(ZONE).toInstant();
            String state=!started(l)?"Chưa diễn ra":session.exists()&&"open".equals(s(session,"status"))&&Instant.now().isBefore(end)?"Đang mở"
                :confirmed||!Instant.now().isBefore(end)||session.exists()&&"closed".equals(s(session,"status"))?"Kết thúc":"Chưa kết thúc";
            result.add(new Lesson(l.getId(),date(l).toString(),shift(l),state,count,data.ids().size(),confirmed,session.exists()&&Boolean.TRUE.equals(session.getBoolean("isSample"))));
        }
        result.sort(Comparator.comparing(Lesson::date).thenComparingInt(Lesson::shift).reversed());return result;
    }
    private record Snapshot(DocumentSnapshot session,Map<String,DocumentSnapshot> records,SortedSet<String> ids){}
    private Snapshot snapshot(Transaction tx,DocumentSnapshot lesson) {
        var sr=ref("attendance_sessions",lesson.getId());
        var session=repo.await(tx==null?sr.get():tx.get(sr));
        var rq=db.collection("attendance_records").whereEqualTo("lessonId",lesson.getId());
        Map<String,DocumentSnapshot> records=new TreeMap<>();
        for(var r:repo.await(tx==null?rq.get():tx.get(rq)).getDocuments())records.put(s(r,"studentId"),r);
        SortedSet<String> ids=new TreeSet<>(records.keySet());
        if(!session.exists()||!"closed".equals(s(session,"status"))||records.isEmpty()){
            var eq=db.collection("enrollments").whereEqualTo("sectionId",s(lesson,"sectionId"));
            for(var e:repo.await(tx==null?eq.get():tx.get(eq)).getDocuments())if(active(e))ids.add(s(e,"studentId"));
        }
        if(ids.size()>400)throw rejected(HttpStatus.CONFLICT,"Lớp vượt giới hạn 400 sinh viên.");
        return new Snapshot(session,records,ids);
    }
    private static boolean confirmed(Snapshot data){return !data.ids().isEmpty()&&data.ids().stream().allMatch(uid->{
        var r=data.records().get(uid);return r!=null&&r.getTimestamp("confirmedAt")!=null;
    });}
    private static String revision(DocumentSnapshot l,Snapshot data){
        StringBuilder b=new StringBuilder(l.getId()).append(l.getUpdateTime()).append(data.session().getUpdateTime());
        for(String uid:data.ids()){
            var r=data.records().get(uid);b.append('|').append(uid).append(':');
            if(r!=null)b.append(r.getUpdateTime()).append(':').append(s(r,"status"));
        }
        try{return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(b.toString().getBytes(StandardCharsets.UTF_8)));}
        catch(Exception e){throw new IllegalStateException(e);}
    }
    public Roster roster(UserResponse u,String lessonId){
        var l=repo.await(ref("lessons",lessonId).get());owner(u,l);var data=snapshot(null,l);
        var users=many("users",data.ids());var profiles=many("student_profiles",data.ids());
        List<Student> students=new ArrayList<>();
        for(String uid:data.ids()){
            var r=data.records().get(uid);
            students.add(new Student(uid,val(users,uid,"fullName"),val(profiles,uid,"studentCode"),val(profiles,uid,"cohortClassCode"),
                r==null?"absent":s(r,"status"),r!=null&&Boolean.TRUE.equals(r.getBoolean("isSample"))));
        }
        students.sort(Comparator.comparing(Student::studentCode));
        var section=repo.await(ref("class_sections",s(l,"sectionId")).get());
        var course=repo.await(ref("courses",s(section,"courseId")).get());
        return new Roster(lessonId,DisplayLanguage.field(course,"name","nameEn"),date(l).toString(),shift(l),students,revision(l,data),started(l),confirmed(data));
    }
    public Roster confirm(UserResponse u,String lessonId,Confirm request){
        lecturer(u);ref("lessons",lessonId);
        repo.await(db.runTransaction(tx->{
            var l=tx.get(ref("lessons",lessonId)).get();owner(u,l);
            if(!started(l))throw rejected(HttpStatus.CONFLICT,"Buổi học chưa bắt đầu.");
            var data=snapshot(tx,l);
            if(!revision(l,data).equals(request.revision()))throw rejected(HttpStatus.CONFLICT,"Danh sách vừa thay đổi. Vui lòng tải lại trước khi xác nhận.");
            Map<String,String> statuses=new TreeMap<>();
            for(var mark:request.students())if(statuses.put(mark.uid(),mark.status())!=null)
                throw rejected(HttpStatus.BAD_REQUEST,"Danh sách trùng sinh viên.");
            if(!statuses.keySet().equals(data.ids()))throw rejected(HttpStatus.CONFLICT,"Danh sách sinh viên đã thay đổi. Vui lòng tải lại.");
            Timestamp now=Timestamp.now();
            for(String uid:data.ids()){
                var old=data.records().get(uid);String status=statuses.get(uid);
                Map<String,Object> record=new HashMap<>();
                record.put("lessonId",lessonId);record.put("sectionId",s(l,"sectionId"));record.put("studentId",uid);record.put("sessionId",lessonId);
                record.put("status",status);record.put("confirmedAt",now);record.put("confirmedBy",u.uid());record.put("updatedAt",now);
                if(old==null||!status.equals(s(old,"status")))record.put("markedBy",u.uid());
                if(old==null){record.put("createdAt",now);record.put("checkedInAt",null);record.put("checkInMethod",null);record.put("note",null);}
                tx.set(ref("attendance_records",lessonId+"_"+uid),record,SetOptions.merge());
            }
            Map<String,Object> session=new HashMap<>();session.put("status","closed");session.put("closedAt",now);session.put("updatedAt",now);
            if(!data.session().exists()){
                session.put("lessonId",lessonId);session.put("createdBy",u.uid());session.put("openedAt",now);session.put("createdAt",now);
                session.put("allowedMethods",List.of());session.put("qrTokenHash",null);session.put("codeHash",null);
            }
            tx.set(ref("attendance_sessions",lessonId),session,SetOptions.merge());return null;
        }));return roster(u,lessonId);
    }
}
