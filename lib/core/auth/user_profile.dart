// Model representing a row in the public.user_profiles table.
class UserProfile {
  final String userId;
  final String fullName;
  final String email;
  final String appRole; // 'reporter' | 'admin' | 'technician'
  final String? affiliation; // 'student' | 'staff' | 'external'
  final String? campusId;
  final DateTime createdAt;

  UserProfile({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.appRole,
    this.affiliation,
    this.campusId,
    required this.createdAt,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      userId: json['user_id'] as String,
      fullName: json['full_name'] as String,
      email: json['email'] as String,
      appRole: json['app_role'] as String,
      affiliation: json['affiliation'] as String?,
      campusId: json['campus_id'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  bool get isReporter => appRole == 'reporter';
  bool get isAdmin => appRole == 'admin';
  bool get isTechnician => appRole == 'technician';
}