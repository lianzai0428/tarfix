import '../../../core/enums/employment_type.dart';

class Technician {
  final String technicianId;
  final String userId;
  final String specialization;
  final String? contactInfo;
  final EmploymentType employmentType;
  final String? companyName;
  final bool isActive;
  final DateTime createdAt;

  Technician({
    required this.technicianId,
    required this.userId,
    required this.specialization,
    this.contactInfo,
    required this.employmentType,
    this.companyName,
    required this.isActive,
    required this.createdAt,
  });

  factory Technician.fromJson(Map<String, dynamic> json) {
    return Technician(
      technicianId: json['technician_id'] as String,
      userId: json['user_id'] as String,
      specialization: json['specialization'] as String,
      contactInfo: json['contact_info'] as String?,
      employmentType: EmploymentType.values.byName(
        json['employment_type'] as String,
      ),
      companyName: json['company_name'] as String?,
      isActive: json['is_active'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

}