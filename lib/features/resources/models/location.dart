class Location {
  final String id;
  final String campusId;
  final String? parentId;
  final String name;
  final String type; // building | floor | room
  final String status; // active | inactive

  const Location({
    required this.id,
    required this.campusId,
    this.parentId,
    required this.name,
    required this.type,
    required this.status,
  });

  factory Location.fromJson(Map<String, dynamic> json) => Location(
        id: json['location_id'] as String,
        campusId: json['campus_id'] as String,
        parentId: json['parent_location_id'] as String?,
        name: json['name'] as String,
        type: json['location_type'] as String,
        status: json['status'] as String,
      );

  Map<String, dynamic> toJson() => {
        'location_id': id,
        'campus_id': campusId,
        'parent_location_id': parentId,
        'name': name,
        'location_type': type,
        'status': status,
      };
}
