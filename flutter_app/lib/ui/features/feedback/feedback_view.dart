import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';

class FeedbackView extends ConsumerStatefulWidget {
  const FeedbackView({super.key});

  @override
  ConsumerState<FeedbackView> createState() => _FeedbackViewState();
}

class _FeedbackViewState extends ConsumerState<FeedbackView> {
  static const List<(String, String)> _categories = [
    ('general', 'General'),
    ('bug', 'Bug'),
    ('feature', 'Feature'),
    ('attendance', 'Attendance'),
    ('marks', 'Marks'),
    ('ui', 'Design'),
  ];

  final _messageCtrl = TextEditingController();
  String _category = 'general';
  bool _submitting = false;
  String? _receiptId;

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _messageCtrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a message before sending.')),
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _submitting = true);
    try {
      final studentId = await ref.read(secureVaultProvider).getVerifiedStudentId();
      final pkg = await PackageInfo.fromPlatform();
      final dev = await DeviceInfoPlugin().deviceInfo;
      final model = dev.data['model']?.toString() ?? 'Mobile';
      final result = await ref.read(fleetApiServiceProvider).submitFeedback(
            message: text,
            category: _category,
            studentId: studentId,
            appVersion: pkg.version,
            deviceModel: model,
          );
      if (!mounted) return;
      _messageCtrl.clear();
      setState(() => _receiptId = result.id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Feedback sent. Thank you!')),
      );
    } on Exception catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;
    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(title: const Text('Feedback')),
      body: Scrollbar(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            BottomPadding.of(context, extra: 32),
          ),
          children: [
            Text(
              'Share a bug report, missing feature, or design suggestion directly.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
            ),
            const SizedBox(height: 18),
            Text('Category', style: Theme.of(context).textTheme.titleSmall?.copyWith(color: tokens.ink)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categories.map((cat) {
                return ChoiceChip(
                  label: Text(cat.$2),
                  selected: _category == cat.$1,
                  onSelected: (_) {
                    LloydHaptics.selection();
                    setState(() => _category = cat.$1);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _messageCtrl,
              maxLines: 6,
              maxLength: 2000,
              decoration: const InputDecoration(
                labelText: 'Describe the issue or idea',
                hintText: 'Include steps to reproduce if reporting a bug…',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _submitting
                  ? null
                  : () {
                      LloydHaptics.confirm();
                      _submit();
                    },
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              icon: _submitting
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: tokens.canvas),
                    )
                  : const Icon(Icons.send_rounded, size: 17),
              label: const Text('Send feedback'),
            ),
            if (_receiptId != null && _receiptId!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.healthyContainer,
                  borderRadius: BorderRadius.circular(LloydBrand.radiusMedium),
                  border: Border.all(color: tokens.hairline),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline_rounded, size: 18, color: colors.onHealthyContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Submitted successfully (Ref: $_receiptId)',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onHealthyContainer,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
