import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import '../../domain/models/attendance_models.dart';
import 'auth_lock_service.dart';
import 'secure_vault_service.dart';

enum ErpErrorKind { network, authExpired, server, parse, security, notFound }

class ErpException implements Exception {
  const ErpException(this.message, {required this.kind, this.statusCode});

  final String message;
  final ErpErrorKind kind;
  final int? statusCode;

  @override
  String toString() => message;
}

class MonthlyAttendanceFetchResult {
  const MonthlyAttendanceFetchResult({
    required this.notModified,
    this.months = const [],
    this.studentId,
    this.studentName,
    this.photoUrl,
    this.etag,
    this.lastModified,
  });

  final bool notModified;
  final List<MonthlySummary> months;
  final int? studentId;
  final String? studentName;
  final String? photoUrl;
  final String? etag;
  final String? lastModified;
}

class AttendanceLogsFetchResult {
  const AttendanceLogsFetchResult({
    required this.records,
    required this.isHistoryComplete,
    this.totalItemsFromServer,
  });

  final List<AttendanceRecord> records;
  final bool isHistoryComplete;
  final int? totalItemsFromServer;
}

class ReceiptPrintPayload {
  const ReceiptPrintPayload({required this.isPdf, this.pdfBytes, this.html});

  final bool isPdf;
  final Uint8List? pdfBytes;
  final String? html;
}

class FeeReceiptItem {
  const FeeReceiptItem({
    required this.paidLogId,
    required this.receiptNo,
    required this.amount,
    required this.date,
    required this.status,
    required this.headName,
    this.academicYear = '',
    this.semester = '',
    this.remarks = '',
  });

  final int paidLogId;
  final String receiptNo;
  final double amount;
  final String date;
  final String status;
  final String headName;
  final String academicYear;
  final String semester;
  final String remarks;
}

class FeeTransactionItem {
  const FeeTransactionItem({
    required this.id,
    required this.orderId,
    required this.amount,
    required this.date,
    required this.status,
    required this.mode,
    this.receiptNo = '',
    this.academicYear = '',
    this.semester = '',
    this.paidLogId = 0,
    this.remarks = '',
  });

  final String id;
  final String orderId;
  final double amount;
  final String date;
  final String status;
  final String mode;
  final String receiptNo;
  final String academicYear;
  final String semester;
  final int paidLogId;
  final String remarks;
}

class LoginResult {
  const LoginResult({
    required this.accessToken,
    required this.refreshToken,
    required this.studentId,
    required this.profile,
  });

  final String accessToken;
  final String refreshToken;
  final int studentId;
  final UserProfileInfo profile;
}

/// Strictly implements the 11 existing live Lloyd ERP endpoints (zero unverified routes).
class ErpApiService {
  ErpApiService({
    required this._vault,
    required this._authLock,
    Dio? dio,
    String baseUrl = defaultBaseUrl,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 25),
                headers: {'Accept': 'application/json'},
                validateStatus: (code) => code != null && code < 600,
              ),
            );

  static const String defaultBaseUrl = 'https://erp.lloydcollege.in/api';
  static const int maxAttendancePages = 100;

  final SecureVaultService _vault;
  final AuthLockService _authLock;
  final Dio _dio;

  // 1. POST /auth/login
  Future<LoginResult> login({
    required String username,
    required String password,
    required String deviceId,
    String appVersion = '2.0.0',
  }) async {
    final resp = await _safePost(
      '/auth/login',
      data: {
        'username': username.trim(),
        'password': password,
        'device_id': deviceId,
        'app_version': appVersion,
        'timezone': 'Asia/Kolkata',
        'browser_name': 'LloydFlutter',
        'browser_version': appVersion,
        'os_name': 'Mobile',
        'device_type': 'mobile',
      },
    );

    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw const ErpException(
        'Invalid admission number or password.',
        kind: ErpErrorKind.authExpired,
        statusCode: 401,
      );
    }
    if (resp.statusCode != 200) {
      throw ErpException(
        _extractMessage(resp.data) ?? 'Sign-in failed (HTTP ${resp.statusCode}).',
        kind: ErpErrorKind.server,
        statusCode: resp.statusCode,
      );
    }

    final map = _asMap(resp.data);
    if (map['status'] == false || map['data'] == null) {
      throw ErpException(
        _extractMessage(map) ?? 'Invalid admission number or password.',
        kind: ErpErrorKind.authExpired,
        statusCode: 401,
      );
    }
    final data = _asMap(map['data']);
    final accessToken = (data['access_token'] as String?)?.trim() ?? '';
    final refreshToken = (data['refresh_token'] as String?)?.trim() ?? '';
    if (accessToken.isEmpty) {
      throw const ErpException('Login response missing access token.', kind: ErpErrorKind.parse);
    }

    // Live ERP /auth/login may return user: null and place name/profile_id/roll_no/photo_url on data directly.
    final user = _asMapOrEmpty(data['user']);
    final studentId = _parseInt(data['profile_id']) ?? _parseInt(user['id']) ?? _parseInt(user['profile_id']) ?? 0;

    await _vault.setAccessToken(accessToken);
    // Clear stale refresh/student fields if omitted so prior-account data cannot persist.
    await _vault.setRefreshToken(refreshToken.isNotEmpty ? refreshToken : null);
    await _vault.setVerifiedStudentId(studentId > 0 ? studentId : 0);
    await _vault.setUsername(username.trim());

    final profile = UserProfileInfo(
      studentId: studentId,
      name: _firstNonEmpty([user['name'], data['name']]),
      admissionNo: _firstNonEmpty([user['admission_no'], user['username'], username.trim()]),
      email: _firstNonEmpty([user['email']]),
      course: _firstNonEmpty([user['class_name'], user['course']]),
      branch: _firstNonEmpty([user['branch']]),
      semester: _firstNonEmpty([user['semester_name'], user['semester']]),
      section: _firstNonEmpty([user['section_name'], user['section']]),
      rollNo: _firstNonEmpty([user['roll_no'], data['roll_no']]),
      phone: _firstNonEmpty([user['phone'], user['mobile']]),
      role: _firstNonEmpty([user['role'], data['role']]),
      photoUrl: resolveErpAssetUrl(
        _firstNonEmpty([
          user['photo_url'],
          user['photo'],
          user['avatar_url'],
          user['profile_image'],
          user['avatar'],
          user['profile_photo'],
          user['student_photo'],
          user['photo_path'],
          user['image'],
          data['photo_url'],
          data['photo'],
          data['avatar_url'],
          data['profile_image'],
          data['avatar'],
          data['profile_photo'],
          data['student_photo'],
          data['photo_path'],
          data['image'],
        ]),
      ),
    );

    return LoginResult(
      accessToken: accessToken,
      refreshToken: refreshToken,
      studentId: studentId,
      profile: profile,
    );
  }

  // 2. POST /auth/refresh (serialized cross-isolate via AuthLockService)
  Future<bool> refreshSession({String? failedAccessToken}) async {
    return _authLock.runExclusive(() async {
      // Another isolate or concurrent request may have already rotated tokens while waiting.
      if (failedAccessToken != null && failedAccessToken.isNotEmpty) {
        final latestAccess = await _vault.getAccessToken();
        if (latestAccess != null && latestAccess.isNotEmpty && latestAccess != failedAccessToken) {
          return true;
        }
      }
      final refreshToken = await _vault.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        return false;
      }

      Response<dynamic> resp;
      try {
        resp = await _dio.post<dynamic>(
          '/auth/refresh',
          data: {'refresh_token': refreshToken},
          options: Options(headers: {'Content-Type': 'application/json'}),
        );
      } on DioException {
        throw const ErpException(
          'Network error while refreshing session.',
          kind: ErpErrorKind.network,
        );
      }

      if (resp.statusCode == 401 || resp.statusCode == 403) {
        await _vault.clearAuthSession();
        return false;
      }
      if (resp.statusCode != 200) {
        throw ErpException(
          'Token refresh unavailable (HTTP ${resp.statusCode}).',
          kind: ErpErrorKind.server,
          statusCode: resp.statusCode,
        );
      }

      // Non-network parse errors MUST NOT wipe refresh tokens.
      final Map<String, dynamic> map;
      try {
        map = _asMap(resp.data);
      } on FormatException {
        throw const ErpException(
          'Malformed refresh response from ERP.',
          kind: ErpErrorKind.parse,
        );
      } on ErpException {
        throw const ErpException(
          'Malformed refresh response from ERP.',
          kind: ErpErrorKind.parse,
        );
      }
      if (map['status'] == false) {
        await _vault.clearAuthSession();
        return false;
      }
      final data = _asMapOrEmpty(map['data']);
      final newAccess = (data['access_token'] as String?)?.trim() ?? '';
      final newRefresh = (data['refresh_token'] as String?)?.trim() ?? '';
      if (newAccess.isEmpty) {
        throw const ErpException(
          'Refresh response missing access token.',
          kind: ErpErrorKind.parse,
        );
      }

      await _vault.setAccessToken(newAccess);
      if (newRefresh.isNotEmpty) {
        await _vault.setRefreshToken(newRefresh);
      }
      return true;
    });
  }

  // 3. GET /student/me/monthly-attendance (ETag / 304 support)
  Future<MonthlyAttendanceFetchResult> fetchMonthlyAttendance({
    String? etag,
    String? lastModified,
    bool isRetry = false,
  }) async {
    final headers = <String, String>{};
    if (etag != null && etag.isNotEmpty) headers['If-None-Match'] = etag;
    if (lastModified != null && lastModified.isNotEmpty) headers['If-Modified-Since'] = lastModified;

    final resp = await _authedGet('/student/me/monthly-attendance', extraHeaders: headers);
    if (resp.statusCode == 401 && !isRetry) {
      final failedToken = await _vault.getAccessToken();
      final refreshed = await refreshSession(failedAccessToken: failedToken);
      if (refreshed) {
        return fetchMonthlyAttendance(etag: etag, lastModified: lastModified, isRetry: true);
      }
      throw const ErpException('Session expired. Please sign in again.', kind: ErpErrorKind.authExpired, statusCode: 401);
    }
    if (resp.statusCode == 304) {
      return MonthlyAttendanceFetchResult(
        notModified: true,
        etag: resp.headers.value('etag') ?? etag,
        lastModified: resp.headers.value('last-modified') ?? lastModified,
      );
    }
    _ensureOk(resp, 'Monthly attendance');

    final data = _asMap(_asMap(resp.data)['data']);
    final monthsRaw = _asList(data['months']);
    final months = monthsRaw.whereType<Map<String, dynamic>>().map((m) {
      final present = _parseInt(m['present']) ?? 0;
      final total = _parseInt(m['total']) ?? 0;
      return MonthlySummary(
        year: _parseInt(m['year']) ?? 0,
        monthNumber: _parseInt(m['month_number']) ?? 0,
        monthLabel: _firstNonEmpty([m['month_label']]),
        present: present,
        total: total,
        percentage: _parseDouble(m['percentage']) ?? (total > 0 ? (present * 100.0) / total : 0.0),
      );
    }).toList();

    return MonthlyAttendanceFetchResult(
      notModified: false,
      months: months,
      studentId: _parseInt(data['student_id']),
      studentName: _firstNonEmpty([data['student_name']]),
      photoUrl: resolveErpAssetUrl(
        _firstNonEmpty([
          data['photo_url'],
          data['photo'],
          data['avatar'],
          data['profile_photo'],
          data['student_photo'],
          data['avatar_url'],
          data['image'],
          data['photo_path'],
        ]),
      ),
      etag: resp.headers.value('etag'),
      lastModified: resp.headers.value('last-modified'),
    );
  }

  // 4. GET /student/me/weekly-attendance
  Future<List<WeeklyPeriod>> fetchWeeklyAttendance({bool isRetry = false}) async {
    final resp = await _authedGet('/student/me/weekly-attendance');
    if (resp.statusCode == 401 && !isRetry) {
      final failedToken = await _vault.getAccessToken();
      if (await refreshSession(failedAccessToken: failedToken)) return fetchWeeklyAttendance(isRetry: true);
      throw const ErpException('Session expired. Please sign in again.', kind: ErpErrorKind.authExpired, statusCode: 401);
    }
    _ensureOk(resp, 'Weekly schedule');

    final data = _asMap(_asMap(resp.data)['data']);
    final days = _asList(data['days']);
    final out = <WeeklyPeriod>[];
    for (final dayObj in days.whereType<Map<String, dynamic>>()) {
      final date = _firstNonEmpty([dayObj['date']]);
      final dayName = _firstNonEmpty([dayObj['day']]);
      for (final p in _asList(dayObj['periods']).whereType<Map<String, dynamic>>()) {
        out.add(
          WeeklyPeriod(
            routineId: _parseInt(p['routine_id']) ?? 0,
            subjectId: _parseInt(p['subject_id']),
            subjectName: _firstNonEmpty([p['subject_name'], p['subject']]),
            startTime: _firstNonEmpty([p['start_time']]),
            endTime: _firstNonEmpty([p['end_time']]),
            roomNo: _firstNonEmpty([p['room_no']]),
            status: _firstNonEmpty([p['status']]),
            teacherName: _firstNonEmpty([p['teacher_name'], p['faculty_name']]),
            date: _firstNonEmpty([p['date'], date]),
            day: _firstNonEmpty([p['day'], dayName]),
            teacherId: _parseInt(p['teacher_id']),
            teacherPhotoUrl: resolveErpAssetUrl(
              _firstNonEmpty([
                p['teacher_photo'],
                p['teacher_photo_url'],
                p['faculty_photo'],
                p['photo_url'],
                p['photo'],
                p['avatar_url'],
                p['avatar'],
              ]),
            ),
          ),
        );
      }
    }
    return out;
  }

  // 5. GET /attendance/student (parallel batch pagination after page 1, strict BOLA, explicit errors)
  Future<AttendanceLogsFetchResult> fetchStudentAttendanceLogs({
    required int studentId,
    bool isRetry = false,
  }) async {
    if (studentId <= 0) {
      throw const ErpException('Verified student identity unavailable.', kind: ErpErrorKind.security);
    }

    final firstPage = await _fetchAttendancePage(
      studentId: studentId,
      page: 1,
      isRetry: isRetry,
    );
    final collected = <AttendanceRecord>[...firstPage.records];
    var totalItems = firstPage.totalItems;
    final totalPages = (firstPage.serverTotalPages ?? 1).clamp(1, 10000);
    final lastPageToFetch = totalPages < maxAttendancePages ? totalPages : maxAttendancePages;
    final sawMissingMetaFullPage = firstPage.serverTotalPages == null && firstPage.rawCount >= 100;

    // Fetch pages 2..N in parallel batches of 4 for 3-4x faster first sync without overwhelming ERP.
    const batchSize = 4;
    for (var start = 2; start <= lastPageToFetch; start += batchSize) {
      final end = (start + batchSize - 1) < lastPageToFetch ? (start + batchSize - 1) : lastPageToFetch;
      final batch = await Future.wait([
        for (var p = start; p <= end; p++)
          _fetchAttendancePage(studentId: studentId, page: p, isRetry: isRetry),
      ]);
      for (final res in batch) {
        collected.addAll(res.records);
        totalItems = res.totalItems ?? totalItems;
      }
    }

    final isComplete = lastPageToFetch >= totalPages && !sawMissingMetaFullPage;
    return AttendanceLogsFetchResult(
      records: collected,
      isHistoryComplete: isComplete,
      totalItemsFromServer: totalItems,
    );
  }

  Future<({List<AttendanceRecord> records, int? serverTotalPages, int? totalItems, int rawCount})>
      _fetchAttendancePage({
    required int studentId,
    required int page,
    bool isRetry = false,
  }) async {
    final resp = await _authedGet(
      '/attendance/student',
      queryParameters: {
        'student_id': studentId,
        'page': page,
        'page_size': 100,
        'sort': 'desc',
      },
    );

    if (resp.statusCode == 401 && !isRetry) {
      final failedToken = await _vault.getAccessToken();
      if (await refreshSession(failedAccessToken: failedToken)) {
        return _fetchAttendancePage(studentId: studentId, page: page, isRetry: true);
      }
      throw const ErpException(
        'Session expired. Please sign in again.',
        kind: ErpErrorKind.authExpired,
        statusCode: 401,
      );
    }
    _ensureOk(resp, 'Attendance logs (page $page)');

    final body = _asMap(resp.data);
    final meta = _asMapOrEmpty(body['meta']);
    final serverTotalPages = _parseInt(meta['total_pages']);
    final totalItems = _parseInt(meta['total_items']);
    final pageRows = _asList(body['data']);
    final records = <AttendanceRecord>[];

    for (final raw in pageRows.whereType<Map<String, dynamic>>()) {
      final rowStudentId = _parseInt(raw['student_id']);
      // Client-side BOLA protection: reject records belonging to any other student.
      if (rowStudentId != null && rowStudentId > 0 && rowStudentId != studentId) {
        throw const ErpException(
          'Security check failed: unexpected student identity in attendance log.',
          kind: ErpErrorKind.security,
        );
      }
      final lectureNo = _firstNonEmpty([raw['class_lecture']]);
      final createdAt = _firstNonEmpty([raw['created_at']]);
      final rollNo = _firstNonEmpty([raw['roll_no']]);
      records.add(
        AttendanceRecord(
          id: _parseInt(raw['id']) ?? 0,
          subjectId: _parseInt(raw['subject_id']),
          subjectName: _firstNonEmpty([raw['subject_name'], raw['subject']]),
          facultyName: _firstNonEmpty([raw['created_by_name'], raw['teacher_name'], raw['faculty_name']]),
          lectureNo: lectureNo.isEmpty ? null : lectureNo,
          status: _firstNonEmpty([raw['status']]),
          attendanceDate: _firstNonEmpty([raw['attendance_date']]),
          createdAt: createdAt.isEmpty ? null : createdAt,
          rollNo: rollNo.isEmpty ? null : rollNo,
        ),
      );
    }

    return (
      records: records,
      serverTotalPages: (serverTotalPages != null && serverTotalPages >= 1) ? serverTotalPages : null,
      totalItems: totalItems,
      rawCount: pageRows.length,
    );
  }

  // 6 & 7. GET /profile/me with fallback to GET /dashboard
  Future<UserProfileInfo> fetchProfile({bool isRetry = false}) async {
    final resp = await _authedGet('/profile/me');
    if (resp.statusCode == 401 && !isRetry) {
      final failedToken = await _vault.getAccessToken();
      if (await refreshSession(failedAccessToken: failedToken)) return fetchProfile(isRetry: true);
      throw const ErpException('Session expired. Please sign in again.', kind: ErpErrorKind.authExpired, statusCode: 401);
    }

    if (resp.statusCode == 200) {
      try {
        final root = _asMap(resp.data);
        final data = _asMap(root['data']);
        final profile = _asMap(data['profile'] is Map ? data['profile'] : data);
        final academic = _asMapOrEmpty(data['academic']);
        final parsed = UserProfileInfo(
          studentId: _parseInt(profile['student_id']) ??
              _parseInt(profile['id']) ??
              _parseInt(academic['student_id']) ??
              await _vault.getVerifiedStudentId(),
          name: _firstNonEmpty([profile['name'], profile['student_name']]),
          admissionNo: _firstNonEmpty([academic['admission_no'], profile['admission_no'], profile['username']]),
          registrationNo: _firstNonEmpty([academic['registration_no'], profile['registration_no']]),
          email: _firstNonEmpty([profile['email']]),
          course: _firstNonEmpty([academic['class_name'], academic['course'], profile['class_name'], profile['course']]),
          branch: _firstNonEmpty([academic['branch'], academic['department'], profile['branch']]),
          semester: _firstNonEmpty([academic['semester_name'], academic['semester'], profile['semester_name'], profile['semester']]),
          section: _firstNonEmpty([academic['section_name'], academic['section'], profile['section_name'], profile['section']]),
          rollNo: _firstNonEmpty([academic['roll_no'], profile['roll_no']]),
          phone: _firstNonEmpty([profile['phone'], profile['mobile']]),
          gender: _firstNonEmpty([profile['gender']]),
          bloodGroup: _firstNonEmpty([profile['blood_group']]),
          dob: _firstNonEmpty([profile['dob'], profile['date_of_birth']]),
          role: _firstNonEmpty([data['role'], profile['role']]),
          classId: _parseInt(academic['class_id']),
          sectionId: _parseInt(academic['section_id']),
          photoUrl: resolveErpAssetUrl(
            _firstNonEmpty([
              profile['photo_url'],
              profile['photo'],
              profile['avatar_url'],
              profile['profile_image'],
              profile['avatar'],
              profile['profile_photo'],
              profile['student_photo'],
              profile['photo_path'],
              profile['image'],
              data['photo_url'],
              data['photo'],
            ]),
          ),
        );
        if (parsed.name.isNotEmpty || parsed.admissionNo.isNotEmpty) return parsed;
      } on FormatException {
        // Fall through to /dashboard.
      } on ErpException {
        // Fall through to /dashboard.
      }
    }
    return fetchDashboardProfile();
  }

  Future<UserProfileInfo> fetchDashboardProfile({bool isRetry = false}) async {
    final resp = await _authedGet('/dashboard');
    if (resp.statusCode == 401 && !isRetry) {
      final failedToken = await _vault.getAccessToken();
      if (await refreshSession(failedAccessToken: failedToken)) return fetchDashboardProfile(isRetry: true);
      throw const ErpException('Session expired. Please sign in again.', kind: ErpErrorKind.authExpired, statusCode: 401);
    }
    _ensureOk(resp, 'Dashboard profile');
    final data = _asMapOrEmpty(_asMap(resp.data)['data']);
    final dash = _asMapOrEmpty(data['dashboard']);
    final profile = _asMapOrEmpty(dash['profile']);
    return UserProfileInfo(
      studentId: _parseInt(profile['student_id']) ?? _parseInt(profile['id']) ?? await _vault.getVerifiedStudentId(),
      name: _firstNonEmpty([profile['name'], profile['student_name']]),
      admissionNo: _firstNonEmpty([profile['admission_no'], profile['username']]),
      registrationNo: _firstNonEmpty([profile['registration_no']]),
      email: _firstNonEmpty([profile['email']]),
      course: _firstNonEmpty([profile['class_name'], profile['course']]),
      branch: _firstNonEmpty([profile['branch']]),
      semester: _firstNonEmpty([profile['semester_name'], profile['semester']]),
      section: _firstNonEmpty([profile['section_name'], profile['section']]),
      rollNo: _firstNonEmpty([profile['roll_no']]),
      phone: _firstNonEmpty([profile['phone'], profile['mobile']]),
      gender: _firstNonEmpty([profile['gender']]),
      bloodGroup: _firstNonEmpty([profile['blood_group']]),
      dob: _firstNonEmpty([profile['dob']]),
      role: _firstNonEmpty([profile['role']]),
      photoUrl: resolveErpAssetUrl(
        _firstNonEmpty([
          profile['photo_url'],
          profile['photo'],
          profile['avatar_url'],
          profile['profile_image'],
          profile['avatar'],
          profile['profile_photo'],
          profile['student_photo'],
          profile['photo_path'],
          profile['image'],
        ]),
      ),
    );
  }

  // 8. GET /academic/internet-resources — EXACT studentId/admissionNo match ONLY (fixes leak!)
  Future<InternetCredentials?> fetchInternetCredentials({
    required int verifiedStudentId,
    required String admissionNo,
    bool isRetry = false,
  }) async {
    final search = admissionNo.trim();
    if (verifiedStudentId <= 0 && search.isEmpty) return null;

    final resp = await _authedGet(
      '/academic/internet-resources',
      queryParameters: {'page_size': 20, 'search': search},
    );
    if (resp.statusCode == 401 && !isRetry) {
      final failedToken = await _vault.getAccessToken();
      if (await refreshSession(failedAccessToken: failedToken)) {
        return fetchInternetCredentials(
          verifiedStudentId: verifiedStudentId,
          admissionNo: admissionNo,
          isRetry: true,
        );
      }
      throw const ErpException('Session expired. Please sign in again.', kind: ErpErrorKind.authExpired, statusCode: 401);
    }
    _ensureOk(resp, 'Campus Wi-Fi credentials');

    final items = _asList(_asMap(resp.data)['data']).whereType<Map<String, dynamic>>();
    for (final item in items) {
      final rowStudentId = _parseInt(item['student_id']);
      final rowUserId = _firstNonEmpty([item['user_id'], item['admission_no']]).trim();
      final exactIdMatch = verifiedStudentId > 0 && rowStudentId != null && rowStudentId == verifiedStudentId;
      final exactAdmissionMatch =
          search.isNotEmpty && rowUserId.isNotEmpty && rowUserId.toLowerCase() == search.toLowerCase();

      // Reject any record that belongs to another student OR has ambiguous null identity.
      if (rowStudentId != null && verifiedStudentId > 0 && rowStudentId != verifiedStudentId) {
        continue;
      }
      if (!exactIdMatch && !exactAdmissionMatch) {
        continue;
      }

      final username = _firstNonEmpty([item['username'], item['wifi_username'], item['user_id']]);
      final password = _firstNonEmpty([item['password'], item['wifi_password']]);
      if (username.isNotEmpty && password.isNotEmpty) {
        return InternetCredentials(
          username: username,
          password: password,
          studentId: rowStudentId,
          admissionNo: rowUserId.isEmpty ? null : rowUserId,
        );
      }
    }
    return null;
  }

  // 9. GET /account/payments/self/transactions (all live ERP alternates from legacy Models.kt)
  Future<List<FeeTransactionItem>> fetchFeeTransactions({bool isRetry = false}) async {
    final resp = await _authedGet(
      '/account/payments/self/transactions',
      queryParameters: {'page': 1, 'size': 50},
    );
    if (resp.statusCode == 401 && !isRetry) {
      final failedToken = await _vault.getAccessToken();
      if (await refreshSession(failedAccessToken: failedToken)) return fetchFeeTransactions(isRetry: true);
      throw const ErpException('Session expired. Please sign in again.', kind: ErpErrorKind.authExpired, statusCode: 401);
    }
    _ensureOk(resp, 'Payment transactions');

    final data = _asMap(resp.data)['data'];
    final list = data is Map
        ? _asList(data['items'] ?? data['transactions'] ?? data['rows'])
        : _asList(data);
    return list.whereType<Map<Object?, Object?>>().map((rawItem) {
      final item = rawItem.map((k, v) => MapEntry(k.toString(), v));
      final rawDate = _firstNonEmpty([
        item['date'],
        item['payment_date'],
        item['paid_at'],
        item['created_at'],
        item['trans_date'],
        item['tx_date'],
        item['txn_date'],
      ]);
      return FeeTransactionItem(
        id: _firstNonEmpty([item['id']]),
        orderId: _firstNonEmpty([
          item['transaction_id'],
          item['tx_id'],
          item['txn_id'],
          item['reference_no'],
          item['gateway_id'],
          item['order_id'],
        ]),
        receiptNo: _firstNonEmpty([
          item['receipt_no'],
          item['receipt_number'],
          item['receiptNo'],
          item['challan_no'],
          item['invoice_no'],
        ]),
        amount: _parseFeeAmount(item),
        date: formatToIndianDate(rawDate),
        status: _firstNonEmpty([item['status'], item['payment_status'], item['trans_status']]),
        mode: _firstNonEmpty([item['mode'], item['payment_mode'], item['payment_method'], item['mode_of_payment'], item['gateway']]),
        academicYear: _firstNonEmpty([item['academic_year'], item['session'], item['academicYear']]),
        semester: _firstNonEmpty([item['semester'], item['semester_name'], item['sem']]),
        paidLogId: _parseInt(
              item['paid_log_id'] ??
                  item['paidLogId'] ??
                  item['log_id'] ??
                  item['payment_log_id'] ??
                  item['gateway_log_id'],
            ) ??
            0,
        remarks: _firstNonEmpty([item['remarks'], item['description'], item['remark'], item['notes']]),
      );
    }).toList();
  }

  // 10. GET /account/payments/self/fee-receipts (all live ERP alternates from legacy Models.kt)
  Future<List<FeeReceiptItem>> fetchFeeReceipts({bool isRetry = false}) async {
    final resp = await _authedGet(
      '/account/payments/self/fee-receipts',
      queryParameters: {'page': 1, 'size': 50, 'slip_status': 'YES'},
    );
    if (resp.statusCode == 401 && !isRetry) {
      final failedToken = await _vault.getAccessToken();
      if (await refreshSession(failedAccessToken: failedToken)) return fetchFeeReceipts(isRetry: true);
      throw const ErpException('Session expired. Please sign in again.', kind: ErpErrorKind.authExpired, statusCode: 401);
    }
    _ensureOk(resp, 'Fee receipts');

    final data = _asMap(resp.data)['data'];
    final list = data is Map
        ? _asList(data['items'] ?? data['receipts'] ?? data['rows'])
        : _asList(data);
    return list.whereType<Map<Object?, Object?>>().map((rawItem) {
      final item = rawItem.map((k, v) => MapEntry(k.toString(), v));
      final rawDate = _firstNonEmpty([
        item['receipt_date'],
        item['date'],
        item['created_at'],
        item['issue_date'],
        item['payment_date'],
        item['paid_date'],
        item['trans_date'],
        item['tx_date'],
        item['txn_date'],
      ]);
      return FeeReceiptItem(
        paidLogId: _parseInt(
              item['paid_log_id'] ??
                  item['paidLogId'] ??
                  item['log_id'] ??
                  item['payment_log_id'] ??
                  item['gateway_log_id'] ??
                  item['payment_id'] ??
                  item['id'],
            ) ??
            0,
        receiptNo: _firstNonEmpty([
          item['receipt_no'],
          item['receipt_number'],
          item['receiptNo'],
          item['challan_no'],
          item['invoice_no'],
          item['reference_no'],
        ]),
        amount: _parseFeeAmount(item),
        date: formatToIndianDate(rawDate),
        status: _firstNonEmpty([item['slip_status'], item['status'], item['is_slip_generated']]),
        headName: _firstNonEmpty([
          item['fee_head'],
          item['fee_type'],
          item['head_name'],
          item['category'],
          item['description'],
          item['title'],
        ]),
        academicYear: _firstNonEmpty([item['academic_year'], item['session'], item['academicYear']]),
        semester: _firstNonEmpty([item['semester'], item['semester_name'], item['sem']]),
        remarks: _firstNonEmpty([item['remarks'], item['remark'], item['notes']]),
      );
    }).toList();
  }

  // 11. GET /account/receipts/paid-log/{paidLogId}/print
  Future<ReceiptPrintPayload> fetchReceiptPrint(int paidLogId, {bool isRetry = false}) async {
    final token = await _vault.getAccessToken();
    Response<List<int>> resp;
    try {
      resp = await _dio.get<List<int>>(
        '/account/receipts/paid-log/$paidLogId/print',
        options: Options(
          responseType: ResponseType.bytes,
          headers: {
            if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
            'Accept': 'application/pdf,text/html,application/xhtml+xml,application/json',
          },
        ),
      );
    } on DioException {
      throw const ErpException('Network error while loading receipt.', kind: ErpErrorKind.network);
    }

    if (resp.statusCode == 401 && !isRetry) {
      if (await refreshSession()) return fetchReceiptPrint(paidLogId, isRetry: true);
      throw const ErpException('Session expired. Please sign in again.', kind: ErpErrorKind.authExpired, statusCode: 401);
    }
    if (resp.statusCode == 404) {
      throw const ErpException('Receipt print copy not available.', kind: ErpErrorKind.notFound, statusCode: 404);
    }
    if (resp.statusCode != 200 || resp.data == null || resp.data!.isEmpty) {
      throw ErpException('Unable to load receipt (HTTP ${resp.statusCode}).', kind: ErpErrorKind.server, statusCode: resp.statusCode);
    }

    final bytes = Uint8List.fromList(resp.data!);
    final contentType = (resp.headers.value('content-type') ?? '').toLowerCase();
    final isPdfHeader = bytes.length >= 5 &&
        bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46 && // F
        bytes[4] == 0x2D; // -

    if (isPdfHeader || contentType.contains('application/pdf')) {
      return ReceiptPrintPayload(isPdf: true, pdfBytes: bytes);
    }

    final text = utf8.decode(bytes, allowMalformed: true).trim();
    if (text.startsWith('{')) {
      final Map<String, dynamic> json;
      try {
        json = _asMap(text);
      } on FormatException {
        throw const ErpException('Malformed receipt response from ERP.', kind: ErpErrorKind.parse);
      }
      final nested = json['data'];
      if (nested is Map<String, dynamic>) {
        final html = _firstNonEmpty([nested['html'], nested['content']]);
        if (html.isNotEmpty) return ReceiptPrintPayload(isPdf: false, html: html);
      }
      final topHtml = _firstNonEmpty([json['html'], json['content']]);
      if (topHtml.isNotEmpty) return ReceiptPrintPayload(isPdf: false, html: topHtml);
      throw ErpException(_extractMessage(json) ?? 'Receipt content was empty.', kind: ErpErrorKind.parse);
    }

    if (text.isEmpty) {
      throw const ErpException('Receipt content was empty.', kind: ErpErrorKind.parse);
    }
    return ReceiptPrintPayload(isPdf: false, html: text);
  }

  Future<Response<dynamic>> _authedGet(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? extraHeaders,
  }) async {
    var token = await _vault.getAccessToken();
    if (token == null || token.isEmpty) {
      final refreshed = await refreshSession();
      if (!refreshed) {
        throw const ErpException('Please sign in to continue.', kind: ErpErrorKind.authExpired, statusCode: 401);
      }
      token = await _vault.getAccessToken();
    }
    try {
      return await _dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
        options: Options(
          headers: {
            if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
            ...?extraHeaders,
          },
        ),
      );
    } on DioException {
      throw const ErpException('Network unavailable. Check your connection.', kind: ErpErrorKind.network);
    }
  }

  Future<Response<dynamic>> _safePost(String path, {required Map<String, dynamic> data}) async {
    try {
      return await _dio.post<dynamic>(
        path,
        data: data,
        options: Options(headers: {'Content-Type': 'application/json'}),
      );
    } on DioException {
      throw const ErpException('Network unavailable. Check your connection.', kind: ErpErrorKind.network);
    }
  }

  void _ensureOk(Response<dynamic> resp, String label) {
    if (resp.statusCode == 200) return;
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw ErpException('$label unauthorized.', kind: ErpErrorKind.authExpired, statusCode: resp.statusCode);
    }
    if (resp.statusCode == 404) {
      throw ErpException('$label not found.', kind: ErpErrorKind.notFound, statusCode: 404);
    }
    throw ErpException(
      _extractMessage(resp.data) ?? '$label failed (HTTP ${resp.statusCode}).',
      kind: ErpErrorKind.server,
      statusCode: resp.statusCode,
    );
  }

  Map<String, dynamic> _asMapOrEmpty(Object? raw) {
    if (raw == null) return const {};
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry(k.toString(), v));
    return const {};
  }

  Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry(k.toString(), v));
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
      } on FormatException {
        throw const ErpException('Malformed JSON response from ERP.', kind: ErpErrorKind.parse);
      }
    }
    throw const ErpException('Expected JSON object from ERP.', kind: ErpErrorKind.parse);
  }

  List<dynamic> _asList(Object? raw) => raw is List<dynamic> ? raw : const [];

  String? _extractMessage(Object? raw) {
    try {
      final map = _asMap(raw);
      final msg = map['message'] ?? map['error'];
      return msg is String && msg.trim().isNotEmpty ? msg.trim() : null;
    } on FormatException {
      return null;
    } on ErpException {
      return null;
    }
  }

  int? _parseInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  Future<String?> getAccessToken() => _vault.getAccessToken();

  static const List<String> _feeAmountKeys = [
    'amount',
    'paid_amount',
    'total_amount',
    'tx_amount',
    'txn_amount',
    'transaction_amount',
    'net_amount',
    'fee_amount',
    'received_amount',
    'deposit_amount',
    'settled_amount',
    'receipt_amount',
    'total',
    'fees',
    'fee',
    'amount_paid',
    'payable_amount',
  ];

  double _parseFeeAmount(Map<String, dynamic> item) {
    for (final key in _feeAmountKeys) {
      final parsed = _parseDouble(item[key]);
      if (parsed != null && parsed != 0.0) return parsed;
    }
    return 0.0;
  }

  /// Resolves relative ERP asset/photo paths safely against https://erp.lloydcollege.in.
  /// Handles OpenAPI `/api` server prefix for `/assets/...` media routes cleanly.
  static String resolveErpAssetUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('//') || trimmed.contains('\\')) return '';
    if (trimmed.startsWith('/assets/')) {
      return 'https://erp.lloydcollege.in/api$trimmed';
    }
    if (trimmed.startsWith('assets/')) {
      return 'https://erp.lloydcollege.in/api/$trimmed';
    }
    if (trimmed.startsWith('/')) {
      return 'https://erp.lloydcollege.in$trimmed';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return '';
    if (uri.hasScheme) {
      return uri.scheme.toLowerCase() == 'https' && uri.userInfo.isEmpty ? trimmed : '';
    }
    return 'https://erp.lloydcollege.in/$trimmed';
  }

  /// Converts UTC ISO timestamps (e.g. 2026-10-21T13:04:13.053990) into readable IST.
  static String formatToIndianDate(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    // Date-only (YYYY-MM-DD)
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) {
      final dt = DateTime.tryParse(trimmed);
      if (dt != null) return DateFormat('dd MMM yyyy').format(dt);
    }
    // ERP ISO timestamps without timezone suffix are UTC.
    final hasTz = RegExp(r'(Z|[+-]\d{2}:\d{2})$', caseSensitive: false).hasMatch(trimmed);
    final normalized = trimmed.contains('T') && !hasTz ? '${trimmed}Z' : trimmed;
    final parsed = DateTime.tryParse(normalized);
    if (parsed == null) return trimmed;
    final ist = parsed.toUtc().add(const Duration(hours: 5, minutes: 30));
    return DateFormat('dd MMM yyyy · hh:mm a').format(ist);
  }

  double? _parseDouble(Object? raw) {
    if (raw is double) return raw;
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim().replaceAll(',', ''));
    return null;
  }

  String _firstNonEmpty(List<Object?> candidates) {
    for (final c in candidates) {
      if (c is String && c.trim().isNotEmpty) return c.trim();
      if (c is num) return c.toString();
    }
    return '';
  }
}
