import 'smart_parser_service.dart';

class ParsedSmsItem {
  final String id;
  final String sender;
  final String body;
  final DateTime date;
  final ParsedTransactionDraft draft;
  bool selected;

  ParsedSmsItem({
    required this.id,
    required this.sender,
    required this.body,
    required this.date,
    required this.draft,
    this.selected = true,
  });
}

/// Pro on-device Bank & UPI SMS batch parser (Play-Protect safe — works via clipboard/paste
/// without requesting restricted READ_SMS permission).
class SmsImportService {
  SmsImportService._();
  static final SmsImportService instance = SmsImportService._();

  List<ParsedSmsItem> parseBatchSmsText(String rawText) {
    final blocks = rawText
        .split(RegExp(r'\r?\n+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final parsed = <ParsedSmsItem>[];
    final now = DateTime.now();

    for (int i = 0; i < blocks.length; i++) {
      final body = blocks[i];
      final lower = body.toLowerCase();
      if (lower.contains('otp') || lower.contains('one time password')) continue;
      if (!_looksFinancial(lower)) continue;

      final draft = SmartParserService.parse(body);
      if (draft.amount == null || draft.amount! <= 0) continue;

      parsed.add(
        ParsedSmsItem(
          id: '${now.millisecondsSinceEpoch}_$i',
          sender: 'Bank / UPI SMS',
          body: body,
          date: now,
          draft: draft,
        ),
      );
    }
    return parsed;
  }

  bool _looksFinancial(String lower) {
    return lower.contains('debited') ||
        lower.contains('credited') ||
        lower.contains('spent') ||
        lower.contains('withdrawn') ||
        lower.contains('received') ||
        lower.contains('paid') ||
        lower.contains('upi') ||
        lower.contains('rs') ||
        lower.contains('inr') ||
        lower.contains('₹');
  }
}
