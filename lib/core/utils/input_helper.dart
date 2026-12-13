class InputHelper {
  static String? nullIfEmpty(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    return value.trim();
  }

  static String normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
  }

  static bool containsPhrase(String text, String phrase) {
    return phrase.isNotEmpty &&
        ' $text '.contains(' $phrase ');
  }   //add space around for exact text matching to avoid partial match
}