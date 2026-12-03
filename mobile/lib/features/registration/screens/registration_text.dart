String registrationMessage(String code, bool english) {
  final pair = switch (code) {
    'ALLOCATION_PENDING' => (
      'Hệ thống đang chốt kết quả xếp lớp. Vui lòng thử lại sau ít phút.',
      'Class allocation is being finalized. Please try again shortly.',
    ),
    'ALLOCATION_LOST_CLASS' => (
      'Bạn cần chọn lớp khác của cùng học phần.',
      'Choose another class for this course.',
    ),
    'TRIAL_ENDED' => (
      'Lớp đã qua tuần học thử.',
      'The trial week for this class has ended.',
    ),
    'REGISTRATION_CLOSED' => (
      'Hiện chưa mở đăng ký cho học kỳ này.',
      'Registration is currently closed for this semester.',
    ),
    'NOT_IN_CURRICULUM' => (
      'Học phần không thuộc chương trình của bạn.',
      'This course is not in your curriculum.',
    ),
    'COURSE_UNAVAILABLE' => (
      'Học phần hiện không mở đăng ký.',
      'This course is unavailable.',
    ),
    'SECTION_CLOSED' => (
      'Lớp hiện chưa mở đăng ký.',
      'This class is not open for registration.',
    ),
    'SCHEDULE_UNAVAILABLE' => (
      'Lớp chưa có lịch học để kiểm tra trùng lịch.',
      'The class schedule is not available yet.',
    ),
    'DUPLICATE_COURSE' => (
      'Bạn đã đăng ký học phần này trong học kỳ.',
      'You have already registered for this course this semester.',
    ),
    'ALREADY_PASSED' => (
      'Bạn đã đạt học phần này.',
      'You have already passed this course.',
    ),
    'PREREQUISITE_MISSING' => (
      'Chưa đạt học phần tiên quyết.',
      'Prerequisites have not been passed.',
    ),
    'SCHEDULE_CONFLICT' => (
      'Lớp bị trùng lịch với lớp đã đăng ký.',
      'This class conflicts with your registered schedule.',
    ),
    'MAX_CREDITS' => (
      'Vượt số tín chỉ tối đa của học kỳ.',
      'The semester credit limit would be exceeded.',
    ),
    'SECTION_FULL' => (
      'Lớp đã đầy. Vui lòng chọn lớp khác.',
      'The class is full. Please choose another class.',
    ),
    'WITHDRAWAL_CLOSED' => (
      'Không thể hủy lúc này: đã hết hạn hoặc lớp đã bắt đầu.',
      'Withdrawal is closed or the class has already started.',
    ),
    'FEEDBACK_CLOSED' => (
      'Chưa đến thời gian phản hồi hoặc đã hết hạn.',
      'The feedback period has not started or has ended.',
    ),
    'LECTURER_UNAVAILABLE' => (
      'Thông tin giảng viên của lớp chưa sẵn sàng.',
      'The lecturer assignment is not available.',
    ),
    'ACCESS_DENIED' => (
      'Vui lòng đăng nhập lại bằng tài khoản sinh viên.',
      'Please sign in again with a student account.',
    ),
    'REGISTERED' => ('Đăng ký thành công.', 'Registration successful.'),
    'TRIAL_REGISTERED' => (
      'Đăng ký học thử thành công.',
      'Trial registration successful.',
    ),
    'ALREADY_REGISTERED' => (
      'Lớp này đã được đăng ký.',
      'This class is already registered.',
    ),
    'WITHDRAWN' => ('Đã hủy đăng ký.', 'Registration withdrawn.'),
    'RESPONSE_SAVED' => (
      'Đã lưu phản hồi học tiếp.',
      'Your continuation response has been saved.',
    ),
    _ => (
      'Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.',
      'Something went wrong. Please try again later.',
    ),
  };
  return english ? pair.$2 : pair.$1;
}
