import 'package:material_ui/material_ui.dart';
import 'package:tarfix/features/reporting/widgets/reporting_ui.dart';

// Accessibility settings screen for Dark/Light theme, High Contrast, and Text Size scaling.
class AccessibilitySettingsScreen extends StatelessWidget {
  const AccessibilitySettingsScreen({super.key});

  String _scaleLabel(double scale) {
    if (scale <= 0.90) return 'Small';
    if (scale <= 1.05) return 'Default';
    if (scale <= 1.20) return 'Large';
    return 'Extra Large';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ReportingAccessibility.instance,
      builder: (context, _) {
        final prefs = ReportingAccessibility.instance;
        final percent = (prefs.textScale * 100).round();

        return ReportingUi.withLocalizations(
          Scaffold(
            backgroundColor: ReportingTheme.background,
            appBar: AppBar(
              backgroundColor: ReportingTheme.surface,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              title: Text(
                'Display & Accessibility',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ReportingTheme.textPrimary,
                ),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Container(height: 1, color: ReportingTheme.border),
              ),
            ),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Live Preview Card
                Text(
                  'LIVE PREVIEW',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: ReportingTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  decoration: ReportingUi.cardDecoration(radius: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            width: 4,
                            color: ReportingUi.statusColor('in_progress'),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: ReportingTheme.background,
                                          borderRadius:
                                          BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'RPT-20261210-DEMO',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: ReportingTheme.textSecondary,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      ReportingUi.statusBadge('in_progress'),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Air conditioner not cooling in Lecture Hall',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: ReportingTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 15,
                                        color: ReportingTheme.textSecondary,
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          'Block B > Level 1 > Room B102',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: ReportingTheme.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                // Theme & Contrast Card
                Text(
                  'APPEARANCE & CONTRAST',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: ReportingTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: ReportingUi.cardDecoration(radius: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Theme Mode',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: ReportingTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildThemeOptionCard(
                              icon: Icons.light_mode_rounded,
                              label: 'Light Mode',
                              selected: !prefs.isDarkMode,
                              onTap: () => prefs.setDarkMode(false),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildThemeOptionCard(
                              icon: Icons.dark_mode_rounded,
                              label: 'Dark Mode',
                              selected: prefs.isDarkMode,
                              onTap: () => prefs.setDarkMode(true),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Divider(height: 1, color: ReportingTheme.border),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: ReportingTheme.primarySoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.contrast_rounded,
                              size: 20,
                              color: ReportingTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'High Contrast',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: ReportingTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Stronger card borders and sharper text contrast',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: ReportingTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: prefs.highContrast,
                            activeThumbColor: Colors.white,
                            activeTrackColor: ReportingTheme.buttonPrimary,
                            onChanged: (val) => prefs.setHighContrast(val),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // Text Size Card
                Text(
                  'TEXT SIZE',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: ReportingTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: ReportingUi.cardDecoration(radius: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Font Scale',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: ReportingTheme.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: ReportingTheme.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_scaleLabel(prefs.textScale)} ($percent%)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: ReportingTheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            'A',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: ReportingTheme.textSecondary,
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: prefs.textScale,
                              min: 0.85,
                              max: 1.35,
                              divisions: 10,
                              activeColor: ReportingTheme.primary,
                              onChanged: (val) => prefs.setTextScale(val),
                            ),
                          ),
                          Text(
                            'A',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: ReportingTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildScaleChip('Small', 0.85, prefs),
                          _buildScaleChip('Default', 1.00, prefs),
                          _buildScaleChip('Large', 1.15, prefs),
                          _buildScaleChip('Extra Large', 1.30, prefs),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Reset Button
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ReportingTheme.textPrimary,
                      backgroundColor: ReportingTheme.surface,
                      side: BorderSide(color: ReportingTheme.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => prefs.resetDefaults(),
                    icon: const Icon(Icons.restart_alt_rounded, size: 19),
                    label: const Text(
                      'Reset to Default Settings',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildThemeOptionCard({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: selected
              ? ReportingTheme.primarySoft
              : ReportingTheme.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? ReportingTheme.primary : ReportingTheme.border,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 26,
              color: selected
                  ? ReportingTheme.primary
                  : ReportingTheme.textSecondary,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected
                    ? ReportingTheme.primary
                    : ReportingTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScaleChip(
      String label,
      double scaleValue,
      ReportingAccessibility prefs,
      ) {
    final isSelected = (prefs.textScale - scaleValue).abs() < 0.01;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      selectedColor: ReportingTheme.buttonPrimary,
      backgroundColor: ReportingTheme.background,
      side: BorderSide(
        color:
        isSelected ? ReportingTheme.buttonPrimary : ReportingTheme.border,
      ),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: isSelected ? Colors.white : ReportingTheme.textPrimary,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      onSelected: (_) => prefs.setTextScale(scaleValue),
    );
  }
}