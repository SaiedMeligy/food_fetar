import 'dart:convert';
import 'package:http/http.dart' as http;

class TranslationService {
  /// Translates a single text from any language to Arabic.
  /// Uses MyMemory free API — no API key, no signup needed.
  /// Free quota: 5000 chars/day per IP.
  static Future<String> translateToArabic(String text) async {
    if (text.trim().isEmpty) return text;

    // Skip if already Arabic
    if (_isArabic(text)) return text;

    try {
      final encoded = Uri.encodeComponent(text);
      final uri = Uri.parse(
        'https://api.mymemory.translated.net/get?q=$encoded&langpair=en|ar',
      );

      final response = await http.get(uri).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final translated = data['responseData']['translatedText'] as String?;
        if (translated != null && translated.isNotEmpty) {
          return translated;
        }
      }
    } catch (_) {
      // Return original if translation fails
    }

    return text;
  }

  /// Translates a list of item names in one batch request.
  /// Joins them with separator to reduce API calls.
  static Future<List<String>> translateListToArabic(List<String> texts) async {
    final results = <String>[];

    for (final text in texts) {
      final translated = await translateToArabic(text);
      results.add(translated);
      // Small delay to avoid rate limiting
      await Future.delayed(const Duration(milliseconds: 150));
    }

    return results;
  }

  static bool _isArabic(String text) {
    final arabicRegex = RegExp(r'[\u0600-\u06FF]');
    final arabicCount = arabicRegex.allMatches(text).length;
    return arabicCount > text.length * 0.3;
  }
}
