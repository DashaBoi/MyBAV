package com.mybav.be.service;
import com.google.api.core.ApiFuture;
import com.google.cloud.firestore.*;
import com.google.cloud.Timestamp;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.dto.AdminMobileDto.*;
import com.mybav.be.dto.CalendarResponse;
import org.springframework.stereotype.Service;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
@Service
public class AdminMobileService {
 private static final ZoneId ZONE=ZoneId.of("Asia/Ho_Chi_Minh");
 private final Firestore db;
 public AdminMobileService(FirebaseApp app){db=FirestoreClient.getFirestore(app);}
 public static void admin(UserResponse u){if(!"admin".equals(u.role()))throw new ResponseStatusException(HttpStatus.FORBIDDEN);}
 private static String s(DocumentSnapshot d,String key){return d!=null&&d.exists()?Objects.toString(d.get(key),""):"";}
 private static int n(DocumentSnapshot d,String key){return d.get(key) instanceof Number v?v.intValue():0;}
 private static String value(String s){return s.isBlank()?"—":s;}
 private static void id(String id){if(id==null||id.isBlank()||id.length()>512||id.contains("/"))throw new IllegalArgumentException("INVALID_FILTER");}
 private <T>T await(ApiFuture<T> f){try{return f.get(35,TimeUnit.SECONDS);}catch(InterruptedException e){Thread.currentThread().interrupt();throw new IllegalStateException(e);}catch(Exception e){throw new IllegalStateException(e);}}
 private List<QueryDocumentSnapshot> query(Query q,int max){var docs=await(q.limit(max+1).get()).getDocuments();if(docs.size()>max)throw new ResponseStatusException(HttpStatus.PAYLOAD_TOO_LARGE,"RESULT_TOO_LARGE");return docs;}
 private DocumentSnapshot doc(String collection,String id){id(id);return await(db.collection(collection).document(id).get());}
 private DocumentSnapshot required(String collection,String id){var d=doc(collection,id);if(!d.exists())throw new ResponseStatusException(HttpStatus.NOT_FOUND);return d;}
 private Map<String,DocumentSnapshot> many(String collection,Collection<String> input){
  var ids=input.stream().filter(v->v!=null&&!v.isBlank()).distinct().toList();var out=new HashMap<String,DocumentSnapshot>();
  for(int i=0;i<ids.size();i+=100){var refs=ids.subList(i,Math.min(i+100,ids.size())).stream().map(v->{id(v);return db.collection(collection).document(v);}).toArray(DocumentReference[]::new);
   for(var d:await(db.getAll(refs)))if(d.exists())out.put(d.getId(),d);}
  return out;
 }
 private static List<Integer> rounds(DocumentSnapshot d){return d.get("teachingRounds") instanceof List<?> list?list.stream().filter(v->v instanceof Number).map(v->((Number)v).intValue()).sorted().toList():List.of();}
 private List<QueryDocumentSnapshot> sections(String termId){return query(db.collection("class_sections").whereEqualTo("termId",termId),500);}
 private String selectTerm(List<DocumentSnapshot> terms,String selected){
  if(selected!=null&&!selected.isBlank()){id(selected);if(terms.stream().noneMatch(t->t.getId().equals(selected)))throw new IllegalArgumentException("INVALID_FILTER");return selected;}
  Instant now=Instant.now();for(var t:terms)if(t.get("startDate") instanceof Timestamp first&&t.get("endDate") instanceof Timestamp last&&!now.isBefore(first.toDate().toInstant())&&!now.isAfter(last.toDate().toInstant()))return t.getId();
  return terms.isEmpty()?"":terms.getFirst().getId();
 }
 public Catalog catalog(UserResponse user,String selected){
  admin(user);var account=required("users",user.uid());var terms=new ArrayList<DocumentSnapshot>(query(db.collection("academic_terms"),100));
  terms.sort(Comparator.comparing((DocumentSnapshot t)->s(t,"academicYear")).thenComparingInt(t->n(t,"semester")).reversed());
  String term=selectTerm(terms,selected);String language="en".equals(s(account,"preferredLanguage"))?"en":"vi";var today=LocalDate.now(ZONE).toString();
  if(term.isEmpty())return new Catalog(user.fullName(),language,today,"",List.of(),List.of(),List.of(),List.of());
  var sections=sections(term);var courses=many("courses",sections.stream().map(t->s(t,"courseId")).toList());
  var teachers=many("users",sections.stream().map(t->s(t,"lecturerId")).toList());for(var teacher:query(db.collection("users").whereEqualTo("role","lecturer").whereEqualTo("isActive",true),500))teachers.putIfAbsent(teacher.getId(),teacher);var counts=new HashMap<String,Set<String>>();
  var ids=sections.stream().map(DocumentSnapshot::getId).toList();
  for(int i=0;i<ids.size();i+=10)for(var e:query(db.collection("enrollments").whereIn("sectionId",ids.subList(i,Math.min(i+10,ids.size()))),10000))if(AdminMobileRules.enrolled(s(e,"status")))counts.computeIfAbsent(s(e,"sectionId"),k->new HashSet<>()).add(s(e,"studentId"));
  var output=new ArrayList<Section>();for(var d:sections){var c=courses.get(s(d,"courseId"));var teacher=teachers.get(s(d,"lecturerId"));output.add(new Section(d.getId(),value(s(d,"sectionCode")),value(s(c,"courseCode")),value(s(c,"name")),s(c,"nameEn"),s(d,"lecturerId"),value(s(teacher,"fullName")),s(d,"status"),c==null?0:n(c,"credits"),n(d,"capacity"),counts.getOrDefault(d.getId(),Set.of()).size(),rounds(d)));}
  output.sort(Comparator.comparing(Section::sectionCode));
  var lecturers=teachers.values().stream().map(t->new Lecturer(t.getId(),value(s(t,"fullName")))).sorted(Comparator.comparing(Lecturer::name)).toList();
  var termItems=terms.stream().map(t->new Term(t.getId(),s(t,"academicYear"),n(t,"semester"),s(t,"name"))).toList();
  var lessons=lessons(term,LocalDate.parse(today),LocalDate.parse(today),"","");
  return new Catalog(user.fullName(),language,today,term,termItems,lecturers,output,lessons.items());
 }
 public Roster roster(UserResponse user,String sectionId){
  admin(user);var section=required("class_sections",sectionId);var rows=query(db.collection("enrollments").whereEqualTo("sectionId",sectionId),5000);
  var best=new HashMap<String,DocumentSnapshot>();for(var e:rows){if(!AdminMobileRules.enrolled(s(e,"status")))continue;String uid=s(e,"studentId");if(uid.isBlank())continue;var old=best.get(uid);if(old==null||AdminMobileRules.priority(s(e,"status"))>AdminMobileRules.priority(s(old,"status")))best.put(uid,e);}
  var users=many("users",best.keySet());var profiles=many("student_profiles",best.keySet());var result=new ArrayList<Student>();
  for(var entry:best.entrySet()){var u=users.get(entry.getKey());var p=profiles.get(entry.getKey());result.add(new Student(entry.getKey(),value(s(p,"studentCode")),value(s(u,"fullName")),value(s(p,"cohortClassCode")),s(entry.getValue(),"status"),u!=null&&Boolean.TRUE.equals(u.getBoolean("isActive"))));}
  result.sort(Comparator.comparing(Student::studentCode).thenComparing(Student::fullName));return new Roster(sectionId,value(s(section,"sectionCode")),n(section,"capacity"),result);
 }
 public CalendarResponse.Week week(UserResponse user,String raw,String termId,String sectionId,String lecturerId){
  admin(user);var start=AdminMobileRules.monday(raw);required("academic_terms",termId);
  sectionId=sectionId==null?"":sectionId;lecturerId=lecturerId==null?"":lecturerId;
  if(!sectionId.isEmpty()){var section=required("class_sections",sectionId);if(!termId.equals(s(section,"termId")))throw new IllegalArgumentException("INVALID_FILTER");}
  if(!lecturerId.isEmpty()){var teacher=required("users",lecturerId);if(!"lecturer".equals(s(teacher,"role")))throw new IllegalArgumentException("INVALID_FILTER");}
  var dated=lessons(termId,start,start.plusDays(6),sectionId,lecturerId);var lessons=dated.items();var days=new ArrayList<CalendarResponse.Day>();
  for(int i=0;i<7;i++){String date=start.plusDays(i).toString();days.add(new CalendarResponse.Day(date,lessons.stream().filter(l->dated.dates().get(l.lessonId()).equals(date)).toList()));}
  return new CalendarResponse.Week(start.toString(),start.plusDays(6).toString(),termId,1,days);
 }
 private record DatedLessons(List<CalendarResponse.Lesson> items,Map<String,String> dates){}
 private DatedLessons lessons(String term,LocalDate first,LocalDate last,String sectionId,String lecturerId){
  var dates=new HashMap<String,String>();var rows=query(db.collection("lessons").whereGreaterThanOrEqualTo("lessonDate",first.toString()).whereLessThanOrEqualTo("lessonDate",last.toString()),10000);
  var picked=rows.stream().filter(l->term.equals(s(l,"termId"))&&(sectionId.isEmpty()||sectionId.equals(s(l,"sectionId")))&&(lecturerId.isEmpty()||lecturerId.equals(s(l,"lecturerId")))).toList();
  var sections=many("class_sections",picked.stream().map(l->s(l,"sectionId")).toList());var courses=many("courses",sections.values().stream().map(s->s(s,"courseId")).toList());var teachers=many("users",picked.stream().map(l->s(l,"lecturerId")).toList());
  var out=new ArrayList<CalendarResponse.Lesson>();for(var l:picked){var section=sections.get(s(l,"sectionId"));var course=courses.get(s(section,"courseId"));var teacher=teachers.get(s(l,"lecturerId"));String room=value(s(l,"room"));String mode=s(l,"deliveryMode");if(mode.isEmpty())mode=room.equalsIgnoreCase("online")?"online":"offline";
   dates.put(l.getId(),s(l,"lessonDate"));out.add(new CalendarResponse.Lesson(l.getId(),s(l,"sectionId"),value(s(section,"sectionCode")),value(s(course,"courseCode")),value(DisplayLanguage.field(course,"name","nameEn")),value(s(teacher,"fullName")),n(l,"shift"),room,mode,"cancelled".equals(s(section,"status"))?"cancelled":s(l,"status"),l.getString("replacesLessonId"),l.getString("changeReason"),l.getString("note")));}
  out.sort(Comparator.comparing((CalendarResponse.Lesson l)->dates.get(l.lessonId())).thenComparingInt(CalendarResponse.Lesson::shift).thenComparing(CalendarResponse.Lesson::sectionCode));return new DatedLessons(out,dates);
 }
}
