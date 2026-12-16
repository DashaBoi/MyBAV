package com.mybav.be.config;
import com.mybav.be.dto.NotificationDto.*;
import com.mybav.be.service.NotificationService;
import com.mybav.be.repository.NotificationRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import org.springframework.beans.factory.annotation.Value;
import java.util.List;
@Component
@Profile("seed-notifications")
public class NotificationSampleSeed implements CommandLineRunner {
  private final NotificationService service;
  private final boolean apply;
  public NotificationSampleSeed(NotificationService service, NotificationRepository repo, @Value("${mybav.notifications.sample.apply:false}") boolean apply) {
    this.service = service;
    this.apply = apply;
    if (!"mybav-7d5fb".equals(repo.db.getOptions().getProjectId())) throw new IllegalStateException("Sample notifications only target mybav-7d5fb");
  }
  @Override public void run(String...args) {
    if (!apply) {
      System.out.println("NOTIFICATIONS PREVIEW: 2 sample general notices for active accounts. No writes. Add --mybav.notifications.sample.apply=true to create them.");
      return;
    }
    var first = new Publish("[Mẫu] Chào mừng bạn đến hộp thông báo MyBAV",
      "Bạn có thể mở thông báo để đọc nội dung đầy đủ và kiểm tra trạng thái đã đọc.",
      "<h2>Hộp thông báo MyBAV</h2><p>Đây là <strong>nội dung mẫu</strong> để kiểm tra giao diện và API.</p><ul><li>Mở thông báo để xem đầy đủ.</li><li>Chấm vàng cho biết thông báo chưa đọc.</li><li>Danh sách chỉ hiển thị thông báo gửi cho tài khoản của bạn.</li></ul>",
      List.of(), "general", "all", null, null, null);
    var second = new Publish("[Mẫu] Nội dung dài và tệp đính kèm",
      "Thông báo có thể chứa tiêu đề, đoạn văn, danh sách, liên kết và tệp đính kèm.",
      "<h2>Cách hiển thị nội dung</h2><p>Phần trên thẻ chỉ là <strong>tóm tắt</strong>. Nội dung đầy đủ được đọc ở màn chi tiết.</p><p>Ảnh có thể nằm trong bài hoặc danh sách tệp đính kèm. Các đường dẫn được mở khi bạn bấm vào.</p><p>Thông báo này không thay đổi lịch học, kết quả đăng ký hay dữ liệu điểm danh của bạn.</p>",
      List.of(), "general", "all", null, null, null);
    for (var entry: List.of(new Object[] {
        "sample_notice_welcome_v1",
        first
      }, new Object[] {
        "sample_notice_content_v1",
        second
      })) {
      var result = service.publishContent(null, (Publish) entry[1], (String) entry[0]);
      System.out.printf("Notification %s: %d new inbox documents%n", result.notificationId(), result.recipients());
    }
    System.out.println("DONE. No email/FCM push sent. Stop and restart backend normally without seed-notifications profile.");
  }
}