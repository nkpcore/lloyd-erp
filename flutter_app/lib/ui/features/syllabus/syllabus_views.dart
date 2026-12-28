import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/services/syllabus_asset_service.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';

final syllabusPayloadProvider = FutureProvider<SyllabusPayload>((ref) {
  return ref.watch(syllabusAssetServiceProvider).loadPayload();
});

class SyllabusBrowserView extends ConsumerStatefulWidget {
  const SyllabusBrowserView({super.key});

  @override
  ConsumerState<SyllabusBrowserView> createState() => _SyllabusBrowserViewState();
}

class _SyllabusBrowserViewState extends ConsumerState<SyllabusBrowserView> {
  String _query = '';
  String _semester = 'All';

  @override
  Widget build(BuildContext context) {
    final asyncPayload = ref.watch(syllabusPayloadProvider);
    final tokens = context.surfaceTokens;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        title: const Text('AKTU Syllabus'),
        actions: [
          IconButton(
            tooltip: 'Open full PDF',
            onPressed: () {
              LloydHaptics.tap();
              context.push('/syllabus/pdf?page=0');
            },
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
        ],
      ),
      body: asyncPayload.when(
        loading: () => ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: const [
            SkeletonBlock(height: 50, radius: 14),
            SizedBox(height: 12),
            SkeletonBlock(height: 74, radius: 18),
            SizedBox(height: 10),
            SkeletonBlock(height: 74, radius: 18),
            SizedBox(height: 10),
            SkeletonBlock(height: 74, radius: 18),
          ],
        ),
        error: (_, _) => const EmptyStateCard(
          icon: Icons.error_outline_rounded,
          title: 'Syllabus unavailable',
          subtitle: 'Could not read the bundled syllabus file. You can still open the PDF.',
        ),
        data: (payload) {
          final filtered = payload.courses.where((c) {
            if (_semester != 'All' && !c.semesters.contains(_semester)) return false;
            if (_query.isEmpty) return true;
            return c.title.toLowerCase().contains(_query) ||
                c.code.toLowerCase().contains(_query) ||
                c.category.toLowerCase().contains(_query);
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      textInputAction: TextInputAction.search,
                      onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                      decoration: const InputDecoration(
                        hintText: 'Search course title or code…',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final sem in ['All', 'Semester 1', 'Semester 2'])
                          ChoiceChip(
                            label: Text(sem),
                            selected: _semester == sem,
                            onSelected: (_) {
                              LloydHaptics.selection();
                              setState(() => _semester = sem);
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyStateCard(
                        icon: Icons.menu_book_outlined,
                        title: 'No matching courses',
                        subtitle: 'Try another search query or open the full syllabus PDF.',
                        actionLabel: 'Open PDF',
                        onAction: () => context.push('/syllabus/pdf?page=0'),
                      )
                    : Scrollbar(
                        child: ListView(
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EdgeInsets.fromLTRB(
                            20,
                            4,
                            20,
                            BottomPadding.of(context, extra: 32),
                          ),
                          children: [
                            Material(
                              color: tokens.plate,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                                side: BorderSide(color: tokens.hairline),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  for (var i = 0; i < filtered.length; i++) ...[
                                    InkWell(
                                      onTap: () {
                                        LloydHaptics.tap();
                                        context.push('/syllabus/detail', extra: filtered[i]);
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    filtered[i].title,
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                                          color: tokens.ink,
                                                          fontWeight: FontWeight.w700,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    [
                                                      if (filtered[i].code.isNotEmpty) filtered[i].code,
                                                      if (filtered[i].credits.isNotEmpty)
                                                        '${filtered[i].credits} credits',
                                                      if (filtered[i].category.isNotEmpty) filtered[i].category,
                                                    ].join(' · '),
                                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                          color: tokens.inkMuted,
                                                          fontFeatures: const [FontFeature.tabularFigures()],
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Icon(Icons.chevron_right_rounded, size: 18, color: tokens.inkSubtle),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (i < filtered.length - 1)
                                      Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class SyllabusDetailView extends StatelessWidget {
  const SyllabusDetailView({super.key, required this.course});

  final SyllabusCourse course;

  @override
  Widget build(BuildContext context) {
    final pdfPage = SyllabusAssetService.getPdfPageForCourse(course.code, course.title);
    final tokens = context.surfaceTokens;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        title: Text(course.shortTitle.isNotEmpty ? course.shortTitle : course.title),
        actions: [
          IconButton(
            tooltip: 'Open in PDF viewer',
            onPressed: () {
              LloydHaptics.tap();
              context.push('/syllabus/pdf?page=$pdfPage');
            },
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
        ],
      ),
      body: Scrollbar(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            BottomPadding.of(context, extra: 32),
          ),
          children: [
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
                  Text(course.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: tokens.ink)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (course.code.isNotEmpty) _MetaPill(label: course.code),
                      if (course.credits.isNotEmpty) _MetaPill(label: '${course.credits} credits'),
                      if (course.type.isNotEmpty) _MetaPill(label: course.type),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () {
                      LloydHaptics.tap();
                      context.push('/syllabus/pdf?page=$pdfPage');
                    },
                    icon: const Icon(Icons.auto_stories_outlined, size: 17),
                    label: Text('Open PDF page ${pdfPage + 1}'),
                  ),
                ],
              ),
            ),
            if (course.units.isNotEmpty) ...[
              const SizedBox(height: 22),
              const SectionLabel(title: 'Units'),
              Material(
                color: tokens.plate,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                  side: BorderSide(color: tokens.hairline),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < course.units.length; i++) ...[
                      Theme(
                        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          title: Text(
                            'Unit ${course.units[i].unitNumber} · ${course.units[i].title}',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: tokens.ink),
                          ),
                          subtitle: course.units[i].weightage.isNotEmpty
                              ? Text(
                                  course.units[i].weightage,
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
                                )
                              : null,
                          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          children: [
                            for (final topic in course.units[i].topics)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 5),
                                  child: Text(
                                    '• $topic',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (i < course.units.length - 1)
                        Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                    ],
                  ],
                ),
              ),
            ],
            if (course.outcomes.isNotEmpty) ...[
              const SizedBox(height: 22),
              const SectionLabel(title: 'Course outcomes'),
              Material(
                color: tokens.plate,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                  side: BorderSide(color: tokens.hairline),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < course.outcomes.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 48,
                              child: Text(
                                course.outcomes[i].code,
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                      color: tokens.ink,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                course.outcomes[i].text,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (i < course.outcomes.length - 1)
                        Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                    ],
                  ],
                ),
              ),
            ],
            if (course.books.isNotEmpty) ...[
              const SizedBox(height: 22),
              const SectionLabel(title: 'Reference books'),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: tokens.plate,
                  borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                  border: Border.all(color: tokens.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: course.books
                      .map(
                        (b) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '• $b',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tokens.recessed,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tokens.hairline),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: tokens.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
      ),
    );
  }
}

/// Native tiled PDF viewer built on pdfrx.
class SyllabusPdfViewerView extends ConsumerStatefulWidget {
  const SyllabusPdfViewerView({super.key, this.initialPage = 0});

  final int initialPage;

  @override
  ConsumerState<SyllabusPdfViewerView> createState() => _SyllabusPdfViewerViewState();
}

class _SyllabusPdfViewerViewState extends ConsumerState<SyllabusPdfViewerView> {
  final PdfViewerController _controller = PdfViewerController();
  bool _sharing = false;

  void _showTocSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetCtx).size.height * 0.72),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text('Table of contents', style: Theme.of(sheetCtx).textTheme.titleLarge),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: SyllabusAssetService.toc.length,
                    itemBuilder: (context, index) {
                      final entry = SyllabusAssetService.toc[index];
                      return ListTile(
                        title: Text(entry.title),
                        trailing: Text('p. ${entry.page}'),
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          if (_controller.isReady) {
                            _controller.goToPage(pageNumber: entry.page);
                          }
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _sharePdf() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final file = await ref.read(syllabusAssetServiceProvider).ensureCachedPdf();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          subject: 'AKTU Syllabus 2026-27',
        ),
      );
    } on Exception catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Unable to open PDF externally: $e')));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final targetPage = (widget.initialPage + 1).clamp(1, 32);
    return Scaffold(
      appBar: AppBar(
        title: const Text('AKTU Syllabus PDF'),
        actions: [
          IconButton(
            tooltip: 'Table of contents',
            onPressed: _showTocSheet,
            icon: const Icon(Icons.list_alt_rounded),
          ),
          IconButton(
            tooltip: 'Share / open externally',
            onPressed: _sharing ? null : _sharePdf,
            icon: const Icon(Icons.open_in_new_rounded),
          ),
        ],
      ),
      body: PdfViewer.asset(
        SyllabusAssetService.pdfAssetPath,
        controller: _controller,
        initialPageNumber: targetPage,
        params: PdfViewerParams(
          loadingBannerBuilder: (_, bytesDownloaded, totalBytes) =>
              const Center(child: CircularProgressIndicator()),
          errorBannerBuilder: (_, error, _, _) => const EmptyStateCard(
            icon: Icons.broken_image_outlined,
            title: 'PDF could not be loaded',
            subtitle: 'Tap the external button in the top bar to open it in another app.',
          ),
        ),
      ),
    );
  }
}
