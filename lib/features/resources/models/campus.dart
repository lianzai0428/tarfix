class Campus {
  final String id;
  final String name;
  final String? address;
  final String status;

  const Campus({
    required this.id,
    required this.name,
    this.address,
    required this.status,
  });

  factory Campus.fromJson(Map<String, dynamic> json) => Campus(
        id: json['campus_id'] as String,
        name: json['campus_name'] as String,
        address: json['address'] as String?,
        status: json['status'] as String,
      );

  Map<String, dynamic> toJson() => {
        'campus_id': id,
        'campus_name': name,
        'address': address,
        'status': status,
      };
}
