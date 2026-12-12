import 'dart:convert';
import 'dart:io';
//import 'package:material_ui/material_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// Persisted accessibility controller for the Reporting module (M1):
// Dark/Light mode, High Contrast mode, and dynamic Text Scaling.
class ReportingAccessibility extends ChangeNotifier {
  static final ReportingAccessibility instance =
  ReportingAccessibility._internal();

  ReportingAccessibility._internal();

  bool _isDarkMode = false;
  bool _highContrast = false;
  double _textScale = 1.0;
  bool _loaded = false;

  bool get isDarkMode => _isDarkMode;
  bool get highContrast => _highContrast;
  double get textScale => _textScale;

  Future<File> _prefsFile() async {
    final dir = await getDatabasesPath();
    return File(p.join(dir, 'tarfix_accessibility_prefs.json'));
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = await _prefsFile();
      if (!await file.exists()) return;

      final raw = await file.readAsString();
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _isDarkMode = (map['is_dark_mode'] as bool?) ?? false;
      _highContrast = (map['high_contrast'] as bool?) ?? false;
      final savedScale = (map['text_scale'] as num?)?.toDouble() ?? 1.0;
      _textScale = savedScale.clamp(0.85, 1.35);
      notifyListeners();
    } catch (_) {
      // Fall back to default visual settings if local preference file cannot be read.
    }
  }

  Future<void> _save() async {
    try {
      final file = await _prefsFile();
      final payload = jsonEncode({
        'is_dark_mode': _isDarkMode,
        'high_contrast': _highContrast,
        'text_scale': _textScale,
      });
      await file.writeAsString(payload, flush: true);
    } catch (_) {
      // Keep in-memory settings even if disk write fails.
    }
  }

  Future<void> setDarkMode(bool value) async {
    if (_isDarkMode == value) return;
    _isDarkMode = value;
    notifyListeners();
    await _save();
  }

  Future<void> setHighContrast(bool value) async {
    if (_highContrast == value) return;
    _highContrast = value;
    notifyListeners();
    await _save();
  }

  Future<void> setTextScale(double value) async {
    final clamped = double.parse(value.clamp(0.85, 1.35).toStringAsFixed(2));
    if (_textScale == clamped) return;
    _textScale = clamped;
    notifyListeners();
    await _save();
  }

  Future<void> resetDefaults() async {
    _isDarkMode = false;
    _highContrast = false;
    _textScale = 1.0;
    notifyListeners();
    await _save();
  }

  ThemeData buildThemeData() {
    final brightness = _isDarkMode ? Brightness.dark : Brightness.light;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: ReportingTheme.buttonPrimary,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ReportingTheme.background,
      canvasColor: ReportingTheme.surface,
      cardColor: ReportingTheme.surface,
      dividerColor: ReportingTheme.border,
      appBarTheme: AppBarTheme(
        backgroundColor: ReportingTheme.surface,
        foregroundColor: ReportingTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ReportingTheme.surface,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: ReportingTheme.textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontSize: 14,
          color: ReportingTheme.textSecondary,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: ReportingTheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}

// Dynamic accessibility-aware color palette (Light, Dark, and High Contrast).
class ReportingTheme {
  static bool get _dark => ReportingAccessibility.instance.isDarkMode;
  static bool get _hc => ReportingAccessibility.instance.highContrast;

  static Color get background {
    if (_dark) return _hc ? const Color(0xFF000000) : const Color(0xFF0F172A);
    return _hc ? const Color(0xFFFFFFFF) : const Color(0xFFF5F7FB);
  }

  static Color get surface {
    if (_dark) return _hc ? const Color(0xFF121212) : const Color(0xFF1E293B);
    return Colors.white;
  }

  static Color get primary {
    if (_dark) return _hc ? const Color(0xFFA5B4FC) : const Color(0xFF818CF8);
    return _hc ? const Color(0xFF312E81) : const Color(0xFF4F46E5);
  }

  static Color get buttonPrimary {
    if (_dark) return const Color(0xFF4F46E5);
    return _hc ? const Color(0xFF312E81) : const Color(0xFF4F46E5);
  }

  static Color get primaryDark {
    if (_dark) return const Color(0xFFC7D2FE);
    return const Color(0xFF3730A3);
  }

  static Color get primarySoft {
    if (_dark) return _hc ? const Color(0xFF1E1B4B) : const Color(0xFF283552);
    return _hc ? const Color(0xFFE0E7FF) : const Color(0xFFEEF2FF);
  }

  static Color get heroStart =>
      _dark ? const Color(0xFF3730A3) : const Color(0xFF4F46E5);

  static Color get heroEnd =>
      _dark ? const Color(0xFF1E1B4B) : const Color(0xFF3730A3);

  static Color get border {
    if (_dark) return _hc ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    return _hc ? const Color(0xFF111827) : const Color(0xFFE5E7EB);
  }

  static double get borderWidth => _hc ? 1.6 : 1.0;

  static Color get textPrimary {
    if (_dark) return _hc ? Colors.white : const Color(0xFFF8FAFC);
    return _hc ? Colors.black : const Color(0xFF111827);
  }

  static Color get textSecondary {
    if (_dark) return _hc ? const Color(0xFFE2E8F0) : const Color(0xFF94A3B8);
    return _hc ? const Color(0xFF1F2937) : const Color(0xFF6B7280);
  }

  static Color get warningBg =>
      _dark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7);

  static Color get warningText =>
      _dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);

  static Color get errorBg =>
      _dark ? const Color(0xFF450A0A) : const Color(0xFFFEF2F2);

  static Color get errorBorder =>
      _dark ? const Color(0xFF991B1B) : const Color(0xFFFECACA);

  static Color get errorText =>
      _dark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B);
}

// Legacy static light constants preserved for backward compatibility while migrating sub-screens.
class ReportingColors {
  static const Color background = Color(0xFFF5F7FB);
  static const Color surface = Colors.white;
  static const Color primary = Color(0xFF4F46E5);
  static const Color primaryDark = Color(0xFF3730A3);
  static const Color primarySoft = Color(0xFFEEF2FF);
  static const Color border = Color(0xFFE5E7EB);
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color warningText = Color(0xFF92400E);
}

class ReportingUi {
  // Applies MaterialLocalizations, dynamic Dark/Light ThemeData, and TextScaler across M1 screens.
  static Widget withLocalizations(Widget child) {
    return ListenableBuilder(
      listenable: ReportingAccessibility.instance,
      builder: (context, _) {
        final prefs = ReportingAccessibility.instance;
        final mediaQuery = MediaQuery.maybeOf(context);
        final themedChild = Theme(
          data: prefs.buildThemeData(),
          child: child,
        );

        final scaledChild = mediaQuery != null
            ? MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(prefs.textScale),
            highContrast: prefs.highContrast,
          ),
          child: themedChild,
        )
            : themedChild;

        return Localizations(
          locale: const Locale('en', 'US'),
          delegates: const [
            DefaultMaterialLocalizations.delegate,
            DefaultWidgetsLocalizations.delegate,
          ],
          child: scaledChild,
        );
      },
    );
  }

  static String formatLabel(String raw) {
    return raw
        .split('_')
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  static Color statusColor(String status) {
    final isDark = ReportingAccessibility.instance.isDarkMode;
    switch (status.toLowerCase()) {
      case 'pending':
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      case 'in_progress':
        return isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
      case 'reopened':
        return isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);
      case 'resolved':
        return isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
      case 'closed':
        return isDark ? const Color(0xFF9CA3AF) : const Color(0xFF4B5563);
      case 'rejected':
      case 'cancelled':
        return isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
      default:
        return isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    }
  }

  static BoxDecoration cardDecoration({
    Color? color,
    Color? borderColor,
    double radius = 16,
  }) {
    final isDark = ReportingAccessibility.instance.isDarkMode;
    return BoxDecoration(
      color: color ?? ReportingTheme.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? ReportingTheme.border,
        width: ReportingTheme.borderWidth,
      ),
      boxShadow: isDark
          ? []
          : [
        BoxShadow(
          color: const Color(0xFF0F172A).withValues(alpha: 0.04),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  static Widget statusBadge(String status) {
    final color = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            formatLabel(status),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  static Widget pendingSyncBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: ReportingTheme.warningBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_upload_outlined,
            size: 13,
            color: ReportingTheme.warningText,
          ),
          const SizedBox(width: 4),
          Text(
            'Pending Sync',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: ReportingTheme.warningText,
            ),
          ),
        ],
      ),
    );
  }

  static Widget emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: ReportingTheme.primarySoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, size: 32, color: ReportingTheme.primary),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ReportingTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: ReportingTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}