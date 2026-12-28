import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'data/services/notification_service.dart';
import 'ui/core/providers.dart';
import 'ui/core/router/app_router.dart';
import 'ui/core/theme/lloyd_theme.dart';

class LloydAttendanceApp extends ConsumerStatefulWidget {
  const LloydAttendanceApp({super.key});

  @override
  ConsumerState<LloydAttendanceApp> createState() => _LloydAttendanceAppState();
}

class _LloydAttendanceAppState extends ConsumerState<LloydAttendanceApp> {
  StreamSubscription<NotificationDeepLink>? _linkSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _wireDeepLinks();
      // Warm up persisted haptics preference without watching it at the root app node.
      ref.read(hapticsEnabledProvider);
    });
  }

  Future<void> _wireDeepLinks() async {
    final notifications = ref.read(notificationServiceProvider);
    final launchLink = await notifications.getLaunchDeepLink();
    if (launchLink != null && mounted) _openCalendarLink(launchLink);
    _linkSub = notifications.deepLinks.listen((link) {
      if (mounted) _openCalendarLink(link);
    });
  }

  void _openCalendarLink(NotificationDeepLink link) {
    final query = <String, String>{
      if (link.date != null && link.date!.isNotEmpty) 'date': link.date!,
      if (link.recordId != null && link.recordId!.isNotEmpty) 'recordId': link.recordId!,
    };
    final uri = Uri(path: '/calendar', queryParameters: query.isEmpty ? null : query);
    ref.read(appRouterProvider).go(uri.toString());
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final palette = ref.watch(appPaletteProvider);
    final useDynamic = ref.watch(dynamicColorProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final effectiveDark = themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system && platformBrightness == Brightness.dark);

    final overlay = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: effectiveDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: effectiveDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: effectiveDark ? Brightness.light : Brightness.dark,
    );

    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        final lightOverride = useDynamic && lightDynamic != null ? lightDynamic.harmonized() : null;
        final darkOverride = useDynamic && darkDynamic != null ? darkDynamic.harmonized() : null;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlay,
          child: MaterialApp.router(
            title: 'Lloyd Attendance',
            debugShowCheckedModeBanner: false,
            theme: LloydTheme.light(palette, lightOverride),
            darkTheme: LloydTheme.dark(palette, darkOverride),
            themeMode: themeMode,
            routerConfig: router,
          ),
        );
      },
    );
  }
}
