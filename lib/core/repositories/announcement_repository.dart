import '../database/supabase_config.dart';
import '../enums/announcement_target_type.dart';
import '../models/announcement.dart';
import '../utils/auth_helper.dart';

class AnnouncementRepository {
  final _supabase = SupabaseConfig.client;

  //helper function for validating announcement input
  Future<void> _validateAnnouncement({
    required String title,
    required String message,
    required String category,
    required AnnouncementTargetType targetType,
    required String? targetId,
    String? eventId,
  }) async {
    if (title.trim().isEmpty) {
      throw Exception('Announcement title is required');
    }

    if (message.trim().isEmpty) {
      throw Exception('Announcement message is required');
    }

    if (category.trim().isEmpty) {
      throw Exception('Announcement category is required');
    }

    // Validate audience
    if (targetType == AnnouncementTargetType.campus) {
      if (targetId == null) {
        throw Exception('Target campus is required');
      }

      final campus = await _supabase
          .from('campuses')
          .select('campus_id')
          .eq('campus_id', targetId)
          .eq('status', 'active')
          .maybeSingle();

      if (campus == null) {
        throw Exception('Invalid or inactive campus');
      }
    } else if (targetId != null) {
      throw Exception(
        'Global announcements must not specify a campus',
      );
    }

    // Validate optional MaintenanceEvent
    if (eventId != null) {
      final event = await _supabase
          .from('maintenance_events')
          .select('event_id')
          .eq('event_id', eventId)
          .maybeSingle();

      if (event == null) {
        throw Exception('Maintenance event not found');
      }
    }
  }

  Future<List<Announcement>> fetchAnnouncements() async {
    await AuthHelper.requireAdmin();

    final response = await _supabase
        .from('announcements')
        .select('*, campuses(campus_name)')
        .order('published_at', ascending: false);

    return response
        .map((json) => Announcement.fromJson(json))
        .toList();
  }

  Future<List<Announcement>> fetchMyAnnouncements() async {
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please log in first');
    }

    final profile = await _supabase
        .from('user_profiles')
        .select('campus_id')
        .eq('user_id', userId)
        .maybeSingle();

    if (profile == null) {
      throw Exception('User profile not found');
    }

    final campusId = profile['campus_id'] as String?;

    var query = _supabase.from('announcements').select('*, campuses(campus_name)');

    if (campusId == null) {
      query = query.eq('target_type', 'all');
    } else {
      query = query.or( // or both condition
        'target_type.eq.all,target_id.eq.$campusId',
      );
    }

    final response = await query.order('published_at', ascending: false);

    return response
        .map((json) => Announcement.fromJson(json))
        .toList();
  }

  Future<String> publishAnnouncement({
    required String title,
    required String message,
    required String category,
    required AnnouncementTargetType targetType,
    required String? targetId,
    String? eventId,
  }) async {
    final adminId = await AuthHelper.requireAdmin();

    await _validateAnnouncement(
      title: title,
      message: message,
      category: category,
      targetType: targetType,
      targetId: targetId,
      eventId: eventId,
    );

    final response = await _supabase
        .from('announcements')
        .insert({
          'title': title.trim(),
          'message': message.trim(),
          'category': category.trim(),
          'target_type': targetType.name,
          'target_id': targetId,
          'event_id': eventId,
          'created_by': adminId,
        })
        .select('announcement_id')
        .single();

    return response['announcement_id'] as String;
  }

  Future<void> updateAnnouncement({
    required String announcementId,
    required String title,
    required String message,
    required String category,
    required AnnouncementTargetType targetType,
    required String? targetId,
    required String? eventId,
  }) async {
    await AuthHelper.requireAdmin();

    await _validateAnnouncement(
      title: title,
      message: message,
      category: category,
      targetType: targetType,
      targetId: targetId,
      eventId: eventId,
    );

    final updated = await _supabase
        .from('announcements')
        .update({
          'title': title.trim(),
          'message': message.trim(),
          'category': category.trim(),
          'target_type': targetType.name,
          'target_id': targetId,
          'event_id': eventId,
        })
        .eq('announcement_id', announcementId)
        .select('announcement_id')
        .maybeSingle();

    if (updated == null) {
      throw Exception('Announcement not found');
    }
  }

  Future<void> deleteAnnouncement(
      String announcementId,
      ) async {
    await AuthHelper.requireAdmin();

    final deleted = await _supabase
        .from('announcements')
        .delete()
        .eq('announcement_id', announcementId)
        .select('announcement_id')
        .maybeSingle();

    if (deleted == null) {
      throw Exception('Announcement not found');
    }
  }
}

