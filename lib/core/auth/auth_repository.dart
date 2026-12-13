import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/supabase_config.dart';
import 'user_profile.dart';

import '../../features/resources/models/campus.dart';

// Repository handling Supabase Auth and user_profiles database operations.
class AuthRepository {
  final SupabaseClient _supabase = SupabaseConfig.client;

  Session? get currentSession => _supabase.auth.currentSession;
  User? get currentUser => _supabase.auth.currentUser;

  // Sign in with email and password, then fetch the corresponding user profile.
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user;
    if (user == null) {
      throw Exception('Login failed: user not found.');
    }

    return await fetchUserProfile(user.id);
  }

  // Register a new public user with app_role strictly fixed to 'reporter'.
  Future<UserProfile> registerReporter({
    required String fullName,
    required String email,
    required String password,
    String? affiliation,
    String? campusId,
  }) async {
    final response = await _supabase.auth.signUp(
      email: email.trim(),
      password: password,
    );

    final user = response.user;
    if (user == null) {
      throw Exception('Registration failed.');
    }

    // Link auth.users UUID to public.user_profiles.
    final profileData = {
      'user_id': user.id,
      'full_name': fullName.trim(),
      'email': email.trim(),
      'app_role': 'reporter',
      'affiliation': affiliation,
      'campus_id': campusId,
    };

    await _supabase.from('user_profiles').insert(profileData);
    return await fetchUserProfile(user.id);
  }

  // Fetch the authenticated user's profile from public.user_profiles.
  Future<UserProfile> fetchUserProfile(String userId) async {
    final data = await _supabase
        .from('user_profiles')
        .select()
        .eq('user_id', userId)
        .single();

    return UserProfile.fromJson(data);
  }

  // Send a password reset link to the specified email.
  Future<void> sendPasswordResetEmail(String email) async {
    await _supabase.auth.resetPasswordForEmail(email.trim());
  }

  // Sign out the current user.
  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  Future<List<Campus>> getActiveCampuses() async {
    final rows = await _supabase
        .from('campuses')
        .select()
        .eq('status', 'active')
        .order('campus_name', ascending: true);

    return rows.map(Campus.fromJson).toList();
  }
}