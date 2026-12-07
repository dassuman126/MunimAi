import 'dart:convert';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import '../../domain/models/finance_models.dart';
import 'accountant_engine.dart';
import 'smart_parser_service.dart';

class BankProfile {
  final String code;
  final String name;
  final bool isNationalized;

  const BankProfile({
    required this.code,
    required this.name,
    this.isNationalized = true,
  });
}

class ParsedStatementRow {
  final DateTime date;
  final String narration;
  final double amount;
  final TransactionType type;
  final String categoryId;
  final PaymentMode paymentMode;
  final String merchant;
  final bool isTransfer;
  final bool isDuplicateInLedger;
  bool selected;

  ParsedStatementRow({
    required this.date,
    required this.narration,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.paymentMode,
    required this.merchant,
    this.isTransfer = false,
    this.isDuplicateInLedger = false,
    this.selected = true,
  });
}

class BankStatementImportResult {
  final String fileName;
  final String detectedBank;
  final List<ParsedStatementRow> rows;

  const BankStatementImportResult({
    required this.fileName,
    required this.detectedBank,
    required this.rows,
  });
}

/// Supports Excel (.xlsx) and CSV statements from all 12 Indian Nationalized (PSU) Banks
/// as well as major private banks and generic bank statement formats.
class BankStatementImportService {
  BankStatementImportService._();
  static final BankStatementImportService instance = BankStatementImportService._();

  static const List<BankProfile> supportedBanks = [
    BankProfile(code: 'AUTO', name: 'Auto-Detect Any Bank'),
    BankProfile(code: 'SBI', name: 'State Bank of India (SBI)'),
    BankProfile(code: 'PNB', name: 'Punjab National Bank (PNB)'),
    BankProfile(code: 'BOB', name: 'Bank of Baroda (BoB)'),
    BankProfile(code: 'CANARA', name: 'Canara Bank'),
    BankProfile(code: 'UNION', name: 'Union Bank of India'),
    BankProfile(code: 'BOI', name: 'Bank of India (BoI)'),
    BankProfile(code: 'INDIAN', name: 'Indian Bank'),
    BankProfile(code: 'CBI', name: 'Central Bank of India'),
    BankProfile(code: 'IOB', name: 'Indian Overseas Bank (IOB)'),
    BankProfile(code: 'UCO', name: 'UCO Bank'),
    BankProfile(code: 'BOM', name: 'Bank of Maharashtra'),
    BankProfile(code: 'PSB', name: 'Punjab & Sind Bank'),
    BankProfile(code: 'HDFC', name: 'HDFC Bank', isNationalized: false),
    BankProfile(code: 'ICICI', name: 'ICICI Bank', isNationalized: false),
    BankProfile(code: 'AXIS', name: 'Axis Bank', isNationalized: false),
    BankProfile(code: 'KOTAK', name: 'Kotak Mahindra Bank', isNationalized: false),
  ];

  Future<BankStatementImportResult?> pickAndParse({
    String bankCode = 'AUTO',
    Map<String, String> learnedRules = const {},
    List<TransactionItem> existingTransactions = const [],
    bool allowPdf = false,
  }) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowPdf ? ['xlsx', 'csv', 'txt', 'pdf'] : ['xlsx', 'csv', 'txt'],
    );
    if (picked == null || picked.files.isEmpty) return null;
    final file = picked.files.first;
    final path = file.path;
    if (path == null) return null;

    final bytes = await File(path).readAsBytes();
    final ext = (file.extension ?? '').toLowerCase();
    return parseBytes(
      bytes: bytes,
      fileName: file.name,
      extension: ext,
      bankCode: bankCode,
      learnedRules: learnedRules,
      existingTransactions: existingTransactions,
    );
  }

  BankStatementImportResult parseBytes({
    required List<int> bytes,
    required String fileName,
    required String extension,
    String bankCode = 'AUTO',
    Map<String, String> learnedRules = const {},
    List<TransactionItem> existingTransactions = const [],
  }) {
    if (extension == 'pdf') {
      return _parsePdfStatement(
        bytes: bytes,
        fileName: fileName,
        bankCode: bankCode,
        learnedRules: learnedRules,
        existingTransactions: existingTransactions,
      );
    }
    List<List<dynamic>> grid;
    if (extension == 'xlsx') {
      final excel = Excel.decodeBytes(bytes);
      if (excel.tables.isEmpty) {
        throw Exception('Excel workbook contains no sheets.');
      }
      final sheet = excel.tables.values.first;
      grid = sheet.rows
          .map((r) => r.map((cell) => cell?.value?.toString() ?? '').toList())
          .toList();
    } else {
      final content = utf8.decode(bytes, allowMalformed: true).replaceAll('\r\n', '\n').replaceAll('\r', '\n');
      final delimiter = _detectDelimiter(content);
      grid = CsvToListConverter(
        fieldDelimiter: delimiter,
        eol: '\n',
        shouldParseNumbers: false,
        allowInvalid: true,
      ).convert(content);
    }

    if (grid.isEmpty) {
      throw Exception('The statement file is empty.');
    }

    final detectedBank = bankCode == 'AUTO'
        ? _detectBankName(grid, fileName)
        : supportedBanks
            .firstWhere(
              (b) => b.code == bankCode,
              orElse: () => supportedBanks.first,
            )
            .name;

    final headerMatch = _locateHeaderColumns(grid);
    if (headerMatch == null) {
      throw Exception(
        'Could not locate Date / Particulars / Debit / Credit columns. Export your bank statement as .xlsx or .csv.',
      );
    }

    final parsedRows = <ParsedStatementRow>[];
    for (int r = headerMatch.headerRowIndex + 1; r < grid.length; r++) {
      final row = grid[r];
      if (row.every((c) => c.toString().trim().isEmpty)) continue;

      final dateStr = _cellAt(row, headerMatch.dateCol);
      final date = _parseFlexibleDate(dateStr);
      if (date == null) continue;

      final narration = _cellAt(row, headerMatch.descCol);
      if (narration.toLowerCase().contains('opening balance') ||
          narration.toLowerCase().contains('closing balance')) {
        continue;
      }

      double debit = headerMatch.debitCol != null
          ? _parseAmount(_cellAt(row, headerMatch.debitCol!))
          : 0;
      double credit = headerMatch.creditCol != null
          ? _parseAmount(_cellAt(row, headerMatch.creditCol!))
          : 0;

      // Support single Amount + Dr/Cr indicator column (common in BoI, IOB, UCO, ICICI)
      if (debit == 0 && credit == 0 && headerMatch.amountCol != null) {
        final rawAmt = _cellAt(row, headerMatch.amountCol!);
        final amt = _parseAmount(rawAmt);
        if (amt > 0) {
          final drCr = headerMatch.typeCol != null
              ? _cellAt(row, headerMatch.typeCol!).toLowerCase()
              : rawAmt.toLowerCase();
          if (drCr.contains('cr') || drCr.contains('credit') || rawAmt.trim().startsWith('+')) {
            credit = amt;
          } else {
            debit = amt;
          }
        }
      }

      if (debit <= 0 && credit <= 0) continue;
      final isIncome = credit > debit;
      final amount = isIncome ? credit : debit;

      final draft = SmartParserService.parse(
        '$narration ${isIncome ? 'credited' : 'debited'} $amount',
        learnedRules: learnedRules,
      );
      final mode = _detectPaymentModeFromNarration(narration);
      final merchant = _cleanMerchantFromNarration(narration, draft.merchant);
      final isTransfer = _looksLikeStatementTransfer(narration);
      final isDup = _existsInLedger(
        existingTransactions: existingTransactions,
        date: date,
        amount: amount,
        type: isIncome ? TransactionType.income : TransactionType.expense,
      );

      parsedRows.add(
        ParsedStatementRow(
          date: date,
          narration: narration.isEmpty ? merchant : narration,
          amount: amount,
          type: isIncome ? TransactionType.income : TransactionType.expense,
          categoryId: draft.categoryId,
          paymentMode: mode,
          merchant: merchant,
          isTransfer: isTransfer,
          isDuplicateInLedger: isDup,
          selected: !isDup,
        ),
      );
    }

    return BankStatementImportResult(
      fileName: fileName,
      detectedBank: detectedBank,
      rows: parsedRows,
    );
  }

  String _detectDelimiter(String sample) {
    final firstLines = sample.split('\n').take(15).join('\n');
    final commas = ','.allMatches(firstLines).length;
    final tabs = '\t'.allMatches(firstLines).length;
    final semis = ';'.allMatches(firstLines).length;
    if (tabs > commas && tabs > semis) return '\t';
    if (semis > commas) return ';';
    return ',';
  }

  String _detectBankName(List<List<dynamic>> grid, String fileName) {
    final headerText = [
      fileName,
      ...grid.take(15).map((r) => r.join(' ')),
    ].join(' ').toLowerCase();

    const bankCues = {
      'state bank': 'State Bank of India (SBI)',
      'sbi': 'State Bank of India (SBI)',
      'punjab national': 'Punjab National Bank (PNB)',
      'pnb': 'Punjab National Bank (PNB)',
      'bank of baroda': 'Bank of Baroda (BoB)',
      'baroda': 'Bank of Baroda (BoB)',
      'canara': 'Canara Bank',
      'union bank': 'Union Bank of India',
      'bank of india': 'Bank of India (BoI)',
      'indian bank': 'Indian Bank',
      'central bank': 'Central Bank of India',
      'indian overseas': 'Indian Overseas Bank (IOB)',
      'iob': 'Indian Overseas Bank (IOB)',
      'uco bank': 'UCO Bank',
      'maharashtra': 'Bank of Maharashtra',
      'punjab & sind': 'Punjab & Sind Bank',
      'punjab and sind': 'Punjab & Sind Bank',
      'hdfc': 'HDFC Bank',
      'icici': 'ICICI Bank',
      'axis': 'Axis Bank',
      'kotak': 'Kotak Mahindra Bank',
    };

    for (final e in bankCues.entries) {
      if (headerText.contains(e.key)) return e.value;
    }
    return 'Indian Bank Statement';
  }

  _StatementColumns? _locateHeaderColumns(List<List<dynamic>> grid) {
    final limit = grid.length < 40 ? grid.length : 40;
    for (int r = 0; r < limit; r++) {
      final row = grid[r].map((c) => c.toString().trim().toLowerCase()).toList();
      int? dateCol;
      int? descCol;
      int? debitCol;
      int? creditCol;
      int? amountCol;
      int? typeCol;

      for (int c = 0; c < row.length; c++) {
        final cell = row[c];
        if (cell.isEmpty) continue;
        if (dateCol == null &&
            (cell.contains('txn date') ||
                cell.contains('tran date') ||
                cell.contains('transaction date') ||
                cell == 'date' ||
                cell.contains('value date') ||
                cell.contains('post date'))) {
          dateCol = c;
        } else if (descCol == null &&
            (cell.contains('narration') ||
                cell.contains('particular') ||
                cell.contains('description') ||
                cell.contains('remark') ||
                cell.contains('details'))) {
          descCol = c;
        } else if (debitCol == null &&
            (cell.contains('debit') ||
                cell.contains('withdrawal') ||
                cell == 'dr' ||
                cell.contains('dr amt') ||
                cell.contains('paid out'))) {
          debitCol = c;
        } else if (creditCol == null &&
            (cell.contains('credit') ||
                cell.contains('deposit') ||
                cell == 'cr' ||
                cell.contains('cr amt') ||
                cell.contains('paid in'))) {
          creditCol = c;
        } else if (amountCol == null &&
            (cell == 'amount' ||
                cell.contains('txn amount') ||
                cell.contains('transaction amount'))) {
          amountCol = c;
        } else if (typeCol == null &&
            (cell == 'dr/cr' ||
                cell == 'cr/dr' ||
                cell == 'type' ||
                cell.contains('dr / cr'))) {
          typeCol = c;
        }
      }

      if (dateCol != null &&
          (debitCol != null || creditCol != null || amountCol != null)) {
        return _StatementColumns(
          headerRowIndex: r,
          dateCol: dateCol,
          descCol: descCol ?? (dateCol + 1),
          debitCol: debitCol,
          creditCol: creditCol,
          amountCol: amountCol,
          typeCol: typeCol,
        );
      }
    }
    return null;
  }

  String _cellAt(List<dynamic> row, int col) {
    if (col < 0 || col >= row.length) return '';
    return row[col]?.toString().trim() ?? '';
  }

  double _parseAmount(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'(rs\.?|inr|₹|,|\s|dr|cr|\+)', caseSensitive: false), '')
        .replaceAll('(', '-')
        .replaceAll(')', '')
        .trim();
    if (cleaned.isEmpty || cleaned == '-' || cleaned == '0' || cleaned == '0.00') {
      return 0;
    }
    final val = double.tryParse(cleaned);
    return val == null ? 0 : val.abs();
  }

  DateTime? _parseFlexibleDate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;

    // ISO DateTime string (from excel package DateCellValue.toString())
    final iso = DateTime.tryParse(s);
    if (iso != null) return iso;

    // Numeric Excel serial date
    final serial = double.tryParse(s);
    if (serial != null && serial > 30000 && serial < 70000) {
      return DateTime(1899, 12, 30).add(Duration(days: serial.floor()));
    }

    // dd/MM/yyyy or dd-MM-yyyy or dd/MM/yy
    final dmy = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})').firstMatch(s);
    if (dmy != null) {
      final d = int.parse(dmy.group(1)!);
      final m = int.parse(dmy.group(2)!);
      var y = int.parse(dmy.group(3)!);
      if (y < 100) y += 2000;
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }

    // dd-MMM-yyyy or dd MMM yyyy (e.g. 02-Dec-2026)
    final dMonY = RegExp(r'^(\d{1,2})[\s\-/]([A-Za-z]{3})[\s\-/](\d{2,4})').firstMatch(s);
    if (dMonY != null) {
      const months = {
        'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
        'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
      };
      final d = int.parse(dMonY.group(1)!);
      final m = months[dMonY.group(2)!.toLowerCase()];
      var y = int.parse(dMonY.group(3)!);
      if (y < 100) y += 2000;
      if (m != null) return DateTime(y, m, d);
    }

    return null;
  }

  PaymentMode _detectPaymentModeFromNarration(String narration) {
    final lower = narration.toLowerCase();
    if (lower.contains('upi') || lower.contains('gpay') || lower.contains('phonepe') || lower.contains('paytm')) {
      return PaymentMode.upi;
    }
    if (lower.contains('pos') || lower.contains('card') || lower.contains('visa') || lower.contains('rupay') || lower.contains('mastercard')) {
      return PaymentMode.card;
    }
    if (lower.contains('cash') || lower.contains('atm')) {
      return PaymentMode.cash;
    }
    return PaymentMode.bank;
  }

  String _cleanMerchantFromNarration(String narration, String fallback) {
    // Handle common UPI/SBI/PNB narration patterns: UPI/123456/SWIGGY/okicici
    final parts = narration
        .split(RegExp(r'[/|\-]'))
        .map((e) => e.trim())
        .where((e) => e.length >= 3 && !RegExp(r'^\d+$').hasMatch(e))
        .toList();
    for (final p in parts) {
      final low = p.toLowerCase();
      if (low == 'upi' || low == 'neft' || low == 'imps' || low == 'rtgs' || low == 'pos' || low == 'wdl') {
        continue;
      }
      return p.length > 28 ? p.substring(0, 28) : p;
    }
    return fallback;
  }

  bool _looksLikeStatementTransfer(String narration) {
    final l = narration.toLowerCase();
    return l.contains('self transfer') ||
        l.contains('own account') ||
        l.contains('credit card bill') ||
        l.contains('cc payment') ||
        l.contains('card payment');
  }

  bool _existsInLedger({
    required List<TransactionItem> existingTransactions,
    required DateTime date,
    required double amount,
    required TransactionType type,
  }) {
    return existingTransactions.any((t) =>
        t.type == type &&
        (t.amount - amount).abs() < 0.01 &&
        t.date.difference(date).inDays.abs() <= 1);
  }

  /// Pure-Dart digital PDF bank statement parser (extracts text streams & FlateDecode blocks).
  BankStatementImportResult _parsePdfStatement({
    required List<int> bytes,
    required String fileName,
    required String bankCode,
    required Map<String, String> learnedRules,
    required List<TransactionItem> existingTransactions,
  }) {
    final rawLatin = latin1.decode(bytes, allowInvalid: true);
    final extracted = StringBuffer();

    // Extract uncompressed & zlib-compressed PDF stream blocks
    final streamRegex = RegExp(r'stream\r?\n([\s\S]*?)\r?\nendstream');
    for (final m in streamRegex.allMatches(rawLatin)) {
      final chunk = m.group(1) ?? '';
      String decoded = chunk;
      try {
        final rawBytes = latin1.encode(chunk);
        final unzipped = zlib.decode(rawBytes);
        decoded = latin1.decode(unzipped, allowInvalid: true);
      } catch (_) {}

      final textMatches = RegExp(r'\(([^()]{1,120})\)').allMatches(decoded);
      for (final tm in textMatches) {
        extracted.write(tm.group(1));
        extracted.write(' ');
      }
      extracted.writeln();
    }

    final textLines = extracted
        .toString()
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final rows = <ParsedStatementRow>[];
    final lineDateRegex = RegExp(r'^(\d{1,2}[/\-.]\d{1,2}[/\-.]\d{2,4})');
    final amtRegex = RegExp(r'([0-9]{1,3}(?:,[0-9]{2,3})+|[0-9]+\.[0-9]{2})');

    for (final line in textLines) {
      final dm = lineDateRegex.firstMatch(line);
      if (dm == null) continue;
      final date = _parseFlexibleDate(dm.group(1)!);
      if (date == null) continue;

      final nums = amtRegex
          .allMatches(line.substring(dm.end))
          .map((m) => _parseAmount(m.group(1)!))
          .where((v) => v > 0)
          .toList();
      if (nums.isEmpty) continue;

      final amount = nums.first;
      final lower = line.toLowerCase();
      final isIncome = lower.contains(' cr') ||
          lower.contains('credit') ||
          lower.contains('deposit') ||
          lower.contains('salary');
      final draft = SmartParserService.parse(
        '$line ${isIncome ? 'credited' : 'debited'} $amount',
        learnedRules: learnedRules,
      );
      final isDup = _existsInLedger(
        existingTransactions: existingTransactions,
        date: date,
        amount: amount,
        type: isIncome ? TransactionType.income : TransactionType.expense,
      );
      rows.add(
        ParsedStatementRow(
          date: date,
          narration: line,
          amount: amount,
          type: isIncome ? TransactionType.income : TransactionType.expense,
          categoryId: draft.categoryId,
          paymentMode: _detectPaymentModeFromNarration(line),
          merchant: _cleanMerchantFromNarration(line, draft.merchant),
          isTransfer: AccountantEngine.looksLikeTransfer(
            TransactionItem(
              id: '',
              amount: amount,
              type: isIncome ? TransactionType.income : TransactionType.expense,
              categoryId: draft.categoryId,
              accountId: '',
              note: line,
              merchant: draft.merchant,
              date: date,
              paymentMode: PaymentMode.bank,
              createdAt: date,
            ),
          ),
          isDuplicateInLedger: isDup,
          selected: !isDup,
        ),
      );
    }

    if (rows.isEmpty) {
      throw Exception(
        'Could not extract rows from this PDF (it may be scanned or password-protected). Export as Excel (.xlsx) or CSV, or use Pro Bill Scan.',
      );
    }

    return BankStatementImportResult(
      fileName: fileName,
      detectedBank: bankCode == 'AUTO'
          ? _detectBankName([textLines.take(15).toList()], fileName)
          : bankCode,
      rows: rows,
    );
  }
}

class _StatementColumns {
  final int headerRowIndex;
  final int dateCol;
  final int descCol;
  final int? debitCol;
  final int? creditCol;
  final int? amountCol;
  final int? typeCol;

  const _StatementColumns({
    required this.headerRowIndex,
    required this.dateCol,
    required this.descCol,
    this.debitCol,
    this.creditCol,
    this.amountCol,
    this.typeCol,
  });
}
