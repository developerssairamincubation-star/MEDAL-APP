// lib/modules/authority/models/authority_models.dart
// Data models and mock datasets for the MEDAL Authority Module.
// NOTE: Mock data is utilized here until Phase 2 backend APIs are connected.

import '../../../core/services/api_service.dart';
import '../../../core/services/course_progress_store.dart';
import 'package:flutter/material.dart';
import '../../../core/utils/location_text.dart';

enum AuthorityComplaintStatus {
  assigned('Assigned', Color(0xFF0467B6), Color(0xFFE8F4FD)),
  reviewing('Reviewing', Color(0xFFD97706), Color(0xFFFEF3C7)),
  inProgress('In Progress', Color(0xFF035293), Color(0xFFE8F4FD)),
  completed('Completed', Color(0xFF16A34A), Color(0xFFDCFCE7)),
  rejected('Rejected', Color(0xFFDC2626), Color(0xFFFEE2E2)),
  redirected('Redirected', Color(0xFF7C3AED), Color(0xFFF3E8FF));

  final String label;
  final Color color;
  final Color backgroundColor;

  const AuthorityComplaintStatus(this.label, this.color, this.backgroundColor);
}

enum AuthorityPriority {
  critical('Critical', Color(0xFFDC2626), Color(0xFFFEE2E2)),
  high('High', Color(0xFFEA580C), Color(0xFFFFEDD5)),
  medium('Medium', Color(0xFFD97706), Color(0xFFFEF3C7)),
  low('Low', Color(0xFF16A34A), Color(0xFFDCFCE7));

  final String label;
  final Color color;
  final Color backgroundColor;

  const AuthorityPriority(this.label, this.color, this.backgroundColor);
}

class SdgInfo {
  final int number;
  final String title;
  final String description;
  final Color color;

  const SdgInfo({
    required this.number,
    required this.title,
    required this.description,
    required this.color,
  });
}

class AuthorityComplaint {
  final String id;
  final int? backendId;
  final String title;
  final String description;
  final String category;
  final String ward;
  final String address;
  final double latitude;
  final double longitude;
  AuthorityComplaintStatus status;
  final AuthorityPriority priority;
  final SdgInfo sdg;
  final List<String> evidenceImages;
  final int upvotes;
  final int commentsCount;
  final DateTime reportedAt;
  final String reportedBy;
  final String reportedByRole; // 'Citizen' or 'Authority'
  final String? citizenProfileImageUrl;

  /// Server-side permission: true only when this authority is tagged on the complaint.
  final bool canUpdateStatus;
  String? officerNotes;
  String? rejectionReason;
  String? redirectedDepartment;
  String? redirectionReason;

  AuthorityComplaint({
    required this.id,
    this.backendId,
    required this.title,
    required this.description,
    required this.category,
    required this.ward,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.status,
    required this.priority,
    required this.sdg,
    required this.evidenceImages,
    required this.upvotes,
    required this.commentsCount,
    required this.reportedAt,
    required this.reportedBy,
    this.reportedByRole = 'Citizen',
    this.citizenProfileImageUrl,
    this.canUpdateStatus = true,
    this.officerNotes,
    this.rejectionReason,
    this.redirectedDepartment,
    this.redirectionReason,
  });

  factory AuthorityComplaint.fromMap(Map<String, dynamic> map) {
    final rawId = map['id'];
    final int? backendId = rawId is int
        ? rawId
        : int.tryParse(rawId?.toString() ?? '');
    final String complaintIdStr =
        'CMP-2026-${backendId ?? (DateTime.now().millisecondsSinceEpoch % 10000)}';

    // Status mapping
    final rawStatus = (map['status'] ?? 'submitted')
        .toString()
        .toLowerCase()
        .trim();
    AuthorityComplaintStatus status;
    switch (rawStatus) {
      case 'assigned':
        status = AuthorityComplaintStatus.assigned;
        break;
      case 'under_review':
      case 'reviewing':
        status = AuthorityComplaintStatus.reviewing;
        break;
      case 'in_progress':
        status = AuthorityComplaintStatus.inProgress;
        break;
      case 'resolved':
      case 'completed':
        status = AuthorityComplaintStatus.completed;
        break;
      case 'rejected':
        status = AuthorityComplaintStatus.rejected;
        break;
      case 'redirected':
        status = AuthorityComplaintStatus.redirected;
        break;
      default:
        // Default to assigned for authority viewing
        status = AuthorityComplaintStatus.assigned;
        break;
    }

    // Priority mapping from impact_level
    final rawImpact = (map['impact_level'] ?? 'Medium')
        .toString()
        .toLowerCase()
        .trim();
    AuthorityPriority priority;
    if (rawImpact.contains('critical')) {
      priority = AuthorityPriority.critical;
    } else if (rawImpact.contains('high')) {
      priority = AuthorityPriority.high;
    } else if (rawImpact.contains('low')) {
      priority = AuthorityPriority.low;
    } else {
      priority = AuthorityPriority.medium;
    }

    // SDG parsing
    final rawSdg = (map['sdg_alignment'] ?? 'SDG 11').toString();
    int sdgNum = 11;
    final match = RegExp(r'\d+').firstMatch(rawSdg);
    if (match != null) {
      sdgNum = int.tryParse(match.group(0)!) ?? 11;
    }
    final sdg = SdgInfo(
      number: sdgNum,
      title: 'SDG $sdgNum',
      description: rawSdg,
      color: sdgNum == 13
          ? const Color(0xFF3F7E44)
          : (sdgNum == 11 ? const Color(0xFFFD9D24) : const Color(0xFF0467B6)),
    );

    // Evidence images
    final List<String> evidence = [];
    final imgUrl = map['image_url']?.toString();
    if (imgUrl != null && imgUrl.trim().isNotEmpty) {
      evidence.add(imgUrl.trim());
    }

    // Ward extraction from location or jurisdiction
    final loc = displayLocation(map, fallback: 'Municipal Zone');
    String ward = 'Ward 14';
    final wardMatch = RegExp(
      r'Ward\s*\d+',
      caseSensitive: false,
    ).firstMatch(loc);
    if (wardMatch != null) {
      ward = wardMatch.group(0)!;
    }

    DateTime reportedAt;
    try {
      reportedAt = map['created_at'] != null
          ? DateTime.parse(map['created_at'].toString()).toLocal()
          : DateTime.now();
    } catch (_) {
      reportedAt = DateTime.now();
    }

    return AuthorityComplaint(
      id: complaintIdStr,
      backendId: backendId,
      title: (map['title'] ?? 'Civic Grievance').toString(),
      description: (map['description'] ?? '').toString(),
      category: (map['category'] ?? 'General').toString(),
      ward: ward,
      address: loc,
      latitude: (map['latitude'] as num?)?.toDouble() ?? 12.9716,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 80.2435,
      status: status,
      priority: priority,
      sdg: sdg,
      evidenceImages: evidence,
      upvotes: map['upvotes_count'] is int
          ? map['upvotes_count']
          : (int.tryParse(map['upvotes_count']?.toString() ?? '0') ?? 0),
      commentsCount: map['comments_count'] is int
          ? map['comments_count']
          : (int.tryParse(map['comments_count']?.toString() ?? '0') ?? 0),
      reportedAt: reportedAt,
      reportedBy: (map['citizen_name'] ?? 'Citizen').toString(),
      reportedByRole: roleLabelFor(map['citizen_role']?.toString()),
      citizenProfileImageUrl: map['profile_image_url']?.toString(),
      canUpdateStatus: map['can_update_status'] == true,
      officerNotes: map['officer_notes']?.toString(),
      rejectionReason: map['rejection_reason']?.toString(),
    );
  }

  /// Maps a backend user role to the label shown beside a complainant's name.
  static String roleLabelFor(String? rawRole) {
    final r = (rawRole ?? '').toLowerCase().trim();
    return (r == 'official' || r == 'admin' || r == 'authority')
        ? 'Authority'
        : 'Citizen';
  }

  int? get numericId {
    if (backendId != null) return backendId;
    final direct = int.tryParse(id.trim());
    if (direct != null) return direct;
    final clean = id.trim();
    if (clean.contains('-')) {
      return int.tryParse(clean.split('-').last);
    }
    return null;
  }
}

class AuthorityCourse {
  final String id;
  final String title;
  final String department;
  final int totalModules;
  final int completedModules;
  final double progress;
  final String duration;
  final String level;
  final String instructor;
  final String? badgeText;
  final double? rating;
  final String? imageAsset;
  final String? buttonActionText;
  final bool isFeatured;

  const AuthorityCourse({
    required this.id,
    required this.title,
    required this.department,
    required this.totalModules,
    required this.completedModules,
    required this.progress,
    required this.duration,
    required this.level,
    required this.instructor,
    this.badgeText,
    this.rating,
    this.imageAsset,
    this.buttonActionText,
    this.isFeatured = false,
  });
}

class SeekLesson {
  final String id;
  final String title;
  final String type; // video | survey
  final String url; // the chapter's page in the official course

  const SeekLesson(this.id, this.title, this.type, this.url);

  String get key => 'seek:$id';

  /// True once the signed-in user has completed this lesson (all its videos watched).
  bool get completed => CourseProgressStore.instance.isLessonDone(key);
}

class SeekModule {
  final int number;
  final String title;
  final String summary;
  final List<SeekLesson> lessons;

  const SeekModule({
    required this.number,
    required this.title,
    required this.summary,
    required this.lessons,
  });

  int get completedLessons => lessons.where((l) => l.completed).length;
  bool get isCompleted => completedLessons == lessons.length;
}

/// The SEEK course (UNESCO MGIEP, hosted on FramerSpace) as shown in the
/// Authority and Citizen academies. Lessons open in the in-app chapter viewer.
/// Keep in step with backend/data/seek_course_chapters.json (Institution portal).
class SeekCourseContent {
  static const String title =
      'Social Emotional Education:\nKnowledge to Practice (SEEK)';
  static const String provider = 'UNESCO MGIEP & MEdAL Academy';
  static const String sourceUrl =
      'https://www.framerspace.com/course/-Mx9gV_of5-self-directed-emotional-learning-for-empathy-and-kindness-short-course?cid=64815e6241de0ce10ee9c717&tabValue=course-introduction';
  static const String courseId = 'seek';
  static String get plainTitle => title.replaceAll('\n', ' ');

  /// UNESCO MGIEP recommends spending at least this long on the course.
  static const String recommendedTime = '25-30 hours';

  // Written in our own words; see the official page for the original course.
  static const String description =
      'SEEK is a self-paced UNESCO MGIEP course that builds human values such as empathy, '
      'mindfulness and compassion as practical skills. It starts with the ideas behind social and '
      'emotional learning, then works through eight skills in two series: looking after yourself, '
      'and relating to others.';

  static const List<String> outcomes = [
    'Calm your body and mind, and notice your thoughts and emotions as they arise',
    'Treat yourself with compassion and handle difficult emotions with balance',
    'See the common humanity in others and practise forgiveness and gratitude',
    'Respond to other people with empathy and compassion',
  ];

  static const String _base =
      'https://www.framerspace.com/course/-Mx9gV_of5-self-directed-emotional-learning-for-empathy-and-kindness-short-course/';

  static const List<SeekModule> modules = [
    SeekModule(
      number: 1,
      title: 'Getting Started',
      summary: 'What the course covers and the ideas it is built on.',
      lessons: [
        SeekLesson(
          'intro',
          'Course Introduction',
          'video',
          '${_base}I8L5mOnqm0?cid=64815e6241de0ce10ee9c717&mid=674989ded1823290086b92ad',
        ),
        SeekLesson(
          'pre-survey',
          'Pre-Course Survey',
          'survey',
          '${_base}AkDX08KcVx?cid=64815e6241de0ce10ee9c717&mid=66cec7e15d4fa59a851df50c',
        ),
        SeekLesson(
          'foundations',
          'Foundational Concepts',
          'video',
          '${_base}OLUO3sDXr6?cid=64815e6241de0ce10ee9c717&mid=66cd636893368bc47c70e45e',
        ),
      ],
    ),
    SeekModule(
      number: 2,
      title: 'Series One: Self Cultivation',
      summary:
          'Skills for your own well-being: calm, awareness and self-compassion.',
      lessons: [
        SeekLesson(
          'skill-1',
          'Skill 1: Calming Body and Mind',
          'video',
          '${_base}bbMTrmGFWc?cid=64815e6241de0ce10ee9c717&mid=648950d2b9486bf12896261f',
        ),
        SeekLesson(
          'skill-2',
          'Skill 2: Ethical Mindfulness',
          'video',
          '${_base}HtqF-2McWt?cid=64815e6241de0ce10ee9c717&mid=648950eab9486bf1289684d7',
        ),
        SeekLesson(
          'skill-3',
          'Skill 3: Emotional Awareness',
          'video',
          '${_base}QNnphU8rt7?cid=64815e6241de0ce10ee9c717&mid=64895103c4378a49c66ab464',
        ),
        SeekLesson(
          'skill-4',
          'Skill 4: Self-Compassion',
          'video',
          '${_base}3snNeTlls2?cid=64815e6241de0ce10ee9c717&mid=6489511ac4378a49c66b038d',
        ),
      ],
    ),
    SeekModule(
      number: 3,
      title: 'Series Two: Relating to Others',
      summary:
          'Skills for better relationships: fairness, forgiveness, empathy and compassion.',
      lessons: [
        SeekLesson(
          'skill-5',
          'Skill 5: Impartiality and Common Humanity',
          'video',
          '${_base}5ABzVY8GIv?cid=64815e6241de0ce10ee9c717&mid=64895141b9486bf1289799e2',
        ),
        SeekLesson(
          'skill-6',
          'Skill 6: Forgiveness and Gratitude',
          'video',
          '${_base}Av9W7ygK1B?cid=64815e6241de0ce10ee9c717&mid=648951585008a15d113e9afe',
        ),
        SeekLesson(
          'skill-7',
          'Skill 7: Empathic Concern',
          'video',
          '${_base}TtQWVd93Qr?cid=64815e6241de0ce10ee9c717&mid=6489516fc4378a49c66bac26',
        ),
        SeekLesson(
          'skill-8',
          'Skill 8: Compassion',
          'video',
          '${_base}SWQ2qG9jx3?cid=64815e6241de0ce10ee9c717&mid=6489518ab9486bf12898b45a',
        ),
      ],
    ),
    SeekModule(
      number: 4,
      title: 'Wrapping Up',
      summary: 'How the skills fit together, and the closing survey.',
      lessons: [
        SeekLesson(
          'conclusion',
          'Course Conclusion',
          'video',
          '${_base}ZTQgR8WPAo?cid=64815e6241de0ce10ee9c717&mid=6489509e3c4401346df44c72',
        ),
        SeekLesson(
          'post-survey',
          'Post-Course Survey',
          'survey',
          '${_base}AFXNRkXftL?cid=64815e6241de0ce10ee9c717&mid=66cec82a93368bc47c7e970a',
        ),
      ],
    ),
  ];

  static List<String> get allLessonKeys => [
    for (final m in modules)
      for (final l in m.lessons) l.key,
  ];

  static int get totalLessons =>
      modules.fold(0, (a, m) => a + m.lessons.length);
  static int get completedLessons =>
      modules.fold(0, (a, m) => a + m.completedLessons);
  static double get progress =>
      totalLessons == 0 ? 0 : completedLessons / totalLessons;
}

class AuthorityCertificate {
  final String id;
  final String title;
  final String issuedBy;
  final String issueDate;
  final String credentialUrl;
  final String grade;
  final String certificateNo;
  final String completionDateText;
  final String badgeType;

  const AuthorityCertificate({
    required this.id,
    required this.title,
    required this.issuedBy,
    required this.issueDate,
    required this.credentialUrl,
    required this.grade,
    this.certificateNo = 'MED-8929-XR4',
    this.completionDateText = 'COMPLETED MAY 2024',
    this.badgeType = 'check',
  });
}

class AuthorityNotificationItem {
  final String id;
  final String title;
  final String body;
  final DateTime timestamp;
  final bool isRead;
  final bool isUrgent;
  final String? relatedComplaintId;
  final String? group;
  final String? actionButtonText;
  final String? iconType;

  const AuthorityNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    this.isRead = false,
    this.isUrgent = false,
    this.relatedComplaintId,
    this.group,
    this.actionButtonText,
    this.iconType,
  });
}

/// The signed-in officer, read from the account the backend returns at login
/// (`/me`). Fields the account does not have are left empty, never invented.
class AuthorityProfileData {
  String legalName;
  String officialEmail;
  String phone;
  String designation;
  String department;
  String jurisdiction;
  bool isVerified;

  /// Entered on the profile screen; kept on this device only (no server field yet).
  List<String> achievements;
  List<String> works;

  AuthorityProfileData({
    required this.legalName,
    required this.officialEmail,
    this.phone = '',
    this.designation = '',
    this.department = '',
    this.jurisdiction = '',
    this.isVerified = false,
    this.achievements = const [],
    this.works = const [],
  });

  factory AuthorityProfileData.fromUser(Map<String, dynamic>? user) {
    String text(String key) => (user?[key] ?? '').toString().trim();
    return AuthorityProfileData(
      legalName: text('full_name'),
      officialEmail: text('email'),
      phone: text('phone'),
      designation: text('designation'),
      department: text('department'),
      jurisdiction: text('jurisdiction'),
      isVerified: user?['is_verified'] == true,
    );
  }
}

class MockAuthorityRepository {
  static AuthorityProfileData? _officer;
  static String? _officerFor;

  /// The signed-in officer. Rebuilt from the account whenever the signed-in
  /// user or their saved details change; achievements and works added on this
  /// device are kept while the same user stays signed in.
  static AuthorityProfileData get currentOfficer {
    final user = ApiService().currentUser;
    final fresh = AuthorityProfileData.fromUser(user);
    final key =
        '${user?['id']}|${fresh.legalName}|${fresh.officialEmail}|${fresh.phone}|'
        '${fresh.designation}|${fresh.department}|${fresh.jurisdiction}|${fresh.isVerified}';
    final previous = _officer;
    if (previous == null || _officerFor != key) {
      final sameUser =
          previous != null && _officerFor?.split('|').first == '${user?['id']}';
      if (sameUser) {
        fresh.achievements = previous.achievements;
        fresh.works = previous.works;
      }
      _officer = fresh;
      _officerFor = key;
    }
    return _officer!;
  }

  /// Sample complaints used by widget tests. Never shown to signed-in officers.
  static final List<AuthorityComplaint> complaints = [
    AuthorityComplaint(
      id: 'CMP-2026-4401',
      backendId: 4401,
      title: 'Critical waste management failure',
      description:
          'Critical waste management failure observed at the canal junction. Local community impact rising due to blockage.',
      category: 'Waste management',
      ward: 'Ward 62',
      address: 'Bharathiyar street',
      latitude: 13.0827,
      longitude: 80.2707,
      status: AuthorityComplaintStatus.inProgress,
      priority: AuthorityPriority.critical,
      sdg: const SdgInfo(
        number: 13,
        title: 'Climate Action',
        description:
            'Take urgent action to combat climate change and its impacts.',
        color: Color(0xFFBE123C),
      ),
      evidenceImages: ['assets/images/sample_waste_canal.jpg'],
      upvotes: 124,
      commentsCount: 12,
      reportedAt: DateTime.parse('2026-10-06 10:30:00'),
      reportedBy: 'James Doe',
      officerNotes: 'Emergency field crew dispatched under Supervisor Mohan.',
    ),
    AuthorityComplaint(
      id: 'CMP-2026-4395',
      backendId: 4395,
      title: 'Critical Road Management',
      description:
          'Critical road management failure observed at the Naidu street junction. Local community impact rising due to lack of observation and poor quality.',
      category: 'Road Safety',
      ward: 'Ward 62',
      address: 'Bharathiyar Street',
      latitude: 13.0841,
      longitude: 80.2719,
      status: AuthorityComplaintStatus.assigned,
      priority: AuthorityPriority.high,
      sdg: const SdgInfo(
        number: 9,
        title: 'Industry, Innovation & Infrastructure',
        description:
            'Make cities and human settlements inclusive, safe, resilient, and sustainable.',
        color: Color(0xFFFD9D24),
      ),
      evidenceImages: ['assets/images/sample_pothole.jpg'],
      upvotes: 35,
      commentsCount: 9,
      reportedAt: DateTime.now().subtract(const Duration(hours: 12)),
      reportedBy: 'Deepa Narayanan',
    ),
    AuthorityComplaint(
      id: 'CMP-2026-4380',
      backendId: 4380,
      title: 'Damaged Street Light',
      description:
          'A vital street light pillar at this intersection has suffered severe physical damage, resulting in physical danger.',
      category: 'Road Safety',
      ward: 'Ward 62',
      address: 'Bharathiyar Street',
      latitude: 13.0872,
      longitude: 80.2654,
      status: AuthorityComplaintStatus.reviewing,
      priority: AuthorityPriority.high,
      sdg: const SdgInfo(
        number: 11,
        title: 'Sustainable Cities & Communities',
        description: 'Safe and well-lit urban environments for citizen safety.',
        color: Color(0xFFFD9D24),
      ),
      evidenceImages: ['assets/images/sample_streetlight.jpg'],
      upvotes: 52,
      commentsCount: 21,
      reportedAt: DateTime.now().subtract(const Duration(days: 1)),
      reportedBy: 'Suresh Kumar',
    ),
    AuthorityComplaint(
      id: 'CMP-2026-4322',
      backendId: 4322,
      title: 'High-mast street light cluster non-functional for 2 weeks',
      description:
          'Five consecutive pole lights along the main canal bank road remain blacked out after dark. Significant security concern for pedestrians and commuters heading to the transit hub.',
      category: 'Electrical & Lighting',
      ward: 'Ward 62',
      address: 'Canal Bank Link Road, Sector 3, Ward 62',
      latitude: 13.0799,
      longitude: 80.2731,
      status: AuthorityComplaintStatus.assigned,
      priority: AuthorityPriority.medium,
      sdg: const SdgInfo(
        number: 11,
        title: 'Sustainable Cities & Communities',
        description: 'Safe and well-lit urban environments for citizen safety.',
        color: Color(0xFFFD9D24),
      ),
      evidenceImages: ['assets/images/dark_street.jpg'],
      upvotes: 19,
      commentsCount: 4,
      reportedAt: DateTime.now().subtract(const Duration(days: 1)),
      reportedBy: 'Arun Mozhi',
    ),
    AuthorityComplaint(
      id: 'CMP-2026-4290',
      backendId: 4290,
      title: 'Stormwater drain blockage and foul water backflow',
      description:
          'Plastic debris and silt buildup choking 100m section of open stormwater canal. Water overflowing onto footpath during morning rains.',
      category: 'Drainage & Stormwater',
      ward: 'Ward 62',
      address: 'Periyar Salai service lane, Ward 62',
      latitude: 13.0811,
      longitude: 80.2688,
      status: AuthorityComplaintStatus.inProgress,
      priority: AuthorityPriority.medium,
      sdg: const SdgInfo(
        number: 6,
        title: 'Clean Water & Sanitation',
        description: 'Ensuring safe urban drainage systems.',
        color: Color(0xFF00AED9),
      ),
      evidenceImages: ['assets/images/drain_block.jpg'],
      upvotes: 27,
      commentsCount: 6,
      reportedAt: DateTime.now().subtract(const Duration(days: 2)),
      reportedBy: 'M. Anand',
      officerNotes: 'De-silting machinery scheduled for 10:00 AM shift.',
    ),
  ];

  static AuthorityCourse get featuredCourse => AuthorityCourse(
    id: 'CRS-SEEK-01',
    title: SeekCourseContent.title,
    department: 'Education & Ethics',
    totalModules: SeekCourseContent.modules.length,
    completedModules: SeekCourseContent.modules
        .where((m) => m.isCompleted)
        .length,
    progress: SeekCourseContent.progress,
    duration: SeekCourseContent.recommendedTime,
    level: 'Intermediate',
    instructor: SeekCourseContent.provider,
    badgeText:
        SeekCourseContent.completedLessons == SeekCourseContent.totalLessons
        ? 'COMPLETED'
        : (SeekCourseContent.completedLessons == 0
              ? 'NOT STARTED'
              : 'IN PROGRESS'),
    buttonActionText: 'Continue Learning',
    isFeatured: true,
  );

  /// Other courses are not available yet; SEEK is the only course in the Academy.
  static const List<AuthorityCourse> courses = [];

  /// Certificates exist only for courses the user has fully completed.
  static List<AuthorityCertificate> get certificates {
    final done = CourseProgressStore.instance.completedAt(
      SeekCourseContent.courseId,
    );
    if (done == null) return const [];
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    final mon = months[done.month - 1];
    final uid = CourseProgressStore.instance.userKey
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .toUpperCase();
    final no = 'MED-SEEK-${uid.isEmpty ? 'USER' : uid}';
    return [
      AuthorityCertificate(
        id: 'CERT-$no',
        title: SeekCourseContent.plainTitle,
        issuedBy: SeekCourseContent.provider,
        issueDate:
            '${done.day} ${mon[0]}${mon.substring(1).toLowerCase()} ${done.year}',
        credentialUrl: SeekCourseContent.sourceUrl,
        grade: 'Completed',
        certificateNo: no,
        completionDateText: 'COMPLETED $mon ${done.year}',
        badgeType: 'check',
      ),
    ];
  }

  /// No notification feed exists for officers yet, so there are none to show.
  static final List<AuthorityNotificationItem> notifications = [];
}
