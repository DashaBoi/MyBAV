package com.mybav.be.service;

import com.google.api.core.ApiFuture;
import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import org.springframework.stereotype.Service;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.TimeUnit;

/** Resumable two-phase allocation. A persisted draw is never rerolled on retry/restart. */
@Service
public class RegistrationAllocationService {
 private final Firestore db;
 public RegistrationAllocationService(FirebaseApp app){db=FirestoreClient.getFirestore(app);}
 private CollectionReference col(String name,String uid){return db.collection(RegistrationDemoRules.collection(name,uid));}
 private static <T>T await(ApiFuture<T> f){try{return f.get(60,TimeUnit.SECONDS);}catch(InterruptedException e){Thread.currentThread().interrupt();throw new IllegalStateException(e);}catch(Exception e){throw new IllegalStateException(e);}}
 private static String text(DocumentSnapshot d,String k){Object v=d.get(k);return v instanceof String s?s:"";}
 private static int number(DocumentSnapshot d,String k){Object v=d.get(k);return v instanceof Number n?n.intValue():0;}
 public static boolean completed(DocumentSnapshot section,Instant deadline){return deadline.toString().equals(section.get("allocationCompletedDeadline"));}
 public void ensure(String uid,String termId){
   var term=await(col("academic_terms",uid).document(termId).get());
   if(!term.exists()||!RegistrationDemoRules.access(termId,term.getData(),uid))return;
   var p=RegistrationService.policy(term);if(!p.valid())return;
   Instant now=RegistrationDemoRules.now(termId,term.getData(),uid,Instant.now());
   if(p.feedback().contains(now)){remind(uid,termId,p.feedback().last());return;}
   if(now.isBefore(p.feedback().last()))return;
   for(var section:await(col("class_sections",uid).whereEqualTo("termId",termId).get()).getDocuments()){
     if("draft".equals(text(section,"status"))||completed(section,p.feedback().last()))continue;
     allocate(uid,termId,section.getReference(),p.feedback().last());
   }
 }
 public void sweep(){
   for(var term:await(db.collection("academic_terms").get()).getDocuments()){
     if(Boolean.TRUE.equals(term.getBoolean("registrationDemo")))continue;
     ensure("",term.getId());
   }
   for(var demo:RegistrationDemoRules.SCENARIOS)ensure(demo.uid(),demo.termId());
 }
 private void remind(String uid,String termId,Instant deadline){
   Query pending=uid.isEmpty()?col("enrollments",uid).whereEqualTo("termId",termId):col("enrollments",uid).whereEqualTo("studentId",uid);
   for(var e:await(pending.get()).getDocuments()){
     if(!termId.equals(text(e,"termId")))continue;
     if(!"trial".equals(text(e,"status"))||!"pending".equals(text(e,"continuationResponse")))continue;
     String student=text(e,"studentId");if(student.isBlank())continue;
     String key="continuation_"+RegistrationLottery.hash(e.getReference().getPath()+"\u0000"+deadline);
     var inboxRef=db.collection("user_notifications").document(key);
     await(db.runTransaction(tx->{var current=await(tx.get(e.getReference()));var existing=await(tx.get(inboxRef));
       if(existing.exists()||!"trial".equals(text(current,"status"))||!"pending".equals(text(current,"continuationResponse")))return true;
       String vi="Tuần học thử đã kết thúc. Vào Đăng ký học phần để trả lời có học tiếp hay không trong hạn phản hồi 3 ngày.";
       String en="Your trial week has ended. Open Course registration and respond within the three-day feedback period.";
       var notice=new HashMap<String,Object>(Map.of("title","Phản hồi học tiếp","titleVi","Phản hồi học tiếp","titleEn","Trial continuation feedback","summary",vi,"content",vi,"summaryVi",vi,"summaryEn",en,"contentVi",vi,"contentEn",en));
       notice.putAll(Map.of("type","continuation_reminder","source","system","createdBy","system","targetType","student","targetId",student,"createdAt",Timestamp.now(),"attachments",List.of()));
       var inbox=new HashMap<String,Object>(Map.of("notificationId",key,"userId",student,"category","registration","createdAt",Timestamp.now()));inbox.put("readAt",null);
       tx.set(db.collection("notifications").document(key),notice);tx.create(inboxRef,inbox);return true;
     }));
   }
 }
 private void allocate(String scope,String termId,DocumentReference sectionRef,Instant deadline){
   String runId=RegistrationLottery.hash(sectionRef.getPath()+"\u0000"+deadline);
   var auditRef=col("registration_allocations",scope).document(runId);
   // Only the isolated supplemental fixture has a fixed, documented loss for demonstrations.
   String seed=RegistrationLottery.seed();
   if("mybav-reg-demo-supplemental".equals(scope)&&"demo-reg-supplemental-c1-1".equals(sectionRef.getId())){
     String other=scope+"-reserved-seat";
     for(int i=0;;i++){String candidate="mybav-fixed-demo-draw-v1-"+i;
       if(RegistrationLottery.rank(List.of(scope,other),candidate).getFirst().equals(other)){seed=candidate;break;}}
   }
   final String drawSeed=seed;
   var audit=await(db.runTransaction(tx->{
     var term=await(tx.get(col("academic_terms",scope).document(termId)));
     var section=await(tx.get(sectionRef));var old=await(tx.get(auditRef));
     var p=RegistrationService.policy(term);
     if(!p.valid()||!deadline.equals(p.feedback().last())||RegistrationDemoRules.now(termId,term.getData(),scope,Instant.now()).isBefore(deadline))throw new IllegalStateException("Allocation deadline changed");
     if(old.exists())return old;
     var roster=await(tx.get(col("enrollments",scope).whereEqualTo("sectionId",sectionRef.getId()))).getDocuments();
     // Limit the audit document to well below Firestore's 1 MiB document limit; fail closed.
     if(roster.size()>1000)throw new IllegalStateException("Allocation roster exceeds supported size");
     Set<String> official=new HashSet<>(),candidates=new HashSet<>();
     List<QueryDocumentSnapshot> trial=new ArrayList<>();
     for(var e:roster){if(!termId.equals(text(e,"termId")))continue;
       if("official".equals(text(e,"status")))official.add(text(e,"studentId"));
       if(!"trial".equals(text(e,"registrationPhase"))||!Set.of("trial","pending_allocation","withdrawn").contains(text(e,"status")))continue;
       trial.add(e);if("continue".equals(text(e,"continuationResponse"))&&"pending_allocation".equals(text(e,"status")))candidates.add(text(e,"studentId"));
     }
     candidates.removeAll(official);boolean cancelled="cancelled".equals(text(section,"status"));int capacity=number(section,"capacity");
     Set<String> winners=cancelled?Set.of():RegistrationLottery.winners(candidates,capacity,official.size(),drawSeed);
     boolean lottery=candidates.size()>Math.max(0,capacity-official.size());
     List<Map<String,Object>> entries=new ArrayList<>();
     for(var e:trial){String uid=text(e,"studentId"),response=text(e,"continuationResponse");
       entries.add(Map.of("enrollmentId",e.getId(),"studentId",uid,"response",response,"outcome",RegistrationLottery.outcome(response,cancelled,winners.contains(uid)||official.contains(uid))));}
     Map<String,Object> data=new HashMap<>(Map.of("termId",termId,"sectionId",sectionRef.getId(),"deadline",deadline.toString(),"seed",drawSeed,"algorithm","sha256-server-seed-rank-v1","capacity",capacity,"officialCount",official.size(),"candidateOrder",RegistrationLottery.rank(candidates,drawSeed),"winners",new ArrayList<>(winners)));
     if(RegistrationDemoRules.scenario(scope).isPresent()){data.put("registrationDemo",true);data.put("demoOwnerUid",scope);data.put("demoFixedDraw",drawSeed.startsWith("mybav-fixed-demo-draw-"));}
     data.put("entries",entries);data.put("lottery",lottery);data.put("completed",false);data.put("createdAt",Timestamp.now());
     tx.create(auditRef,data);tx.update(sectionRef,Map.of("allocationRunId",runId,"registrationRevision",FieldValue.increment(1)));
     return null;
   }));
   if(audit==null)audit=await(auditRef.get());
   if(Boolean.TRUE.equals(audit.getBoolean("completed")))return;
   boolean lottery=Boolean.TRUE.equals(audit.getBoolean("lottery"));
   Object raw=audit.get("entries");if(!(raw instanceof List<?> entries))throw new IllegalStateException("Invalid allocation audit");
   for(Object item:entries){if(!(item instanceof Map<?,?> row))throw new IllegalStateException("Invalid allocation entry");
     apply(scope,sectionRef,runId,row,lottery);
   }
   await(db.runTransaction(tx->{var s=await(tx.get(sectionRef));var t=await(tx.get(col("academic_terms",scope).document(termId)));
     if(!deadline.equals(RegistrationService.policy(t).feedback().last()))throw new IllegalStateException("Allocation policy changed");
     tx.update(auditRef,Map.of("completed",true,"completedAt",Timestamp.now()));
     tx.update(s.getReference(),Map.of("allocationCompletedDeadline",deadline.toString(),"registrationRevision",FieldValue.increment(1)));return true;}));
 }
 private void apply(String scope,DocumentReference sectionRef,String runId,Map<?,?> row,boolean lottery){
   String uid=Objects.toString(row.get("studentId"),""),enrollmentId=Objects.toString(row.get("enrollmentId"),""),outcome=Objects.toString(row.get("outcome"),"");
   if(uid.isBlank()||enrollmentId.isBlank())throw new IllegalStateException("Invalid allocation participant");
   var er=col("enrollments",scope).document(enrollmentId);String noticeId="allocation_"+RegistrationLottery.hash(runId+"\u0000"+enrollmentId);
   await(db.runTransaction(tx->{
     var enrollment=await(tx.get(er));var section=await(tx.get(sectionRef));var profile=await(tx.get(db.collection("student_profiles").document(uid)));
     if(!enrollment.exists()||!uid.equals(text(enrollment,"studentId")))throw new IllegalStateException("Allocation enrollment changed");
     if(runId.equals(text(enrollment,"allocationRunId")))return true;
     if(!Objects.equals(row.get("response"),text(enrollment,"continuationResponse")))throw new IllegalStateException("Allocation response changed");
     String status="won".equals(outcome)?"official":Set.of("lost","cancelled").contains(outcome)?"not_allocated":"withdrawn";
     var change=new HashMap<String,Object>(Map.of("status",status,"allocationOutcome",outcome,"allocationLottery",lottery,"allocationRunId",runId,"allocatedAt",Timestamp.now(),"updatedAt",Timestamp.now()));
     if("expired".equals(outcome))change.put("continuationResponse","expired");
     if("won".equals(outcome))change.put("officialAt",Timestamp.now());
     String vi=switch(outcome){case "won"->"Bạn được học tiếp lớp ";case "lost"->"Bạn không trúng bốc thăm lớp ";case "cancelled"->"Lớp học thử đã bị hủy: ";case "stopped"->"Đã ghi nhận không học tiếp lớp ";default->"Bạn đã quá hạn phản hồi lớp ";};
     String en=switch(outcome){case "won"->"You can continue in class ";case "lost"->"You were not selected for class ";case "cancelled"->"Trial class cancelled: ";case "stopped"->"Your decision not to continue was saved for class ";default->"Your feedback deadline expired for class ";};
     vi+=text(section,"sectionCode");en+=text(section,"sectionCode");
     if(!"won".equals(outcome)){vi+=". Vui lòng chọn lớp khác của cùng học phần trong đợt bổ sung.";en+=". Choose another class for this course during supplemental registration.";}
     var notice=new HashMap<String,Object>(Map.of("title","Kết quả xếp lớp","summary",vi,"content",vi,"titleVi","Kết quả xếp lớp","titleEn","Class allocation results","summaryVi",vi,"summaryEn",en,"contentVi",vi,"contentEn",en));
     notice.putAll(Map.of("type","registration_result","source","system","createdBy","system","targetType","student","targetId",uid,"createdAt",Timestamp.now(),"attachments",List.of()));
     tx.update(er,change);tx.set(db.collection("notifications").document(noticeId),notice);
     var inbox=new HashMap<String,Object>(Map.of("notificationId",noticeId,"userId",uid,"createdAt",Timestamp.now(),"category","registration"));inbox.put("readAt",null);
     tx.set(db.collection("user_notifications").document(noticeId),inbox);
     tx.update(sectionRef,Map.of("registrationRevision",FieldValue.increment(1)));
     if(profile.exists())tx.update(profile.getReference(),Map.of("registrationRevision",FieldValue.increment(1)));return true;
   }));
 }
}
