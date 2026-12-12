import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/screens/create_report_screen.dart';
import 'package:tarfix/features/reporting/widgets/reporting_ui.dart';

// Polished screen displaying locally saved unsubmitted report drafts isolated per user.
class DraftsScreen extends StatefulWidget {
  final String userId;

  const DraftsScreen({
    super.key,
    required this.userId,
  });

  @override
  State<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends State<DraftsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ReportingProvider>().loadDrafts(widget.userId);
    });
  }

  Future<void> _confirmDelete(ReportDraft draft) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ReportingUi.withLocalizations(
        AlertDialog(
          backgroundColor: ReportingTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: ReportingTheme.border,
              width: ReportingTheme.borderWidth,
            ),
          ),
          title: Text(
            'Delete Draft',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: ReportingTheme.textPrimary,
            ),
          ),
          content: Text(
            'Remove this locally saved draft permanently?',
            style: TextStyle(color: ReportingTheme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(color: ReportingTheme.textSecondary),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      await context
          .read<ReportingProvider>()
          .deleteDraft(widget.userId, draft.draftId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportingProvider>();
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');
    final isDark = ReportingAccessibility.instance.isDarkMode;
    final stripColor =
    isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);

    return ReportingUi.withLocalizations(
      Scaffold(
        backgroundColor: ReportingTheme.background,
        appBar: AppBar(
          backgroundColor: ReportingTheme.surface,
          foregroundColor: ReportingTheme.textPrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Text(
            'Saved Drafts',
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
        body: provider.drafts.isEmpty
            ? Center(
          child: ReportingUi.emptyState(
            icon: Icons.edit_note_rounded,
            title: 'No local drafts saved',
            subtitle:
            'Unfinished reports you save as drafts will appear here for later submission.',
          ),
        )
            : ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: provider.drafts.length,
          itemBuilder: (context, index) {
            final draft = provider.drafts[index];
            final title = draft.title.isNotEmpty
                ? draft.title
                : 'Untitled Draft';
            final updated = dateFormat.format(draft.updatedAt.toLocal());
            final locationText = draft.locationId != null
                ? provider.resolveLocationPath(draft.locationId)
                : null;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: ReportingUi.cardDecoration(radius: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CreateReportScreen(
                            reporterId: widget.userId,
                            initialDraft: draft,
                          ),
                        ),
                      );
                    },
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(width: 4, color: stripColor),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding:
                                        const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: ReportingTheme.warningBg,
                                          borderRadius:
                                          BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          'Local Draft',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: ReportingTheme
                                                .warningText,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        tooltip: 'Delete Draft',
                                        constraints:
                                        const BoxConstraints(),
                                        padding: const EdgeInsets.all(4),
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 20,
                                          color: ReportingTheme
                                              .textSecondary,
                                        ),
                                        onPressed: () =>
                                            _confirmDelete(draft),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: ReportingTheme.textPrimary,
                                    ),
                                  ),
                                  if (draft.description.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      draft.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color:
                                        ReportingTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                  if (locationText != null) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.location_on_outlined,
                                          size: 14,
                                          color: ReportingTheme
                                              .textSecondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            locationText,
                                            maxLines: 1,
                                            overflow:
                                            TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: ReportingTheme
                                                  .textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 13,
                                        color:
                                        ReportingTheme.textSecondary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Saved $updated',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: ReportingTheme
                                              .textSecondary,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        'Tap to resume >',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: ReportingTheme.primary,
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
              ),
            );
          },
        ),
      ),
    );
  }
}