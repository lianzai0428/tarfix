import '../database/supabase_config.dart';

class AuthHelper {

  static Future<String> _requireRole(
      String requiredRole,
  ) async {
    final supabase = SupabaseConfig.client;
    final userId = supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please log in first');
    }

    final profile = await supabase
        .from('user_profiles')
        .select('app_role')
        .eq('user_id', userId)
        .maybeSingle();

    if (profile == null ||
        profile['app_role'] != requiredRole) {
      throw Exception(
        '$requiredRole access required',
      );
    }

    return userId;
  }

  static Future<String> requireAdmin() {
    return _requireRole('admin');
  }

  static Future<String> requireTechnician() {
    return _requireRole('technician');
  }

  static Future<String> requireReporter() {
    return _requireRole('reporter');
  }
}