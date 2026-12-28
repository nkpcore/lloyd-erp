import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/erp_api_service.dart';
import '../../../domain/models/attendance_models.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';
import '../dashboard/dashboard_view_model.dart';

final _latestLogsProvider = StreamProvider.autoDispose<List<AttendanceRecord>>((ref) {
  return ref.watch(attendanceRepositoryProvider).watchAllLogs();
});

class LatestAttendanceView extends ConsumerStatefulWidget {
  const LatestAttendanceView({super.key});

  @override
  ConsumerState<LatestAttendanceView> createState() => _LatestAttendanceViewState();
}

class _LatestAttendanceViewState extends ConsumerState<LatestAttendanceView> {
  final _searchCtrl = TextEditingController();
  String _filter = 'all';
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncLogs = ref.watch(_latestLogsProvider);
    final tokens = context.surfaceTokens;
    final hasOtherMarks = asyncLogs.value?.any((r) => r.isExcusedOrOther) ?? false;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(title: const Text('Latest attendance')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search subject or status…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final opt in [
                      ('all', 'All'),
                      ('present', 'Present'),
                      ('absent', 'Absent'),
                      if (hasOtherMarks) ('other', 'Other'),
                    ])
                      ChoiceChip(
                        label: Text(opt.$2),
                        selected: _filter == opt.$1,
                        onSelected: (_) {
                          LloydHaptics.selection();
                          setState(() => _filter = opt.$1);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: tokens.ink,
              backgroundColor: tokens.plate,
              onRefresh: () => ref.read(dashboardViewModelProvider.notifier).refresh(),
              child: asyncLogs.when(
                loading: () => ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: const [
                    SkeletonBlock(height: 68),
                    SizedBox(height: 10),
                    SkeletonBlock(height: 68),
                    SizedBox(height: 10),
                    SkeletonBlock(height: 68),
                  ],
                ),
                error: (_, _) => const Center(child: Text('Unable to load recent classes.')),
                data: (logs) {
                  final filtered = logs.where((r) {
                    if (_filter == 'present' && !r.isPresent) return false;
                    if (_filter == 'absent' && !r.isAbsent) return false;
                    if (_filter == 'other' && !r.isExcusedOrOther) return false;
                    if (_query.isEmpty) return true;
                    return r.subjectName.toLowerCase().contains(_query) ||
                        r.normalizedStatusLabel.toLowerCase().contains(_query) ||
                        r.attendanceDate.toLowerCase().contains(_query);
                  }).take(100).toList();

                  if (filtered.isEmpty) {
                    return ListView(
                      children: [
                        EmptyStateCard(
                          icon: Icons.history_toggle_off_rounded,
                          title: 'No matching marks',
                          subtitle: 'Try clearing filters or pull down to sync.',
                          actionLabel: (_filter != 'all' || _query.isNotEmpty) ? 'Reset filters' : null,
                          onAction: (_filter != 'all' || _query.isNotEmpty)
                              ? () {
                                  _searchCtrl.clear();
                                  setState(() {
                                    _filter = 'all';
                                    _query = '';
                                  });
                                }
                              : null,
                        ),
                      ],
                    );
                  }

                  // Group entries by formatted IST date for calm editorial scannability.
                  final grouped = <String, List<AttendanceRecord>>{};
                  for (final r in filtered) {
                    final dateKey = ErpApiService.formatToIndianDate(
                      (r.createdAt ?? '').isNotEmpty ? r.createdAt! : r.attendanceDate,
                    );
                    grouped.putIfAbsent(dateKey.isNotEmpty ? dateKey : 'Recent', () => []).add(r);
                  }
                  final entries = grouped.entries.toList();

                  return Scrollbar(
                    child: ListView.builder(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        20,
                        4,
                        20,
                        BottomPadding.of(context, extra: 40),
                      ),
                      itemCount: entries.length,
                      itemBuilder: (context, idx) {
                        final group = entries[idx];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  group.key,
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                        color: tokens.ink,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  color: tokens.plate,
                                  borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                                  border: Border.all(color: tokens.hairline),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: [
                                    for (var i = 0; i < group.value.length; i++) ...[
                                      Builder(builder: (_) {
                                        final r = group.value[i];
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      r.subjectName,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .titleMedium
                                                          ?.copyWith(color: tokens.ink),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              StatusBadge(
                                                label: r.normalizedStatusLabel,
                                                health: r.isPresent
                                                    ? AttendanceHealth.healthy
                                                    : (r.isAbsent
                                                        ? AttendanceHealth.critical
                                                        : AttendanceHealth.unrecorded),
                                                quiet: true,
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                      if (i < group.value.length - 1)
                                        Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
