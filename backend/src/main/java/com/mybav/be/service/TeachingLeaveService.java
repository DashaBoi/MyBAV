package com.mybav.be.service;

import com.google.api.core.ApiFuture;
import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.dto.TeachingLeaveDto.*;
import org.springframework.stereotype.Service;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import java.time.*;
import java.security.MessageDigest;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.concurrent.*;
import static com.mybav.be.service.TeachingLeaveRules.*;

@Service
public class TeachingLeaveService {
 private final Firestore db;
 public TeachingLeaveService(FirebaseApp app){db=FirestoreClient.getFirestore(app);}
 private DocumentReference ref(String collection,String id){return db.collection(collection).document(id);}
 private static String s(DocumentSnapshot d,String key){return d==null?"":Objects.toString(d.get(key),"");}
 private static int n(DocumentSnapshot d,String key){return d!=null&&d.get(key) instanceof Number v?v.intValue():0;}
 private static String iso(DocumentSnapshot d,String key){return d!=null&&d.get(key) instanceof Timestamp t?t.toDate().toInstant().toString():"";}
 private static String hash(String value){try{return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));}catch(Exception e){throw new IllegalStateException(e);}}
 private DocumentReference leave(String lesson){return ref("leave_requests","tl_"+hash(lesson));}
 private <T>T await(ApiFuture<T> future){try{return future.get(40,TimeUnit.SECONDS);}catch(InterruptedException e){Thread.currentThread().interrupt();throw new IllegalStateException(e);}catch(Exception e){for(Throwable c=e;c!=null;c=c.getCause()){if(c instanceof Rejected r)throw r;if(c instanceof ResponseStatusException r)throw r;}throw new IllegalStateException(e);}}
 private DocumentSnapshot doc(Transaction tx,DocumentReference r){return await(tx==null?r.get():tx.get(r));}
 private List<QueryDocumentSnapshot> query(Transaction tx,Query q){return await(tx==null?q.get():tx.get(q)).getDocuments();}
 private static void role(UserResponse u,String role){if(!role.equals(u.role()))throw new ResponseStatusException(HttpStatus.FORBIDDEN);}
 private DocumentSnapshot exists(DocumentSnapshot d){require(d.exists(),"LESSON_NOT_FOUND");return d;}
 private void access(UserResponse u,DocumentSnapshot lesson){
  if("admin".equals(u.role())||"lecturer".equals(u.role())&&u.uid().equals(s(lesson,"lecturerId")))return;
  if("student".equals(u.role())&&query(null,db.collection("enrollments").whereEqualTo("studentId",u.uid())).stream().anyMatch(e->s(e,"sectionId").equals(s(lesson,"sectionId"))&&Set.of("official","trial").contains(s(e,"status"))))return;
  throw new ResponseStatusException(HttpStatus.FORBIDDEN);
 }
 private static Slot slot(DocumentSnapshot d){return d!=null&&d.exists()?new Slot(d.getId(),s(d,"lessonDate"),n(d,"shift"),s(d,"room"),s(d,"deliveryMode"),s(d,"status")):null;}
 public Detail detail(UserResponse u,String lessonId){
  id(lessonId);var clicked=exists(doc(null,ref("lessons",lessonId)));access(u,clicked);
  var original=clicked;
  var r=doc(null,leave(original.getId()));var section=exists(doc(null,ref("class_sections",id(s(original,"sectionId")))));
  var course=doc(null,ref("courses",id(s(section,"courseId"))));var teacher=doc(null,ref("users",id(s(original,"lecturerId"))));
  var account=doc(null,ref("users",id(u.uid())));boolean privateInfo=Set.of("lecturer","admin").contains(u.role());
  DocumentSnapshot makeup=null;if(r.exists()&&!s(r,"makeupLessonId").isEmpty())makeup=doc(null,ref("lessons",id(s(r,"makeupLessonId"))));
  Request request=r.exists()?new Request(r.getId(),s(r,"status"),privateInfo?s(r,"reasonCode"):"",privateInfo?s(r,"reasonDetail"):"",
    privateInfo?s(r,"suggestedMakeupDate"):"",privateInfo?n(r,"suggestedMakeupShift"):0,iso(r,"createdAt"),iso(r,"scheduledAt"),slot(makeup)):null;
  boolean canReport="lecturer".equals(u.role())&&"scheduled".equals(s(original,"status"))&&!r.exists()&&future(s(original,"lessonDate"),n(original,"shift"),Instant.now());
  return new Detail(original.getId(),s(section,"sectionCode"),DisplayLanguage.field(course,"name","nameEn"),s(teacher,"fullName"),"en".equals(s(account,"preferredLanguage"))?"en":"vi",slot(original),request,canReport,
    "admin".equals(u.role())&&r.exists()&&"pending_schedule".equals(s(r,"status")));
 }
 public Page pending(UserResponse u){
  role(u,"admin");var rows=query(null,db.collection("leave_requests").whereEqualTo("status","pending_schedule").limit(101));
  var items=new ArrayList<Detail>();for(var r:rows.subList(0,Math.min(100,rows.size())))if("teaching_leave".equals(s(r,"requestType")))items.add(detail(u,s(r,"lessonId")));
  items.sort(Comparator.comparing(d->d.request().submittedAt()));return new Page(items,rows.size()>100,"en".equals(s(doc(null,ref("users",id(u.uid()))),"preferredLanguage"))?"en":"vi");
 }
 public Detail report(UserResponse u,String lessonId,Report body){
  role(u,"lecturer");id(lessonId);require(body!=null,"INVALID_REQUEST");String reason=reason(body.reasonCode(),body.reasonDetail());date(body.suggestedDate());int shift=shift(body.suggestedShift());
  var lr=ref("lessons",lessonId);var rr=leave(lessonId);
  await(db.runTransaction(tx->{
   var lesson=exists(doc(tx,lr));require(u.uid().equals(s(lesson,"lecturerId")),"NOT_YOUR_LESSON");
   var previous=doc(tx,rr);if(previous.exists()){require(u.uid().equals(s(previous,"lecturerId")),"NOT_YOUR_LESSON");return null;}
   var section=exists(doc(tx,ref("class_sections",id(s(lesson,"sectionId")))));
   var term=exists(doc(tx,ref("academic_terms",id(s(lesson,"termId")))));
   require("scheduled".equals(s(lesson,"status"))&&!"cancelled".equals(s(section,"status")),"LESSON_UNAVAILABLE");
   require(future(s(lesson,"lessonDate"),n(lesson,"shift"),Instant.now()),"LESSON_ALREADY_STARTED");
   require(future(body.suggestedDate(),shift,Instant.now()),"MAKEUP_IN_PAST");withinTerm(term,body.suggestedDate());
   var session=doc(tx,ref("attendance_sessions",lessonId));require(!session.exists(),"ATTENDANCE_EXISTS");
   var admins=query(tx,db.collection("users").whereEqualTo("role","admin").whereEqualTo("isActive",true).limit(401));
   require(!admins.isEmpty(),"NO_ACTIVE_ADMIN");require(admins.size()<=400,"TOO_MANY_RECIPIENTS");
   Timestamp now=Timestamp.now();Map<String,Object> report=new HashMap<>();
   report.put("requestType","teaching_leave");report.put("lessonId",lessonId);report.put("sectionId",s(lesson,"sectionId"));report.put("termId",s(lesson,"termId"));report.put("lecturerId",u.uid());
   report.put("reasonCode",body.reasonCode());report.put("reasonDetail",reason);report.put("suggestedMakeupDate",body.suggestedDate());report.put("suggestedMakeupShift",shift);
   report.put("status","pending_schedule");report.put("createdAt",now);report.put("updatedAt",now);
   tx.create(rr,report);
   tx.update(lr,Map.of("status","cancelled","leaveRequestId",rr.getId(),"changeReason","Giảng viên báo nghỉ / Lecturer reported absence","updatedAt",now));
   String vi=s(section,"sectionCode")+" · "+s(lesson,"lessonDate")+" · Ca "+n(lesson,"shift")+". Giảng viên đã báo nghỉ; cần cập nhật lịch bù.";
   String en=s(section,"sectionCode")+" · "+s(lesson,"lessonDate")+" · Period "+n(lesson,"shift")+". Lecturer reported absence; schedule a makeup lesson.";
   notices(tx,rr.getId()+"_reported",admins,"leave_request_update","requests",lessonId,"Báo nghỉ giảng dạy","Teaching absence reported",vi,en,now);
   return null;
  }));return detail(u,lessonId);
 }
 private static void withinTerm(DocumentSnapshot term,String raw){
  var day=date(raw);require(term.get("startDate") instanceof Timestamp&&term.get("endDate") instanceof Timestamp,"TERM_DATES_MISSING");
  var first=((Timestamp)term.get("startDate")).toDate().toInstant().atZone(ZONE).toLocalDate();var last=((Timestamp)term.get("endDate")).toDate().toInstant().atZone(ZONE).toLocalDate();
  require(!day.isBefore(first)&&!day.isAfter(last),"OUTSIDE_TERM");
 }
 public Detail schedule(UserResponse u,String lessonId,Schedule body){
  role(u,"admin");id(lessonId);require(body!=null,"INVALID_REQUEST");date(body.date());int shift=shift(body.shift());String room=room(body.room(),body.deliveryMode());
  var rr=leave(lessonId);var lr=ref("lessons",lessonId);var mr=ref("lessons","makeup_"+hash(lessonId));
  await(db.runTransaction(tx->{
   var request=doc(tx,rr);require(request.exists()&&"teaching_leave".equals(s(request,"requestType")),"REQUEST_NOT_FOUND");
   var original=exists(doc(tx,lr));var section=exists(doc(tx,ref("class_sections",id(s(original,"sectionId")))));
   require(s(request,"lecturerId").equals(s(original,"lecturerId")),"LECTURER_CHANGED");
   if("scheduled".equals(s(request,"status"))){var saved=doc(tx,mr);require(saved.exists()&&body.date().equals(s(saved,"lessonDate"))&&shift==n(saved,"shift")&&room.equals(s(saved,"room"))&&body.deliveryMode().equals(s(saved,"deliveryMode")),"MAKEUP_ALREADY_SCHEDULED");return null;}
   require("pending_schedule".equals(s(request,"status"))&&"cancelled".equals(s(original,"status"))&&!"cancelled".equals(s(section,"status")),"REQUEST_UNAVAILABLE");
   require(future(body.date(),shift,Instant.now()),"MAKEUP_IN_PAST");
   var term=exists(doc(tx,ref("academic_terms",id(s(original,"termId")))));withinTerm(term,body.date());
   // All schedule writes in this module serialize through this date/period document.
   var lock=ref("schedule_locks",body.date()+"_"+shift);var oldLock=doc(tx,lock);
   var existingMakeup=doc(tx,mr);require(!existingMakeup.exists(),"MAKEUP_ALREADY_SCHEDULED");
   var roster=query(tx,db.collection("enrollments").whereEqualTo("sectionId",s(original,"sectionId")));
   Set<String> recipients=new TreeSet<>();recipients.add(s(original,"lecturerId"));
   Set<String> students=new HashSet<>();for(var e:roster)if(Set.of("official","trial").contains(s(e,"status")))students.add(s(e,"studentId"));recipients.addAll(students);
   Set<String> competingSections=new HashSet<>();
   for(var l:query(tx,db.collection("lessons").whereEqualTo("lessonDate",body.date()))){
    if(n(l,"shift")!=shift||"cancelled".equals(s(l,"status")))continue;
    require(!s(l,"lecturerId").equals(s(original,"lecturerId")),"LECTURER_CONFLICT");
    require(!s(l,"sectionId").equals(s(original,"sectionId")),"CLASS_CONFLICT");
    require(!("offline".equals(body.deliveryMode())&&!"online".equals(s(l,"deliveryMode"))&&room.equalsIgnoreCase(s(l,"room").trim())),"ROOM_CONFLICT");
    competingSections.add(s(l,"sectionId"));
   }
   var ids=new ArrayList<>(competingSections);
   for(int i=0;i<ids.size();i+=10)for(var e:query(tx,db.collection("enrollments").whereIn("sectionId",ids.subList(i,Math.min(i+10,ids.size())))))
    require(!Set.of("official","trial").contains(s(e,"status"))||!students.contains(s(e,"studentId")),"STUDENT_CONFLICT");
   require(recipients.size()<=400,"TOO_MANY_RECIPIENTS");
   var people=new ArrayList<DocumentSnapshot>();for(String uid:recipients){var person=doc(tx,ref("users",id(uid)));if(person.exists()&&Boolean.TRUE.equals(person.getBoolean("isActive")))people.add(person);}
   Timestamp now=Timestamp.now();Map<String,Object> makeup=new HashMap<>();
   makeup.put("sectionId",s(original,"sectionId"));makeup.put("termId",s(original,"termId"));makeup.put("lecturerId",s(original,"lecturerId"));makeup.put("lessonDate",body.date());makeup.put("shift",shift);makeup.put("room",room);makeup.put("deliveryMode",body.deliveryMode());makeup.put("status","scheduled");
   makeup.put("replacesLessonId",lessonId);makeup.put("leaveRequestId",rr.getId());makeup.put("changeReason","Lịch học bù / Makeup lesson");makeup.put("note","Học bù / Makeup: "+s(original,"lessonDate"));makeup.put("createdAt",now);makeup.put("updatedAt",now);
   tx.create(mr,makeup);tx.update(lr,Map.of("replacementLessonId",mr.getId(),"updatedAt",now));
   tx.update(rr,Map.of("status","scheduled","makeupLessonId",mr.getId(),"scheduledBy",u.uid(),"scheduledAt",now,"updatedAt",now));
   Map<String,Object> sectionChange=new HashMap<>();sectionChange.put("registrationRevision",FieldValue.increment(1));sectionChange.put("updatedAt",now);
   var actual=date(body.date());
   if(section.get("startDate") instanceof Timestamp t&&actual.isBefore(t.toDate().toInstant().atZone(ZONE).toLocalDate()))sectionChange.put("startDate",Timestamp.of(Date.from(actual.atStartOfDay(ZONE).toInstant())));
   if(section.get("endDate") instanceof Timestamp t&&actual.isAfter(t.toDate().toInstant().atZone(ZONE).toLocalDate()))sectionChange.put("endDate",Timestamp.of(Date.from(actual.atTime(23,59,59).atZone(ZONE).toInstant())));
   tx.update(section.getReference(),sectionChange);
   tx.set(lock,Map.of("revision",n(oldLock,"revision")+1,"updatedAt",now));
   String vi=s(section,"sectionCode")+" · "+body.date()+" · Ca "+shift+" · "+room+". Lịch học bù đã được cập nhật trên thời khóa biểu.";
   String en=s(section,"sectionCode")+" · "+body.date()+" · Period "+shift+" · "+room+". Your makeup lesson is now on the timetable.";
   notices(tx,rr.getId()+"_scheduled",people,"makeup_scheduled","schedule",mr.getId(),"Đã cập nhật lịch học bù","Makeup lesson scheduled",vi,en,now);
   return null;
  }));return detail(u,lessonId);
 }
 private void notices(Transaction tx,String event,List<? extends DocumentSnapshot> people,String type,String category,String lessonId,String titleVi,String titleEn,String vi,String en,Timestamp now){
  // One content document per language, with private inbox rows. No private absence reason is published.
  for(String language:List.of("vi","en")){
   var selected=people.stream().filter(p->language.equals("en".equals(s(p,"preferredLanguage"))?"en":"vi")).toList();if(selected.isEmpty())continue;
   var notification=ref("notifications",event+"_"+language);String title=language.equals("en")?titleEn:titleVi;String summary=language.equals("en")?en:vi;
   Map<String,Object> content=new HashMap<>();content.put("titleVi",titleVi);content.put("titleEn",titleEn);content.put("summaryVi",vi);content.put("summaryEn",en);content.put("contentVi","<p>"+escape(vi)+"</p>");content.put("contentEn","<p>"+escape(en)+"</p>");content.put("title",title);content.put("summary",summary);content.put("content","<p>"+escape(summary)+"</p>");content.put("attachments",List.of());content.put("type",type);content.put("source","system");content.put("createdBy",null);content.put("targetType","lesson");content.put("targetId",lessonId);content.put("createdAt",now);tx.create(notification,content);
   for(var person:selected){var row=new HashMap<String,Object>();row.put("notificationId",notification.getId());row.put("userId",person.getId());row.put("readAt",null);row.put("createdAt",now);row.put("category",category);tx.create(ref("user_notifications",notification.getId()+"_"+hash(person.getId())),row);}
  }
 }
 private static String escape(String text){return text.replace("&","&amp;").replace("<","&lt;").replace(">","&gt;").replace("\"","&quot;");}
}
