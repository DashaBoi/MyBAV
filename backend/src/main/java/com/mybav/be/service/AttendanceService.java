package com.mybav.be.service;

import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.mybav.be.dto.AttendanceDto.*;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.repository.AttendanceRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.*;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

@Service
public class AttendanceService {
    private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final LocalTime[] START = {LocalTime.of(7,30), LocalTime.of(9,45),
        LocalTime.of(13,0), LocalTime.of(15,15)};
    // A shift can be reopened until the next shift starts; last shift ends at 17:15.
    private static final LocalTime[] END = {START[1], START[2], START[3], LocalTime.of(17,15)};
    private final AttendanceRepository repo;
    private final Firestore db;
    private final byte[] secret;
    private final Map<String, Attempts> attempts = new ConcurrentHashMap<>();
    private record Attempts(long minute, int count) {}
    public AttendanceService(AttendanceRepository repo,
            @Value("${mybav.attendance.secret:}") String secret) {
        this.repo = repo; this.db = repo.db();
        if (secret.length() < 32) throw new IllegalStateException(
            "Set MYBAV_ATTENDANCE_SECRET to a persistent random secret of at least 32 characters");
        this.secret = secret.getBytes(StandardCharsets.UTF_8);
    }
    private DocumentReference ref(String collection, String id) { return db.collection(collection).document(id); }
    private static String s(DocumentSnapshot d, String key) { return Objects.toString(d.get(key), ""); }
    private static ResponseStatusException reject(HttpStatus status, String message) {
        return new ResponseStatusException(status, message);
    }
    private static void id(String id) {
        if (id == null || !id.matches("[A-Za-z0-9_-]{1,180}"))
            throw reject(HttpStatus.BAD_REQUEST, "Thông tin buổi học không hợp lệ.");
    }
    private static boolean enrolled(DocumentSnapshot d, String section) {
        return section.equals(s(d,"sectionId")) && Set.of("official","trial").contains(s(d,"status"));
    }
    private static int shift(DocumentSnapshot lesson) {
        Number n = (Number) lesson.get("shift");
        if (n == null || n.intValue()<1 || n.intValue()>4) throw new IllegalStateException("Invalid lesson shift");
        return n.intValue();
    }
    private static boolean inWindow(DocumentSnapshot lesson, Instant now) {
        var local = now.atZone(ZONE);
        int i = shift(lesson)-1;
        return local.toLocalDate().toString().equals(s(lesson,"lessonDate"))
            && !local.toLocalTime().isBefore(START[i]) && local.toLocalTime().isBefore(END[i]);
    }
    private static void requireWindow(DocumentSnapshot lesson, Instant now) {
        if ("cancelled".equals(s(lesson,"status")))
            throw reject(HttpStatus.CONFLICT,"Buổi học đã bị hủy.");
        if (!inWindow(lesson,now)) throw reject(HttpStatus.CONFLICT,
            "Chỉ được điểm danh trong ca học; không thể mở lại khi đã sang ca tiếp theo.");
    }
    private static void requireOwner(UserResponse user, DocumentSnapshot lesson) {
        if (!"lecturer".equals(user.role()) || !user.uid().equals(s(lesson,"lecturerId")))
            throw reject(HttpStatus.FORBIDDEN,"Bạn không phụ trách buổi học này.");
    }
    private DocumentSnapshot lesson(String lessonId) {
        id(lessonId); var l=repo.await(ref("lessons",lessonId).get());
        if (!l.exists()) throw reject(HttpStatus.NOT_FOUND,"Không tìm thấy buổi học.");
        return l;
    }
    public Today today(UserResponse user) {
        if (!Set.of("student","lecturer").contains(user.role()))
            throw reject(HttpStatus.FORBIDDEN,"Chức năng dành cho sinh viên và giảng viên.");
        String date=LocalDate.now(ZONE).toString();
        Set<String> sections=new HashSet<>();
        if ("student".equals(user.role())) for (var e:repo.await(db.collection("enrollments")
                .whereEqualTo("studentId",user.uid()).get()).getDocuments())
            if (enrolled(e,s(e,"sectionId"))) sections.add(s(e,"sectionId"));
        List<Lesson> list=new ArrayList<>();
        Map<String,DocumentSnapshot> cache=new HashMap<>();
        for (var l:repo.await(db.collection("lessons").whereEqualTo("lessonDate",date).get()).getDocuments()) {
            boolean allowed="student".equals(user.role()) ? sections.contains(s(l,"sectionId"))
                : user.uid().equals(s(l,"lecturerId"));
            if (!allowed) continue;
            var section=cache.computeIfAbsent("class_sections/"+s(l,"sectionId"), k->repo.await(db.document(k).get()));
            var course=cache.computeIfAbsent("courses/"+s(section,"courseId"), k->repo.await(db.document(k).get()));
            var teacher=cache.computeIfAbsent("users/"+s(l,"lecturerId"), k->repo.await(db.document(k).get()));
            list.add(new Lesson(l.getId(),s(section,"sectionCode"),DisplayLanguage.field(course,"name","nameEn"),s(teacher,"fullName"),
                date,shift(l),s(l,"room"),"online".equals(s(l,"deliveryMode")),
                "cancelled".equals(s(l,"status")),inWindow(l,Instant.now())));
        }
        list.sort(Comparator.comparingInt(Lesson::shift).thenComparing(Lesson::sectionCode));
        return new Today(date,list);
    }
    public Session open(UserResponse user,String lessonId) {
        id(lessonId);
        repo.await(db.runTransaction(tx -> {
            var l=tx.get(ref("lessons",lessonId)).get();
            if (!l.exists()) throw reject(HttpStatus.NOT_FOUND,"Không tìm thấy buổi học.");
            requireOwner(user,l); requireWindow(l,Instant.now());
            var sr=ref("attendance_sessions",lessonId); var session=tx.get(sr).get();
            var roster=tx.get(db.collection("enrollments").whereEqualTo("sectionId",s(l,"sectionId"))).get();
            Set<String> students=new TreeSet<>();
            for (var e:roster.getDocuments()) if (enrolled(e,s(l,"sectionId"))) students.add(s(e,"studentId"));
            // Keep the whole initialization atomic, below Firestore's 500-write limit.
            if (students.size()>400) throw reject(HttpStatus.CONFLICT,"Lớp quá lớn để khởi tạo phiên điểm danh.");
            List<String> studentIds=new ArrayList<>(students);
            List<DocumentReference> refs=studentIds.stream().map(uid->ref("attendance_records",lessonId+"_"+uid)).toList();
            List<DocumentSnapshot> records=refs.isEmpty()?List.of():tx.getAll(refs.toArray(DocumentReference[]::new)).get();
            if (records.stream().anyMatch(r -> r.exists() && r.getTimestamp("confirmedAt") != null))
                throw reject(HttpStatus.CONFLICT,"Buổi học đã xác nhận điểm danh. Vui lòng sửa trong danh sách sinh viên.");
            requireWindow(l,Instant.now());
            Timestamp now=Timestamp.now();
            if (!session.exists() || !"open".equals(s(session,"status"))) {
                String nonce=UUID.randomUUID().toString();
                Map<String,Object> data=new HashMap<>();
                data.put("lessonId",lessonId); data.put("createdBy",user.uid());
                data.put("allowedMethods",List.of("qr","code")); data.put("credentialNonce",nonce);
                data.put("qrTokenHash",hash(qrToken(lessonId,nonce)));
                data.put("codeHash",hash(code(lessonId,nonce)));
                data.put("status","open"); data.put("closedAt",null); data.put("updatedAt",now);
                if (!session.exists()) { data.put("openedAt",now); data.put("createdAt",now); }
                tx.set(sr,data,SetOptions.merge());
            }
            for (int i=0;i<records.size();i++) if (!records.get(i).exists()) {
                Map<String,Object> data=new HashMap<>();
                data.put("lessonId",lessonId); data.put("sectionId",s(l,"sectionId"));
                data.put("studentId",studentIds.get(i)); data.put("sessionId",lessonId);
                data.put("status","absent"); data.put("checkedInAt",null); data.put("checkInMethod",null);
                data.put("markedBy",null); data.put("note",null); data.put("confirmedAt",null);
                data.put("confirmedBy",null); data.put("createdAt",now); data.put("updatedAt",now);
                tx.create(refs.get(i),data);
            }
            return null;
        }));
        return view(user,lessonId);
    }
    public Session view(UserResponse user,String lessonId) {
        var l=lesson(lessonId); requireOwner(user,l);
        var sr=ref("attendance_sessions",lessonId);
        // Normalize a forgotten open session on access after its allowed shift window.
        repo.await(db.runTransaction(tx->{
            var fresh=tx.get(ref("lessons",lessonId)).get(); requireOwner(user,fresh);
            var session=tx.get(sr).get();
            if (session.exists() && "open".equals(s(session,"status"))
                    && (!inWindow(fresh,Instant.now()) || "cancelled".equals(s(fresh,"status"))))
                tx.update(sr,Map.of("status","closed","closedAt",Timestamp.now(),"updatedAt",Timestamp.now()));
            return null;
        }));
        var session=repo.await(sr.get());
        if (!session.exists()) return new Session(lessonId,"not_created",null,null,null,null,0,0);
        int total=0,checked=0;
        for(var r:repo.await(db.collection("attendance_records").whereEqualTo("lessonId",lessonId).get()).getDocuments()) {
            total++; if (Set.of("present","late").contains(s(r,"status"))) checked++;
        }
        boolean open="open".equals(s(session,"status")); String nonce=s(session,"credentialNonce");
        String payload=open ? "mybav://attendance?sessionId="+lessonId+"&token="+qrToken(lessonId,nonce) : null;
        return new Session(lessonId,s(session,"status"),iso(session.getTimestamp("openedAt")),
            iso(session.getTimestamp("closedAt")),open?code(lessonId,nonce):null,payload,checked,total);
    }
    public Session close(UserResponse user,String lessonId) {
        id(lessonId);
        repo.await(db.runTransaction(tx->{
            var l=tx.get(ref("lessons",lessonId)).get(); requireOwner(user,l);
            var sr=ref("attendance_sessions",lessonId); var ss=tx.get(sr).get();
            if (ss.exists() && "open".equals(s(ss,"status"))) tx.update(sr,Map.of(
                "status","closed","closedAt",Timestamp.now(),"updatedAt",Timestamp.now()));
            return null;
        }));
        return view(user,lessonId);
    }
    public Result checkIn(UserResponse user,CheckIn request) {
        if (!"student".equals(user.role())) throw reject(HttpStatus.FORBIDDEN,"Chỉ sinh viên được gửi điểm danh.");
        id(request.lessonId()); rateLimit(user.uid());
        return repo.await(db.runTransaction(tx->{
            String lessonId=request.lessonId(); var l=tx.get(ref("lessons",lessonId)).get();
            if(!l.exists()) throw reject(HttpStatus.NOT_FOUND,"Không tìm thấy buổi học.");
            requireWindow(l,Instant.now());
            var enrollments=tx.get(db.collection("enrollments").whereEqualTo("studentId",user.uid())).get();
            if (enrollments.getDocuments().stream().noneMatch(e->enrolled(e,s(l,"sectionId"))))
                throw reject(HttpStatus.FORBIDDEN,"Bạn không thuộc lớp học phần này.");
            var session=tx.get(ref("attendance_sessions",lessonId)).get();
            if (!session.exists() || !"open".equals(s(session,"status")))
                throw reject(HttpStatus.CONFLICT,"Phiên điểm danh chưa mở hoặc đã đóng.");
            String key="qr".equals(request.method())?"qrTokenHash":"codeHash";
            if (!MessageDigest.isEqual(hash(request.value()).getBytes(StandardCharsets.UTF_8),
                    s(session,key).getBytes(StandardCharsets.UTF_8)))
                throw reject(HttpStatus.BAD_REQUEST,"Mã điểm danh không đúng hoặc đã được thay mới.");
            var rr=ref("attendance_records",lessonId+"_"+user.uid()); var record=tx.get(rr).get();
            if (record.exists() && (record.getTimestamp("checkedInAt")!=null || !s(record,"markedBy").isEmpty()))
                return new Result(lessonId,s(record,"status"),iso(record.getTimestamp("checkedInAt")));
            if (record.exists() && record.getTimestamp("confirmedAt")!=null)
                throw reject(HttpStatus.CONFLICT,"Giảng viên đã xác nhận kết quả điểm danh.");
            requireWindow(l,Instant.now());
            Timestamp now=Timestamp.now(); var opened=session.getTimestamp("openedAt");
            if(opened==null) throw new IllegalStateException("Missing openedAt");
            String status=now.toDate().toInstant().isAfter(opened.toDate().toInstant().plusSeconds(900))?"late":"present";
            Map<String,Object> data=new HashMap<>();
            data.put("lessonId",lessonId); data.put("sectionId",s(l,"sectionId")); data.put("studentId",user.uid());
            data.put("sessionId",lessonId); data.put("checkedInAt",now); data.put("checkInMethod",request.method());
            data.put("status",status); data.put("updatedAt",now);
            if(!record.exists()) { data.put("createdAt",now); data.put("markedBy",null);
                data.put("note",null); data.put("confirmedAt",null); data.put("confirmedBy",null); }
            tx.set(rr,data,SetOptions.merge());
            return new Result(lessonId,status,iso(now));
        }));
    }
    // Browser presentation access uses a QR capability token, not a lecturer ID token.
    // It can read presentation data only; it cannot open a session or mark attendance.
    public com.mybav.be.dto.AttendanceDisplayDto.Display presentation(
            com.mybav.be.dto.AttendanceDisplayDto.Request request) {
        String lessonId=request.sessionId();
        var l=lesson(lessonId);
        var session=repo.await(ref("attendance_sessions",lessonId).get());
        if (!session.exists() || !MessageDigest.isEqual(hash(request.token()).getBytes(StandardCharsets.UTF_8),
                s(session,"qrTokenHash").getBytes(StandardCharsets.UTF_8)))
            throw reject(HttpStatus.NOT_FOUND,"Liên kết điểm danh không hợp lệ hoặc đã được thay mới.");
        requireWindow(l,Instant.now());
        if (!"open".equals(s(session,"status")))
            throw reject(HttpStatus.CONFLICT,"Phiên điểm danh đã đóng.");
        var section=repo.await(ref("class_sections",s(l,"sectionId")).get());
        var course=repo.await(ref("courses",s(section,"courseId")).get());
        String nonce=s(session,"credentialNonce");
        int total=0,checked=0;
        for(var r:repo.await(db.collection("attendance_records").whereEqualTo("lessonId",lessonId).get()).getDocuments()) {
            total++; if(Set.of("present","late").contains(s(r,"status"))) checked++;
        }
        return new com.mybav.be.dto.AttendanceDisplayDto.Display(DisplayLanguage.field(course,"name","nameEn"),s(course,"courseCode"),
            s(section,"sectionCode"),s(l,"lessonDate"),shift(l),
            "online".equals(s(l,"deliveryMode"))?"Học online":s(l,"room"),code(lessonId,nonce),
            "mybav://attendance?sessionId="+lessonId+"&token="+request.token(),iso(session.getTimestamp("openedAt")),checked,total);
    }
    private void rateLimit(String uid) {
        long minute=Instant.now().getEpochSecond()/60;
        if(attempts.size()>10000) attempts.entrySet().removeIf(e->e.getValue().minute()<minute);
        Attempts a=attempts.compute(uid,(key,old)->old==null||old.minute()!=minute
            ?new Attempts(minute,1):new Attempts(minute,old.count()+1));
        if(a.count()>10) throw reject(HttpStatus.TOO_MANY_REQUESTS,"Bạn đã thử quá nhiều lần. Vui lòng chờ một phút.");
    }
    private String hmac(String text) {
        try { Mac mac=Mac.getInstance("HmacSHA256"); mac.init(new SecretKeySpec(secret,"HmacSHA256"));
            return Base64.getUrlEncoder().withoutPadding().encodeToString(mac.doFinal(text.getBytes(StandardCharsets.UTF_8)));
        } catch(Exception e) { throw new IllegalStateException(e); }
    }
    private String qrToken(String lessonId,String nonce) { return hmac("qr:"+lessonId+":"+nonce); }
    private String code(String lessonId,String nonce) {
        byte[] bytes=Base64.getUrlDecoder().decode(hmac("code:"+lessonId+":"+nonce));
        long n=java.nio.ByteBuffer.wrap(bytes).getLong() & Long.MAX_VALUE;
        return String.format(Locale.ROOT,"%06d",n%1_000_000);
    }
    private static String hash(String text) {
        try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(text.getBytes(StandardCharsets.UTF_8))); }
        catch(Exception e) { throw new IllegalStateException(e); }
    }
    private static String iso(Timestamp value) { return value==null?null:value.toDate().toInstant().toString(); }
}
