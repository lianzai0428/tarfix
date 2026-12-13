import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/enums/maintenance_report_status.dart';
import '../../../core/enums/priority.dart';
import '../providers/report_lifecycle_provider.dart';
import 'report_details_screen.dart';

import '../../reporting/widgets/reporting_ui.dart';

class ReportQueueScreen extends StatelessWidget {
  const ReportQueueScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportLifecycleProvider>();
    final reports = provider.filteredReports;

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Text(
            '${provider.totalCount} reports | '
                '${provider.pendingCount} pending',
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: provider.searchQuery,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Search reports',
              border: OutlineInputBorder(),
            ),
            onChanged: provider.setSearchQuery,
          ),
          Row(
            children: [
              Expanded(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: provider.statusFilter?.value ?? 'all',
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('All statuses'),
                    ),
                    for (final status
                    in MaintenanceReportStatus.values)
                      DropdownMenuItem(
                        value: status.value,
                        child: Text(status.value),
                      ),
                  ],
                  onChanged: (value) {
                    provider.setStatusFilter(
                      value == null || value == 'all'
                          ? null
                          : MaintenanceReportStatus.fromString(value),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: provider.priorityFilter?.name ?? 'all',
                  items: const [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text('All priorities'),
                    ),
                    DropdownMenuItem(
                      value: 'normal',
                      child: Text('Normal'),
                    ),
                    DropdownMenuItem(
                      value: 'high',
                      child: Text('High'),
                    ),
                  ],
                  onChanged: (value) {
                    provider.setPriorityFilter(
                      value == null || value == 'all'
                          ? null
                          : Priority.values.byName(value),
                    );
                  },
                ),
              ),
            ],
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(
              child: CircularProgressIndicator(),
            )
                : RefreshIndicator(
              onRefresh: provider.loadReports,
              child: ListView.builder(
                physics:
                const AlwaysScrollableScrollPhysics(),
                itemCount: reports.isEmpty || provider.error != null
                    ? 1
                    : reports.length,
                itemBuilder: (context, index) {
                  if (provider.error != null) {
                    return ListTile(
                      title: ReportingUi.errorBanner(
                        context,
                        provider.error!,
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: provider.loadReports,
                      ),
                    );
                  }
                  if (reports.isEmpty) {
                    return ReportingUi.emptyState(
                      icon: Icons.description_outlined,
                      title: 'No reports found',
                      subtitle: 'No reports match your current filters.',
                    );
                  }
                  final report = reports[index];
                  return Card(
                    child: ListTile(
                      title: Text(report['title']),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("${report['report_code']}"),
                          Text(
                            "${provider.campusName(report)} · "
                                "${provider.locationName(report)}",
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ReportingUi.statusBadge(report['current_status'] as String,),
                              ReportingUi.statusBadge(report['priority'] as String,),
                            ],
                          ),
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_right,),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ReportDetailsScreen(reportId: report['report_id'],),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
          ExpansionTile(
            leading: const Icon(Icons.filter_list),
            title: const Text('More Filters'),
            children: [
              DropdownButton<String>(
                isExpanded: true,
                value: provider.campusOptions
                    .containsKey(provider.campusFilter)
                    ? provider.campusFilter!
                    : 'all',
                items: [
                  const DropdownMenuItem(
                    value: 'all',
                    child: Text('All campuses'),
                  ),
                  for (final campus
                  in provider.campusOptions.entries)
                    DropdownMenuItem(
                      value: campus.key,
                      child: Text(campus.value),
                    ),
                ],
                onChanged: (value) {
                  provider.setCampusFilter(
                    value == 'all' ? null : value,
                  );
                },
              ),
              DropdownButton<String>(
                isExpanded: true,
                value: provider.categoryOptions.contains(provider.categoryFilter)
                    ? provider.categoryFilter!
                    : '',
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('All issue categories'),
                  ),
                  for (final category in provider.categoryOptions)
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
              DropdownButton<String>(
                isExpanded: true,
                value: provider.sortBy,
                items: const [
                  DropdownMenuItem(
                    value: 'newest',
                    child: Text('Newest first'),
                  ),
                  DropdownMenuItem(
                    value: 'oldest',
                    child: Text('Oldest first'),
                  ),
                  DropdownMenuItem(
                    value: 'priority',
                    child: Text('Highest priority first'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    provider.setSortBy(value);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}