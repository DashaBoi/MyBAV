package com.mybav.be.service;
import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.mybav.be.dto.NotificationDto.*;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.repository.NotificationRepository;
import org.jsoup.Jsoup;
import org.jsoup.nodes.Document;
import org.jsoup.safety.Safelist;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.*;

@Service
public class NotificationService {
    private static final Set<String> TYPES=Set.of("general","schedule_changed","lesson_cancelled","makeup_scheduled",
        "registration_result","continuation_reminder","swap_update","leave_request_update","activity_update");
    private static final Set<String> CATEGORIES=Set.of("all","schedule","registration","activity","requests","system");
    private static final Safelist HTML=Safelist.relaxed().removeTags("table","thead","tbody","tfoot","tr","td","th","col","colgroup")
        .removeProtocols("a","href","ftp","http","mailto").addProtocols("a","href","https")
        .removeProtocols("img","src","http").addProtocols("img","src","https");
    private final NotificationRepository repo;
    private final Firestore db;
    public NotificationService(NotificationRepository repo){this.repo=repo;this.db=repo.db;}
    private static ResponseStatusException reject(HttpStatus s,String m){return new ResponseStatusException(s,m);}
    private static String s(DocumentSnapshot d,String key){return Objects.toString(d.get(key),"");}
    private static void id(String id){if(id==null||id.isBlank()||id.length()>512||id.contains("/"))throw reject(HttpStatus.BAD_REQUEST,"Thông tin thông báo không hợp lệ.");}
    private static String iso(Timestamp t){return t==null?null:t.toDate().toInstant().toString();}
    private static String category(String type){return switch(type){
        case "schedule_changed","lesson_cancelled","makeup_scheduled"->"schedule";
        case "registration_result","continuation_reminder"->"registration";
        case "activity_update"->"activity";
        case "swap_update","leave_request_update"->"requests";
        default->"system";
    };}
    public String clean(String html){return html==null?"":Jsoup.clean(html,"",HTML,new Document.OutputSettings().prettyPrint(false));}
    private static boolean https(String value){try{var u=URI.create(value);return "https".equalsIgnoreCase(u.getScheme())&&u.getHost()!=null&&u.getUserInfo()==null;}catch(Exception e){return false;}}
    private Query inbox(String uid,String category,boolean unread){
        Query q=db.collection("user_notifications").whereEqualTo("userId",uid);
        if(!category.equals("all"))q=q.whereEqualTo("category",category);
        if(unread)q=q.whereEqualTo("readAt",null);
        return q.orderBy("createdAt",Query.Direction.DESCENDING).orderBy(FieldPath.documentId(),Query.Direction.DESCENDING);
    }
    private static String noticeText(DocumentSnapshot content, String field) {
        String key = field + (DisplayLanguage.english() ? "En" : "Vi");
        String translated = s(content, key);
        return translated.isBlank() ? s(content, field) : translated;
    }
    private Item item(DocumentSnapshot inbox,DocumentSnapshot content){
        return new Item(inbox.getId(),content.getId(),noticeText(content,"title"),noticeText(content,"summary"),s(content,"type"),category(s(content,"type")),
            s(content,"source"),iso(inbox.getTimestamp("createdAt")),iso(inbox.getTimestamp("readAt")));
    }
    public Page list(UserResponse user,String group,boolean unread,String cursor){
        if(!CATEGORIES.contains(group))throw reject(HttpStatus.BAD_REQUEST,"Bộ lọc không hợp lệ.");
        Query query=inbox(user.uid(),group,unread);
        if(cursor!=null&&!cursor.isBlank()){
            id(cursor);var d=repo.await(db.collection("user_notifications").document(cursor).get());
            if(!d.exists()||!user.uid().equals(s(d,"userId")))throw reject(HttpStatus.BAD_REQUEST,"Trang thông báo không hợp lệ.");
            query=query.startAfter(d.getTimestamp("createdAt"),d.getReference());
        }
        var rows=repo.await(query.limit(31).get()).getDocuments();
        var shown=rows.subList(0,Math.min(rows.size(),30));
        var contents=repo.documents("notifications",shown.stream().map(d->s(d,"notificationId")).toList());
        List<Item> result=new ArrayList<>();
        for(var row:shown){var content=contents.get(s(row,"notificationId"));if(content!=null)result.add(item(row,content));}
        String next=rows.size()>30?shown.getLast().getId():null;
        return new Page(result,next);
    }
    public Summary summary(UserResponse user){
        var q=db.collection("user_notifications").whereEqualTo("userId",user.uid()).whereEqualTo("readAt",null);
        return new Summary(repo.await(q.count().get()).getCount());
    }
    private DocumentSnapshot own(UserResponse user,String inboxId){
        id(inboxId);var d=repo.await(db.collection("user_notifications").document(inboxId).get());
        if(!d.exists()||!user.uid().equals(s(d,"userId")))throw reject(HttpStatus.NOT_FOUND,"Không tìm thấy thông báo.");return d;
    }
    @SuppressWarnings("unchecked")
    private List<Attachment> attachments(DocumentSnapshot content){
        List<Attachment> result=new ArrayList<>();
        if(content.get("attachments") instanceof List<?> list)for(Object object:list)if(object instanceof Map<?,?> a){
            String url=Objects.toString(a.get("url"),"");if(https(url))result.add(new Attachment(Objects.toString(a.get("name"),DisplayLanguage.english()?"Attachment":"Tệp đính kèm"),url,Objects.toString(a.get("mimeType"),"application/octet-stream")));
        }
        return result;
    }
    public Detail detail(UserResponse user,String inboxId){
        var row=own(user,inboxId);var content=repo.await(db.collection("notifications").document(s(row,"notificationId")).get());
        if(!content.exists())throw reject(HttpStatus.NOT_FOUND,"Thông báo không còn tồn tại.");
        return new Detail(item(row,content),clean(noticeText(content,"content")),attachments(content),target(user,content));
    }
    private LessonTarget target(UserResponse user,DocumentSnapshot content){
        if(!"lesson".equals(s(content,"targetType"))||s(content,"targetId").isBlank())return null;
        var l=repo.await(db.collection("lessons").document(s(content,"targetId")).get());if(!l.exists())return null;
        boolean allowed="admin".equals(user.role())||"lecturer".equals(user.role())&&user.uid().equals(s(l,"lecturerId"));
        if("student".equals(user.role())){
            var enrollments=repo.await(db.collection("enrollments").whereEqualTo("studentId",user.uid()).get());
            allowed=enrollments.getDocuments().stream().anyMatch(e->s(e,"sectionId").equals(s(l,"sectionId"))&&Set.of("official","trial").contains(s(e,"status")));
        }
        if(!allowed)return null;
        var section=repo.await(db.collection("class_sections").document(s(l,"sectionId")).get());if(!section.exists())return null;
        var course=repo.await(db.collection("courses").document(s(section,"courseId")).get());
        var teacher=repo.await(db.collection("users").document(s(l,"lecturerId")).get());
        List<Integer> rounds=new ArrayList<>();if(section.get("teachingRounds") instanceof List<?> a)for(Object n:a)if(n instanceof Number v)rounds.add(v.intValue());
        return new LessonTarget(l.getId(),s(l,"termId"),rounds,s(l,"lessonDate"),((Number)l.get("shift")).intValue(),s(section,"sectionCode"),
            course.exists()?DisplayLanguage.field(course,"name","nameEn"):"",teacher.exists()?s(teacher,"fullName"):"","online".equals(s(l,"deliveryMode"))?(DisplayLanguage.english()?"Online":"Học online"):s(l,"room"),s(l,"status"),s(l,"note"));
    }
    public void read(UserResponse user,String inboxId){
        id(inboxId);var ref=db.collection("user_notifications").document(inboxId);
        repo.await(db.runTransaction(tx->{var row=tx.get(ref).get();
            if(!row.exists()||!user.uid().equals(s(row,"userId")))throw reject(HttpStatus.NOT_FOUND,"Không tìm thấy thông báo.");
            if(row.getTimestamp("readAt")==null)tx.update(ref,"readAt",Timestamp.now());return null;
        }));
    }
    public ReadBatch readAll(UserResponse user,String before){
        Instant instant;
        try{instant=before==null?Instant.now():Instant.parse(before);}catch(Exception e){throw reject(HttpStatus.BAD_REQUEST,"Thời điểm không hợp lệ.");}
        if(instant.isAfter(Instant.now()))instant=Instant.now();
        Timestamp cutoff=Timestamp.ofTimeSecondsAndNanos(instant.getEpochSecond(),instant.getNano());
        var q=inbox(user.uid(),"all",true).whereLessThanOrEqualTo("createdAt",cutoff);
        int changed=repo.await(db.runTransaction(tx->{
            var rows=tx.get(q.limit(400)).get().getDocuments();Timestamp now=Timestamp.now();
            for(var row:rows)tx.update(row.getReference(),"readAt",now);
            return rows.size();
        }));
        boolean remaining=!repo.await(q.limit(1).get()).isEmpty();
        return new ReadBatch(instant.toString(),changed,remaining);
    }
    public Published publish(UserResponse user,Publish request){
        if(!"admin".equals(user.role()))throw reject(HttpStatus.FORBIDDEN,"Không có quyền phát hành thông báo.");
        return publishContent(user.uid(),request,null);
    }
    // Also used by an explicitly invoked sample-data runner; no push/email is sent here.
    public Published publishContent(String creator,Publish request,String fixedId){
        if(!TYPES.contains(request.type()))throw reject(HttpStatus.BAD_REQUEST,"Loại thông báo không hợp lệ.");
        if(request.attachments()==null||request.attachments().size()>12)throw reject(HttpStatus.BAD_REQUEST,"Tệp đính kèm không hợp lệ.");
        for(var attachment:request.attachments())if(!https(attachment.url()))throw reject(HttpStatus.BAD_REQUEST,"Tệp đính kèm phải dùng liên kết HTTPS.");
        String targetType=request.targetType(),targetId=request.targetId();
        if(targetType!=null&&!targetType.isBlank()){
            if(!Set.of("lesson","enrollment","leave_request","swap_request","activity").contains(targetType))throw reject(HttpStatus.BAD_REQUEST,"Đối tượng không hợp lệ.");id(targetId);
        }else{targetType=null;targetId=null;}
        Set<String> ids=new TreeSet<>();
        if("section".equals(request.audience())){
            id(request.sectionId());var section=repo.await(db.collection("class_sections").document(request.sectionId()).get());
            if(!section.exists())throw reject(HttpStatus.NOT_FOUND,"Không tìm thấy lớp.");
            for(var e:repo.await(db.collection("enrollments").whereEqualTo("sectionId",request.sectionId()).get()).getDocuments())if(Set.of("official","trial").contains(s(e,"status")))ids.add(s(e,"studentId"));
            if(!s(section,"lecturerId").isBlank())ids.add(s(section,"lecturerId"));
        }else{
            Query query=db.collection("users").whereEqualTo("isActive",true);
            if(!"all".equals(request.audience())){
                if(!Set.of("student","lecturer","admin").contains(request.audience()))throw reject(HttpStatus.BAD_REQUEST,"Nhóm nhận không hợp lệ.");
                query=query.whereEqualTo("role",request.audience());
            }
            var selected=repo.await(query.limit(401).get()).getDocuments();
            if(selected.size()>400)throw reject(HttpStatus.BAD_REQUEST,"Nhóm nhận vượt giới hạn 400 tài khoản.");
            for(var u:selected)ids.add(u.getId());
        }
        if(ids.size()>400)throw reject(HttpStatus.BAD_REQUEST,"Nhóm nhận vượt giới hạn 400 tài khoản.");
        var recipients=repo.documents("users",new ArrayList<>(ids));
        ids.removeIf(uid->!recipients.containsKey(uid)||!Boolean.TRUE.equals(recipients.get(uid).getBoolean("isActive")));
        if(ids.isEmpty()||ids.size()>400)throw reject(HttpStatus.BAD_REQUEST,"Thông báo cần từ 1 đến 400 người nhận đang hoạt động.");
        var notification=fixedId==null?db.collection("notifications").document():db.collection("notifications").document(fixedId);
        if(fixedId!=null&&repo.await(notification.get()).exists())return new Published(notification.getId(),0);
        Timestamp now=Timestamp.now();Map<String,Object> body=new HashMap<>();
        body.put("title",request.title().trim());body.put("summary",request.summary().trim());body.put("content",clean(request.content()));
        body.put("attachments",request.attachments().stream().map(a->Map.of("name",a.name(),"url",a.url(),"mimeType",a.mimeType())).toList());
        body.put("type",request.type());body.put("source",creator==null?"system":"admin");body.put("createdBy",creator);
        body.put("targetType",targetType);body.put("targetId",targetId);body.put("createdAt",now);
        var batch=db.batch();batch.create(notification,body);
        for(String uid:ids){
            Map<String,Object> inbox=new HashMap<>();inbox.put("notificationId",notification.getId());inbox.put("userId",uid);
            inbox.put("readAt",null);inbox.put("createdAt",now);inbox.put("category",category(request.type()));
            batch.create(db.collection("user_notifications").document(notification.getId()+"_"+hash(uid)),inbox);
        }
        repo.await(batch.commit());return new Published(notification.getId(),ids.size());
    }
    private static String hash(String value){try{return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));}catch(Exception e){throw new IllegalStateException(e);}}
}
