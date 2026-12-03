package com.mybav.be.service;

import com.google.cloud.firestore.DocumentSnapshot;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import java.util.Locale;
import java.util.regex.Pattern;

/** Display-only localization. Never alters persisted values, IDs or business rules. */
public final class DisplayLanguage {
    private DisplayLanguage() {}
    public static String current() {
        if (RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes attributes) {
            return parse(attributes.getRequest().getHeader("Accept-Language"));
        }
        return "vi";
    }
    public static String parse(String header) {
        if (header == null || header.isBlank()) return "vi";
        try {
            for (Locale.LanguageRange range : Locale.LanguageRange.parse(header)) {
                if (range.getWeight() <= 0) continue;
                String code = range.getRange().toLowerCase(Locale.ROOT);
                if (code.equals("en") || code.startsWith("en-")) return "en";
                if (code.equals("vi") || code.startsWith("vi-")) return "vi";
            }
        } catch (IllegalArgumentException ignored) { /* Unsupported header: Vietnamese fallback. */ }
        return "vi";
    }
    public static boolean english() { return "en".equals(current()); }
    public static String field(DocumentSnapshot document, String vi, String en) {
        if (document == null || !document.exists()) return "";
        return choose(document.getString(vi), document.getString(en), english());
    }
    public static String choose(String vi, String en, boolean english) {
        if (english && en != null && !en.isBlank()) return en;
        return vi == null ? "" : vi;
    }
    public static String message(String value, boolean english) {
        if (value == null || !english) return value;
        return switch (value) {
            case "Không có quyền truy cập." -> "Access denied.";
            case "ID không hợp lệ." -> "Invalid ID.";
            case "Không có quyền truy cập buổi học." -> "You do not have access to this lesson.";
            case "Buổi học chưa đến tuần hoặc đã bị hủy." -> "This lesson has not reached its teaching week or has been cancelled.";
            case "Học kỳ hè" -> "Summer semester";
            case "Chưa diễn ra" -> "Not started";
            case "Đang mở" -> "Open";
            case "Kết thúc" -> "Ended";
            case "Chưa kết thúc" -> "Not ended";
            case "Lớp vượt giới hạn 400 sinh viên." -> "The class exceeds the limit of 400 students.";
            case "Buổi học chưa bắt đầu." -> "The lesson has not started.";
            case "Danh sách vừa thay đổi. Vui lòng tải lại trước khi xác nhận." -> "The roster has changed. Please reload it before confirming.";
            case "Danh sách trùng sinh viên." -> "The roster contains duplicate students.";
            case "Danh sách sinh viên đã thay đổi. Vui lòng tải lại." -> "The student roster has changed. Please reload it.";
            case "Thông tin thông báo không hợp lệ." -> "Invalid notification information.";
            case "Bộ lọc không hợp lệ." -> "Invalid filter.";
            case "Trang thông báo không hợp lệ." -> "Invalid notification page.";
            case "Không tìm thấy thông báo." -> "Notification not found.";
            case "Tệp đính kèm" -> "Attachment";
            case "Thông báo không còn tồn tại." -> "This notification no longer exists.";
            case "Học online" -> "Online";
            case "Thời điểm không hợp lệ." -> "Invalid timestamp.";
            case "Không có quyền phát hành thông báo." -> "You do not have permission to publish notifications.";
            case "Loại thông báo không hợp lệ." -> "Invalid notification type.";
            case "Tệp đính kèm không hợp lệ." -> "Invalid attachment.";
            case "Tệp đính kèm phải dùng liên kết HTTPS." -> "Attachments must use HTTPS links.";
            case "Đối tượng không hợp lệ." -> "Invalid audience.";
            case "Không tìm thấy lớp." -> "Class not found.";
            case "Nhóm nhận không hợp lệ." -> "Invalid recipient group.";
            case "Nhóm nhận vượt giới hạn 400 tài khoản." -> "The recipient group exceeds the limit of 400 accounts.";
            case "Thông báo cần từ 1 đến 400 người nhận đang hoạt động." -> "A notification requires between 1 and 400 active recipients.";
            case "Báo nghỉ giảng dạy" -> "Teaching absence report";
            case "Đã cập nhật lịch học bù" -> "Makeup lesson scheduled";
            case "Có đề nghị đổi lớp mới" -> "New class swap proposal";
            case "Bạn có 7 ngày để xác nhận hoặc từ chối. Mở Sàn đổi lớp > Đã đăng để xem." -> "You have 7 days to accept or decline. Open Class exchange > My posts to review.";
            case "Đổi lớp hoàn tất" -> "Class swap completed";
            case "Đề nghị đổi lớp đã hủy" -> "Class swap proposal cancelled";
            case "Một đề nghị liên quan đã bị hủy vì lớp đăng ký của người tham gia đã thay đổi. Mở Sàn đổi lớp để kiểm tra." -> "A related proposal was cancelled because a participant’s registered class has changed. Open Class exchange to check.";
            case "Đề nghị đổi lớp đã cập nhật" -> "Class swap proposal updated";
            case "Đề nghị đã hết hạn sau 7 ngày chưa được xác nhận. Lớp học của hai bên không thay đổi." -> "The proposal expired after 7 days without confirmation. Both students keep their current classes.";
            case "Đề nghị đã kết thúc. Lớp học của hai bên không thay đổi. Mở Sàn đổi lớp để xem trạng thái." -> "The proposal has ended. Both students keep their current classes. Open Class exchange for details.";
            case "Yêu cầu đổi lớp đã hủy" -> "Class swap request cancelled";
            case "Người đăng đã hủy yêu cầu. Các lớp đăng ký không thay đổi." -> "The author cancelled the request. Registered classes are unchanged.";
            case "Thông tin buổi học không hợp lệ." -> "Invalid lesson information.";
            case "Buổi học đã bị hủy." -> "This lesson has been cancelled.";
            case "Chỉ được điểm danh trong ca học; không thể mở lại khi đã sang ca tiếp theo." -> "Attendance is only available during the lesson period and cannot be reopened after the next period starts.";
            case "Bạn không phụ trách buổi học này." -> "You are not assigned to this lesson.";
            case "Không tìm thấy buổi học." -> "Lesson not found.";
            case "Chức năng dành cho sinh viên và giảng viên." -> "This feature is for students and lecturers.";
            case "Lớp quá lớn để khởi tạo phiên điểm danh." -> "The class is too large to open an attendance session.";
            case "Buổi học đã xác nhận điểm danh. Vui lòng sửa trong danh sách sinh viên." -> "Attendance has already been confirmed. Please edit the student roster instead.";
            case "Chỉ sinh viên được gửi điểm danh." -> "Only students can check in.";
            case "Bạn không thuộc lớp học phần này." -> "You are not enrolled in this class.";
            case "Phiên điểm danh chưa mở hoặc đã đóng." -> "The attendance session has not opened or is already closed.";
            case "Mã điểm danh không đúng hoặc đã được thay mới." -> "The attendance code is incorrect or has been replaced.";
            case "Giảng viên đã xác nhận kết quả điểm danh." -> "The lecturer has confirmed the attendance results.";
            case "Liên kết điểm danh không hợp lệ hoặc đã được thay mới." -> "This attendance link is invalid or has been replaced.";
            case "Phiên điểm danh đã đóng." -> "The attendance session is closed.";
            case "Bạn đã thử quá nhiều lần. Vui lòng chờ một phút." -> "Too many attempts. Please wait one minute.";
            case "Hiện tại hệ thống có lỗi. Vui lòng thử lại sau." -> "Something went wrong. Please try again later.";
            case "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại." -> "Your session has expired. Please sign in again.";
            case "Thông tin điểm danh không hợp lệ." -> "Invalid attendance information.";
            case "Vui lòng đăng nhập lại." -> "Please sign in again.";
            case "Cài đặt không hợp lệ." -> "Invalid settings.";
            case "Liên kết điểm danh không hợp lệ." -> "Invalid attendance link.";
            default -> label(value);
        };
    }
    private static String label(String value) {
        if (Pattern.matches("(?:[0-9]{4}[-–][0-9]{4} · )?Học kỳ [1-3]", value)) return value.replace("Học kỳ ", "Semester ");
        if (value.endsWith(" · Học kỳ hè")) return value.replace("Học kỳ hè", "Summer semester");
        if (Pattern.matches("Ca [1-4]", value)) return value.replace("Ca ", "Period ");
        // Only known system label patterns are translated; free-form text stays intact.
        return value.replaceAll("HK([1-3])(?=\\b)", "S$1");
    }
}
