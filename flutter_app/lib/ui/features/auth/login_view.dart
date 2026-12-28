import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/erp_api_service.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/shared_widgets.dart';

class LoginView extends ConsumerStatefulWidget {
  const LoginView({super.key});

  @override
  ConsumerState<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends ConsumerState<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _saveForBiometric = false;
  bool _canBiometricLogin = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadInitial);
  }

  Future<void> _loadInitial() async {
    final auth = ref.read(authRepositoryProvider);
    final savedUser = await auth.getUsername();
    final hasBio = await auth.canUseBiometrics() && await auth.hasSavedBiometricLogin();
    if (!mounted) return;
    if (savedUser.isNotEmpty) _usernameController.text = savedUser;
    setState(() => _canBiometricLogin = hasBio);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    LloydHaptics.confirm();
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final profile = await ref.read(authRepositoryProvider).signIn(
            username: _usernameController.text.trim(),
            password: _passwordController.text,
            saveForBiometric: _saveForBiometric,
          );
      TextInput.finishAutofillContext();
      await ref.read(appSessionProvider.notifier).onSignedIn(profile);
    } on ErpException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Exception {
      if (mounted) setState(() => _error = 'Unable to sign in right now. Check your connection.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _biometricSignIn() async {
    if (_isLoading) return;
    LloydHaptics.selection();
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final profile = await ref.read(authRepositoryProvider).signInWithBiometric();
      if (profile != null) {
        await ref.read(appSessionProvider.notifier).onSignedIn(profile);
      }
    } on ErpException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Hero(
                          tag: 'lloyd-brand-mark',
                          child: LloydBrandMark(size: 52),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'Lloyd Attendance',
                        style: Theme.of(context).textTheme.displaySmall?.copyWith(color: tokens.ink),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Sign in with your college ERP credentials. Tokens stay encrypted on this device.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
                      ),
                      const SizedBox(height: 26),
                      Divider(color: tokens.hairline, height: 1),
                      const SizedBox(height: 24),
                      if (_error != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: colors.criticalContainer,
                            borderRadius: BorderRadius.circular(LloydBrand.radiusMedium),
                            border: Border.all(color: tokens.hairline),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline_rounded, size: 18, color: colors.onCriticalContainer),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: colors.onCriticalContainer,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        controller: _usernameController,
                        enabled: !_isLoading,
                        textInputAction: TextInputAction.next,
                        keyboardType: TextInputType.text,
                        autofillHints: const [AutofillHints.username],
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Admission number',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Enter your admission number' : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _passwordController,
                        enabled: !_isLoading,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _isLoading
                            ? null
                            : () {
                                LloydHaptics.selection();
                                setState(() => _saveForBiometric = !_saveForBiometric);
                              },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: Checkbox(
                                    value: _saveForBiometric,
                                    activeColor: tokens.ink,
                                    checkColor: tokens.canvas,
                                    onChanged: _isLoading
                                        ? null
                                        : (v) {
                                            LloydHaptics.selection();
                                            setState(() => _saveForBiometric = v ?? false);
                                          },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Enable quick fingerprint sign-in',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.ink),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Solid-ink anchor plate primary CTA
                      FilledButton(
                        onPressed: _isLoading ? null : _submit,
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        child: _isLoading
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: tokens.canvas,
                                ),
                              )
                            : const Text('Sign in'),
                      ),
                      if (_canBiometricLogin) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _isLoading ? null : _biometricSignIn,
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                          icon: const Icon(Icons.fingerprint_rounded),
                          label: const Text('Use biometrics'),
                        ),
                      ],
                      const SizedBox(height: 28),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.verified_user_outlined, size: 15, color: tokens.inkMuted),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Hardware-encrypted tokens · Connects directly to Lloyd ERP',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
