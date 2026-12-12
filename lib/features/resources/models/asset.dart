class Asset {
  final String id;
  final String code;
  final String name;
  final String categoryId;
  final String locationId;
  final String condition; // good | fair | poor
  final String lifecycleStatus; // registered | active | under_maintenance | retired
  final bool isDeleted;
  final DateTime registeredAt;

  const Asset({
    required this.id,
    required this.code,
    required this.name,
    required this.categoryId,
    required this.locationId,
    required this.condition,
    required this.lifecycleStatus,
    required this.isDeleted,
    required this.registeredAt,
  });

  factory Asset.fromJson(Map<String, dynamic> json) => Asset(
        id: json['asset_id'] as String,
        code: json['asset_code'] as String,
        name: json['asset_name'] as String,
        categoryId: json['asset_category_id'] as String,
        locationId: json['location_id'] as String,
        condition: json['condition'] as String,
        lifecycleStatus: json['lifecycle_status'] as String,
        // SQLite stores booleans as 0/1, Supabase returns true/false.
        isDeleted: json['is_deleted'] == true || json['is_deleted'] == 1,
        registeredAt: DateTime.parse(json['registered_at'] as String),
      );

  /// Supabase representation.
  Map<String, dynamic> toJson() => {
        'asset_id': id,
        'asset_code': code,
        'asset_name': name,
        'asset_category_id': categoryId,
        'location_id': locationId,
        'condition': condition,
        'lifecycle_status': lifecycleStatus,
        'is_deleted': isDeleted,
        'registered_at': registeredAt.toUtc().toIso8601String(),
      };
}
