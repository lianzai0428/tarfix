import '../../../core/database/supabase_config.dart';
import '../../../core/enums/priority.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/utils/auth_helper.dart';
import '../models/technician.dart';
import '../models/technician_candidate.dart';
import 'work_order_repository.dart';

import '../../../core/utils/input_helper.dart';

class AssignmentAssistanceRepository {
  final _supabase = SupabaseConfig.client;
  final _workOrderRepository = WorkOrderRepository();

  //helper method
  int _compareCandidates(
      TechnicianCandidate a,
      TechnicianCandidate b,
      ) { // -1 means a comes first
    //priority:
    // First: specialization matching
    if (a.specializationMatch != b.specializationMatch) {
      return a.specializationMatch ? -1 : 1;
    }
    // Second: campus matching
    if (a.campusMatch != b.campusMatch) {
      return a.campusMatch ? -1 : 1;
    }
    // Third: lowest weighted workload
    final workloadComparison = a.workloadScore.compareTo(b.workloadScore);
    if (workloadComparison != 0) {  //negative means a less workload, vice versa
      return workloadComparison;
    }
    // Fourth: alphabetical order
    final nameComparison = a.fullName
        .toLowerCase()
        .compareTo(b.fullName.toLowerCase());

    if (nameComparison != 0) {
      return nameComparison;
    }
    // last: technician Id
    return a.technician.technicianId.compareTo(
      b.technician.technicianId,
    );
  }

  //helper methods
  bool _matchesSpecialization(
      String specialization,
      String category,
      String sourceTitle,
      String instructions,
      Set<String>? preferredSpecializations,
  ) {
    final normalizedSpecialization = InputHelper.normalize(specialization);

    // Admin-selected specializations take precedence
    if (preferredSpecializations != null) {
      return preferredSpecializations.any(
         (value) => InputHelper.normalize(value) == normalizedSpecialization,
      );
    }

    // Combine available maintenance information
    final sourceText = InputHelper.normalize(
      '$category $sourceTitle $instructions',
    );

    // Ignore generic words that do not identify specialization
    const ignoredWords = {
      'maintenance',
      'general',
      'service',
      'services',
      'repair',
      'inspection',
      'and',
      'the',
      'of',
    };

    final keywords = normalizedSpecialization
        .split(' ')
        .where(     // only kept split words more than 2 char and not generic
          (word) => word.length > 2 && !ignoredWords.contains(word),
        );

    return keywords.any(
      (keyword) => InputHelper.containsPhrase(sourceText, keyword),
    );
  }

  Future<List<TechnicianCandidate>> fetchCandidates(
      String workOrderId, {Set<String>? preferredSpecializations,})
  async {
    await AuthHelper.requireAdmin();

    final order = await _workOrderRepository
        .fetchWorkOrderById(workOrderId);

    if (order == null) {
      throw Exception('WorkOrder not found');
    }

    if (order.status != WorkOrderStatus.pending &&
        order.status != WorkOrderStatus.assigned &&
        order.status != WorkOrderStatus.inProgress) {
      throw Exception(
        'WorkOrder is not eligible for assignment',
      );
    }

    late final String category; //can be null before assigned
    late final String sourceTitle;
    late final String locationId;

    // Retrieve report category and location
    if (order.reportId != null) {
      final report = await _supabase
          .from('maintenance_reports')
          .select('issue_category_id, location_id, title')
          .eq('report_id', order.reportId!)
          .single();

      final issueCategory = await _supabase
          .from('issue_categories')
          .select('name')
          .eq(
            'issue_category_id',
            report['issue_category_id'],
          )
          .single();

      category = issueCategory['name'] as String;
      locationId = report['location_id'] as String;
      sourceTitle = report['title'] as String;
    }

    // Retrieve event category and location
    else if (order.eventId != null) {
      final event = await _supabase
          .from('maintenance_events')
          .select('event_category, location_id, title')
          .eq('event_id', order.eventId!)
          .single();

      category = event['event_category'] as String;
      locationId = event['location_id'] as String;
      sourceTitle = event['title'] as String;
    } else {
      throw Exception('Invalid WorkOrder source');
    }

    // Retrieve affected campus
    final location = await _supabase
        .from('locations')
        .select('campus_id')
        .eq('location_id', locationId)
        .single();

    final campusId = location['campus_id'] as String;

    // Retrieve Technicians and their profiles
    final technicianRows = await _supabase
        .from('technicians')
        .select(
          '*, user_profiles!inner(full_name, campus_id, app_role)',
        ); //inner join thru userid

    // Retrieve current WorkOrders
    final allOrders = await _workOrderRepository.fetchWorkOrders();

    final candidates = <TechnicianCandidate>[];

    for (final row in technicianRows) {
      final technician = Technician.fromJson(row);

      final profile = row['user_profiles'] as Map<String, dynamic>;

      // Exclude inactive Technicians
      if (!technician.isActive) {
        continue;
      }
      // Exclude invalid accounts
      if (profile['app_role'] != 'technician') {
        continue;
      }
      // Exclude currently assigned Technician
      if (technician.technicianId == order.technicianId) {
        continue;
      }

      final technicianCampusId = profile['campus_id'] as String?;

      int normalJobCount = 0;
      int highJobCount = 0;

      // Calculate Technician workload
      for (final job in allOrders) {
        if (job.technicianId != technician.technicianId) {
          continue;
        }

        if (job.status != WorkOrderStatus.assigned &&
            job.status != WorkOrderStatus.inProgress &&
            job.status != WorkOrderStatus.awaitingVerification) {
          continue;
        }

        if (job.priority == Priority.high) {
          highJobCount++;
        } else {
          normalJobCount++;
        }
      }

      candidates.add(
        TechnicianCandidate(
          technician: technician,
          fullName: profile['full_name'] as String,
          campusId: technicianCampusId,
          campusMatch: technicianCampusId == campusId,
          specializationMatch: _matchesSpecialization(
            technician.specialization,
            category,
            sourceTitle,
            order.instructions,
            preferredSpecializations,
          ),
          normalJobCount: normalJobCount,
          highJobCount: highJobCount,
        ),
      );
    }

    // Rank candidates
    candidates.sort(_compareCandidates);

    return candidates;
  }

}