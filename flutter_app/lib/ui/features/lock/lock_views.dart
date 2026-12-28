import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/fleet_api_service.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/motion/lloyd_motion.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';

/// Biometric app lock with a subtle morphing architectural halo and solid-ink trigger.
class AppLockView extends ConsumerStatefulWidget {
  const AppLockView({super.key});

  @override
  ConsumerState<AppLockView> createState() => _AppLockViewState();
}

class _AppLockViewState extends ConsumerState<AppLockView>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  bool _isPrompting = false;
  bool _userCancelled = false;
  bool _unlocked = false;
  bool _backgroundedOutsidePrompt = false;
  DateTime? _lastPromptEnd;
  late final AnimationController _haloCtrl;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _haloCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _unlock(autoTriggered: true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduceMotion) {
      _haloCtrl.stop();
      _haloCtrl.value = 0.25;
    } else if (!_haloCtrl.isAnimating) {
      _haloCtrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _haloCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Ignore pause transitions caused by the system BiometricPrompt overlay itself.
      if (!_isPrompting && !_unlocked) {
        _backgroundedOutsidePrompt = true;
        _userCancelled = false;
      }
    } else if (state == AppLifecycleState.resumed) {
      if (!_backgroundedOutsidePrompt || _unlocked || _userCancelled || _isPrompting) {
        return;
      }
      _backgroundedOutsidePrompt = false;
      final lastEnd = _lastPromptEnd;
      if (lastEnd != null && DateTime.now().difference(lastEnd) < const Duration(milliseconds: 1200)) {
        return;
      }
      _unlock(autoTriggered: true);
    }
  }

  Future<void> _unlock({bool autoTriggered = false}) async {
    if (_isPrompting || _unlocked) return;
    if (autoTriggered && _userCancelled) return;
    setState(() => _isPrompting = true);
    try {
      final ok = await ref
          .read(authRepositoryProvider)
          .promptBiometric(reason: 'Unlock Lloyd Attendance');
      if (!mounted) return;
      if (ok) {
        _unlocked = true;
        _backgroundedOutsidePrompt = false;
        ref.read(appSessionProvider.notifier).unlock();
      } else {
        setState(() => _userCancelled = true);
      }
    } finally {
      _lastPromptEnd = DateTime.now();
      if (mounted) setState(() => _isPrompting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final tokens = context.surfaceTokens;
    final label = session.studentName.isNotEmpty ? session.studentName : session.admissionNo;

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(LloydBrand.space6),
          child: Column(
            children: [
              const Spacer(),
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _haloCtrl,
                  builder: (_, child) => ExpressiveShapeMorph(
                    morph: Curves.easeInOutSine.transform(_haloCtrl.value) * 0.45,
                    size: 112,
                    lobes: 8,
                    fillColor: tokens.plate,
                    strokeColor: tokens.hairlineStrong,
                    strokeWidth: 1.0,
                    child: child,
                  ),
                  child: Icon(
                    Icons.fingerprint_rounded,
                    size: 40,
                    color: tokens.ink,
                  ),
                ),
              ),
              const SizedBox(height: LloydBrand.space5),
              Text(
                'Verify to continue',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: tokens.ink),
              ),
              if (label.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
                ),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isPrompting
                      ? null
                      : () {
                          LloydHaptics.confirm();
                          _unlock(autoTriggered: false);
                        },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    disabledBackgroundColor: tokens.plate,
                    disabledForegroundColor: tokens.ink,
                    side: _isPrompting ? BorderSide(color: tokens.hairlineStrong) : BorderSide.none,
                  ),
                  icon: _isPrompting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.0,
                            color: tokens.ink,
                          ),
                        )
                      : const Icon(Icons.fingerprint_rounded),
                  label: Text(_isPrompting ? 'Waiting for sensor…' : 'Unlock with biometrics'),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () {
                  LloydHaptics.warning();
                  ref.read(appSessionProvider.notifier).signOut();
                },
                child: const Text('Sign out'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class AccessLockoutView extends ConsumerWidget {
  const AccessLockoutView({super.key, required this.decision});

  final AccessDecision decision;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.surfaceTokens;
    final deviceId = ref.watch(appSessionProvider).deviceId;

    final (icon, title, body) = switch (decision) {
      AccessMaintenance(:final message) => (Icons.construction_rounded, 'Scheduled maintenance', message),
      AccessRevoked(:final reason) => (Icons.block_rounded, 'Access restricted', reason),
      AccessOutdatedVersion(:final minVersionCode) => (
          Icons.system_update_rounded,
          'Update required',
          'Please install build $minVersionCode or newer to continue using Lloyd Attendance.',
        ),
      AccessAuthorized() => (Icons.check_circle_outline, 'Authorized', ''),
    };

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(LloydBrand.space6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: tokens.hairline),
                    ),
                    child: Icon(icon, size: 34, color: scheme.onErrorContainer),
                  ),
                  const SizedBox(height: LloydBrand.space5),
                  Text(title, style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
                  const SizedBox(height: LloydBrand.space2),
                  Text(
                    body,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
                    textAlign: TextAlign.center,
                  ),
                  if (decision is AccessOutdatedVersion) ...[
                    const SizedBox(height: LloydBrand.space5),
                    FilledButton.icon(
                      onPressed: () async {
                        final outdated = decision as AccessOutdatedVersion;
                        final url = outdated.downloadUrl;
                        final hash = outdated.sha256;
                        if (url == null || hash == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Verified update metadata unavailable. Visit /download in your browser.'),
                            ),
                          );
                          return;
                        }
                        try {
                          await ref.read(otaPlatformServiceProvider).downloadAndInstall(
                                downloadUrl: url,
                                expectedSha256: hash,
                              );
                        } on Exception catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        }
                      },
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Download update'),
                    ),
                  ],
                  const SizedBox(height: LloydBrand.space4),
                  OutlinedButton(
                    onPressed: () => ref.read(appSessionProvider.notifier).retryAccessCheck(),
                    child: const Text('Check again'),
                  ),
                  if (deviceId.isNotEmpty) ...[
                    const SizedBox(height: LloydBrand.space3),
                    TextButton.icon(
                      onPressed: () => Clipboard.setData(ClipboardData(text: deviceId)),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text('Device ID: ${deviceId.substring(0, deviceId.length.clamp(0, 8))}…'),
                    ),
                  ],
                  TextButton(
                    onPressed: () => ref.read(appSessionProvider.notifier).signOut(),
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
