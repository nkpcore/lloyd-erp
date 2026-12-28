import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/erp_api_service.dart';
import '../../../data/services/fleet_api_service.dart';
import '../../../domain/models/attendance_models.dart';
import '../../core/providers.dart';

class DashboardState {
  const DashboardState({
    this.isLoading = true,
    this.isRefreshing = false,
    this.overall = OverallAttendance.empty,
    this.reconciliation,
    this.errorMessage,
    this.broadcastNotice,
  });

  final bool isLoading;
  final bool isRefreshing;
  final OverallAttendance overall;
  final ReconciliationReport? reconciliation;
  final String? errorMessage;
  final String? broadcastNotice;

  DashboardState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    OverallAttendance? overall,
    ReconciliationReport? reconciliation,
    String? errorMessage,
    bool clearError = false,
    String? broadcastNotice,
  }) {
    return DashboardState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      overall: overall ?? this.overall,
      reconciliation: reconciliation ?? this.reconciliation,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      broadcastNotice: broadcastNotice ?? this.broadcastNotice,
    );
  }
}

class DashboardViewModel extends Notifier<DashboardState> {
  @override
  DashboardState build() {
    Future.microtask(_bootstrap);
    return const DashboardState();
  }

  Future<void> _bootstrap() async {
    final repo = ref.read(attendanceRepositoryProvider);
    final cached = await repo.loadCachedOverall();
    final rec = await repo.computeCachedReconciliation();
    final session = ref.read(appSessionProvider);
    final notice = session.accessDecision is AccessAuthorized
        ? (session.accessDecision as AccessAuthorized).broadcastNotice
        : null;

    state = state.copyWith(
      isLoading: false,
      overall: cached,
      reconciliation: rec,
      broadcastNotice: notice,
      clearError: true,
    );
    await refresh();
  }

  Future<void> refresh() async {
    if (state.isRefreshing) return;
    state = state.copyWith(isRefreshing: true, clearError: true);
    try {
      final result = await ref.read(attendanceRepositoryProvider).syncAll();
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        overall: result.overall,
        reconciliation: result.reconciliation,
        clearError: true,
      );
    } on ErpException catch (e) {
      if (e.kind == ErpErrorKind.authExpired) {
        state = state.copyWith(isLoading: false, isRefreshing: false, errorMessage: e.message);
        await ref.read(appSessionProvider.notifier).signOut();
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: e.message,
      );
    } on Exception {
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: 'Sync unavailable right now. Showing saved data.',
      );
    }
  }
}

final dashboardViewModelProvider =
    NotifierProvider<DashboardViewModel, DashboardState>(DashboardViewModel.new);
