package com.mybav.be.service;

import com.google.api.core.ApiFuture;
import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.dto.SwapDto.*;
import org.springframework.stereotype.Service;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import java.security.MessageDigest;
import java.nio.charset.StandardCharsets;
import static com.mybav.be.service.SwapRules.*;

@Service
public class SwapService {
 private final Firestore db;
 public SwapService(FirebaseApp app){db=FirestoreClient.getFirestore(app);}
 private static String s(DocumentSnapshot d,String key){return d!=null&&d.exists()?Objects.toString(d.get(key),""):"";}
 private static int n(DocumentSnapshot d,String key){return d!=null&&d.get(key) instanceof Number number?number.intValue():0;}
 private static Instant instant(DocumentSnapshot d,String key){return d!=null&&d.get(key) instanceof Timestamp t?t.toDate().toInstant():null;}
 private static String iso(DocumentSnapshot d,String key){var i=instant(d,key);return i==null?"":i.toString();}
 private static Timestamp time(Instant t){return Timestamp.ofTimeSecondsAndNanos(t.getEpochSecond(),t.getNano());}
 private static String hash(String value){try{return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));}catch(Exception e){throw new IllegalStateException(e);}}
 private DocumentReference ref(String collection,String key){return db.collection(collection).document(id(key));}
 private <T>T await(ApiFuture<T> f){try{return f.get(40,TimeUnit.SECONDS);}catch(InterruptedException e){Thread.currentThread().interrupt();throw new IllegalStateException(e);}catch(Exception e){for(Throwable cause=e;cause!=null;cause=cause.getCause()){if(cause instanceof Rejected r)throw r;if(cause instanceof ResponseStatusException r)throw r;}throw new IllegalStateException(e);}}
 private DocumentSnapshot doc(Transaction tx,String collection,String key){var r=ref(collection,key);return await(tx==null?r.get():tx.get(r));}
 private List<DocumentSnapshot> query(Transaction tx,Query q,int max){var rows=await(tx==null?q.limit(max+1).get():tx.get(q.limit(max+1))).getDocuments();require(rows.size()<=max,"RESULT_TOO_LARGE");return new ArrayList<>(rows);}
 private Map<String,DocumentSnapshot> many(Transaction tx,String collection,Collection<String> input){
  var ids=input.stream().filter(v->v!=null&&!v.isBlank()).distinct().toList();var out=new HashMap<String,DocumentSnapshot>();
  for(int i=0;i<ids.size();i+=100){var refs=ids.subList(i,Math.min(i+100,ids.size())).stream().map(v->ref(collection,v)).toArray(DocumentReference[]::new);for(var d:await(tx==null?db.getAll(refs):tx.getAll(refs)))if(d.exists())out.put(d.getId(),d);}return out;
 }
 private static void student(UserResponse u){if(!"student".equals(u.role()))throw new ResponseStatusException(HttpStatus.FORBIDDEN);}
 private record World(Map<String,DocumentSnapshot> sections,Map<String,DocumentSnapshot> courses,Map<String,DocumentSnapshot> terms,Map<String,DocumentSnapshot> teachers,Map<String,List<Slot>> slots,Set<String> badSchedules,Instant now){}
 private record Account(DocumentSnapshot user,DocumentSnapshot profile,List<DocumentSnapshot> enrollments,Set<String> curriculum,Set<String> passed){}
 private World world(Transaction tx,Instant now){
  var sections=new HashMap<String,DocumentSnapshot>();for(var section:query(tx,db.collection("class_sections"),1000))sections.put(section.getId(),section);
  var courses=many(tx,"courses",sections.values().stream().map(d->s(d,"courseId")).toList());var terms=many(tx,"academic_terms",sections.values().stream().map(d->s(d,"termId")).toList());var teachers=many(tx,"users",sections.values().stream().map(d->s(d,"lecturerId")).toList());
  var slots=new HashMap<String,List<Slot>>();var bad=new HashSet<String>();String today=now.atZone(ZONE).toLocalDate().toString();
  for(var lesson:query(tx,db.collection("lessons").whereGreaterThanOrEqualTo("lessonDate",today),20000)){
   if("cancelled".equals(s(lesson,"status")))continue;String section=s(lesson,"sectionId");
   try{if(future(s(lesson,"lessonDate"),n(lesson,"shift"),now))slots.computeIfAbsent(section,k->new ArrayList<>()).add(new Slot(s(lesson,"lessonDate"),n(lesson,"shift")));}
   catch(Rejected e){bad.add(section);}
  }
  return new World(sections,courses,terms,teachers,slots,bad,now);
 }
 private Account account(Transaction tx,String uid){
  var user=doc(tx,"users",uid);var profile=doc(tx,"student_profiles",uid);var enrollments=query(tx,db.collection("enrollments").whereEqualTo("studentId",uid),1000);
  var curriculum=new HashSet<String>();String cid=s(profile,"curriculumId");
  if(!cid.isEmpty()){var plan=doc(tx,"curricula",cid);if(plan.get("courseRequirements") instanceof List<?> entries)for(var entry:entries)if(entry instanceof Map<?,?> map&&map.get("courseId") instanceof String value)curriculum.add(value);}
  var passed=new HashSet<String>();for(var result:query(tx,db.collection("study_results").whereEqualTo("studentId",uid),1000))if("published".equals(s(result,"publicationStatus"))&&"passed".equals(s(result,"resultStatus")))passed.add(s(result,"courseId"));
  return new Account(user,profile,enrollments,curriculum,passed);
 }
 private static DocumentSnapshot own(Account a,String section){var matches=a.enrollments.stream().filter(e->section.equals(s(e,"sectionId"))&&"official".equals(s(e,"status"))).toList();return matches.size()==1?matches.getFirst():null;}
 private static Set<String> strings(Object raw){var out=new HashSet<String>();if(raw instanceof List<?> values)for(var v:values)if(v instanceof String text)out.add(text);return out;}
 private String available(World w,DocumentSnapshot section){
  if(section==null||!section.exists())return "SECTION_MISSING";
  if(Set.of("draft","cancelled","completed").contains(s(section,"status")))return "SECTION_UNAVAILABLE";
  var teacher=w.teachers.get(s(section,"lecturerId"));if(teacher==null||!Boolean.TRUE.equals(teacher.getBoolean("isActive"))||!"lecturer".equals(s(teacher,"role")))return "LECTURER_UNAVAILABLE";
  var term=w.terms.get(s(section,"termId"));var end=instant(term,"endDate");if(end==null||!w.now.isBefore(end))return "TERM_ENDED";
  if(w.badSchedules.contains(section.getId())||w.slots.getOrDefault(section.getId(),List.of()).isEmpty())return "SCHEDULE_UNAVAILABLE";
  return "";
 }
 private String eligibility(World w,Account a,String fromId,String toId){
  if(!a.user.exists()||!Boolean.TRUE.equals(a.user.getBoolean("isActive"))||!"student".equals(s(a.user,"role")))return "ACCOUNT_UNAVAILABLE";
  if(!a.profile.exists())return "PROFILE_MISSING";
  var from=w.sections.get(fromId);var to=w.sections.get(toId);String ready=available(w,from);if(!ready.isEmpty())return ready;ready=available(w,to);if(!ready.isEmpty())return ready;
  String pair=pairReason(fromId,toId,s(from,"courseId"),s(to,"courseId"),s(from,"termId"),s(to,"termId"));if(!pair.isEmpty())return pair;
  var enrollment=own(a,fromId);if(enrollment==null||!s(enrollment,"courseId").equals(s(from,"courseId"))||!s(enrollment,"termId").equals(s(from,"termId")))return "OFFICIAL_ENROLLMENT_REQUIRED";
  String courseId=s(to,"courseId");var course=w.courses.get(courseId);if(course==null||!Boolean.TRUE.equals(course.getBoolean("isActive")))return "COURSE_UNAVAILABLE";
  if(!a.curriculum.contains(courseId))return "NOT_IN_CURRICULUM";
  if(!a.passed.containsAll(strings(course.get("prerequisiteCourseIds"))))return "PREREQUISITE_MISSING";
  for(var other:a.enrollments){if(!holds(s(other,"status"))||fromId.equals(s(other,"sectionId")))continue;
   if(courseId.equals(s(other,"courseId"))&&s(to,"termId").equals(s(other,"termId")))return "DUPLICATE_COURSE";
   if(conflicts(w.slots.getOrDefault(toId,List.of()),w.slots.getOrDefault(s(other,"sectionId"),List.of())))return "SCHEDULE_CONFLICT";
  }
  return "";
 }
 private Section section(World w,String id){
  var d=w.sections.get(id);if(d==null)return null;var c=w.courses.get(s(d,"courseId"));var t=w.teachers.get(s(d,"lecturerId"));var schedule=new HashSet<WeekSlot>();
  for(var slot:w.slots.getOrDefault(id,List.of()))schedule.add(new WeekSlot(LocalDate.parse(slot.date()).getDayOfWeek().getValue(),slot.shift()));
  var days=schedule.stream().sorted(Comparator.comparingInt(WeekSlot::weekday).thenComparingInt(WeekSlot::shift)).toList();
  var rounds=new ArrayList<Integer>();if(d.get("teachingRounds") instanceof List<?> list)for(var value:list)if(value instanceof Number number)rounds.add(number.intValue());
  return new Section(id,s(d,"sectionCode"),s(d,"courseId"),s(c,"courseCode"),s(c,"name"),s(c,"nameEn"),s(d,"termId"),n(c,"credits"),s(t,"fullName"),rounds,days);
 }
 private String postReason(World w,Account viewer,DocumentSnapshot post,Set<String> already){
  if(viewer.user.getId().equals(s(post,"ownerId")))return "OWN_POST";
  if(!"open".equals(effective(s(post,"status"),instant(post,"expiresAt"),w.now)))return "POST_CLOSED";
  if(already.contains(post.getId()))return "ALREADY_PROPOSED";
  return eligibility(w,viewer,s(post,"toSectionId"),s(post,"fromSectionId"));
 }
 public Page page(UserResponse user){
  student(user);expireFor(user.uid());Instant now=Instant.now();var w=world(null,now);var viewer=account(null,user.uid());
  var requests=query(null,db.collection("swap_requests").whereArrayContains("participantIds",user.uid()),1000);
  var posts=new LinkedHashMap<String,DocumentSnapshot>();for(var p:query(null,db.collection("swap_posts").whereEqualTo("status","open"),500))if(!expired(instant(p,"expiresAt"),now))posts.put(p.getId(),p);
  for(var p:query(null,db.collection("swap_posts").whereEqualTo("ownerId",user.uid()),500))posts.put(p.getId(),p);
  var missing=requests.stream().map(r->s(r,"postId")).filter(id->!posts.containsKey(id)).toList();posts.putAll(many(null,"swap_posts",missing));
  var owners=many(null,"users",posts.values().stream().map(p->s(p,"ownerId")).toList());var proposers=many(null,"users",requests.stream().map(r->s(r,"proposerId")).toList());
  var already=new HashSet<String>();for(var r:requests)if(user.uid().equals(s(r,"proposerId")))already.add(s(r,"postId"));
  var postViews=new ArrayList<Post>();for(var p:posts.values()){
   boolean mine=user.uid().equals(s(p,"ownerId"));String status=effective(s(p,"status"),instant(p,"expiresAt"),now);String reason=mine?"OWN_POST":postReason(w,viewer,p,already);
   int count=(int)requests.stream().filter(r->p.getId().equals(s(r,"postId"))&&"pending".equals(effective(s(r,"status"),instant(r,"expiresAt"),now))).count();
   postViews.add(new Post(p.getId(),s(p,"ownerId"),s(owners.get(s(p,"ownerId")),"fullName"),section(w,s(p,"fromSectionId")),section(w,s(p,"toSectionId")),status,iso(p,"createdAt"),iso(p,"expiresAt"),iso(p,"completedAt"),reason.isEmpty(),reason,mine?count:0));
  }
  var proposalViews=new ArrayList<Proposal>();for(var r:requests){
   String status=effective(s(r,"status"),instant(r,"expiresAt"),now);String reason="";
   if("pending".equals(status)&&user.uid().equals(s(r,"ownerId"))){reason=eligibility(w,viewer,s(r,"fromSectionId"),s(r,"toSectionId"));if(reason.isEmpty()){var other=account(null,s(r,"proposerId"));String problem=eligibility(w,other,s(r,"toSectionId"),s(r,"fromSectionId"));if(!problem.isEmpty())reason="OTHER_"+problem;}}
   proposalViews.add(new Proposal(r.getId(),s(r,"postId"),s(r,"ownerId"),s(r,"proposerId"),s(proposers.get(s(r,"proposerId")),"fullName"),section(w,s(r,"fromSectionId")),section(w,s(r,"toSectionId")),status,iso(r,"createdAt"),iso(r,"expiresAt"),iso(r,"completedAt"),"pending".equals(status)&&reason.isEmpty()&&user.uid().equals(s(r,"ownerId")),reason));
  }
  postViews.sort(Comparator.comparing(Post::createdAt).reversed());proposalViews.sort(Comparator.comparing(Proposal::createdAt).reversed());
  var sources=new ArrayList<Section>();var targets=new LinkedHashMap<String,Section>();
  for(var enrollment:viewer.enrollments){String id=s(enrollment,"sectionId");var from=w.sections.get(id);if(!"official".equals(s(enrollment,"status"))||!available(w,from).isEmpty())continue;var source=section(w,id);if(sources.stream().noneMatch(v->v.id().equals(id)))sources.add(source);
   for(var target:w.sections.values())if(!target.getId().equals(id)&&s(target,"courseId").equals(s(from,"courseId"))&&s(target,"termId").equals(s(from,"termId"))&&available(w,target).isEmpty())targets.put(target.getId(),section(w,target.getId()));}
  sources.sort(Comparator.comparing(Section::courseCode).thenComparing(Section::sectionCode));var choices=new ArrayList<>(targets.values());choices.sort(Comparator.comparing(Section::sectionCode));
  return new Page("en".equals(s(viewer.user,"preferredLanguage"))?"en":"vi",now.toString(),postViews,proposalViews,sources,choices);
 }
 public Evaluation evaluate(UserResponse user,NewPost body){student(user);require(body!=null,"INVALID_REQUEST");id(body.fromSectionId());id(body.toSectionId());var w=world(null,Instant.now());var a=account(null,user.uid());String reason=eligibility(w,a,body.fromSectionId(),body.toSectionId());return new Evaluation(reason.isEmpty(),reason,section(w,body.fromSectionId()),section(w,body.toSectionId()));}
 public Result post(UserResponse user,NewPost body){
  student(user);require(body!=null,"INVALID_REQUEST");id(body.fromSectionId());id(body.toSectionId());id(body.requestId());String postId="sp_"+hash(user.uid()+"\0"+body.requestId());
  return await(db.runTransaction(tx->{
   var existing=doc(tx,"swap_posts",postId);if(existing.exists()){require(user.uid().equals(s(existing,"ownerId"))&&body.fromSectionId().equals(s(existing,"fromSectionId"))&&body.toSectionId().equals(s(existing,"toSectionId")),"INVALID_REQUEST");return new Result(postId,"open".equals(effective(s(existing,"status"),instant(existing,"expiresAt"),Instant.now()))?"POSTED":effective(s(existing,"status"),instant(existing,"expiresAt"),Instant.now()).toUpperCase(Locale.ROOT),"");}
   Instant now=Instant.now();var w=world(tx,now);var a=account(tx,user.uid());String reason=eligibility(w,a,body.fromSectionId(),body.toSectionId());require(reason.isEmpty(),reason);
   var ownPosts=query(tx,db.collection("swap_posts").whereEqualTo("ownerId",user.uid()),500);
   for(var p:ownPosts)if(body.fromSectionId().equals(s(p,"fromSectionId"))&&"open".equals(effective(s(p,"status"),instant(p,"expiresAt"),now))){if(body.toSectionId().equals(s(p,"toSectionId")))return new Result(p.getId(),"POSTED","");throw new Rejected("ACTIVE_POST_EXISTS");}
   // A source with an outstanding received proposal must not be reposted under a new target.
   var involved=query(tx,db.collection("swap_requests").whereArrayContains("participantIds",user.uid()),1000);
   require(involved.stream().noneMatch(r->user.uid().equals(s(r,"ownerId"))&&body.fromSectionId().equals(s(r,"fromSectionId"))&&"pending".equals(effective(s(r,"status"),instant(r,"expiresAt"),now))),"ACTIVE_POST_EXISTS");
   var enrollment=own(a,body.fromSectionId());Map<String,Object> data=new HashMap<>();data.put("ownerId",user.uid());data.put("fromSectionId",body.fromSectionId());data.put("toSectionId",body.toSectionId());data.put("courseId",s(w.sections.get(body.fromSectionId()),"courseId"));data.put("termId",s(w.sections.get(body.fromSectionId()),"termId"));data.put("ownerEnrollmentId",enrollment.getId());data.put("status","open");data.put("createdAt",time(now));data.put("updatedAt",time(now));data.put("expiresAt",time(now.plus(TTL)));
   tx.create(ref("swap_posts",postId),data);tx.update(a.profile.getReference(),"registrationRevision",FieldValue.increment(1));return new Result(postId,"POSTED","");
  }));
 }
 public Result propose(UserResponse user,String postId){
  student(user);id(postId);String proposalId="sr_"+hash(postId+"\0"+user.uid());
  return await(db.runTransaction(tx->{
   var p=doc(tx,"swap_posts",postId);require(p.exists(),"POST_MISSING");String owner=s(p,"ownerId");require(!user.uid().equals(owner),"OWN_POST");
   var existing=doc(tx,"swap_requests",proposalId);if(existing.exists()){
    require(user.uid().equals(s(existing,"proposerId")),"NOT_YOUR_PROPOSAL");
    if("pending".equals(s(existing,"status"))&&expired(instant(existing,"expiresAt"),Instant.now()))return finish(tx,existing,"expired","RESPONSE_EXPIRED",Instant.now());
    return new Result(proposalId,"pending".equals(s(existing,"status"))?"PROPOSED":s(existing,"status").toUpperCase(Locale.ROOT),s(existing,"closeReason"));
   }
   Instant now=Instant.now();require("open".equals(effective(s(p,"status"),instant(p,"expiresAt"),now)),"POST_CLOSED");var w=world(tx,now);var a=account(tx,owner);var b=account(tx,user.uid());
   String reason=eligibility(w,a,s(p,"fromSectionId"),s(p,"toSectionId"));require(reason.isEmpty(),"OWNER_"+reason);reason=eligibility(w,b,s(p,"toSectionId"),s(p,"fromSectionId"));require(reason.isEmpty(),reason);
   require(own(a,s(p,"fromSectionId")).getId().equals(s(p,"ownerEnrollmentId")),"ENROLLMENT_CHANGED");
   var involvedA=query(tx,db.collection("swap_requests").whereArrayContains("participantIds",owner),1000);var involvedB=query(tx,db.collection("swap_requests").whereArrayContains("participantIds",user.uid()),1000);
   require(pendingCount(involvedA,now)<20&&pendingCount(involvedB,now)<20,"TOO_MANY_PENDING");
   var people=many(tx,"users",List.of(owner,user.uid()));Map<String,Object> data=new HashMap<>();
   data.put("postId",postId);data.put("ownerId",owner);data.put("proposerId",user.uid());data.put("participantIds",List.of(owner,user.uid()));data.put("fromSectionId",s(p,"fromSectionId"));data.put("toSectionId",s(p,"toSectionId"));data.put("ownerEnrollmentId",s(p,"ownerEnrollmentId"));data.put("proposerEnrollmentId",own(b,s(p,"toSectionId")).getId());data.put("status","pending");data.put("createdAt",time(now));data.put("updatedAt",time(now));data.put("expiresAt",time(now.plus(TTL)));
   tx.create(ref("swap_requests",proposalId),data);tx.update(p.getReference(),"updatedAt",time(now));tx.update(a.profile.getReference(),"registrationRevision",FieldValue.increment(1));tx.update(b.profile.getReference(),"registrationRevision",FieldValue.increment(1));
   notice(tx,proposalId+"_new",List.of(owner),people,proposalId,"Có đề nghị đổi lớp mới","New class swap proposal","Bạn có 7 ngày để xác nhận hoặc từ chối. Mở Sàn đổi lớp > Đã đăng để xem.","You have 7 days to accept or decline. Open Class swaps > My posts.",now);
   return new Result(proposalId,"PROPOSED","");
  }));
 }
 private static long pendingCount(List<DocumentSnapshot> rows,Instant now){return rows.stream().filter(r->"pending".equals(effective(s(r,"status"),instant(r,"expiresAt"),now))).count();}
 public Result decide(UserResponse user,String proposalId,Decision body){
  student(user);id(proposalId);require(body!=null&&body.action()!=null&&Set.of("accept","decline","withdraw").contains(body.action()),"INVALID_REQUEST");
  return await(db.runTransaction(tx->{
   var r=doc(tx,"swap_requests",proposalId);require(r.exists(),"PROPOSAL_MISSING");String owner=s(r,"ownerId"),proposer=s(r,"proposerId");
   require(user.uid().equals("withdraw".equals(body.action())?proposer:owner),"NOT_YOUR_PROPOSAL");
   if(!"pending".equals(s(r,"status")))return new Result(proposalId,s(r,"status").toUpperCase(Locale.ROOT),s(r,"closeReason"));
   Instant now=Instant.now();var p=doc(tx,"swap_posts",s(r,"postId"));
   if(expired(instant(r,"expiresAt"),now))return finish(tx,r,"expired","RESPONSE_EXPIRED",now);
   if(!p.exists()||Set.of("cancelled","completed").contains(s(p,"status")))return finish(tx,r,"cancelled","POST_CLOSED",now);
   if("decline".equals(body.action()))return finish(tx,r,"declined","OWNER_DECLINED",now);
   if("withdraw".equals(body.action()))return finish(tx,r,"cancelled","PROPOSER_WITHDREW",now);
   var w=world(tx,now);var a=account(tx,owner);var b=account(tx,proposer);String from=s(r,"fromSectionId"),to=s(r,"toSectionId");
   String reason=eligibility(w,a,from,to);if(reason.isEmpty()){String other=eligibility(w,b,to,from);if(!other.isEmpty())reason="OTHER_"+other;}
   if(!reason.isEmpty())return finish(tx,r,"invalidated",reason,now);
   var oldA=own(a,from);var oldB=own(b,to);
   if(!oldA.getId().equals(s(r,"ownerEnrollmentId"))||!oldB.getId().equals(s(r,"proposerEnrollmentId")))return finish(tx,r,"invalidated","ENROLLMENT_CHANGED",now);
   var first=w.sections.get(from);var second=w.sections.get(to);
   for(var section:List.of(first,second)){
    var roster=query(tx,db.collection("enrollments").whereEqualTo("sectionId",section.getId()),5000);var ids=new HashSet<String>();for(var e:roster)if(holds(s(e,"status")))ids.add(s(e,"studentId"));
    if(!neutralCapacity(ids.size(),n(section,"capacity")))return finish(tx,r,"invalidated","CAPACITY_INVALID",now);
   }
   String newAId=enrollmentId(owner,to),newBId=enrollmentId(proposer,from);var targetA=doc(tx,"enrollments",newAId);var targetB=doc(tx,"enrollments",newBId);
   require(!targetA.exists()||owner.equals(s(targetA,"studentId"))&&to.equals(s(targetA,"sectionId")),"REGISTRATION_CONFLICT");
   require(!targetB.exists()||proposer.equals(s(targetB,"studentId"))&&from.equals(s(targetB,"sectionId")),"REGISTRATION_CONFLICT");
   // Other live offers are cancelled only for the same course/term. Historical
   // attendance and grades are preserved; enrollment documents are never deleted.
   var related=new LinkedHashMap<String,DocumentSnapshot>();
   for(String uid:List.of(owner,proposer))for(var item:query(tx,db.collection("swap_requests").whereArrayContains("participantIds",uid),1000))if("pending".equals(s(item,"status")))related.put(item.getId(),item);
   var otherPosts=new LinkedHashMap<String,DocumentSnapshot>();
   for(String uid:List.of(owner,proposer))for(var post:query(tx,db.collection("swap_posts").whereEqualTo("ownerId",uid),500))if("open".equals(s(post,"status"))&&s(post,"courseId").equals(s(p,"courseId"))&&s(post,"termId").equals(s(p,"termId")))otherPosts.put(post.getId(),post);
   var close=new LinkedHashMap<String,DocumentSnapshot>();
   for(var item:related.values()) {
    if(item.getId().equals(proposalId))continue;
    var relatedSection=w.sections.get(s(item,"fromSectionId"));
    if(relatedSection!=null&&s(relatedSection,"courseId").equals(s(p,"courseId"))&&s(relatedSection,"termId").equals(s(p,"termId")))close.put(item.getId(),item);
   }
   var affected=new HashSet<String>();affected.add(owner);affected.add(proposer);for(var item:close.values()){affected.add(s(item,"ownerId"));affected.add(s(item,"proposerId"));}
   require(close.size()+otherPosts.size()+affected.size()+12<=450,"TOO_MANY_PENDING");var people=many(tx,"users",affected);
   tx.update(oldA.getReference(),Map.of("status","withdrawn","withdrawalReason","class_swap","swappedToSectionId",to,"swapRequestId",proposalId,"swappedAt",time(now),"updatedAt",time(now)));
   tx.update(oldB.getReference(),Map.of("status","withdrawn","withdrawalReason","class_swap","swappedToSectionId",from,"swapRequestId",proposalId,"swappedAt",time(now),"updatedAt",time(now)));
   tx.set(ref("enrollments",newAId),replacement(owner,to,second,s(p,"courseId"),oldA,n(w.courses.get(s(p,"courseId")),"credits"),proposalId,now,targetA.exists()),SetOptions.merge());
   tx.set(ref("enrollments",newBId),replacement(proposer,from,first,s(p,"courseId"),oldB,n(w.courses.get(s(p,"courseId")),"credits"),proposalId,now,targetB.exists()),SetOptions.merge());
   tx.update(r.getReference(),Map.of("status","completed","completedAt",time(now),"updatedAt",time(now)));
   tx.update(p.getReference(),Map.of("status","completed","completedAt",time(now),"acceptedRequestId",proposalId,"updatedAt",time(now)));
   for(var post:otherPosts.values())if(!post.getId().equals(p.getId()))tx.update(post.getReference(),Map.of("status","cancelled","closeReason","ENROLLMENT_CHANGED","updatedAt",time(now)));
   for(var item:close.values())tx.update(item.getReference(),Map.of("status","cancelled","closeReason","ENROLLMENT_CHANGED","closedAt",time(now),"updatedAt",time(now)));
   tx.update(a.profile.getReference(),"registrationRevision",FieldValue.increment(1));tx.update(b.profile.getReference(),"registrationRevision",FieldValue.increment(1));
   tx.update(first.getReference(),Map.of("registrationRevision",FieldValue.increment(1),"updatedAt",time(now)));tx.update(second.getReference(),Map.of("registrationRevision",FieldValue.increment(1),"updatedAt",time(now)));
   notice(tx,proposalId+"_done_a",List.of(owner),people,proposalId,"Đổi lớp hoàn tất","Class swap completed","Bạn đã chuyển sang lớp "+s(second,"sectionCode")+". Thời khóa biểu đã được cập nhật.","You have moved to class "+s(second,"sectionCode")+". Your timetable has been updated.",now);
   notice(tx,proposalId+"_done_b",List.of(proposer),people,proposalId,"Đổi lớp hoàn tất","Class swap completed","Bạn đã chuyển sang lớp "+s(first,"sectionCode")+". Thời khóa biểu đã được cập nhật.","You have moved to class "+s(first,"sectionCode")+". Your timetable has been updated.",now);
   affected.remove(owner);affected.remove(proposer);if(!affected.isEmpty())notice(tx,proposalId+"_others",affected,people,proposalId,"Đề nghị đổi lớp đã hủy","Swap proposal cancelled","Một đề nghị liên quan đã bị hủy vì lớp đăng ký của người tham gia đã thay đổi. Mở Sàn đổi lớp để kiểm tra.","A related proposal was cancelled because a participant's enrollment changed. Open Class swaps to review.",now);
   return new Result(proposalId,"COMPLETED","");
  }));
 }
 private static String enrollmentId(String uid,String section){return "reg_"+hash(uid+"\0"+section);}
 private static Map<String,Object> replacement(String uid,String section,DocumentSnapshot destination,String course,DocumentSnapshot source,int credits,String proposal,Instant now,boolean exists){
  Map<String,Object> out=new HashMap<>();out.put("studentId",uid);out.put("sectionId",section);out.put("courseId",course);out.put("termId",s(destination,"termId"));out.put("credits",credits);out.put("registrationPhase","swap");out.put("status","official");out.put("continuationResponse","not_required");out.put("continuationDeadlineAt",null);out.put("respondedAt",null);out.put("officialAt",time(now));out.put("updatedAt",time(now));out.put("swappedAt",time(now));out.put("swapRequestId",proposal);out.put("originalEnrollmentId",source.getId());out.put("withdrawalReason",FieldValue.delete());out.put("swappedToSectionId",FieldValue.delete());if(!exists)out.put("createdAt",time(now));return out;
 }
 private Result finish(Transaction tx,DocumentSnapshot request,String state,String reason,Instant now){
  var recipients=List.of(s(request,"ownerId"),s(request,"proposerId"));var people=many(tx,"users",recipients);
  tx.update(request.getReference(),Map.of("status",state,"closeReason",reason,"closedAt",time(now),"updatedAt",time(now)));
  notice(tx,request.getId()+"_"+state,recipients,people,request.getId(),"Đề nghị đổi lớp đã cập nhật","Class swap proposal updated",
   state.equals("expired")?"Đề nghị đã hết hạn sau 7 ngày chưa được xác nhận. Lớp học của hai bên không thay đổi.":"Đề nghị đã kết thúc. Lớp học của hai bên không thay đổi. Mở Sàn đổi lớp để xem trạng thái.",
   state.equals("expired")?"This proposal expired after 7 days without confirmation. Neither enrollment was changed.":"This proposal has ended. Neither enrollment was changed. Open Class swaps to review the status.",now);
  return new Result(request.getId(),state.toUpperCase(Locale.ROOT),reason);
 }
 public Result cancel(UserResponse user,String postId){
  student(user);id(postId);return await(db.runTransaction(tx->{var post=doc(tx,"swap_posts",postId);require(post.exists()&&user.uid().equals(s(post,"ownerId")),"NOT_YOUR_POST");
   if(!Set.of("open","expired").contains(s(post,"status")))return new Result(postId,s(post,"status").toUpperCase(Locale.ROOT),"");
   var requests=query(tx,db.collection("swap_requests").whereEqualTo("postId",postId),1000);var pending=requests.stream().filter(r->"pending".equals(s(r,"status"))).toList();require(pending.size()<=100,"TOO_MANY_PENDING");
   var ids=new HashSet<String>();for(var r:pending){ids.add(s(r,"ownerId"));ids.add(s(r,"proposerId"));}var people=many(tx,"users",ids);Instant now=Instant.now();
   tx.update(post.getReference(),Map.of("status","cancelled","updatedAt",time(now)));
   for(var r:pending)tx.update(r.getReference(),Map.of("status","cancelled","closeReason","POST_CANCELLED","closedAt",time(now),"updatedAt",time(now)));
   if(!ids.isEmpty())notice(tx,postId+"_cancelled",ids,people,postId,"Yêu cầu đổi lớp đã hủy","Class swap post cancelled","Người đăng đã hủy yêu cầu. Các lớp đăng ký không thay đổi.","The author cancelled this post. Enrollments remain unchanged.",now);
   return new Result(postId,"CANCELLED","");
  }));
 }
 private void expireFor(String uid){
  Instant now=Instant.now();for(var r:query(null,db.collection("swap_requests").whereArrayContains("participantIds",uid),1000))if("pending".equals(s(r,"status"))&&expired(instant(r,"expiresAt"),now))expireProposal(r.getId());
 }
 private void expireProposal(String id){await(db.runTransaction(tx->{var r=doc(tx,"swap_requests",id);Instant now=Instant.now();if(!r.exists()||!"pending".equals(s(r,"status"))||!expired(instant(r,"expiresAt"),now))return null;finish(tx,r,"expired","RESPONSE_EXPIRED",now);return null;}));}
 public void expireDue(){
  Instant now=Instant.now();query(null,db.collection("swap_requests").whereEqualTo("status","pending"),500).stream().filter(r->expired(instant(r,"expiresAt"),now)).limit(50).forEach(r->expireProposal(r.getId()));
  for(var post:query(null,db.collection("swap_posts").whereEqualTo("status","open"),500))if(expired(instant(post,"expiresAt"),now))await(db.runTransaction(tx->{var fresh=doc(tx,"swap_posts",post.getId());if("open".equals(s(fresh,"status"))&&expired(instant(fresh,"expiresAt"),Instant.now()))tx.update(fresh.getReference(),Map.of("status","expired","updatedAt",Timestamp.now()));return null;}));
 }
 private void notice(Transaction tx,String event,Collection<String> ids,Map<String,DocumentSnapshot> people,String target,String titleVi,String titleEn,String bodyVi,String bodyEn,Instant now){
  for(String language:List.of("vi","en")){
   var recipients=ids.stream().distinct().filter(uid->{var d=people.get(uid);return d!=null&&Boolean.TRUE.equals(d.getBoolean("isActive"))&&language.equals("en".equals(s(d,"preferredLanguage"))?"en":"vi");}).toList();if(recipients.isEmpty())continue;
   String nid="swap_"+hash(event+language);Map<String,Object> data=new HashMap<>();String title=language.equals("en")?titleEn:titleVi;String body=language.equals("en")?bodyEn:bodyVi;
   data.put("titleVi",titleVi);data.put("titleEn",titleEn);data.put("summaryVi",bodyVi);data.put("summaryEn",bodyEn);data.put("contentVi","<p>"+escape(bodyVi)+"</p>");data.put("contentEn","<p>"+escape(bodyEn)+"</p>");data.put("title",title);data.put("summary",body);data.put("content","<p>"+escape(body)+"</p>");data.put("attachments",List.of());data.put("type","swap_update");data.put("source","system");data.put("createdBy",null);data.put("targetType","swap_request");data.put("targetId",target);data.put("createdAt",time(now));tx.create(ref("notifications",nid),data);
   for(String uid:recipients){Map<String,Object> row=new HashMap<>();row.put("notificationId",nid);row.put("userId",uid);row.put("category","requests");row.put("readAt",null);row.put("createdAt",time(now));tx.create(ref("user_notifications",nid+"_"+hash(uid)),row);}
  }
 }
}
