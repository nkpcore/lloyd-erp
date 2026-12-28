import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class SyllabusTocItem {
  const SyllabusTocItem({required this.title, required this.page});

  final String title;
  final int page; // 1-indexed
}

class SyllabusCourseOutcome {
  const SyllabusCourseOutcome({
    required this.code,
    required this.text,
    this.bloomsLevel = '',
  });

  final String code;
  final String text;
  final String bloomsLevel;
}

class SyllabusUnit {
  const SyllabusUnit({
    required this.unitNumber,
    required this.title,
    this.weightage = '',
    this.topics = const [],
    this.applications = const [],
  });

  final int unitNumber;
  final String title;
  final String weightage;
  final List<String> topics;
  final List<String> applications;
}

class SyllabusCourse {
  const SyllabusCourse({
    required this.id,
    required this.code,
    required this.title,
    this.shortTitle = '',
    this.semesters = const [],
    this.category = '',
    this.type = '',
    this.credits = '',
    this.ncrfHours = '',
    this.objectives = const [],
    this.outcomes = const [],
    this.units = const [],
    this.books = const [],
    this.experiments = const [],
  });

  final String id;
  final String code;
  final String title;
  final String shortTitle;
  final List<String> semesters;
  final String category;
  final String type;
  final String credits;
  final String ncrfHours;
  final List<String> objectives;
  final List<SyllabusCourseOutcome> outcomes;
  final List<SyllabusUnit> units;
  final List<String> books;
  final List<String> experiments;
}

class SyllabusPayload {
  const SyllabusPayload({
    this.academicYear = '',
    this.stream = '',
    this.university = '',
    this.courses = const [],
  });

  final String academicYear;
  final String stream;
  final String university;
  final List<SyllabusCourse> courses;
}

/// Safe asset loader for AKTU CSE 2026-27 syllabus JSON and PDF.
class SyllabusAssetService {
  static const String jsonAssetPath = 'assets/aktu_cse_syllabus_2026_27.json';
  static const String pdfAssetPath = 'assets/aktu_syllabus_2026_27.pdf';

  static const List<SyllabusTocItem> toc = [
    SyllabusTocItem(title: 'Syllabus Index', page: 1),
    SyllabusTocItem(title: 'Quantum Physics and Applications', page: 2),
    SyllabusTocItem(title: 'Applied Chemistry for Smart Systems', page: 4),
    SyllabusTocItem(title: 'Calculus and Linear Algebra', page: 6),
    SyllabusTocItem(title: 'Numerical Methods', page: 8),
    SyllabusTocItem(title: 'Fundamentals of Electrical Engineering', page: 10),
    SyllabusTocItem(title: 'Fundamentals of Electronics Engineering', page: 12),
    SyllabusTocItem(title: 'Programming Languages', page: 14),
    SyllabusTocItem(title: 'Essentials of Data Structure', page: 16),
    SyllabusTocItem(title: 'Introduction to Indian Knowledge System', page: 18),
    SyllabusTocItem(title: 'Professional Communication & Technical Writing', page: 20),
    SyllabusTocItem(title: 'Introduction to AI & Prompt Engineering', page: 24),
    SyllabusTocItem(title: 'Fundamentals of Mechanical Engineering', page: 26),
    SyllabusTocItem(title: 'Innovation & Design Thinking Lab', page: 28),
    SyllabusTocItem(title: 'Environment & Sustainability', page: 32),
  ];

  /// Returns 0-indexed page number matching a course code or title.
  static int getPdfPageForCourse(String code, String title) {
    final hay = '$code $title'.toLowerCase();
    for (final item in toc) {
      if (item.page == 1) continue;
      final needleWords = item.title
          .toLowerCase()
          .split(RegExp(r'[^a-z0-9]+'))
          .where((w) => w.length >= 5)
          .toList();
      if (needleWords.any(hay.contains)) {
        return item.page - 1;
      }
    }
    return 0;
  }

  Future<SyllabusPayload> loadPayload({String? rawJsonOverride}) async {
    final raw = rawJsonOverride ?? await rootBundle.loadString(jsonAssetPath);
    return parsePayloadJson(raw);
  }

  /// Pure null-safe parser (fixes NPE crash on empty/corrupt/partial Gson payloads).
  static SyllabusPayload parsePayloadJson(String raw) {
    if (raw.trim().isEmpty) {
      return const SyllabusPayload();
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return const SyllabusPayload();
    }
    if (decoded is! Map<String, dynamic>) {
      return const SyllabusPayload();
    }

    final coursesRaw = decoded['courses'];
    final courses = <SyllabusCourse>[];
    if (coursesRaw is List) {
      for (final c in coursesRaw.whereType<Map<String, dynamic>>()) {
        courses.add(_parseCourse(c));
      }
    }

    return SyllabusPayload(
      academicYear: _str(decoded['academicYear'] ?? decoded['academic_year']),
      stream: _str(decoded['stream']),
      university: _str(decoded['university']),
      courses: courses,
    );
  }

  /// Atomically extracts the bundled PDF to cache/syllabus/ for external FileProvider viewing.
  Future<File> ensureCachedPdf() async {
    final cacheDir = await getTemporaryDirectory();
    final dir = Directory('${cacheDir.path}/syllabus');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    final target = File('${dir.path}/aktu_syllabus_2026_27.pdf');
    if (target.existsSync() && target.lengthSync() > 0) {
      return target;
    }

    final bytes = await rootBundle.load(pdfAssetPath);
    final part = File('${dir.path}/aktu_syllabus_2026_27.pdf.part');
    await part.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    if (target.existsSync()) await target.delete();
    return part.rename(target.path);
  }

  static SyllabusCourse _parseCourse(Map<String, dynamic> c) {
    final outcomesRaw = c['outcomes'];
    final outcomes = <SyllabusCourseOutcome>[];
    if (outcomesRaw is List) {
      for (final o in outcomesRaw.whereType<Map<String, dynamic>>()) {
        outcomes.add(
          SyllabusCourseOutcome(
            code: _str(o['code']),
            text: _str(o['text']),
            bloomsLevel: _str(o['bloomsLevel'] ?? o['blooms_level']),
          ),
        );
      }
    }

    final unitsRaw = c['units'];
    final units = <SyllabusUnit>[];
    if (unitsRaw is List) {
      for (final u in unitsRaw.whereType<Map<String, dynamic>>()) {
        units.add(
          SyllabusUnit(
            unitNumber: (u['unitNumber'] ?? u['unit_number'] ?? 0) is num
                ? ((u['unitNumber'] ?? u['unit_number']) as num).toInt()
                : int.tryParse(_str(u['unitNumber'] ?? u['unit_number'])) ?? 0,
            title: _str(u['title']),
            weightage: _str(u['weightage']),
            topics: _strList(u['topics']),
            applications: _strList(u['applications']),
          ),
        );
      }
    }

    return SyllabusCourse(
      id: _str(c['id']),
      code: _str(c['code']),
      title: _str(c['title']),
      shortTitle: _str(c['shortTitle'] ?? c['short_title']),
      semesters: _strList(c['semesters']),
      category: _str(c['category']),
      type: _str(c['type']),
      credits: _str(c['credits']),
      ncrfHours: _str(c['ncrfHours'] ?? c['ncrf_hours']),
      objectives: _strList(c['objectives']),
      outcomes: outcomes,
      units: units,
      books: _strList(c['books']),
      experiments: _strList(c['experiments']),
    );
  }

  static String _str(Object? v) => v == null ? '' : v.toString().trim();

  static List<String> _strList(Object? v) {
    if (v is! List) return const [];
    return v.map(_str).where((s) => s.isNotEmpty).toList();
  }
}
