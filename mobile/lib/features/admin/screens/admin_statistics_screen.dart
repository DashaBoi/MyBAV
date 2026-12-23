import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:mybav/app/app_theme.dart';
import '../../../core/config/api_config.dart';

class AdminStatisticsScreen extends StatefulWidget {
  const AdminStatisticsScreen({super.key});

  @override
  State<AdminStatisticsScreen> createState() => _AdminStatisticsScreenState();
}

class _AdminStatisticsScreenState extends State<AdminStatisticsScreen> {
  static const Color bg = Color(0xFFF5F6FA);

  int _selectedTab = 0; // 0 = Sinh viên, 1 = Môn học, 2 = Giảng viên
  String _selectedTermId = '2026_2027_1';
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _data;

  final List<Map<String, String>> _terms = const [
    {'id': '2026_2027_1', 'label': 'HK1 2026-2027'},
    {'id': '2025_2026_2', 'label': 'HK2 2025-2026'},
    {'id': '2025_2026_1', 'label': 'HK1 2025-2026'},
    {'id': '2023_2024_1', 'label': 'HK1 2023-2024'},
  ];

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/api/admin/mobile/statistics?termId=$_selectedTermId',
      );
      final res = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      if (res.statusCode == 200) {
        setState(() {
          _data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = 'Không tải được dữ liệu (mã ${res.statusCode})';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Lỗi kết nối: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        title: Text(
          'Thống kê',
          style: AppTheme.text(
            18,
            color: Colors.white,
            weight: FontWeight.w700,
          ),
        ),
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: _buildSegmentedTab(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _buildTermDropdown(),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? Center(
              child: CircularProgressIndicator(color: AppTheme.navy),
            )
                : _error != null
                ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: AppTheme.text(13, color: AppTheme.navy),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _fetchStats,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.navy,
                      ),
                      child: Text(
                        'Thử lại',
                        style: AppTheme.text(
                          13,
                          color: Colors.white,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
                : RefreshIndicator(
              onRefresh: _fetchStats,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: _selectedTab == 0
                    ? _buildStudentTab()
                    : _selectedTab == 1
                    ? _buildCourseTab()
                    : _buildLecturerTab(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedTab() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE7EAF3),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _tabItem('Sinh viên', 0),
          _tabItem('Môn học', 1),
          _tabItem('Giảng viên', 2),
        ],
      ),
    );
  }

  Widget _tabItem(String title, int index) {
    final active = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: active ? AppTheme.navy : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: AppTheme.text(
              14,
              color: active ? Colors.white : AppTheme.navy,
              weight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTermDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDDE1EC)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedTermId,
          items: _terms
              .map(
                (t) => DropdownMenuItem(
              value: t['id'],
              child: Text(
                t['label']!,
                style: AppTheme.text(
                  13,
                  color: AppTheme.navy,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          )
              .toList(),
          onChanged: (val) {
            if (val == null || val == _selectedTermId) return;
            setState(() => _selectedTermId = val);
            _fetchStats();
          },
        ),
      ),
    );
  }

  List<Widget> _buildStudentTab() {
    final s = (_data?['studentStats'] as Map<String, dynamic>?) ?? {};
    final avgGpa = (s['averageGpa'] ?? 0).toString();
    final totalSv = s['totalStudentsWithResults'] ?? 0;
    final passRate = s['passRate'] ?? 0;
    final passed = s['passedCount'] ?? 0;
    final totalRes = s['totalResults'] ?? 0;
    final warning = s['academicWarningCount'] ?? 0;
    final dist = (s['gpaDistribution'] as List<dynamic>?) ?? [];

    return [
      _buildHeroCard(
        title: 'GPA trung bình toàn kỳ',
        bigValue: avgGpa,
        unit: '/ 4.0',
        subtitle: 'Tính trên $totalSv bản ghi có điểm', badge: '${((s['gpaDelta'] ?? 0) as num) >= 0 ? '+' : ''}${s['gpaDelta'] ?? 0} so với HK trước',
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _buildMetricCard(
              title: 'Tỷ lệ qua môn',
              value: '$passRate%',
              subtitle: '$passed / $totalRes lượt đạt',
              valueColor: AppTheme.navy,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildMetricCard(
              title: 'Cảnh báo học vụ',
              value: '$warning',
              subtitle: 'Điểm hệ 4 dưới 2.0',
              valueColor: Colors.red.shade700,
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      _buildDistributionCard(
        title: 'Phân bố GPA',
        subtitle: 'Tỷ lệ sinh viên theo xếp loại',
        items: dist.map((e) {
          final m = e as Map<String, dynamic>;
          final pct = (m['percent'] as num?)?.toDouble() ?? 0;
          return _BarItem(
            label: m['label'].toString(),
            ratio: (pct / 100.0).clamp(0.0, 1.0),
            trailing: '${pct.round()}%',
          );
        }).toList(),
      ),
    ];
  }

  List<Widget> _buildCourseTab() {
    final t = (_data?['teachingStats'] as Map<String, dynamic>?) ?? {};
    final grades = (t['gradeDistribution'] as List<dynamic>?) ?? [];
    final courses = (t['courseBreakdown'] as List<dynamic>?) ?? [];
    final maxCount = grades.fold<int>(
      1,
          (prev, e) {
        final c = ((e as Map<String, dynamic>)['count'] as num?)?.toInt() ?? 0;
        return c > prev ? c : prev;
      },
    );

    return [
      _buildDistributionCard(
        title: 'Phân bố điểm chữ',
        subtitle: 'Số lượng kết quả theo mức điểm',
        items: grades.map((e) {
          final m = e as Map<String, dynamic>;
          final c = (m['count'] as num?)?.toInt() ?? 0;
          return _BarItem(
            label: m['label'].toString(),
            ratio: (c / maxCount).clamp(0.0, 1.0),
            trailing: '$c',
          );
        }).toList(),
      ),
      const SizedBox(height: 16),
      Text(
        'Chi tiết theo môn học',
        style: AppTheme.text(16, color: AppTheme.navy, weight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      if (courses.isEmpty)
        Text(
          'Chưa có dữ liệu môn học trong học kỳ này.',
          style: AppTheme.text(13, color: const Color(0xFF8A92AA)),
        )
      else
        ...courses.map((e) {
          final c = e as Map<String, dynamic>;
          final name = c['courseName']?.toString() ?? 'Môn học';
          final code = c['courseId']?.toString() ?? '';
          final total = c['totalResults'] ?? 0;
          final passed = c['passedCount'] ?? 0;
          final avgGpa = c['averageGpa'] ?? 0;
          final passRate = (c['passRate'] as num?)?.toDouble() ?? 0;

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE7EAF3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTheme.text(15, color: AppTheme.navy, weight: FontWeight.w700),
                ),
                if (code.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Mã môn: $code',
                    style: AppTheme.text(12, color: const Color(0xFF5D6580)),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'GPA TB: $avgGpa',
                      style: AppTheme.text(12, color: AppTheme.navy, weight: FontWeight.w600),
                    ),
                    const Spacer(),
                    Text(
                      'Qua môn: $passRate% ($passed/$total)',
                      style: AppTheme.text(12, color: AppTheme.navy, weight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (passRate / 100.0).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: const Color(0xFFECEFF6),
                    valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.yellow),
                  ),
                ),
              ],
            ),
          );
        }),
    ];
  }

  List<Widget> _buildLecturerTab() {
    final t = (_data?['teachingStats'] as Map<String, dynamic>?) ?? {};
    final attRate = t['attendanceRate'] ?? 0;
    final attTotal = t['totalAttendanceRecords'] ?? 0;
    final sections = t['openSections'] ?? 0;
    final leaveTotal = t['totalLeaveRequests'] ?? 0;
    final pendingMakeup = t['pendingMakeupCount'] ?? 0;
    final lecturers = (t['lecturerBreakdown'] as List<dynamic>?) ?? [];

    return [
      _buildHeroCard(
        title: 'Tỷ lệ chuyên cần trung bình',
        bigValue: '$attRate%',
        unit: '',
        subtitle: 'Tính trên $attTotal lượt điểm danh',
        badge: '$leaveTotal đơn báo nghỉ',
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _buildMetricCard(
              title: 'Lớp đang mở',
              value: '$sections',
              subtitle: 'Trong học kỳ đã chọn',
              valueColor: AppTheme.navy,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildMetricCard(
              title: 'Báo nghỉ chờ bù',
              value: '$pendingMakeup',
              subtitle: 'Đang chờ xếp lịch',
              valueColor: Colors.orange.shade800,
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Text(
        'Chi tiết theo giảng viên',
        style: AppTheme.text(16, color: AppTheme.navy, weight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      if (lecturers.isEmpty)
        Text(
          'Chưa có dữ liệu giảng viên trong học kỳ này.',
          style: AppTheme.text(13, color: const Color(0xFF8A92AA)),
        )
      else
        ...lecturers.map((e) {
          final l = e as Map<String, dynamic>;
          final name = l['lecturerName']?.toString() ?? 'Giảng viên';
          final secCount = l['sectionCount'] ?? 0;
          final leaveCount = l['leaveCount'] ?? 0;
          final pending = l['pendingMakeupCount'] ?? 0;

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE7EAF3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTheme.text(15, color: AppTheme.navy, weight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      '$secCount lớp',
                      style: AppTheme.text(12, color: const Color(0xFF5D6580), weight: FontWeight.w600),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      '$leaveCount báo nghỉ',
                      style: AppTheme.text(12, color: const Color(0xFF5D6580), weight: FontWeight.w600),
                    ),
                    const Spacer(),
                    if ((pending as num) > 0)
                      Text(
                        '$pending chờ xếp bù',
                        style: AppTheme.text(12, color: Colors.orange.shade800, weight: FontWeight.w700),
                      ),
                  ],
                ),
              ],
            ),
          );
        }),
    ];
  }

  Widget _buildHeroCard({
    required String title,
    required String bigValue,
    required String unit,
    required String subtitle,
    required String badge,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.navy,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTheme.text(13, color: Colors.white70)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                bigValue,
                style: AppTheme.text(34, color: Colors.white, weight: FontWeight.w800),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(unit, style: AppTheme.text(15, color: Colors.white70)),
                ),
              ],
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEFC2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  badge,
                  style: AppTheme.text(11, color: AppTheme.navy, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(subtitle, style: AppTheme.text(12, color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7EAF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTheme.text(12, color: const Color(0xFF5D6580))),
          const SizedBox(height: 6),
          Text(value, style: AppTheme.text(24, color: valueColor, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(subtitle, style: AppTheme.text(11, color: const Color(0xFF8A92AA))),
        ],
      ),
    );
  }

  Widget _buildDistributionCard({
    required String title,
    required String subtitle,
    required List<_BarItem> items,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7EAF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTheme.text(16, color: AppTheme.navy, weight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: AppTheme.text(12, color: const Color(0xFF8A92AA))),
          const SizedBox(height: 16),
          ...items.map(
                (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 82,
                    child: Text(
                      item.label,
                      style: AppTheme.text(13, color: AppTheme.navy, weight: FontWeight.w600),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: item.ratio,
                        minHeight: 10,
                        backgroundColor: const Color(0xFFECEFF6),
                        valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.yellow),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 42,
                    child: Text(
                      item.trailing,
                      textAlign: TextAlign.right,
                      style: AppTheme.text(13, color: AppTheme.navy, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarItem {
  final String label;
  final double ratio;
  final String trailing;

  _BarItem({required this.label, required this.ratio, required this.trailing});
}