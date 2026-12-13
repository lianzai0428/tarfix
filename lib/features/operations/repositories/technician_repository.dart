import '../../../core/database/supabase_config.dart';
import '../models/technician.dart';
import '../../../core/enums/employment_type.dart';
import 'work_order_repository.dart';
import '../../../core/utils/auth_helper.dart';
import '../../../core/utils/input_helper.dart';

class TechnicianRepository {
  final _supabase = SupabaseConfig.client;
  final _workOrderRepository = WorkOrderRepository();

  Future<List<Technician>> fetchTechnicians() async {
    final response = await _supabase
        .from('technicians')
        .select()
        .order('created_at', ascending: false);

    return response
        .map((json) => Technician.fromJson(json))
        .toList();
  }

  Future<Technician?> fetchTechnicianById(
      String technicianId,
      ) async {
    final response = await _supabase
        .from('technicians')
        .select()
        .eq('technician_id', technicianId)
        .maybeSingle();

    if (response == null) {
      return null;
    }

    return Technician.fromJson(response);
  }

  Future<Technician?> fetchTechnicianByUserId(
      String userId,
      ) async {
    final response = await _supabase
        .from('technicians')
        .select()
        .eq('user_id', userId)
        .maybeSingle();

    if (response == null) {
      return null;
    }

    return Technician.fromJson(response);
  }

  Future<List<Technician>> fetchActiveTechnicians() async {
    final technicians = await fetchTechnicians();

    return technicians
        .where((technician) => technician.isActive)
        .toList();
  }

  Future<Map<String, Map<String, dynamic>>>  //map of user_id string key to maps
  fetchTechnicianProfiles(List<String> userIds) async {
    await AuthHelper.requireAdmin();
    if (userIds.isEmpty) {
      return {};
    }
    final response = await _supabase
        .from('user_profiles')
        .select('user_id, full_name, email, campus_id, campuses(campus_name)')
        .inFilter('user_id', userIds);

    return {
      for (final row in response)
        row['user_id'] as String: row,
    };
  }

  //helper method
  void _validateTechnicianDetails({
    required String specialization,
    required EmploymentType employmentType,
    String? companyName,
    required String? campusId,
  }) {
    if (specialization.trim().isEmpty) {
      throw Exception('Specialization is required');
    }

    if (employmentType == EmploymentType.external &&
        InputHelper.nullIfEmpty(companyName) == null) {
      throw Exception(
        'Company name is required for external technicians',
      );
    }

    if (employmentType == EmploymentType.internal &&
        campusId == null) {
      throw Exception(
        'Campus is required for internal technicians',
      );
    }
  }

  //helper method
  Future<void> _validateCampus(String? campusId) async {
    if (campusId == null) {
      return;
    }

    final campus = await _supabase
        .from('campuses')
        .select('campus_id')
        .eq('campus_id', campusId)
        .eq('status', 'active')
        .maybeSingle();

    if (campus == null) {
      throw Exception('Invalid or inactive campus');
    }
  }

  //helper method
  Future<String> _insertTechnician({
    required String userId,
    required String specialization,
    required EmploymentType employmentType,
    String? contactInfo,
    String? companyName,
  }) async {
    final response = await _supabase
        .from('technicians')
        .insert({
          'user_id': userId,
          'specialization': specialization.trim(),
          'employment_type': employmentType.name,
          'contact_info': InputHelper.nullIfEmpty(contactInfo),
          'company_name':
          employmentType == EmploymentType.external
              ? InputHelper.nullIfEmpty(companyName)
              : null,
          'is_active': true,
        })
        .select('technician_id')
        .single();

    return response['technician_id'] as String;
  }

  Future<String> registerTechnician({
    required String userId,
    required String specialization,
    required EmploymentType employmentType,
    required String? campusId,
    String? contactInfo,
    String? companyName,
  }) async {
    await AuthHelper.requireAdmin();

    _validateTechnicianDetails(
      specialization: specialization,
      employmentType: employmentType,
      companyName: companyName,
      campusId: campusId,
    );

    await _validateCampus(campusId);

    final profile = await _supabase
        .from('user_profiles')
        .select('app_role')
        .eq('user_id', userId)
        .maybeSingle();

    if (profile == null) {
      throw Exception('User profile not found');
    }

    final role = profile['app_role'];

    if (role != 'reporter' && role != 'technician') {
      throw Exception('Invalid user role for registration');
    }

    final existing = await fetchTechnicianByUserId(userId);

    if (existing != null) {
      throw Exception('Technician already registered');
    }

    final updated = await _supabase
        .from('user_profiles')
        .update({
          'app_role': 'technician',
          'campus_id': campusId,
        })
        .eq('user_id', userId)
        .eq('app_role', role)
        .select('user_id')
        .maybeSingle();

    if (updated == null) {
      throw Exception('Unable to update user profile');
    }

    return await _insertTechnician(
      userId: userId,
      specialization: specialization,
      employmentType: employmentType,
      contactInfo: contactInfo,
      companyName: companyName,
    );
  }

  Future<void> updateTechnician({
    required String technicianId,
    required String specialization,
    required EmploymentType employmentType,
    required String? campusId,
    String? contactInfo,
    String? companyName,
  }) async {
    await AuthHelper.requireAdmin();

    _validateTechnicianDetails(
      specialization: specialization,
      employmentType: employmentType,
      companyName: companyName,
      campusId: campusId,
    );

    await _validateCampus(campusId);

    final technician =
    await fetchTechnicianById(technicianId);

    if (technician == null) {
      throw Exception('Technician not found');
    }

    final response = await _supabase
        .from('technicians')
        .update({
          'specialization': specialization.trim(),
          'employment_type': employmentType.name,
          'contact_info': InputHelper.nullIfEmpty(contactInfo),
          'company_name':
          employmentType == EmploymentType.external
              ? InputHelper.nullIfEmpty(companyName)
              : null,
        })
        .eq('technician_id', technicianId)
        .select('technician_id')
        .maybeSingle();

    if (response == null) {
      throw Exception('Unable to update Technician');
    }

    final updatedProfile = await _supabase
        .from('user_profiles')
        .update({'campus_id': campusId})
        .eq('user_id', technician.userId)
        .select('user_id')
        .maybeSingle();

    if (updatedProfile == null) {
      throw Exception('Unable to update campus affiliation');
    }
  }

  Future<void> setTechnicianActive({
    required String technicianId,
    required bool isActive,
  }) async {
    await AuthHelper.requireAdmin();

    final technician =
    await fetchTechnicianById(technicianId);

    if (technician == null) {
      throw Exception('Technician not found');
    }

    if (technician.isActive == isActive) {
      return;
    }

    if (!isActive) {
      final orders = await _workOrderRepository
          .fetchTechnicianWorkOrders(technicianId);

      final hasOutstandingOrders = orders.any(
            (order) => order.isActive,
      );

      if (hasOutstandingOrders) {
        throw Exception(
          'Technician has outstanding WorkOrders',
        );
      }
    } else {
      final profile = await _supabase
          .from('user_profiles')
          .select('app_role')
          .eq('user_id', technician.userId)
          .maybeSingle();

      if (profile == null ||
          profile['app_role'] != 'technician') {
        throw Exception('Invalid technician account');
      }
    }

    final response = await _supabase
        .from('technicians')
        .update({'is_active': isActive})
        .eq('technician_id', technicianId)
        .select('technician_id')
        .maybeSingle();

    if (response == null) {
      throw Exception('Technician not found');
    }
  }

  Future<String?> findUserIdByEmail(String email) async {
    await AuthHelper.requireAdmin();

    final response = await _supabase
        .from('user_profiles')
        .select('user_id')
        .eq('email', email.trim())
        .maybeSingle();

    return response?['user_id'] as String?;
  }

  Future<Map<String, String>> fetchAvailableCampuses() async {
    await AuthHelper.requireAdmin();

    final response = await _supabase
        .from('campuses')
        .select('campus_id, campus_name')
        .eq('status', 'active')
        .order('campus_name', ascending: true);

    return {
      for (final row in response)
        row['campus_id'] as String:
        row['campus_name'] as String,
    };
  }
}