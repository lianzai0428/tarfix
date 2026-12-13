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
    final brightness =
    _isDarkMode ? Brightness.dark : Brightness.light;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: ReportingTheme.brand,
      brightness: brightness,
    ).copyWith(
      primary: ReportingTheme.primary,

      onPrimary: _isDarkMode
          ? const Color(0xFF003642)
          : Colors.white,

      secondary: ReportingTheme.accent,
      onSecondary: Colors.black,

      primaryContainer: ReportingTheme.primarySoft,
      onPrimaryContainer: ReportingTheme.primary,

      surface: ReportingTheme.surface,
      onSurface: ReportingTheme.textPrimary,
      onSurfaceVariant: ReportingTheme.textSecondary,

      outline: ReportingTheme.border,
    );

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: ReportingTheme.border,
        width: ReportingTheme.borderWidth,
      ),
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
        backgroundColor: _isDarkMode
            ? ReportingTheme.surface
            : ReportingTheme.brand,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),

      cardTheme: CardThemeData(
        color: ReportingTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: ReportingTheme.border,
            width: ReportingTheme.borderWidth,
          ),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: buttonShape,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          minimumSize: const Size(0, 48),
          elevation: 0,
          shape: buttonShape,
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: buttonShape,
          side: BorderSide(
            color: colorScheme.primary,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ReportingTheme.surface,
        border: inputBorder,
        enabledBorder: inputBorder,

        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: colorScheme.primary,
            width: 2,
          ),
        ),

        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: ReportingTheme.surface,
        indicatorColor: ReportingTheme.primarySoft,
        elevation: 0,
      ),

      drawerTheme: DrawerThemeData(
        backgroundColor: ReportingTheme.surface,
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 2,
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: ReportingTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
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

  static const Color brand = Color(0xFF01546A);
  static const Color accent = Color(0xFFF4C542);

  static Color get background {
    if (_dark) {
      return _hc
          ? Colors.black
          : const Color(0xFF101D24);
    }

    return _hc
        ? Colors.white
        : const Color(0xFFF5F7FA);
  }

  static Color get surface {
    if (_dark) {
      return _hc
          ? const Color(0xFF121212)
          : const Color(0xFF1D303A);
    }

    return Colors.white;
  }

  static Color get primary {
    if (_dark) {
      return _hc
          ? const Color(0xFFB5F1FF)
          : const Color(0xFF82D2E3);
    }

    return _hc
        ? const Color(0xFF003642)
        : brand;
  }

  static Color get buttonPrimary =>
      _hc ? const Color(0xFF003642) : brand;

  static Color get primaryDark =>
      _dark
          ? const Color(0xFFB5F1FF)
          : const Color(0xFF003642);

  static Color get primarySoft =>
      _dark
          ? const Color(0xFF173D49)
          : const Color(0xFFE0F2F5);

  static Color get heroStart => brand;

  static Color get heroEnd =>
      const Color(0xFF003642);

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
    final prefs = ReportingAccessibility.instance;
    final dark = prefs.isDarkMode;
    if (prefs.highContrast) {
      return dark ? Colors.white : Colors.black;
    }
    switch (status.toLowerCase()) {
      case 'pending':
      case 'awaiting_verification':
      case 'under_maintenance':
      case 'fair':
      case 'partially_completed':
      case 'replacement_required':
        return dark
            ? const Color(0xFFFBBF24)
            : const Color(0xFF92400E);
      case 'assigned':
      case 'in_progress':
      case 'scheduled':
      case 'registered':
        return dark
            ? const Color(0xFF93C5FD)
            : const Color(0xFF1D4ED8);
      case 'resolved':
      case 'completed':
      case 'active':
      case 'good':
      case 'ongoing':
        return dark
            ? const Color(0xFF86EFAC)
            : const Color(0xFF166534);
      case 'reopened':
        return dark
            ? const Color(0xFFC4B5FD)
            : const Color(0xFF6D28D9);
      case 'high':
      case 'overdue':
      case 'rejected':
      case 'cancelled':
      case 'poor':
      case 'unable_to_complete':
        return dark
            ? const Color(0xFFFCA5A5)
            : const Color(0xFFB91C1C);
      default:
        return dark
            ? const Color(0xFFCBD5E1)
            : const Color(0xFF475569);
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
          Flexible(
            child: Text(
              formatLabel(status),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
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

  static Widget sectionCard(
      BuildContext context, {
        required String title,
        required IconData icon,
        required List<Widget> children,
      }) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary, size: 20,),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold,),),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  static Widget detailField(
      BuildContext context,
      String label,
      String value,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant,),
          ),
          const SizedBox(height: 4),
          Text(value, style: theme.textTheme.bodyMedium,),
        ],
      ),
    );
  }

  static Widget buttonContent({
    required bool loading,
    required String label,
    String loadingLabel = 'Please wait...',
  }) {
    if (!loading) {
      return Text(label);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(child: Text(loadingLabel),),
      ],
    );
  }

  static Widget errorBanner(
      BuildContext context,
      String message,
  ) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline,
            color: colors.onErrorContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: colors.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}