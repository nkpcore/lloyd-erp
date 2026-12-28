import 'package:flutter_test/flutter_test.dart';
import 'package:lloyd_attendance/data/services/fleet_api_service.dart';
import 'package:lloyd_attendance/data/services/receipt_print_service.dart';
import 'package:lloyd_attendance/data/services/report_export_service.dart';
import 'package:lloyd_attendance/data/services/syllabus_asset_service.dart';
import 'package:lloyd_attendance/domain/models/attendance_models.dart';
import 'package:lloyd_attendance/domain/use_cases/attendance_calculator.dart';

void main() {
  group('SyllabusAssetService null-safe parsing', () {
    test('handles empty, malformed, and partial JSON without crashing', () {
      expect(SyllabusAssetService.parsePayloadJson('').courses, isEmpty);
      expect(SyllabusAssetService.parsePayloadJson('not-json').courses, isEmpty);
      expect(SyllabusAssetService.parsePayloadJson('[]').courses, isEmpty);
      final partial = SyllabusAssetService.parsePayloadJson(
        '{"courses":[{"id":"c1","title":"Calculus","units":null,"outcomes":null,"books":null}]}',
      );
      expect(partial.courses.length, equals(1));
      expect(partial.courses.first.title, equals('Calculus'));
      expect(partial.courses.first.units, isEmpty);
      expect(partial.courses.first.outcomes, isEmpty);
      expect(partial.courses.first.books, isEmpty);
    });

    test('maps course title to expected 0-indexed PDF page', () {
      expect(SyllabusAssetService.getPdfPageForCourse('BAS101', 'Quantum Physics'), equals(1));
      expect(SyllabusAssetService.getPdfPageForCourse('BCS101', 'Essentials of Data Structure'), equals(15));
      expect(SyllabusAssetService.getPdfPageForCourse('UNK', 'Unrelated Topic'), equals(0));
    });
  });

  group('ReceiptPrintService HTML sanitization', () {
    test('strips script tags, inline handlers, javascript URIs, svg/style, protocol-relative URLs, and untrusted images', () {
      const dirty = '''
        <div>
          <script>alert(1)</script>
          <scr<script>ipt>alert(9)</script>
          <iframe src="https://evil.test"></iframe>
          <svg onload="alert(3)"></svg>
          <style>@import url('https://evil.test/x.css');</style>
          <base href="https://evil.test/">
          <meta http-equiv="refresh" content="0;url=https://evil.test">
          <p onclick="evil()" style="background:url(https://evil.test/p)">Receipt ₹1200</p>
          <a href="java&#x09;script:alert(2)">Link</a>
          <img src=https://tracker.evil.com/pixel.png />
          <img src="//evil.test/proto.png" />
          <img src="https://erp.lloydcollege.in/assets/logo.png" />
          <img src="data:image/png;base64,AAAA" />
        </div>
      ''';
      final clean = ReceiptPrintService.sanitizeReceiptHtml(dirty);
      expect(clean, isNot(contains('<script')));
      expect(clean, isNot(contains('<iframe')));
      expect(clean, isNot(contains('<svg')));
      expect(clean, isNot(contains('<style')));
      expect(clean, isNot(contains('<base')));
      expect(clean, isNot(contains('<meta')));
      expect(clean, isNot(contains('onclick=')));
      expect(clean, isNot(contains('onload=')));
      expect(clean, isNot(contains('javascript')));
      expect(clean, isNot(contains('tracker.evil.com')));
      expect(clean, isNot(contains('evil.test')));
      expect(clean, contains('https://erp.lloydcollege.in/assets/logo.png'));
      expect(clean, contains('data:image/png;base64,AAAA'));
      expect(clean, contains('₹1200'));
    });
  });

  group('FleetApiService semver and access precedence', () {
    test('compares semver correctly ignoring v prefix and +build metadata', () {
      expect(FleetApiService.isNewerSemver('2.0.0+1077', '1.0.47'), isTrue);
      expect(FleetApiService.isNewerSemver('v1.0.10', '1.0.9'), isTrue);
      expect(FleetApiService.isNewerSemver('1.0.9', '1.0.10'), isFalse);
      expect(FleetApiService.isNewerSemver('2.0.0', '2.0.0+1077'), isFalse);
      expect(FleetApiService.isNewerSemver('2.0.0', '2.0.0-beta.1'), isTrue);
      expect(FleetApiService.isNewerSemver('2.0.0-beta.1', '2.0.0'), isFalse);
      expect(FleetApiService.isNewerSemver('2.0.0-beta.1', '2.0.0-alpha.9'), isTrue);
      expect(FleetApiService.isNewerSemver('2.0.0-rc.10', '2.0.0-rc.2'), isTrue);
      expect(FleetApiService.isNewerSemver('invalid', '1.0.0'), isFalse);
      expect(FleetApiService.isNewerSemver('', '1.0.0'), isFalse);
    });

    test('validates OTA download URLs strictly and parses string/negative min_version_code', () {
      expect(
        FleetApiService.validateDownloadUrl(
          'https://github.com/nkpcore/lloyd-erp/releases/download/v2.0.0/app-arm64.apk',
        ),
        isTrue,
      );
      expect(
        FleetApiService.validateDownloadUrl('https://lloyd-erp-sand.vercel.app/ota/LloydAttendance-latest.apk'),
        isTrue,
      );
      expect(
        FleetApiService.validateDownloadUrl('https://lloyd-erp-sand.vercel.app/api/ota/download'),
        isTrue,
      );
      expect(
        FleetApiService.validateDownloadUrl('https://release-assets.githubusercontent.com/asset/123'),
        isTrue,
      );
      expect(
        FleetApiService.validateDownloadUrl('http://github.com/nkpcore/lloyd-erp/releases/download/v2.0.0/app.apk'),
        isFalse,
      );
      expect(
        FleetApiService.validateDownloadUrl(
          'https://github.com/nkpcore/lloyd-erp/releases/download/v2.0.0/%2e%2e/evil.apk',
        ),
        isFalse,
      );
      expect(
        FleetApiService.validateDownloadUrl('https://user:pass@github.com/nkpcore/lloyd-erp/releases/download/v2/a.apk'),
        isFalse,
      );
      expect(
        FleetApiService.validateDownloadUrl('https://evil.example/app.apk'),
        isFalse,
      );
      expect(
        FleetApiService.validateDownloadUrl('https://github.com:8443/nkpcore/lloyd-erp/releases/download/v2/a.apk'),
        isFalse,
      );

      final parsed = FleetConfig.fromJson({'min_version_code': '1080'});
      expect(parsed.minVersionCode, equals(1080));
      final clamped = FleetConfig.fromJson({'min_version_code': -9});
      expect(clamped.minVersionCode, equals(1));
    });

    test('evaluates maintenance, bans, and outdated version in strict order', () {
      const cfg = FleetConfig(
        minVersionCode: 1000,
        maintenanceMode: true,
        maintenanceMessage: 'Upgrade window',
        bannedDevices: {'abc-123'},
        bannedStudents: {'999'},
      );
      expect(
        FleetApiService.evaluateAccess(
          config: cfg,
          deviceId: 'ABC-123',
          studentId: 999,
          currentVersionCode: 500,
        ),
        isA<AccessMaintenance>(),
      );
      expect(
        FleetApiService.evaluateAccess(
          config: const FleetConfig(minVersionCode: 1000, bannedDevices: {'abc-123'}),
          deviceId: 'ABC-123',
          studentId: 10,
          currentVersionCode: 1077,
        ),
        isA<AccessRevoked>(),
      );
      expect(
        FleetApiService.evaluateAccess(
          config: const FleetConfig(minVersionCode: 1000),
          deviceId: 'dev-ok',
          studentId: 10,
          currentVersionCode: 900,
        ),
        isA<AccessOutdatedVersion>(),
      );
      expect(
        FleetApiService.evaluateAccess(
          config: const FleetConfig(minVersionCode: 1000, broadcastNotice: 'Hello'),
          deviceId: 'dev-ok',
          studentId: 10,
          currentVersionCode: 1077,
        ),
        isA<AccessAuthorized>(),
      );
    });
  });

  group('ReportExportService zero developer branding', () {
    test('plain text and CSV exports contain zero personal author attribution', () {
      final overall = OverallAttendance(
        studentName: 'Sample Student',
        rollNumber: '42',
        studentId: 1,
        section: 'B-2',
        totalPresent: 30,
        totalClasses: 40,
        totalAbsent: 10,
        percentage: AttendancePercentage.of(30, 40),
        health: AttendanceHealth.healthy,
        subjects: [
          SubjectAttendance(
            subjectCode: 101,
            subjectName: 'Math',
            presentCount: 30,
            totalClasses: 40,
            absentCount: 10,
            percentage: AttendancePercentage.of(30, 40),
            health: AttendanceHealth.healthy,
            thresholds: AttendanceCalculator.calculateAllThresholds(30, 40),
          ),
        ],
        thresholds: AttendanceCalculator.calculateAllThresholds(30, 40),
        lastUpdatedMillis: 1000,
      );

      final text = ReportExportService.buildPlainTextReport(overall);
      final csv = ReportExportService.buildCsvReport(overall);
      expect(text, contains('75.0%'));
      expect(text, contains('Goal: 75%'));
      expect(text.toLowerCase(), isNot(contains('nikhil')));
      expect(csv, contains('"Math",30,10,40,"75.0%","On track"'));
      expect(csv.toLowerCase(), isNot(contains('nikhil')));
    });

    test('neutralizes CSV formula injection and respects custom goal and reconciliation note', () {
      final overall = OverallAttendance(
        studentName: 'Sample Student',
        rollNumber: '42',
        studentId: 1,
        section: 'B-2',
        totalPresent: 14,
        totalClasses: 20,
        totalAbsent: 6,
        percentage: AttendancePercentage.of(14, 20),
        health: AttendanceHealth.borderline,
        subjects: [
          SubjectAttendance(
            subjectCode: 1,
            subjectName: '=CMD|" /C calc"!A0',
            presentCount: 14,
            totalClasses: 20,
            absentCount: 6,
            percentage: AttendancePercentage.of(14, 20),
            health: AttendanceHealth.borderline,
            thresholds: AttendanceCalculator.calculateAllThresholds(14, 20),
          ),
        ],
        thresholds: AttendanceCalculator.calculateAllThresholds(14, 20),
        lastUpdatedMillis: 1000,
      );
      const rec = ReconciliationReport(
        monthlyPresent: 15,
        monthlyTotal: 20,
        logsPresent: 14,
        logsTotal: 20,
      );
      final csv = ReportExportService.buildCsvReport(overall, targetGoal: 80);
      expect(csv, contains('"\'=CMD|"" /C calc""!A0"'));
      expect(csv, contains('"Below 80%"'));
      final text = ReportExportService.buildPlainTextReport(overall, targetGoal: 65, reconciliation: rec);
      expect(text, contains('Goal: 65%'));
      expect(text, contains('Safe to skip'));
      expect(text, contains('Note: Monthly (15/20) differs from logs (14/20).'));
    });
  });
}
