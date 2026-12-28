import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lloyd_attendance/data/services/auth_lock_service.dart';
import 'package:lloyd_attendance/data/services/erp_api_service.dart';
import 'package:lloyd_attendance/data/services/secure_vault_service.dart';
import 'package:mocktail/mocktail.dart';

class _MockVault extends Mock implements SecureVaultService {}

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockVault vault;
  late _MockDio dio;
  late ErpApiService api;

  setUp(() {
    vault = _MockVault();
    dio = _MockDio();
    api = ErpApiService(
      vault: vault,
      authLock: AuthLockService(),
      dio: dio,
    );
    when(() => vault.getAccessToken()).thenAnswer((_) async => 'tok');
    when(() => vault.getRefreshToken()).thenAnswer((_) async => 'rtok');
    when(() => vault.setAccessToken(any())).thenAnswer((_) async {});
    when(() => vault.setRefreshToken(any())).thenAnswer((_) async {});
    when(() => vault.clearAuthSession()).thenAnswer((_) async {});
  });

  test('fetchInternetCredentials rejects ambiguous null student_id records', () async {
    when(
      () => dio.get<dynamic>(
        '/academic/internet-resources',
        queryParameters: any(named: 'queryParameters'),
        options: any(named: 'options'),
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/academic/internet-resources'),
        statusCode: 200,
        data: {
          'data': [
            {
              'student_id': null,
              'user_id': 'OTHER_STUDENT',
              'username': 'wrong',
              'password': 'wrong',
            },
            {
              'student_id': 99999,
              'user_id': 'ADM001',
              'username': 'also_wrong',
              'password': 'wrong',
            },
          ],
        },
      ),
    );

    final creds = await api.fetchInternetCredentials(
      verifiedStudentId: 500,
      admissionNo: 'ADM001',
    );
    expect(creds, isNull);
  });

  test('fetchStudentAttendanceLogs rejects mismatched student_id (BOLA guard)', () async {
    when(
      () => dio.get<dynamic>(
        '/attendance/student',
        queryParameters: any(named: 'queryParameters'),
        options: any(named: 'options'),
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/attendance/student'),
        statusCode: 200,
        data: {
          'data': [
            {
              'id': 1,
              'student_id': 777,
              'subject_name': 'Physics',
              'status': 'Present',
              'attendance_date': '2026-12-26',
            },
          ],
          'meta': {'total_pages': 1, 'total_items': 1},
        },
      ),
    );

    expect(
      () => api.fetchStudentAttendanceLogs(studentId: 500),
      throwsA(isA<ErpException>().having((e) => e.kind, 'kind', ErpErrorKind.security)),
    );
  });

  test('refreshSession does NOT clear auth tokens on malformed JSON parse error', () async {
    when(
      () => dio.post<dynamic>(
        '/auth/refresh',
        data: any(named: 'data'),
        options: any(named: 'options'),
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/auth/refresh'),
        statusCode: 200,
        data: '<html>gateway error</html>',
      ),
    );

    await expectLater(
      api.refreshSession(),
      throwsA(isA<ErpException>().having((e) => e.kind, 'kind', ErpErrorKind.parse)),
    );
    verifyNever(() => vault.clearAuthSession());
  });

  test('login succeeds when data.user is null/omitted and reads top-level profile fields', () async {
    when(() => vault.setVerifiedStudentId(any())).thenAnswer((_) async {});
    when(() => vault.setUsername(any())).thenAnswer((_) async {});
    when(
      () => dio.post<dynamic>(
        '/auth/login',
        data: any(named: 'data'),
        options: any(named: 'options'),
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/auth/login'),
        statusCode: 200,
        data: {
          'status': true,
          'message': 'Login successful',
          'data': {
            'access_token': 'acc-1',
            'refresh_token': 'ref-1',
            'profile_id': 4242,
            'name': 'Sample Student',
            'roll_no': '17',
            'photo_url': 'https://erp.lloydcollege.in/photo.png',
            'user': null,
          },
        },
      ),
    );

    final result = await api.login(
      username: 'ADM001',
      password: 'secret',
      deviceId: 'dev-1',
    );
    expect(result.studentId, equals(4242));
    expect(result.profile.name, equals('Sample Student'));
    expect(result.profile.rollNo, equals('17'));
    expect(result.profile.photoUrl, equals('https://erp.lloydcollege.in/photo.png'));
  });

  test('login surfaces server message when HTTP 200 returns status=false and data=null', () async {
    when(
      () => dio.post<dynamic>(
        '/auth/login',
        data: any(named: 'data'),
        options: any(named: 'options'),
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/auth/login'),
        statusCode: 200,
        data: {
          'status': false,
          'message': 'Invalid credentials',
          'data': null,
        },
      ),
    );

    await expectLater(
      api.login(username: 'ADM001', password: 'bad', deviceId: 'dev-1'),
      throwsA(
        isA<ErpException>()
            .having((e) => e.kind, 'kind', ErpErrorKind.authExpired)
            .having((e) => e.message, 'message', 'Invalid credentials'),
      ),
    );
  });

  test('fetchStudentAttendanceLogs succeeds when meta is omitted', () async {
    when(
      () => dio.get<dynamic>(
        '/attendance/student',
        queryParameters: any(named: 'queryParameters'),
        options: any(named: 'options'),
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/attendance/student'),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 1,
              'student_id': 500,
              'subject_name': 'Math',
              'status': 'Present',
              'attendance_date': '2026-12-26',
            },
          ],
          'meta': null,
        },
      ),
    );

    final res = await api.fetchStudentAttendanceLogs(studentId: 500);
    expect(res.records.length, equals(1));
  });

  test('fetchFeeReceipts parses tx_amount/net_amount alternates and formats UTC ISO to IST', () async {
    when(
      () => dio.get<dynamic>(
        '/account/payments/self/fee-receipts',
        queryParameters: any(named: 'queryParameters'),
        options: any(named: 'options'),
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/account/payments/self/fee-receipts'),
        statusCode: 200,
        data: {
          'data': [
            {
              'id': 270565,
              'receipt_number': 'REC-270565',
              'created_at': '2026-10-21T13:04:13.053990',
              'tx_amount': 75000.0,
              'fee_type': 'Tuition Fee',
              'payment_log_id': 99123,
              'academic_year': '2026-27',
            },
            {
              'id': 2,
              'net_amount': '42000.50',
              'receipt_date': '2026-08-09',
            },
          ],
        },
      ),
    );

    final receipts = await api.fetchFeeReceipts();
    expect(receipts.length, equals(2));
    expect(receipts[0].amount, equals(75000.0));
    expect(receipts[0].receiptNo, equals('REC-270565'));
    expect(receipts[0].headName, equals('Tuition Fee'));
    expect(receipts[0].paidLogId, equals(99123));
    expect(receipts[0].date, contains('21 Oct 2026'));
    expect(receipts[0].date, contains('06:34 PM'));
    expect(receipts[1].amount, equals(42000.50));
    expect(receipts[1].date, equals('09 Aug 2026'));
  });

  test('fetchProfile parses academic class_name/semester_name/section_name, personal fields, and relative photo URL', () async {
    when(() => vault.getVerifiedStudentId()).thenAnswer((_) async => 500);
    when(
      () => dio.get<dynamic>(
        '/profile/me',
        queryParameters: any(named: 'queryParameters'),
        options: any(named: 'options'),
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/profile/me'),
        statusCode: 200,
        data: {
          'data': {
            'role': 'student',
            'profile': {
              'name': 'Sample Student',
              'email': 'sample@example.com',
              'phone': '9000000000',
              'gender': 'Male',
              'blood_group': 'O+',
              'dob': '2006-05-12',
              'photo_path': '/uploads/students/500.jpg',
            },
            'academic': {
              'admission_no': 'ADM2026',
              'class_name': 'B.Tech CSE',
              'section_name': 'B-2',
              'semester_name': 'Sem 1',
              'roll_no': '42',
              'registration_no': 'REG9988',
            },
          },
        },
      ),
    );

    final profile = await api.fetchProfile();
    expect(profile.course, equals('B.Tech CSE'));
    expect(profile.section, equals('B-2'));
    expect(profile.semester, equals('Sem 1'));
    expect(profile.rollNo, equals('42'));
    expect(profile.registrationNo, equals('REG9988'));
    expect(profile.gender, equals('Male'));
    expect(profile.bloodGroup, equals('O+'));
    expect(profile.role, equals('student'));
    expect(profile.photoUrl, equals('https://erp.lloydcollege.in/uploads/students/500.jpg'));
    expect(ErpApiService.resolveErpAssetUrl('//evil.example/x.png'), isEmpty);
    expect(ErpApiService.resolveErpAssetUrl('http://erp.lloydcollege.in/x.png'), isEmpty);
  });
}
