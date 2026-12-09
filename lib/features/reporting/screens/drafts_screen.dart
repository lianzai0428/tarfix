import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/screens/create_report_screen.dart';

// Displays locally saved unsubmitted report drafts isolated per user.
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

  Widget _withMaterialLocalizations(Widget child) {
    return Localizations(
      locale: const Locale('en', 'US'),
      delegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      child: child,
    );
  }

  Future<void> _confirmDelete(ReportDraft draft) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _withMaterialLocalizations(
        AlertDialog(
          title: const Text('Delete Draft'),
          content: const Text('Remove this locally saved draft permanently?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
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

    return _withMaterialLocalizations(
      Scaffold(
        appBar: AppBar(
          title: const Text('Saved Drafts'),
        ),
        body: provider.drafts.isEmpty
            ? const Center(
          child: Text(
            'No local drafts saved.\nUnfinished reports saved as drafts appear here.',
            textAlign: TextAlign.center,
          ),
        )
            : ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: provider.drafts.length,
          itemBuilder: (context, index) {
            final draft = provider.drafts[index];
            final title = draft.title.isNotEmpty
                ? draft.title
                : 'Untitled Draft';
            final updated = dateFormat.format(draft.updatedAt.toLocal());

            return Card(
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: ListTile(
                leading: const Icon(Icons.edit_note),
                title: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (draft.description.isNotEmpty)
                      Text(
                        draft.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 4),
                    Text(
                      'Saved locally: $updated',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
                trailing: IconButton(
                  tooltip: 'Delete Draft',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _confirmDelete(draft),
                ),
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
              ),
            );
          },
        ),
      ),
    );
  }
}