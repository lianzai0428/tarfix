import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/enums/maintenance_report_status.dart';
import '../../../core/enums/priority.dart';
import '../providers/report_lifecycle_provider.dart';
import 'report_details_screen.dart';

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
                itemCount:
                reports.isEmpty || provider.error != null
                    ? 1
                    : reports.length,
                itemBuilder: (context, index) {
                  if (provider.error != null) {
                    return ListTile(
                      title: Text(provider.error!),
                      trailing: IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: provider.loadReports,
                      ),
                    );
                  }

                  if (reports.isEmpty) {
                    return const Center(
                      child: Text('No matching reports'),
                    );
                  }

                  final report = reports[index];

                  return Card(
                    child: ListTile(
                      title: Text(report['title']),
                      subtitle: Text(
                        "${report['report_code']}\n"
                            "${provider.campusName(report)} · "
                            "${provider.locationName(report)}\n"
                            "${report['current_status']} | "
                            "${report['priority']}",
                      ),
                      isThreeLine: true,
                      trailing: const Icon(
                        Icons.chevron_right,
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ReportDetailsScreen(
                                  reportId: report['report_id'],
                                ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}