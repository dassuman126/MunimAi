import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'smart_parser_service.dart';

class ScannedBillResult {
  final String imagePath;
  final String rawText;
  final ParsedTransactionDraft draft;

  const ScannedBillResult({
    required this.imagePath,
    required this.rawText,
    required this.draft,
  });
}

/// On-device ML Kit OCR service for Pro users to extract merchant, amount,
/// payment mode, and category from scanned bills & receipts.
class BillOcrService {
  BillOcrService._();
  static final BillOcrService instance = BillOcrService._();

  Future<ScannedBillResult?> scanBill(ImageSource source) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: source, imageQuality: 85);
    if (file == null) return null;

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final inputImage = InputImage.fromFilePath(file.path);
      final recognized = await recognizer.processImage(inputImage);
      final draft = SmartParserService.parseReceiptText(recognized.text);
      return ScannedBillResult(
        imagePath: file.path,
        rawText: recognized.text,
        draft: draft,
      );
    } finally {
      await recognizer.close();
    }
  }
}
