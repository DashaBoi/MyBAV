package com.mybav.be.controller;

import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import com.google.cloud.firestore.DocumentSnapshot;
import com.google.cloud.firestore.Firestore;
import com.google.cloud.firestore.QueryDocumentSnapshot;
import com.mybav.be.service.AdminMobileService;
import com.mybav.be.service.AuthService;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.*;

@RestController
@RequestMapping("/api/admin/mobile")
public class AdminStatisticsController {

    private final Firestore firestore;
    private final AuthService authService;

    public AdminStatisticsController(FirebaseApp app, AuthService authService) {
        this.firestore = FirestoreClient.getFirestore(app);
        this.authService = authService;
    }

    @GetMapping("/statistics")
    public ResponseEntity<Map<String, Object>> getStatistics(
            @RequestHeader(value = "Authorization", required = false) String authHeader,
            @RequestParam(defaultValue = "2026_2027_1") String termId
    ) throws Exception {
        var user = authService.getCurrentUser(authHeader);
        AdminMobileService.admin(user);

        // Map userId -> tên giảng viên từ collection users
        Map<String, String> userNames = new HashMap<>();
        for (DocumentSnapshot uDoc : firestore.collection("users").get().get().getDocuments()) {
            String fullName = uDoc.getString("fullName");
            if (fullName == null || fullName.isBlank()) fullName = uDoc.getString("name");
            if (fullName == null || fullName.isBlank()) fullName = uDoc.getString("displayName");
            if (fullName != null && !fullName.isBlank()) {
                userNames.put(uDoc.getId(), fullName);
            }
        }

        // 1. Thống kê kết quả học tập (Sinh viên)
        List<QueryDocumentSnapshot> results = firestore.collection("study_results")
                .whereEqualTo("termId", termId)
                .get().get().getDocuments();

        double totalGpa = 0;
        int gpaCount = 0;
        int passed = 0;
        int warning = 0;
        int xs = 0, gioi = 0, kha = 0, tb = 0, yeu = 0;

        Map<String, double[]> courseAgg = new LinkedHashMap<>();
        // Mảng double[]: [0]=totalGpa, [1]=gpaCount, [2]=passed, [3]=total
        Map<String, String> courseLecturer = new HashMap<>();

        Map<String, Integer> gradeCounts = new LinkedHashMap<>();
        for (String g : List.of("A", "B+", "B", "C+", "C", "D/F")) {
            gradeCounts.put(g, 0);
        }

        for (DocumentSnapshot doc : results) {
            Double gp = doc.getDouble("gradePoint");
            String status = doc.getString("resultStatus");
            String letter = doc.getString("letterGrade");

            if ("passed".equals(status)) passed++;
            if (gp != null) {
                totalGpa += gp;
                gpaCount++;
                if (gp >= 3.6) xs++;
                else if (gp >= 3.2) gioi++;
                else if (gp >= 2.5) kha++;
                else if (gp >= 2.0) tb++;
                else {
                    yeu++;
                    warning++;
                }
            }
            if (letter != null) {
                if (gradeCounts.containsKey(letter)) {
                    gradeCounts.put(letter, gradeCounts.get(letter) + 1);
                } else if (letter.startsWith("D") || letter.equals("F")) {
                    gradeCounts.put("D/F", gradeCounts.get("D/F") + 1);
                }
            }

            String courseId = doc.getString("courseId");
            String sectionId = doc.getString("sectionId");
            String key = (courseId != null && !courseId.isBlank()) ? courseId : "Chưa rõ môn học";

            double[] agg = courseAgg.computeIfAbsent(key, k -> new double[4]);
            if (sectionId != null && !sectionId.isBlank()) {
                courseLecturer.putIfAbsent(key, sectionId);
            }
            agg[3] += 1;
            if ("passed".equals(status)) agg[2] += 1;
            if (gp != null) {
                agg[0] += gp;
                agg[1] += 1;
            }
            
        }

        double avgGpa = gpaCount > 0 ? Math.round((totalGpa / gpaCount) * 100.0) / 100.0 : 0.0;
        double passRate = results.isEmpty() ? 0.0 : Math.round((passed * 1000.0 / results.size())) / 10.0;
        // Tính GPA trung bình của học kỳ trước
        String[] parts = termId.split("_");
        double gpaDelta = 0.0;
        if (parts.length == 3) {
            int startYear = Integer.parseInt(parts[0]);
            int endYear = Integer.parseInt(parts[1]);
            int sem = Integer.parseInt(parts[2]);
            String prevTermId = (sem == 1)
                    ? (startYear - 1) + "_" + (endYear - 1) + "_2"
                    : startYear + "_" + endYear + "_1";

            List<QueryDocumentSnapshot> prevResults = firestore.collection("study_results")
                    .whereEqualTo("termId", prevTermId)
                    .get().get().getDocuments();

            double prevTotal = 0;
            int prevCount = 0;
            for (DocumentSnapshot pDoc : prevResults) {
                Double pGp = pDoc.getDouble("gradePoint");
                if (pGp != null) {
                    prevTotal += pGp;
                    prevCount++;
                }
            }
            if (prevCount > 0 && gpaCount > 0) {
                double prevAvg = Math.round((prevTotal / prevCount) * 100.0) / 100.0;
                gpaDelta = Math.round((avgGpa - prevAvg) * 100.0) / 100.0;
            }
        }
        int denom = Math.max(gpaCount, 1);
        List<Map<String, Object>> gpaDist = List.of(
                Map.of("label", "Xuất sắc", "percent", Math.round(xs * 100.0 / denom), "count", xs),
                Map.of("label", "Giỏi", "percent", Math.round(gioi * 100.0 / denom), "count", gioi),
                Map.of("label", "Khá", "percent", Math.round(kha * 100.0 / denom), "count", kha),
                Map.of("label", "Trung bình", "percent", Math.round(tb * 100.0 / denom), "count", tb),
                Map.of("label", "Yếu / Kém", "percent", Math.round(yeu * 100.0 / denom), "count", yeu)
        );

        Map<String, Object> studentStats = Map.of(
                "averageGpa", avgGpa,
                "gpaDelta", gpaDelta,
                "totalStudentsWithResults", gpaCount,
                "passRate", passRate,
                "passedCount", passed,
                "totalResults", results.size(),
                "academicWarningCount", warning,
                "gpaDistribution", gpaDist
        );

        // 2. Thống kê lớp học phần & báo nghỉ (Môn học / Giảng viên)
        List<QueryDocumentSnapshot> sections = firestore.collection("class_sections")
                .whereEqualTo("termId", termId)
                .get().get().getDocuments();

        List<QueryDocumentSnapshot> leaves = firestore.collection("leave_requests")
                .get().get().getDocuments();
        int pendingMakeup = 0;
        for (DocumentSnapshot doc : leaves) {
            if ("pending_schedule".equals(doc.getString("status"))) pendingMakeup++;
        }

        List<QueryDocumentSnapshot> attendance = firestore.collection("attendance_records")
                .get().get().getDocuments();
        int attended = 0;
        for (DocumentSnapshot doc : attendance) {
            String s = doc.getString("status");
            if ("present".equals(s) || "late".equals(s) || "excused".equals(s)) attended++;
        }
        double attRate = attendance.isEmpty() ? 0.0 : Math.round((attended * 1000.0 / attendance.size())) / 10.0;

        List<Map<String, Object>> gradeDist = new ArrayList<>();
        for (var entry : gradeCounts.entrySet()) {
            gradeDist.add(Map.of("label", entry.getKey(), "count", entry.getValue()));
        }

        // Map courseId -> tên môn từ collection courses
        Map<String, String> courseNames = new HashMap<>();
        for (DocumentSnapshot cDoc : firestore.collection("courses").get().get().getDocuments()) {
            String name = cDoc.getString("name");
            if (name == null || name.isBlank()) name = cDoc.getString("courseName");
            if (name != null && !name.isBlank()) {
                courseNames.put(cDoc.getId(), name);
                String code = cDoc.getString("code");
                if (code != null && !code.isBlank()) courseNames.put(code, name);
            }
        }

        // Map sectionId -> tên giảng viên từ class_sections (qua lecturerId)
        Map<String, String> sectionLecturers = new HashMap<>();
        for (DocumentSnapshot sDoc : sections) {
            String lName = sDoc.getString("lecturerName");
            if (lName == null || lName.isBlank()) {
                String lId = sDoc.getString("lecturerId");
                if (lId != null && !lId.isBlank()) {
                    lName = userNames.getOrDefault(lId, lId);
                }
            }
            if (lName != null && !lName.isBlank()) {
                sectionLecturers.put(sDoc.getId(), lName);
            }
        }

        List<Map<String, Object>> courseBreakdown = new ArrayList<>();
        for (var entry : courseAgg.entrySet()) {
            String cId = entry.getKey();
            double[] agg = entry.getValue();
            double cAvgGpa = agg[1] > 0 ? Math.round((agg[0] / agg[1]) * 100.0) / 100.0 : 0.0;
            double cPassRate = agg[3] > 0 ? Math.round((agg[2] * 1000.0 / agg[3])) / 10.0 : 0.0;

            String secId = courseLecturer.get(cId);
            String lName = (secId != null && sectionLecturers.containsKey(secId))
                    ? sectionLecturers.get(secId)
                    : "Chưa gán lớp / GV";

            Map<String, Object> item = new LinkedHashMap<>();
            item.put("courseId", cId);
            item.put("courseName", courseNames.getOrDefault(cId, cId));
            item.put("lecturerName", lName);
            item.put("totalResults", (int) agg[3]);
            item.put("passedCount", (int) agg[2]);
            item.put("averageGpa", cAvgGpa);
            item.put("passRate", cPassRate);
            courseBreakdown.add(item);
        }

        // Gom nhóm chi tiết theo từng giảng viên (dùng lecturerId rồi dịch sang tên thật)
        Map<String, int[]> lecturerAgg = new LinkedHashMap<>();
        // int[]: [0]=số lớp đang dạy, [1]=tổng đơn báo nghỉ, [2]=chờ xếp bù
        for (DocumentSnapshot sDoc : sections) {
            String lId = sDoc.getString("lecturerId");
            String lName = sDoc.getString("lecturerName");
            String key;
            if (lName != null && !lName.isBlank()) {
                key = lName;
            } else if (lId != null && !lId.isBlank()) {
                key = userNames.getOrDefault(lId, lId);
            } else {
                key = "Chưa gán giảng viên";
            }
            lecturerAgg.computeIfAbsent(key, k -> new int[3])[0] += 1;
        }
        for (DocumentSnapshot lDoc : leaves) {
            String lId = lDoc.getString("lecturerId");
            String lName = lDoc.getString("lecturerName");
            String key;
            if (lName != null && !lName.isBlank()) {
                key = lName;
            } else if (lId != null && !lId.isBlank()) {
                key = userNames.getOrDefault(lId, lId);
            } else {
                key = "Chưa gán giảng viên";
            }
            int[] agg = lecturerAgg.computeIfAbsent(key, k -> new int[3]);
            agg[1] += 1;
            if ("pending_schedule".equals(lDoc.getString("status"))) {
                agg[2] += 1;
            }
        }

        List<Map<String, Object>> lecturerBreakdown = new ArrayList<>();
        for (var entry : lecturerAgg.entrySet()) {
            int[] agg = entry.getValue();
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("lecturerName", entry.getKey());
            item.put("sectionCount", agg[0]);
            item.put("leaveCount", agg[1]);
            item.put("pendingMakeupCount", agg[2]);
            lecturerBreakdown.add(item);
        }

        Map<String, Object> teachingStats = Map.of(
                "attendanceRate", attRate,
                "totalAttendanceRecords", attendance.size(),
                "openSections", sections.size(),
                "totalLeaveRequests", leaves.size(),
                "pendingMakeupCount", pendingMakeup,
                "gradeDistribution", gradeDist,
                "courseBreakdown", courseBreakdown,
                "lecturerBreakdown", lecturerBreakdown
        );

        return ResponseEntity.ok()
                .cacheControl(CacheControl.noStore())
                .body(Map.of(
                        "termId", termId,
                        "studentStats", studentStats,
                        "teachingStats", teachingStats
                ));
    }
}