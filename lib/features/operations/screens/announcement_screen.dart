import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../reporting/widgets/reporting_ui.dart';
import '../../../core/database/supabase_config.dart';
import '../../../core/enums/announcement_target_type.dart';
import '../../../core/models/announcement.dart';
import '../../../core/providers/announcement_provider.dart';
import '../repositories/technician_repository.dart';

import 'package:intl/intl.dart';

class AnnouncementScreen extends StatelessWidget {
  const AnnouncementScreen({super.key});

  Future<void> _edit(
      BuildContext context, [
        Announcement? item,
      ]) async {
    final provider = context.read<AnnouncementProvider>();

    String title = item?.title ?? '';
    String message = item?.message ?? '';
    String category = item?.category ?? '';

    var targetType =
        item?.targetType ?? AnnouncementTargetType.campus;

    String? campusId = item?.targetId;
    String? eventId = item?.eventId;

    try {
      final campuses =
      await TechnicianRepository().fetchAvailableCampuses();

      final events = await SupabaseConfig.client
          .from('maintenance_events')
          .select('event_id, title')
          .order('title', ascending: true);

      if (!context.mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setState) => AlertDialog(
            title: Text(
              item == null ? 'Publish announcement' : 'Edit announcement',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: title,
                    decoration: const InputDecoration(labelText: 'Title'),
                    onChanged: (value) => title = value,
                  ),
                  TextFormField(
                    initialValue: message,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Message'),
                    onChanged: (value) => message = value,
                  ),
                  TextFormField(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    onChanged: (value) => category = value,
                  ),

                  DropdownButton<AnnouncementTargetType>(
                    isExpanded: true,
                    value: targetType,
                    items: const [
                      DropdownMenuItem(
                        value: AnnouncementTargetType.campus,
                        child: Text('Specific campus'),
                      ),
                      DropdownMenuItem(
                        value: AnnouncementTargetType.all,
                        child: Text('All campuses'),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => targetType = value!);
                    },
                  ),

                  if (targetType == AnnouncementTargetType.campus)
                    DropdownButton<String>(
                      isExpanded: true,
                      hint: const Text('Select campus'),
                      value: campuses.containsKey(campusId)
                          ? campusId : null,
                      items: [
                        for (final campus in campuses.entries)
                          DropdownMenuItem(
                            value: campus.key,
                            child: Text(campus.value),
                          ),
                      ],
                      onChanged: (value) {
                        setState(() => campusId = value);
                      },
                    ),

                  DropdownButton<String>(
                    isExpanded: true,
                    value: events.any((e) => e['event_id'] == eventId)
                        ? eventId : '',
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('No linked event'),
                      ),
                      for (final event in events)
                        DropdownMenuItem(
                          value: event['event_id'] as String,
                          child: Text(
                            event['title'],
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        eventId = value == '' ? null : value;
                      });
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );

      if (confirmed != true || !context.mounted) return;

      final targetId =
      targetType == AnnouncementTargetType.all ? null : campusId;

      final success = item == null
          ? await provider.publishAnnouncement(
        title: title,
        message: message,
        category: category,
        targetType: targetType,
        targetId: targetId,
        eventId: eventId,
      )
          : await provider.updateAnnouncement(
        announcementId: item.announcementId,
        title: title,
        message: message,
        category: category,
        targetType: targetType,
        targetId: targetId,
        eventId: eventId,
      );

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            provider.error ??
                provider.warning ??
                (success ? 'Announcement saved' : 'Failed'),
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AnnouncementProvider>();

    return Column(
      children: [
        if (provider.isAdmin)
          FilledButton.icon(
            onPressed: provider.isSaving || provider.isLoading
                ? null
                : () => _edit(context),
            icon: const Icon(Icons.add),
            label: const Text('Publish announcement'),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextFormField(
            initialValue: provider.searchQuery,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search announcements',
            ),
            onChanged: provider.setSearchQuery,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButton<String>(
            isExpanded: true,
            value: provider.categories.contains(
              provider.categoryFilter,
            )
                ? provider.categoryFilter!
                : '',
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('All categories'),
              ),
              for (final category in provider.categories)
                DropdownMenuItem(
                  value: category,
                  child: Text(category),
                ),
            ],
            onChanged: (value) {
              provider.setCategoryFilter(
                value == '' ? null : value,
              );
            },
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('All'),
              selected: provider.targetFilter == null,
              onSelected: (_) =>
                  provider.setTargetFilter(null),
            ),
            ChoiceChip(
              label: const Text('Campus'),
              selected: provider.targetFilter ==
                  AnnouncementTargetType.campus,
              onSelected: (_) => provider.setTargetFilter(
                AnnouncementTargetType.campus,
              ),
            ),
            ChoiceChip(
              label: const Text('Global'),
              selected: provider.targetFilter ==
                  AnnouncementTargetType.all,
              onSelected: (_) => provider.setTargetFilter(
                AnnouncementTargetType.all,
              ),
            ),
          ],
        ),

        if (provider.error != null)
          ReportingUi.errorBanner(context, provider.error!,),

        Expanded(
          child: provider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
            onRefresh: provider.loadAnnouncements,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              children: [
                if (provider.filteredAnnouncements.isEmpty &&
                    provider.error == null)
                  ReportingUi.emptyState(
                    icon: Icons.campaign_outlined,
                    title: 'No announcements',
                    subtitle: 'There are no announcements matching your filters.',
                  ),
                for (final item in provider.filteredAnnouncements)
                  Card(
                    child: ListTile(
                      title: Text(item.title),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item.category} · '
                                '${item.targetType == AnnouncementTargetType.all
                                ? 'All campuses'
                                : item.targetCampusName ?? 'Unknown campus'}',
                          ),
                          const SizedBox(height: 8),
                          Text(item.message),
                          const SizedBox(height: 8),
                          Text(
                            DateFormat('dd MMM yyyy, hh:mm a')
                                .format(item.publishedAt.toLocal()),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      trailing: !provider.isAdmin
                          ? null
                          : PopupMenuButton<String>(
                        enabled: !provider.isSaving,
                        onSelected: (value) async {
                          if (value == 'edit') {
                            await _edit(context, item);
                            return;
                          }

                          final confirmed =
                          await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text(
                                'Delete announcement?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(ctx, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(ctx, true),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );

                          if (confirmed != true ||
                              !context.mounted) {return;}

                          final success =
                          await provider.deleteAnnouncement(
                            item.announcementId,
                          );

                          if (!context.mounted) return;

                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(
                            content: Text(
                              provider.error ??
                                  provider.warning ??
                                  (success ? 'Deleted' : 'Failed'),
                            ),
                          ));
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}