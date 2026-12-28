import 'dart:async';
import 'dart:typed_data';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import 'erp_api_service.dart';

/// Hardened receipt printing service:
/// - Streams raw PDF bytes straight to the OS print sheet (zero WebView).
/// - Sanitizes HTML receipts using a strict DOM allowlist parser (`package:html`).
/// - Wraps Printing.convertHtml() in a strict 15s timeout to prevent Android 13+ hangs.
class ReceiptPrintService {
  static const Duration htmlConvertTimeout = Duration(seconds: 15);
  static const String erpBaseUrl = 'https://erp.lloydcollege.in';

  static const Set<String> _allowedTags = {
    'div', 'span', 'p', 'br', 'hr',
    'b', 'strong', 'i', 'em', 'u', 'small', 'sub', 'sup',
    'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
    'ul', 'ol', 'li',
    'table', 'thead', 'tbody', 'tfoot', 'tr', 'th', 'td', 'caption', 'colgroup', 'col',
    'img', 'a', 'center', 'font',
  };

  static const Set<String> _droppedSubtreeTags = {
    'script', 'iframe', 'object', 'embed', 'style', 'svg', 'math',
    'form', 'input', 'button', 'textarea', 'select', 'noscript', 'template',
    'base', 'meta', 'link', 'title', 'head',
  };

  static const Set<String> _allowedAttrs = {
    'colspan', 'rowspan', 'align', 'valign', 'width', 'height',
    'cellpadding', 'cellspacing', 'border', 'class', 'id', 'style', 'alt', 'color', 'size', 'face',
  };

  Future<void> printReceipt({
    required ReceiptPrintPayload payload,
    required String receiptNo,
  }) async {
    final safeName = receiptNo.trim().isEmpty
        ? 'Fee_Receipt.pdf'
        : 'Fee_Receipt_${receiptNo.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}.pdf';

    if (payload.isPdf && payload.pdfBytes != null && payload.pdfBytes!.isNotEmpty) {
      await Printing.layoutPdf(
        name: safeName,
        format: PdfPageFormat.a4,
        onLayout: (_) async => payload.pdfBytes!,
      );
      return;
    }

    final rawHtml = payload.html ?? '';
    if (rawHtml.trim().isEmpty) {
      throw const ErpException('Receipt content is empty.', kind: ErpErrorKind.parse);
    }

    final sanitized = sanitizeReceiptHtml(rawHtml);
    final wrapped = '''
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<style>
  @page { size: A4; margin: 12mm; }
  body { font-family: sans-serif; color: #1f2937; margin: 0; padding: 0; }
  table { border-collapse: collapse; width: 100%; }
  img { max-width: 100%; height: auto; }
</style>
</head>
<body>$sanitized</body>
</html>
''';

    Uint8List pdfBytes;
    try {
      pdfBytes = await Printing.convertHtml(
        format: PdfPageFormat.a4,
        baseUrl: erpBaseUrl,
        html: wrapped,
      ).timeout(htmlConvertTimeout);
    } on TimeoutException {
      throw const ErpException(
        'Receipt rendering timed out. Try again or download directly from the ERP portal.',
        kind: ErpErrorKind.server,
      );
    }

    await Printing.layoutPdf(
      name: safeName,
      format: PdfPageFormat.a4,
      onLayout: (_) async => pdfBytes,
    );
  }

  /// Strict DOM allowlist sanitizer: drops scripts, active/embedding/metadata elements,
  /// event handlers, CSS url()/@import, protocol-relative URLs, and non-ERP image hosts.
  static String sanitizeReceiptHtml(String html) {
    final fragment = html_parser.parseFragment(html);
    _sanitizeNode(fragment);
    return fragment.outerHtml;
  }

  static void _sanitizeNode(dom.Node parent) {
    final children = parent.nodes.toList(growable: false);
    for (final child in children) {
      if (child is dom.Comment || child is dom.DocumentType) {
        child.remove();
        continue;
      }
      if (child is dom.Element) {
        final tag = (child.localName ?? '').toLowerCase();
        if (_droppedSubtreeTags.contains(tag)) {
          child.remove();
          continue;
        }
        if (!_allowedTags.contains(tag)) {
          // Unwrap unknown benign layout wrappers safely after sanitizing descendants.
          _sanitizeNode(child);
          final grandChildren = child.nodes.toList(growable: false);
          for (final gc in grandChildren) {
            parent.insertBefore(gc, child);
          }
          child.remove();
          continue;
        }

        final attrKeys = child.attributes.keys.toList(growable: false);
        for (final rawKey in attrKeys) {
          final key = rawKey.toString().toLowerCase();
          final value = (child.attributes[rawKey] ?? '').trim();

          if (key.startsWith('on')) {
            child.attributes.remove(rawKey);
            continue;
          }
          if (tag == 'img' && key == 'src') {
            if (!_isAllowedImageSrc(value)) {
              child.attributes.remove(rawKey);
            }
            continue;
          }
          if (tag == 'a' && key == 'href') {
            if (!_isAllowedErpUrl(value)) {
              child.attributes.remove(rawKey);
            }
            continue;
          }
          if (key == 'style') {
            final safeStyle = _sanitizeInlineStyle(value);
            if (safeStyle.isEmpty) {
              child.attributes.remove(rawKey);
            } else {
              child.attributes[rawKey] = safeStyle;
            }
            continue;
          }
          if (!_allowedAttrs.contains(key)) {
            child.attributes.remove(rawKey);
          }
        }
        _sanitizeNode(child);
      }
    }
  }

  static bool _isAllowedErpUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    // Block protocol-relative URLs (//evil.example/...) and backslashes.
    if (trimmed.startsWith('//') || trimmed.contains('\\')) return false;
    if (trimmed.startsWith('/')) return true;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    return uri.scheme.toLowerCase() == 'https' &&
        uri.host.toLowerCase() == 'erp.lloydcollege.in' &&
        uri.hasAuthority &&
        uri.userInfo.isEmpty;
  }

  static bool _isAllowedImageSrc(String raw) {
    final trimmed = raw.trim();
    final lower = trimmed.toLowerCase();
    if (RegExp(r'^data:image/(png|jpeg|jpg|webp|gif);base64,[a-z0-9+/=\s]+$').hasMatch(lower)) {
      return true;
    }
    return _isAllowedErpUrl(trimmed);
  }

  static String _sanitizeInlineStyle(String style) {
    final lower = style.toLowerCase();
    if (lower.contains('url(') ||
        lower.contains('@import') ||
        lower.contains('expression(') ||
        lower.contains('javascript:') ||
        lower.contains('vbscript:') ||
        lower.contains('behavior:')) {
      return '';
    }
    return style;
  }
}
