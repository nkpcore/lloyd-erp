import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../domain/models/attendance_models.dart';

class NotificationDeepLink {
  const NotificationDeepLink({this.date, this.recordId});

  final String? date;
  final String? recordId;
}

/// Minimal, ground-up notification service built around quiet grouped delivery
/// with distinct Present vs Absent Android channels and deep-link routing.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String presentChannelId = 'lloyd_marks_present_v2';
  static const String absentChannelId = 'lloyd_marks_absent_v2';
  static const String summaryChannelId = 'lloyd_marks_summary_v2';
  static const String groupKey = 'com.lloyd.attendance.MARKS_V2';
  static const int summaryNotificationId = 90001;

  final FlutterLocalNotificationsPlugin _plugin;
  final StreamController<NotificationDeepLink> _deepLinks =
      StreamController<NotificationDeepLink>.broadcast();
  bool _initialized = false;

  Stream<NotificationDeepLink> get deepLinks => _deepLinks.stream;

  Future<void> initialize() async {
    if (_initialized) return;
    const androidInit = AndroidInitializationSettings('@drawable/ic_school');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (resp) => _handlePayload(resp.payload),
    );
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            presentChannelId,
            'Present marks',
            description: 'Quiet alerts when marked present.',
            importance: Importance.defaultImportance,
            playSound: false,
          ),
        );
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            absentChannelId,
            'Absent marks',
            description: 'Priority alerts when marked absent.',
            importance: Importance.high,
          ),
        );
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            summaryChannelId,
            'Attendance summary',
            description: 'Collapsed summary when multiple classes update together.',
            importance: Importance.low,
            playSound: false,
          ),
        );
      }
    }
    _initialized = true;
  }

  Future<bool> hasPermission() async {
    if (!Platform.isAndroid) return true;
    return (await Permission.notification.status).isGranted;
  }

  Future<bool> requestPermission() async {
    if (Platform.isAndroid) {
      final status = await Permission.notification.request();
      return status.isGranted;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return (await ios?.requestPermissions(alert: true, badge: true, sound: true)) ?? false;
  }

  Future<void> openSystemSettings() => openAppSettings();

  Future<NotificationDeepLink?> getLaunchDeepLink() async {
    await initialize();
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp == true) {
      return _parsePayload(details?.notificationResponse?.payload);
    }
    return null;
  }

  Future<bool> showAttendanceAlert(MarkedAttendanceEvent event) async {
    await initialize();
    if (!await hasPermission()) return false;

    final subject = event.subjectName.trim().isNotEmpty ? event.subjectName.trim() : 'Class';
    final title = event.isPresent ? 'Present · $subject' : 'Absent · $subject';
    final detailParts = [
      if (event.lectureDetails.trim().isNotEmpty) event.lectureDetails.trim(),
    ];
    final body = detailParts.isNotEmpty ? detailParts.join(' · ') : 'Marked today';
    final payload = jsonEncode({
      'target': 'CALENDAR',
      'date': event.attendanceDate,
      'recordId': event.attendanceId.toString(),
    });

    final notifId = (event.attendanceId.abs() % 89000) + 100;
    final channelId = event.isPresent ? presentChannelId : absentChannelId;
    final channelName = event.isPresent ? 'Present marks' : 'Absent marks';

    await _plugin.show(
      id: notifId,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          groupKey: groupKey,
          category: AndroidNotificationCategory.status,
          importance: event.isPresent ? Importance.defaultImportance : Importance.high,
          priority: event.isPresent ? Priority.defaultPriority : Priority.high,
          visibility: NotificationVisibility.private,
          playSound: !event.isPresent,
          styleInformation: BigTextStyleInformation(body),
        ),
        iOS: DarwinNotificationDetails(presentSound: !event.isPresent),
      ),
      payload: payload,
    );
    return true;
  }

  Future<void> showSummaryIfMultiple(int count) async {
    if (count < 2 || !Platform.isAndroid || !await hasPermission()) return;
    await initialize();
    await _plugin.show(
      id: summaryNotificationId,
      title: '$count new marks',
      body: 'Tap to review in Calendar',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          summaryChannelId,
          'Attendance summary',
          groupKey: groupKey,
          setAsGroupSummary: true,
          onlyAlertOnce: true,
          importance: Importance.low,
          priority: Priority.low,
          visibility: NotificationVisibility.private,
        ),
      ),
      payload: jsonEncode({'target': 'CALENDAR'}),
    );
  }

  Future<void> clearAll() => _plugin.cancelAll();

  void _handlePayload(String? raw) {
    final parsed = _parsePayload(raw);
    if (parsed != null) _deepLinks.add(parsed);
  }

  NotificationDeepLink? _parsePayload(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return null;
      final target = (map['target'] as String?)?.toUpperCase() ?? '';
      if (target != 'CALENDAR' && target != 'LOGS') return null;
      return NotificationDeepLink(
        date: (map['date'] as String?)?.trim(),
        recordId: (map['recordId'] as String?)?.trim(),
      );
    } on FormatException {
      return null;
    }
  }

  void dispose() {
    _deepLinks.close();
  }
}
