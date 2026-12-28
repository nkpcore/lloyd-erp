import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/erp_api_service.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';

class FeeReceiptsState {
  const FeeReceiptsState({
    this.isLoading = true,
    this.isRefreshing = false,
    this.isPrinting = false,
    this.selectedTab = 0,
    this.receipts = const [],
    this.transactions = const [],
    this.errorMessage,
  });

  final bool isLoading;
  final bool isRefreshing;
  final bool isPrinting;
  final int selectedTab;
  final List<FeeReceiptItem> receipts;
  final List<FeeTransactionItem> transactions;
  final String? errorMessage;

  FeeReceiptsState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isPrinting,
    int? selectedTab,
    List<FeeReceiptItem>? receipts,
    List<FeeTransactionItem>? transactions,
    String? errorMessage,
    bool clearError = false,
  }) {
    return FeeReceiptsState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isPrinting: isPrinting ?? this.isPrinting,
      selectedTab: selectedTab ?? this.selectedTab,
      receipts: receipts ?? this.receipts,
      transactions: transactions ?? this.transactions,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class FeeReceiptsViewModel extends Notifier<FeeReceiptsState> {
  @override
  FeeReceiptsState build() {
    Future.microtask(load);
    return const FeeReceiptsState();
  }

  void selectTab(int index) => state = state.copyWith(selectedTab: index);

  Future<void> load({bool isRefresh = false}) async {
    state = state.copyWith(
      isLoading: !isRefresh && state.receipts.isEmpty && state.transactions.isEmpty,
      isRefreshing: isRefresh,
      clearError: true,
    );
    try {
      final api = ref.read(erpApiServiceProvider);
      final results = await Future.wait([
        api.fetchFeeReceipts(),
        api.fetchFeeTransactions(),
      ]);
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        receipts: results[0] as List<FeeReceiptItem>,
        transactions: results[1] as List<FeeTransactionItem>,
        clearError: true,
      );
    } on ErpException catch (e) {
      state = state.copyWith(isLoading: false, isRefreshing: false, errorMessage: e.message);
    } on Exception {
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: 'Unable to load fee records right now.',
      );
    }
  }

  Future<String?> printReceipt(int paidLogId, String receiptNo) async {
    if (state.isPrinting) return null;
    state = state.copyWith(isPrinting: true);
    try {
      final payload = await ref.read(erpApiServiceProvider).fetchReceiptPrint(paidLogId);
      await ref.read(receiptPrintServiceProvider).printReceipt(
            payload: payload,
            receiptNo: receiptNo,
          );
      return null;
    } on ErpException catch (e) {
      return e.message;
    } on Exception {
      return 'Unable to open print preview for this receipt.';
    } finally {
      state = state.copyWith(isPrinting: false);
    }
  }
}

final feeReceiptsViewModelProvider =
    NotifierProvider.autoDispose<FeeReceiptsViewModel, FeeReceiptsState>(FeeReceiptsViewModel.new);

class FeeReceiptsView extends ConsumerWidget {
  const FeeReceiptsView({super.key});

  static final NumberFormat _inrFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

  static String countSummary(int count, {required bool isReceipts}) {
    final noun = isReceipts
        ? (count == 1 ? 'receipt' : 'receipts')
        : (count == 1 ? 'payment' : 'payments');
    return isReceipts ? 'Verified across $count $noun' : 'Recorded across $count $noun';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(feeReceiptsViewModelProvider);
    final tokens = context.surfaceTokens;

    ref.listen(feeReceiptsViewModelProvider.select((s) => s.errorMessage), (prev, next) {
      if (next != null && next != prev && (state.receipts.isNotEmpty || state.transactions.isNotEmpty)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(next)));
      }
    });

    final totalPaid = state.selectedTab == 0
        ? state.receipts.fold<double>(0, (sum, r) => sum + r.amount)
        : state.transactions.fold<double>(0, (sum, t) => sum + t.amount);
    final itemCount = state.selectedTab == 0 ? state.receipts.length : state.transactions.length;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        title: const Text('Fee receipts'),
        actions: [
          if (state.isPrinting)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Receipts'), icon: Icon(Icons.receipt_long_outlined, size: 17)),
                  ButtonSegment(value: 1, label: Text('Payments'), icon: Icon(Icons.payments_outlined, size: 17)),
                ],
                selected: {state.selectedTab},
                onSelectionChanged: (sel) {
                  LloydHaptics.selection();
                  ref.read(feeReceiptsViewModelProvider.notifier).selectTab(sel.first);
                },
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: tokens.ink,
              backgroundColor: tokens.plate,
              onRefresh: () => ref.read(feeReceiptsViewModelProvider.notifier).load(isRefresh: true),
              child: state.isLoading
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      children: const [
                        SkeletonBlock(height: 84, radius: 22),
                        SizedBox(height: 14),
                        SkeletonBlock(height: 92, radius: 18),
                        SizedBox(height: 10),
                        SkeletonBlock(height: 92, radius: 18),
                      ],
                    )
                  : (state.errorMessage != null && state.receipts.isEmpty && state.transactions.isEmpty)
                      ? ListView(
                          children: [
                            EmptyStateCard(
                              icon: Icons.cloud_off_rounded,
                              title: 'Could not load receipts',
                              subtitle: state.errorMessage!,
                              actionLabel: 'Retry',
                              onAction: () => ref.read(feeReceiptsViewModelProvider.notifier).load(),
                            ),
                          ],
                        )
                      : Scrollbar(
                          child: ListView(
                            padding: EdgeInsets.fromLTRB(
                              20,
                              4,
                              20,
                              BottomPadding.of(context, extra: 40),
                            ),
                            children: [
                              if (itemCount > 0) ...[
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: tokens.plate,
                                    borderRadius: BorderRadius.circular(LloydBrand.radiusExtraLarge),
                                    border: Border.all(color: tokens.hairline),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        totalPaid > 0 ? _inrFormat.format(totalPaid) : 'Amount unavailable',
                                        style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                              color: totalPaid > 0 ? tokens.ink : tokens.inkMuted,
                                              letterSpacing: -1.1,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        countSummary(itemCount, isReceipts: state.selectedTab == 0),
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 18),
                              ],
                              if (state.selectedTab == 0)
                                _buildReceiptsList(context, ref, state.receipts, tokens)
                              else
                                _buildTransactionsList(context, state.transactions, tokens),
                            ],
                          ),
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptsList(
    BuildContext context,
    WidgetRef ref,
    List<FeeReceiptItem> receipts,
    LloydSurfaceTokens tokens,
  ) {
    if (receipts.isEmpty) {
      return const EmptyStateCard(
        icon: Icons.receipt_long_outlined,
        title: 'No official receipts found',
        subtitle: 'Pull down to refresh or check Payments.',
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: tokens.plate,
        borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
        border: Border.all(color: tokens.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < receipts.length; i++) ...[
            Builder(builder: (_) {
              final item = receipts[i];
              final title = item.receiptNo.isNotEmpty
                  ? 'Receipt #${item.receiptNo}'
                  : (item.headName.isNotEmpty ? item.headName : 'Official receipt');
              final metaParts = [
                if (item.receiptNo.isNotEmpty && item.headName.isNotEmpty) item.headName,
                if (item.semester.isNotEmpty) item.semester,
                if (item.academicYear.isNotEmpty) item.academicYear,
              ];
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            item.amount > 0 ? _inrFormat.format(item.amount) : '--',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  color: tokens.ink,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: item.paidLogId <= 0
                              ? null
                              : () async {
                                  LloydHaptics.tap();
                                  final err = await ref
                                      .read(feeReceiptsViewModelProvider.notifier)
                                      .printReceipt(item.paidLogId, item.receiptNo);
                                  if (err != null && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                                  }
                                },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            minimumSize: const Size(0, 38),
                          ),
                          icon: const Icon(Icons.print_outlined, size: 16),
                          label: const Text('Print'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: tokens.ink),
                    ),
                    if (metaParts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        metaParts.join(' · '),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                      ),
                    ],
                    if (item.date.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.date,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
                      ),
                    ],
                    if (item.remarks.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.remarks,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
                      ),
                    ],
                  ],
                ),
              );
            }),
            if (i < receipts.length - 1)
              Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
          ],
        ],
      ),
    );
  }

  Widget _buildTransactionsList(
    BuildContext context,
    List<FeeTransactionItem> txns,
    LloydSurfaceTokens tokens,
  ) {
    if (txns.isEmpty) {
      return const EmptyStateCard(
        icon: Icons.payments_outlined,
        title: 'No payment transactions',
        subtitle: 'Completed fee payments will appear here.',
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: tokens.plate,
        borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
        border: Border.all(color: tokens.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < txns.length; i++) ...[
            Builder(builder: (_) {
              final t = txns[i];
              final metaParts = [
                if (t.orderId.isNotEmpty) t.orderId,
                if (t.receiptNo.isNotEmpty) '#${t.receiptNo}',
                if (t.mode.isNotEmpty) t.mode,
                if (t.date.isNotEmpty) t.date,
              ];
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.amount > 0 ? _inrFormat.format(t.amount) : '--',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  color: tokens.ink,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                          ),
                          if (metaParts.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              metaParts.join(' · '),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: tokens.inkMuted,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (t.status.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: tokens.recessed,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: tokens.hairline),
                        ),
                        child: Text(
                          t.status,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: tokens.ink,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
            if (i < txns.length - 1)
              Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
          ],
        ],
      ),
    );
  }
}
